###############################################################################
# cmm_roc_nri_dca — 当前指标探索性 ROC / NRI 切片
# register_block: "cmm_roc_nri_dca"
# pipeline: unit，Cox 之后
#
# 文献 Table 5 / Figure 5 六条分数的合并版由 project finalize 写出。
###############################################################################

block_cmm_roc_nri_dca <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  cfg <- ctx$config$cmm_metsir_fi %||% list()
  if (!isTRUE(cfg$enable %||% FALSE)) {
    ctx$results$cmm_roc_nri_dca <- list(skipped = TRUE)
    return(ctx)
  }
  idx <- ctx$config$incidence$index_var %||% "METS_IR_FI"
  if (exists("cmm_set_profile", mode = "function")) cmm_set_profile(ctx$config, idx)
  sp <- cmm_index_spec(idx)
  proj <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir
  ck <- file.path(proj, "checkpoints", "_shared", "cmm")
  base <- ctx$results$cmm_baseline %||% readRDS(file.path(ck, "baseline.rds"))
  land <- ctx$results$cmm_landmark %||% readRDS(file.path(ck, "landmark.rds"))
  roc <- cmm_roc_bundle(base, land)
  keep <- grepl(sp$lab, roc$table$Predictor, fixed = TRUE)
  tab <- file.path(ctx$config$project$output_dir, "Tables")
  dir.create(tab, recursive = TRUE, showWarnings = FALSE)
  cmm_write_xlsx(roc$table[keep, , drop = FALSE],
                 file.path(tab, paste0("Table 5. ROC ", sp$lab, ".xlsx")),
                 paste("Table 5.", sp$lab))
  ctx$results$cmm_roc_nri_dca <- list(index = idx)
  ctx
}

register_block("cmm_roc_nri_dca", block_cmm_roc_nri_dca, "CMM 探索性 ROC/NRI/DCA")
