# Phase 5B feasibility report — Complete Journey basket baseline (2026-12-18)

Script: `notebooks/02_basket_baseline.R` (outputs in `outputs/phase5b_*.csv`).
No headline halo results were computed in this checkpoint.

## Attrition
| Stage | n |
|---|---:|
| Recorded redemption events | 2,102 |
| Any candidate match | 1,594 |
| Uniquely matched redemptions | 972 |
| Deduplicated redemption baskets | 648 |
| Primary sample (90-day window, ≥5 qualifying baseline trips) | 631 |
| Households in primary sample | 295 |

Multi-coupon baskets are common: 453 baskets have 1 uniquely matched
redemption, 121 have 2, 48 have 3, and 26 have 4–10. Deduplication matters —
counting redemptions instead of baskets would overstate the sample by 50%.

## Match coverage by coupon breadth
| Band | Redemptions | No match | Unique | Ambiguous | Unique coverage |
|---|---:|---:|---:|---:|---:|
| Narrow (≤20 products) | 617 | 187 | 386 | 44 | 62.6% |
| Medium (21–100) | 923 | 235 | 495 | 193 | 53.6% |
| Broad (>100) | 562 | 86 | 91 | 385 | 16.2% |

## Baseline eligibility
Baskets meeting trip minimums by window: at 90 days, 644 baskets have ≥3
qualifying trips, 631 have ≥5, 578 have ≥10. Baseline rules remove only
2.6% of deduplicated baskets. Median qualifying baseline trips in the
primary sample: 24. All 8 egg-coupon baskets survive into the primary sample.

Included households shop far more often than the 8 excluded households
(median 94 vs. 36.5 total trips), but exclusion is tiny; the bigger selection
is upstream, at unique matching.

Primary-sample redemption baskets concentrate in campaign months
(Nov 137, Aug 124, May 87, Dec 87 of 631), so seasonality must be reported
with results.

## Stop criteria
| Criterion | Observed | Pass |
|---|---:|---|
| Primary households ≥ 50 | 295 | ✅ |
| Primary baskets ≥ 75 | 631 | ✅ |
| Baseline-rule loss ≤ 60% | 2.6% | ✅ |
| Broad unique-match coverage ≥ 40% | 16.2% | ❌ |
| Broad within 25pp of narrow | 46.4pp gap | ❌ |

## Consequence and decision needed before Phase 5C
The broad-coupon criteria fail exactly as the failure-mode analysis
predicted: broad offers usually match ambiguously (385 of 562), so the 91
uniquely matched broad redemptions are a heavily selected subset. Per brief
v3, conclusions must be restricted to focused offers. Two ways to implement:

- **A (recommended):** Primary analysis sample = baskets whose uniquely
  matched redemptions are all breadth ≤100 (546 of 631 baskets); broad-inclusive
  sample reported as sensitivity only.
- **B:** Keep all 631 baskets as primary, scope conclusions to focused offers,
  and report broad subgroup as exploratory.

## Data notes
- `coupons` contains duplicate campaign/coupon/product rows; deduplicated
  before matching to avoid join multiplication.
- A basket always belongs to one household on one date (asserted).
- Redemption events are unique on household/campaign/coupon/date (asserted).
