#!/usr/bin/env Rscript
# AHF Sodium + eGFR → 课题级 summary_all（去重共享件 + 分指标建模 + 交叉关联）
#
#   Rscript run/trajectory_prognosis/build_ahf_summary_all.R
#   Rscript run/trajectory_prognosis/build_ahf_summary_all.R --skip-midterm
#
# 编号方案见写出的 README_numbering.md

suppressPackageStartupMessages({
  options(warn = 1)
  library(dplyr)
  library(survival)
  library(ggplot2)
  library(data.table)
  library(openxlsx)
})

.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)
source("R/utils.R")
source("R/pub_xlsx_surgical.R")
source("R/pub_figure_export.R")
source("R/trajectory_fcimb_delivery_finalize.R")

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}
.has <- function(flag) flag %in% .args

proj <- .get(
  "--proj",
  "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
)
sr_all <- file.path(proj, "summary_all")
ix_sodium <- file.path(proj, "by_index/\u3010success\u3011Sodium/summary_results")
ix_egfr <- file.path(proj, "by_index/\u3010success\u3011eGFR/summary_results")
stopifnot(dir.exists(ix_sodium), dir.exists(ix_egfr))

fig_pdf <- file.path(sr_all, "Figures/pdf")
fig_md <- file.path(sr_all, "Figures/image_information")
tab_dir <- file.path(sr_all, "Tables")
internal <- file.path(sr_all, "_internal")
for (d in c(fig_pdf, fig_md, tab_dir, internal))
  dir.create(d, recursive = TRUE, showWarnings = FALSE)

.font <- tryCatch(resolve_plot_font_family(), error = function(e) "Liberation Serif")

.copy_fig <- function(src_root, old_bn, new_bn, md_extra = NULL) {
  sp <- file.path(src_root, "Figures/pdf", old_bn)
  if (!file.exists(sp)) {
    cli::cli_alert_warning("缺图: {old_bn}")
    return(invisible(FALSE))
  }
  file.copy(sp, file.path(fig_pdf, new_bn), overwrite = TRUE)
  sm <- file.path(src_root, "Figures/image_information", sub("\\.pdf$", ".md", old_bn))
  dm <- file.path(fig_md, sub("\\.pdf$", ".md", new_bn))
  if (file.exists(sm)) {
    lines <- readLines(sm, warn = FALSE)
    lines[1] <- paste0("# ", sub("\\.pdf$", "", new_bn))
    if (!is.null(md_extra) && length(md_extra))
      lines <- c(lines, "", md_extra)
    writeLines(lines, dm)
  } else {
    writeLines(c(
      paste0("# ", sub("\\.pdf$", "", new_bn)),
      "", "## 图面说明", "", "见原指标 summary_results。", "",
      "## 分析上下文", "", "- 数据库：MIMIC-IV / eICU；AHF Sodium+eGFR summary_all", ""
    ), dm)
  }
  invisible(TRUE)
}

.copy_tab <- function(src_root, old_bn, new_bn) {
  sp <- file.path(src_root, "Tables", old_bn)
  if (!file.exists(sp) && grepl("28-day mortality", old_bn, fixed = TRUE)) {
    alt <- gsub("28-day mortality", "28-day in-hospital mortality", old_bn, fixed = TRUE)
    alt_sp <- file.path(src_root, "Tables", alt)
    if (file.exists(alt_sp)) sp <- alt_sp
  }
  if (!file.exists(sp)) {
    cli::cli_alert_warning("缺表: {old_bn}")
    return(invisible(FALSE))
  }
  if (grepl("28-day mortality", new_bn, fixed = TRUE) &&
      !grepl("in-hospital", new_bn, fixed = TRUE)) {
    new_bn <- gsub("28-day mortality", "28-day in-hospital mortality", new_bn, fixed = TRUE)
  }
  dp <- file.path(tab_dir, new_bn)
  file.copy(sp, dp, overwrite = TRUE)
  # A1 题名对齐文件名（函数签名只有 tab_dir；files= 会报错并被吞掉）
  tryCatch({
    if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function"))
      pub_sync_xlsx_a1_titles_to_filenames(tab_dir)
  }, error = function(e) NULL)
  invisible(TRUE)
}

# ── 0) 编号说明 ──────────────────────────────────────────────────────────────
writeLines(c(
  "# AHF summary_all 编号方案（Sodium + eGFR）",
  "",
  "## 原则",
  "- 两指标各自 JLCM 建模（ng=2）；课题级只交一份共享纳排/基线。",
  "- 指标特异轨迹/KM/动态预测/PAMM/敏感性保留，去掉重复的纳排图与重复基线。",
  "- 新增交叉组合：类别列联 + 互调关联（MIMIC 发现集）。",
  "- eGFR 外验 Fig S2 仅交 MIMIC 面板（eICU 后期事件过少）。",
  "",
  "## Figures",
  "| 编号 | 内容 | 来源 |",
  "|---|---|---|",
  "| Figure 1 | 纳排流程图（共用） | Sodium S1 |",
  "| Figure 2 | Sodium 轨迹（a MIMIC / b eICU） | Sodium Fig1 |",
  "| Figure 3 | eGFR 轨迹（a MIMIC / b eICU） | eGFR Fig1 |",
  "| Figure 4 | Sodium 类别 KM | Sodium Fig2 |",
  "| Figure 5 | eGFR 类别 KM | eGFR Fig2 |",
  "| Figure 6 | Sodium 动态预测（发现集） | Sodium Fig3 |",
  "| Figure 7 | Sodium 动态预测（外验） | Sodium Fig4 |",
  "| Figure 8 | eGFR 动态预测（发现集） | eGFR Fig3 |",
  "| Figure 9 | eGFR 动态预测（外验） | eGFR Fig4 |",
  "| Figure 10 | Sodium PAMM | Sodium Fig5 |",
  "| Figure 11 | eGFR PAMM | eGFR Fig5 |",
  "| Figure 12 | Sodium×eGFR 轨迹类别交叉（列联热图） | 新建 |",
  "| Figure 13 | 互调后类别—死亡关联森林图 | 新建 |",
  "| Figure S1 | Sodium 动态 vs 静态 AUC（双库） | Sodium S2 |",
  "| Figure S2 | eGFR 动态 vs 静态 AUC（仅 MIMIC） | eGFR S2 裁剪 |",
  "| Figure S3 | Sodium PAMM Log-HR 面 | Sodium S3 |",
  "| Figure S4 | eGFR PAMM Log-HR 面 | eGFR S3 |",
  "| Figure S5–S7 | Sodium 敏感性 S4–S6 | Sodium |",
  "| Figure S8–S10 | eGFR 敏感性 S4–S6 | eGFR |",
  "",
  "## Tables",
  "| 编号 | 内容 |",
  "|---|---|",
  "| Table 1 | 基线（发现+外验）；Exposure 同时含 Sodium 与 eGFR |",
  "| Table 2 | Sodium×eGFR 类别交叉及 28 天死亡率 |",
  "| Table 3 | 互调 Cox：类别 / 连续暴露 → 28 天死亡（MIMIC） |",
  "| Table S1–S2 | Included vs excluded（发现/外验，共用，取 Sodium） |",
  "| Table S3–S6 | Sodium 选类指标与后验（发现/外验） |",
  "| Table S7–S10 | eGFR 选类指标与后验（发现/外验） |",
  "| Table S11–S12 | Sodium 时变 HR（发现/外验） |",
  "| Table S13–S14 | eGFR 时变 HR（发现/外验） |",
  "| Table S15–S16 | Sodium 暴露负荷关联（发现/外验） |",
  "| Table S17–S18 | eGFR 暴露负荷关联（发现/外验） |",
  "| Table S19 | Sodium 类别—死亡 |",
  "| Table S20 | eGFR 类别—死亡 |",
  ""
), file.path(sr_all, "README_numbering.md"))

cli::cli_h1("1) 复制共享 + 分指标图/表")

# 清空旧 pdf/xlsx（保留 _internal）
unlink(list.files(fig_pdf, full.names = TRUE))
unlink(list.files(fig_md, full.names = TRUE))
unlink(list.files(tab_dir, pattern = "\\.xlsx$", full.names = TRUE))

# Figures
.copy_fig(ix_sodium, "Figure S1. Flowchart of patient selection.pdf",
          "Figure 1. Flowchart of patient selection.pdf",
          c("### summary_all 说明", "课题级共用纳排图（不再为每个指标各放一张）。"))
.copy_fig(ix_sodium, "Figure 1. Trajectory of Sodium latent classes.pdf",
          "Figure 2. Trajectory of Sodium latent classes.pdf")
.copy_fig(ix_egfr, "Figure 1. Trajectory of eGFR latent classes.pdf",
          "Figure 3. Trajectory of eGFR latent classes.pdf")
.copy_fig(ix_sodium, "Figure 2. Kaplan Meier survival by trajectory class.pdf",
          "Figure 4. Kaplan Meier survival by Sodium trajectory class.pdf")
.copy_fig(ix_egfr, "Figure 2. Kaplan Meier survival by trajectory class.pdf",
          "Figure 5. Kaplan Meier survival by eGFR trajectory class.pdf")
.copy_fig(ix_sodium, "Figure 3. Dynamic prediction of Sodium trajectory.pdf",
          "Figure 6. Dynamic prediction of Sodium trajectory (derivation).pdf")
.copy_fig(ix_sodium, "Figure 4. Dynamic prediction of Sodium trajectory.pdf",
          "Figure 7. Dynamic prediction of Sodium trajectory (validation).pdf")
.copy_fig(ix_egfr, "Figure 3. Dynamic prediction of eGFR trajectory.pdf",
          "Figure 8. Dynamic prediction of eGFR trajectory (derivation).pdf")
.copy_fig(ix_egfr, "Figure 4. Dynamic prediction of eGFR trajectory.pdf",
          "Figure 9. Dynamic prediction of eGFR trajectory (validation).pdf")
.copy_fig(ix_sodium, "Figure 5. PAMM time-varying association.pdf",
          "Figure 10. PAMM time-varying association for Sodium.pdf")
.copy_fig(ix_egfr, "Figure 5. PAMM time-varying association.pdf",
          "Figure 11. PAMM time-varying association for eGFR.pdf")
# 原 Fig6 PAMM 第二张若存在，并入对应指标补充编号旁路到 _internal 不进主序号
for (ix_root in c(ix_sodium, ix_egfr)) {
  extra <- file.path(ix_root, "Figures/pdf/Figure 6. PAMM time-varying association.pdf")
  if (file.exists(extra)) {
    lab <- if (grepl("Sodium", ix_root)) "Sodium" else "eGFR"
    file.copy(extra, file.path(internal, paste0("Figure_PAMM_extra_", lab, ".pdf")), overwrite = TRUE)
  }
}

.copy_fig(ix_sodium, "Figure S2. Dynamic versus static prediction discrimination.pdf",
          "Figure S1. Dynamic versus static prediction discrimination Sodium.pdf")

# eGFR S2：从原双面板裁 MIMIC（上半）——用 PyMuPDF 裁页高一半
.egfr_s2_src <- file.path(ix_egfr, "Figures/pdf/Figure S2. Dynamic versus static prediction discrimination.pdf")
.egfr_s2_dst <- file.path(fig_pdf, "Figure S2. Dynamic versus static prediction discrimination eGFR derivation.pdf")
if (file.exists(.egfr_s2_src)) {
  ok_crop <- FALSE
  tryCatch({
    .pyf <- tempfile(fileext = ".py")
    .py_str <- function(x) sprintf("%s", jsonlite::toJSON(as.character(x), auto_unbox = TRUE))
    writeLines(c(
      "import fitz",
      sprintf("src = %s", .py_str(.egfr_s2_src)),
      sprintf("dst = %s", .py_str(.egfr_s2_dst)),
      "doc = fitz.open(src)",
      "page = doc[0]",
      "r = page.rect",
      "clip = fitz.Rect(r.x0, r.y0, r.x1, r.y0 + r.height * 0.52)",
      "new = fitz.open()",
      "np = new.new_page(width=r.width, height=clip.height)",
      "np.show_pdf_page(np.rect, doc, 0, clip=clip)",
      "new.save(dst)",
      "new.close()",
      "doc.close()",
      "print('OK')"
    ), .pyf)
    out <- system2("python3", args = .pyf, stdout = TRUE, stderr = TRUE)
    unlink(.pyf)
    ok_crop <- any(grepl("OK", out)) && file.exists(.egfr_s2_dst)
  }, error = function(e) NULL)
  if (!ok_crop) {
    file.copy(.egfr_s2_src, .egfr_s2_dst, overwrite = TRUE)
    cli::cli_alert_warning("eGFR S2 裁剪失败，暂拷贝原双面板；请人工核验")
  } else {
    cli::cli_alert_success("eGFR S2 已裁为 MIMIC 单面板")
  }
  writeLines(c(
    "# Figure S2. Dynamic versus static prediction discrimination eGFR derivation",
    "",
    "## 图面说明",
    "",
    "仅展示 **MIMIC-IV 发现集** 动态 vs 静态 time-dependent AUC（Day1–14）。",
    "eICU 外验因 eGFR 轨迹覆盖少（landmark 可估 n 降至数百、后期事件个位数），",
    "D5 后 CI 发散、D9+ AUC 不可估，**不并入本图**，避免误读。",
    "",
    "## 分析上下文",
    "",
    "- 暴露：eGFR；结局：28-day mortality",
    "- 数据库：MIMIC-IV derivation only（summary_all 口径）",
    "- 是否拼图：否",
    ""
  ), file.path(fig_md, "Figure S2. Dynamic versus static prediction discrimination eGFR derivation.md"))
}

.copy_fig(ix_sodium, "Figure S3. PAMM time-varying Log HR surface.pdf",
          "Figure S3. PAMM time-varying Log HR surface Sodium.pdf")
.copy_fig(ix_egfr, "Figure S3. PAMM time-varying Log HR surface.pdf",
          "Figure S4. PAMM time-varying Log HR surface eGFR.pdf")

.copy_fig(ix_sodium, "Figure S4. Sensitivity trajectory 28d complete follow-up.pdf",
          "Figure S5. Sensitivity trajectory 28d complete follow-up Sodium.pdf")
.copy_fig(ix_sodium, "Figure S5. Sensitivity dynamic prediction by landmark.pdf",
          "Figure S6. Sensitivity dynamic prediction by landmark Sodium.pdf")
.copy_fig(ix_sodium, "Figure S6. Sensitivity PAMM time-varying association.pdf",
          "Figure S7. Sensitivity PAMM time-varying association Sodium.pdf")
.copy_fig(ix_egfr, "Figure S4. Sensitivity trajectory 28d complete follow-up.pdf",
          "Figure S8. Sensitivity trajectory 28d complete follow-up eGFR.pdf")
.copy_fig(ix_egfr, "Figure S5. Sensitivity dynamic prediction by landmark.pdf",
          "Figure S9. Sensitivity dynamic prediction by landmark eGFR.pdf")
.copy_fig(ix_egfr, "Figure S6. Sensitivity PAMM time-varying association.pdf",
          "Figure S10. Sensitivity PAMM time-varying association eGFR.pdf")

# Tables shared + per-index
.copy_tab(ix_sodium, "Table S1. Included vs excluded baseline comparison in the derivation cohort.xlsx",
          "Table S1. Included vs excluded baseline comparison in the derivation cohort.xlsx")
.copy_tab(ix_sodium, "Table S2. Included vs excluded baseline comparison in the validation cohort.xlsx",
          "Table S2. Included vs excluded baseline comparison in the validation cohort.xlsx")

.copy_tab(ix_sodium, "Table S3. Model fit metrics for determining the optimal number of classes in the derivation cohort.xlsx",
          "Table S3. Model fit metrics for Sodium classes in the derivation cohort.xlsx")
.copy_tab(ix_sodium, "Table S4. Mean posterior probabilities for candidate latent class solutions in the derivation cohort.xlsx",
          "Table S4. Mean posterior probabilities for Sodium classes in the derivation cohort.xlsx")
.copy_tab(ix_sodium, "Table S5. Model fit metrics for determining the optimal number of classes in the validation cohort.xlsx",
          "Table S5. Model fit metrics for Sodium classes in the validation cohort.xlsx")
.copy_tab(ix_sodium, "Table S6. Mean posterior probabilities for candidate latent class solutions in the validation cohort.xlsx",
          "Table S6. Mean posterior probabilities for Sodium classes in the validation cohort.xlsx")

.copy_tab(ix_egfr, "Table S3. Model fit metrics for determining the optimal number of classes in the derivation cohort.xlsx",
          "Table S7. Model fit metrics for eGFR classes in the derivation cohort.xlsx")
.copy_tab(ix_egfr, "Table S4. Mean posterior probabilities for candidate latent class solutions in the derivation cohort.xlsx",
          "Table S8. Mean posterior probabilities for eGFR classes in the derivation cohort.xlsx")
.copy_tab(ix_egfr, "Table S5. Model fit metrics for determining the optimal number of classes in the validation cohort.xlsx",
          "Table S9. Model fit metrics for eGFR classes in the validation cohort.xlsx")
.copy_tab(ix_egfr, "Table S6. Mean posterior probabilities for candidate latent class solutions in the validation cohort.xlsx",
          "Table S10. Mean posterior probabilities for eGFR classes in the validation cohort.xlsx")

.copy_tab(ix_sodium, "Table S7. Time-dependent HR for trajectory classes in the derivation cohort.xlsx",
          "Table S11. Time-dependent HR for Sodium classes in the derivation cohort.xlsx")
.copy_tab(ix_sodium, "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx",
          "Table S12. Time-dependent HR for Sodium classes in the validation cohort.xlsx")
.copy_tab(ix_egfr, "Table S7. Time-dependent HR for trajectory classes in the derivation cohort.xlsx",
          "Table S13. Time-dependent HR for eGFR classes in the derivation cohort.xlsx")
.copy_tab(ix_egfr, "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx",
          "Table S14. Time-dependent HR for eGFR classes in the validation cohort.xlsx")

.copy_tab(ix_sodium, "Table S9. Associations between Sodium exposure metrics and 28-day mortality in the derivation cohort.xlsx",
          "Table S15. Associations between Sodium exposure metrics and 28-day mortality in the derivation cohort.xlsx")
.copy_tab(ix_sodium, "Table S10. Associations between Sodium exposure metrics and 28-day mortality in the validation cohort.xlsx",
          "Table S16. Associations between Sodium exposure metrics and 28-day mortality in the validation cohort.xlsx")
.copy_tab(ix_egfr, "Table S9. Associations between eGFR exposure metrics and 28-day mortality in the derivation cohort.xlsx",
          "Table S17. Associations between eGFR exposure metrics and 28-day mortality in the derivation cohort.xlsx")
.copy_tab(ix_egfr, "Table S10. Associations between eGFR exposure metrics and 28-day mortality in the validation cohort.xlsx",
          "Table S18. Associations between eGFR exposure metrics and 28-day mortality in the validation cohort.xlsx")

.copy_tab(ix_sodium, "Table S11. Association between Sodium trajectory classes and 28-day mortality.xlsx",
          "Table S19. Association between Sodium trajectory classes and 28-day mortality.xlsx")
.copy_tab(ix_egfr, "Table S11. Association between eGFR trajectory classes and 28-day mortality.xlsx",
          "Table S20. Association between eGFR trajectory classes and 28-day mortality.xlsx")

cli::cli_h1("2) 合并 Table 1 双暴露")

.t1_s <- file.path(ix_sodium, "Tables/Table 1. Baseline characteristics of the derivation and validation cohorts.xlsx")
.t1_e <- file.path(ix_egfr, "Tables/Table 1. Baseline characteristics of the derivation and validation cohorts.xlsx")
.t1_out <- file.path(tab_dir, "Table 1. Baseline characteristics of the derivation and validation cohorts.xlsx")
file.copy(.t1_s, .t1_out, overwrite = TRUE)

# 从 eGFR 表取 Exposure 行值，写入 Sodium 表 Exposure 段：保留 Sodium 行，追加 eGFR 行
.wb_s <- openxlsx::loadWorkbook(.t1_out)
.d_s <- openxlsx::read.xlsx(.t1_out, colNames = FALSE)
.d_e <- openxlsx::read.xlsx(.t1_e, colNames = FALSE)
.v_s <- as.character(.d_s[[1]])
.v_e <- as.character(.d_e[[1]])
.exp_s <- which(grepl("^Exposure$", .v_s, ignore.case = TRUE))[1]
.exp_e <- which(grepl("^Exposure$", .v_e, ignore.case = TRUE))[1]
.stop_s <- which(grepl("^Section headers|^Last section|^Note|^Software|Continuous variables|Statistical comparisons", .v_s))
.stop_s <- .stop_s[.stop_s > .exp_s]
.stop_s <- if (length(.stop_s)) min(.stop_s) else nrow(.d_s) + 1L
.stop_e <- which(grepl("^Section headers|^Last section|^Note|^Software|Continuous variables|Statistical comparisons", .v_e))
.stop_e <- .stop_e[.stop_e > .exp_e]
.stop_e <- if (length(.stop_e)) min(.stop_e) else nrow(.d_e) + 1L

# eGFR 暴露数据行（跳过 Exposure 标题）
.egfr_rows <- seq(.exp_e + 1L, .stop_e - 1L)
.egfr_rows <- .egfr_rows[nzchar(trimws(.v_e[.egfr_rows]))]
# 若已有 eGFR 行则不重复追加
.has_egfr <- any(grepl("^eGFR", .v_s[.exp_s:.stop_s], ignore.case = TRUE))
if (!.has_egfr && length(.egfr_rows)) {
  # 在 Sodium 暴露段末插入 eGFR 行：用外科不便插行 → 整表重建但保样式难
  # 简化：用 openxlsx 在 stop_s 前 insert
  insert_at <- .stop_s  # 1-based row in sheet (= data row; title may be row1)
  # read.xlsx 无标题时第1行即 A1 表题
  n_ins <- length(.egfr_rows)
  # 追加到 Exposure 段：改写末行后空白——直接在数据框合并后 write 会丢三线
  # 采用：把 eGFR 行内容写到 Sodium 暴露行之后的空行；若无空行则 overwrite footnotes 前一行
  # 最稳：复制整本后用 pub_xlsx 不支持 insert → 用 openxlsx add 新 sheet 再不够
  # 这里用「在 Sodium 行后追加一行到 dataframe 再 sci 重导」太重
  # 实用方案：在 Exposure 段 Sodium 行下一行若是脚注则前移；写入 eGFR 数值到新行文件 CSV + 重建简单三线
  cli::cli_alert_info("合并 Exposure：Sodium 表 + eGFR 暴露行")
  .block_s <- as.data.frame(.d_s[.exp_s:(.stop_s - 1L), , drop = FALSE], stringsAsFactors = FALSE)
  .block_e <- as.data.frame(.d_e[.egfr_rows, , drop = FALSE], stringsAsFactors = FALSE)
  # 去掉 e 块里可能的重复 Sodium
  .block_e <- .block_e[!grepl("^Sodium", as.character(.block_e[[1]]), ignore.case = TRUE), , drop = FALSE]
  .pre <- as.data.frame(.d_s[seq_len(.exp_s - 1L), , drop = FALSE], stringsAsFactors = FALSE)
  .post <- as.data.frame(.d_s[.stop_s:nrow(.d_s), , drop = FALSE], stringsAsFactors = FALSE)
  .merged <- rbind(.pre, .block_s, .block_e, .post)
  # 更新题注/脚注中的 Exposure 说明
  for (j in seq_len(ncol(.merged))) {
    .merged[[j]] <- as.character(.merged[[j]])
    .merged[[j]][is.na(.merged[[j]])] <- ""
  }
  .merged[[1]] <- sub(
    "Last section = Exposure \\(Sodium\\)\\.",
    "Last section = Exposure (Sodium and eGFR).",
    .merged[[1]]
  )
  .merged[[1]] <- sub(
    "Exposure \\(Sodium\\)",
    "Exposure (Sodium and eGFR)",
    .merged[[1]]
  )
  # 写简易 booktabs（Times）——交付可接受；样式弱于原表但内容正确
  .hdr <- as.character(unlist(.merged[1, , drop = TRUE]))
  # 若首行是 Table 1 题，作 A1
  .title <- if (grepl("^Table", .hdr[1])) .hdr[1] else "Table 1. Baseline characteristics of the derivation and validation cohorts"
  .body <- .merged
  if (grepl("^Table", .body[1, 1])) {
    .body <- .body[-1, , drop = FALSE]
  }
  names(.body) <- as.character(unlist(.body[1, ]))
  .body <- .body[-1, , drop = FALSE]
  # 用引擎 sci 写出若可用
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    tryCatch({
      sci_xlsx_single_header_booktabs(
        filepath = .t1_out,
        title = .title,
        df_body = .body,
        footnotes = c(
          "Derivation = MIMIC-IV; Validation = eICU-CRD (Sodium-eligible validation pool).",
          "Exposure section reports both Sodium and eGFR (each from complete dataset #1).",
          "eGFR external analytic n for trajectory models is a creatinine-coverage subset of this validation pool."
        )
      )
    }, error = function(e) {
      openxlsx::write.xlsx(.merged, .t1_out, colNames = FALSE, overwrite = TRUE)
      cli::cli_alert_warning("Table1 sci 写出失败，已 fallback write.xlsx: {e$message}")
    })
  } else {
    openxlsx::write.xlsx(.merged, .t1_out, colNames = FALSE, overwrite = TRUE)
  }
} else {
  cli::cli_alert_info("Table1 已含 eGFR 或无可追加行，跳过合并改写")
}

cli::cli_h1("3) 交叉组合分析（MIMIC）")

.e_s <- new.env(parent = emptyenv())
.e_g <- new.env(parent = emptyenv())
load(file.path(proj, "by_index/\u3010success\u3011Sodium/mimic/step14_trajectory_jlcm/Data/D01_jlcm_Sodium_models.RData"), envir = .e_s)
load(file.path(proj, "by_index/\u3010success\u3011eGFR/mimic/step14_trajectory_jlcm/Data/D01_jlcm_eGFR_models.RData"), envir = .e_g)

.pp_s <- .e_s$models_list_with_cov$m2$pprob
.pp_g <- .e_g$models_list_with_cov$m2$pprob
.md_s <- .e_s$model_data_final
.md_g <- .e_g$model_data_final
.map_s <- unique(.md_s[, c("subject_id", "subject_id_num")])
.map_g <- unique(.md_g[, c("subject_id", "subject_id_num")])
.cls_s <- merge(.pp_s, .map_s, by = "subject_id_num")
.cls_g <- merge(.pp_g, .map_g, by = "subject_id_num")
names(.cls_s)[names(.cls_s) == "class"] <- "class_Sodium"
names(.cls_g)[names(.cls_g) == "class"] <- "class_eGFR"

.ck <- readRDS(file.path(proj, "checkpoints/by_index/Sodium/mimic/imputation.rds"))
.imp <- .ck$ctx$data$imputed
.imp$subject_id <- as.character(.imp$subject_id)
.base <- .imp[!duplicated(.imp$subject_id), , drop = FALSE]

.j <- merge(
  .cls_s[, c("subject_id", "class_Sodium")],
  .cls_g[, c("subject_id", "class_eGFR")],
  by = "subject_id"
)
.j$subject_id <- as.character(.j$subject_id)
.j <- merge(
  .j,
  .base[, c("subject_id", "Sodium", "eGFR", "survival_28d", "survival_time_28d",
            "APSIII", "CHARLSON", "Weight", "HR")],
  by = "subject_id", all.x = TRUE
)
# survival_28d 可能是 0/1 或 Survivor/Non-survivor 标签
.sev <- .j$survival_28d
if (is.character(.sev) || is.factor(.sev)) {
  .sev_chr <- trimws(as.character(.sev))
  .j$surv_event <- as.integer(
    .sev_chr %in% c("1", "Non-survivor", "Non-Survivor", "Dead", "Death", "Yes", "TRUE")
  )
} else {
  .j$surv_event <- as.integer(.sev == 1L)
}
.j$surv_time <- as.numeric(.j$survival_time_28d)
if (sum(.j$surv_event, na.rm = TRUE) < 30L) {
  # 回退 JLCM model_data 结局
  .md_ev <- unique(.md_s[, c("subject_id", "surv_event", "surv_time")])
  .md_ev$subject_id <- as.character(.md_ev$subject_id)
  .j$surv_event <- NULL
  .j$surv_time <- NULL
  .j <- merge(.j, .md_ev, by = "subject_id", all.x = TRUE)
  .j$surv_event <- as.integer(.j$surv_event == 1L)
}
cli::cli_alert_info(
  "交叉分析结局：n={nrow(.j)}；事件={sum(.j$surv_event == 1L, na.rm = TRUE)}"
)
.j$class_Sodium <- factor(.j$class_Sodium, levels = sort(unique(.j$class_Sodium)))
.j$class_eGFR <- factor(.j$class_eGFR, levels = sort(unique(.j$class_eGFR)))
.j$joint <- paste0("Na", .j$class_Sodium, "-eGFR", .j$class_eGFR)
utils::write.csv(.j, file.path(internal, "cross_class_patient_level.csv"), row.names = FALSE)

# Table 2：交叉列联 + 死亡率
.tab2 <- as.data.frame(table(Sodium = .j$class_Sodium, eGFR = .j$class_eGFR))
names(.tab2)[3] <- "N"
.ev <- as.data.frame(xtabs(surv_event ~ class_Sodium + class_eGFR, data = .j))
names(.ev) <- c("Sodium", "eGFR", "Deaths")
.tab2 <- merge(.tab2, .ev, by = c("Sodium", "eGFR"), all = TRUE)
.tab2$Deaths[.tab2$Deaths %in% NA] <- 0
.tab2$Mortality_pct <- sprintf("%.1f", 100 * .tab2$Deaths / pmax(1, .tab2$N))
.tab2$Sodium <- paste("Sodium class", .tab2$Sodium)
.tab2$eGFR <- paste("eGFR class", .tab2$eGFR)
.tab2 <- .tab2[order(.tab2$Sodium, .tab2$eGFR), ]
names(.tab2) <- c("Sodium class", "eGFR class", "N", "Deaths", "28-day mortality (%)")
.t2_path <- file.path(tab_dir, "Table 2. Cross classification of Sodium and eGFR trajectory classes.xlsx")
if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
  sci_xlsx_single_header_booktabs(
    filepath = .t2_path,
    title = "Table 2. Cross classification of Sodium and eGFR trajectory classes",
    df_body = .tab2,
    footnotes = c(
      "MIMIC-IV derivation cohort with both JLCM class assignments (ng=2 each).",
      "Mortality = admission-anchored 28-day in-hospital mortality.",
      sprintf("Overall N = %s; deaths = %s.", format(nrow(.j), big.mark = ","), format(sum(.j$surv_event), big.mark = ","))
    )
  )
} else {
  openxlsx::write.xlsx(.tab2, .t2_path)
}

# Figure 12 热图
.heat <- .tab2
.heat$Sodium_class <- as.integer(gsub("\\D", "", .heat[["Sodium class"]]))
.heat$eGFR_class <- as.integer(gsub("\\D", "", .heat[["eGFR class"]]))
.heat$N_num <- as.numeric(.heat$N)
.heat$mort <- as.numeric(.heat[["28-day mortality (%)"]])
.p12 <- ggplot(.heat, aes(x = factor(eGFR_class), y = factor(Sodium_class), fill = mort)) +
  geom_tile(color = "white", linewidth = 0.6) +
  geom_text(aes(label = sprintf("n=%s\n%s%%", format(N_num, big.mark = ","), sprintf("%.1f", mort))),
            size = 3.6, family = .font) +
  scale_fill_gradient(low = "#F7FBFF", high = "#08306B", name = "28-day\nmortality (%)") +
  labs(x = "eGFR class", y = "Sodium class",
       title = NULL) +
  theme_classic(base_size = 12, base_family = .font) +
  theme(axis.title = element_text(face = "bold"),
        legend.position = "right")
grDevices::cairo_pdf(file.path(fig_pdf, "Figure 12. Cross classification of Sodium and eGFR classes.pdf"),
                     width = 6.2, height = 4.4, family = .font)
print(.p12)
grDevices::dev.off()
writeLines(c(
  "# Figure 12. Cross classification of Sodium and eGFR classes",
  "", "## 图面说明", "",
  "热图：横轴 eGFR 轨迹类，纵轴 Sodium 轨迹类；单元格 = n 与 28 天死亡率%。",
  "MIMIC 发现集，两指标各自 JLCM ng=2 后交叉。",
  "", "## 分析上下文", "",
  paste0("- N=", nrow(.j), "；死亡=", sum(.j$surv_event)),
  "- 数据库：MIMIC-IV derivation", ""
), file.path(fig_md, "Figure 12. Cross classification of Sodium and eGFR classes.md"))

# Table 3 + Figure 13：互调 Cox
.cov <- c("APSIII", "CHARLSON", "Weight", "HR")
.j$Sodium_z <- as.numeric(scale(.j$Sodium))
.j$eGFR_z <- as.numeric(scale(.j$eGFR))
# 参照：各类别水平 2 为多数类时用 class 1 vs 2；统一 Class2 为 ref（多数）
.j$class_Sodium <- stats::relevel(.j$class_Sodium, ref = "2")
.j$class_eGFR <- stats::relevel(.j$class_eGFR, ref = "2")

.fit_rows <- list()
.add_cox <- function(label, fml) {
  m <- tryCatch(survival::coxph(fml, data = .j), error = function(e) NULL)
  if (is.null(m)) return(invisible(NULL))
  sm <- summary(m)
  co <- as.data.frame(sm$conf.int)
  co$term <- rownames(co)
  pv <- sm$coefficients[, "Pr(>|z|)"]
  for (i in seq_len(nrow(co))) {
    tm <- co$term[i]
    .fit_rows[[length(.fit_rows) + 1L]] <<- data.frame(
      Model = label,
      Term = tm,
      HR = unname(co[i, 1]),
      LCL = unname(co[i, 3]),
      UCL = unname(co[i, 4]),
      P = unname(pv[tm]),
      stringsAsFactors = FALSE
    )
  }
}

.add_cox(
  "Class only (mutual)",
  as.formula(paste0("Surv(surv_time, surv_event) ~ class_Sodium + class_eGFR + ", paste(.cov, collapse = "+")))
)
.add_cox(
  "Continuous only (mutual)",
  as.formula(paste0("Surv(surv_time, surv_event) ~ Sodium_z + eGFR_z + ", paste(.cov, collapse = "+")))
)
.add_cox(
  "Sodium class alone",
  as.formula(paste0("Surv(surv_time, surv_event) ~ class_Sodium + ", paste(.cov, collapse = "+")))
)
.add_cox(
  "eGFR class alone",
  as.formula(paste0("Surv(surv_time, surv_event) ~ class_eGFR + ", paste(.cov, collapse = "+")))
)

.res <- bind_rows(.fit_rows)
.res$HR_CI <- sprintf("%.3f (%.3f, %.3f)", .res$HR, .res$LCL, .res$UCL)
.res$P_fmt <- ifelse(.res$P < 0.001, "<0.001", sprintf("%.3f", .res$P))
.res$Term_lab <- .res$Term
.res$Term_lab <- gsub("class_Sodium1", "Sodium class 1 (vs 2)", .res$Term_lab)
.res$Term_lab <- gsub("class_eGFR1", "eGFR class 1 (vs 2)", .res$Term_lab)
.res$Term_lab <- gsub("Sodium_z", "Sodium per 1 SD", .res$Term_lab)
.res$Term_lab <- gsub("eGFR_z", "eGFR per 1 SD", .res$Term_lab)
# 丢掉协变量行（主表只报暴露）
.res_exp <- .res[!grepl("APSIII|CHARLSON|Weight|^HR$", .res$Term), ]

.tab3 <- .res_exp[, c("Model", "Term_lab", "HR_CI", "P_fmt")]
names(.tab3) <- c("Model", "Term", "HR (95% CI)", "P")
.t3_path <- file.path(tab_dir, "Table 3. Mutually adjusted associations of Sodium and eGFR with 28-day in-hospital mortality.xlsx")
if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
  sci_xlsx_single_header_booktabs(
    filepath = .t3_path,
    title = "Table 3. Mutually adjusted associations of Sodium and eGFR with 28-day in-hospital mortality",
    df_body = .tab3,
    footnotes = c(
      "MIMIC-IV derivation; Cox models for admission-anchored 28-day in-hospital mortality.",
      "Adjustment: APSIII, CHARLSON, Weight, HR (AHF locked set).",
      "Class models: Class 2 = reference (majority class). Continuous models: per 1-SD of baseline Sodium / eGFR.",
      "Mutual = both exposures in the same model."
    )
  )
} else {
  openxlsx::write.xlsx(.tab3, .t3_path)
}
utils::write.csv(.res, file.path(internal, "cross_cox_full.csv"), row.names = FALSE)

# Figure 13 森林：互调 class + 互调 continuous
.forest <- .res_exp[.res_exp$Model %in% c("Class only (mutual)", "Continuous only (mutual)"), ]
.forest$ylab <- paste0(.forest$Model, ": ", .forest$Term_lab)
.forest$ylab <- factor(.forest$ylab, levels = rev(unique(.forest$ylab)))
.p13 <- ggplot(.forest, aes(x = HR, y = ylab)) +
  geom_vline(xintercept = 1, linetype = 2, color = "grey50") +
  geom_errorbarh(aes(xmin = LCL, xmax = UCL), height = 0.2, color = "#333333") +
  geom_point(size = 2.6, color = "#0072B2") +
  scale_x_log10() +
  labs(x = "HR (log scale)", y = NULL) +
  theme_classic(base_size = 11, base_family = .font) +
  theme(axis.title.x = element_text(face = "bold"))
grDevices::cairo_pdf(file.path(fig_pdf, "Figure 13. Mutually adjusted Sodium and eGFR associations.pdf"),
                     width = 8.0, height = 4.2, family = .font)
print(.p13)
grDevices::dev.off()
writeLines(c(
  "# Figure 13. Mutually adjusted Sodium and eGFR associations",
  "", "## 图面说明", "",
  "森林图：互调模型中 Sodium / eGFR（类别或每 1-SD 连续）对 28 天死亡的 HR（对数轴）。",
  "调整 APSIII、CHARLSON、Weight、HR。参照类 = Class 2。",
  "", "## 分析上下文", "",
  "- 数据库：MIMIC-IV derivation；与 Table 3 同源", ""
), file.path(fig_md, "Figure 13. Mutually adjusted Sodium and eGFR associations.md"))

cli::cli_h1("4) Methods + 收口")

.md <- c(
  "# Statistical analysis (AHF Sodium + eGFR summary_all)",
  "",
  "## Study design",
  paste0(
    "Dual-database trajectory–prognosis study (MIMIC-IV derivation; eICU-CRD validation) in adults with ",
    "acute heart failure (AHF). **Sodium** and **eGFR** trajectories were modelled **separately** with ",
    "joint latent class mixed models (JLCM, ng = 2). Class membership and continuous baseline exposures ",
    "were then evaluated **jointly** for 28-day in-hospital mortality (cross-combination analyses)."
  ),
  "",
  "## Shared versus index-specific deliverables",
  paste0(
    "Figure 1 (flowchart) and Table 1 / Tables S1–S2 are **shared** (not duplicated per index). ",
    "Table 1 Exposure reports both Sodium and eGFR. Index-specific trajectories, KM curves, dynamic ",
    "prediction, PAMM, selection metrics, and sensitivity figures are retained with distinct numbers. ",
    "eGFR Figure S2 shows the derivation panel only (eICU landmarks become non-estimable after day 8)."
  ),
  "",
  "## Outcome",
  paste0(
    "Primary: admission-anchored 28-day in-hospital mortality. Sensitivity: complete-follow-up 28-day ",
    "all-cause mortality."
  ),
  "",
  "## Cross-combination (Figures 12–13; Tables 2–3)",
  paste0(
    "On MIMIC patients with both JLCM assignments (N = ", nrow(.j), "), we cross-tabulated Sodium×eGFR ",
    "classes and fit Cox models with mutual adjustment (class–class and per-SD continuous), ",
    "covariates APSIII + CHARLSON + Weight + HR."
  ),
  "",
  "## Software",
  "R; lcmm, survival, pammtools, mgcv, ggplot2, openxlsx, mice. See Methods_software_versions.txt."
)
writeLines(.md, file.path(sr_all, "Methods_statistical_analysis.md"), useBytes = TRUE)
writeLines(
  trajectory_fcimb_software_versions_txt(),
  file.path(sr_all, "Methods_software_versions.txt"),
  useBytes = TRUE
)

# 图目录校验
if (exists("pub_figure_ensure_formats", mode = "function")) {
  tryCatch(
    pub_figure_ensure_formats(
      file.path(sr_all, "Figures"),
      config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 12))
    ),
    error = function(e) warning(conditionMessage(e))
  )
}

# numbering → _internal（不进交付白名单）
if (file.exists(file.path(sr_all, "README_numbering.md"))) {
  file.rename(
    file.path(sr_all, "README_numbering.md"),
    file.path(internal, "README_numbering.md")
  )
}

# 引擎级收口：禁下划线 + Times + Methods/软件版本 + Data/项目信息 + 中期 + prune
# （与 run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R 同源；每次 build 末强制）
.fin <- file.path(.root, "run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R")
.fin_args <- if (.has("--skip-midterm")) "--skip-midterm" else character(0)
if (file.exists(.fin)) {
  cli::cli_h1("finalize_ahf_summary_all_delivery")
  st <- system2(
    "Rscript",
    args = c(.fin, .fin_args),
    stdout = TRUE,
    stderr = TRUE
  )
  cat(paste(utils::tail(st, 40), collapse = "\n"), "\n")
  .fin_status <- attr(st, "status")
  if (!is.null(.fin_status) && .fin_status != 0) {
    stop("finalize_ahf_summary_all_delivery failed with status ", .fin_status)
  }
} else {
  cli::cli_alert_warning("缺 finalize 脚本: {.file {.fin}}；回退本地 midterm/prune")
  if (!.has("--skip-midterm") && exists("trajectory_fcimb_write_midterm_report", mode = "function")) {
    tryCatch(
      trajectory_fcimb_write_midterm_report(
        sr_all, index_lab = "Sodium_eGFR", client = "黄世杰", no_date = TRUE, ng = 2L,
        outcome_lab = "28天死亡",
        methods_lab = "分指标JLCM与交叉互调Cox",
        formula_lines = c("Sodium = daily serum sodium", "eGFR = CKD-EPI")
      ),
      error = function(e) cli::cli_alert_warning("中期: {e$message}")
    )
  }
  if (exists("pub_prune_delivery_root", mode = "function"))
    tryCatch(pub_prune_delivery_root(sr_all), error = function(e) NULL)
}

cli::cli_alert_success("summary_all → {.file {sr_all}}")
cli::cli_alert_info("图: {length(list.files(fig_pdf))}；表: {length(list.files(tab_dir, pattern='xlsx$'))}")
cat("SUMMARY_ALL_OK=", sr_all, "\n", sep = "")
