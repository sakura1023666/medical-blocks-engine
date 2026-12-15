ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
d <- ae$ctx$data$mapped
n0 <- nrow(d)
src <- as.character(d$Source_File)
n_cyc <- length(unique(stats::na.omit(src)))
is_early <- src %in% c("1999-2000", "2001-2002")

# coalesce SAF with MEC then scale (like imperfect fasting)
saf2 <- as.numeric(d$WTSAF2YR); saf4 <- as.numeric(d$WTSAF4YR)
mec2 <- as.numeric(d$WTMEC2YR); mec4 <- as.numeric(d$WTMEC4YR)
wt2 <- ifelse(is.finite(saf2) & saf2 > 0, saf2, mec2)
wt4 <- ifelse(is.finite(saf4) & saf4 > 0, saf4, mec4)
w <- ifelse(is_early, wt4 * (2 / n_cyc), wt2 * (1 / n_cyc))
cat("coalesce scale keep", sum(is.finite(w) & w > 0), "\n")

# Drop if fasting index but no fasting weight? would be 21186

# Scan columns for logical filters dropping 1616
num_drop_target <- 1616L
hits <- list()
for (nm in names(d)) {
  x <- d[[nm]]
  if (is.numeric(x) || is.integer(x)) {
    miss <- sum(!is.finite(as.numeric(x)) | as.numeric(x) <= 0)
    if (abs(miss - num_drop_target) <= 5) hits[[nm]] <- miss
    miss2 <- sum(is.na(x))
    if (abs(miss2 - num_drop_target) <= 5) hits[[paste0(nm, "_NA")]] <- miss2
  } else if (is.character(x) || is.factor(x)) {
    miss2 <- sum(is.na(x) | !nzchar(as.character(x)))
    if (abs(miss2 - num_drop_target) <= 5) hits[[paste0(nm, "_empty")]] <- miss2
  }
}
print(hits)

# Age <20 already filtered. Maybe cycle 2021 missing weights in another version of data?
# Compare with BRI dabiao path n
# Try: drop rows where WTSAF2YR is NA (not 0) specifically
cat("SAF2 NA", sum(is.na(d$WTSAF2YR)), " SAF2==0", sum(is.finite(saf2)&saf2==0), "\n")

# Examine logs from original batch if any
logf <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/logs"
if (dir.exists(logf)) print(list.files(logf)[1:20])
# search worker logs
system("grep -R \"block_obj\" /home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/by_index/【success】LAP --include='*.txt' --include='*.log' 2>/dev/null | head -20")
system("grep -R \"剔除\" /home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml --include='*LAP*' 2>/dev/null | head -20")
