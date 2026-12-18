# Phase 5C results — for Phase 6 validation (2026-12-18)

Script: `notebooks/02_basket_baseline.R`; tables in `outputs/phase5c_*.csv`;
figures in `figures/`. README not updated pending Phase 6.

## Restricted primary sample (Option A)
From 631 baseline-eligible baskets, excluding baskets with broad uniquely
matched redemptions or any unresolved (ambiguous/no-match) redemption event
on the household-date leaves **331 baskets from 192 households** — above the
50-household / 75-basket safeguards. Narrow 133 baskets, medium 198.
Egg case study: 5 of 8 baskets remain in the restricted primary.

## Primary result
Median household-level difference: **+$30.03** (household cluster bootstrap
95% CI $17.56–$39.20; 2,000 resamples, seed 20261218). Median basket-level
difference +$28.57; median ratio 1.91. 77.6% of households positive.
Wilcoxon signed-rank p ≈ 1.1e-21; sign test p ≈ 6.9e-15.

Median redemption-basket non-coupon sales $63.05 vs. median household
baseline $27.83. Redemption trips look like large stock-up trips relative to
the same households' typical (often small fill-in) trips — this timing/trip-type
selection is the leading alternative explanation and must accompany any claim.

## Sensitivity summary (median household difference)
| Specification | Baskets | Households | Median diff | 95% CI |
|---|---:|---:|---:|---|
| Primary focused clean | 331 | 192 | $30.03 | 17.56–39.20 |
| Broad-inclusive | 631 | 295 | $38.84 | 34.09–45.09 |
| Narrow only | 133 | 100 | $25.60 | 15.35–43.23 |
| Medium only | 198 | 135 | $30.84 | 18.86–42.21 |
| Broad (exploratory) | 85 | 76 | $35.93 | 31.87–57.19 |
| 30-day window | 263 | 152 | $28.57 | 18.45–42.63 |
| 60-day window | 325 | 187 | $29.88 | 19.30–37.35 |
| 180-day window | 331 | 192 | $30.28 | 20.47–39.59 |
| 365-day window | 331 | 192 | $31.94 | 21.07–37.51 |
| ≥10 baseline trips | 308 | 176 | $28.59 | 16.14–38.96 |
| Total sales outcome | 331 | 192 | $34.48 | 22.55–46.09 |
| Product lines outcome | 331 | 192 | +14 lines | 11.75–18.75 |
| Baseline excl. coupon-discount | 325 | 189 | $32.52 | 22.79–40.92 |
| Symmetrical (promoted excl. both) | 331 | 192 | $30.12 | 17.06–38.96 |

All specifications agree in sign and rough magnitude; the conservative and
symmetrical estimates are nearly identical ($30.03 vs. $30.12), so outcome
asymmetry is not driving the result. Broad-inclusive is larger, consistent
with broad baskets being bigger trips and/or selection.

## Interpretation limits
Conclusions apply only to successfully matched focused-offer redemption
baskets satisfying eligibility rules. This is an observed spending
association, not causal incremental spending or profit: households may
redeem on planned stock-up trips, campaigns are targeted, and baseline
medians include small fill-in trips. Seasonality: restricted baskets
concentrate in Nov (62), Aug (52), Dec (48), May (42).

## R implementation walkthrough
1. **Matching** — transaction lines on redemption household-dates are joined
   to redemption events, then to the deduplicated `coupons` eligibility table
   on campaign/coupon/product. Candidate-line count classifies each event as
   no match / unique / ambiguous. Assertions check row counts at each join so
   many-to-many joins cannot silently multiply spending.
2. **Deduplication** — uniquely matched events are grouped by `basket_id`;
   coupon-item sales are summed across matched events and subtracted once.
3. **Baseline** — qualifying baskets are all household baskets on dates with
   no redemption record (`anti_join`); for each redemption basket, qualifying
   trips in the prior window are joined and their median sales taken.
4. **Aggregation** — basket differences → median within household → median
   across households (primary estimand), so frequent redeemers cannot
   dominate.
5. **Inference** — bootstrap resamples households (the independent unit),
   not baskets; Wilcoxon/sign tests run on household-level differences.
6. **Symmetrical check** — promoted product sets per basket are removed from
   baseline basket lines before taking the baseline median.
