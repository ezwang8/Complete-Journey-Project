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
trips being bigger shopping trips. Both groups contain 192 households, but only 89 overlap (see post-review
checks below) — household composition differs too.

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

## Post-review implementation checks (2026-12-18)
1. **Symmetrical zero-spending baskets:** historical baskets containing only
   promoted products now contribute $0 (all eligible basket IDs preserved,
   left-join, zero-fill) instead of disappearing. Estimate unchanged:
   **+$30.12** (CI $17.06–$38.96).
2. **±1-day alignment clarified:** baseline windows and event exclusions use
   the recorded redemption date; basket attribution uses the actual basket.
   Of 4,019 candidate lines, 95 were candidates for >1 event; 6 unique-match
   lines were reused across events and are now counted once in coupon-item
   sales. Unique matches by offset: 968 same-day, 149 next-day, 0 prior-day.
   Estimate unchanged: **+$28.20**, 374 baskets, 210 households.
3. **Household overlap corrected:** retained 192 households, excluded 192,
   but intersection is only **89** (103 retained-only, 103 excluded-only).
   Equal counts did not mean identical membership; included/excluded trips
   differ in both size and household composition.
