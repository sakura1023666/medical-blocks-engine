#!/usr/bin/env Rscript
# 按主模型重画 Figure SHAP（Blocks/17_shap）
#
#   Rscript run/ml_small_sample/redraw_shap_primary.R --config study/config.R

args <- commandArgs(trailingOnly = TRUE)
cfg_path <- NULL
if (length(args) >= 2L && args[1] == "--config") cfg_path <- args[2L]
if (is.null(cfg_path) || !file.exists(cfg_path)) {
  stop("Usage: Rscript run/ml_small_sample/redraw_shap_primary.R --config config.R")
}

repo <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
source(file.path(repo, "R/utils.R"))
source(file.path(repo, "R/ml_small_sample_metrics.R"))
source(file.path(repo, "R/ml_small_sample_modelset.R"))
source(file.path(repo, "Blocks/17_shap/03block_shap_primary_kernel.R"))

cfg <- source(cfg_path, local = TRUE)$value
if (is.null(cfg)) cfg <- get("config", envir = .GlobalEnv)
ms <- cfg$ml_small_sample
root <- ms$output_dir %||% cfg$project$output_dir
probs <- utils::read.csv(file.path(root, "ml_python_results.csv"), stringsAsFactors = FALSE)
primary <- ml_small_sample_primary_model(cfg, probs)
fig_pdf <- file.path(root, "summary_results", "Figures", "pdf")
fig_md <- file.path(root, "summary_results", "Figures", "image_information", "Figure 4. SHAP.md")
shap_primary_kernel_run(
  study_root = root,
  model = primary,
  python_exe = ms$python_exe,
  out_pdf = file.path(fig_pdf, "Figure 4. SHAP.pdf"),
  out_md = fig_md
)
message("SHAP primary=", primary)
