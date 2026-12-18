# Complete Journey — methodology brief (pre-implementation, for Eric + ChatGPT review)

Status: Phases 1–4 of the agreed workflow. No new code until methodology is approved.
Existing work: `notebooks/01_data_inventory.R` (822 lines) — data inventory/quality,
coupon eligibility/breadth vs. redemption, campaign-normalized rates, product
profiling, redemption-to-purchase matching prototype, egg-coupon basket case study.
README is already recruiter-ready; no visualizations or committed outputs yet.

## Phase 1 — Business problem (already established)
Which promotional strategies generate lasting customer value rather than merely
encouraging temporary discounted purchases?

## Phase 2 — Next-stage research questions & hypotheses
The open question from the egg case study: redemption baskets averaged ~$133 with
the coupon item under $1 — but were those trips unusually valuable for those
households, or just their normal big shops?

- H1: Redemption baskets are larger than the same household's typical basket
  (basket halo association).
- H2: The halo is stronger for focused/relevant offers than broad offers.
- H3: Households redeeming a coupon show elevated repeat purchasing of the
  promoted category afterward (retention, later stage).

## Phase 3 — Data (already identified)
completejourney package: transactions (1.47M lines), baskets, campaigns,
coupon eligibility, redemptions (2,102), product metadata, demographics subset.
Known limits: observational targeting, campaign assignment ≠ coupon exposure,
attribution ambiguity for broad coupons, demographics for only 801 households.

## Phase 4 — Methodology options (decision needed before coding)

### Option A — Within-household baseline comparison (recommended primary)
For each uniquely matched redemption basket, compare its non-coupon sales to the
same household's median non-redemption basket. Summarize the distribution of
ratios/differences; bootstrap confidence interval and Wilcoxon signed-rank as
supporting inference. Each household is its own control, which removes
between-household spending-level confounding — the biggest threat here.
Sensitivity: ±1-day redemption-date alignment; egg-only vs. all uniquely
matched redemptions; sales vs. product lines as outcome.

### Option B — Redeemers vs. targeted non-redeemers
Compare basket outcomes between households who redeemed and targeted households
who did not. Simpler to explain, but selection bias is severe: redeemers likely
differ before the coupon. Useful only as a secondary descriptive contrast.

### Option C — Regression / household fixed effects
Model basket sales with household fixed effects and a redemption indicator.
More machinery, similar identification to A, harder to explain in a portfolio
README. Park unless A shows a signal worth modeling.

Recommendation: A primary, B as a clearly-labeled descriptive contrast, C parked.
Descriptive/diagnostic analytics — no ML, for the same reason as Costco: the
question is "were these trips unusual?", not prediction.

### Visualization plan (ggplot2, first figures for this repo)
1. Coupon breadth vs. campaign-normalized redemption rate (log breadth axis).
2. Redemption-basket vs. household-baseline ratio distribution (histogram +
   median line) — the halo chart.
3. Basket composition: coupon item vs. rest of basket (egg case study, expanded).

### Validation checks to build in
Join cardinality assertions, duplicate basket/household checks, match-coverage
reporting by coupon breadth, and explicit exclusion counts at each step
(redemptions → matched → uniquely matched → analyzed).

## Decisions for Eric (+ ChatGPT) before implementation
1. Baseline window: household's full-year median, or pre-redemption trips only?
   (Full-year is simpler; pre-period avoids post-treatment contamination.)
2. Minimum household trip count to include a baseline (e.g. ≥5 non-redemption trips)?
3. Scope: egg coupon only (clean, small n=8) or all uniquely matched redemptions
   (larger n, more attribution risk)?
4. Primary outcome: non-coupon basket sales, total basket sales, or product lines?

---

## v2 — ChatGPT review outcome (2026-12-17, pending Eric's final approval)

Option A approved in principle. Primary research question: *Are coupon
redemption baskets unusually large relative to the same household's historical
shopping behavior?*

### Agreed decisions
1. **Baseline:** 90-day pre-redemption window primary; alternative windows and
   full-year baseline as sensitivity.
2. **Minimum trips:** ≥5 qualifying non-redemption trips; sensitivity at 3 and
   10, with sample attrition reported at each threshold.
3. **Scope:** all uniquely matched redemptions; egg coupon retained as separate
   case study. Matching coverage and exclusions reported by coupon breadth.
4. **Outcome:** non-coupon-item basket sales primary; total sales and product
   lines secondary. Multiple-coupon handling defined explicitly (below);
   baseline and redemption outcomes kept comparable.

### Additional requirements
- Deduplicate redemption baskets: a basket with multiple redemptions counts
  once; all uniquely matched coupon-item lines are excluded from its outcome.
- Baseline outcome definition: total sales of non-redemption trips (no coupon
  item to exclude), compared against redemption-basket non-coupon sales — a
  conservative comparison, stated explicitly in outputs.
- Absolute dollar difference primary; ratio/percentage supplementary.
- Basket-level and household-level summaries both reported.
- Bootstrap resampling at household level (cluster bootstrap) for repeated
  observations; paired inference on household-aggregated differences
  (Wilcoxon with assumption check; sign test if symmetry fails).
- Examine seasonality, baseline availability, differential match coverage.
- Coupon breadth treated as breadth, not automatically customer relevance.
- H3 retention and fixed-effects regression deferred to later stages.
- No causal interpretation: halo = association, not incremental spending/profit.

## Phase 4.5 — Failure modes & validation criteria (approved)
What would make this method wrong, stated before implementation:
1. **Attribution failure:** broad coupons match many candidate lines; "uniquely
   matched" selection may systematically exclude broad offers, biasing scope.
   *Validation:* match coverage by breadth group; if coverage collapses for
   broad coupons, conclusions restricted to focused offers.
2. **Baseline contamination / timing:** households may time big shops around
   coupons (stock-up trips), inflating redemption baskets independent of halo.
   *Validation:* pre-window baseline only; sensitivity across windows;
   seasonality check by redemption month.
3. **Selection on baseline availability:** ≥5-trip rule may drop light shoppers,
   skewing toward heavy households. *Validation:* attrition table at 3/5/10;
   compare included vs. excluded household trip frequency.
4. **Repeated-observation dependence:** households with many redemptions
   dominate basket-level stats. *Validation:* household-level aggregation +
   cluster bootstrap; report both levels.
5. **Outcome-definition asymmetry:** baseline total vs. redemption non-coupon
   sales. *Validation:* secondary outcomes (total sales, lines) must tell a
   consistent story; divergence reported, not hidden.
6. **Join duplication:** many-to-many joins (redemptions × eligible products ×
   transactions) can multiply spending. *Validation:* cardinality assertions
   and basket-count reconciliation at every step; deduplicated basket count
   must equal distinct basket_ids.
7. **Date misalignment:** redemption date ≠ transaction date for some records.
   *Validation:* ±1-day sensitivity; match-rate change reported.

Stop/flag criteria: if uniquely matched sample after baseline rules is too
small for stable household-level inference, or match coverage differs
dramatically by breadth, implementation pauses and reports back before
producing headline statistics.

## Implementation checklist (after Eric's final approval — no code before)
- [ ] New script `notebooks/02_basket_baseline.R` (01 remains exploration log)
- [ ] Attrition/coverage tables first, headline stats second
- [ ] Primary spec + all agreed sensitivities
- [ ] ggplot2 figures: breadth vs. normalized redemption; halo difference
      distribution; basket composition
- [ ] Results summary for Eric + ChatGPT validation (Phase 6) before README update

## v3 — Refinements from ChatGPT follow-up (2026-12-17, pending Eric approval)
1. **Primary estimand:** median household-level dollar difference (typical
   redeeming household), so frequent redeemers do not dominate. Basket-level
   summaries secondary.
2. **Symmetrical sensitivity:** exclude matched promoted products from both
   redemption and baseline baskets, alongside the conservative primary
   comparison (asymmetry disclosed). Feasibility: eligible product sets are
   already constructed in 01_data_inventory.R section 8.
3. **Non-redemption trip definition:** a basket qualifies for baseline only if
   the household has *no* redemption record on that date (matched, unmatched,
   or ambiguous) and it is not a redemption basket. Ambiguous redemption
   events never silently enter the control group. Sensitivity: additionally
   exclude baseline baskets with any coupon discount recorded.
4. **Numeric stop/flag thresholds (provisional, set before seeing results):**
   - Pause and report if primary sample < 50 households or < 75 baskets.
   - Pause and report if > 60% of uniquely matched redemptions are lost to
     baseline-eligibility rules.
   - Restrict conclusions to focused offers if unique-match coverage for broad
     coupons (>100 eligible products) is < 40%, or > 25 percentage points
     below narrow coupons (≤20 eligible products).
   - If symmetrical and conservative specifications disagree in sign, report
     both as co-primary and do not headline a halo.
5. **Feasibility note:** R is not installed on Feigz's VM yet; implementation
   will require installing R + completejourney/dplyr/ggplot2 (or Eric running
   locally). Dataset download via get_transactions() needs internet.
6. Eric has outstanding assessments (Costco Lesson 1; Complete Journey
   methodology review) and will answer later — no rush to approve
   implementation; learning takes priority over speed.
