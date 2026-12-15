Sys.setenv(MEDICAL_BLOCKS_ROOT = "/home/user02/medical-blocks/engine")
source("/home/user02/medical-blocks/engine/R/nhanes_survey_weight.R")
ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
d <- ae$ctx$data$mapped
if (is.null(d)) d <- ae$ctx$data$cleaned
cat("n=", nrow(d), "\n")

# fasting path (LAP)
d1 <- compute_nhanes_new_weight(d, target_var = "LAP", wt_col = "new_Weight", recompute = TRUE)
w1 <- as.numeric(d1$new_Weight)
cat("LAP/WTSAF >0:", sum(is.finite(w1) & w1 > 0), "\n")

# pretend non-fasting
d2 <- compute_nhanes_new_weight(d, target_var = "BMI", wt_col = "new_Weight", recompute = TRUE)
w2 <- as.numeric(d2$new_Weight)
cat("BMI/WTMEC >0:", sum(is.finite(w2) & w2 > 0), "\n")

# raw cols on LAP set
for (nm in c("WTSAF2YR", "WTSAF4YR", "WTMEC2YR", "WTMEC4YR")) {
  if (nm %in% names(d)) {
    w <- as.numeric(d[[nm]])
    cat(nm, ">0:", sum(is.finite(w) & w > 0), " NA/<=0:", sum(!is.finite(w) | w <= 0), "\n")
  }
}
# Source_File cycles
if ("Source_File" %in% names(d)) {
  print(table(as.character(d$Source_File), useNA = "ifany"))
}

# What did Table1 / attrition design use? Search study reports
meth <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/by_index/【success】LAP/summary_results/Methods_statistical_analysis.md"
if (file.exists(meth)) {
  cat(readLines(meth, warn = FALSE), sep = "\n")
}
