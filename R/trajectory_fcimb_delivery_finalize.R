###############################################################################
#  trajectory_fcimb_delivery_finalize.R — 轨迹预后 fcimb summary_results 交付收口
#
#  全项目复用：禁下划线 + Times New Roman + 文献小数位口径写进 Methods +
#  软件版本 txt + 中期（客户可配、默认可无日期）+ 白名单五件套 prune。
#
#  入口：
#    trajectory_fcimb_finalize_summary_delivery(summary_root, …)
#    CLI: Rscript run/trajectory_prognosis/finalize_fcimb_summary_delivery.R \
#           --dir ".../summary_results" --index WPR --client 天涯 --no-date
#
#  挂点：build_fcimb_summary_results.R 末尾（每次重排 summary 后自动收口）
###############################################################################

#' 文献对齐小数位口径（fcimb / JLCM+PAMM 轨迹预后）
#'
#' 对标 Frontiers CIMB fcimb-16-1871653 及同类轨迹表：
#' - HR / 95% CI：2 位小数（如 7.19 (3.79, 13.64)）
#' - P：3 位或 <0.001 / >0.999（NEJM 可变位亦可）
#' - 描述 mean/SD、%、中位/IQR：最多 2–3 位，去尾随 0
#' - Entropy：3 位；BIC/AIC：整数或 1 位
#' - AUC / C-index：3 位
#' - 人数：千分位逗号
trajectory_fcimb_pub_digits_defaults <- function() {
  list(
    est = 2L,
    p = 3L,
    desc = 2L,
    cutoff = 3L,
    int_big_mark = TRUE,
    desc_trim = TRUE,
    p_style = "nejm"
  )
}

trajectory_fcimb_methods_lines <- function(
    index_lab = "WPR",
    ng = 4L,
    covars = c("CHARLSON", "Age", "RDW", "Neutrophil count"),
    formula_line = NULL,
    disease_lab = NULL,
    boot_n = 2000L,
    perm_n = 2000L,
    single_db = FALSE) {
  ix <- as.character(index_lab %||% "Index")[1L]
  .disease <- {
    dl <- as.character(disease_lab %||% "")[1L]
    if (nzchar(dl)) dl
    else if (ix %in% c("Sodium", "eGFR")) "acute heart failure (AHF)"
    else if (identical(toupper(ix), "WPR")) "COPD"
    else "the target ICU condition"
  }
  .disease_short <- if (grepl("AHF|heart failure", .disease, ignore.case = TRUE)) "AHF"
    else if (grepl("COPD", .disease, ignore.case = TRUE)) "COPD"
    else .disease
  if (exists("pipeline_display_label", mode = "function")) {
    ix_disp <- pipeline_display_label(ix)
  } else {
    ix_disp <- gsub("_", " ", ix, fixed = TRUE)
  }
  ng <- as.integer(ng %||% 4L)[1L]
  .disp_cov <- function(v) {
    v <- as.character(v)[1L]
    if (exists("pipeline_display_label", mode = "function")) {
      v <- pipeline_display_label(v)
    }
    v <- gsub("_", " ", v, fixed = TRUE)
    # CamelCase 临床列 → 空格展示（禁编程味）
    v <- gsub("NeutrophilCount", "Neutrophil count", v, fixed = TRUE)
    v <- gsub("LymphocytePercent", "Lymphocyte percent", v, fixed = TRUE)
    v
  }
  dig <- trajectory_fcimb_pub_digits_defaults()
  .is_ahf <- ix %in% c("Sodium", "eGFR")
  .cov_default_wpr <- c("CHARLSON", "Age", "RDW", "NeutrophilCount")
  .cov_default_ahf <- c("APSIII", "CHARLSON", "Weight", "HR")
  covars <- as.character(covars %||% character(0))
  covars <- covars[nzchar(covars)]
  # 调用方若仍传 COPD 默认协变量，AHF 指标强制改用 AHF 锁集；单库勿回退 CHARLSON 模板
  if (!isTRUE(single_db) && (!length(covars) || (.is_ahf && identical(
    sort(gsub(" ", "", covars, fixed = TRUE)),
    sort(gsub(" ", "", .cov_default_wpr, fixed = TRUE))
  )))) {
    covars <- if (.is_ahf) .cov_default_ahf else .cov_default_wpr
  }
  cov_txt <- if (length(covars)) {
    paste(vapply(covars, .disp_cov, character(1)), collapse = ", ")
  } else {
    "see Model 2 footnotes in the inferential tables"
  }
  formula_line <- as.character(formula_line %||% "")[1L]
  if (!nzchar(formula_line)) {
    if (identical(toupper(ix), "WPR")) {
      formula_line <- "WPR = WBC / Platelet count (unitless ratio; components excluded from adjustment models)."
    } else if (identical(ix, "Sodium")) {
      formula_line <- "Sodium = first daily serum sodium (mmol/L) on each ICU hospital day 1–28."
    } else if (identical(ix, "eGFR")) {
      formula_line <- paste0(
        "eGFR = CKD-EPI creatinine equation from daily creatinine (mL/min/1.73 m²); ",
        "components excluded from adjustment models."
      )
    } else if (identical(toupper(ix), "FIB4") || identical(ix, "FIB-4")) {
      formula_line <- paste0(
        "FIB-4 = (Age [years] × AST [U/L]) / (Platelet count [×10⁹/L] × √ALT [U/L]); ",
        "components excluded from adjustment models."
      )
    } else {
      formula_line <- sprintf("%s formula: see composite index library / Methods footnotes.", ix_disp)
    }
  }
  .single <- isTRUE(single_db)
  .cov_extra <- if (.single) {
    "PAMM gam terms match this set. Exposure formula components were excluded from adjustment models."
  } else if (.is_ahf) {
    "Both databases share this locked adjustment set. PAMM gam terms match this set. Exposure components were not entered as covariates."
  } else {
    paste0(
      "Lymphocyte percent was unavailable in eICU and was excluded so both databases share an ",
      "identical adjustment set. PAMM gam terms match this set (no lymphocyte percent). ",
      "Exposure components were not entered as covariates."
    )
  }
  .pw_cut <- if (.is_ahf) "cut locked from derivation search" else if (.single) "cut from MIMIC search" else "WPR cut = 14 days"
  .B_boot <- format(as.integer(boot_n %||% 2000L)[1L], big.mark = ",")
  .B_perm <- format(as.integer(perm_n %||% 2000L)[1L], big.mark = ",")
  .fig_pamm <- if (.single) "Figure 4" else "Figures 5–6"
  .tab_inf <- if (.single) "Tables S4–S6" else "Tables S7–S11"
  .tab_base <- if (.single) "Table S1" else "Tables S1–S2"
  .design <- if (.single) {
    sprintf(
      paste0(
        "This single-database trajectory–prognosis study used MIMIC-IV as the analysis cohort. ",
        "Eligible adults with ", .disease, " admitted to ICU were followed for **admission-anchored ",
        "28-day mortality**. Longitudinal %s trajectories were modelled with joint latent class mixed ",
        "models (JLCM); class membership was linked to mortality with piecewise Cox models, landmark ",
        "dynamic prediction, and piece-wise exponential additive mixed models (PAMM). ",
        "**Scope of this delivery: %s only.**"
      ),
      ix_disp, ix_disp
    )
  } else {
    sprintf(
      paste0(
        "This dual-database trajectory–prognosis study used MIMIC-IV as the derivation cohort ",
        "and eICU-CRD as the external validation cohort. Eligible adults with ", .disease, " admitted to ICU ",
        "were followed for **admission-anchored 28-day mortality**. Longitudinal %s trajectories ",
        "were modelled with joint latent class mixed models (JLCM); class membership was linked to ",
        "mortality with piecewise Cox models, landmark dynamic prediction, and piece-wise exponential ",
        "additive mixed models (PAMM). **Scope of this delivery: %s only.**"
      ),
      ix_disp, ix_disp
    )
  }
  .exposure_ng <- if (.single) {
    sprintf(
      paste0(
        "Primary JLCM solution used **%d** latent classes (BIC among high-entropy candidates on the ",
        "analysis cohort; classes <5%% of the cohort are disclosed). ",
        "Dynamic-prediction legends (Figure 3) must show exactly %d classes (no extra Class bands)."
      ),
      ng, ng
    )
  } else {
    sprintf(
      paste0(
        "Primary JLCM solution used **%d** latent classes (BIC among high-entropy candidates after ",
        "dual-database covariate lock; classes <5%% of the derivation cohort are disclosed). ",
        "Validation applied discovery parameters without re-estimating mean trajectories. ",
        "Dynamic-prediction legends (Figures 3–4) must show exactly %d classes (no extra Class bands)."
      ),
      ng, ng
    )
  }
  .cov_para <- if (.single) {
    sprintf(
      paste0(
        "Candidate clinical covariates were screened on the analysis cohort with univariate Cox ",
        "models (entry P < 0.10), then multicollinearity screening with GVIF (strict threshold = 4; ",
        "loose = 10). The final Model 2 adjustment set for JLCM survival linkage, PAMM, and ",
        "class–mortality models was **%s**. %s"
      ),
      cov_txt, .cov_extra
    )
  } else {
    sprintf(
      paste0(
        "Candidate clinical covariates were screened on the derivation cohort with univariate Cox ",
        "models (entry P < 0.10), then multicollinearity screening with GVIF (strict threshold = 4; ",
        "loose = 10). The final dual-database locked set for JLCM survival linkage, PAMM, and ",
        "class–mortality models was **%s**. %s"
      ),
      cov_txt, .cov_extra
    )
  }
  .models_para <- if (.single) {
    paste0(
      "JLCM (`lcmm`) estimated class-specific trajectories and posterior class probabilities. ",
      "Piecewise Cox models summarized time-dependent class–mortality hazard ratios with an optimally ",
      "searched cut on MIMIC (", .pw_cut, "). Dynamic prediction used Weibull landmark models at days ",
      "3, 5, 7, and 12. ",
      "PAMM (`pammtools` + `mgcv`) estimated continuous time-varying log-hazard surfaces and ",
      "exposure-burden associations; ", .fig_pamm, " y-axis labels report HR for 28-day mortality. ",
      .tab_inf, " (adjusted piecewise Cox, PAMM exposure-metric Cox, and class–mortality Cox) ",
      "were fit on each of the m = 5 completed datasets and combined by Rubin's rules; latent class ",
      "labels were fixed from the JLCM solution on complete dataset #1."
    )
  } else {
    paste0(
      "JLCM (`lcmm`) estimated class-specific trajectories and posterior class probabilities. ",
      "Piecewise Cox models summarized time-dependent class–mortality hazard ratios with an optimally ",
      "searched cut on derivation (locked for validation; ", .pw_cut, "). Dynamic prediction used ",
      "Weibull landmark models at days 3, 5, 7, and 12. Figure S2 compares dynamic versus static ",
      "time-dependent AUC with percentile 95% bootstrap CIs (B = ", .B_boot, ") and paired permutation tests ",
      "of the AUC difference (B = ", .B_perm, "; not DeLong; engine `trajectory_weibull_compare` ",
      "`boot_n` / `perm_n`). ",
      "PAMM (`pammtools` + `mgcv`) estimated continuous time-varying log-hazard surfaces and ",
      "exposure-burden associations; Figures 5–6 y-axis labels report HR for 28-day mortality. ",
      "Tables S7–S11 (adjusted piecewise Cox, PAMM exposure-metric Cox, ",
      "and class–mortality Cox) were fit on each of the m = 5 completed datasets and combined by ",
      "Rubin's rules; latent class labels were fixed from the JLCM solution on complete dataset #1."
    )
  }
  .fig_order <- if (.single) {
    c(
      "Single-database delivery uses continuous figure/table numbers (no dual-db role gaps):",
      "",
      "- Figure 1: trajectory classes (MIMIC-IV)",
      "- Figure 2: Kaplan–Meier by class",
      "- Figure 3: dynamic prediction",
      "- Figure 4: PAMM time-varying association",
      "- Figure S1: flowchart",
      "- Figure S2: dynamic versus static prediction discrimination",
      "- Figure S3: PAMM time-varying Log(HR) surface",
      "- Figure S4–S6: sensitivity trajectory / dynpred / PAMM (28-day complete follow-up)",
      "- Table 1: baseline by trajectory class",
      "- Table S1: included vs excluded",
      "- Table S2: JLCM fit metrics",
      "- Table S3: mean posterior probabilities",
      "- Table S4: piecewise Cox time-dependent HR",
      "- Table S5: PAMM exposure-metric associations",
      "- Table S6: class–mortality (cause-specific)"
    )
  } else {
    c(
      "Delivery numbering follows Frontiers CIMB fcimb-16-1871653 where counterparts exist:",
      "",
      "- Figure 1: trajectory classes (derivation + validation)",
      "- Figure 2: Kaplan–Meier by class (derivation + validation)",
      "- Figure 3: dynamic prediction (MIMIC derivation)",
      "- Figure 4: dynamic prediction (eICU external)",
      "- Figure 5–6: PAMM time-varying association panels",
      "- Figure S1: flowchart (version F only)",
      "- Figure S2: dynamic versus static time-dependent AUC",
      "- Figure S3: PAMM Days × exposure Log(HR) surface",
      "- Figure S4–S6: sensitivity trajectory / dynpred / PAMM",
      "- Tables 1 / S1–S11: baseline, selection metrics, posterior probabilities, time-dependent HR, exposure burden, class–mortality associations"
    )
  }
  # P0: sole attrition version F; primary = admission-anchored 28-day mortality
  c(
    sprintf("# Statistical analysis (%s trajectory — %s ICU%s)",
            ix_disp, .disease_short, if (.single) "; MIMIC-IV only" else ""),
    "",
    "## Study design",
    .design,
    "",
    "## Cohort attrition (version F; sole reporting version)",
    paste0(
      "Starting pools were the ", .disease, " D02 extracts with 28-day survival fields ",
      "(Figure S1). **Excluded for insufficient ", ix_disp, " trajectory data** is the union of ",
      "two coded filters: (i) fewer than 2 non-missing index days when building `12_", toupper(ix),
      ".RData`; (ii) day-1 index not finite after merge (`trajectory_filter_to_index_cohort`). ",
      "Analytic samples are the post-filter ",
      "JLCM cohorts. MICE fit on these rows **did not remove additional participants**; older ",
      "attrition labels “After imputation” were misnomers for the trajectory filter. ",
      "**Do not report a parallel ICU-wide stepwise chain (legacy version I) alongside version F.**"
    ),
    "",
    "## Outcome definition (P0-critical)",
    paste0(
      "- Time zero: ICU admission.\n",
      "- Primary event: admission-anchored **28-day mortality** (extract flag ",
      "`death_within_hosp_28days` → `survival_28d`), including deaths after hospital discharge ",
      "within the 28-day window. Not identical to in-hospital death only (`is_hosp_dead`).\n",
      "- Display term in tables/figures: **28-day mortality** (", .fig_pamm, " y-axis: ",
      "HR for 28-day mortality).\n",
      if (.single) {
        "- Fine–Gray competing-risk models for alive discharge are **not** the primary reporting path.\n"
      } else {
        paste0(
          "- Sensitivity (Figures S4–S6) re-derives the event from timestamps ",
          "(`dead_time − icu_intime`).\n",
          "- Fine–Gray competing-risk models for alive discharge are **not** the primary reporting path.\n"
        )
      }
    ),
    "",
    "## Exposure",
    formula_line,
    .exposure_ng,
    "",
    "## Covariates",
    .cov_para,
    "",
    "## Exposure time grid",
    paste0(
      "Daily ", ix_disp, " values were taken from ICU hospital-day laboratory panels relative to ICU admission ",
      "(hospital/ICU day 1 through day 28), not calendar dates. JLCM / PAMM used the same day index ",
      "(`time_day` = 1…28)."
    ),
    "",
    "## Statistical models",
    .models_para,
    "",
    "## Figure 1 trajectory display",
    paste0(
      "Figure 1 shows class-specific mean trajectories only (no individual observation scatter). ",
      if (.single) {
        "Class-specific mean trajectories from JLCM predictY fitted means on the analysis cohort."
      } else {
        paste0(
          "Panel a = JLCM predictY fitted class means; panel b = LOESS-smoothed class-wise daily observed ",
          "means after fixed-parameter predictClass assignment."
        )
      }
    ),
    "",
    if (.single) NULL else c(
      "## Sensitivity: 28-day complete follow-up (Figures S4–S6)",
      paste0(
        "Primary event uses admission-anchored 28-day mortality (`death_within_hosp_28days`). ",
        "Sensitivity re-derived a complete-follow-up 28-day all-cause event from timestamps: ",
        "let Δ = dead_time − icu_intime (days); event = 1 if dead_time is observed and ",
        "0 ≤ Δ ≤ 28 (including post-discharge deaths), else 0; follow-up time = min(28, Δ) if event = 1, ",
        "else 28. JLCM / dynpred / PAMM were refit under this definition (Figures S4–S6)."
      ),
      ""
    ),
    "## Imputation",
    paste0(
      "MICE (`mice`), method = cart, m = 5, maxit = 5, seed = 42558177. The imputed variable set was ",
      "the analysis baseline matrix after analysis_exclusion, excluding composite-index columns and ",
      "outcome/administrative leak variables listed in config (`exclude_from_mice_cols`); the outcome ",
      "was not used to drop rows at the MI step. Complete dataset #1 was used for operational layers ",
      "(Table 1, Figures, JLCM class assignment). Inferential Cox ", .tab_inf, " used Rubin's rules ",
      "across m = 5. Baseline ", .tab_base, " Included columns mirror Table 1 (complete #1); Excluded ",
      "columns remain unimputed raw."
    ),
    "",
    "## Reporting digits (literature-aligned)",
    sprintf(
      paste0(
        "Numeric display follows the index literature and project publication rules: hazard ratios and ",
        "95%% CIs to %d decimal places; P values to %d decimals or <0.001 / >0.999; descriptive continuous ",
        "statistics and percentages up to %d decimals with trailing zeros trimmed; AUC / C-index to 3 decimals; ",
        "entropy to 3 decimals; counts with thousands separators. Display labels use Times New Roman ",
        "(Liberation Serif fallback) and never show programming underscores."
      ),
      dig$est, dig$p, dig$desc
    ),
    "",
    "## Figure and table order",
    .fig_order,
    "",
    "## Software",
    "Analyses were performed in R. Core packages included lcmm, survival, pammtools, mgcv, survminer, openxlsx, forestploter, data.table, ggplot2, and mice. Exact versions are listed in Methods software versions.txt."
  )
}

trajectory_fcimb_software_versions_txt <- function() {
  pkgs <- c(
    "lcmm", "survival", "pammtools", "mgcv", "survminer",
    "openxlsx", "forestploter", "data.table", "ggplot2",
    "dplyr", "tidyr", "mice", "cli", "jsonlite"
  )
  vers <- vapply(pkgs, function(p) {
    if (requireNamespace(p, quietly = TRUE)) {
      as.character(utils::packageVersion(p))
    } else {
      "not installed"
    }
  }, character(1))
  c(
    paste0("R ", R.version$version.string),
    paste0(pkgs, " ", vers),
    "Figure fonts: Times New Roman / Liberation Serif (serif fallback).",
    "Publication scrub: underscores removed from tables and figure legends; Times forced on xlsx."
  )
}

#' 写 Methods + 软件版本（覆盖交付根）
trajectory_fcimb_write_methods_software <- function(
    summary_root,
    index_lab = "WPR",
    ng = 4L,
    covars = NULL,
    formula_line = NULL,
    disease_lab = NULL,
    boot_n = 2000L,
    perm_n = 2000L,
    single_db = FALSE) {
  sr <- as.character(summary_root %||% "")[1L]
  stopifnot(dir.exists(sr))
  md <- trajectory_fcimb_methods_lines(
    index_lab = index_lab, ng = ng, covars = covars, formula_line = formula_line,
    disease_lab = disease_lab, boot_n = boot_n, perm_n = perm_n,
    single_db = single_db
  )
  writeLines(md, file.path(sr, "Methods_statistical_analysis.md"), useBytes = TRUE)
  writeLines(
    trajectory_fcimb_software_versions_txt(),
    file.path(sr, "Methods_software_versions.txt"),
    useBytes = TRUE
  )
  invisible(list(
    methods = file.path(sr, "Methods_statistical_analysis.md"),
    software = file.path(sr, "Methods_software_versions.txt")
  ))
}

#' 中期：客户可配；默认不写日期
trajectory_fcimb_write_midterm_report <- function(
    summary_root,
    index_lab = "WPR",
    client = "天涯",
    no_date = TRUE,
    ng = 4L,
    outcome_lab = "28天死亡",
    methods_lab = "JLCM轨迹、分段Cox、动态预测、PAMM",
    database = "MIMIC-IV、eICU",
    formula_lines = NULL) {
  sr <- as.character(summary_root %||% "")[1L]
  stopifnot(dir.exists(sr))
  ix <- as.character(index_lab %||% "WPR")[1L]
  ix_disp <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(ix)
  } else {
    gsub("_", " ", ix, fixed = TRUE)
  }
  client <- as.character(client %||% "")[1L]
  if (!nzchar(client)) {
    # 优先读已落盘项目信息；勿静默回退天涯冲掉用户指定名
    .pi <- file.path(sr, "项目信息.md")
    if (file.exists(.pi)) {
      .ln <- readLines(.pi, warn = FALSE, encoding = "UTF-8")
      .hit <- grep("^\\s*客户\\s*[:：]", .ln, value = TRUE)
      if (length(.hit)) {
        client <- trimws(sub("^\\s*客户\\s*[:：]\\s*", "", .hit[[1L]]))
      }
    }
  }
  if (!nzchar(client)) client <- "天涯"
  if (is.null(formula_lines) || !length(formula_lines)) {
    formula_lines <- if (identical(toupper(ix), "WPR")) {
      "WPR = WBC / Platelet count"
    } else if (identical(toupper(ix), "FIB4") || identical(ix, "FIB-4")) {
      "FIB-4 = (Age [years] × AST [U/L]) / (Platelet count [×10⁹/L] × √ALT [U/L])"
    } else {
      sprintf("%s（见 Methods）", ix_disp)
    }
  }
  .db_txt <- as.character(database %||% "")[1L]
  .single_db <- identical(.db_txt, "MIMIC-IV") ||
    grepl("MIMIC-IV only|单库", .db_txt) ||
    (!grepl("eICU", .db_txt, ignore.case = TRUE) && grepl("MIMIC", .db_txt, ignore.case = TRUE))
  .is_ap <- grepl("41_AP|/AP/|acute.?pancreat|急性胰腺炎", sr, ignore.case = TRUE) ||
    grepl("41_AP|/AP/", getwd(), ignore.case = TRUE)
  .pop <- if (
    ix %in% c("Sodium", "eGFR", "Sodium_eGFR") ||
      grepl("Sodium|eGFR|AHF|heart\\s*failure", ix, ignore.case = TRUE)
  ) {
    if (.single_db) "急性心衰（AHF）ICU 患者（MIMIC-IV）"
    else "急性心衰（AHF）ICU 患者（发现集 MIMIC-IV；外验 eICU）"
  } else if (.is_ap) {
    if (.single_db) "急性胰腺炎（AP）ICU 患者（MIMIC-IV）"
    else "急性胰腺炎（AP）ICU 患者（发现集 MIMIC-IV；外验 eICU）"
  } else if (.single_db) {
    "ICU 患者（MIMIC-IV）"
  } else {
    "COPD ICU 患者（发现集 MIMIC-IV；外验 eICU）"
  }
  info <- file.path(sr, "项目信息-中期.md")
  .info_lines <- c(
    sprintf("客户: %s", client),
    sprintf("暴露指标: %s", ix_disp),
    sprintf("结局: %s", outcome_lab),
    sprintf("报告标题: %s轨迹类别与%s的关联分析", ix_disp, outcome_lab),
    "标题副题: 中期分析结果",
    sprintf("研究人群: %s", .pop),
    sprintf("分析方法: %s（主分析 %d 类）", methods_lab, as.integer(ng)[1L]),
    sprintf("数据集: %s", database),
    "类型: 中期分析结果",
    sprintf("指标计算公式: %s", paste(formula_lines, collapse = "；")),
    if (isTRUE(no_date)) "分析日期: 无" else NULL,
    if (isTRUE(no_date)) "日期: 无" else NULL,
    ""
  )
  .txt_body <- paste(enc2utf8(as.character(.info_lines)), collapse = "\n")
  if (!grepl("\n$", .txt_body)) .txt_body <- paste0(.txt_body, "\n")
  writeBin(charToRaw(.txt_body), info)

  # 校验（若有 CKM helper）
  .py_v <- Sys.which("python3")
  if (!nzchar(.py_v)) .py_v <- Sys.which("python")
  .helper <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final"),
    "python", "ckm_midterm_validate_info.py"
  )
  if (nzchar(.py_v) && file.exists(.helper)) {
    .st_v <- tryCatch(
      system2(.py_v, c(.helper, info, if (isTRUE(no_date)) "--no-date" else NULL),
              stdout = TRUE, stderr = TRUE),
      error = function(e) structure(conditionMessage(e), status = 1L)
    )
    .v_ok <- is.null(attr(.st_v, "status")) || identical(as.integer(attr(.st_v, "status")), 0L)
    if (!isTRUE(.v_ok)) {
      warning("midterm info validate: ", paste(utils::tail(.st_v, 4), collapse = " | "))
    }
  }

  tabs <- list.files(file.path(sr, "Tables"), pattern = "\\.xlsx$", full.names = FALSE)
  pdf_dir <- file.path(sr, "Figures", "pdf")
  figs <- if (dir.exists(pdf_dir)) {
    list.files(pdf_dir, pattern = "\\.pdf$", full.names = FALSE)
  } else {
    list.files(file.path(sr, "Figures"), pattern = "\\.pdf$", full.names = FALSE)
  }
  .pick <- function(pats, pool) {
    for (p in pats) {
      hit <- pool[grepl(p, pool, ignore.case = TRUE)]
      if (length(hit)) return(hit[[1L]])
    }
    NA_character_
  }
  sec <- function(title, table = NULL, figure = NULL, caption = "", annotation = "", intro = NULL) {
    out <- list(title = title, caption = caption, annotation = annotation)
    if (!is.null(intro) && length(intro)) out$intro <- as.list(intro)
    if (!is.null(table) && !is.na(table)) out$table <- table
    if (!is.null(figure) && !is.na(figure)) out$figure <- figure
    out
  }
  # AHF Sodium+eGFR 双指标交付：强制走角色绑定 builder（禁 WPR/COPD 的 S7–S11 错贴）
  .ahf_dual_src <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final"),
    "R", "trajectory_ahf_dual_midterm.R"
  )
  if (file.exists(.ahf_dual_src)) {
    tryCatch(source(.ahf_dual_src, local = FALSE), error = function(e) {
      warning("source trajectory_ahf_dual_midterm.R failed: ", conditionMessage(e))
    })
  }
  .is_ahf_dual <- exists("trajectory_ahf_dual_is_delivery", mode = "function") &&
    isTRUE(trajectory_ahf_dual_is_delivery(sr))

  # 优先复用已有完整 content.json（含「主要结论」与长注释），避免 finalize 再写成空壳
  # AHF 双指标：复用前必须过角色校验，否则强制重建
  cj_existing <- file.path(sr, "content.json")
  .keep_rich <- identical(toupper(Sys.getenv("MEDICAL_BLOCKS_MIDTERM_KEEP_CONTENT", "1")), "1") ||
    identical(toupper(Sys.getenv("MEDICAL_BLOCKS_MIDTERM_KEEP_CONTENT", "1")), "TRUE")
  .has_rich <- FALSE
  if (isTRUE(.keep_rich) && file.exists(cj_existing)) {
    .cj0 <- tryCatch(jsonlite::fromJSON(cj_existing, simplifyVector = FALSE), error = function(e) NULL)
    .ch_titles <- if (!is.null(.cj0$chapters)) {
      vapply(.cj0$chapters, function(ch) as.character(ch$title %||% "")[1L], character(1))
    } else {
      character(0)
    }
    .has_rich <- any(grepl("结论", .ch_titles))
    if (isTRUE(.has_rich) && isTRUE(.is_ahf_dual) &&
          exists("trajectory_ahf_dual_content_ok", mode = "function") &&
          !isTRUE(trajectory_ahf_dual_content_ok(.cj0, sr))) {
      message("midterm: AHF 双指标旧 content.json 表角色校验失败（时依/暴露错贴或缩略词残留），强制重建")
      .has_rich <- FALSE
    }
    if (isTRUE(.has_rich)) {
      message("midterm: 复用已有 content.json（含结论章），不覆盖为空壳模板")
      content <- .cj0
    }
  }
  if (isTRUE(.is_ahf_dual) && !isTRUE(.has_rich) &&
        exists("trajectory_ahf_dual_build_midterm_content", mode = "function")) {
    message("midterm: 使用 AHF Sodium+eGFR 专用 content builder（按文件名角色绑表）")
    content <- trajectory_ahf_dual_build_midterm_content(
      sr,
      client = client,
      formula_lines = formula_lines
    )
    .has_rich <- TRUE
  }
  if (!isTRUE(.has_rich)) {
  # 读表补关键数字进注释（无表则退回定性句，禁止编造）
  .read_xlsx <- function(bn) {
    p <- file.path(sr, "Tables", bn)
    if (!file.exists(p)) return(NULL)
    tryCatch(as.data.frame(openxlsx::read.xlsx(p, colNames = FALSE), stringsAsFactors = FALSE),
             error = function(e) NULL)
  }
  .cell <- function(df, r, c) {
    if (is.null(df) || r > nrow(df) || c > ncol(df)) return(NA_character_)
    x <- df[r, c]
    if (is.null(x) || length(x) < 1L || is.na(x)) return(NA_character_)
    trimws(as.character(x))
  }
  ng_i <- as.integer(ng)[1L]
  body <- list()
  f1 <- .pick("^Figure 1\\.", figs)
  f2 <- .pick("^Figure 2\\.", figs)
  f3 <- .pick("^Figure 3\\.", figs)
  f4 <- .pick("^Figure 4\\.", figs)
  f5 <- .pick("^Figure 5\\.", figs)
  f6 <- .pick("^Figure 6\\.", figs)
  t1 <- .pick("^Table 1\\.", tabs)
  t1df <- if (!is.na(t1)) .read_xlsx(t1) else NULL
  n_der <- if (!is.null(t1df)) {
    h <- paste(.cell(t1df, 1L, 2L), .cell(t1df, 2L, 2L), sep = " ")
    m <- regmatches(h, regexpr("N\\s*=\\s*[0-9,]+", h, ignore.case = TRUE))
    if (length(m)) m else NA_character_
  } else NA_character_
  n_val <- if (!is.null(t1df)) {
    h <- paste(.cell(t1df, 1L, 3L), .cell(t1df, 2L, 3L), sep = " ")
    m <- regmatches(h, regexpr("N\\s*=\\s*[0-9,]+", h, ignore.case = TRUE))
    if (length(m)) m else NA_character_
  } else NA_character_
  if (!is.na(f1)) {
    body[[length(body) + 1L]] <- sec(
      "轨迹类别",
      figure = f1,
      caption = sprintf("%s 潜类别轨迹（发现集与外验）", ix_disp),
      intro = sprintf("图给出发现集与外验的 %s 潜类别纵向均值轨迹。", ix_disp),
      annotation = sprintf(
        "主分析锁定 %d 类。上下栏分别为 MIMIC 发现集与 eICU 外验类别均值轨迹；外验按发现集参数赋类。具体各类 n 与占比见选类补充表。",
        ng_i
      )
    )
  }
  if (!is.na(t1)) {
    body[[length(body) + 1L]] <- sec(
      "基线特征",
      table = t1,
      caption = "发现集与外验基线特征",
      intro = "表对照两库分析集基线。",
      annotation = paste0(
        "发现集与外验分析集",
        if (!is.na(n_der) && !is.na(n_val)) sprintf("分别为 %s 与 %s。", n_der, n_val) else "人数见表头。",
        if (ix %in% c("Sodium", "eGFR") || grepl("Sodium|eGFR|AHF", ix, ignore.case = TRUE)) {
          "两库在人口学、实验室与评分上多有差异；调整集双库锁定为 APSIII、CHARLSON、Weight、HR。"
        } else {
          "两库在人口学、实验室与评分上多有差异；调整集双库锁定为 CHARLSON、Age、RDW、Neutrophil count。"
        }
      )
    )
  }
  if (!is.na(f2)) {
    body[[length(body) + 1L]] <- sec(
      "生存曲线", figure = f2, caption = "按轨迹类别的 Kaplan–Meier 曲线",
      annotation = "按潜类别分层的 admission-anchored 28 天死亡 KM（含出院后 28 天内死亡；非纯院内死亡），分库展示，并给出分段 landmark 与 log-rank。高风险轨迹类生存更低；时依 HR 见补充表。"
    )
  }
  if (!is.na(f3)) {
    body[[length(body) + 1L]] <- sec(
      "动态预测（发现集）", figure = f3, caption = "发现集 landmark 动态预测",
      annotation = "MIMIC 发现集 Weibull landmark 动态预测：按住院日展示各类条件预后分化。"
    )
  }
  if (!is.na(f4)) {
    body[[length(body) + 1L]] <- sec(
      "动态预测（外验）", figure = f4, caption = "外验 landmark 动态预测",
      annotation = "eICU 外验在发现集锁定轨迹结构下的 landmark 动态预测，用于核对方向是否一致。"
    )
  }
  if (!is.na(f5)) {
    body[[length(body) + 1L]] <- sec(
      "PAMM（发现集）", figure = f5, caption = "发现集 PAMM 时变关联",
      annotation = "发现集 PAMM 四面板（连续效应、高低阈值与暴露比例/累积负担）。阈值与调整集与暴露负担补充表一致。"
    )
  }
  if (!is.na(f6)) {
    body[[length(body) + 1L]] <- sec(
      "PAMM（外验）", figure = f6, caption = "外验 PAMM 时变关联",
      annotation = "外验 PAMM 四面板，阈值锁定发现集；高暴露相关面板应与外验暴露负担表方向一致。"
    )
  }
  # 补充分析：小节标题写分析含义（禁「补充表 S* / 附图 S*」文件标签当目录）
  supp <- list()
  .add_fig <- function(pat, title, caption, annotation) {
    fs <- .pick(pat, figs)
    if (!is.na(fs)) {
      supp[[length(supp) + 1L]] <<- sec(title, figure = fs, caption = caption, annotation = annotation)
    }
  }
  .add_tab <- function(pat, title, caption, annotation) {
    tb <- .pick(pat, tabs)
    if (!is.na(tb)) {
      supp[[length(supp) + 1L]] <<- sec(title, table = tb, caption = caption, annotation = annotation)
    }
  }
  .add_fig("^Figure S1\\.", "纳排流程", "研究对象纳排流程",
           if (ix %in% c("Sodium", "eGFR") || grepl("Sodium|eGFR|AHF", ix, ignore.case = TRUE)) {
             "双库 CONSORT：顶框为 AHF ICU 提取合计，Exclude 为轨迹不可分析人数，底部分叉为发现集与外验最终 n。"
           } else {
             "双库 CONSORT：顶框为 COPD ICU 提取合计，Exclude 为轨迹不可分析人数，底部分叉为发现集与外验最终 n。"
           })
  .add_fig("^Figure S2\\.", "动静态预测判别", "动态与静态预测判别比较",
           "按 landmark 日比较动态模型与静态模型的时间依赖 AUC，说明纳入纵向信息后判别是否改善。")
  .add_fig("^Figure S3\\.", "PAMM 时变对数风险面", "PAMM Days×暴露对数风险面",
           "住院日与暴露水平交互的时变 log(HR) 面，补充主文 PAMM 四面板的连续结构。")
  .add_fig("^Figure S4\\.", "敏感性轨迹（完整随访）", "完整随访定义下的敏感性轨迹",
           "28 天完整随访死亡定义下重展示轨迹，核对主分析类别形态是否稳健。")
  .add_fig("^Figure S5\\.", "敏感性动态预测", "敏感性 landmark 动态预测",
           "同一完整随访结局下的 landmark 动态预测，与主文动态预测对照。")
  .add_fig("^Figure S6\\.", "敏感性 PAMM 关联", "敏感性 PAMM 时变关联",
           "完整随访结局下的 PAMM 四面板，核对高/低暴露负担方向是否与主分析一致。")
  # 附表：尽量从单元格拼注释；读失败则写定性长句
  .ann_s3 <- {
    tb <- .pick("^Table S3\\.", tabs); df <- if (!is.na(tb)) .read_xlsx(tb) else NULL
    if (is.null(df)) {
      sprintf("JLCM ng=1–%d 的似然、BIC、Entropy 与各类占比；主分析按 BIC+高 Entropy 锁定 %d 类。", ng_i + 1L, ng_i)
    } else {
      # 找 ng 行（第 1 列等于 ng）
      hit <- which(suppressWarnings(as.integer(df[[1]])) == ng_i)
      if (!length(hit)) {
        sprintf("见选类表：主分析锁定 %d 类（BIC 与 Entropy 见单元格）。", ng_i)
      } else {
        r <- hit[[1L]]
        sprintf(
          "ng=%d 行：LogLik=%s，BIC=%s，Entropy=%s；各类占比见同行 Class 列。主分析据此锁定 %d 类。",
          ng_i, .cell(df, r, 2L), .cell(df, r, 3L), .cell(df, r, 4L), ng_i
        )
      }
    }
  }
  .ann_s7 <- {
    tb <- .pick("^Table S7\\.", tabs); df <- if (!is.na(tb)) .read_xlsx(tb) else NULL
    if (is.null(df)) {
      "分段 Cox 时依 HR（发现集）：以 Class 1 为参照；切点与各类 HR(95%CI) 见表内。"
    } else {
      paste0(
        "分段 Cox（发现集），参照 Class 1。表内分段列为时依窗口；",
        "Class 2 早段/晚段分别为 ", .cell(df, 4L, 2L), " / ", .cell(df, 4L, 3L), "；",
        "Class 4 为 ", .cell(df, 6L, 2L), " / ", .cell(df, 6L, 3L), "。"
      )
    }
  }
  .ann_s8 <- {
    tb <- .pick("^Table S8\\.", tabs); df <- if (!is.na(tb)) .read_xlsx(tb) else NULL
    if (is.null(df)) {
      "分段 Cox 时依 HR（外验）：切点锁定发现集；参照 Class 1。"
    } else {
      paste0(
        "外验分段 Cox，切点锁定发现集。Class 2：", .cell(df, 4L, 2L), " / ", .cell(df, 4L, 3L),
        "；Class 4：", .cell(df, 6L, 2L), " / ", .cell(df, 6L, 3L), "。"
      )
    }
  }
  .ann_s9 <- {
    tb <- .pick("^Table S9\\.", tabs); df <- if (!is.na(tb)) .read_xlsx(tb) else NULL
    .cov9 <- if (ix %in% c("Sodium", "eGFR") || grepl("Sodium|eGFR|AHF", ix, ignore.case = TRUE)) {
      "APSIII、CHARLSON、Weight、HR"
    } else {
      "CHARLSON、Age、RDW、Neutrophil count"
    }
    if (is.null(df)) {
      paste0("发现集暴露负担：连续效应、高低阈值与暴露比例/累积负担 HR 见表；调整集与主文一致（", .cov9, "）。")
    } else {
      paste0(
        "发现集暴露负担（调整 ", .cov9, "）。",
        "连续效应 ", .cell(df, 2L, 4L), "；高阈值 ", .cell(df, 4L, 4L),
        "；高暴露比例 ", .cell(df, 6L, 4L), "。"
      )
    }
  }
  .ann_s10 <- {
    tb <- .pick("^Table S10\\.", tabs); df <- if (!is.na(tb)) .read_xlsx(tb) else NULL
    if (is.null(df)) {
      "外验暴露负担：阈值锁定发现集；连续与高阈值效应见表。"
    } else {
      paste0(
        "外验暴露负担（同调整集与发现集阈值）。",
        "连续效应 ", .cell(df, 2L, 4L), "；高阈值 ", .cell(df, 4L, 4L),
        "；高暴露比例 ", .cell(df, 6L, 4L), "。"
      )
    }
  }
  .ann_s11 <- {
    tb <- .pick("^Table S11\\.", tabs); df <- if (!is.na(tb)) .read_xlsx(tb) else NULL
    if (is.null(df)) {
      "轨迹类与 28 天死亡的因特异 Cox HR（参照 Class 1）。事件含出院后死亡，故不报告 Fine-Gray（存活出院为竞争）。"
    } else {
      paste0(
        "因特异 Cox only（参照 Class 1；无 Fine-Gray）。Class 2：", .cell(df, 3L, 2L),
        "；Class 3：", .cell(df, 4L, 2L),
        "；Class 4：", .cell(df, 5L, 2L), "。事件定义与脚注见 Table S11。"
      )
    }
  }
  .add_tab("^Table S1\\.", "发现集纳入排除对照", "发现集纳入与排除对象基线对照",
           "发现集纳入与排除对象基线及 SMD；排除以轨迹不可分析为主，部分生命体征/实验室 SMD 可偏大。")
  .add_tab("^Table S2\\.", "外验纳入排除对照", "外验纳入与排除对象基线对照",
           "外验纳入与排除对象基线及 SMD；人口学 SMD 通常较小，评分与血压仍可能有中等差异。")
  .add_tab("^Table S3\\.", "发现集选类拟合指标", "发现集 JLCM 选类拟合指标", .ann_s3)
  .add_tab("^Table S4\\.", "发现集后验归属概率", "发现集平均后验归属概率",
           "各候选 ng 下已分配个体的平均后验概率；主分析 ng 各类后验应接近 1，提示归属清晰。")
  .add_tab("^Table S5\\.", "外验选类拟合指标", "外验侧类别结构指标",
           "发现集参数迁移后的 Entropy 与各类占比，用于核对外验类别结构是否与发现集同型。")
  .add_tab("^Table S6\\.", "外验后验归属概率", "外验平均后验归属概率",
           "外验 predictClass 后验（非独立重拟合 JLCM）；主分析 ng 各类平均后验见表。")
  .add_tab("^Table S7\\.", "发现集时依风险比", "发现集分段 Cox 时依 HR", .ann_s7)
  .add_tab("^Table S8\\.", "外验时依风险比", "外验分段 Cox 时依 HR", .ann_s8)
  .add_tab("^Table S9\\.", "发现集暴露负担关联", "发现集暴露指标与死亡", .ann_s9)
  .add_tab("^Table S10\\.", "外验暴露负担关联", "外验暴露指标与死亡", .ann_s10)
  .add_tab("^Table S11\\.", "轨迹类别与28天死亡", "轨迹类与 28 天死亡（因特异 Cox；无 Fine-Gray）", .ann_s11)
  .concl <- list(
    sprintf(
      "在 MIMIC-IV 发现集与 eICU 外验中，%s 纵向轨迹主分析锁定 %d 类（选类见 BIC/Entropy 补充表）。",
      ix_disp, ng_i
    ),
    "相对参照类，高风险轨迹类在分段 Cox 与因特异 Cox（无 Fine-Gray）中对应更高的 28 天死亡风险；外验方向应与发现集一致（见时依 HR 与 S11）。",
    "连续暴露及高阈值/高暴露比例与死亡风险相关；低暴露累积负担若为 NE 已在表中标明。完整随访敏感性用于核对轨迹与 PAMM 方向。",
    "结果为观察性关联，未作因果推断；双库基线与共病负担不同，外推需谨慎。"
  )
  chapters <- list(
    list(
      title = "研究背景与方法摘要",
      intro = list(
        sprintf(
          "本研究在 %s ICU 人群中，用 MIMIC-IV 作发现集、eICU 作外验，评估 %s 纵向轨迹类别与入院锚定 28 天死亡（含出院后）的关联。",
          if (ix %in% c("Sodium", "eGFR")) "急性心衰（AHF）" else "COPD",
          ix_disp
        ),
        sprintf(
          "轨迹用 JLCM，主分析锁定 %d 类；类别—死亡用分段 Cox、landmark 动态预测与 PAMM。双库共用调整集见 Methods。暴露成分不进调整模型。非人工智能预测模型。",
          ng_i
        ),
        "计算公式为："
      ),
      formula = as.list(formula_lines)
    ),
    list(title = "主要结果", sections = body),
    list(title = "主要结论", intro = .concl)
  )
  if (length(supp)) chapters[[length(chapters) + 1L]] <- list(title = "补充分析", sections = supp)
  content <- list(
    exclude_figures = list(),
    abbreviations = {
      .is_ahf_ix <- ix %in% c("Sodium", "eGFR", "Sodium_eGFR") ||
        grepl("Sodium|eGFR|AHF", ix, ignore.case = TRUE)
      .abbr <- list(
        list(缩写词 = "JLCM", 对应英文 = "Joint Latent Class Mixed model", 对应中文 = "联合潜类别混合模型", 单位 = ""),
        list(缩写词 = "PAMM", 对应英文 = "Piece-wise exponential Additive Mixed Model", 对应中文 = "分段指数可加混合模型", 单位 = ""),
        list(缩写词 = "HR", 对应英文 = "Hazard Ratio", 对应中文 = "风险比", 单位 = ""),
        list(缩写词 = "sHR", 对应英文 = "subdistribution Hazard Ratio", 对应中文 = "亚分布风险比", 单位 = ""),
        list(缩写词 = "CI", 对应英文 = "Confidence Interval", 对应中文 = "置信区间", 单位 = ""),
        list(缩写词 = "BIC", 对应英文 = "Bayesian Information Criterion", 对应中文 = "贝叶斯信息准则", 单位 = ""),
        list(缩写词 = "AUC", 对应英文 = "Area Under the Curve", 对应中文 = "曲线下面积", 单位 = ""),
        list(缩写词 = "SMD", 对应英文 = "Standardized Mean Difference", 对应中文 = "标准化均数差", 单位 = ""),
        list(缩写词 = "MIMIC", 对应英文 = "Medical Information Mart for Intensive Care", 对应中文 = "重症监护医学信息集市", 单位 = ""),
        list(缩写词 = "eICU", 对应英文 = "eICU Collaborative Research Database", 对应中文 = "eICU 协作研究数据库", 单位 = ""),
        list(缩写词 = "CHARLSON", 对应英文 = "Charlson Comorbidity Index", 对应中文 = "Charlson 共病指数", 单位 = "分"),
        list(缩写词 = "NE", 对应英文 = "Not Estimable", 对应中文 = "不可估计", 单位 = "")
      )
      if (isTRUE(.is_ahf_ix)) {
        .abbr <- c(
          list(list(缩写词 = "AHF", 对应英文 = "Acute Heart Failure", 对应中文 = "急性心力衰竭", 单位 = "")),
          .abbr,
          list(
            list(缩写词 = "APSIII", 对应英文 = "Acute Physiology Score III", 对应中文 = "急性生理评分 III", 单位 = "分"),
            list(缩写词 = "eGFR", 对应英文 = "estimated Glomerular Filtration Rate", 对应中文 = "估算肾小球滤过率", 单位 = "mL/min/1.73 m^2")
          )
        )
      } else {
        .abbr <- c(
          list(list(缩写词 = "WPR", 对应英文 = "White blood cell to Platelet Ratio", 对应中文 = "白细胞/血小板比值", 单位 = "")),
          .abbr,
          list(
            list(缩写词 = "COPD", 对应英文 = "Chronic Obstructive Pulmonary Disease", 对应中文 = "慢性阻塞性肺疾病", 单位 = ""),
            list(缩写词 = "RDW", 对应英文 = "Red Cell Distribution Width", 对应中文 = "红细胞分布宽度", 单位 = "%")
          )
        )
      }
      .abbr
    },
    chapters = chapters
  )
  } # end if (!.has_rich)
  cj <- file.path(sr, "content.json")
  jsonlite::write_json(content, cj, auto_unbox = TRUE, pretty = TRUE)

  root_eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
  eng <- file.path(root_eng, ".cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py")
  launcher <- file.path(root_eng, "python", "ckm_midterm_build.py")
  if (!file.exists(eng)) {
    warning("midterm engine missing: ", eng)
    return(invisible(list(info = info, content = cj, pdf = NA_character_)))
  }
  ix_fn <- gsub("[[:space:]]+", "-", ix_disp)
  .client_fn <- gsub("[[:space:]/\\\\:]+", "", client)
  # 缺省 = 「客户老师中期分析结果.pdf」(NB004 照录纪律)；AHF 双指标保留「客户_暴露」核对路径
  out_pdf <- if (
    exists("trajectory_ahf_dual_is_delivery", mode = "function") &&
      isTRUE(trajectory_ahf_dual_is_delivery(sr))
  ) {
    file.path(sr, sprintf("%s_%s_中期分析结果.pdf", .client_fn, gsub("[[:space:]]+", "_", ix_disp)))
  } else if (nzchar(.client_fn)) {
    .lab <- if (grepl("老师$", .client_fn)) .client_fn else paste0(.client_fn, "老师")
    file.path(sr, sprintf("%s中期分析结果.pdf", .lab))
  } else {
    file.path(
      sr,
      sprintf("%s_%s_中期分析结果.pdf", ix_fn, gsub("[[:space:]]+", "", outcome_lab))
    )
  }
  .old_mid <- list.files(sr, pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE, ignore.case = TRUE)
  if (length(.old_mid)) unlink(.old_mid, force = TRUE)
  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  .run_mid <- function(mode) {
    .old <- Sys.getenv(c(
      "CKM_MIDTERM_ENGINE", "CKM_MIDTERM_PROJECT",
      "CKM_MIDTERM_CONTENT", "CKM_MIDTERM_OUT"
    ), unset = NA_character_)
    on.exit({
      for (nm in names(.old)) {
        if (is.na(.old[[nm]])) Sys.unsetenv(nm) else do.call(Sys.setenv, setNames(list(.old[[nm]]), nm))
      }
    }, add = TRUE)
    Sys.setenv(
      CKM_MIDTERM_ENGINE = eng,
      CKM_MIDTERM_PROJECT = sr,
      CKM_MIDTERM_CONTENT = cj,
      CKM_MIDTERM_OUT = out_pdf
    )
    if (file.exists(launcher)) {
      system2(py, c(launcher, mode), stdout = TRUE, stderr = TRUE)
    } else {
      system2(py, c(eng, paste0("--", mode), "--project", sr, "--content", cj, "--out", out_pdf),
              stdout = TRUE, stderr = TRUE)
    }
  }
  try(.run_mid("inspect"), silent = TRUE)
  st <- .run_mid("build")
  ok <- file.exists(out_pdf)
  if (!ok) {
    warning("midterm build failed: ", paste(utils::tail(st, 40), collapse = "\n"))
  } else {
    message("midterm PDF → ", out_pdf)
    # 封面硬检：no_date 时禁止「分析日期」；禁止退化「与的」
    .pdftotext <- Sys.which("pdftotext")
    if (nzchar(.pdftotext)) {
      .cover <- tryCatch(
        paste(system2(.pdftotext, c("-f", "1", "-l", "1", "-layout", out_pdf, "-"),
                      stdout = TRUE, stderr = FALSE), collapse = "\n"),
        error = function(e) ""
      )
      if (grepl("与的", .cover, fixed = TRUE)) {
        warning("midterm cover looks degraded (与的); check 项目信息-中期.md")
      }
      if (isTRUE(no_date) && grepl("分析日期", .cover, fixed = TRUE)) {
        warning("midterm cover still shows 分析日期 despite no_date=TRUE")
      }
    }
  }
  invisible(list(info = info, content = cj, pdf = if (ok) out_pdf else NA_character_, log = st))
}

#' 一键交付收口（scrub → Methods/software → 可选中期 → prune）
trajectory_fcimb_finalize_summary_delivery <- function(
    summary_root,
    index_lab = "WPR",
    ng = 4L,
    covars = NULL,
    client = "天涯",
    no_date = TRUE,
    write_midterm = TRUE,
    formula_line = NULL,
    root = NULL,
    single_db = NULL,
    disease_lab = NULL) {
  sr <- as.character(summary_root %||% "")[1L]
  stopifnot(dir.exists(sr))
  eng <- as.character(root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""))[1L]
  if (!nzchar(eng) || !dir.exists(file.path(eng, "R"))) {
    eng <- "/mnt/e/01block/01Block-new-Final"
  }
  Sys.setenv(MEDICAL_BLOCKS_ROOT = eng)
  .ix0 <- as.character(index_lab %||% "WPR")[1L]
  .fig_pdfs <- list.files(file.path(sr, "Figures/pdf"), pattern = "\\.pdf$", full.names = FALSE)
  if (is.null(single_db)) {
    # 单库连续编号：主文 Figure 4 = PAMM（双库则为外验 dynpred，PAMM 占 Fig5）
    single_db <- any(grepl("^Figure 4\\. PAMM", .fig_pdfs))
  }
  .single <- isTRUE(single_db)
  if (is.null(covars) || !length(covars)) {
    if (.ix0 %in% c("Sodium", "eGFR")) {
      covars <- c("APSIII", "CHARLSON", "Weight", "HR")
    } else if (.single) {
      # 尝试读指标根 Model2；勿回退 COPD 双库 CHARLSON 锁集
      .ix_root <- dirname(sr)
      .m2_cands <- c(
        file.path(.ix_root, "mimic/Tables/Summary", sprintf("FinalCovariates_Model2_%s_mimic.txt", .ix0)),
        file.path(.ix_root, "mimic/step13_multicollinearity_final/Tables/Summary",
                  sprintf("FinalCovariates_Model2_%s_mimic.txt", .ix0))
      )
      .m2_hit <- .m2_cands[file.exists(.m2_cands)][1L]
      if (!is.na(.m2_hit) && nzchar(.m2_hit)) {
        .lines <- trimws(readLines(.m2_hit, warn = FALSE))
        .lines <- .lines[nzchar(.lines) & !grepl("^#", .lines)]
        # 禁止 [,;\s]：TRE 下 [\s] 会把字母 s 当分隔符（Marital_Status→Statu；cirrhosis→cirrho,i）
        covars <- unique(unlist(strsplit(paste(.lines, collapse = ","), "[,;[:space:]]+")))
        covars <- covars[nzchar(covars)]
      } else {
        covars <- character(0)
      }
    } else {
      covars <- c("CHARLSON", "Age", "RDW", "NeutrophilCount")
    }
  }
  for (f in c(
    "R/utils.R", "R/pub_delivery_prune.R", "R/pub_figure_export.R",
    "R/pub_xlsx_surgical.R", "R/pub_xlsx_force_times.R"
  )) {
    p <- file.path(eng, f)
    if (file.exists(p)) try(source(p, local = FALSE), silent = TRUE)
  }

  # 1) 图四目录
  fig <- file.path(sr, "Figures")
  if (dir.exists(fig) && exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(
      pub_figure_ensure_formats(
        fig,
        config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE))
      ),
      error = function(e) warning("ensure_formats: ", conditionMessage(e))
    )
  }

  # 2) 展示 scrub（禁下划线 + Times + 小数位口径）
  scrub <- list()
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    scrub <- tryCatch(
      pub_delivery_scrub_display(sr, root = eng),
      error = function(e) list(error = conditionMessage(e))
    )
  }

  if (is.null(disease_lab) || !nzchar(as.character(disease_lab %||% "")[1L])) {
    if (grepl("41_AP|/AP/|acute.?pancreat", sr, ignore.case = TRUE))
      disease_lab <- "acute pancreatitis (AP)"
  }
  # 3) Methods + software（含文献对齐小数位声明；单库连续编号）
  meth <- trajectory_fcimb_write_methods_software(
    sr, index_lab = index_lab, ng = ng, covars = covars, formula_line = formula_line,
    disease_lab = disease_lab, single_db = .single
  )

  # 4) 同步 Data/ + 项目信息.md（全项目白名单；用户 2026-12）
  assets <- list()
  if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
    # summary_all / summary_results → 课题根
    .proj <- dirname(sr)
    if (basename(.proj) %in% c("by_index", "by_unit")) .proj <- dirname(.proj)
    if (grepl("【success】|【failed】", basename(.proj))) .proj <- dirname(dirname(.proj))
    assets <- tryCatch(
      pub_delivery_ensure_project_assets(sr, project_root = .proj),
      error = function(e) list(error = conditionMessage(e))
    )
  }

  # 5) 中期
  mid <- NULL
  if (isTRUE(write_midterm)) {
    mid <- tryCatch(
      trajectory_fcimb_write_midterm_report(
        sr, index_lab = index_lab, client = client, no_date = no_date, ng = ng,
        database = if (.single) "MIMIC-IV" else "MIMIC-IV、eICU"
      ),
      error = function(e) {
        warning("midterm: ", conditionMessage(e))
        list(error = conditionMessage(e))
      }
    )
  }

  # 6) 白名单 prune（中期后再剪一次；保留 Figures/Tables/Methods/中期/Data/项目信息）
  pruned <- NULL
  if (exists("pub_prune_delivery_root", mode = "function")) {
    pruned <- tryCatch(
      pub_prune_delivery_root(sr),
      error = function(e) list(error = conditionMessage(e))
    )
  }

  invisible(list(
    summary_root = normalizePath(sr, winslash = "/", mustWork = FALSE),
    scrub = scrub,
    methods = meth,
    assets = assets,
    midterm = mid,
    pruned = pruned
  ))
}
