###############################################################################
# age_adjustment_sensitivity — Age 校正敏感性（Table S5 logistic / Table S6 Cox）
# register_block: "age_adjustment_sensitivity"
# 典型位置：sensitivity_cox_mice_bundle 之后、ckm_pub_finalize 之前（默认关闭）
#
# config$cum_egdr_kmeans$age_adjustment_sensitivity = list(
#   enable = FALSE,                 # TRUE 才导出；主文 Table2/S1 不覆盖
#   outcome = NULL,                 # 默认读 config$data$outcome_column
#   write_to_summary = TRUE,        # 同时写入 by_index/【success】*/summary_results/Tables
#   sidecar_subdir = "sensitivity_age"
# )
#
# 读：ctx$data$cleaned/imputed、eGDR_Class、ckm_model_sets（或 force_adjust）
# 写：Tables/Table S5…、Table S6…；ctx$results$age_adjustment_sensitivity
# 引擎：R/cum_egdr_kmeans_pub.R → ckm_stroke_export_age_adjustment_sensitivity
###############################################################################

block_age_adjustment_sensitivity <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "R/literature_ckm_cum_egdr.R"), local = FALSE)
  pub_helper <- file.path(root, "R/cum_egdr_kmeans_pub.R")
  if (file.exists(pub_helper)) source(pub_helper, local = FALSE)

  bl <- ctx$config$cum_egdr_kmeans %||% list()
  sa <- bl$age_adjustment_sensitivity %||% list()
  if (!isTRUE(sa$enable %||% FALSE)) {
    cli::cli_alert_info("age_adjustment_sensitivity: enable=FALSE，跳过")
    return(ctx)
  }
  if (!exists("ckm_stroke_export_age_adjustment_sensitivity", mode = "function")) {
    cli::cli_alert_warning("缺 ckm_stroke_export_age_adjustment_sensitivity；跳过")
    return(ctx)
  }

  idx <- as.character(ctx$config$incidence$index_var %||% bl$current_index %||% "eGDR")[1L]
  outcome <- as.character(
    sa$outcome %||% ctx$config$data$outcome_column %||% "Stroke"
  )[1L]
  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data) || !"eGDR_Class" %in% names(data)) {
    cli::cli_alert_warning("age_adjustment_sensitivity: 缺数据或 eGDR_Class")
    return(ctx)
  }
  if (!outcome %in% names(data) && "Cancer" %in% names(data)) {
    outcome <- "Cancer"
  }
  if (!outcome %in% names(data)) {
    cli::cli_alert_warning("age_adjustment_sensitivity: 缺结局列 {outcome}")
    return(ctx)
  }

  data <- ckm_stroke_harmonize_columns(data)
  if (!"status" %in% names(data)) {
    data$status <- as.integer(as.numeric(data[[outcome]]) == 1L)
  }
  data <- ckm_stroke_add_futime(data)
  if (!"futime" %in% names(data) || all(!is.finite(as.numeric(data$futime)))) {
    data$futime <- 4
  }
  cmap <- ckm_stroke_class_map_from_present(data$eGDR_Class)
  data <- ckm_stroke_attach_class_paper(data, "eGDR_Class", cmap)

  models_main <- ctx$results$ckm_model_sets %||%
    ckm_stroke_model_sets(bl, data, index_name = idx, outcome = outcome)
  if (exists("ckm_stroke_model_drop_exposure_components", mode = "function")) {
    models_main$Model2 <- ckm_stroke_model_drop_exposure_components(
      models_main$Model2, idx, bl
    )
    models_main$Model3 <- ckm_stroke_model_drop_exposure_components(
      models_main$Model3, idx, bl
    )
  }

  unit_tab <- file.path(
    ctx$config$project$output_dir %||% "Output", "by_index", idx, "Tables"
  )
  dir.create(unit_tab, recursive = TRUE, showWarnings = FALSE)

  .ckm_proj_root <- function() {
    out_root <- ctx$config$project$output_dir %||% "Output"
    sb_base <- (ctx$config$study_batch %||% list())$output_base %||% NULL
    sb_base %||% {
      p <- normalizePath(out_root, winslash = "/", mustWork = FALSE)
      if (grepl("/by_unit(/|$)", p)) sub("/by_unit(/.*)?$", "", p) else p
    }
  }
  # summary_results 路径（与 09 finalize 同口径）
  sr_tab <- NULL
  if (isTRUE(sa$write_to_summary %||% TRUE)) {
    sr_tab <- file.path(
      .ckm_proj_root(), "by_index", paste0("\u3010success\u3011", idx),
      "summary_results", "Tables"
    )
  }

  sidecar <- NULL
  if (nzchar(as.character(sa$sidecar_subdir %||% "sensitivity_age")[1L])) {
    sidecar <- file.path(
      .ckm_proj_root(), "by_index", paste0("\u3010success\u3011", idx),
      as.character(sa$sidecar_subdir %||% "sensitivity_age")[1L]
    )
  }

  targets <- unique(c(unit_tab, if (!is.null(sr_tab)) sr_tab))
  res_last <- NULL
  for (td in targets) {
    res_last <- ckm_stroke_export_age_adjustment_sensitivity(
      data = data,
      models_main = models_main,
      tables_dir = td,
      index_lab = idx,
      outcome = outcome,
      cmap = cmap,
      sidecar_dir = if (identical(td, sr_tab)) sidecar else NULL,
      protect_existing = TRUE
    )
  }

  ctx$results$age_adjustment_sensitivity <- res_last
  cli::cli_alert_success(
    "age_adjustment_sensitivity: Table S5/S6 已写 ({idx}; outcome={outcome})"
  )
  ctx
}

register_block(
  "age_adjustment_sensitivity",
  block_age_adjustment_sensitivity,
  "Age校正敏感性S5/S6"
)
