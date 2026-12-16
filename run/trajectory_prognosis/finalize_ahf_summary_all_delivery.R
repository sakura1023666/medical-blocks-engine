#!/usr/bin/env Rscript
# AHF 课题级 summary_all 发表收口（引擎级；每次定稿必跑）
#
#   Rscript run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R
#   Rscript run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R --skip-midterm
#
# 强制：禁下划线 + Times + 小数位声明 + Data/项目信息 + Methods/软件版本 + 中期 + 白名单 prune

suppressPackageStartupMessages({
  options(warn = 1)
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
source("R/pub_delivery_prune.R")
source("R/pub_figure_export.R")
source("R/trajectory_fcimb_delivery_finalize.R")

.args <- commandArgs(trailingOnly = TRUE)
.skip_mid <- "--skip-midterm" %in% .args

.proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
.sr <- file.path(.proj, "summary_all")
stopifnot(dir.exists(.sr))

.cov <- c("APSIII", "CHARLSON", "Weight", "HR")

# ── Methods：双暴露 summary_all 专用（文献对齐小数位 + 拼图 + 交叉）────────
.dig <- tryCatch(.pipeline_pub_digits(), error = function(e) {
  list(est = 3L, p = 3L, desc = 3L, cutoff = 3L, p_style = "fixed")
})
.md <- c(
  "# Statistical analysis (AHF Sodium + eGFR combined delivery)",
  "",
  "## Study design",
  paste0(
    "Dual-database trajectory–prognosis study in adults with acute heart failure (AHF). ",
    "Derivation used MIMIC-IV; external validation used eICU-CRD with fixed-parameter class assignment. ",
    "Sodium and eGFR were modelled as separate JLCM trajectories (ng = 2 each). ",
    "Primary endpoint was admission-anchored 28-day in-hospital mortality ",
    "(operational field: death within hospital 28 days)."
  ),
  "",
  "## Shared versus index-specific deliverables",
  paste0(
    "Figure 1 (flowchart) and Table 1 / Tables S1–S2 are shared. ",
    "Index-specific trajectory, Kaplan–Meier, dynamic prediction, PAMM, and sensitivity displays are ",
    "combined as left–right A|B panels (Sodium | eGFR) under one figure number (Figures 2–6; S1–S5). ",
    "Figure S1 panel B is eGFR derivation-only because eICU landmarks become non-estimable after day 8. ",
    "Cross-combination analyses occupy Figures 7–8 and Tables 2–3 (exploratory sparse layout in S21–S22 / S6–S7)."
  ),
  "",
  "## Outcome",
  paste0(
    "Primary: admission-anchored 28-day in-hospital death. ",
    "Sensitivity (Figures S3–S5): complete-follow-up 28-day all-cause mortality reconstructed from timestamps."
  ),
  "",
  "## Cross-combination (Figures 7–8; Tables 2–3; S21–S22)",
  paste0(
    "On MIMIC patients with both JLCM assignments (N = 4,763), Sodium class 1 was rare (~1.5%). ",
    "The raw 2×2 Sodium×eGFR cross-tabulation is exploratory (Table S21; Figure S6). ",
    "Primary reporting collapsed Sodium class 1 across eGFR into three joint groups ",
    "(both class 2 reference; eGFR class 1 among Sodium class 2; Sodium class 1 any eGFR) ",
    "(Table 2; Figure 7). Associations used covariate-adjusted Cox models and Firth penalized ",
    "partial-likelihood contrasts; eGFR-focused and continuous per-SD models are emphasised ",
    "(Table 3; Figure 8). Large unpenalized Sodium class 1 HRs remain in Tables S22 / Figure S7."
  ),
  "",
  "## Supplementary extensions (Tables S23–S33; Figures S8–S10)",
  paste0(
    "Additional analyses used existing D02 / class-assignment artefacts without re-extraction. ",
    "Tables S23–S26 report baseline characteristics by primary ng = 2 trajectory class. ",
    "Table S27 tests Sodium×eGFR multiplicative interaction (class indicators and per-SD z-scores) ",
    "via nested Cox likelihood-ratio tests on the MIMIC derivation set. ",
    "Table S28 quantifies incremental discrimination (C-index; NRI/IDI at t = 28 days via survIDINRI) ",
    "of trajectory classes versus admission labs. ",
    "Table S29 / Figure S8 give subgroup and CRRT-adjusted HRs for eGFR class 1 vs 2 among Sodium class 2 ",
    "(CKD, diabetes, CRRT, admission Sodium tertiles; interaction P for CKD and diabetes). ",
    "Table S30 / Figure S9 evaluate a secondary 7-day in-hospital death endpoint. ",
    "Table S31 reports Fine–Gray subdistribution HRs treating live discharge as a competing event ",
    "(cmprsk package) alongside the primary Cox estimate; patients still hospitalized beyond day 28 are ",
    "administratively censored at day 28 so that an inconsistent day-of-death field cannot override hospital length of stay. ",
    "Table S32 reports an independent Jointlcmm refit on eICU (same Weibull/Specific, natural spline df=2, ",
    "APSIII, CHARLSON, Weight, HR, gridsearch) with BIC, entropy, and class percentages for selection contrast; ",
    "primary eICU class assignment for all main analyses remains transferred from MIMIC Jointlcmm (Tables S5/S9). ",
    "Table S33 / Figure S10 are a MIMIC-only sensitivity for 48-hour sodium correction rate from the daily sodium series ",
    "(not entered into the primary adjustment set). eICU eGFR transferred assignment is limited by landmark observability; ",
    "joint eICU rows disclose the Sodium and eGFR assigned intersection subset. EF, diuretics, and fluid balance were not available in the analysis extract ",
    "and were not analysed."
  ),
  "",
  "## Covariates",
  paste0(
    "Adjusted Cox models for joint / eGFR-focused associations, exposure-burden metrics ",
    "(Tables S15–S18), single-index trajectory-class Cox (Tables S19–S20), time-dependent piecewise Cox ",
    "(Tables S11–S14), interaction / incremental discrimination / Fine–Gray sensitivities used the same ",
    "dual-database locked set: ", paste(.cov, collapse = ", "),
    ". This set is not the COPD/WPR template (CHARLSON, Age, RDW, Neutrophil count)."
  ),
  "",
  "## Imputation",
  paste0(
    "Multiple imputation by chained equations (mice package), method = cart, m = 5, maxit = 5, seed = 42558177; ",
    "when a train/validation split applies, the imputation model is fit on the training set only. ",
    "Outcome was not entered into the predictor matrix for the operational first completed dataset used in ",
    "Table 1 / figures / JLCM class assignment. Inferential Cox associations that pool across imputations ",
    "follow Rubin's rules when enabled in the index pipelines."
  ),
  "",
  "## Reporting digits (literature-aligned; engine default)",
  sprintf(
    paste0(
      "Display digits follow the index literature / Frontiers CIMB style and ",
      "the engine publication digits gate: hazard ratios and 95%% CIs to %d decimal places (fixed trailing zeros); ",
      "P values to %d decimals or <0.001 / >0.999 (never bare 0 / 0.000); ",
      "descriptive continuous statistics and percentages up to %d decimals with trailing zeros trimmed; ",
      "AUC / C-index / entropy to 3 decimals; integer counts with thousands separators. ",
      "Mortality percentages in cross tables use one decimal with Wilson 95%% CI where shown."
    ),
    as.integer(.dig$est %||% 3L), as.integer(.dig$p %||% 3L), as.integer(.dig$desc %||% 3L)
  ),
  "",
  "## Display rules (engine)",
  paste0(
    "All customer-facing Tables, Figures, and figure notes use Times New Roman ",
    "(Liberation Serif / DejaVu Serif fallback on Linux) and forbid programming underscores in display labels. ",
    "Finalize applies a delivery display scrub before whitelist prune."
  ),
  "",
  "## Software",
  paste0(
    "Analyses were performed in R with lcmm, survival, pammtools, mgcv, survminer, openxlsx, ",
    "forestploter, data.table, ggplot2, dplyr, tidyr, mice, cmprsk, and survIDINRI; ",
    "Firth Cox via the project Firth engine. ",
    "Paired figure composition used PyMuPDF. Exact versions are listed in Methods software versions.txt."
  )
)
writeLines(.md, file.path(.sr, "Methods_statistical_analysis.md"), useBytes = TRUE)

.sw <- trajectory_fcimb_software_versions_txt()
.sw <- c(
  .sw,
  "Python 3 (PyMuPDF for paired A|B figure compose; matplotlib for cross figures).",
  "Firth Cox: engine R/firth_cox.R (firth_cox1d).",
  paste0("cmprsk ", tryCatch(as.character(utils::packageVersion("cmprsk")), error = function(e) "NA"),
         "; survIDINRI ", tryCatch(as.character(utils::packageVersion("survIDINRI")), error = function(e) "NA"), ".")
)
writeLines(.sw, file.path(.sr, "Methods_software_versions.txt"), useBytes = TRUE)

# 图格式
if (exists("pub_figure_ensure_formats", mode = "function")) {
  tryCatch(
    pub_figure_ensure_formats(
      file.path(.sr, "Figures"),
      config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 12))
    ),
    error = function(e) warning(conditionMessage(e))
  )
}

# 碰撞旁路栅格不得留在交付 Figures/（进同级 delivery_workspace）
.raster_audit <- file.path(.sr, "Figures", "_raster_audit")
if (dir.exists(.raster_audit)) {
  .arch <- file.path(dirname(.sr), paste0(basename(.sr), "_delivery_workspace"), "_raster_audit")
  dir.create(dirname(.arch), recursive = TRUE, showWarnings = FALSE)
  if (dir.exists(.arch)) unlink(.arch, recursive = TRUE, force = TRUE)
  ok <- FALSE
  tryCatch({
    file.rename(.raster_audit, .arch)
    ok <- dir.exists(.arch)
  }, error = function(e) NULL)
  if (!isTRUE(ok)) {
    dir.create(.arch, recursive = TRUE, showWarnings = FALSE)
    for (.f in list.files(.raster_audit, full.names = TRUE, all.files = TRUE, no.. = TRUE)) {
      file.copy(.f, file.path(.arch, basename(.f)), recursive = TRUE, overwrite = TRUE)
    }
    unlink(.raster_audit, recursive = TRUE, force = TRUE)
  }
  cli::cli_alert_info("Figures/_raster_audit → {(.arch)}")
}

# scrub
if (exists("pub_delivery_scrub_display", mode = "function")) {
  tryCatch(pub_delivery_scrub_display(.sr, root = .root), error = function(e) warning(e$message))
}

# Data + 项目信息
if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  # Prefer structured 项目信息 from index success if project root lacks one
  .info_src <- file.path(.proj, "by_index/\u3010success\u3011Sodium/summary_results/\u9879\u76ee\u4fe1\u606f.md")
  .dst_info <- file.path(.sr, "\u9879\u76ee\u4fe1\u606f.md")
  if (file.exists(.info_src) && !file.exists(.dst_info)) {
    # dual-index rewrite
    .lines <- readLines(.info_src, warn = FALSE, encoding = "UTF-8")
    .lines <- gsub("Sodium 单暴露", "Sodium + eGFR 双暴露（summary_all）", .lines)
    .lines <- gsub("本交付范围：.*", "本交付范围：Sodium + eGFR 拼图交付（summary_all）", .lines)
    writeLines(.lines, .dst_info, useBytes = TRUE)
  }
  tryCatch(
    pub_delivery_ensure_project_assets(.sr, project_root = .proj),
    error = function(e) warning(e$message)
  )
  # If ensure copied a Sodium-only info, overwrite with dual wording
  if (file.exists(.dst_info)) {
    .t <- paste(readLines(.dst_info, warn = FALSE), collapse = "\n")
    if (grepl("单暴露", .t) || !grepl("eGFR", .t)) {
      writeLines(c(
        "客户：黄世杰",
        "",
        "数据库：MIMIC-IV（发现集）、eICU-CRD（外验集）",
        "",
        "人群：急性心力衰竭（AHF）ICU 患者；双库均有 ≥3 天纵向可算轨迹（intersect_ge3）",
        "",
        "年龄：成人 ICU 队列；调整集 APSIII、CHARLSON、Weight、HR",
        "",
        "结局：ICU 入院锚定的 28 天死亡（含出院后 28 天内死亡）",
        "",
        "套路：双库轨迹预后；JLCM（Sodium、eGFR 各 ng=2）+ 拼图交付 + 稀有交叉格合并 + Firth/调整 Cox + dynpred + PAMM",
        "",
        "本交付范围：Sodium + eGFR summary_all（主文 Fig1–8；补充 S1–S7；表 1–3 与 S1–S22）",
        "",
        "纳排：intersect_ge3 分析集 MIMIC n=4,763",
        "",
        "数据：课题根 Data/mimic、Data/eicu（本交付 Data/ 已同步）",
        "",
        "指标计算公式：Sodium = 日血清钠（mmol/L）；eGFR = CKD-EPI（mL/min/1.73 m²）"
      ), .dst_info, useBytes = TRUE)
    }
  }
}

# 中期
if (!.skip_mid) {
  info_mid <- file.path(.sr, "项目信息-中期.md")
  writeLines(enc2utf8(c(
    "客户: 黄世杰",
    "暴露指标: Sodium；eGFR",
    "结局: 28天死亡",
    "报告标题: AHF Sodium与eGFR轨迹类别及交叉关联分析",
    "标题副题: 中期分析结果",
    "研究人群: 急性心衰（AHF）ICU 患者（发现集 MIMIC-IV；外验 eICU）",
    "分析方法: 分指标 JLCM；Sodium|eGFR 拼图；稀有交叉格合并；Firth/惩罚Cox；PAMM/动态预测",
    "数据集: MIMIC-IV、eICU",
    "类型: 中期分析结果",
    "指标计算公式: Sodium = 日血清钠；eGFR = CKD-EPI",
    "分析日期: 无",
    "日期: 无",
    ""
  )), info_mid, useBytes = TRUE)
  tryCatch(
    trajectory_fcimb_write_midterm_report(
      .sr, index_lab = "Sodium_eGFR", client = "黄世杰", no_date = TRUE, ng = 2L,
      outcome_lab = "28天死亡",
      methods_lab = "分指标JLCM；拼图；交叉稀有格合并与Firth",
      formula_lines = c("Sodium = daily serum sodium", "eGFR = CKD-EPI")
    ),
    error = function(e) cli::cli_alert_warning("中期: {e$message}")
  )
}

if (exists("pub_prune_delivery_root", mode = "function")) {
  tryCatch(pub_prune_delivery_root(.sr), error = function(e) warning(e$message))
}

cli::cli_alert_success("AHF summary_all finalize → {(.sr)}")
cat("ROOT:\n")
print(list.files(.sr))
