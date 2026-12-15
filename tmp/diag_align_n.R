ck_dir <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES"
hit <- file.path(ck_dir, "step07_train_validation.rds")
ctx <- readRDS(hit)
cat("results keys:", paste(names(ctx$results), collapse = ", "), "\n")
for (nm in c("nhanes_design_quart", "nhanes_design_tert", "nhanes_design_binary", "nhanes_design")) {
  d <- ctx$results[[nm]]
  if (!is.null(d) && !is.null(d$variables)) {
    cat(nm, "n=", nrow(d$variables), "\n")
  }
}
dat <- ctx$data$imputed
if (is.null(dat)) dat <- ctx$data$cleaned
cat("imputed/cleaned n=", nrow(dat), "\n")
print(intersect(c("new_Weight", "WTSAF2YR", "WTMEC2YR", "ID"), names(dat)))
if ("new_Weight" %in% names(dat)) {
  w <- suppressWarnings(as.numeric(dat$new_Weight))
  cat("new_Weight >0:", sum(is.finite(w) & w > 0), "\n")
}
# shared ck
shared <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/_shared"
cat("shared:\n")
print(list.files(shared))
# try load index or imputation shared
for (f in c("nhanes_imputed.rds", "imputation_nhanes.rds", "obj_nhanes.rds")) {
  p <- file.path(shared, f)
  if (file.exists(p)) cat("found", p, "\n")
}
# global
g <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP"
print(list.files(g, recursive = TRUE)[1:50])
