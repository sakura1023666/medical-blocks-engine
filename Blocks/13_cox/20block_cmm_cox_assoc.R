###############################################################################
# cmm_cox_assoc — 当前 CMM 指标 Cox Table 2/3
# register_block: "cmm_cox_assoc"
# 方法目录: Blocks/13_cox/
# pipeline: unit，cmm_kmeans_assign 之后
#
# 依赖 k-means 赋类后的 baseline / landmark。类别列缺失时按同一 config 重赋。
# 写：by_index/<INDEX>/Tables 的 Table 2 / Table 3
# 旧名 cmm_cox_kmeans_bundle 仅作顺序调用 k-means 再 Cox 的兼容入口。
###############################################################################

.cmm_cox_require_classes <- function(ctx, cfg, sp) {
  proj <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir
  ck <- file.path(proj, "checkpoints", "_shared", "cmm")
  base <- ctx$results$cmm_baseline %||% readRDS(file.path(ck, "baseline.rds"))
  land <- ctx$results$cmm_landmark %||% readRDS(file.path(ck, "landmark.rds"))
  if (!sp$cls %in% names(land) || !any(is.finite(land[[sp$cls]]))) {
    asg <- cmm_assign_classes(base, land, cfg)
    base <- asg$base
    land <- asg$land
    ctx$results$cmm_baseline <- base
    ctx$results$cmm_landmark <- land
  }
  list(ctx = ctx, base = base, land = land)
}

block_cmm_cox_assoc <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  cfg <- ctx$config$cmm_metsir_fi %||% list()
  if (!isTRUE(cfg$enable %||% FALSE)) {
    ctx$results$cmm_cox_assoc <- list(skipped = TRUE)
    return(ctx)
  }
  idx <- ctx$config$incidence$index_var %||% ctx$config$study_batch$active_unit %||% "METS_IR_FI"
  if (exists("cmm_set_profile", mode = "function")) cmm_set_profile(ctx$config, idx)
  sp <- cmm_index_spec(idx)
  got <- .cmm_cox_require_classes(ctx, cfg, sp)
  ctx <- got$ctx
  base <- got$base
  land <- got$land
  land <- land[is.finite(land[[sp$cls]]) & is.finite(land$time_land) & land$time_land > 0, ]
  base <- base[is.finite(base$time_base) & base$time_base > 0, ]

  out_dir <- ctx$config$project$output_dir
  tab <- file.path(out_dir, "Tables")
  dir.create(tab, recursive = TRUE, showWarnings = FALSE)
  t2 <- rbind(
    cmm_assoc_block(base, "time_base", "event_base", sp$w1, paste("Baseline", sp$lab)),
    cmm_assoc_block(land, "time_land", "event_land", sp$cum, paste("Cumulative", sp$lab))
  )
  cmm_write_xlsx(t2, file.path(tab, paste0("Table 2. Cox ", sp$lab, ".xlsx")),
                 paste("Table 2.", sp$lab))
  t3 <- cmm_class_block(land, "time_land", "event_land", sp$cls, paste(sp$lab, "trajectory class"))
  cmm_write_xlsx(t3, file.path(tab, paste0("Table 3. Class Cox ", sp$lab, ".xlsx")),
                 paste("Table 3.", sp$lab))
  ctx$results$cmm_cox_assoc <- list(index = idx, n_base = nrow(base), n_land = nrow(land))
  cli::cli_alert_success("CMM Cox 完成: {idx}")
  ctx
}

block_cmm_cox_kmeans_bundle <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  km_src <- file.path(root, "Blocks/78_kmeans/03block_cmm_kmeans_assign.R")
  if (!exists("block_cmm_kmeans_assign", mode = "function") && file.exists(km_src)) {
    source(km_src, local = FALSE)
  }
  ctx <- block_cmm_kmeans_assign(ctx, ...)
  block_cmm_cox_assoc(ctx, ...)
}

register_block("cmm_cox_assoc", block_cmm_cox_assoc,
               "CMM Cox Table 2/3")
register_block("cmm_cox_kmeans_bundle", block_cmm_cox_kmeans_bundle,
               "兼容入口：先 k-means 再 Cox")
