# Phase 6 validation checks (2026-12-18)

All checks are validation exercises; the primary methodology is unchanged.

## 1. Reconciliation 631 → 331
| Category | Baskets |
|---|---:|
| Retained (clean focused) | 331 |
| Excluded: unresolved events only | 215 |
| Excluded: broad + unresolved | 48 |
| Excluded: broad only | 37 |

Excluded baskets are larger (median basket sales $98.90 vs. $67.80 retained;
median non-coupon $93.40 vs. $63.05), consistent with mixed/multi-coupon
trips being bigger shopping trips. Both groups span 192 households — the
restriction removes baskets, not a distinct household population.

## 2. Bootstrap with 10,000 resamples
Percentile interval, household resampling, seed 20261218:
95% CI **$17.24–$39.20**, vs. $17.56–$39.20 at 2,000 resamples.
Materially identical.

## 3. ±1-day date-alignment sensitivity
Allowing eligible purchases within one day of the recorded redemption date:
unique matches rise (narrow 386→439, medium 495→578, broad 91→100) while
ambiguity also rises (broad ambiguous 385→443). Rebuilt clean focused sample:
374 baskets, 210 households, median household difference **+$28.20**
(CI $16.7–$35.6). Date misalignment is not driving the primary result.

## 4. Seasonality
Median basket difference is positive in every month with ≥6 baskets
(range +$8.61 in May to +$64.60 in July; Nov +$16.00, Dec +$33.10).
Excluding November–December: 221 baskets, 147 households, median household
difference **+$31.00** (CI $17.2–$41.0). Holiday concentration is not
driving the result.

## 5. Household-level test diagnostics
Tests operate on 192 household-level median differences. Zero differences: 0.
Tied values: 0. Distribution is right-skewed (skewness 1.55; median $30.03,
mean $38.69, range −$47.73 to $271.31), so Wilcoxon symmetry is imperfect —
it is supporting inference only; the household bootstrap CI and sign test
carry the conclusion.

## Interpretation wording
Results are consistent with redemption occurring during larger shopping
trips. Customer intentions and trip planning are not established.
Association ≠ incremental spending ≠ profitability ≠ long-term value.
