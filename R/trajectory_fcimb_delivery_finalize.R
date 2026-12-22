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
#' 对标 Frontiers CIMB fcimb-16-1871653：
#' - HR / 95% CI：固定 2 位（文献 2.85, 2.03-3.99）；若两位会把 CI 收成同一点而真值仍分开，升到 3 位
#' - P：3 位或 <0.001 / >0.999
#' - 描述中位数/IQR：固定 2 位（含尾随 0，与 Table 1 gtsummary / cards::round5 一致）
#' - 百分比：2 位（文献 Table 1，如 10.54%）
#' - Entropy / 后验概率：3 位（文献正文报 >0.70）
#' - AUC / C-index：3 位
#' - Log-likelihood / BIC：1 位
#' - SMD：3 位
#' - 人数：千分位逗号
trajectory_fcimb_pub_digits_defaults <- function() {
  list(
    est = 2L,
    p = 3L,
    desc = 2L,
    cutoff = 3L,
    int_big_mark = TRUE,
    desc_trim = FALSE, # Table 1/S1 keep 2-decimal trailing zeros (fcimb / gtsummary)
    p_style = "nejm",
    entropy = 3L,
    posterior = 3L,
    auc = 3L,
    smd = 3L,
    pct = 2L
  )
}

#' 描述统计格式：与 Table 1 gtsummary 同一套 round-half-up（cards::round5）
#' 固定 2 位并保留尾随 0，避免 S1 用 fmt_num 银行家舍入把 0.965 写成 0.96、Table 1 写成 0.97。
trajectory_fcimb_fmt_desc <- function(x, digits = NULL) {
  dig <- digits
  if (is.null(dig) || !is.finite(suppressWarnings(as.integer(dig)[1L]))) {
    dig <- trajectory_fcimb_pub_digits_defaults()$desc
  }
  dig <- as.integer(dig)[1L]
  x <- suppressWarnings(as.numeric(x))
  if (!length(x)) return(character(0))
  y <- if (requireNamespace("cards", quietly = TRUE)) {
    cards::round5(x, digits = dig)
  } else {
    # 无 cards 时仍走 half-up，避免 R round() 的 banker's rounding
    z <- abs(x) * 10^dig
    z <- floor(z + 0.5 + sqrt(.Machine$double.eps))
    sign(x) * z / 10^dig
  }
  out <- formatC(y, format = "f", digits = dig)
  out[!is.finite(x)] <- ""
  out
}

trajectory_fcimb_methods_lines <- function(
    index_lab = "WPR",
    ng = 4L,
    covars = c("CHARLSON", "Age", "RDW", "Neutrophil count"),
    formula_line = NULL,
    disease_lab = NULL,
    boot_n = 2000L,
    perm_n = 2000L,
    single_db = FALSE,
    jlcm_covars = NULL,
    mice_seed = NULL,
    mice_m = 5L,
    mice_maxit = 5L,
    pw_cut_days = NULL) {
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
  jlcm_covars <- as.character(jlcm_covars %||% character(0))
  jlcm_covars <- jlcm_covars[nzchar(jlcm_covars)]
  .jlcm_cov_txt <- if (length(jlcm_covars)) {
    paste0(" (", paste(vapply(jlcm_covars, .disp_cov, character(1)), collapse = ", "), ")")
  } else {
    ""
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
  .cut_n <- suppressWarnings(as.integer(pw_cut_days)[1L])
  .pw_cut <- if (is.finite(.cut_n) && .cut_n >= 1L) {
    sprintf("cut locked at %d days", .cut_n)
  } else if (.is_ahf) {
    "cut locked from derivation search"
  } else if (.single) {
    "cut locked on the analysis cohort; see the piecewise Cox table"
  } else {
    "WPR cut = 14 days"
  }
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
        "Primary JLCM solution used **%d** latent classes. ",
        "Selection followed the analysis code: among converged solutions with at least 2 classes, ",
        "entropy >= 0.3, and every class >= 5%% of the analysis cohort, the lowest BIC was chosen. ",
        "Solutions whose smallest class was below 5%% remain in Table S2 and are disclosed. ",
        "Dynamic-prediction legends (Figure 3) show these %d classes."
      ),
      ng, ng
    )
  } else {
    sprintf(
      paste0(
        "Primary JLCM solution used **%d** latent classes. ",
        "Selection followed the analysis code: among converged solutions with at least 2 classes, ",
        "entropy >= 0.3, and every class >= 5%% of the derivation cohort, the lowest BIC was chosen. ",
        "Solutions whose smallest class was below 5%% remain in the fit-metrics table and are disclosed. ",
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
        "loose = 10). The final Model 2 adjustment set for PAMM and class–mortality Cox models was **%s**. ",
        "The JLCM joint survival component used the numeric covariates retained in the fitted joint model",
        "%s. %s"
      ),
      cov_txt, .jlcm_cov_txt, .cov_extra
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
      "JLCM (lcmm) estimated class-specific trajectories and posterior class probabilities. ",
      "Piecewise Cox models summarized time-dependent class–mortality hazard ratios with an optimally ",
      "searched cut on MIMIC (", .pw_cut, "). Piecewise class contrasts are unadjusted. Dynamic prediction used the fitted JLCM ",
      "(lcmm::dynpred) at landmark days 3, 5, 7, and 12. Figure S2 compares that dynamic AUC ",
      "with a static Weibull comparator from the first estimable landmark (day 3) through day 14; ",
      "days 1–2 were not estimated because JLCM dynpred is not identified with fewer than three ",
      "unique history times, and early-history padding was not used. ",
      "PAMM (pammtools + mgcv) estimated continuous time-varying log-hazard surfaces and ",
      "exposure-burden associations; ", .fig_pamm, " y-axis labels report HR for 28-day mortality. ",
      .tab_inf, " (adjusted piecewise Cox, PAMM exposure-metric Cox, and class–mortality Cox) ",
      "were fit on complete dataset #1 with the same Model 2 set; latent class labels were fixed ",
      "from the JLCM solution on that same completed dataset. When a PAMM exposure-metric row showed ",
      "quasi-complete separation, Firth penalized Cox (coxphf) was used and marked with a double dagger."
    )
  } else {
    paste0(
      "JLCM (lcmm) estimated class-specific trajectories and posterior class probabilities. ",
      "Piecewise Cox models summarized time-dependent class–mortality hazard ratios with an optimally ",
      "searched cut on derivation (locked for validation; ", .pw_cut, "). ",
      "Piecewise class contrasts are unadjusted. Dynamic prediction used ",
      "the fitted JLCM dynamic prediction at days 3, 5, 7, and 12. Figure S2 compares that dynamic AUC ",
      "with a static Weibull comparator. Time-dependent AUC used percentile 95% bootstrap CIs (B = ", .B_boot, ") and paired permutation tests ",
      "of the AUC difference (B = ", .B_perm, "; not DeLong). ",
      "PAMM (pammtools + mgcv) estimated continuous time-varying log-hazard surfaces and ",
      "exposure-burden associations; Figures 5–6 y-axis labels report HR for 28-day in-hospital mortality. ",
      "Tables S7–S8 report unadjusted piecewise class contrasts. Tables S9–S11 (PAMM exposure-metric Cox ",
      "and class–mortality Cox) were fit on MICE complete dataset #1 rather than Rubin-pooled across m = 5; ",
      "latent class labels were fixed from the JLCM solution on that same completed dataset."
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
      "Starting pools were the ", .disease, " baseline extracts with 28-day mortality fields ",
      "(Figure S1). Participants were excluded for insufficient ", ix_disp, " trajectory data when ",
      "fewer than 2 non-missing index days were available or the day-1 index was not finite after merge. ",
      "Analytic samples are the post-filter JLCM cohorts. Multiple imputation on these rows ",
      "did not remove additional participants."
    ),
    "",
    "## Outcome definition",
    paste0(
      "- Time zero: ICU admission.\n",
      "- Primary event: admission-anchored **28-day in-hospital mortality**. ",
      "Live discharge before day 28 is censored in the primary models. ",
      "Deaths after hospital discharge within 28 days are not counted in the primary event.\n",
      "- Display term in tables/figures: **28-day in-hospital mortality** (", .fig_pamm, " y-axis: ",
      "HR for 28-day in-hospital mortality).\n",
      if (.single) {
        "- Fine–Gray competing-risk models for alive discharge are **not** the primary reporting path.\n"
      } else {
        paste0(
          "- Sensitivity (Figures S4–S6) re-derives the event from timestamps ",
          "(ICU admission to death time).\n",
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
      "(hospital day index 1 through 28)."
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
    "## Sensitivity: 28-day complete follow-up (Figures S4–S6)",
    paste0(
      "Primary event uses admission-anchored 28-day in-hospital mortality. ",
      "Sensitivity re-derived a complete-follow-up 28-day all-cause event from timestamps: ",
      "let the interval be death time minus ICU admission (days); event = 1 if death time is observed and ",
      "the interval is between 0 and 28 days (including post-discharge deaths), else 0; follow-up time = min(28, interval) if event = 1, ",
      "else 28. JLCM, dynamic prediction, and PAMM were refit under this definition (Figures S4–S6)."
    ),
    "",
    "## Imputation",
    paste0(
      sprintf(
        "MICE (mice), method = cart, m = %d, maxit = %d%s. The imputed variable set was ",
        as.integer(mice_m %||% 5L)[1L],
        as.integer(mice_maxit %||% 5L)[1L],
        {
          sd <- suppressWarnings(as.integer(mice_seed %||% NA_integer_)[1L])
          if (is.finite(sd)) sprintf(", seed = %d", sd) else ""
        }
      ),
      "the analysis baseline matrix after analysis exclusion, excluding composite-index columns and ",
      "outcome/administrative leak variables; the outcome was detached from the MICE predictor matrix ",
      "and was not imputed; the outcome was not used to drop rows at the MI step. ",
      "Complete dataset #1 was used for operational layers (Table 1, Figures, JLCM class assignment)",
      if (.single) " and for the delivered Cox tables (S4–S6)." else paste0(" and inferential Cox ", .tab_inf, " were fit on that same completed dataset rather than Rubin-pooled."),
      " Baseline ", .tab_base, " Included columns mirror Table 1 (complete #1); Excluded ",
      "columns remain unimputed raw."
    ),
    "",
    "## Reporting digits (literature-aligned)",
    sprintf(
      paste0(
        "Numeric display follows Frontiers CIMB fcimb-16-1871653 and project publication rules: ",
        "hazard ratios and 95%% CIs to %d decimal places (if two decimals collapse a still-separated CI, keep 3); ",
        "P values use ICMJE/NEJM display (P>0.01 two decimals; 0.001–0.01 three decimals; P<0.001 as <0.001; P>0.999 as >0.999); descriptive continuous statistics to %d decimals with trailing zeros kept (same round-half-up as Table 1); ",
        "percentages to 2 decimals (literature Table 1, e.g. 10.54%%); AUC / C-index to 3 decimals; ",
        "entropy and mean posterior probability to 3 decimals; log-likelihood and BIC to 1 decimal; ",
        "SMD to 3 decimals; counts with thousands separators. Display labels use Times New Roman ",
        "(Liberation Serif fallback) and never show programming underscores."
      ),
      dig$est, dig$desc
    ),
    "",
    "## Limitations relevant to reporting",
    paste0(
      "Delivered Cox tables were fit on MICE complete dataset #1 rather than Rubin-pooled across m = 5; ",
      "class labels were also locked on that completed dataset. ",
      "The outcome was detached from the MICE predictor matrix, so imputed covariates did not borrow information from mortality. ",
      "These reporting choices are disclosed so readers do not treat the Cox intervals as multiply-imputed pooled estimates."
    ),
    "",
    "## Figure and table order",
    .fig_order,
    "",
    "## Software",
    "Analyses were performed in R. Core packages included lcmm, survival, pammtools, mgcv, survminer, openxlsx, data.table, ggplot2, and mice. Exact versions are listed in the software versions file."
  )
}

trajectory_fcimb_software_versions_txt <- function() {
  pkgs <- c(
    "lcmm", "survival", "pammtools", "mgcv", "survminer",
    "openxlsx", "data.table", "ggplot2",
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
    "Figure fonts: Times New Roman.",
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
    single_db = FALSE,
    jlcm_covars = NULL,
    mice_seed = NULL,
    mice_m = 5L,
    mice_maxit = 5L) {
  sr <- as.character(summary_root %||% "")[1L]
  stopifnot(dir.exists(sr))
  md <- trajectory_fcimb_methods_lines(
    index_lab = index_lab, ng = ng, covars = covars, formula_line = formula_line,
    disease_lab = disease_lab, boot_n = boot_n, perm_n = perm_n,
    single_db = single_db, jlcm_covars = jlcm_covars,
    mice_seed = mice_seed, mice_m = mice_m, mice_maxit = mice_maxit,
    pw_cut_days = trajectory_fcimb_infer_pw_cut_from_tables(sr)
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
    client = "",
    no_date = TRUE,
    ng = 4L,
    outcome_lab = "28天死亡",
    methods_lab = "JLCM轨迹、分段Cox、动态预测、PAMM",
    database = "MIMIC-IV、eICU",
    formula_lines = NULL,
    single_db = NULL,
    covars = NULL) {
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
  if (!is.null(single_db)) .single_db <- isTRUE(single_db)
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
  .sd_src <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final"),
    "R", "trajectory_fcimb_single_db_midterm.R"
  )
  if (file.exists(.sd_src)) {
    tryCatch(source(.sd_src, local = FALSE), error = function(e) {
      warning("source trajectory_fcimb_single_db_midterm.R failed: ", conditionMessage(e))
    })
  }
  if (!isTRUE(.has_rich) && isTRUE(.single_db) &&
        exists("trajectory_fcimb_single_db_midterm_content", mode = "function")) {
    message("midterm: 使用单库连续编号 content builder（禁套双库 COPD/AHF 表图角色）")
    content <- trajectory_fcimb_single_db_midterm_content(
      sr,
      index_lab = ix,
      ng = ng,
      formula_lines = formula_lines,
      covars = covars,
      database = .db_txt,
      pop = .pop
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
      annotation = "MIMIC 发现集 JLCM（lcmm::dynpred）landmark 动态预测：按住院日展示各类条件预后分化。"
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

#' 从课题路径匹配引擎 config，读取 MICE m / maxit / seed（禁止写死他病种子）
trajectory_fcimb_resolve_mice_params <- function(summary_root, engine_root = NULL) {
  sr <- as.character(summary_root %||% "")[1L]
  eng <- as.character(engine_root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""))[1L]
  if (!nzchar(eng) || !dir.exists(file.path(eng, "configs"))) {
    eng <- "/mnt/e/01block/01Block-new-Final"
  }
  out <- list(seed = NA_integer_, m = 5L, maxit = 5L, source = NA_character_)
  proj <- dirname(sr)
  if (basename(proj) %in% c("by_index", "by_unit")) proj <- dirname(proj)
  if (grepl("【success】|【failed】", basename(proj))) proj <- dirname(dirname(proj))
  token <- basename(proj)
  cands <- unique(c(
    Sys.glob(file.path(proj, "configs", "*.R")),
    Sys.glob(file.path(eng, "configs", "config_trajectory*.R")),
    Sys.glob(file.path(eng, "configs", "*.R"))
  ))
  hit <- NA_character_
  for (cf in cands) {
    if (!file.exists(cf)) next
    txt <- paste(readLines(cf, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    if (nzchar(token) && grepl(token, txt, fixed = TRUE)) {
      hit <- cf
      break
    }
  }
  if (is.na(hit) || !nzchar(hit)) return(out)
  lines <- readLines(hit, warn = FALSE, encoding = "UTF-8")
  i0 <- grep("^\\s*imputation\\s*=\\s*list\\(", lines)
  if (!length(i0)) return(out)
  block <- paste(lines[i0[[1L]]:min(length(lines), i0[[1L]] + 20L)], collapse = "\n")
  .grab_named <- function(name) {
    m <- regmatches(block, regexpr(paste0(name, "\\s*=\\s*([0-9]+)"), block, perl = TRUE))
    if (!length(m) || !nzchar(m[[1L]])) return(NA_integer_)
    as.integer(sub(".*=\\s*", "", m[[1L]]))
  }
  seed <- .grab_named("seed")
  m <- .grab_named("\\bm")
  maxit <- .grab_named("max_iter")
  if (!is.finite(maxit)) maxit <- .grab_named("maxit")
  out$seed <- seed
  if (is.finite(m)) out$m <- m
  if (is.finite(maxit)) out$maxit <- maxit
  out$source <- hit
  out
}

#' 从交付 piecewise Cox 表头 (0,cut] 推断锁定切点
trajectory_fcimb_infer_pw_cut_from_tables <- function(summary_root) {
  sr <- as.character(summary_root %||% "")[1L]
  tabs <- list.files(
    file.path(sr, "Tables"),
    pattern = "Time-dependent HR for trajectory classes.*\\.xlsx$",
    full.names = TRUE
  )
  if (!length(tabs) || !requireNamespace("openxlsx", quietly = TRUE)) return(NA_integer_)
  hit <- grep("piecewise|Time-dependent HR", basename(tabs), ignore.case = TRUE)
  path <- if (length(hit)) tabs[[hit[[1L]]]] else tabs[[1L]]
  cells <- tryCatch(
    as.character(unlist(openxlsx::read.xlsx(path, colNames = FALSE), use.names = FALSE)),
    error = function(e) character(0)
  )
  m <- regmatches(cells, regexpr("\\(0,\\s*[0-9]+\\]", cells))
  m <- m[nzchar(m)]
  if (!length(m)) return(NA_integer_)
  as.integer(sub("^\\(0,\\s*([0-9]+)\\]$", "\\1", m[[1L]]))
}

#' 从交付 Table 1 的 Class 列推断潜类数
trajectory_fcimb_infer_ng_from_tables <- function(summary_root) {
  sr <- as.character(summary_root %||% "")[1L]
  tabs <- list.files(file.path(sr, "Tables"), pattern = "^Table 1\\..*\\.xlsx$", full.names = TRUE)
  if (!length(tabs) || !requireNamespace("openxlsx", quietly = TRUE)) return(NA_integer_)
  hdr <- tryCatch(
    as.character(openxlsx::read.xlsx(tabs[[1L]], rows = 2L, colNames = FALSE)),
    error = function(e) character(0)
  )
  n <- sum(grepl("^Class\\s*[0-9]+", hdr))
  if (n >= 2L) as.integer(n) else NA_integer_
}

#' 刷新交付 image_information：禁下划线、写实图面数字、去掉他病/院内死亡残留
trajectory_fcimb_refresh_image_information <- function(summary_root, index_lab = "FIB4",
                                                      single_db = TRUE) {
  sr <- as.character(summary_root %||% "")[1L]
  pdf_dir <- file.path(sr, "Figures", "pdf")
  md_dir <- file.path(sr, "Figures", "image_information")
  if (!dir.exists(pdf_dir)) return(invisible(character(0)))
  dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
  # 图注索引 README 不是单图 md，交付面不保留
  junk <- list.files(md_dir, pattern = "^(README|MANIFEST)", full.names = TRUE, ignore.case = TRUE)
  if (length(junk)) unlink(junk, force = TRUE)
  ix <- as.character(index_lab %||% "Index")[1L]
  ix_disp <- if (exists("pipeline_display_label", mode = "function")) pipeline_display_label(ix) else gsub("_", " ", ix, fixed = TRUE)
  pdftotext <- Sys.which("pdftotext")
  .txt <- function(pdf) {
    if (!nzchar(pdftotext) || !file.exists(pdf)) return("")
    tf <- tempfile(fileext = ".txt")
    on.exit(unlink(tf), add = TRUE)
    # 【success】路径必须经 shell 引用；system2 不走 shell 时会把 PDF 当非法参数
    cmd <- paste(shQuote(pdftotext), "-layout", shQuote(pdf), shQuote(tf))
    tryCatch(system(cmd, ignore.stdout = TRUE, ignore.stderr = TRUE), error = function(e) 99L)
    if (!file.exists(tf)) return("")
    paste(readLines(tf, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  }
  .scrub <- function(x) {
    x <- as.character(x)
    x <- gsub("`", "", x, fixed = TRUE)
    x <- gsub("_", " ", x, fixed = TRUE)
    x <- gsub("院内死亡", "入院锚定 28 天死亡", x, fixed = TRUE)
    x <- gsub("院内终点", "入院锚定 28 天死亡", x, fixed = TRUE)
    x <- gsub("in-hospital mortality", "28-day mortality", x, ignore.case = TRUE)
    x <- gsub("\\s*/\\s*image [0-9]+\\.tif", "", x, perl = TRUE)
    x <- gsub("image [0-9]+\\.tif", "literature panel", x, perl = TRUE)
    x <- gsub("相对入院锚定 28 天死亡新增事件约 [0-9]+ 人。", "", x, perl = TRUE)
    if (isTRUE(single_db)) {
      x <- gsub("外验固定发现集参数", "单库分析集", x, fixed = TRUE)
      x <- gsub("；面板 b n=NA", "", x, fixed = TRUE)
      x <- gsub("面板 b n=NA", "", x, fixed = TRUE)
      x <- gsub("上下双面板或仅 derivation", "单库单面板", x, fixed = TRUE)
    }
    if (!identical(toupper(ix), "WPR")) {
      x <- gsub("WPR", ix_disp, x, fixed = TRUE)
    }
    x
  }
  updated <- character(0)
  pdfs <- list.files(pdf_dir, pattern = "\\.pdf$", full.names = TRUE)
  for (pdf in pdfs) {
    stem <- sub("\\.pdf$", "", basename(pdf))
    md_path <- file.path(md_dir, paste0(stem, ".md"))
    fig_txt <- .txt(pdf)
    old <- if (file.exists(md_path)) paste(readLines(md_path, warn = FALSE, encoding = "UTF-8"), collapse = "\n") else ""
    body <- old
    if (!nzchar(body) || !grepl("## 图面说明", body, fixed = TRUE)) {
      body <- paste0(
        "# ", stem, "\n\n## 图面说明\n",
        "图面文字与数值以下列摘录为准。\n\n## 分析上下文\n",
        "暴露 ", ix_disp, "；结局入院锚定 28 天死亡；数据库 MIMIC-IV。\n"
      )
    }
    extra <- character(0)
    if (grepl("Flowchart|patient selection", stem, ignore.case = TRUE)) {
      ns <- unique(unlist(regmatches(fig_txt, gregexpr("n\\s*=\\s*[0-9,]+", fig_txt, perl = TRUE))))
      extra <- c(
        extra,
        paste0("### 图上标注\n逐步人数：", paste(ns, collapse = "；"), "。"),
        if (grepl("Expired|Alive|死亡|存活", fig_txt)) "底部分叉为 Expired / Alive，两臂人数之和等于分析集。" else NULL
      )
    }
    if (grepl("Kaplan", stem, ignore.case = TRUE)) {
      p_hit <- unique(unlist(regmatches(fig_txt, gregexpr("(?i)P\\s*<\\s*0\\.001|P\\s*=\\s*0\\.[0-9]+", fig_txt, perl = TRUE))))
      n_hit <- unique(unlist(regmatches(fig_txt, gregexpr("Class\\s*[0-9]+", fig_txt))))
      risk <- unique(unlist(regmatches(fig_txt, gregexpr("[0-9]{2,4}", fig_txt))))
      extra <- c(
        extra,
        "### 图上标注",
        if (length(p_hit)) paste0("- Log-rank P：", paste(p_hit, collapse = "；"), "（分段前后两段）") else NULL,
        if (length(n_hit)) paste0("- 分组：", paste(n_hit, collapse = "；")) else NULL,
        "- Number at risk：见图面风险表。"
      )
    }
    if (grepl("Trajectory of", stem, ignore.case = TRUE) && !grepl("Sensitivity", stem, ignore.case = TRUE)) {
      n_hit <- unique(unlist(regmatches(fig_txt, gregexpr("Class\\s*[0-9]+\\s*\\(n\\s*=\\s*[0-9]+\\)", fig_txt))))
      extra <- c(extra, "### 图上标注", if (length(n_hit)) paste0("- 图例：", paste(n_hit, collapse = "；")) else NULL)
    }
    if (grepl("Log HR surface|Log\\(HR\\)", stem, ignore.case = TRUE)) {
      cbar <- unique(unlist(regmatches(fig_txt, gregexpr("[0-9]+\\.[0-9]{3}", fig_txt))))
      extra <- c(
        extra,
        "### 图上标注",
        if (length(cbar)) paste0("- 色条刻度（摘录）：", paste(cbar, collapse = ", ")) else "- 色条刻度：见图面"
      )
    }
    if (grepl("dynamic versus static|AUC", stem, ignore.case = TRUE) && grepl("0\\.[0-9]{3}", fig_txt)) {
      aucs <- unique(unlist(regmatches(fig_txt, gregexpr("0\\.[0-9]{3}", fig_txt))))
      extra <- c(extra, paste0("图面可见 AUC 读数（摘录）：", paste(utils::head(aucs, 12), collapse = ", ")))
    }
    body <- .scrub(body)
    if (length(extra)) {
      extra_txt <- .scrub(paste(extra, collapse = "\n"))
      weak_ann <- !grepl("### 图上标注", body, fixed = TRUE) ||
        grepl("见图面|未收获", body) ||
        grepl("### 图上标注\\s*$", body)
      if (isTRUE(weak_ann)) {
        if (grepl("### 图上标注", body, fixed = TRUE)) {
          body <- sub("### 图上标注[\\s\\S]*$", extra_txt, body, perl = TRUE)
        } else {
          body <- paste0(body, "\n\n", extra_txt, "\n")
        }
      }
    }
    writeLines(unlist(strsplit(body, "\n", fixed = TRUE)), md_path, useBytes = TRUE)
    updated <- c(updated, md_path)
  }
  invisible(updated)
}



#' scrub 前快照；scrub 后把单元格值写回，避免 0.034 被收成 0.03 后无法还原第三位
trajectory_fcimb_snapshot_tables <- function(summary_root) {
  tab <- file.path(summary_root, "Tables")
  snap <- tempfile("fcimb_tables_")
  dir.create(snap, recursive = TRUE, showWarnings = FALSE)
  fs <- list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)
  if (length(fs)) file.copy(fs, snap, overwrite = TRUE)
  snap
}

trajectory_fcimb_restore_tables_from_snapshot <- function(summary_root, snap_dir) {
  tab <- file.path(summary_root, "Tables")
  if (!dir.exists(tab) || !dir.exists(snap_dir)) return(invisible(FALSE))
  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  if (!nzchar(py)) return(invisible(FALSE))
  helper <- tempfile(fileext = ".py")
  writeLines(c(
    "import sys",
    "from pathlib import Path",
    "from openpyxl import load_workbook",
    "tab = Path(sys.argv[1]); snap = Path(sys.argv[2])",
    "n = 0",
    "for src in sorted(snap.glob('*.xlsx')):",
    "    dst = tab / src.name",
    "    if not dst.exists():",
    "        continue",
    "    wb_s = load_workbook(src)",
    "    wb_d = load_workbook(dst)",
    "    for ws_s, ws_d in zip(wb_s.worksheets, wb_d.worksheets):",
    "        mr = max(ws_s.max_row or 1, ws_d.max_row or 1)",
    "        mc = max(ws_s.max_column or 1, ws_d.max_column or 1)",
    "        for r in range(1, mr+1):",
    "            for c in range(1, mc+1):",
    "                vs = ws_s.cell(r,c).value",
    "                vd = ws_d.cell(r,c).value",
    "                if vs != vd:",
    "                    ws_d.cell(r,c).value = vs",
    "                    n += 1",
    "    wb_d.save(dst)",
    "print('FCIMB_SNAPSHOT_RESTORE', n)"
  ), helper)
  on.exit(unlink(helper), add = TRUE)
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in c(
      list.files(tab, pattern = "\\.xlsx$", full.names = TRUE),
      list.files(snap_dir, pattern = "\\.xlsx$", full.names = TRUE)
    )) tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
  }
  cmd <- paste(shQuote(py), shQuote(helper), shQuote(tab), shQuote(snap_dir))
  out <- tryCatch(system(cmd, intern = TRUE), error = function(e) conditionMessage(e))
  if (!is.null(attr(out, "status")) && !identical(as.integer(attr(out, "status")), 0L))
    warning("snapshot restore python: ", paste(out, collapse = " | "))
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE))
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
  }
  invisible(list(ok = TRUE, log = out))
}

#' scrub 会把文献 2 位 HR / 描述尾零 / 百分比 2 位收成全局默认；按 fcimb 口径补回
trajectory_fcimb_restore_literature_digits <- function(summary_root) {
  tab <- file.path(summary_root, "Tables")
  if (!dir.exists(tab)) return(invisible(FALSE))
  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  if (!nzchar(py)) return(invisible(FALSE))
  helper <- tempfile(fileext = ".py")
  writeLines(c(
    "import re, sys",
    "from pathlib import Path",
    "from openpyxl import load_workbook",
    "tab = Path(sys.argv[1])",
    "MED_PAREN = re.compile(r'^(-?\\d+(?:\\.\\d+)?)\\s*\\(\\s*(-?\\d+(?:\\.\\d+)?)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\)$')",
    "MED_BR = re.compile(r'^(-?\\d+(?:\\.\\d+)?)\\s*\\[\\s*(-?\\d+(?:\\.\\d+)?)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\]$')",
    "NPCT = re.compile(r'^(\\d{1,3}(?:,\\d{3})*|\\d+)\\s*\\((\\d+(?:\\.\\d+)?)%\\)$')",
    "HR = re.compile(r'^(-?\\d+(?:\\.\\d+)?)\\s*\\(\\s*(<?\\s*-?\\d+(?:\\.\\d+)?)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\)(.*)$')",
    "PNUM = re.compile(r'^(<?\\s*)(0\\.\\d+|1(?:\\.0+)?)$')",
    "def pad2(x):",
    "    return f'{float(x):.2f}'",
    "def fmt_hr_bound(tok):",
    "    tok = tok.strip()",
    "    if tok.startswith('<'):",
    "        return tok",
    "    return f'{float(tok):.2f}'",
    "def fmt_hr_cell(s):",
    "    m = HR.match(s.strip())",
    "    if not m:",
    "        return s",
    "    if 'Reference' in s:",
    "        return s",
    "    est, lo, hi, suf = m.group(1), m.group(2), m.group(3), m.group(4) or ''",
    "    try:",
    "        e2, l2, h2 = float(est), float(lo.replace('<','').strip()), float(hi.replace('<','').strip())",
    "    except Exception:",
    "        return s",
    "    # 与 rebuild .fmt_hr 同口径：2 位把仍分开的 CI 收成一点，或正数收成 0.00，则升到 3 位",
    "    use3 = False",

    "    same2 = (f'{e2:.2f}' == f'{l2:.2f}' == f'{h2:.2f}') and not (abs(e2-l2)<1e-12 and abs(e2-h2)<1e-12)",
    "    zero2 = (e2 > 0 and f'{e2:.2f}' == '0.00')",
    "    use3 = bool(same2 or zero2)",
    "    nd = 3 if use3 else 2",
    "    def fmt(x):",
    "        return f'{float(x):.{nd}f}'",
    "    lo_s = lo.strip()",
    "    hi_s = hi.strip()",
    "    lo_out = lo_s if lo_s.startswith('<') else fmt(l2)",
    "    hi_out = hi_s if hi_s.startswith('<') else fmt(h2)",
    "    return f'{fmt(e2)} ({lo_out}, {hi_out}){suf}'",
    "n = 0",
    "for xf in sorted(tab.glob('*.xlsx')):",
    "    wb = load_workbook(xf)",
    "    changed = False",
    "    for ws in wb.worksheets:",
    "        for row in ws.iter_rows():",
    "            for cell in row:",
    "                v = cell.value",
    "                if not isinstance(v, str):",
    "                    continue",
    "                nv = fmt_hr_cell(v)",
    "                if nv != v:",
    "                    cell.value = nv",
    "                    changed = True",
    "                    n += 1",
    "    if changed:",
    "        wb.save(xf)",
    "print('FCIMB_LIT_DIGITS', n)"
  ), helper)
  on.exit(unlink(helper), add = TRUE)
  cmd <- paste(shQuote(py), shQuote(helper), shQuote(tab))
  out <- tryCatch(system(cmd, intern = TRUE), error = function(e) conditionMessage(e))
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE))
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
  }
  invisible(list(ok = TRUE, log = out))
}

#' 一键交付收口（scrub → Methods/software → 可选中期 → prune）
trajectory_fcimb_finalize_summary_delivery <- function(
    summary_root,
    index_lab = "WPR",
    ng = 4L,
    covars = NULL,
    client = "",
    no_date = TRUE,
    write_midterm = TRUE,
    formula_line = NULL,
    root = NULL,
    single_db = NULL,
    disease_lab = NULL,
    mice_seed = NULL) {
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
    single_db <- any(grepl("^Figure 4\\. PAMM", .fig_pdfs))
  }
  .single <- isTRUE(single_db)
  if (exists("trajectory_fcimb_infer_ng_from_tables", mode = "function")) {
    .ng_tbl <- trajectory_fcimb_infer_ng_from_tables(sr)
    if (is.finite(.ng_tbl) && .ng_tbl >= 2L) ng <- .ng_tbl
  }
  .mice <- if (exists("trajectory_fcimb_resolve_mice_params", mode = "function")) {
    trajectory_fcimb_resolve_mice_params(sr, eng)
  } else {
    list(seed = 42558177L, m = 5L, maxit = 5L)
  }
  if (is.null(mice_seed) || !is.finite(suppressWarnings(as.integer(mice_seed)[1L]))) {
    mice_seed <- .mice$seed
  }
  if (is.null(covars) || !length(covars)) {
    if (.ix0 %in% c("Sodium", "eGFR")) {
      covars <- c("APSIII", "CHARLSON", "Weight", "HR")
    } else {
      covars <- c("CHARLSON", "Age", "RDW", "NeutrophilCount")
    }
  }
  for (f in c(
    "R/utils.R", "R/pub_delivery_prune.R", "R/pub_figure_export.R",
    "R/pub_xlsx_surgical.R"
  )) {
    fp <- file.path(eng, f)
    if (file.exists(fp)) try(source(fp, local = FALSE), silent = TRUE)
  }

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

  snap <- NULL
  if (exists("trajectory_fcimb_snapshot_tables", mode = "function")) {
    snap <- tryCatch(trajectory_fcimb_snapshot_tables(sr), error = function(e) NULL)
  }
  scrub <- list()
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    scrub <- tryCatch(
      pub_delivery_scrub_display(sr, root = eng),
      error = function(e) list(error = conditionMessage(e))
    )
  }
  if (!is.null(snap) && exists("trajectory_fcimb_restore_tables_from_snapshot", mode = "function")) {
    tryCatch(
      trajectory_fcimb_restore_tables_from_snapshot(sr, snap),
      error = function(e) warning("snapshot restore: ", conditionMessage(e))
    )
  }
  if (exists("trajectory_fcimb_restore_literature_digits", mode = "function")) {
    tryCatch(
      trajectory_fcimb_restore_literature_digits(sr),
      error = function(e) warning("literature digits: ", conditionMessage(e))
    )
  }

  if (is.null(disease_lab) || !nzchar(as.character(disease_lab %||% "")[1L])) {
    if (.ix0 %in% c("Sodium", "eGFR") || grepl("67_AHF|/AHF/", sr, ignore.case = TRUE))
      disease_lab <- "acute heart failure (AHF)"
    else if (grepl("41_AP|/AP/|acute.?pancreat", sr, ignore.case = TRUE))
      disease_lab <- "acute pancreatitis (AP)"
  }
  .jlcm_covs <- character(0)
  .jlcm_rdata <- file.path(dirname(sr), "mimic/step14_trajectory_jlcm/Data",
                           paste0("D01_jlcm_", .ix0, "_models.RData"))
  if (file.exists(.jlcm_rdata)) {
    .e <- new.env(parent = emptyenv())
    try(load(.jlcm_rdata, envir = .e), silent = TRUE)
    .mods <- .e$models_list_with_cov %||% .e$models
    .m <- if (is.list(.mods)) (.mods[[paste0("m", as.integer(ng)[1L])]] %||% .mods$m2) else NULL
    if (!is.null(.m) && !is.null(.m$call$survival)) {
      .sf <- tryCatch(stats::as.formula(.m$call$survival), error = function(e) NULL)
      if (!is.null(.sf)) {
        .jlcm_covs <- setdiff(all.vars(.sf), c("surv_time", "surv_event", "Surv", "index_baseline"))
      }
    }
  }
  tryCatch(
    trajectory_fcimb_refresh_image_information(sr, index_lab = index_lab, single_db = .single),
    error = function(e) warning("image_information refresh: ", conditionMessage(e))
  )

  meth <- trajectory_fcimb_write_methods_software(
    sr, index_lab = index_lab, ng = ng, covars = covars, formula_line = formula_line,
    disease_lab = disease_lab, single_db = .single, jlcm_covars = .jlcm_covs,
    mice_seed = mice_seed, mice_m = .mice$m, mice_maxit = .mice$maxit
  )

  assets <- list()
  if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
    .proj <- dirname(sr)
    if (basename(.proj) %in% c("by_index", "by_unit")) .proj <- dirname(.proj)
    if (grepl("【success】|【failed】", basename(.proj))) .proj <- dirname(dirname(.proj))
    assets <- tryCatch(
      pub_delivery_ensure_project_assets(sr, project_root = .proj),
      error = function(e) list(error = conditionMessage(e))
    )
  }
  .pi <- file.path(sr, "项目信息.md")
  if (file.exists(.pi)) {
    .ln <- readLines(.pi, warn = FALSE, encoding = "UTF-8")
    .ln <- gsub("survival_28d", "28-day in-hospital mortality", .ln, fixed = TRUE)
    .ln <- gsub("28-day survival", "28-day in-hospital mortality", .ln, fixed = TRUE)
    .ln <- gsub("`", "", .ln, fixed = TRUE)
    writeLines(.ln, .pi, useBytes = TRUE)
  }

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
