# Consumer Spatial Inequality (CSI) Data Pipeline

Base data: Nielsen Homescan (HMS) panelists, trips, purchases
Final output: Household–month (HHM) stacked dataset (2003–2016)

------------------------------------------------------------

1. Labels (00_labels.R)
- Defines paths and sample years.
- Maps income bins to midpoints.
- Declares dictionaries for employment and age codes.
- Provides helper (add_label_dummies) to create standard dummies:
  • nonemp_m_workage, nonemp_f_workage
  • retired_m, retired_f
  • is_work_age_m, is_work_age_f

------------------------------------------------------------

2. Panel Construction (01_build_panel_year.R)
- Reads annual panelist files.
- Attaches income midpoints.
- Builds 2-year lead income (income_current).
- Computes PF-weighted national median incomes by year.
- Saves yearly panel files + medians.

------------------------------------------------------------

3. Household–Month Files (02_build_hhm_year.R)
- For each year:
  • Merges panelists with trips and purchases.
  • Computes normalized household price index (P_index).
  • Aggregates to HH-month level.
  • Flags high_earn (income_current > median).
- Saves yearly HHM files.

------------------------------------------------------------

4. Stacking & Finalization (03_stack_finalize.R)
- Combines all yearly HHM files.
- Applies label-based dummies (add_label_dummies).
- Runs QA checks:
  • Total HH-month rows
  • Unique households
  • Year span
  • Share high_earn
- Saves final HHM dataset (fst + parquet).

------------------------------------------------------------

5. Regression (regression.R)
- Loads final HHM.
- Filters regression sample:
  • Drop missing high_earn
  • Require finite logP and positive PF
- Adds fixed effects as factors.
- Runs Table 2, Column (1) regression:
  logP ~ high_earn + nonemp_m_workage + nonemp_f_workage + retired_m + retired_f
  with household and year clustering, PF weights.
- Exports:
  • Summary (TXT)
  • Five coefficients (CSV)
