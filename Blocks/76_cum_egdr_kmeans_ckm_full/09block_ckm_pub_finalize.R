###############################################################################
# ckm_pub_finalize — 每指标独立 summary_results（并行不串台）
# register_block: "ckm_pub_finalize"
#
# 落盘：by_index/【success】<INDEX>/summary_results/{Tables,Figures}
# 文献版式 Methods / 软件版本 / 白名单 prune / 森林 md 回填：
#   ckm_stroke_finalize_summary_delivery()（R/cum_egdr_kmeans_pub.R）
# Data/ + 项目信息.md：pub_delivery_ensure_project_assets
# 交付白名单：Figures/Tables/Methods_*/中期/Data/项目信息
# 禁根级讲解稿 docx / README / reports
#
# 完整文献表图重编号仍建议 batch 后跑：
#   Rscript run/cum_egdr_kmeans_ckm/rebuild_publication*.R
###############################################################################

.ckm_pub_index_summary_root <- function(ctx, idx = NULL) {
  idx <- as.character(idx %||% ctx$config$incidence$index_var %||% "eGDR")[1L]
  out_root <- ctx$config$project$output_dir %||% "Output"
  sb_base <- (ctx$config$study_batch %||% list())$output_base %||% NULL
  proj_root <- sb_base %||% {
    p <- normalizePath(out_root, winslash = "/", mustWork = FALSE)
    if (grepl("/by_unit(/|$)", p)) {
      sub("/by_unit(/.*)?$", "", p)
    } else {
      p
    }
  }
  file.path(proj_root, "by_index", paste0("\u3010success\u3011", idx), "summary_results")
}

block_ckm_pub_finalize <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "Blocks/76_cum_egdr_kmeans_ckm_full/00common_ckm_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  if (file.exists(file.path(root, "R/pub_delivery_prune.R"))) {
    try(source(file.path(root, "R/pub_delivery_prune.R"), local = FALSE), silent = TRUE)
  }
  if (file.exists(file.path(root, "R/pub_figure_export.R"))) {
    try(source(file.path(root, "R/pub_figure_export.R"), local = FALSE), silent = TRUE)
  }

  idx <- as.character(ctx$config$incidence$index_var %||% "eGDR")[1L]
  ix_lab <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(idx)
  } else {
    gsub("_", " ", idx, fixed = TRUE)
  }
  out_root <- ctx$config$project$output_dir %||% "Output"
  sr <- .ckm_pub_index_summary_root(ctx, idx)
  bl <- ctx$config$cum_egdr_kmeans %||% list()

  legacy <- file.path(out_root, "by_index", idx)
  unit_fig <- if (dir.exists(file.path(legacy, "Figures"))) {
    file.path(legacy, "Figures")
  } else if (dir.exists(file.path(out_root, "Figures"))) {
    file.path(out_root, "Figures")
  } else {
    file.path(out_root, "by_index", idx, "Figures")
  }
  unit_tab <- if (dir.exists(file.path(legacy, "Tables"))) {
    file.path(legacy, "Tables")
  } else {
    file.path(out_root, "Tables")
  }

  dir.create(file.path(sr, "Tables"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(sr, "Figures"), recursive = TRUE, showWarnings = FALSE)

  if (dir.exists(unit_tab)) {
    for (f in list.files(unit_tab, full.names = TRUE)) {
      if (!dir.exists(f)) file.copy(f, file.path(sr, "Tables", basename(f)), overwrite = TRUE)
    }
  }
  if (dir.exists(unit_fig)) {
    if (exists("pub_figure_ensure_formats", mode = "function")) {
      tryCatch(
        pub_figure_ensure_formats(unit_fig, meta = list(index = idx), config = ctx$config),
        error = function(e) cli::cli_alert_warning("四目录: {e$message}")
      )
    }
    fig_files <- list.files(unit_fig, recursive = TRUE, full.names = TRUE)
    unit_fig_n <- normalizePath(unit_fig, winslash = "/", mustWork = FALSE)
    for (f in fig_files) {
      if (dir.exists(f)) next
      fn <- normalizePath(f, winslash = "/", mustWork = FALSE)
      rel <- substring(fn, nchar(unit_fig_n) + 2L)
      dest <- file.path(sr, "Figures", rel)
      dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
      file.copy(f, dest, overwrite = TRUE)
    }
  }

  # 发表收口：Methods / versions / scrub / 森林 md / 白名单（引擎级）
  models <- ctx$results$ckm_model_sets %||% list()
  n_analytic <- tryCatch({
    d <- ctx$data$imputed %||% ctx$data$cleaned
    if (is.null(d)) NA_integer_ else nrow(d)
  }, error = function(e) NA_integer_)
  outcome_lab <- as.character(
    ctx$config$data$outcome_label %||%
      ctx$config$data$outcome_column %||%
      "incident outcome"
  )[1L]
  forest_s2 <- file.path(sr, "Tables", "Figure_S2_forest_rows.csv")
  forest_s3 <- file.path(sr, "Tables", "Figure_S3_forest_rows.csv")
  if (!file.exists(forest_s2)) {
    forest_s2 <- file.path(unit_tab, "Figure_S2_forest_rows.csv")
  }
  if (!file.exists(forest_s3)) {
    forest_s3 <- file.path(unit_tab, "Figure_S3_forest_rows.csv")
  }
  if (exists("ckm_stroke_finalize_summary_delivery", mode = "function") &&
      isTRUE(bl$auto_finalize_delivery %||% TRUE)) {
    tryCatch(
      ckm_stroke_finalize_summary_delivery(
        summary_root = sr,
        index_lab = ix_lab,
        n_analytic = n_analytic,
        model2_covars = as.character(models$Model2 %||% character(0)),
        model3_covars = as.character(models$Model3 %||% character(0)),
        outcome_lab = outcome_lab,
        database = as.character(ctx$config$project$database %||% "ELSA")[1L],
        covariate_scheme = if (!is.null(bl$force_adjust_by_index[[idx]]) ||
          !is.null(bl$force_adjust_by_index[[toupper(idx)]])) {
          "prespecified"
        } else {
          "uv_vif"
        },
        forest_s2_rows = if (file.exists(forest_s2)) forest_s2 else NULL,
        forest_s3_rows = if (file.exists(forest_s3)) forest_s3 else NULL,
        prune = TRUE
      ),
      error = function(e) cli::cli_alert_warning("finalize_summary_delivery: {e$message}")
    )
  }

  # 不在交付根留 README（白名单外 → prune 会移走；此处不再写入）
  figs <- list.files(file.path(sr, "Figures"), recursive = TRUE, pattern = "\\.(pdf|png|tiff|md)$")
  tabs <- list.files(file.path(sr, "Tables"), recursive = TRUE)
  ctx$results$ckm_pub_finalize <- list(
    summary_results = sr, index = idx, n_fig = length(figs), n_tab = length(tabs)
  )
  cli::cli_alert_success(
    "发表收口 → by_index/\u3010success\u3011{idx}/summary_results: tables={length(tabs)} figures={length(figs)}"
  )
  ctx
}

register_block("ckm_pub_finalize", block_ckm_pub_finalize, "CKM每指标summary_results收口")
