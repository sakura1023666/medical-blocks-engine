#!/usr/bin/env Rscript
# AHF 课题级 summary_all 发表收口（引擎级；每次定稿必跑）
#
#   Rscript run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R
#   Rscript run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R --skip-midterm
#   Rscript run/trajectory_prognosis/finalize_ahf_summary_all_delivery.R --skip-redraw --skip-midterm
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
source("R/pub_xlsx_surgical.R")
source("R/trajectory_ahf_pub_gates.R")

.args <- commandArgs(trailingOnly = TRUE)
.skip_mid <- "--skip-midterm" %in% .args
.skip_redraw <- "--skip-redraw" %in% .args
.skip_prune <- "--skip-prune" %in% .args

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
    "Both baseline extracts contained only adults (minimum age 18 years; no patient younger than 18). ",
    "Sodium and eGFR were modelled as separate JLCM trajectories (ng = 2 each). ",
    "Class-count selection used the engine auto rule only as a disclosed screen: entropy >= 0.3 and smallest class >= 5%, then lowest BIC. ",
    "On the Sodium derivation grid, every solution with ng >= 2 had a smallest class below 5% (ng = 2 smallest class 1.47%); the lock therefore used the lowest BIC among converged solutions with ng >= 2 (ng = 2; BIC 257,826.0; entropy 0.921). ",
    "On the eGFR derivation grid, ng = 2 (BIC 9,082.5; entropy 0.808; smallest class 18.27%) and ng = 3 (BIC 8,822.8; entropy 0.767; smallest class 10.50%) both passed that screen, and ng = 3 had the lower BIC. ",
    "Primary reporting locked eGFR to ng = 2 to match the Sodium class count for dual-index and joint analyses; the higher-ng grids remain in Table S7. ",
    "Primary endpoint was admission-anchored 28-day in-hospital mortality. ",
    "Deaths after hospital discharge within 28 days were not counted in the primary event; ",
    "they enter only the complete-follow-up sensitivity analyses."
  ),
  "",
  "## Shared versus index-specific deliverables",
  paste0(
    "Figure 1 (flowchart) and Table 1 / Tables S1–S2 are shared. ",
    "Figure 2 places the four trajectory panels in two rows: Sodium derivation and validation on the top row, ",
    "eGFR derivation and validation on the bottom row. In the Sodium derivation panel, the Class 1 predicted mean ",
    "reaches 200.7 mmol/L at day 28; this is the model-predicted mean of a sparse class (n = 70), not an observed individual sodium value. ",
    "Figure S1 remains stacked as A over B (Sodium over eGFR). Kaplan–Meier and the remaining left–right pairs ",
    "stay A|B (Figures 3, S2, S3). Dynamic prediction and PAMM panels are stacked A over B ",
    "(Figures 4–6, S4, S5) so the combined page stays within 11 inches without shrinking axis text below 5 pt. ",
    "Figure S1 panel B shows the eGFR derivation cohort only. ",
    "Shared Table 1 validation N = 1,441 is the Sodium-eligible eICU pool. ",
    "eGFR validation assignment N = 1,440. The Sodium and eGFR assignment sets are not nested: ",
    "2 Sodium-assigned stays lack an eGFR assignment, 1 eGFR-assigned stay lacks a Sodium assignment, ",
    "and the jointly assigned intersection is 1,439. ",
    "eGFR joint latent class models were fit on log1p-transformed daily eGFR; displayed trajectory and dynamic-prediction axes are back-transformed to mL/min/1.73 m\u00b2. ",
    "External class assignment applies the same log1p transform before predictClass, so validation trajectory, Kaplan-Meier, dynamic prediction, and piecewise Table S14 use the eGFR validation analytic set (n = 1,440; primary events = 206). ",
    "eGFR validation exposure-metric Table S18 uses n = 1,440. ",
    "Cross-combination analyses occupy Figures 7–8 and Tables 2–3 (exploratory sparse layout in S21–S22 / S6–S7)."
  ),
  "",
  "## Outcome",
  paste0(
    "Primary: admission-anchored 28-day in-hospital mortality (MIMIC derivation events = 671 / 4,763). ",
    "Sensitivity (Figures S3–S5; Table S34): complete-follow-up 28-day all-cause mortality reconstructed from timestamps ",
    "(697 events on the same derivation set; 26 deaths occurred within 28 days after hospital discharge). ",
    "After refitting, Sodium classes were 75 and 4,688 and eGFR classes were 871 and 3,892; ",
    "complete-follow-up events were Sodium class 1 = 72, class 2 = 625, eGFR class 1 = 309, and class 2 = 388."
  ),
  "",
  "## Cross-combination (Figures 7–8; Tables 2–3; S21–S22)",
  paste0(
    "On MIMIC patients with both JLCM assignments (N = 4,763), Sodium class 1 was rare (~1.5%). ",
    "The raw 2×2 Sodium×eGFR cross-tabulation is exploratory (Table S21; Figure S6). ",
    "Primary reporting collapsed Sodium class 1 across eGFR into three joint groups ",
    "(both class 2 reference; eGFR class 1 among Sodium class 2; Sodium class 1 any eGFR) ",
    "(Table 2; Figure 7). Associations used covariate-adjusted Cox models and Firth penalized ",
    "partial-likelihood contrasts. Firth estimates used a one-dimensional penalized Cox partial likelihood: ",
    "Efron partial likelihood plus 0.5 times the log of the Fisher information, with profile penalized-likelihood ",
    "confidence intervals and penalized likelihood-ratio P values. The implementation uses the survival package for risk sets and does not call logistf. ",
    "eGFR-focused and continuous per-SD models are emphasised ",
    "(Table 3; Figure 8). Large unpenalized Sodium class 1 HRs remain in Tables S22 / Figure S7."
  ),
  "",
  paste0(
    "Figure 3 uses piecewise landmark Kaplan-Meier curves. The red cut is day 10 for Sodium and day 4 for eGFR. ",
    "The left log-rank P uses the full analysis set from admission to the cut; the right log-rank P is conditional ",
    "survival among patients still at risk at the cut, restarted at 100% through day 28."
  ),
  "",
  "## Supplementary extensions (Tables S23–S34; Figures S8–S10)",
  paste0(
    "Additional analyses used existing analysis extracts and class-assignment files without re-extraction. ",
    "Tables S23–S26 report baseline characteristics by primary ng = 2 trajectory class. ",
    "Table S27 tests Sodium×eGFR multiplicative interaction (class indicators and per-SD z-scores) ",
    "via nested Cox likelihood-ratio tests on the MIMIC derivation set. ",
    "Table S28 quantifies incremental discrimination (C-index; NRI/IDI at t = 28 days via survIDINRI) ",
    "of trajectory classes versus admission labs. eICU rows are complete cases for the locked covariates; ",
    "Sodium-class rows n = 1,269 and jointly assigned rows n = 1,267. ",
    "Table S29 / Figure S8 give subgroup and CRRT-adjusted HRs for eGFR class 1 vs 2 among Sodium class 2 ",
    "(CKD, diabetes, CRRT, admission Sodium tertiles; interaction P for CKD and diabetes). ",
    "Table S30 / Figure S9 evaluate a secondary 7-day in-hospital death endpoint. ",
    "Table S31 reports Fine–Gray subdistribution HRs treating live discharge as a competing event ",
    "(cmprsk package) alongside the primary Cox estimate; patients still hospitalized beyond day 28 are ",
    "administratively censored at day 28 so that an inconsistent day of death field cannot override hospital length of stay. ",
    "eICU S29, S30 and S31 Cox rows are complete cases for the locked covariates among jointly assigned Sodium class 2 stays (n = 1,249 of 1,419). ",
    "Fine-Gray death counts can be lower than primary 28-day in-hospital events because Fine-Gray coding uses the hospital-death field. ",
    "Table S32 reports an independent longitudinal latent-class mixed model (lcmm::hlme) refit on eICU days 1-14, ",
    "with BIC, entropy, and class percentages for selection contrast; it is not a Jointlcmm survival model. ",
    "On that independent eICU hlme refit, Sodium ng = 2 has the same log-likelihood as the 1-class model and entropy 0.000648; the row is reported as fitted. ",
    "Primary eICU class assignment for all main analyses remains transferred from MIMIC Jointlcmm (Tables S5/S9). ",
    "Tables S5, S6, S9 and S10 lock ng = 2 validation rows to the current assignment used in Figures 2 and 3; ",
    "ng = 3 to 5 rows are recomputed by applying discovery-set parameters to the same assignment IDs, with the locked log1p transform for eGFR. ",
    "Table S34 reports complete-follow-up class counts and events after the sensitivity JLCM refit. ",
    "Table S33 / Figure S10 are a MIMIC-only sensitivity for 48-hour sodium correction rate from the daily sodium series ",
    "(not entered into the primary adjustment set). The correction-rate subset is N = 4,760 with 670 primary events; ",
    "3 patients in the derivation cohort lacked day-1 or follow-up sodium and were excluded from that table only. ",
    "eICU eGFR class assignment uses the discovery-set log1p scale."
  ),
  "",
  "## Covariates",
  paste0(
    "Adjusted Cox models for joint / eGFR-focused associations, exposure-burden metrics ",
    "(Tables S15–S18), single-index trajectory-class Cox (Tables S19–S20), interaction, ",
    "incremental discrimination, and Fine–Gray sensitivities used the same dual-database locked set: ",
    paste(.cov, collapse = ", "),
    ". Time-dependent piecewise Cox tables (S11–S14) report unadjusted class contrasts. ",
    "Tables S19–S20 use the same adjusted class contrast as Table S22 (Sodium) and Table 3 (eGFR). ",
    "Constant hazard-ratio Cox models are accompanied by piecewise Cox tables (S11–S14) and PAMM time-varying surfaces, because class-associated mortality hazards change over follow-up. ",
    "Time-varying hazards are shown by the piecewise Cox tables and PAMM surfaces."
  ),
  "",
  "## Imputation",
  paste0(
    "Multiple imputation by chained equations (mice package), method = cart, m = 5, maxit = 5, seed = 42558177; ",
    "this dual-database trajectory analysis did not use a patient-level train/validation split; ",
    "MICE was fit separately on the MIMIC derivation analysis set and on the eICU validation analysis set. ",
    "The outcome was not entered into the predictor matrix. ",
    "Table 1, figures, and JLCM class assignment used the first completed dataset as the operational layer. ",
    "Primary Cox associations in this combined delivery are those locked from the index pipelines; ",
    "they are reported as fitted on that operational completed dataset rather than as Rubin-pooled estimates."
  ),
  "",
  "## Limitations",
  paste0(
    "Covariate imputation did not include the outcome in the predictor matrix, so imputed covariates may be attenuated toward the null. ",
    "Primary Cox associations use the first completed dataset rather than Rubin pooling. ",
    "Time-varying hazards are assessed with the piecewise Cox tables and PAMM surfaces. ",
    "Independent eICU hlme Sodium ng = 2 is degenerate (entropy 0.000648) and is not used for primary class assignment."
  ),
  "",
  trajectory_ahf_digit_policy_lines(),
  "",
  "## Display rules",
  paste0(
    "All customer-facing Tables, Figures, and figure notes use Times New Roman ",
    "and forbid programming underscores in display labels. ",
    "Finalize rewrites figure text to Times New Roman and applies a delivery display scrub before whitelist prune."
  ),
  "",
  "## Software",
  paste0(
    "Analyses were performed in R with lcmm, survival, pammtools, mgcv, survminer, openxlsx, ",
    "forestploter, data.table, ggplot2, dplyr, tidyr, mice, cmprsk, and survIDINRI; ",
    "Firth Cox used the one-dimensional penalized partial-likelihood implementation described above. ",
    "Paired figure composition used PyMuPDF. Exact versions are listed in the software versions file."
  )
)
writeLines(.md, file.path(.sr, "Methods_statistical_analysis.md"), useBytes = TRUE)

.sw <- trajectory_fcimb_software_versions_txt()
.sw <- .sw[!grepl("^coxphf ", .sw)]
.fp <- tryCatch(as.character(utils::packageVersion("forestploter")), error = function(e) "NA")
.sw <- c(
  .sw,
  paste0("forestploter ", .fp),
  paste0("Python ", paste(strsplit(system2("python3", c("--version"), stdout = TRUE, stderr = TRUE), " ")[[1L]][-1L], collapse = " "),
         " (PyMuPDF for paired figure compose; matplotlib for cross figures)."),
  "Firth Cox: one-dimensional penalized partial likelihood (Efron partial likelihood + 0.5 log Fisher information; profile penalized-likelihood CI; penalized likelihood-ratio P). Risk sets from the survival package; logistf is not used.",
  paste0("cmprsk ", tryCatch(as.character(utils::packageVersion("cmprsk")), error = function(e) "NA"),
         "; survIDINRI ", tryCatch(as.character(utils::packageVersion("survIDINRI")), error = function(e) "NA"), ".")
)
writeLines(.sw, file.path(.sr, "Methods_software_versions.txt"), useBytes = TRUE)

# 图格式
if (exists("pub_figure_ensure_formats", mode = "function")) {
  tryCatch(
    pub_figure_ensure_formats(
      file.path(.sr, "Figures"),
      config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 11))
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

# S1/S2：eICU 插补表可能丢基线列；每次收口按 raw 回填后重建，再镜像到 summary_all
.s12 <- system2(
  "Rscript",
  c(
    "run/trajectory_prognosis/rebuild_wpr_fcimb_tables.R",
    "--index", "Sodium",
    "--proj", .proj,
    "--only-s1s2"
  ),
  stdout = TRUE, stderr = TRUE
)
if (!is.null(attr(.s12, "status")) && attr(.s12, "status") != 0) {
  stop(paste("S1/S2 rebuild:", paste(utils::tail(.s12, 12), collapse = " | ")))
}
.ix_tab <- file.path(.proj, "by_index/\u3010success\u3011Sodium/summary_results/Tables")
for (.bn in c(
  "Table S1. Included vs excluded baseline comparison in the derivation cohort.xlsx",
  "Table S2. Included vs excluded baseline comparison in the validation cohort.xlsx"
)) {
  .src <- file.path(.ix_tab, .bn)
  if (file.exists(.src)) file.copy(.src, file.path(.sr, "Tables", .bn), overwrite = TRUE)
}

# scrub; restore pre-scrub cell values so literature digits are not rounded away
.snap1 <- if (exists("trajectory_fcimb_snapshot_tables", mode = "function")) trajectory_fcimb_snapshot_tables(.sr) else NULL
if (exists("pub_delivery_scrub_display", mode = "function")) {
  tryCatch(pub_delivery_scrub_display(.sr, root = .root), error = function(e) warning(e$message))
}
if (!is.null(.snap1) && exists("trajectory_fcimb_restore_tables_from_snapshot", mode = "function")) {
  tryCatch(trajectory_fcimb_restore_tables_from_snapshot(.sr, .snap1), error = function(e) warning(e$message))
  if (dir.exists(.snap1)) unlink(.snap1, recursive = TRUE)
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
        "结局：ICU 入院锚定的 28 天院内死亡",
        "",
        "套路：双库轨迹预后；JLCM（Sodium、eGFR 各 ng=2）+ 拼图交付 + 稀有交叉格合并 + Firth/调整 Cox + dynpred + PAMM",
        "",
        "本交付范围：Sodium + eGFR 合并交付（主文 Figure 1–8；补充 Figure S1–S10；Table 1–3 与 Table S1–S34）",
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

# 交叉主表、补充表必须在每次收口重出：build 会清空 Tables，不能依赖上一轮残留
.chain <- function(script, args = character()) {
  st <- system2("Rscript", c(script, args), stdout = TRUE, stderr = TRUE)
  if (!is.null(attr(st, "status")) && attr(st, "status") != 0) {
    stop(paste(script, paste(utils::tail(st, 16), collapse = " | ")))
  }
  invisible(st)
}
.chain("run/trajectory_prognosis/repair_ahf_summary_all_cross_firth.R", "--no-methods")
.ce <- file.path(dirname(.sr), "summary_all_delivery_workspace", "_cross_engine")
dir.create(.ce, recursive = TRUE, showWarnings = FALSE)
for (.bn in c(
  "cross_class_patient_level.csv",
  "cross_cox_primary.csv",
  "cross_cox_exploratory.csv"
)) {
  .src <- file.path(.sr, "_internal", .bn)
  if (!file.exists(.src)) stop("缺交叉分析文件: ", .src)
  file.copy(.src, file.path(.ce, .bn), overwrite = TRUE)
}
.chain("run/trajectory_prognosis/rebuild_ahf_cross_pub_tables.R")
for (.old in c(
  "Table 2. Cross classification of Sodium and eGFR trajectory classes.xlsx",
  "Table 3. Mutually adjusted associations of Sodium and eGFR with 28-day mortality.xlsx",
  "Table 3. Mutually adjusted associations of Sodium and eGFR with 28-day in-hospital mortality.xlsx"
)) {
  .op <- file.path(.sr, "Tables", .old)
  if (file.exists(.op)) unlink(.op)
}
.chain("run/trajectory_prognosis/supplement_ahf_summary_all_extensions.R")
.chain("run/trajectory_prognosis/supplement_ahf_sodium_correction_rate.R")
# repair 会写出旧编号 Figure 12/13/S11/S12；未拼图时必须清掉，避免交付面重号
for (.extra in c(
  "Figure 12. Collapsed joint Sodium eGFR risk groups",
  "Figure 13. Primary joint and eGFR focused associations",
  "Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap",
  "Figure S12. Exploratory cross association forest including sparse contrasts"
)) {
  unlink(file.path(.sr, "Figures", "pdf", paste0(.extra, ".pdf")))
  unlink(file.path(.sr, "Figures", "image_information", paste0(.extra, ".md")))
}

# 图：重画轨迹/KM（加大图例行距）→ 拼图 → 交叉图 → 门控改表
.proj_ahf <- .proj
if (!isTRUE(.skip_redraw)) {
for (.ix in c("Sodium", "eGFR")) {
  for (.scr in c(
    "run/trajectory_prognosis/redraw_fcimb_fig1_trajectory.R",
    "run/trajectory_prognosis/redraw_fcimb_fig2_landmark_km.R",
    "run/trajectory_prognosis/redraw_ahf_fig_s4_sensitivity_allcause28.R",
    "run/trajectory_prognosis/redraw_ahf_fig_s5_s6_fcimb.R"
  )) {
    # contour redraw is per index and must label Sodium / eGFR, not the WPR default
    .st <- system2("Rscript", c(.scr, "--proj", .proj_ahf, "--index", .ix), stdout = TRUE, stderr = TRUE)
    if (!is.null(attr(.st, "status")) && attr(.st, "status") != 0) {
      warning(paste(.scr, .ix, paste(utils::tail(.st, 8), collapse = " | ")))
    }
  }
  .stc <- system2(
    "python3",
    c(
      "run/trajectory_prognosis/redraw_wpr_fig_s3_fcimb_contour.py",
      "--proj", .proj_ahf, "--index", .ix
    ),
    stdout = TRUE, stderr = TRUE
  )
  if (!is.null(attr(.stc, "status")) && attr(.stc, "status") != 0) {
    warning(paste("contour", .ix, paste(utils::tail(.stc, 8), collapse = " | ")))
  }
  .st <- system2(
    "Rscript",
    c(
      "run/trajectory_prognosis/redraw_trajectory_pamm_fcimb_panels.R",
      "--proj", .proj_ahf, "--index", .ix,
      "--ylab", "HR for 28-day in-hospital mortality"
    ),
    stdout = TRUE, stderr = TRUE
  )
  if (!is.null(attr(.st, "status")) && attr(.st, "status") != 0) {
    stop(paste("PAMM", .ix, paste(utils::tail(.st, 12), collapse = " | ")))
  }
}
.crs <- system2("python3", "run/trajectory_prognosis/redraw_ahf_cross_pub_quality.py",
                stdout = TRUE, stderr = TRUE)
if (!is.null(attr(.crs, "status")) && attr(.crs, "status") != 0) {
  warning(paste("cross figs:", paste(utils::tail(.crs, 12), collapse = " | ")))
}
.cmb <- system2("python3", "run/trajectory_prognosis/combine_ahf_summary_all_paired_figs.py",
                stdout = TRUE, stderr = TRUE)
if (!is.null(attr(.cmb, "status")) && attr(.cmb, "status") != 0) {
  stop(paste("combine:", paste(utils::tail(.cmb, 12), collapse = " | ")))
}
} # end skip-redraw
# 补充森林依赖 S29/S30/S33，且拼图会清掉交付 PDF 后再回拷 S8–S10；每次收口都重画
.s810 <- system2("python3", "run/trajectory_prognosis/redraw_ahf_supp_forests_pub.py",
                 stdout = TRUE, stderr = TRUE)
if (!is.null(attr(.s810, "status")) && attr(.s810, "status") != 0) {
  stop(paste("S8-S10:", paste(utils::tail(.s810, 16), collapse = " | ")))
}
tryCatch(
  trajectory_ahf_apply_pub_gates(.sr),
  error = function(e) stop(e)
)
.snap2 <- if (exists("trajectory_fcimb_snapshot_tables", mode = "function")) trajectory_fcimb_snapshot_tables(.sr) else NULL
if (exists("pub_delivery_scrub_display", mode = "function")) {
  tryCatch(pub_delivery_scrub_display(.sr, root = .root), error = function(e) stop(e))
}
if (!is.null(.snap2) && exists("trajectory_fcimb_restore_tables_from_snapshot", mode = "function")) {
  tryCatch(trajectory_fcimb_restore_tables_from_snapshot(.sr, .snap2), error = function(e) stop(e))
  if (dir.exists(.snap2)) unlink(.snap2, recursive = TRUE)
}

# 中期：须 34 wx04 复审 P0=0 后才写。标记文件 reports/wx04_p0_clear.txt 含 P0=0。
.wx04_clear <- file.path(.proj, "reports", "wx04_p0_clear.txt")
.wx04_ok <- file.exists(.wx04_clear) && any(grepl("P0\\s*=\\s*0", readLines(.wx04_clear, warn = FALSE)))
if (!.skip_mid && !isTRUE(.wx04_ok)) {
  cli::cli_alert_warning("中期未写：尚未见到 reports/wx04_p0_clear.txt 且 P0=0（midterm_before_wx04_34_gate）")
  .skip_mid <- TRUE
}
if (!.skip_mid) {
  info_mid <- file.path(.sr, "项目信息-中期.md")
  writeLines(enc2utf8(c(
    "客户: 黄世杰",
    "暴露指标: Sodium；eGFR",
    "结局: 28天院内死亡",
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
      outcome_lab = "28天院内死亡",
      methods_lab = "分指标JLCM；拼图；交叉稀有格合并与Firth",
      formula_lines = c(
        "Sodium = 日血清钠（mmol/L）",
        "eGFR = CKD-EPI（mL/min/1.73 m²）"
      )
    ),
    error = function(e) cli::cli_alert_warning("中期: {e$message}")
  )
}

# 中期未写出前不 prune，避免 reports/ 与中期输入被提前移走
if (!isTRUE(.skip_prune) && !isTRUE(.skip_mid) && exists("pub_prune_delivery_root", mode = "function")) {
  tryCatch(pub_prune_delivery_root(.sr), error = function(e) warning(e$message))
}

cli::cli_alert_success("AHF summary_all finalize → {(.sr)}")
cat("ROOT:\n")
print(list.files(.sr))
