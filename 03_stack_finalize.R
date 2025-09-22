# 03_stack_finalize.R
source("/home/td2248/CSI/CSI_ongit/00_labels.R")

files <- list.files(DIR_HHM, pattern = "^HHM_\\d+\\.fst$", full.names = TRUE)
stopifnot(length(files) > 0)

HHM <- rbindlist(lapply(files, function(f) read_fst(f, as.data.table = TRUE)),
                 use.names = TRUE, fill = TRUE)

# add dummies (optional)
HHM <- add_label_dummies(HHM)

# basic QA
cat("\n============= QA =============\n")
cat("HH-month rows: ", nrow(HHM), "\n", sep = "")
cat("Unique households: ", uniqueN(HHM$household_code), "\n", sep = "")
print(HHM[, .(min_year = min(year), max_year = max(year))])
cat("High-earn share (non-missing inc): ",
    HHM[!is.na(income_current), mean(high_earn, na.rm = TRUE)], "\n", sep = "")

# save final
write_fst(HHM, file.path(DIR_FINAL, "HHM_all.fst"))
arrow::write_parquet(HHM, file.path(DIR_FINAL, "HHM_all.parquet"))
cat("✓ Saved final HHM to ", DIR_FINAL, "\n", sep = "")
