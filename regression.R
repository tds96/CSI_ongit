# regression.R
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(arrow)
})

source("/home/td2248/CSI/CSI_ongit/00_labels.R")

# ---- Paths ----
hhm_file <- file.path(DIR_FINAL, "HHM_all.parquet")
outdir   <- "/home/td2248/CSI/FirstLook"
if (!dir.exists(outdir)) dir.create(outdir, recursive = TRUE)

# ---- Load final HHM ----
HHM <- as.data.table(read_parquet(hhm_file))

# ---- Add dummies from dictionary ----
HHM <- add_label_dummies(HHM)

# ---- Ensure logs of both price indices ----
if (!("logP_nat" %in% names(HHM))) HHM[, logP_nat := log(P_index_nat)]
if (!("logP_scan" %in% names(HHM))) HHM[, logP_scan := log(P_index_scan)]

# ---- Regression sample ----
reg_data <- HHM[
  !is.na(high_earn) &
    !is.na(income_current) &
    !is.na(Projection_Factor) & Projection_Factor > 0 &
    is.finite(logP_nat) & logP_nat < log(3) &
    is.finite(logP_scan) & logP_scan < log(3)
]

# ---- Fixed effects ----
reg_data[, month_f  := factor(m_num)]
reg_data[, year_f   := factor(year)]
reg_data[, scantrk_f := factor(Scantrack_Market_Identifier_Cd)]
reg_data[, Household_Composition_f := factor(Household_Composition)]
reg_data[, Male_Head_Age_f   := factor(Male_Head_Age)]
reg_data[, Female_Head_Age_f := factor(Female_Head_Age)]

# ---- Estimate regressions ----
m_nat <- feols(
  logP_nat ~ high_earn + nonemp_m_workage + nonemp_f_workage + retired_m + retired_f |
    Household_Composition_f + Male_Head_Age_f + Female_Head_Age_f +
    month_f + year_f + scantrk_f,
  weights = ~ Projection_Factor,
  cluster = ~ household_code + year,
  data = reg_data
)

m_scan <- feols(
  logP_scan ~ high_earn + nonemp_m_workage + nonemp_f_workage + retired_m + retired_f |
    Household_Composition_f + Male_Head_Age_f + Female_Head_Age_f +
    month_f + year_f + scantrk_f,
  weights = ~ Projection_Factor,
  cluster = ~ household_code + year,
  data = reg_data
)

# ---- Save results ----
etable(list(Nationwide = m_nat, Scantrack = m_scan),
       se.below = TRUE,
       file = file.path(outdir, "pytka_table2_col1_summary.txt"))

want_terms <- c("high_earn","nonemp_m_workage","nonemp_f_workage","retired_m","retired_f")

out_tbl_nat <- data.table(
  variant = "nationwide",
  term = want_terms,
  estimate = as.numeric(coef(m_nat)[want_terms]),
  se = as.numeric(se(m_nat)[want_terms])
)

out_tbl_scan <- data.table(
  variant = "scantrack",
  term = want_terms,
  estimate = as.numeric(coef(m_scan)[want_terms]),
  se = as.numeric(se(m_scan)[want_terms])
)

out_tbl <- rbind(out_tbl_nat, out_tbl_scan)
fwrite(out_tbl, file.path(outdir, "pytka_table2_col1_coefs.csv"))

cat("\n============== DONE: Table 2, Column (1), Both Variants ==============\n")
