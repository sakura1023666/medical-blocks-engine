ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
d <- ae$ctx$data$mapped
cat("n", nrow(d), "\n")
# outcome
for (oc in c("Disease_Group", "Disease", "Yes", "Diabetes", "outcome")) {
  if (oc %in% names(d)) {
    cat(oc, "nonNA", sum(!is.na(d[[oc]])), "\n")
  }
}
# Try every numeric col: count of >0 finite that equals 45035 when intersected with rows?
# Focus: drop pattern matching 1616
n0 <- nrow(d)
target_drop <- n0 - 45035L
cat("need drop", target_drop, "\n")

# common filters
cands <- list(
  SAF2 = is.finite(as.numeric(d$WTSAF2YR)) & as.numeric(d$WTSAF2YR) > 0,
  MEC2 = is.finite(as.numeric(d$WTMEC2YR)) & as.numeric(d$WTMEC2YR) > 0,
  SAF2or4 = (is.finite(as.numeric(d$WTSAF2YR)) & as.numeric(d$WTSAF2YR) > 0) |
    (is.finite(as.numeric(d$WTSAF4YR)) & as.numeric(d$WTSAF4YR) > 0)
)
# scaled fasting with NA wt2 falling through to 0
src <- as.character(d$Source_File)
n_cyc <- length(unique(stats::na.omit(src)))
is_early <- src %in% c("1999-2000", "2001-2002")
wt2 <- as.numeric(d$WTSAF2YR); wt4 <- as.numeric(d$WTSAF4YR)
# if early use wt4 else wt2 — NA stays NA
w_f <- ifelse(is_early, wt4 * (2 / n_cyc), wt2 * (1 / n_cyc))
cands$fast_scaled <- is.finite(w_f) & w_f > 0
# MEC scaled with 4yr early
wt2m <- as.numeric(d$WTMEC2YR); wt4m <- as.numeric(d$WTMEC4YR)
w_m <- ifelse(is_early, wt4m * (2 / n_cyc), wt2m * (1 / n_cyc))
cands$mec_scaled <- is.finite(w_m) & w_m > 0
# early cycles need wt4; if wt4 NA drop even if wt2 ok
early_need4 <- !is_early | (is.finite(wt4m) & wt4m > 0)
cands$mec_early4 <- cands$mec_scaled & early_need4
# fasting early need4
early_need4f <- !is_early | (is.finite(wt4) & wt4 > 0)
cands$fast_early4 <- cands$fast_scaled & early_need4f

for (nm in names(cands)) {
  cat(nm, "keep", sum(cands[[nm]]), "drop", n0 - sum(cands[[nm]]), "\n")
}

# Maybe Source_File cycle count in original used 11 cycles including 2021-2023 not in LAP set?
# BRI had 11 cycles; LAP Source_File table had 10 (no 2021-2023)
# Scaling doesn't change positivity.

# Check if dabiao on disk has new_Weight already
paths <- c(
  "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/Data",
  "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/data"
)
print(list.files(paths[1], recursive=FALSE)[1:20])
