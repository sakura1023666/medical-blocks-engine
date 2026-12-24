###############################################################################
# cmm_kmeans_assign — 当前 CMM 指标两波 k-means 赋类
# register_block: "cmm_kmeans_assign"
# 方法目录: Blocks/78_kmeans/
# pipeline: unit，cmm_charls_ingest 之后、cmm_cox_assoc 之前
#
# config$cmm_metsir_fi$force_k / seed / nstart
# 读：shared cmm rds；写：Kmeans_elbow_<INDEX>.csv，ctx$results$cmm_baseline / cmm_landmark
###############################################################################

block_cmm_kmeans_assign <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  cfg <- ctx$config$cmm_metsir_fi %||% list()
  if (!isTRUE(cfg$enable %||% FALSE)) {
    ctx$results$cmm_kmeans_assign <- list(skipped = TRUE)
    return(ctx)
  }
  idx <- ctx$config$incidence$index_var %||% ctx$config$study_batch$active_unit %||% "METS_IR_FI"
  if (exists("cmm_set_profile", mode = "function")) cmm_set_profile(ctx$config, idx)
  sp <- cmm_index_spec(idx)
  proj <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir
  ck <- file.path(proj, "checkpoints", "_shared", "cmm")
  base <- ctx$results$cmm_baseline %||% readRDS(file.path(ck, "baseline.rds"))
  land <- ctx$results$cmm_landmark %||% readRDS(file.path(ck, "landmark.rds"))
  if (exists("cmm_bind_primary_index", mode = "function") &&
      exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$multi_index)) {
    base <- cmm_bind_primary_index(base, idx)
    land <- cmm_bind_primary_index(land, idx)
    filt <- cmm_filter_primary_complete(base, land)
    base <- filt$base
    land <- filt$land
  }
  asg <- cmm_assign_classes(base, land, cfg)
  out_dir <- ctx$config$project$output_dir
  tab <- file.path(out_dir, "Tables")
  dir.create(tab, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(asg$km[[sp$id]]$elbow, file.path(tab, paste0("Kmeans_elbow_", idx, ".csv")),
                   row.names = FALSE)
  ctx$results$cmm_kmeans_assign <- list(index = idx, n_base = nrow(asg$base), n_land = nrow(asg$land))
  ctx$results$cmm_baseline <- asg$base
  ctx$results$cmm_landmark <- asg$land
  cli::cli_alert_success("CMM k-means 赋类完成: {idx}")
  ctx
}

register_block("cmm_kmeans_assign", block_cmm_kmeans_assign,
               "CMM 两波 k-means 赋类")
