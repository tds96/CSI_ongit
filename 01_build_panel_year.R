# 01_build_panel_year.R
source("/home/td2248/CSI/CSI_ongit/00_labels.R")


read_panelists <- function(yr) {
  f <- file.path(BASE_DIR, yr, "Annual_Files", sprintf("panelists_%d.tsv", yr))
  if (!file.exists(f)) return(NULL)

  keep <- c(
    "Household_Cd","Panel_Year","Projection_Factor","Household_Income",
    "Household_Size","Household_Composition",
    "Male_Head_Age","Female_Head_Age",
    "Male_Head_Employment","Female_Head_Employment",
    "Race","Hispanic_Origin","Marital_Status","Scantrack_Market_Identifier_Cd"
  )
  p <- rfread(f, sep = "\t", quote = "", na.strings = c("", "NA", "NULL"), select = keep)
  setnames(p, c("Household_Cd","Panel_Year"), c("household_code","panel_year"))
  p[, household_code := as.character(household_code)]
  p[, panel_year := as.integer(panel_year)]
  p[, Household_Income := as.integer(Household_Income)]
  p
}

cat("→ Loading panelists all years...\n")
panel_all <- rbindlist(lapply(YEARS, read_panelists), use.names = TRUE, fill = TRUE)
stopifnot(nrow(panel_all) > 0)

# attach income midpoint
panel_all <- merge(panel_all, income_map, by = "Household_Income", all.x = TRUE)

# build contemporaneous income via 2-year lead within household
setorder(panel_all, household_code, panel_year)
panel_all[, income_current := shift(income_midpoint, n = 2, type = "lead"), by = household_code]

# compute PF-weighted national medians by panel_year using income_current
yr_median <- panel_all[
  Projection_Factor > 0 & !is.na(income_current),
  .(med_income = as.numeric(Hmisc::wtd.quantile(income_current,
                                                weights = Projection_Factor,
                                                probs = 0.5, na.rm = TRUE))),
  by = .(year = panel_year)
]
write_fst(yr_median, file.path(DIR_PANEL, "Median_byYear.fst"))
arrow::write_parquet(yr_median, file.path(DIR_PANEL, "Median_byYear.parquet"))

# Drop last two years from median computation
max_year <- max(panel_all$panel_year, na.rm = TRUE)
valid_years <- (2004:(max_year - 2))

yr_median <- yr_median[year %in% valid_years]


# save per-year panel files (trim to useful columns)
keep_cols <- c(
  "household_code","panel_year","Projection_Factor","Household_Size","Household_Composition",
  "Male_Head_Age","Female_Head_Age","Male_Head_Employment","Female_Head_Employment",
  "Race","Hispanic_Origin","Marital_Status","Scantrack_Market_Identifier_Cd",
  "income_current"
)
for (yr in YEARS) {
  P <- panel_all[panel_year == yr, ..keep_cols]
  if (nrow(P)) {
    write_fst(P, file.path(DIR_PANEL, sprintf("Panel_%d.fst", yr)))
    arrow::write_parquet(P, file.path(DIR_PANEL, sprintf("Panel_%d.parquet", yr)))
  }
  cat("   saved Panel_", yr, " rows=", nrow(P), "\n", sep = "")
}

cat("\n✓ Done 01_build_panel_year.R\n")
