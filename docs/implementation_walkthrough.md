# Implementation walkthrough — for Eric

How `notebooks/02_basket_baseline.R` works, and why each choice was made.

## The analytical idea in one paragraph
Comparing redeemers with non-redeemers confounds coupon effects with who
shops big. Comparing each household with itself removes stable household
differences. The remaining threat is *when* redemption happens: if coupons
are redeemed on planned large trips, baskets will look big even if the coupon
caused nothing. That is why the result is reported as an association
consistent with redemption during larger trips, not incremental spending.

## Major R operations
- **Joins with intent.** `semi_join` filters without duplicating rows;
  `anti_join` finds non-matches (qualifying baseline trips = baskets on dates
  with no redemption record); `inner_join` attaches eligibility. Join order
  matters for size: transaction lines on redemption dates first, then
  eligibility, keeps intermediate tables small.
- **Cardinality assertions.** `stopifnot()` checks after joins (event counts,
  basket counts, one household/date per basket) turn silent many-to-many
  duplication — the classic way basket spending gets multiplied — into loud
  failures.
- **Grouping as the unit-of-analysis tool.** `group_by(basket_id)` deduplicates
  multi-coupon baskets; `group_by(household_id)` aggregates to the household
  level before the overall median, so frequent redeemers cannot dominate.
- **Median, not mean.** Basket spending is right-skewed; medians describe the
  typical trip/household and resist a few huge baskets.
- **Cluster bootstrap.** Households are the independent unit, so resampling
  draws households (with their household-level summary), not baskets.
  Percentile interval from 10,000 resamples, fixed seed for reproducibility.
- **Supporting tests.** Wilcoxon signed-rank assumes symmetric differences
  (ours are skewed, so it is supporting only); the sign test assumes almost
  nothing and agrees.

## Methodological decisions to be able to defend
1. **90-day pre-redemption baseline** — recent behavior, no post-treatment
   contamination; 30–365-day sensitivities barely move the estimate.
2. **≥5 qualifying trips** — a stable household median; ≥3/≥10 sensitivities
   agree.
3. **Unique matches only, focused offers primary** — broad coupons match
   ambiguously (16.2% unique coverage); including them would import
   attribution error. Predefined stop criteria forced this restriction
   before headline results were seen.
4. **Non-coupon outcome, conservative asymmetry** — baseline keeps all
   spending, redemption basket excludes coupon items, biasing *against*
   finding a difference; the symmetrical check ($30.12 vs. $30.03) shows the
   asymmetry is immaterial here.
5. **Mixed baskets excluded** — if a household-date has unresolved redemption
   events, coupon-item spending cannot be separated reliably.

## What would change the conclusion
A randomized coupon holdout, or a design comparing redemption trips with
matched non-redemption large trips, could separate trip selection from
incremental spending. Retention/repeat-purchase analysis is the next stage
for long-term value; profitability needs product costs and campaign spend,
which this dataset does not contain.
