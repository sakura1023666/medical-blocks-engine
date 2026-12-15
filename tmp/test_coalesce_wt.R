ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
d <- ae$ctx$data$mapped
saf <- as.numeric(d$WTSAF2YR)
mec <- as.numeric(d$WTMEC2YR)
# coalesce fasting then mec
co <- ifelse(is.finite(saf) & saf > 0, saf, mec)
cat("coalesce SAF|MEC >0:", sum(is.finite(co) & co > 0), "\n")
# only where TG/WC for LAP - already 46651
# Maybe scale then drop near-zero?
src <- as.character(d$Source_File)
n_cyc <- length(unique(stats::na.omit(src)))
cat("n_cyc", n_cyc, "\n")
# compute with fasting but fill missing saf with mec before scale
saf4 <- as.numeric(d$WTSAF4YR)
mec4 <- as.numeric(d$WTMEC4YR)
is_early <- src %in% c("1999-2000", "2001-2002")
wt2 <- ifelse(is.finite(saf) & saf > 0, saf, mec)
wt4 <- ifelse(is.finite(saf4) & saf4 > 0, saf4, mec4)
w <- ifelse(is_early, wt4 * (2 / n_cyc), wt2 * (1 / n_cyc))
cat("hybrid >0:", sum(is.finite(w) & w > 0), "\n")

# Load BRI obj for reference weight construction
bri <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/BRI/NHANES/step10_obj.rds")
bd <- bri$ctx$data$imputed
if (is.null(bd)) bd <- bri$ctx$data$cleaned
cat("BRI imputed n", nrow(bd), " new_Weight", "new_Weight" %in% names(bd), "\n")
if ("new_Weight" %in% names(bd)) {
  w <- as.numeric(bd$new_Weight)
  cat("BRI new_Weight>0", sum(is.finite(w)&w>0), "\n")
}
# design
for (nm in c("nhanes_design","nhanes_design_quart","nhanes_design_binary")) {
  des <- bri$ctx$results[[nm]]
  if (!is.null(des) && !is.null(des$variables)) cat("BRI", nm, nrow(des$variables), "\n")
}
wi <- attr(bd, "nhanes_weight_info")
if (!is.null(bri$ctx$results$nhanes_weight_info)) print(bri$ctx$results$nhanes_weight_info)
# any weight info in results
print(grep("weight", names(bri$ctx$results), value=TRUE))
