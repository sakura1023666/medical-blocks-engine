###############################################################################
# cmm_index_finalize / cmm_project_finalize
# register_block: "cmm_index_finalize", "cmm_project_finalize"
#
# 指标级：把当前 unit 表图收到 by_index/【success】<INDEX>/summary_results
# 项目级：写出文献 Fig1-5 / Table1-6 / S1-S4 全套到项目 summary_results
###############################################################################

.cmm_success_root <- function(ctx, idx) {
  proj <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir
  file.path(proj, "by_index", paste0("\u3010success\u3011", idx), "summary_results")
}

block_cmm_index_finalize <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  cfg <- ctx$config$cmm_metsir_fi %||% list()
  if (!isTRUE(cfg$enable %||% FALSE)) {
    ctx$results$cmm_index_finalize <- list(skipped = TRUE)
    return(ctx)
  }
  idx <- ctx$config$incidence$index_var %||% "METS_IR_FI"
  if (exists("cmm_set_profile", mode = "function")) cmm_set_profile(ctx$config, idx)
  dest <- .cmm_success_root(ctx, idx)
  dir.create(file.path(dest, "Tables"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(dest, "Figures"), recursive = TRUE, showWarnings = FALSE)
  per_full <- isTRUE(cfg$per_index_full) ||
    (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$per_index_full))
  if (!isTRUE(per_full)) {
    src_tab <- file.path(ctx$config$project$output_dir, "Tables")
    if (dir.exists(src_tab)) {
      for (f in list.files(src_tab, full.names = TRUE)) {
        file.copy(f, file.path(dest, "Tables", basename(f)), overwrite = TRUE)
      }
    }
    ctx$results$cmm_index_finalize <- list(index = idx, dest = dest)
    return(ctx)
  }
  if (file.exists(file.path(root, "R/pub_figure_export.R"))) {
    source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
  }
  proj <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir
  ck <- file.path(proj, "checkpoints", "_shared", "cmm")
  pool <- readRDS(file.path(ck, "pool.rds"))
  base <- ctx$results$cmm_baseline %||% readRDS(file.path(ck, "baseline.rds"))
  land <- ctx$results$cmm_landmark %||% readRDS(file.path(ck, "landmark.rds"))
  if (exists("cmm_bind_primary_index", mode = "function")) {
    base <- cmm_bind_primary_index(base, idx)
    land <- cmm_bind_primary_index(land, idx)
    filt <- cmm_filter_primary_complete(base, land)
    base <- filt$base
    land <- filt$land
  }
  fig_src <- file.path(proj, "Figures", "Figure 1. Participant selection.pdf")
  fig_dst <- file.path(dest, "Figures", "Figure 1. Participant selection.pdf")
  if (file.exists(fig_src)) file.copy(fig_src, fig_dst, overwrite = TRUE)
  tab_src <- file.path(proj, "Tables", "Flowchart_attrition.csv")
  if (file.exists(tab_src)) {
    file.copy(tab_src, file.path(dest, "Tables", "Flowchart_attrition.csv"), overwrite = TRUE)
  }
  res <- cmm_run_full_analysis(base, land, pool, dest, cfg)
  if (exists("cmm_restyle_delivery_tables", mode = "function")) {
    try(cmm_restyle_delivery_tables(file.path(dest, "Tables"), base = base, land = land, pool = pool),
        silent = TRUE)
  }
  labs <- if (exists("cmm_triple_labs", mode = "function")) paste(cmm_triple_labs(), collapse = ", ") else idx
  outcome <- if (exists("cmm_profile", mode = "function")) cmm_profile()$outcome_plain else "incident CMM"
  if (exists("export_pub_figures", mode = "function")) {
    try(export_pub_figures(file.path(dest, "Figures"),
                           meta = list(
                             tables_dir = file.path(dest, "Tables"),
                             exposure = labs,
                             outcome = outcome,
                             databases = "CHARLS",
                             grouping = "baseline tertile / cumulative tertile / class"
                           ),
                           config = ctx$config), silent = TRUE)
  }
  if (exists("cmm_write_image_mds", mode = "function")) cmm_write_image_mds(dest, res)
  if (exists("cmm_write_project_info", mode = "function")) cmm_write_project_info(dest)
  junk <- c(
    list.files(file.path(dest, "Tables"), pattern = "\\.tmp$", full.names = TRUE),
    file.path(dest, "cmm_analysis_bundle.rds")
  )
  unlink(junk[file.exists(junk)])
  prune_src <- file.path(root, "R/pub_delivery_prune.R")
  if (file.exists(prune_src)) {
    source(prune_src, local = FALSE)
    if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
      try(pub_delivery_ensure_project_assets(dest, proj), silent = TRUE)
    }
    if (exists("pub_prune_delivery_root", mode = "function")) {
      try(pub_prune_delivery_root(dest), silent = TRUE)
    }
  }
  ctx$results$cmm_index_finalize <- list(index = idx, dest = dest, n_base = res$n_base, n_land = res$n_land)
  ctx
}

block_cmm_project_finalize <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  if (file.exists(file.path(root, "R/utils.R"))) {
    source(file.path(root, "R/utils.R"), local = FALSE)
  }
  source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  if (file.exists(file.path(root, "R/pub_figure_export.R"))) {
    source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
  }
  if (file.exists(file.path(root, "R/attrition_log.R"))) {
    source(file.path(root, "R/attrition_log.R"), local = FALSE)
  }
  cfg <- ctx$config$cmm_metsir_fi %||% list()
  if (!isTRUE(cfg$enable %||% FALSE)) {
    ctx$results$cmm_project_finalize <- list(skipped = TRUE)
    return(ctx)
  }
  if (exists("cmm_set_profile", mode = "function")) cmm_set_profile(ctx$config)
  if (isTRUE(cfg$per_index_full) ||
      (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$per_index_full))) {
    ctx$results$cmm_project_finalize <- list(skipped = TRUE, reason = "per_index_full")
    return(ctx)
  }
  proj <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir
  ck <- file.path(proj, "checkpoints", "_shared", "cmm")
  pool <- readRDS(file.path(ck, "pool.rds"))
  base <- readRDS(file.path(ck, "baseline.rds"))
  land <- readRDS(file.path(ck, "landmark.rds"))
  out_root <- file.path(proj, "summary_results")
  dir.create(out_root, recursive = TRUE, showWarnings = FALSE)
  # Fig1 from shared
  fig_src <- file.path(proj, "Figures", "Figure 1. Participant selection.pdf")
  dir.create(file.path(out_root, "Figures"), recursive = TRUE, showWarnings = FALSE)
  fig_dst <- file.path(out_root, "Figures", "Figure 1. Participant selection.pdf")
  if (file.exists(fig_src)) {
    file.copy(fig_src, fig_dst, overwrite = TRUE)
  }
  if (file.exists(fig_dst) && exists("cmm_scale_pdf_max_edge", mode = "function")) {
    cmm_scale_pdf_max_edge(fig_dst, max_in = 11)
  }
  if (file.exists(fig_src) && exists("cmm_scale_pdf_max_edge", mode = "function")) {
    cmm_scale_pdf_max_edge(fig_src, max_in = 11)
  }
  tab_src <- file.path(proj, "Tables", "Flowchart_attrition.csv")
  dir.create(file.path(out_root, "Tables"), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(tab_src)) {
    file.copy(tab_src, file.path(out_root, "Tables", "Flowchart_attrition.csv"), overwrite = TRUE)
  }
  res <- cmm_run_full_analysis(base, land, pool, out_root, cfg)
  if (exists("export_pub_figures", mode = "function")) {
    try(export_pub_figures(file.path(out_root, "Figures"),
                           meta = list(
                             tables_dir = file.path(out_root, "Tables"),
                             exposure = "METS-IR, FI, METS-IR-FI",
                             outcome = "incident CMM",
                             databases = "CHARLS",
                             grouping = "baseline tertile / cumulative tertile / class"
                           ),
                           config = ctx$config), silent = TRUE)
  }
  fig_pdf <- file.path(out_root, "Figures", "pdf", "Figure 1. Participant selection.pdf")
  if (file.exists(fig_pdf) && exists("cmm_scale_pdf_max_edge", mode = "function")) {
    cmm_scale_pdf_max_edge(fig_pdf, max_in = 11)
  }
  if (exists("cmm_write_image_mds", mode = "function")) {
    cmm_write_image_mds(out_root, res)
  }
  if (exists("cmm_write_project_info", mode = "function")) {
    cmm_write_project_info(out_root)
  }
  junk <- c(
    list.files(file.path(out_root, "Tables"), pattern = "\\.tmp$", full.names = TRUE),
    file.path(out_root, "cmm_analysis_bundle.rds"),
    file.path(out_root, "Tables", "Batch_summary_all_units.xlsx"),
    file.path(out_root, "Tables", "Batch summary all units.xlsx"),
    file.path(out_root, "Tables", "Indicator_availability.xlsx"),
    file.path(out_root, "Tables", "Indicator availability.xlsx")
  )
  unlink(junk[file.exists(junk)])
  prune_src <- file.path(root, "R/pub_delivery_prune.R")
  if (file.exists(prune_src)) {
    source(prune_src, local = FALSE)
    if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
      try(pub_delivery_ensure_project_assets(out_root, proj), silent = TRUE)
    }
    if (exists("pub_prune_delivery_root", mode = "function")) {
      try(pub_prune_delivery_root(out_root), silent = TRUE)
    }
  }
  ctx$results$cmm_project_finalize <- res
  cli::cli_alert_success("CMM 项目发表收口: {out_root}")
  ctx
}

register_block("cmm_index_finalize", block_cmm_index_finalize, "CMM 指标级收口")
register_block("cmm_project_finalize", block_cmm_project_finalize, "CMM 文献全套表图收口")
