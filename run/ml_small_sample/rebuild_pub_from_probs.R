#!/usr/bin/env Rscript
# 从小样本概率表按 config 模型集重建发表表 + 2x4 图 + 补充表
#
#   Rscript run/ml_small_sample/rebuild_pub_from_probs.R --config study/config.R

args <- commandArgs(trailingOnly = TRUE)
cfg_path <- NULL
if (length(args) >= 2L && args[1] == "--config") cfg_path <- args[2L]
if (is.null(cfg_path) || !file.exists(cfg_path)) {
  stop("Usage: Rscript run/ml_small_sample/rebuild_pub_from_probs.R --config config.R")
}

repo <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
source(file.path(repo, "R/utils.R"))
source(file.path(repo, "R/ml_small_sample_metrics.R"))
source(file.path(repo, "R/ml_small_sample_modelset.R"))
source(file.path(repo, "R/ml_small_sample_delong.R"))
source(file.path(repo, "Blocks/23_ml_performance/03block_ml_small_sample_pub.R"))
source(file.path(repo, "Blocks/24_ml_supplementary/02block_ml_small_sample_supp.R"))

cfg <- source(cfg_path, local = TRUE)$value
if (is.null(cfg)) cfg <- get("config", envir = .GlobalEnv)
ms <- cfg$ml_small_sample
root <- ms$output_dir %||% cfg$project$output_dir
models <- ml_small_sample_published_models(cfg)
probs <- utils::read.csv(file.path(root, "ml_python_results.csv"), stringsAsFactors = FALSE)
primary <- ml_small_sample_primary_model(cfg, probs)
feats <- ""
fc <- file.path(root, "ml_final_features.csv")
if (file.exists(fc)) {
  fx <- utils::read.csv(fc, stringsAsFactors = FALSE)
  feats <- paste(gsub("_", " ", fx[[1L]]), collapse = ", ")
}

## 表号跟当前交付文件名走（有则沿用，避免重编号）
tab <- file.path(root, "summary_results", "Tables")
pick <- function(pattern, fallback) {
  hit <- list.files(tab, pattern = pattern, full.names = FALSE)
  if (length(hit)) hit[[1L]] else fallback
}

ml_small_sample_pub_run(
  study_root = root,
  tables_dir = tab,
  figures_pdf = file.path(root, "summary_results", "Figures", "pdf"),
  models = models,
  primary = primary,
  bootstrap_B = as.integer(ms$bootstrap_B %||% 800L),
  features = feats,
  python_exe = ms$python_exe,
  table_train = pick("^Table 3\\.", "Table 3. ML performance wide training.xlsx"),
  table_val = pick("^Table 4\\.", "Table 4. ML performance wide internal validation.xlsx"),
  fig_name = "Figure 3. ML performance combined 2x4.pdf",
  filter_csv = TRUE
)
ml_small_sample_supp_run(
  study_root = root,
  tables_dir = tab,
  models = models,
  features = feats,
  python_exe = ms$python_exe,
  logloss = pick("Log-Loss", "Table S7. Log-Loss.xlsx"),
  delong_train = pick("DeLong tests \\(training", "Table S8. DeLong tests (training set).xlsx"),
  delong_val = pick("DeLong tests \\(validation", "Table S9. DeLong tests (validation set).xlsx"),
  nri_train = pick("NRI and IDI \\(training", "Table S10. NRI and IDI (training set).xlsx"),
  nri_val = pick("NRI and IDI \\(validation", "Table S11. NRI and IDI (validation set).xlsx"),
  hyper = pick("Hyperparameters", "Table S6. Hyperparameters for machine learning models.xlsx")
)
message("primary_model=", primary)
