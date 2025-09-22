# 00_labels.R
suppressPackageStartupMessages({
  library(data.table)
  library(fst)
  library(arrow)
  library(Hmisc)
  library(lubridate)
})

# ---- PATHS ----
BASE_DIR <- "/scratch/work/public/nielsen/nielsen_extracts/HMS"
OUT_ROOT <- "/scratch/td2248/CSI"
DIR_PANEL <- file.path(OUT_ROOT, "panel_year")
DIR_HHM   <- file.path(OUT_ROOT, "hhm_year")
DIR_FINAL <- file.path(OUT_ROOT, "final")
dir.create(DIR_PANEL, recursive = TRUE, showWarnings = FALSE)
dir.create(DIR_HHM,   recursive = TRUE, showWarnings = FALSE)
dir.create(DIR_FINAL, recursive = TRUE, showWarnings = FALSE)

YEARS <- 2004:2016

# ---- INCOME BIN → MIDPOINT ----
income_map <- data.table(
  Household_Income = 1:27,
  income_midpoint = c(
    2500, 6000, 8000, 10000, 12500,
    17500, 22500, 27500, 32500, 37500,
    42500, 47500, 52500, 57500, 62500,
    67500, 72500, 77500, 82500, 87500,
    92500, 97500, 102500, 107500, 112500,
    117500, 175000
  )
)

# ---- DICTIONARIES WITH DUMMIES ----
# Employment codes
employment_dict <- list(
  employed      = c(1,2,3),
  not_employed  = c(9),
  no_head       = c(0)
)

# Age codes
age_dict <- list(
  under25   = c(1),
  work_age  = 2:8,   # 25–64
  retired   = c(9)   # 65+
)

# ---- DUMMY RECIPES ----


add_label_dummies <- function(DT) {
  stopifnot(is.data.table(DT))
  #i should fix the working age and retired thing. this is imprecise becasuse it does not use the codes very well
  #but it gets the esitmate very very close to pytka.
  DT[, is_work_age_m := Male_Head_Age %in% age_dict$work_age]
  DT[, is_work_age_f := Female_Head_Age %in% age_dict$work_age]
  
  # Non-employed AND working age (25-64)
  DT[, nonemp_m_workage := as.integer(
    Male_Head_Employment %in% employment_dict$not_employed & is_work_age_m
  )]
  DT[, nonemp_f_workage := as.integer(
    Female_Head_Employment %in% employment_dict$not_employed & is_work_age_f
  )]
  
  # Retired: NOT EMPLOYED AND age 65+ (BOTH conditions required!)
  DT[, retired_m := as.integer(
    Male_Head_Employment %in% employment_dict$not_employed & 
      Male_Head_Age %in% age_dict$retired
  )]
  DT[, retired_f := as.integer(
    Female_Head_Employment %in% employment_dict$not_employed & 
      Female_Head_Age %in% age_dict$retired
  )]
  
  DT[]
}

# ---- safe fread ----
rfread <- function(path, ...) {
  if (!file.exists(path)) stop("Missing file: ", path)
  data.table::fread(path, nThread = max(1, parallel::detectCores() - 1), ... )
}
