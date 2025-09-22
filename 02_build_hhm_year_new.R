# 02_build_hhm_year.R
source("/home/td2248/CSI/CSI_ongit/00_labels.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("Usage: Rscript 02_build_hhm_year.R <YEAR>")
yr <- as.integer(args[1])

cat(">>> Building HHM for year:", yr, "\n")

# ------------------------------------------------
# Load panel + median
# ------------------------------------------------
P <- read_fst(file.path(DIR_PANEL, sprintf("Panel_%d.fst", yr)), as.data.table = TRUE)
if (!nrow(P)) stop("No panel rows for year ", yr)
setkey(P, household_code)

MED <- read_fst(file.path(DIR_PANEL, "Median_byYear.fst"), as.data.table = TRUE)
MED <- MED[year == yr]
if (!nrow(MED)) {
  message("No median for year ", yr, " → continuing with NA high_earn")
  med_income <- NA_real_
} else {
  med_income <- MED$med_income[1]
}

base <- file.path(BASE_DIR, yr, "Annual_Files")

# ------------------------------------------------
# Trips
# ------------------------------------------------
f_tr <- file.path(base, sprintf("trips_%d.tsv", yr))
TR <- rfread(f_tr, select = c("trip_code_uc","household_code","purchase_date"))
TR[, household_code := as.character(household_code)]
TR[, month := as.IDate(format(as.IDate(purchase_date), "%Y-%m-01"))]
TR <- P[TR, on = "household_code", nomatch = 0L]
if (!nrow(TR)) stop("0 trips after join in ", yr)

# ------------------------------------------------
# Purchases
# ------------------------------------------------
f_pu <- file.path(base, sprintf("purchases_%d.tsv", yr))
PU <- rfread(f_pu, select = c("trip_code_uc","upc","upc_ver_uc","quantity","total_price_paid"))
PU <- PU[quantity > 0 & total_price_paid > 0]
setkey(TR, trip_code_uc); setkey(PU, trip_code_uc)
PT <- PU[TR, nomatch = 0L]
if (!nrow(PT)) stop("0 purchases×trips rows in ", yr)
PT[, price_per_unit := total_price_paid / quantity]

# =================================================
# NATIONWIDE PRICE INDEX
# =================================================
AVG_nat <- PT[, .(avg_price =
                    sum(price_per_unit * Projection_Factor * quantity, na.rm = TRUE) /
                    sum(Projection_Factor * quantity, na.rm = TRUE)),
              by = .(upc, upc_ver_uc, month)]
setkey(AVG_nat, upc, upc_ver_uc, month)
setkey(PT,      upc, upc_ver_uc, month)
PT_nat <- AVG_nat[PT, nomatch = 0L]

HM_nat <- PT_nat[, .(
  X = sum(price_per_unit * quantity, na.rm = TRUE),
  Q = sum(avg_price      * quantity, na.rm = TRUE)
), by = .(household_code, month)]
HM_nat <- HM_nat[Q > 0]
if (!nrow(HM_nat)) stop("No HH-month aggregates (nat) in ", yr)

HM_nat <- P[HM_nat, on = "household_code", nomatch = 0L]
HM_nat[, P_raw := X / Q]

HM_nat[, denom := sum(Projection_Factor * P_raw, na.rm = TRUE) /
         sum(Projection_Factor, na.rm = TRUE),
       by = .(month)]
HM_nat[, P_index_nat := P_raw / denom]
HM_nat[, `:=`(year = year(month), m_num = month(month))]

HHM_nat <- HM_nat[, .(
  P_index_nat = mean(P_index_nat, na.rm = TRUE),
  Projection_Factor = first(Projection_Factor),
  Household_Composition = first(Household_Composition),
  Male_Head_Age = first(Male_Head_Age),
  Female_Head_Age = first(Female_Head_Age),
  Male_Head_Employment = first(Male_Head_Employment),
  Female_Head_Employment = first(Female_Head_Employment),
  Scantrack_Market_Identifier_Cd = first(Scantrack_Market_Identifier_Cd),
  income_current = first(income_current)
), by = .(household_code, month, year, m_num)]

# =================================================
# SCANTRACK PRICE INDEX
# =================================================
#note that the scantrack level is a lot of slower.
AVG_scan <- PT[, .(avg_price =
                     sum(price_per_unit * Projection_Factor * quantity, na.rm = TRUE) /
                     sum(Projection_Factor * quantity, na.rm = TRUE)),
               by = .(upc, upc_ver_uc, month, Scantrack_Market_Identifier_Cd)]
setkey(AVG_scan, upc, upc_ver_uc, month, Scantrack_Market_Identifier_Cd)
setkey(PT,       upc, upc_ver_uc, month, Scantrack_Market_Identifier_Cd)
PT_scan <- AVG_scan[PT, nomatch = 0L]

HM_scan <- PT_scan[, .(
  X = sum(price_per_unit * quantity, na.rm = TRUE),
  Q = sum(avg_price      * quantity, na.rm = TRUE)
), by = .(household_code, month, Scantrack_Market_Identifier_Cd)]
HM_scan <- HM_scan[Q > 0]
if (!nrow(HM_scan)) stop("No HH-month aggregates (scan) in ", yr)

HM_scan <- P[HM_scan, on = "household_code", nomatch = 0L]
HM_scan[, P_raw := X / Q]

HM_scan[, denom := sum(Projection_Factor * P_raw, na.rm = TRUE) /
          sum(Projection_Factor, na.rm = TRUE),
        by = .(month, Scantrack_Market_Identifier_Cd)]
HM_scan[, P_index_scan := P_raw / denom]
HM_scan[, `:=`(year = year(month), m_num = month(month))]

HHM_scan <- HM_scan[, .(
  P_index_scan = mean(P_index_scan, na.rm = TRUE)
), by = .(household_code, month, year, m_num)]

# ------------------------------------------------
# Merge Nationwide + Scantrack
# ------------------------------------------------
HHM <- merge(
  HHM_nat,
  HHM_scan,
  by = c("household_code", "month", "year", "m_num"),
  all.x = TRUE
)

# attach median income and flag
HHM[, med_income := med_income]
HHM[, high_earn := as.integer(!is.na(income_current) & income_current > med_income)]
HHM <- HHM[year == yr]

# ------------------------------------------------
# Save
# ------------------------------------------------
out_fst <- file.path(DIR_HHM, sprintf("HHM_%d.fst", yr))
out_par <- file.path(DIR_HHM, sprintf("HHM_%d.parquet", yr))
write_fst(HHM, out_fst)
arrow::write_parquet(HHM, out_par)

cat("✓ Saved ", out_fst, " rows=", nrow(HHM), "\n", sep = "")
