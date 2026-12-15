ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
d <- ae$ctx$data$mapped
saf2 <- as.numeric(d$WTSAF2YR)
# drop only explicit zeros
keep <- !(is.finite(saf2) & saf2 == 0)
cat("drop SAF==0 keep", sum(keep), "\n")

# reconstruct weight: NA saf -> mec, 0 saf -> 0, >0 saf -> saf
src <- as.character(d$Source_File)
n_cyc <- length(unique(stats::na.omit(src)))
is_early <- src %in% c("1999-2000", "2001-2002")
mec2 <- as.numeric(d$WTMEC2YR); mec4 <- as.numeric(d$WTMEC4YR)
saf4 <- as.numeric(d$WTSAF4YR)
wt2 <- ifelse(is.na(saf2), mec2, saf2)  # NA->mec; 0 stays 0; >0 stays
wt4 <- ifelse(is.na(saf4), mec4, saf4)
w <- ifelse(is_early, wt4 * (2 / n_cyc), wt2 * (1 / n_cyc))
cat("NA-coalesce-MEC weight>0", sum(is.finite(w) & w > 0), "\n")
