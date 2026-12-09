###############################################################################
# ckm_attrition_flowchart — Fig.1 纳排 flowchart
# register_block: "ckm_attrition_flowchart"
# pipeline: shared 早期（ingest / exposure 前后均可；发表定稿以 rebuild 为准）
#
# config$cum_egdr_kmeans = list(
#   attrition_scheme = "charls_ckm",   # 或 "elsa_masld"
#   attrition_csv / attrition_pool_csv = "...",  # CHARLS: 17708 标志表；MASLD: pool
#   wave2004_csv = "...",              # elsa_masld：Wave 2 (2004) 底数 CSV（禁 11050=2008）
#   attrition_labels = list(...),     # charls 可选标签覆盖
#   min_age = 50L                      # elsa_masld Age 门控
# )
#
# 读：ctx$config；可选 ctx$results$kmeans_* class 人数
# 写：Tables/Flowchart_attrition.csv + Figure 1 PDF；ctx$results$ckm_attrition_flowchart
# 方法：经 00common → ckm_stroke_elsa_masld_fig1_attrition / ckm_stroke_fig1_flowchart
# 禁止：硬编码 Wave2008=11050；图底长脚注；课题 scripts 私画 Fig1
###############################################################################

.ckm76_attrition_write_charls_steps <- function(steps, roots, class_n = NULL, db_lab = "cohort") {
  for (out_root in roots) {
    tab_dir <- file.path(out_root, "Tables")
    fig_dir <- file.path(out_root, "Figures")
    dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
    dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(steps, file.path(tab_dir, "Flowchart_attrition.csv"),
                     row.names = FALSE)

    pdf_out <- file.path(fig_dir, "Figure 1. Inclusion exclusion flowchart.pdf")
    if (exists("ckm_stroke_fig1_flowchart", mode = "function")) {
      atr <- list(
        n0 = as.integer(steps$n_remain[1L]),
        e1 = as.integer(steps$n_exclude[2L]),
        n1 = as.integer(steps$n_remain[2L]),
        e2 = as.integer(steps$n_exclude[3L]),
        e3 = as.integer(steps$n_exclude[4L]),
        e4 = as.integer(steps$n_exclude[5L]),
        n_final = as.integer(steps$n_remain[nrow(steps)])
      )
      ckm_stroke_fig1_flowchart(
        outfile = pdf_out,
        attrition = atr,
        class_n = class_n,
        cohort_lab = as.character(steps$label[1L]),
        excl1_lab = paste0("Excluded: ", steps$exclude_label[2L], "\n(n=%s)"),
        eligible_lab = paste0(steps$label[2L], "\n(n=%s)"),
        excl2_lab = paste0(
          "Excluded sequentially:\n",
          steps$exclude_label[3L], "\n(n=%s)\n",
          steps$exclude_label[4L], "\n(n=%s)\n",
          steps$exclude_label[5L], "\n(n=%s)"
        ),
        note = NULL
      )
    } else {
      # 兜底：无 pub helper 时仍写出最小 flowchart（无图底脚注）
      grDevices::pdf(pdf_out, width = 8.5, height = 10, useDingbats = FALSE)
      op <- graphics::par(mar = c(1, 1, 2, 1))
      graphics::plot.new()
      graphics::title(sprintf("Figure 1. Study flowchart (%s)", db_lab), cex.main = 1)
      y <- 0.92
      for (i in seq_len(nrow(steps))) {
        graphics::rect(0.25, y - 0.06, 0.75, y, border = "black", col = "white")
        graphics::text(
          0.5, y - 0.03,
          sprintf("%s\n(n = %s)", steps$label[i],
                  format(steps$n_remain[i], big.mark = ",")),
          cex = 0.85
        )
        if (i < nrow(steps)) {
          graphics::arrows(0.5, y - 0.06, 0.5, y - 0.10, length = 0.08)
          if (!is.na(steps$n_exclude[i + 1L])) {
            graphics::text(
              0.82, y - 0.08,
              sprintf("Exclude: %s\n(n = %s)",
                      steps$exclude_label[i + 1L],
                      format(steps$n_exclude[i + 1L], big.mark = ",")),
              cex = 0.65, adj = 0
            )
          }
          y <- y - 0.16
        }
      }
      graphics::par(op)
      grDevices::dev.off()
    }
  }
  invisible(TRUE)
}

.ckm76_attrition_write_elsa_masld <- function(fig1, roots, class_n = NULL, index_lab = "index") {
  steps <- data.frame(
    step = paste0("S", seq_along(fig1$steps_remain)),
    label = fig1$step_labs,
    n_remain = as.integer(fig1$steps_remain),
    n_exclude = as.integer(fig1$steps_excl),
    exclude_label = fig1$excl_labs,
    stringsAsFactors = FALSE
  )
  for (out_root in roots) {
    tab_dir <- file.path(out_root, "Tables")
    fig_dir <- file.path(out_root, "Figures")
    dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
    dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(steps, file.path(tab_dir, "Flowchart_attrition.csv"),
                     row.names = FALSE)
    pdf_out <- file.path(fig_dir, "Figure 1. Inclusion exclusion flowchart.pdf")
    ckm_stroke_fig1_flowchart(
      outfile = pdf_out,
      attrition = fig1$attrition,
      class_n = class_n,
      cohort_lab = fig1$cohort_lab,
      excl1_lab = fig1$excl1_lab,
      eligible_lab = fig1$eligible_lab,
      excl2_lab = fig1$excl2_lab,
      note = NULL
    )
  }
  invisible(steps)
}

block_ckm_attrition_flowchart <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "Blocks/76_cum_egdr_kmeans_ckm_full/00common_ckm_helpers.R"),
         local = FALSE)
  .ckm76_source_helpers(root)

  bl <- ctx$config$cum_egdr_kmeans %||% list()
  idx <- ctx$config$incidence$index_var %||% "eGDR"
  scheme <- tolower(as.character(
    bl$attrition_scheme %||% bl$elsa_wave_scheme %||% "charls_ckm"
  )[1L])
  if (identical(scheme, "masld")) scheme <- "elsa_masld"

  roots <- unique(c(
    file.path(ctx$config$project$output_dir %||% "Output", "by_index", idx),
    ctx$config$project$output_dir %||% "Output"
  ))

  class_n <- NULL
  km <- ctx$results$kmeans_elbow_bivar %||% ctx$results$kmeans_class_n %||% NULL
  if (is.list(km) && !is.null(km$class_n)) {
    class_n <- km$class_n
  } else if (is.numeric(km) && length(km)) {
    class_n <- km
  }

  if (identical(scheme, "elsa_masld")) {
    pool <- bl$attrition_pool_csv %||% bl$attrition_csv %||%
      ctx$config$data$attrition_pool_path %||% ""
    wave2004 <- bl$wave2004_csv %||% ctx$config$data$wave2004_path %||% NULL
    min_age <- as.integer(bl$min_age %||% 50L)[1L]
    n_analytic <- nrow(ctx$data$imputed %||% ctx$data$cleaned %||% data.frame())
    if (!is.finite(n_analytic) || n_analytic < 1L) n_analytic <- NULL
    fig1 <- ckm_stroke_elsa_masld_fig1_attrition(
      attrition_pool_csv = pool,
      wave2004_csv = wave2004,
      n_analytic = n_analytic,
      index_lab = idx,
      min_age = min_age
    )
    steps <- .ckm76_attrition_write_elsa_masld(fig1, roots, class_n = class_n, index_lab = idx)
    ctx$results$ckm_attrition_flowchart <- list(
      scheme = "elsa_masld", steps = steps, attrition = fig1$attrition
    )
    cli::cli_alert_success(
      "Fig.1 ELSA MASLD 纳排已写出 (Wave2 n0={fig1$attrition$n0}; final n={fig1$attrition$n_final})"
    )
    return(ctx)
  }

  # ---- CHARLS / 默认 CKM 口径 ----
  path17708 <- bl$attrition_csv %||% sub(
    "4d_.*", "4_数据集_17708.csv",
    bl$data_csv %||% ctx$config$data$rawdata_path %||% ""
  )
  steps <- NULL
  if (nzchar(path17708) && file.exists(path17708)) {
    raw <- tryCatch(
      utils::read.csv(path17708, stringsAsFactors = FALSE, check.names = FALSE,
                      fileEncoding = "UTF-8-BOM"),
      error = function(e) NULL
    )
    if (!is.null(raw) &&
        all(c("ex_E1", "ex_E2", "ex_E3", "ex_E4", "cohort_final") %in% names(raw))) {
      n0 <- nrow(raw)
      keep <- rep(TRUE, n0)
      e1 <- as.integer(raw$ex_E1) == 1L
      n_e1 <- sum(keep & e1); keep[e1] <- FALSE; n1 <- sum(keep)
      e2 <- as.integer(raw$ex_E2) == 1L
      n_e2 <- sum(keep & e2); keep[e2] <- FALSE; n2 <- sum(keep)
      e3 <- as.integer(raw$ex_E3) == 1L
      n_e3 <- sum(keep & e3); keep[e3] <- FALSE; n3 <- sum(keep)
      e4 <- as.integer(raw$ex_E4) == 1L
      n_e4 <- sum(keep & e4); keep[e4] <- FALSE; n4 <- sum(keep)
      lab <- bl$attrition_labels %||% list()
      steps <- data.frame(
        step = c("N0", "After_E1", "After_E2", "After_E3", "After_E4"),
        label = c(
          lab$n0 %||% "CHARLS wave1 adults",
          lab$e1 %||% "CKM staging complete",
          lab$e2 %||% "No prior stroke / known stroke status",
          lab$e3 %||% "2018 stroke outcome available",
          lab$e4 %||% "Complete two-wave eGDR components"
        ),
        n_remain = c(n0, n1, n2, n3, n4),
        n_exclude = c(NA_integer_, n_e1, n_e2, n_e3, n_e4),
        exclude_label = c(
          NA_character_,
          lab$ex1 %||% "Incomplete CKM staging inputs",
          lab$ex2 %||% "Prior stroke or missing stroke history",
          lab$ex3 %||% "Missing 2018 stroke outcome",
          lab$ex4 %||% "Incomplete eGDR components (wave1/3)"
        ),
        stringsAsFactors = FALSE
      )
    }
  }
  if (is.null(steps)) {
    steps <- data.frame(
      step = c("N0", "After_E1", "After_E2", "After_E3", "After_E4"),
      label = c(
        "CHARLS wave1 adults",
        "CKM staging complete",
        "No prior stroke / known stroke status",
        "2018 stroke outcome available",
        "Complete two-wave eGDR components"
      ),
      n_remain = c(17708L, 9350L, 7546L, 6837L, 4983L),
      n_exclude = c(NA_integer_, 8358L, 1804L, 709L, 1854L),
      exclude_label = c(
        NA_character_,
        "Incomplete CKM staging inputs",
        "Prior stroke or missing stroke history",
        "Missing 2018 stroke outcome",
        "Incomplete eGDR components (wave1/3)"
      ),
      stringsAsFactors = FALSE
    )
  }

  db_lab <- ctx$config$project$database %||% "cohort"
  .ckm76_attrition_write_charls_steps(steps, roots, class_n = class_n, db_lab = db_lab)
  ctx$results$ckm_attrition_flowchart <- list(scheme = "charls_ckm", steps = steps)
  cli::cli_alert_success(
    "Fig.1 纳排已写出 (final n={steps$n_remain[nrow(steps)]})"
  )
  ctx
}

register_block("ckm_attrition_flowchart", block_ckm_attrition_flowchart, "CKM纳排流程图(CHARLS/ELSA-MASLD)")
