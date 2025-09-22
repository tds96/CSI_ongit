# 02_build_hhm_year.R
source("/home/td2248/CSI/CSI_ongit/00_labels.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) stop("Usage: Rscript 02_build_hhm_year.R <YEAR>")
yr <- as.integer(args[1])

cat(">>> Building HHM for year:", yr, "\n")

# load panel for this year + medians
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

# trips
f_tr <- file.path(base, sprintf("trips_%d.tsv", yr))
TR <- rfread(f_tr, select = c("trip_code_uc","household_code","purchase_date"))
TR[, household_code := as.character(household_code)]
TR[, month := as.IDate(format(as.IDate(purchase_date), "%Y-%m-01"))]
TR <- P[TR, on = "household_code", nomatch = 0L]  # brings PF + demographics
if (!nrow(TR)) stop("0 trips after join in ", yr)

# purchases
f_pu <- file.path(base, sprintf("purchases_%d.tsv", yr))
PU <- rfread(f_pu, select = c("trip_code_uc","upc","upc_ver_uc","quantity","total_price_paid"))
PU <- PU[quantity > 0 & total_price_paid > 0]
setkey(TR, trip_code_uc); setkey(PU, trip_code_uc)
PT <- PU[TR, nomatch = 0L]
if (!nrow(PT)) stop("0 purchases×trips rows in ", yr)
PT[, price_per_unit := total_price_paid / quantity]

# reference average price per UPC×month, weighted by PF×quantity
AVG <- PT[, .(avg_price =
                 sum(price_per_unit * Projection_Factor * quantity, na.rm = TRUE) /
                 sum(Projection_Factor * quantity, na.rm = TRUE)),
          by = .(upc, upc_ver_uc, month)]
setkey(AVG, upc, upc_ver_uc, month)
setkey(PT,  upc, upc_ver_uc, month)
PT <- AVG[PT, nomatch = 0L]

# HH-month aggregates
HM <- PT[, .(
  X = sum(price_per_unit * quantity, na.rm = TRUE),
  Q = sum(avg_price      * quantity, na.rm = TRUE)
), by = .(household_code, month)]
HM <- HM[Q > 0]
if (!nrow(HM)) stop("No HH-month aggregates in ", yr)

# attach PF & demographics (one row per HH in P)
HM <- P[HM, on = "household_code", nomatch = 0L]
HM[, P_raw := X / Q]

# month normalization: divide by PF-weighted mean P_raw within month
HM[, denom := sum(Projection_Factor * P_raw, na.rm = TRUE) /
               sum(Projection_Factor, na.rm = TRUE),
   by = .(month)]
HM[, P_index := P_raw / denom]
HM[, `:=`(year = year(month), m_num = month(month))]

# enforce one row per HH-month (defensive)
HHM <- HM[, .(
  P_index = mean(P_index, na.rm = TRUE),
  Projection_Factor = first(Projection_Factor),
  Household_Composition = first(Household_Composition),
  Male_Head_Age = first(Male_Head_Age),
  Female_Head_Age = first(Female_Head_Age),
  Male_Head_Employment = first(Male_Head_Employment),
  Female_Head_Employment = first(Female_Head_Employment),
  Scantrack_Market_Identifier_Cd = first(Scantrack_Market_Identifier_Cd),
  income_current = first(income_current)
), by = .(household_code, month, year, m_num)]

# attach year median and flag high_earn
HHM[, med_income := med_income]  # scalar
HHM[, high_earn := as.integer(!is.na(income_current) & income_current > med_income)]
HHM <- HHM[year == yr]  # ONLY keep observations from the panel year being processed! This is because we create duplicates merging with shopping

# save
out_fst <- file.path(DIR_HHM, sprintf("HHM_%d.fst", yr))
out_par <- file.path(DIR_HHM, sprintf("HHM_%d.parquet", yr))
write_fst(HHM, out_fst)
arrow::write_parquet(HHM, out_par)

cat("✓ Saved ", out_fst, " rows=", nrow(HHM), "\n", sep = "")
