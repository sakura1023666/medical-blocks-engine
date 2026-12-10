#!/usr/bin/env Rscript
# 单库 ML horizon 交付收口（引擎级）：禁下划线 + Times + 小数位 scrub、
# Data/项目信息、白名单 prune、可选中期。
#
#   Rscript run/ml/finalize_ml_single_horizon_delivery.R \
#     --dir "G:/02block_result/31_crc/ml_40395549/summary_horizon36" \
#     --project "G:/02block_result/31_crc/ml_40395549" \
#     --client "筱筱" --midterm-no-date \
#     --report-title "结直肠癌术后总生存机器学习预后分析（36个月）"
#
# 默认在 CRC config 跑完后由 scripts/finalize_crc_horizons_delivery.R 调用。

args <- commandArgs(trailingOnly = TRUE)
get_opt <- function(flag, default = NULL) {
  hit <- which(args == flag)
  if (!length(hit) || hit[[1]] >= length(args)) return(default)
  i <- hit[[1]] + 1L
  parts <- character(0)
  while (i <= length(args) && !grepl("^--", args[[i]])) {
    parts <- c(parts, args[[i]])
    i <- i + 1L
  }
  if (!length(parts)) return(default)
  paste(parts, collapse = " ")
}
has_flag <- function(flag) flag %in% args

engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(engine) || !dir.exists(file.path(engine, "R"))) {
  engine <- "E:/01block/01Block-new-Final"
  if (!dir.exists(file.path(engine, "R"))) engine <- "/mnt/e/01block/01Block-new-Final"
}
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
setwd(engine)
source("R/utils.R", local = FALSE)
source("R/pub_delivery_prune.R", local = FALSE)
source("R/pub_software_versions.R", local = FALSE)
source("R/pub_figure_export.R", local = FALSE)

dir <- get_opt("--dir", "")
proj <- get_opt("--project", "")
client <- get_opt("--client", "筱筱")
report_title <- get_opt("--report-title", "")
no_date <- has_flag("--midterm-no-date") || identical(get_opt("--midterm-no-date", "1"), "1")
skip_midterm <- has_flag("--skip-midterm")
if (!nzchar(dir) || !dir.exists(dir)) stop("--dir 不存在: ", dir, call. = FALSE)
if (!nzchar(proj)) proj <- dirname(normalizePath(dir, winslash = "/"))

## 1) 图目录规范化 + scrub
pub_delivery_normalize_fig_tab_dirs(dir)
if (exists("pub_figure_ensure_formats", mode = "function")) {
  fig <- file.path(dir, "Figures")
  if (dir.exists(fig)) {
    tryCatch(
      pub_figure_ensure_formats(fig, config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE))),
      error = function(e) warning("pub_figure_ensure_formats: ", conditionMessage(e), call. = FALSE)
    )
  }
}

## 2) 展示层：禁下划线 + Times（优先 Linux python3）
.py <- Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = "")
if (!nzchar(.py)) {
  cands <- c(
    "/usr/bin/python3",
    "python3",
    file.path(Sys.getenv("LOCALAPPDATA", unset = ""), "Programs/Python/Python312/python.exe")
  )
  for (c in cands) {
    if (nzchar(c) && (file.exists(c) || identical(c, "python3"))) {
      .py <- c
      break
    }
  }
}
.run_py <- function(script, args_chr) {
  sp <- file.path(engine, "python", script)
  if (!file.exists(sp)) return(invisible(FALSE))
  st <- tryCatch(
    system2(.py, c(shQuote(sp), args_chr), stdout = TRUE, stderr = TRUE),
    error = function(e) e
  )
  if (inherits(st, "error")) {
    warning(script, ": ", conditionMessage(st), call. = FALSE)
    return(invisible(FALSE))
  }
  invisible(invisible(TRUE))
}
tabs <- file.path(dir, "Tables")
pdfs <- file.path(dir, "Figures", "pdf")
if (dir.exists(tabs)) {
  .run_py("pub_xlsx_scrub_display.py", c("--dir", tabs))
  .run_py("pub_xlsx_scrub_display.py", c("--dir", tabs, "--times-only"))
}
if (dir.exists(pdfs)) {
  .run_py("pub_pdf_scrub_display.py", c("--dir", pdfs))
  ## 禁止 --include-skipped：force_times 改字会把亚组森林 CI / Fig1 框 / LASSO 轴标弄出白块
  ## （OAScore 2026-12；CRC 2026-12 复现）。脆弱图须 R 端 Times 重导，见 pub_pdf_force_times SKIP_RE。
  .run_py("pub_pdf_force_times.py", c("--dir", pdfs))
}

## 3) Data + 项目信息
if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  tryCatch(
    pub_delivery_ensure_project_assets(dir, project_root = proj),
    error = function(e) warning("project assets: ", conditionMessage(e), call. = FALSE)
  )
}
## CRC 原始表常在 data/ 与 Data/
.data_src <- c(
  file.path(proj, "Data"),
  file.path(proj, "data")
)
for (ds in .data_src) {
  if (!dir.exists(ds)) next
  dest <- file.path(dir, "Data")
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  for (f in list.files(ds, full.names = TRUE)) {
    ## 只拷原始/审阅相关，跳过巨型中间 rds 可选：默认全拷
    file.copy(f, dest, recursive = TRUE, overwrite = TRUE)
  }
}

## 4) 项目信息（筱筱 / 无日期中期用）
info_path <- file.path(dir, "项目信息.md")
info_mid <- file.path(dir, "项目信息-中期.md")
.horizon <- {
  bn <- basename(normalizePath(dir, winslash = "/"))
  m <- regmatches(bn, regexpr("[0-9]{2}$", bn))
  if (length(m) && nzchar(m)) as.integer(m) else NA_integer_
}
if (!nzchar(report_title)) {
  report_title <- if (is.finite(.horizon)) {
    sprintf("结直肠癌术后总生存机器学习预后分析（%d个月）", .horizon)
  } else {
    "结直肠癌术后总生存机器学习预后分析"
  }
}
.info_lines <- c(
  paste0("客户: ", client),
  paste0("报告标题: ", report_title),
  "标题副题: 无",
  "类型: 中期分析结果",
  "暴露指标: 多变量机器学习特征（全变量筛选）",
  "结局: 结直肠癌术后总生存",
  "研究人群: 结直肠癌术后患者",
  "数据集: 自有数据",
  "分析方法: 预后机器学习（LASSO-Cox 特征筛选 + 六种生存模型）",
  "指标计算公式: 无单一复合暴露；入模特征经单因素 Cox、VIF、LASSO-Cox 与 KM Log-rank 门控筛选",
  if (is.finite(.horizon)) paste0("随访截断: 术后", .horizon, "个月") else NULL,
  "表格路径: Tables",
  "图片路径: Figures/pdf"
)
writeLines(.info_lines[!vapply(.info_lines, is.null, logical(1))], info_path, useBytes = TRUE)
writeLines(.info_lines[!vapply(.info_lines, is.null, logical(1))], info_mid, useBytes = TRUE)

## 5) Methods / 软件版本若缺失则从课题拷
if (!file.exists(file.path(dir, "Methods_software_versions.txt")) &&
    exists("pub_write_software_versions_txt", mode = "function")) {
  tryCatch(
    pub_write_software_versions_txt(file.path(dir, "Methods_software_versions.txt")),
    error = function(e) NULL
  )
}

## 6) 白名单 prune（中期前先 prune 一次中间垃圾）
pub_prune_delivery_root(dir)

## 7) 中期（可选；无日期）
if (!isTRUE(skip_midterm)) {
  skill <- file.path(engine, ".cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py")
  if (!file.exists(skill)) {
    skill <- file.path(
      Sys.getenv("HOME", unset = "/root"),
      ".cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py"
    )
  }
  if (file.exists(skill)) {
    message("Midterm inspect/build 留给 Agent 按 skill 写 content.json；此处仅保证项目信息就绪。")
    message("项目信息: ", info_mid)
    if (isTRUE(no_date)) message("中期封面: 无分析日期（midterm_no_date）")
  }
}

## 8) 再 prune：去掉 项目信息-中期.md 等合成输入
pub_prune_delivery_root(dir)

cat("FINALIZE_OK dir=", normalizePath(dir, winslash = "/"), "\n", sep = "")
