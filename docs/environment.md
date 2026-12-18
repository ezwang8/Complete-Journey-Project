# Environment — Phase 5A verification (2026-12-17)

## Runtime
- R version 4.4.2 (2024-10-31), x86_64-pc-linux-gnu (Ubuntu 24.04)
- Installed from Posit R binary distribution; packages from Posit Package
  Manager binary repository for Ubuntu 24.04 (noble).

## Packages
| Package | Version | Purpose |
|---|---|---|
| completejourney | 1.1.1 | Dataset access (`get_transactions()` downloads full transactions) |
| dplyr | 1.2.1 | Data transformation, joins, aggregation |
| purrr | 1.3.0 | Programmatic dataset inspection |
| tibble | 3.3.1 | Structured data representation |
| ggplot2 | 4.0.5 | Visualization (Phase 5C) |
| tidyr | 1.3.2 | Reshaping (Phase 5B/5C) |

Install: `install.packages(c("completejourney", "dplyr", "purrr", "tibble", "ggplot2", "tidyr"))`

## Dataset verification
Bundled datasets and full transactions retrieved and checked against README:
- campaign_descriptions 27 × 4; campaigns 6,589 × 2
- coupon_redemptions 2,102 × 4; coupons 116,204 × 3
- demographics 801 × 8; products 92,331 × 7
- promotions_sample 360,535 × 5; transactions_sample 75,000 × 11
- Full transactions via `get_transactions()`: 1,469,307 × 11,
  2,469 households, 155,848 baskets, 2017-01-01 to 2017-12-31.
  Requires internet on first retrieval.

## Existing project run
`Rscript notebooks/01_data_inventory.R` completed with exit code 0, no errors
or warnings. Egg-coupon case study reproduced: 8 redemption baskets,
average basket sales $133, median $90.70, average coupon-item sales $0.92;
2 unmatched egg redemptions, both with eligible purchases the following day.
