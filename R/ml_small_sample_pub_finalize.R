###############################################################################
# ml_small_sample_pub_finalize — 小样本 ML / 单库 summary_results 发表收口（引擎级）
#
# 全项目口径（与 pub_delivery_whitelist / pub_digits / Times / 禁下划线一致）：
#   1) pub_delivery_scrub_display（xlsx Times + 禁下划线；PDF/image_information）
#   2) pub_figure_ensure_formats（默认 PDF + image_information）
#   3) pub_delivery_ensure_project_assets（Data/ + 项目信息.md）
#   4) Methods md / software versions（可传入或保留已有）
#   5) pub_prune_delivery_root（交付根白名单）
#   6) 可选：pub_qc_run_after_project
#
# 中期 PDF：Nature P0 清零后由 Agent 按 Aiya-NB004 出；本函数不替写叙述，
# 但写入 项目信息-中期.md 模板字段（客户 / 无日期），供 build 读取。
###############################################################################

ml_small_sample_pub_finalize <- function(summary_root,
                                         project_root = NULL,
                                         engine_root = NULL,
                                         methods_md = NULL,
                                         software_txt = NULL,
                                         midterm_client = NULL,
                                         midterm_no_date = TRUE,
                                         midterm_title = NULL,
                                         run_structure_qc = TRUE,
                                         prune = TRUE,
                                         scrub = TRUE) {
  summary_root <- normalizePath(as.character(summary_root)[1L], winslash = "/", mustWork = TRUE)
  engine_root <- as.character(engine_root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""))[1L]
  if (!nzchar(engine_root) || !dir.exists(file.path(engine_root, "R"))) {
    engine_root <- "/mnt/e/01block/01Block-new-Final"
  }
  Sys.setenv(MEDICAL_BLOCKS_ROOT = engine_root)
  for (f in c(
    "R/utils.R", "R/pub_delivery_prune.R", "R/pub_figure_export.R",
    "R/pub_xlsx_surgical.R", "R/pub_software_versions.R", "R/pub_qc_after_finalize.R"
  )) {
    fp <- file.path(engine_root, f)
    if (file.exists(fp)) try(source(fp, local = FALSE), silent = TRUE)
  }

  if (is.null(project_root) || !nzchar(as.character(project_root)[1L])) {
    project_root <- dirname(summary_root)
  }
  project_root <- normalizePath(as.character(project_root)[1L], winslash = "/", mustWork = FALSE)

  ## 1) 展示层
  if (isTRUE(scrub) && exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(
      pub_delivery_scrub_display(summary_root, root = engine_root),
      error = function(e) warning("pub_delivery_scrub_display: ", conditionMessage(e))
    )
  }

  ## 2) 图目录
  fig <- file.path(summary_root, "Figures")
  if (dir.exists(fig) && exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(
      pub_figure_ensure_formats(fig, config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE))),
      error = function(e) warning("pub_figure_ensure_formats: ", conditionMessage(e))
    )
  }

  ## 3) Data + 项目信息
  if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
    tryCatch(
      pub_delivery_ensure_project_assets(summary_root, project_root = project_root),
      error = function(e) warning("pub_delivery_ensure_project_assets: ", conditionMessage(e))
    )
  }

  ## 4) Methods / software（若传入则覆盖；否则保留已有）
  if (!is.null(methods_md) && length(methods_md)) {
    writeLines(as.character(methods_md), file.path(summary_root, "Methods_statistical_analysis.md"), useBytes = TRUE)
  }
  if (!is.null(software_txt) && length(software_txt)) {
    writeLines(as.character(software_txt), file.path(summary_root, "Methods_software_versions.txt"), useBytes = TRUE)
  }

  ## 5) 中期输入字段（客户名 / 无日期）；不在此合成 PDF
  if (!is.null(midterm_client) && nzchar(as.character(midterm_client)[1L])) {
    info_mid <- file.path(summary_root, "项目信息-中期.md")
    info_pub <- file.path(summary_root, "项目信息.md")
    .lines <- c(
      paste0("客户: ", as.character(midterm_client)[1L]),
      if (!is.null(midterm_title) && nzchar(midterm_title)) paste0("报告标题: ", midterm_title) else NULL,
      "类型: 中期分析结果",
      if (isTRUE(midterm_no_date)) "分析日期: 无" else NULL,
      "midterm_no_date: TRUE"
    )
    .lines <- .lines[!vapply(.lines, is.null, logical(1))]
    ## 若已有结构化项目信息则合并关键字段
    if (file.exists(info_pub)) {
      old <- readLines(info_pub, warn = FALSE, encoding = "UTF-8")
      if (!any(grepl("^客户\\s*[:：]", old))) {
        writeLines(c(.lines, "", old), info_pub, useBytes = TRUE)
      } else {
        old <- sub("^客户\\s*[:：].*$", paste0("客户: ", midterm_client), old)
        if (isTRUE(midterm_no_date) && !any(grepl("分析日期", old))) {
          old <- c(old, "分析日期: 无")
        }
        if (!is.null(midterm_title) && nzchar(midterm_title) && !any(grepl("^报告标题", old))) {
          old <- c(paste0("报告标题: ", midterm_title), old)
        }
        writeLines(old, info_pub, useBytes = TRUE)
      }
    } else {
      writeLines(.lines, info_pub, useBytes = TRUE)
    }
    writeLines(
      c(
        .lines,
        "表格路径: Tables",
        "图片路径: Figures"
      ),
      info_mid,
      useBytes = TRUE
    )
  }

  ## 6) 结构 QC（CLI 兼容：只传 project_root）
  qc <- NULL
  if (isTRUE(run_structure_qc) && exists("pub_qc_run_after_project", mode = "function")) {
    qc <- tryCatch(
      pub_qc_run_after_project(project_root = project_root),
      error = function(e) {
        warning("pub_qc_run_after_project: ", conditionMessage(e))
        NULL
      }
    )
  }

  ## 7) prune（中期 PDF 生成后应再 prune 一次；此处先清非白名单）
  if (isTRUE(prune) && exists("pub_prune_delivery_root", mode = "function")) {
    tryCatch(
      pub_prune_delivery_root(summary_root, keep_raster = FALSE),
      error = function(e) warning("pub_prune_delivery_root: ", conditionMessage(e))
    )
  }

  invisible(list(summary_root = summary_root, qc = qc, engine = engine_root))
}
