idx <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/_shared/NHANES/index.rds")
ctx <- idx$ctx
cat("data slots:", paste(names(ctx$data), collapse = ", "), "\n")
for (slot in c("imputed", "cleaned", "raw", "mapped")) {
  d <- ctx$data[[slot]]
  if (is.null(d)) next
  cat(slot, "n=", nrow(d),
      " new_Weight=", "new_Weight" %in% names(d),
      " WTSAF2YR=", "WTSAF2YR" %in% names(d),
      " WTMEC2YR=", "WTMEC2YR" %in% names(d), "\n")
  if ("new_Weight" %in% names(d)) {
    w <- suppressWarnings(as.numeric(d$new_Weight))
    cat("  new_Weight>0:", sum(is.finite(w) & w > 0), "\n")
  }
  if ("WTSAF2YR" %in% names(d)) {
    w <- suppressWarnings(as.numeric(d$WTSAF2YR))
    cat("  WTSAF2YR>0:", sum(is.finite(w) & w > 0), "\n")
  }
}
# config weight
cat("survey_weight cfg:", (ctx$config$nhanes$survey_weight %||% "NA"), "\n")
# subgroup ck after bad align
sg <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step25_subgroup_incidence.rds")
sctx <- sg$ctx
d2 <- sctx$data$imputed
if (is.null(d2)) d2 <- sctx$data$cleaned
cat("after subgroup ck n=", nrow(d2), "\n")
