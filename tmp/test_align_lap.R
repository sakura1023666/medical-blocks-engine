Sys.setenv(MEDICAL_BLOCKS_ROOT = "/home/user02/medical-blocks/engine")
source("/home/user02/medical-blocks/engine/R/nhanes_survey_weight.R")
source("/home/user02/medical-blocks/engine/R/utils.R") # for %||%

idx <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/_shared/NHANES/index.rds")
ctx <- idx$ctx
d <- ctx$data$mapped
if (is.null(d)) d <- ctx$data$cleaned
cfg <- ctx$config
cfg$logistic$index_var <- "LAP"
cfg$nhanes$survey_weight <- "new_Weight"

# mimic post-index: keep rows with LAP if present; else compute LAP-ish filter via WC+TG
if ("LAP" %in% names(d)) {
  d <- d[is.finite(as.numeric(d$LAP)), , drop = FALSE]
  cat("post LAP finite n=", nrow(d), "\n")
} else {
  cat("no LAP col; cols sample:", paste(head(names(d), 30), collapse = ","), "\n")
}

d2 <- pipeline_align_survey_analytic_rows(
  d, ctx = list(results = list(), config = cfg), cfg = cfg, label = "test_lap"
)
cat("align", nrow(d), "->", nrow(d2), "\n")

# also: load analysis_exclusion ck which should be post index for LAP path
ae <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds"
if (file.exists(ae)) {
  a <- readRDS(ae)$ctx
  dd <- a$data$imputed
  if (is.null(dd)) dd <- a$data$cleaned
  if (is.null(dd)) dd <- a$data$mapped
  cat("ae slots", paste(names(a$data), collapse = ","), " n=", nrow(dd), "\n")
  cat("has LAP", "LAP" %in% names(dd), " new_Weight", "new_Weight" %in% names(dd), "\n")
  if (!is.null(dd)) {
    cfg2 <- a$config
    dd2 <- pipeline_align_survey_analytic_rows(dd, ctx = a, cfg = cfg2, label = "ae")
    cat("ae align", nrow(dd), "->", nrow(dd2), "\n")
  }
}
