# ----------------------------------------
# 02. BASKET BASELINE — PHASE 5B FEASIBILITY
# ----------------------------------------
# Methodology: brief v3 (approved 2026-12-17).
# Research question: Are coupon redemption baskets unusually large relative
# to the same household's historical shopping behavior?
# Phase 5B builds the redemption-matching and household-baseline datasets and
# reports attrition, match coverage, and eligibility against the agreed stop
# criteria BEFORE any headline results. No halo statistics are computed here.
# 01_data_inventory.R is preserved as the exploration record.

library(completejourney)
library(dplyr)
library(tibble)

dir.create("outputs", showWarnings = FALSE)

# ----------------------------------------
# 1. LOAD DATA
# ----------------------------------------

transactions <- get_transactions(verbose = TRUE) %>%
  mutate(transaction_date = as.Date(transaction_timestamp))

# A redemption event is one household redeeming one coupon on one date.
redemptions <- coupon_redemptions %>%
  distinct(household_id, campaign_id, coupon_upc, redemption_date)

stopifnot(nrow(redemptions) == nrow(coupon_redemptions))

# Coupon breadth = number of eligible products for the offer.
# Breadth is breadth, not automatically customer relevance.
coupon_breadth <- coupons %>%
  group_by(campaign_id, coupon_upc) %>%
  summarise(breadth = n_distinct(product_id), .groups = "drop")

redemptions <- redemptions %>%
  left_join(coupon_breadth, by = c("campaign_id", "coupon_upc")) %>%
  mutate(
    breadth_band = case_when(
      breadth <= 20 ~ "narrow (<=20)",
      breadth <= 100 ~ "medium (21-100)",
      TRUE ~ "broad (>100)"
    )
  )

stopifnot(!any(is.na(redemptions$breadth)))

# ----------------------------------------
# 2. BASKET TABLE (all baskets)
# ----------------------------------------

# Assertion: a basket belongs to one household on one date.
basket_keys <- transactions %>%
  distinct(basket_id, household_id, transaction_date)
stopifnot(nrow(basket_keys) == n_distinct(transactions$basket_id))

baskets <- transactions %>%
  group_by(basket_id, household_id, transaction_date) %>%
  summarise(
    basket_sales = sum(sales_value, na.rm = TRUE),
    product_lines = n(),
    any_coupon_discount = any(coupon_disc > 0 | coupon_match_disc > 0,
                              na.rm = TRUE),
    .groups = "drop"
  )

stopifnot(nrow(baskets) == n_distinct(transactions$basket_id))

# ----------------------------------------
# 3. REDEMPTION-TO-PURCHASE MATCHING
# ----------------------------------------
# Candidate match: the household bought an eligible product for that coupon
# on the redemption date. Join order keeps this small: transaction lines on
# redemption household-dates first, then eligibility via the coupons table.

tx_on_redemption_dates <- transactions %>%
  semi_join(
    redemptions %>% distinct(household_id, redemption_date),
    by = c("household_id", "transaction_date" = "redemption_date")
  )

candidate_matches <- tx_on_redemption_dates %>%
  inner_join(
    redemptions %>% select(household_id, campaign_id, coupon_upc,
                           redemption_date),
    by = c("household_id", "transaction_date" = "redemption_date"),
    relationship = "many-to-many"
  ) %>%
  inner_join(
    coupons %>% distinct(campaign_id, coupon_upc, product_id),
    by = c("campaign_id", "coupon_upc", "product_id")
  ) %>%
  mutate(redemption_date = transaction_date)

match_summary <- candidate_matches %>%
  group_by(household_id, campaign_id, coupon_upc, redemption_date) %>%
  summarise(
    candidate_lines = n(),
    candidate_baskets = n_distinct(basket_id),
    .groups = "drop"
  )

redemptions_classified <- redemptions %>%
  left_join(match_summary,
            by = c("household_id", "campaign_id", "coupon_upc",
                   "redemption_date")) %>%
  mutate(
    candidate_lines = coalesce(candidate_lines, 0L),
    match_status = case_when(
      candidate_lines == 0 ~ "no match",
      candidate_lines == 1 ~ "unique match",
      TRUE ~ "ambiguous (>1 candidate line)"
    )
  )

stopifnot(nrow(redemptions_classified) == nrow(redemptions))

# Match coverage by coupon breadth band.
coverage_by_breadth <- redemptions_classified %>%
  group_by(breadth_band) %>%
  summarise(
    redemptions = n(),
    no_match = sum(match_status == "no match"),
    unique_match = sum(match_status == "unique match"),
    ambiguous = sum(match_status == "ambiguous (>1 candidate line)"),
    unique_coverage = unique_match / redemptions,
    any_match_coverage = (unique_match + ambiguous) / redemptions,
    median_breadth = median(breadth),
    .groups = "drop"
  )

print(coverage_by_breadth)

# ----------------------------------------
# 4. DEDUPLICATED REDEMPTION BASKETS
# ----------------------------------------
# A basket with several uniquely matched redemptions counts once; all
# uniquely matched coupon-item lines are excluded from its outcome (5C).

unique_matches <- candidate_matches %>%
  semi_join(
    redemptions_classified %>% filter(match_status == "unique match"),
    by = c("household_id", "campaign_id", "coupon_upc", "redemption_date")
  )

stopifnot(nrow(unique_matches) ==
            sum(redemptions_classified$match_status == "unique match"))

redemption_baskets <- unique_matches %>%
  group_by(basket_id, household_id, redemption_date) %>%
  summarise(
    uniquely_matched_redemptions = n(),
    coupon_item_sales = sum(sales_value, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  left_join(
    baskets %>% select(basket_id, basket_sales, product_lines),
    by = "basket_id"
  ) %>%
  mutate(non_coupon_sales = basket_sales - coupon_item_sales)

stopifnot(nrow(redemption_baskets) == n_distinct(redemption_baskets$basket_id))

# ----------------------------------------
# 5. HOUSEHOLD BASELINE ELIGIBILITY
# ----------------------------------------
# Qualifying baseline trip: a basket by the same household in the window
# before redemption, on a date with NO redemption record for that household
# (matched, unmatched, or ambiguous). Ambiguous events never enter the
# control group.

redemption_dates <- redemptions %>%
  distinct(household_id, redemption_date)

qualifying_baskets <- baskets %>%
  anti_join(redemption_dates,
            by = c("household_id", "transaction_date" = "redemption_date"))

count_baseline_trips <- function(window_days) {
  redemption_baskets %>%
    select(basket_id, household_id, redemption_date) %>%
    inner_join(qualifying_baskets %>% select(household_id, transaction_date),
               by = "household_id", relationship = "many-to-many") %>%
    filter(transaction_date >= redemption_date - window_days,
           transaction_date < redemption_date) %>%
    count(basket_id, name = "baseline_trips")
}

baseline_counts <- tibble(window_days = c(30L, 60L, 90L, 180L, 365L)) %>%
  rowwise() %>%
  mutate(counts = list(count_baseline_trips(window_days))) %>%
  ungroup()

eligibility <- baseline_counts %>%
  rowwise() %>%
  mutate(
    baskets_with_3 = sum(counts$baseline_trips >= 3),
    baskets_with_5 = sum(counts$baseline_trips >= 5),
    baskets_with_10 = sum(counts$baseline_trips >= 10)
  ) %>%
  ungroup() %>%
  select(window_days, baskets_with_3, baskets_with_5, baskets_with_10)

print(eligibility)

# Primary specification: 90-day window, >= 5 qualifying trips.
primary_counts <- baseline_counts$counts[baseline_counts$window_days == 90][[1]]

primary_sample <- redemption_baskets %>%
  left_join(primary_counts, by = "basket_id") %>%
  mutate(baseline_trips = coalesce(baseline_trips, 0L)) %>%
  filter(baseline_trips >= 5)

# ----------------------------------------
# 6. ATTRITION AND STOP CRITERIA
# ----------------------------------------

attrition <- tibble(
  stage = c(
    "Recorded redemption events",
    "Any candidate match",
    "Uniquely matched redemptions",
    "Deduplicated redemption baskets",
    "Primary sample (90-day, >=5 baseline trips)",
    "Households in primary sample"
  ),
  n = c(
    nrow(redemptions_classified),
    sum(redemptions_classified$match_status != "no match"),
    sum(redemptions_classified$match_status == "unique match"),
    nrow(redemption_baskets),
    nrow(primary_sample),
    n_distinct(primary_sample$household_id)
  )
)

print(attrition)

narrow_cov <- coverage_by_breadth$unique_coverage[
  coverage_by_breadth$breadth_band == "narrow (<=20)"]
broad_cov <- coverage_by_breadth$unique_coverage[
  coverage_by_breadth$breadth_band == "broad (>100)"]
baseline_loss <- 1 - nrow(primary_sample) / nrow(redemption_baskets)

stop_checks <- tibble(
  criterion = c(
    "Primary households >= 50",
    "Primary baskets >= 75",
    "Baseline-rule loss <= 60% of deduplicated baskets",
    "Broad unique-match coverage >= 40%",
    "Broad coverage within 25pp of narrow"
  ),
  observed = c(
    n_distinct(primary_sample$household_id),
    nrow(primary_sample),
    round(baseline_loss, 3),
    round(broad_cov, 3),
    round(narrow_cov - broad_cov, 3)
  ),
  pass = c(
    n_distinct(primary_sample$household_id) >= 50,
    nrow(primary_sample) >= 75,
    baseline_loss <= 0.60,
    broad_cov >= 0.40,
    (narrow_cov - broad_cov) <= 0.25
  )
)

print(stop_checks)

# Included vs excluded households: trip frequency (selection check).
household_trips <- baskets %>% count(household_id, name = "total_trips")
included_hh <- unique(primary_sample$household_id)
selection_check <- household_trips %>%
  filter(household_id %in% unique(redemption_baskets$household_id)) %>%
  mutate(in_primary = household_id %in% included_hh) %>%
  group_by(in_primary) %>%
  summarise(households = n(), median_total_trips = median(total_trips),
            .groups = "drop")

print(selection_check)

# Seasonality of the primary sample.
seasonality <- primary_sample %>%
  mutate(month = format(redemption_date, "%Y-%m")) %>%
  count(month, name = "redemption_baskets")

print(seasonality)

# Egg case study retention in primary sample.
egg_in_primary <- unique_matches %>%
  filter(campaign_id == "12", coupon_upc == "10000089073") %>%
  semi_join(primary_sample, by = "basket_id") %>%
  nrow()
cat("Egg uniquely matched baskets in primary sample:", egg_in_primary, "\n")

# ----------------------------------------
# 7. SAVE FEASIBILITY OUTPUTS
# ----------------------------------------

write.csv(coverage_by_breadth, "outputs/phase5b_coverage_by_breadth.csv",
          row.names = FALSE)
write.csv(eligibility, "outputs/phase5b_eligibility.csv", row.names = FALSE)
write.csv(attrition, "outputs/phase5b_attrition.csv", row.names = FALSE)
write.csv(stop_checks, "outputs/phase5b_stop_checks.csv", row.names = FALSE)
write.csv(selection_check, "outputs/phase5b_selection_check.csv",
          row.names = FALSE)
write.csv(seasonality, "outputs/phase5b_seasonality.csv", row.names = FALSE)
saveRDS(list(redemptions_classified = redemptions_classified,
             redemption_baskets = redemption_baskets,
             primary_sample = primary_sample,
             baskets = baskets,
             qualifying_baskets = qualifying_baskets,
             unique_matches = unique_matches),
        "outputs/phase5b_datasets.rds")

cat("Phase 5B feasibility complete. No headline results computed.\n")

# ----------------------------------------
# 8. PHASE 5C — RESTRICTED PRIMARY SAMPLE (Option A)
# ----------------------------------------
# Primary: uniquely matched focused coupons (breadth <= 100), excluding
# baskets whose household-date also has unresolved (ambiguous/no-match) or
# broad redemption events, where coupon-item spending cannot be separated.

library(ggplot2)
set.seed(20261218)

event_flags <- redemptions_classified %>%
  group_by(household_id, redemption_date) %>%
  summarise(
    any_unresolved = any(match_status != "unique match"),
    any_broad_unique = any(match_status == "unique match" & breadth > 100),
    n_events = n(),
    .groups = "drop"
  )

primary_restricted <- primary_sample %>%
  left_join(event_flags, by = c("household_id", "redemption_date")) %>%
  filter(!any_unresolved, !any_broad_unique)

cat("Restricted primary baskets:", nrow(primary_restricted),
    "households:", n_distinct(primary_restricted$household_id), "\n")
stopifnot(nrow(primary_restricted) >= 75,
          n_distinct(primary_restricted$household_id) >= 50)

# Breadth group per basket (max breadth among its uniquely matched events).
basket_breadth <- unique_matches %>%
  left_join(redemptions_classified %>%
              select(household_id, campaign_id, coupon_upc, redemption_date,
                     breadth),
            by = c("household_id", "campaign_id", "coupon_upc",
                   "redemption_date")) %>%
  group_by(basket_id) %>%
  summarise(max_breadth = max(breadth), .groups = "drop") %>%
  mutate(breadth_group = case_when(max_breadth <= 20 ~ "narrow",
                                   max_breadth <= 100 ~ "medium",
                                   TRUE ~ "broad"))

# ----------------------------------------
# 9. BASELINE COMPARISON ENGINE
# ----------------------------------------
# Per redemption basket: baseline = median qualifying-trip outcome for the
# same household in the pre-redemption window. Household aggregation:
# median of that household's basket-level differences. Primary estimand:
# median across households. Inference: household cluster bootstrap of the
# household-level median; Wilcoxon signed-rank and sign test on household
# differences as supporting paired inference.

compute_differences <- function(sample, window_days = 90, min_trips = 5,
                                baseline_pool = qualifying_baskets,
                                outcome = c("non_coupon", "total", "lines")) {
  outcome <- match.arg(outcome)
  pairs <- sample %>%
    select(basket_id, household_id, redemption_date, non_coupon_sales,
           basket_sales, product_lines) %>%
    inner_join(baseline_pool %>%
                 select(household_id, base_basket = basket_id,
                        transaction_date, base_sales = basket_sales,
                        base_lines = product_lines),
               by = "household_id", relationship = "many-to-many") %>%
    filter(transaction_date >= redemption_date - window_days,
           transaction_date < redemption_date)
  base <- pairs %>%
    group_by(basket_id) %>%
    summarise(baseline_trips = n(),
              baseline_median_sales = median(base_sales),
              baseline_median_lines = median(base_lines),
              .groups = "drop")
  sample %>%
    select(basket_id, household_id, redemption_date, non_coupon_sales,
           basket_sales, product_lines) %>%
    left_join(base, by = "basket_id") %>%
    mutate(baseline_trips = coalesce(baseline_trips, 0L)) %>%
    filter(baseline_trips >= min_trips) %>%
    mutate(
      redemption_value = if (outcome == "non_coupon") non_coupon_sales
                         else if (outcome == "total") basket_sales
                         else as.numeric(product_lines),
      baseline_value = if (outcome == "lines") baseline_median_lines
                       else baseline_median_sales,
      difference = redemption_value - baseline_value,
      ratio = redemption_value / baseline_value
    )
}

summarise_spec <- function(diffs, label) {
  hh <- diffs %>%
    group_by(household_id) %>%
    summarise(hh_median_diff = median(difference), .groups = "drop")
  boot <- replicate(2000, median(sample(hh$hh_median_diff, replace = TRUE)))
  wil <- suppressWarnings(wilcox.test(hh$hh_median_diff, mu = 0))
  sgn <- binom.test(sum(hh$hh_median_diff > 0),
                    sum(hh$hh_median_diff != 0), p = 0.5)
  tibble(
    specification = label,
    baskets = nrow(diffs),
    households = nrow(hh),
    median_household_diff = median(hh$hh_median_diff),
    ci_low = quantile(boot, 0.025),
    ci_high = quantile(boot, 0.975),
    median_basket_diff = median(diffs$difference),
    median_ratio = median(diffs$ratio),
    share_positive_households = mean(hh$hh_median_diff > 0),
    wilcoxon_p = wil$p.value,
    sign_test_p = sgn$p.value
  )
}

primary_diffs <- compute_differences(primary_restricted)
results <- bind_rows(
  summarise_spec(primary_diffs, "PRIMARY: focused clean, 90d, >=5, non-coupon"),
  summarise_spec(compute_differences(primary_sample),
                 "Sensitivity: broad-inclusive 631"),
  summarise_spec(compute_differences(
    primary_restricted %>% left_join(basket_breadth, by = "basket_id") %>%
      filter(breadth_group == "narrow")), "Narrow only (clean)"),
  summarise_spec(compute_differences(
    primary_restricted %>% left_join(basket_breadth, by = "basket_id") %>%
      filter(breadth_group == "medium")), "Medium only (clean)"),
  summarise_spec(compute_differences(
    primary_sample %>% left_join(basket_breadth, by = "basket_id") %>%
      filter(breadth_group == "broad")),
    "Broad subgroup (exploratory, heavily selected)"),
  summarise_spec(compute_differences(primary_restricted, window_days = 30),
                 "Sensitivity: 30-day window"),
  summarise_spec(compute_differences(primary_restricted, window_days = 60),
                 "Sensitivity: 60-day window"),
  summarise_spec(compute_differences(primary_restricted, window_days = 180),
                 "Sensitivity: 180-day window"),
  summarise_spec(compute_differences(primary_restricted, window_days = 365),
                 "Sensitivity: 365-day window"),
  summarise_spec(compute_differences(primary_restricted, min_trips = 3),
                 "Sensitivity: >=3 baseline trips"),
  summarise_spec(compute_differences(primary_restricted, min_trips = 10),
                 "Sensitivity: >=10 baseline trips"),
  summarise_spec(compute_differences(primary_restricted, outcome = "total"),
                 "Secondary outcome: total basket sales"),
  summarise_spec(compute_differences(primary_restricted, outcome = "lines"),
                 "Secondary outcome: product lines"),
  summarise_spec(compute_differences(
    primary_restricted,
    baseline_pool = qualifying_baskets %>% filter(!any_coupon_discount)),
    "Sensitivity: baseline excl. coupon-discount baskets")
)

# Symmetrical sensitivity: exclude promoted products from BOTH sides.
sym_diffs <- primary_restricted %>%
  select(basket_id, household_id, redemption_date, non_coupon_sales) %>%
  rowwise() %>%
  mutate(baseline_value = {
    bid <- basket_id; hid <- household_id; rdate <- redemption_date
    promoted <- unique_matches %>%
      filter(basket_id == bid) %>%
      distinct(campaign_id, coupon_upc) %>%
      inner_join(coupons %>% distinct(campaign_id, coupon_upc, product_id),
                 by = c("campaign_id", "coupon_upc")) %>%
      pull(product_id) %>% unique()
    base_ids <- qualifying_baskets %>%
      filter(household_id == hid,
             transaction_date >= rdate - 90,
             transaction_date < rdate) %>%
      pull(basket_id)
    remaining <- transactions %>%
      filter(basket_id %in% base_ids, !product_id %in% promoted) %>%
      group_by(basket_id) %>%
      summarise(s = sum(sales_value, na.rm = TRUE), .groups = "drop")
    tibble(basket_id = base_ids) %>%
      left_join(remaining, by = "basket_id") %>%
      mutate(s = coalesce(s, 0)) %>%
      pull(s) %>% median()
  }) %>%
  ungroup() %>%
  mutate(difference = non_coupon_sales - baseline_value,
         ratio = non_coupon_sales / baseline_value)

results <- bind_rows(results, summarise_spec(
  sym_diffs, "Sensitivity: symmetrical (promoted excl. both sides)"))

print(results, width = Inf)
write.csv(results, "outputs/phase5c_results.csv", row.names = FALSE)
write.csv(primary_diffs, "outputs/phase5c_primary_differences.csv",
          row.names = FALSE)

# Egg case study within restricted primary.
egg_baskets <- unique_matches %>%
  filter(campaign_id == "12", coupon_upc == "10000089073") %>%
  pull(basket_id)
print(primary_diffs %>% filter(basket_id %in% egg_baskets) %>%
        select(basket_id, household_id, redemption_date, non_coupon_sales,
               baseline_value, difference, ratio))

# Seasonality of restricted primary.
print(primary_restricted %>%
        mutate(month = format(redemption_date, "%Y-%m")) %>%
        count(month, name = "baskets"))

# ----------------------------------------
# 10. FIGURES
# ----------------------------------------

dir.create("figures", showWarnings = FALSE)

p1 <- ggplot(coverage_by_breadth,
             aes(x = breadth_band, y = unique_coverage)) +
  geom_col(fill = "steelblue") +
  scale_y_continuous(labels = scales::percent) +
  labs(title = "Unique-match coverage collapses for broad coupons",
       x = "Coupon breadth (eligible products)",
       y = "Share uniquely matched") +
  theme_minimal()
ggsave("figures/coverage_by_breadth.svg", p1, width = 7, height = 4.5)

hh_diffs <- primary_diffs %>%
  group_by(household_id) %>%
  summarise(hh_median_diff = median(difference), .groups = "drop")
p2 <- ggplot(hh_diffs, aes(x = hh_median_diff)) +
  geom_histogram(bins = 30, fill = "steelblue") +
  geom_vline(xintercept = 0, linetype = "dashed") +
  geom_vline(xintercept = median(hh_diffs$hh_median_diff),
             colour = "darkred") +
  labs(title = "Household-level basket difference (focused clean primary)",
       subtitle = "Red line = median household difference; dashed = no difference",
       x = "Median difference vs household baseline ($)", y = "Households") +
  theme_minimal()
ggsave("figures/household_difference_distribution.svg", p2,
       width = 7, height = 4.5)

p3 <- ggplot(primary_diffs, aes(x = baseline_value, y = non_coupon_sales)) +
  geom_point(alpha = 0.5) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed") +
  labs(title = "Redemption basket vs household baseline",
       subtitle = "Non-coupon sales vs median qualifying-trip sales (90-day)",
       x = "Household baseline median ($)",
       y = "Redemption basket non-coupon sales ($)") +
  theme_minimal()
ggsave("figures/redemption_vs_baseline.svg", p3, width = 7, height = 4.5)

cat("Phase 5C complete.\n")

# ----------------------------------------
# 11. PHASE 6 VALIDATION CHECKS
# ----------------------------------------

# 11.1 Reconcile 631 -> 331
recon <- primary_sample %>%
  left_join(event_flags, by = c("household_id", "redemption_date")) %>%
  mutate(category = case_when(
    !any_unresolved & !any_broad_unique ~ "retained",
    any_unresolved & any_broad_unique ~ "excluded: broad + unresolved",
    any_broad_unique ~ "excluded: broad only",
    TRUE ~ "excluded: unresolved only"))
print(count(recon, category))
retained_excluded <- recon %>%
  left_join(primary_diffs %>% select(basket_id, baseline_value, difference),
            by = "basket_id") %>%
  group_by(retained = category == "retained") %>%
  summarise(baskets = n(), households = n_distinct(household_id),
            median_basket_sales = median(basket_sales),
            median_non_coupon = median(non_coupon_sales),
            median_baseline_trips = median(baseline_trips),
            .groups = "drop")
print(retained_excluded)
write.csv(retained_excluded, "outputs/phase6_retained_vs_excluded.csv",
          row.names = FALSE)

# 11.2 Bootstrap 10,000 resamples, percentile CI, fixed seed
hh_primary <- primary_diffs %>%
  group_by(household_id) %>%
  summarise(hh_median_diff = median(difference), .groups = "drop")
set.seed(20261218)
boot10k <- replicate(10000, median(sample(hh_primary$hh_median_diff,
                                          replace = TRUE)))
cat("Bootstrap 10k percentile CI:",
    quantile(boot10k, c(0.025, 0.5, 0.975)), "\n")

# 11.3 +/-1-day alignment sensitivity
tx_pm1 <- transactions %>%
  inner_join(redemptions %>% select(household_id, campaign_id, coupon_upc,
                                    redemption_date),
             by = "household_id", relationship = "many-to-many") %>%
  filter(abs(as.integer(transaction_date - redemption_date)) <= 1) %>%
  inner_join(coupons %>% distinct(campaign_id, coupon_upc, product_id),
             by = c("campaign_id", "coupon_upc", "product_id"))
pm1_summary <- tx_pm1 %>%
  group_by(household_id, campaign_id, coupon_upc, redemption_date) %>%
  summarise(candidate_lines = n(), .groups = "drop")
pm1_classified <- redemptions %>%
  left_join(pm1_summary, by = c("household_id", "campaign_id", "coupon_upc",
                                "redemption_date")) %>%
  mutate(candidate_lines = coalesce(candidate_lines, 0L),
         match_status = case_when(candidate_lines == 0 ~ "no match",
                                  candidate_lines == 1 ~ "unique match",
                                  TRUE ~ "ambiguous"))
print(pm1_classified %>% group_by(breadth_band, match_status) %>%
        summarise(n = n(), .groups = "drop"))
pm1_unique <- tx_pm1 %>%
  semi_join(pm1_classified %>% filter(match_status == "unique match"),
            by = c("household_id", "campaign_id", "coupon_upc",
                   "redemption_date"))
pm1_baskets <- pm1_unique %>%
  # A transaction line uniquely matched to two events in the same basket is
  # counted once in coupon-item sales (no double subtraction).
  distinct(basket_id, household_id, redemption_date, product_id,
           transaction_timestamp, sales_value) %>%
  group_by(basket_id, household_id, redemption_date) %>%
  summarise(coupon_item_sales = sum(sales_value, na.rm = TRUE),
            .groups = "drop") %>%
  left_join(baskets %>% select(basket_id, basket_sales, product_lines),
            by = "basket_id") %>%
  mutate(non_coupon_sales = basket_sales - coupon_item_sales)
pm1_flags <- pm1_classified %>%
  group_by(household_id, redemption_date) %>%
  summarise(any_unresolved = any(match_status != "unique match"),
            any_broad_unique = any(match_status == "unique match" &
                                     breadth > 100),
            .groups = "drop")
pm1_sample <- pm1_baskets %>%
  left_join(pm1_flags, by = c("household_id", "redemption_date")) %>%
  filter(!any_unresolved, !any_broad_unique)
print(summarise_spec(compute_differences(pm1_sample),
                     "Sensitivity: +/-1-day alignment, focused clean"))

# 11.4 Month differences + excluding Nov-Dec
month_diffs <- primary_diffs %>%
  mutate(month = format(redemption_date, "%Y-%m")) %>%
  group_by(month) %>%
  summarise(baskets = n(), households = n_distinct(household_id),
            median_basket_diff = median(difference), .groups = "drop")
print(month_diffs)
write.csv(month_diffs, "outputs/phase6_month_differences.csv",
          row.names = FALSE)
print(summarise_spec(
  primary_diffs %>% filter(!format(redemption_date, "%m") %in% c("11", "12")),
  "Sensitivity: excluding November-December"))

# 11.5 Household-level test diagnostics
cat("Household diffs: n =", nrow(hh_primary),
    " zeros =", sum(hh_primary$hh_median_diff == 0),
    " tied values =", sum(duplicated(hh_primary$hh_median_diff)),
    " skewness =", mean((hh_primary$hh_median_diff -
      mean(hh_primary$hh_median_diff))^3) /
      sd(hh_primary$hh_median_diff)^3, "\n")
print(summary(hh_primary$hh_median_diff))
cat("Phase 6 validation checks complete.\n")

# 11.6 Household overlap retained vs excluded
retained_hh <- unique(recon$household_id[recon$category == "retained"])
excluded_hh <- unique(recon$household_id[recon$category != "retained"])
cat("Household overlap: retained", length(retained_hh),
    "excluded", length(excluded_hh),
    "intersection", length(intersect(retained_hh, excluded_hh)),
    "retained-only", length(setdiff(retained_hh, excluded_hh)),
    "excluded-only", length(setdiff(excluded_hh, retained_hh)), "\n")

# 11.7 +/-1-day candidate-line reuse across events
line_key <- paste(tx_pm1$basket_id, tx_pm1$product_id,
                  tx_pm1$transaction_timestamp)
events_per_line <- tapply(paste(tx_pm1$household_id, tx_pm1$campaign_id,
                                tx_pm1$coupon_upc, tx_pm1$redemption_date),
                          line_key, function(x) length(unique(x)))
cat("PM1 candidate lines:", length(events_per_line),
    " lines candidate for >1 event:", sum(events_per_line > 1), "\n")
unique_line_key <- paste(pm1_unique$basket_id, pm1_unique$product_id,
                         pm1_unique$transaction_timestamp)
cat("PM1 unique-match lines reused across events:",
    sum(duplicated(unique_line_key)), "\n")
cat("PM1 unique matches by day offset:\n")
print(table(as.integer(pm1_unique$transaction_date -
                         pm1_unique$redemption_date)))
