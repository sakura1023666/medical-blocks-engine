###############################################################################
#  ml_index_summary_results.R — 指标级 summary_results 收口（全项目复用）
#
#  落盘：by_index/【success】<INDEX>/summary_results/
#    交付白名单（与 pub_delivery_whitelist 一致）：
#      Figures/  Tables/
#      Methods_statistical_analysis.md
#      Methods_software_versions.txt
#      *中期*.pdf
#  用于单库 / 双库 ML 发病预测；config：
#    config$ml_batch$write_index_summary_results = TRUE
#    config$pub$index_summary_results_dir = "summary_results"  # 或 summary_result
###############################################################################

#' TCF / 多算法融合（sklearn RSCV + TOPSIS）Methods 正文
ml_index_methods_statistical_lines_tcf <- function(config = NULL) {
  cfg <- config %||% list()
  proj <- cfg$project %||% list()
  pmid <- as.character(proj$literature_pmid %||% "")[1L]
  mi <- cfg$imputation %||% list()
  m <- suppressWarnings(as.integer(mi$m %||% 5L)[1L])
  if (!is.finite(m) || m < 1L) m <- 5L
  mi_method <- as.character(mi$method %||% "mice")[1L]
  fit_on <- tolower(trimws(as.character(mi$fit_on %||% "train")[1L]))
  complete_action <- suppressWarnings(as.integer(mi$complete_action %||% 1L)[1L])
  if (!is.finite(complete_action) || complete_action < 1L) complete_action <- 1L
  seed_split <- suppressWarnings(as.integer(
    (cfg$train_validation %||% list())$seed %||%
      (cfg$splitting %||% list())$seed %||% 42L
  )[1L])
  train_ratio <- suppressWarnings(as.numeric(
    (cfg$train_validation %||% list())$train_ratio %||%
      (cfg$splitting %||% list())$train_ratio %||% 0.8
  )[1L])
  rscv <- cfg$ml_tcf_sklearn_rscv %||% list()
  cv <- suppressWarnings(as.integer(
    rscv$cv %||% (cfg$ml_models %||% list())$cv_folds %||% 5L
  )[1L])
  thr <- suppressWarnings(as.numeric(
    rscv$threshold %||% (cfg$ml_topsis_fusion %||% list())$threshold %||% 0.5
  )[1L])
  smote <- !isFALSE(rscv$smote %||% TRUE)
  miss_thr <- suppressWarnings(as.numeric(mi$missing_col_threshold %||% 0.30)[1L])
  primary <- as.character((cfg$dual_db$primary %||% list())$name %||% "MIMIC")[1L]
  secondary <- as.character((cfg$dual_db$secondary %||% list())$name %||% "eICU")[1L]
  outcome_note <- as.character(
    (cfg$methods %||% list())$outcome_definition %||%
      "ICU admission-anchored 28-day all-cause death among sepsis-associated AKI (SA-AKI)"
  )[1L]
  unit_note <- as.character(
    (cfg$methods %||% list())$analysis_unit_note %||%
      paste0(
        primary, " rows are patient-level (one earliest SA-AKI ICU stay per subject_id ",
        "with a linkable 28-day mortality record). ", secondary,
        " rows are keyed by patientunitstayid from the ICU-first baseline extract; ",
        "the analytic external matrix has one modelling row per distinct stay ID ",
        "(no duplicated stay IDs). A cross-stay patient key (e.g. uniquepid) is not in the ",
        "delivered dabiao, so further person-level collapsing beyond the ICU-first extract ",
        "was not applicable; independent-unit bootstrap CIs are used for external metrics."
      )
  )[1L]
  eicu_excl_note <- as.character(
    (cfg$methods %||% list())$eicu_exclusion_note %||%
      paste0(
        "On the ", secondary, " arm, SA-AKI stay IDs that could not be linked to the ",
        "ICU baseline extract (and matched prognosis extract) were excluded ",
        "(Figure 1: not linkable to ICU baseline); age <18 was not an additional driver ",
        "in the delivered cohort."
      )
  )[1L]
  pmid_note <- if (nzchar(pmid)) paste0(" (index PMID ", pmid, ")") else ""
  mi_impl <- if (identical(tolower(mi_method), "logistic_mi")) {
    paste0(
      "R mice with method token `logistic_mi` (continuous = norm / linear; binary = logreg; ",
      "unordered factor = polyreg; aligned to the study's IterativeImputer+LinearRegression ",
      "comparison narrative)"
    )
  } else {
    paste0("R mice (method = `", mi_method, "`)")
  }
  c(
    "# Statistical analysis",
    "",
    "## Study design and cohort",
    "",
    paste0(
      "This was a dual-database prognostic prediction study of SA-AKI", pmid_note, ". ",
      primary, " served as the development cohort (training + internal validation); ",
      secondary, " was used only for external validation without retraining. ",
      "Cohort construction and exclusions follow Figure 1. ",
      unit_note, " ", eicu_excl_note
    ),
    "",
    "## Exposure and outcome",
    "",
    paste0(
      "The clinical endpoint was ", outcome_note, ". ",
      "On MIMIC this equals the extract flag death_within_hosp_28days ",
      "(death within 28 days of ICU admission); on eICU it equals hospital discharge status ",
      "Expired with hospital length of stay \u2264 28 days. ",
      "This is not unrestricted in-hospital death beyond day 28. ",
      "Internal analysis columns may store the same 0/1 label for modelling; ",
      "publication tables and TRIPOD checklists use the 28-day wording only ",
      "(no internal field names in display text). ",
      "Candidate predictors were clinical and laboratory variables available after ",
      "analysis exclusions (disease-severity and severity scores removed from the covariate pool). ",
      "There was no single causal exposure index; the modelling target was multivariable risk prediction."
    ),
    "",
    "## Missing data and split",
    "",
    paste0(
      "Columns with missingness >", sprintf("%.0f", 100 * miss_thr),
      "% were dropped. Remaining missing values were handled by multiple imputation via ",
      mi_impl, " with m = ", m, " and seed = ",
      as.integer(mi$seed %||% 42L), ". ",
      if (identical(fit_on, "train")) {
        "The imputation model was fit on the training set and applied to validation/external sets. "
      } else {
        "Imputation fit_on followed the study configuration. "
      },
      "Operational tables, figures, entropy ranking, and classifier training used completed ",
      "dataset #", complete_action,
      " (complete_action = ", complete_action,
      "; first completed draw when complete_action = 1). ",
      "Rubin pooling across m imputations was not used for the TCF classifier metrics. ",
      "Development patients were randomly split ",
      sprintf("%.0f/%.0f", 100 * train_ratio, 100 * (1 - train_ratio)),
      " into training/internal validation with stratification on the outcome (seed = ",
      seed_split, ")."
    ),
    "",
    "## Feature selection",
    "",
    paste0(
      "Entropy-based stepwise feature selection (including correlation screening and the ",
      "AUC-vs-k path) was fit on the MIMIC training set only after imputation. ",
      "The final feature set was restricted to the dual-database computable intersection ",
      "so that external validation used the same predictors without silent column dropout."
    ),
    "",
    "## Machine learning (TCF)",
    "",
    paste0(
      "Seven base classifiers (decision tree, random forest, support-vector machine, ",
      "naive Bayes, gradient boosting, XGBoost, LightGBM) were tuned by RandomizedSearchCV ",
      "(", cv, "-fold CV", if (isTRUE(smote)) "; MinMax scaling + SMOTE fit on the training set only" else "",
      ") inside the Python TCF bundle. ",
      "Hyperparameter search therefore used training folds only. ",
      "TOPSIS fusion weights (\u03b1) were computed from the six discrimination metrics of the ",
      "seven base learners on the internal validation set (equal criterion weights; ",
      "Table S8 / Figure S8), then frozen for external scoring without refitting. ",
      "Because \u03b1 uses internal-validation metrics, that holdout is not an untouched pure ",
      "holdout for fusion-weight selection; primary generalization claims therefore emphasise ",
      "the external ", secondary, " cohort. ",
      "Classification used probability threshold ", thr,
      ". Discrimination metrics (AUC, ACC, PRE, SEN, SPE, F1) with bootstrap 95% CIs ",
      "(n_boot = 400, seed = 42) are reported for internal validation and external cohorts. ",
      "SHAP explanations used the best-performing base learner scored on the internal validation set."
    ),
    "",
    "## Limitations (apparent training performance)",
    "",
    paste0(
      "Because SMOTE and deep tree learners were fit on the MIMIC training set, ",
      "in-sample fused TCF predictions can yield an apparent training AUC near 1.000. ",
      "That row is disclosed in Table S10 as apparent/in-sample only and is omitted from ",
      "the main forest figure of cohort metrics. ",
      "Internal-validation metrics also entered TOPSIS \u03b1 selection as noted above. ",
      "Figure ROC legend AUC confidence intervals are bootstrap-locked to the TCF performance ",
      "tables (n_boot = 400; shared stratum seeds)."
    ),
    "",
    "## Software",
    "",
    "Package versions (R and Python) are listed in Methods_software_versions.txt and the Software subsection below.",
    ""
  )
}

#' ML 指标交付 Methods 正文（从 config 填疾病 / 库 / 暴露）
ml_index_methods_statistical_lines <- function(config = NULL) {
  cfg <- config %||% list()
  ## TCF / 多算法融合：禁止走默认 Cox/LASSO 预后模板
  is_tcf <- isTRUE((cfg$ml_tcf_sklearn_rscv %||% list())$enable) ||
    identical(tolower(as.character((cfg$methods %||% list())$kind %||% "")[1L]), "tcf") ||
    grepl("tcf|topsis|multi.?algorithm", tolower(paste(
      (cfg$project %||% list())$name %||% "",
      (cfg$project %||% list())$disease %||% ""
    )), perl = TRUE)
  if (isTRUE(is_tcf)) {
    return(ml_index_methods_statistical_lines_tcf(cfg))
  }
  proj <- cfg$project %||% list()
  mb <- cfg$ml_batch %||% cfg$incidence_batch %||% list()
  st <- tolower(trimws(as.character(proj$study_type %||% "")[1L]))
  is_prog <- identical(st, "prognosis")
  is_incidence <- identical(st, "incidence") || identical(st, "cross_sectional")
  ## analysis_group 常为 "1"/"0"/Dead/Alive；展示层用 disease 名，禁止 Methods 写 “analysis of Dead”
  ag_raw <- as.character(proj$analysis_group %||% mb$analysis_group %||% "")[1L]
  disease_nm <- as.character(proj$disease %||% proj$disease_cn %||% "")[1L]
  .ag_is_status <- tolower(trimws(ag_raw)) %in% c(
    "1", "0", "yes", "no", "dead", "alive", "expired", "survivor",
    "case", "control", "event", "nonevent"
  )
  disease <- if (nzchar(disease_nm)) {
    if (exists("pipeline_display_label", mode = "function")) {
      as.character(pipeline_display_label(disease_nm))[1L]
    } else {
      gsub("_", " ", disease_nm, fixed = TRUE)
    }
  } else if (nzchar(ag_raw) && !isTRUE(.ag_is_status)) {
    ag_raw
  } else {
    "the study outcome"
  }
  ## 必须用「当前指标」；禁止默认 index_vars[[1]]（批量首项如 TCBI 会污染 UA_CR Methods）
  .pick_chr <- function(...) {
    for (x in list(...)) {
      x <- as.character(x %||% "")[1L]
      if (nzchar(x) && !identical(tolower(trimws(x)), "na")) return(x)
    }
    ""
  }
  exposure <- .pick_chr(
    proj$index_var, proj$exposure_var, proj$exposure,
    (cfg$`_current_index` %||% character(0))[1L],
    (cfg$survival %||% list())$index_var,
    mb$index_vars[[1L]], cfg$index$vars[[1L]],
    (cfg$index$only %||% character(0))[1L]
  )
  if (!nzchar(exposure)) exposure <- "the primary exposure index"
  if (exists("pipeline_display_label", mode = "function") &&
      nzchar(exposure) && !identical(exposure, "the primary exposure index")) {
    exposure <- as.character(pipeline_display_label(exposure))[1L]
  } else {
    exposure <- gsub("_", " ", exposure, fixed = TRUE)
  }
  ## 流水线是否含 ML 训练块；纯发病/关联课题禁止写 Machine learning 节
  pipe_blocks_detect <- as.character((cfg$pipeline %||% list())$blocks %||% character(0))
  if (!length(pipe_blocks_detect)) {
    pipe_blocks_detect <- as.character(cfg$`_pipeline_blocks` %||% character(0))
  }
  has_ml_blocks <- any(grepl(
    "(?i)^(train_validation|ml_|performance_ml|shap|shiny_ml|feature_selection|lasso)",
    pipe_blocks_detect
  )) || isTRUE((cfg$capability %||% list())$ml_enable %||% FALSE) ||
    identical(tolower(as.character((cfg$methods %||% list())$kind %||% "")[1L]), "ml")
  include_ml_section <- isTRUE(has_ml_blocks) && !isTRUE(is_incidence && !has_ml_blocks)
  if (isTRUE(is_incidence) && !isTRUE(has_ml_blocks)) include_ml_section <- FALSE
  formula_txt <- trimws(as.character(
    (cfg$methods %||% list())$index_formula %||%
      (cfg$pub %||% list())$index_formula %||%
      (cfg$methods %||% list())$exposure_formula %||% ""
  )[1L])
  weight_formula <- trimws(as.character(
    (cfg$methods %||% list())$survey_weight_formula %||%
      (cfg$nhanes %||% list())$weight_formula %||% ""
  )[1L])
  fig1_bridge <- trimws(as.character(
    (cfg$methods %||% list())$fig1_bridge %||%
      (cfg$attrition %||% list())$methods_bridge %||% ""
  )[1L])
  mi_seed <- suppressWarnings(as.integer((cfg$imputation %||% list())$seed %||% NA_integer_)[1L])
  mi_maxit <- suppressWarnings(as.integer((cfg$imputation %||% list())$max_iter %||%
    (cfg$imputation %||% list())$maxit %||% NA_integer_)[1L])
  outcome_in_mice <- (cfg$imputation %||% list())$outcome_in_mice
  outcome_mice_note <- if (is.null(outcome_in_mice) || isFALSE(outcome_in_mice)) {
    "The outcome column was held out of the imputation data and reattached afterwards, so it was not imputed and did not enter the predictor matrix. "
  } else if (isTRUE(outcome_in_mice)) {
    "The binary outcome was included in the imputation predictor matrix. "
  } else {
    "The binary outcome was excluded from the imputation predictor matrix. "
  }
  db <- as.character(
    proj$database %||%
      (cfg$dual_db$primary %||% list())$name %||%
      mb$primary_name %||% proj$databases[[1L]] %||% "the study database"
  )[1L]
  sec_db <- as.character(
    (cfg$dual_db$secondary %||% list())$name %||%
      mb$secondary_name %||% ""
  )[1L]
  ## 展示层禁下划线（Methods 正文）
  .db_disp <- function(x) {
    x <- as.character(x %||% "")[1L]
    if (!nzchar(x)) return(x)
    if (exists("pipeline_display_label", mode = "function")) {
      as.character(pipeline_display_label(x))[1L]
    } else {
      gsub("_", " ", x, fixed = TRUE)
    }
  }
  db_disp <- .db_disp(db)
  sec_disp <- .db_disp(sec_db)
  has_dual_db <- nzchar(sec_disp) &&
    !identical(tolower(sec_disp), "unused") &&
    !identical(tolower(sec_disp), tolower(db_disp))
  split_mode <- tolower(as.character(
    mb$split_mode %||% (cfg$dual_db %||% list())$split_mode %||% ""
  )[1L])
  age_f <- as.character((cfg$data_clean %||% list())$age_filter %||% "")[1L]
  age_note <- if (nzchar(age_f)) {
    paste0(" Age eligibility followed `", age_f, "`.")
  } else {
    ""
  }
  surv <- cfg$survival %||% list()
  time_var <- as.character(surv$time_var %||% "follow-up time")[1L]
  event_var <- as.character(surv$event_var %||% disease)[1L]
  horiz <- suppressWarnings(as.numeric((cfg$performance_ml %||% list())$surv_horizon %||% NA_real_)[1L])
  horiz_u <- as.character((cfg$performance_ml %||% list())$surv_horizon_unit %||% "month")[1L]
  best_metric_raw <- tolower(trimws(as.character(
    (cfg$methods %||% list())$primary_ml_metric %||%
      (cfg$ml_aggregate %||% list())$best_metric %||%
      (cfg$ml_best %||% list())$metric %||%
      if (is_prog) "td_auc_bootstrap" else "roc_auc"
  )[1L]))
  best_metric <- if (best_metric_raw %in% c("td_auc_bootstrap", "bootstrap_td_auc", "td-auc")) {
    paste0(
      if (is.finite(suppressWarnings(as.numeric((cfg$performance_ml %||% list())$surv_horizon %||% NA_real_)[1L]))) {
        paste0(
          as.integer((cfg$performance_ml %||% list())$surv_horizon), "-",
          as.character((cfg$performance_ml %||% list())$surv_horizon_unit %||% "month"), " "
        )
      } else {
        ""
      },
      "bootstrap time-dependent AUC / C-index on the validation set"
    )
  } else if (best_metric_raw %in% c("auc", "roc_auc")) {
    "validation single-cutpoint ROC AUC (overview only)"
  } else if (identical(best_metric_raw, "c_index")) {
    "validation C-index"
  } else {
    best_metric_raw
  }
  shap_rationale <- as.character(
    (cfg$methods %||% list())$shap_model_rationale %||%
      (cfg$shap %||% list())$selection_rationale %||% ""
  )[1L]
  wt <- as.character((cfg$nhanes %||% list())$survey_weight %||% "")[1L]
  db_type <- tolower(trimws(as.character(proj$database_type %||% "")[1L]))
  ## 模板常残留 nhanes$survey_weight；仅当库名/类型真是 NHANES 才写调查权重
  is_nhanes <- identical(toupper(db), "NHANES") ||
    identical(db_type, "nhanes") ||
    (nzchar(wt) && grepl("nhanes", tolower(paste(db, db_type)), fixed = TRUE))
  wt_disp <- if (nzchar(wt)) gsub("_", " ", wt, fixed = TRUE) else "the study survey weight"
  wt_note <- if (is_nhanes) {
    paste0(
      " For NHANES, descriptive tables and association models used the complex ",
      "survey design (strata SDMVSTRA, PSU SDMVPSU, and weight ", wt_disp, "). ",
      if (nzchar(weight_formula)) {
        paste0("Survey weights were constructed as: ", weight_formula, ". ")
      } else {
        paste0(
          "The weight column was used as stored in the source extract. ",
          "A cycle-scaling formula was not recorded in the study configuration and is not stated here. "
        )
      },
      "Weighted percentages are paired with design-based tests as stated in table footnotes."
    )
  } else {
    ""
  }
  mi <- cfg$imputation %||% list()
  m <- suppressWarnings(as.integer(mi$m %||% 5L)[1L])
  if (!is.finite(m) || m < 1L) m <- 5L
  ## m=1 不是多重插补；未显式打开 rubin_pool 时，只有 m≥2 才写 Rubin
  rubin <- if (is.null(mi$rubin_pool)) {
    is.finite(m) && m >= 2L
  } else {
    isTRUE(mi$rubin_pool) && is.finite(m) && m >= 2L
  }
  fit_on <- tolower(trimws(as.character(mi$fit_on %||% "all")[1L]))
  pipe_blocks <- as.character((cfg$pipeline %||% list())$blocks %||% character(0))
  ## 若调用方把 pipeline 放在外层，finalize 时也可从 config$`_pipeline_blocks` 传入
  if (!length(pipe_blocks)) {
    pipe_blocks <- as.character(cfg$`_pipeline_blocks` %||% character(0))
  }
  mi_before_split <- isTRUE((cfg$methods %||% list())$mi_before_split %||% FALSE) ||
    (identical(fit_on, "all") &&
       length(pipe_blocks) >= 2L &&
       any(pipe_blocks == "imputation") &&
       any(pipe_blocks == "train_validation") &&
       which(pipe_blocks == "imputation")[1L] < which(pipe_blocks == "train_validation")[1L])
  mi_order_note <- if (isTRUE(mi_before_split)) {
    paste0(
      "Multiple imputation was performed on the pooled analytic cohort before the random ",
      "training/validation split; therefore validation metrics may be mildly optimistic ",
      "(information leakage via the shared imputation model). "
    )
  } else if (identical(fit_on, "train")) {
    "The imputation model was fit on the training set and applied to the held-out validation set. "
  } else {
    ""
  }
  mi_note <- if (identical(as.character(mi$method %||% ""), "none")) {
    "Analyses used complete cases without multiple imputation."
  } else if (is.finite(m) && m < 2L) {
    paste0(
      "Missing covariates were imputed once by chained equations ",
      "(method = ", as.character(mi$method %||% "cart")[1L],
      if (is.finite(mi_maxit)) paste0("; maxit = ", mi_maxit) else "",
      if (is.finite(mi_seed)) paste0("; seed = ", mi_seed) else "",
      "). ",
      # 图注/展示层勿写 m=1；方法学只写 single completed dataset
      "This was a single completed dataset, not multiple imputation, and estimates were not pooled with Rubin's rules. ",
      outcome_mice_note,
      "Descriptive tables, regression models, RCS plots, and subgroup forests all used that same completed dataset."
    )
  } else {
    paste0(
      "Missing covariates were handled with multiple imputation by chained equations ",
      "(method = ", as.character(mi$method %||% "cart")[1L],
      "; m = ", m,
      if (is.finite(mi_maxit)) paste0("; maxit = ", mi_maxit) else "",
      if (is.finite(mi_seed)) paste0("; seed = ", mi_seed) else "",
      "). ",
      outcome_mice_note,
      mi_order_note,
      if (isTRUE(rubin)) {
        if (is_prog) {
          "Cox regression estimates were pooled across imputations with Rubin's rules. "
        } else {
          "Logistic / survey-weighted regression estimates were pooled across imputations with Rubin's rules. "
        }
      } else {
        "Regression tables used the first completed dataset rather than Rubin's rules. "
      },
      if (isTRUE(include_ml_section)) {
        "Operational steps (feature selection, KM/RCS/SHAP plots, descriptive tables) used the first completed dataset."
      } else {
        "Operational steps (descriptive tables, RCS plots, subgroup forests) used the first completed dataset."
      }
    )
  }
  lim_lines <- character(0)
  if (isTRUE(mi_before_split)) {
    lim_lines <- c(
      "",
      "## Limitations (missing data / split)",
      "",
      paste0(
        "Because imputation preceded splitting, validation discrimination may be slightly ",
        "optimistic relative to a train-only imputation workflow; absolute differences are ",
        "typically small when missingness is modest, but PROBAST/TRIPOD reviewers should be ",
        "told this order explicitly."
      )
    )
  }
  pred_mode <- identical(
    tolower(as.character((cfg$capability %||% list())$exposure_mode %||% "")[1L]),
    "all_ml_features"
  ) || isTRUE((cfg$methods %||% list())$all_vars_ml %||% FALSE) ||
    (
      ## 全变量选特征 / 无单一暴露：survival index_var 空且 prediction 非单指标
      !nzchar(as.character((cfg$survival %||% list())$index_var %||% "")[1L]) &&
        isTRUE(is_prog) &&
        isTRUE(include_ml_section) &&
        (
          is.null((cfg$index %||% list())$enable) ||
            isFALSE((cfg$index %||% list())$enable) ||
            identical(tolower(as.character((cfg$prediction %||% list())$index_mode %||% "")[1L]), "multi_combined")
        )
    )
  if (is_prog) {
    design_line <- paste0(
      if (isTRUE(has_dual_db)) {
        paste0(
          "This was a dual-database prognostic survival analysis of ", disease,
          " with development/internal validation in ", db_disp,
          " and external validation in ", sec_disp, "."
        )
      } else {
        paste0("This was a prognostic survival analysis of ", disease, " in ", db_disp, ".")
      },
      age_note,
      " The analytic sample followed the study inclusion flowchart (Figure 1). ",
      "Follow-up time was recorded in `", time_var,
      "` with event indicator `", event_var, "`."
    )
    exposure_line <- if (isTRUE(pred_mode)) {
      paste0(
        "This study is a multivariable prediction model without a single causal exposure. ",
        "Candidate clinical variables entered feature selection. Continuous predictors retained ",
        "after selection were summarised with Cox models (continuous and quartile forms; ",
        "lowest quartile as reference), Kaplan–Meier curves, restricted cubic splines, and ",
        "subgroup forests as dose–response / robustness descriptions of associations captured ",
        "by the model (not causal exposure effects). ",
        if (is.finite(horiz)) {
          paste0(
            "Primary machine-learning discrimination used a ", horiz, "-", horiz_u,
            " horizon (bootstrap TD-AUC / C-index); single-cutpoint ROC AUC tables are overview only. "
          )
        } else {
          ""
        },
        "The clinical endpoint was ", disease, "."
      )
    } else {
      paste0(
        "Candidate clinical, imaging, and treatment variables entered feature selection. ",
        "Continuous features retained after selection were analysed with Cox proportional hazards models ",
        "(continuous and quartile forms; lowest quartile as reference) and Kaplan–Meier curves. ",
        "Restricted cubic splines and subgroup forests focused on Age when that exposure was significant. ",
        if (is.finite(horiz)) {
          paste0("Machine-learning discrimination was summarised at a ", horiz, "-", horiz_u, " horizon where applicable. ")
        } else {
          ""
        },
        "The clinical endpoint was ", disease, "."
      )
    }
    cov_sel_note <- trimws(as.character(
      (cfg$methods %||% list())$covariate_selection %||%
        (cfg$methods %||% list())$covariate_selection_note %||% ""
    )[1L])
    assoc_line <- if (isTRUE(pred_mode)) {
      paste0(
        "Cox models reported hazard ratios (HRs) with 95% confidence intervals as adjusted associations ",
        "among selected predictors. ",
        if (nzchar(cov_sel_note)) paste0(cov_sel_note, " ") else "",
        "Model 1 and Model 2 covariates follow the regression table footnotes. ",
        "Restricted cubic splines and subgroup forests for representative continuous predictors ",
        "(for example Age or the leading continuous feature retained after selection) ",
        "are descriptive of model-captured structure."
      )
    } else {
      paste0(
        "Cox models reported hazard ratios (HRs) with 95% confidence intervals. ",
        if (nzchar(cov_sel_note)) {
          paste0(cov_sel_note, " Model covariates are listed in the regression table footnotes. ")
        } else {
          paste0(
            "Model 1 and Model 2 covariates follow the regression table footnotes ",
            "(Age was not used as a covariate when Age was the exposure). "
          )
        },
        "Restricted cubic splines described the Age–mortality dose–response. ",
        "Subgroup forests estimated the highest-versus-lowest Age quartile contrast ",
        "within strata on the full analytic sample."
      )
    }
    shap_note <- if (nzchar(shap_rationale)) {
      {
        sr <- trimws(as.character(shap_rationale)[1L])
        if (grepl("(?i)^shap\\b", sr)) {
          paste0(" ", sr, if (grepl("\\.$", sr)) "" else ".")
        } else {
          paste0(" SHAP / Shiny used ", sr, ".")
        }
      }
    } else {
      paste0(
        " The primary ranking metric for discrimination was ", best_metric,
        "; SHAP/Shiny may follow a separately declared calibration or auto-best rule ",
        "and must not be labelled simply as \"the best model\" without that rule."
      )
    }
    ml_line <- paste0(
      "Participants were randomly split into training and validation sets for supervised survival prediction of ",
      disease, ". ",
      "Feature selection used univariate Cox screening, VIF filtering, and LASSO-Cox. ",
      "Multiple survival learners were trained. Primary comparative performance used ",
      best_metric, ".",
      shap_note,
      " Discrimination (AUC, C-index), calibration, and decision-curve analyses are reported in the performance tables."
    )
  } else {
    design_line <- paste0(
      if (isTRUE(has_dual_db) && identical(split_mode, "dev_internal_ext")) {
        paste0(
          "This was a dual-database cross-sectional analysis of ", disease,
          " with development/internal validation in ", db_disp,
          " and external validation in ", sec_disp, "."
        )
      } else if (isTRUE(has_dual_db)) {
        paste0(
          "This was a dual-database cross-sectional analysis of ", disease,
          " in parallel cohorts from ", db_disp, " and ", sec_disp,
          ". Both cohorts used the same exposure and outcome coding. ",
          sec_disp, " was not a held-out test of a model fitted in ", db_disp, "."
        )
      } else {
        paste0("This was a cross-sectional analysis of ", disease, " in ", db_disp, ".")
      },
      age_note,
      " The analytic sample followed the study inclusion flowchart (Figure 1). ",
      if (nzchar(fig1_bridge)) paste0(fig1_bridge, " ") else "",
      "Unweighted participant counts are reported alongside weighted percentages where labelled."
    )
    outcome_def <- trimws(as.character(
      (cfg$methods %||% list())$outcome_definition %||%
        (cfg$pub %||% list())$outcome_definition %||% ""
    )[1L])
    exposure_line <- paste0(
      "The primary exposure was ", exposure,
      if (nzchar(formula_txt)) {
        paste0(". The index was calculated as ", formula_txt, ". ")
      } else if (isFALSE((cfg$index %||% list())$enable)) {
        paste0(
          " as the precomputed value stored in the source analytic table. ",
          "This pipeline did not recompute the score, so no algebraic formula is stated. "
        )
      } else {
        ". "
      },
      "The exposure entered models as a continuous variable and as quantiles with cut-points ",
      "aligned to the main regression table; the lowest quantile was the reference. ",
      "Tests for trend used the numeric quantile score. ",
      if (nzchar(outcome_def)) {
        outcome_def
      } else if (isTRUE(is_incidence)) {
        paste0(
          "The binary outcome was prevalent ", disease,
          " versus no ", disease,
          " as coded in the source table. This was a cross-sectional contrast, not a follow-up incidence analysis."
        )
      } else {
        paste0("The binary outcome was ", disease, ".")
      }
    )
    assoc_line <- paste0(
      if (is_nhanes) {
        "Survey-weighted logistic regression estimated odds ratios (ORs) with 95% confidence intervals. "
      } else {
        "Logistic regression estimated odds ratios (ORs) with 95% confidence intervals. "
      },
      "Model 1 and Model 2 covariates are those named in the main regression table footnote. ",
      "Restricted cubic splines (default 3 knots at the 10th/50th/90th percentiles) described dose–response; ",
      "figure panels report P for overall and P for nonlinear. ",
      "Subgroup forests estimated the highest-versus-lowest quantile contrast within strata ",
      "on the full analytic sample (forest N = stratum totals). ",
      "Mediation total effects need not equal Table 2 highest-quantile ORs when exposure coding differs ",
      "(continuous vs quantile); footnotes state the shared adjustment set when applicable.",
      if (isFALSE((cfg$index %||% list())$enable)) {
        " Variables named as score components on the inclusion flowchart were not interpreted as mediators of the score."
      } else {
        ""
      }
    )
    ml_line <- if (isTRUE(include_ml_section)) {
      paste0(
        if (identical(split_mode, "dev_internal_ext") && isTRUE(has_dual_db)) {
          paste0(
            "In ", db_disp, ", participants were split into training and internal validation sets; ",
            sec_disp, " served as the external validation cohort for supervised cross-sectional ",
            "classification of ", disease, " (not an incident follow-up analysis). "
          )
        } else {
          paste0(
            "Participants were split into training and validation sets (default train_ratio = 0.70, ",
            "outcome-stratified; seed and n_train/n_val as recorded in train_validation_split_meta) ",
            "for supervised cross-sectional classification of ", disease,
            " (not an incident follow-up analysis). "
          )
        },
        "Feature selection (LASSO; bootstrap frequency threshold from study config when set) ",
        "and candidate classifiers followed the study ML blocks; hyperparameters were tuned by ",
        "vfold_cv on the training set (default cv_folds = 5). ",
        "Hyperparameter tables list the same Final_Features set used for SHAP and any Shiny app. ",
        "The primary reporting model followed the study primary_model_rule ",
        "(default: external-validation discrimination when available); ",
        "SHAP used the declared shap_explain_rule and must not be labelled simply as ",
        "\"the best model\" without that rule. ",
        "Discrimination, calibration, and related metrics are reported in the performance tables."
      )
    } else {
      ""
    }
  }
  out_lines <- c(
    "# Statistical analysis",
    "",
    "## Study design and cohort",
    "",
    design_line,
    wt_note,
    "",
    "## Exposure and outcome",
    "",
    exposure_line,
    "",
    "## Missing data",
    "",
    mi_note,
    "",
    "## Association analyses",
    "",
    assoc_line,
    ""
  )
  if (isTRUE(include_ml_section) && nzchar(ml_line)) {
    out_lines <- c(out_lines, "## Machine learning", "", ml_line, "")
  }
  c(
    out_lines,
    "## Software",
    "",
    "Package versions are listed in Methods_software_versions.txt and the Software subsection below.",
    "",
    lim_lines
  )
}

#' 单库发表名：去掉「Table/Figure …-库名.」中的库名（文件名 + 表 A1 标题）
#' @param root Tables 或 Figures 目录（或含二者的指标根 / summary_results）
#' @param db_tags 要剥掉的库标签；NULL 时用常见库名 + config 主库名
pub_strip_db_tags_from_delivery <- function(root, config = NULL, db_tags = NULL) {
  root <- as.character(root %||% "")[1L]
  if (!nzchar(root) || !dir.exists(root)) return(invisible(0L))
  tags <- unique(c(
    as.character(db_tags %||% character(0)),
    "CHARLS", "NHANES", "Nhance", "MIMIC", "MIMIC_IV", "MIMIC IV", "eICU", "ELSA", "Hosp",
    "NPC", "VitalDB", "BlendedICU"
  ))
  if (!is.null(config)) {
    dd <- config$dual_db %||% list()
    pr <- config$project %||% list()
    for (slot in c("primary", "secondary")) {
      nm <- as.character((dd[[slot]] %||% list())$name %||% "")[1L]
      if (nzchar(nm) && !identical(toupper(nm), "UNUSED")) tags <- c(tags, nm)
    }
    ## 单库常用 project$database（如 NPC）也会写进 Table 1-NPC. …
    for (nm in c(pr$database, pr$database_code, pr$disease_code)) {
      nm <- as.character(nm %||% "")[1L]
      if (!nzchar(nm) || identical(toupper(nm), "UNUSED")) next
      ## disease_code 形如 53_NPC → 也收 NPC
      tags <- c(tags, nm, sub("^.*_", "", nm))
    }
  }
  tags <- unique(tags[nzchar(tags) & !identical(toupper(tags), "UNUSED")])
  tags <- tags[order(-nchar(tags))]
  flex_one <- function(t) {
    t <- gsub("[ _]+", " ", t)
    parts <- strsplit(t, " ", fixed = TRUE)[[1L]]
    paste(vapply(parts, function(p) gsub("(\\\\|[][{}()+*^$?.|^-])", "\\\\\\1", p, perl = TRUE),
                 character(1L)), collapse = "[ _]+")
  }
  strip_bn <- function(bn) {
    out <- bn
    for (tg in tags) {
      flex <- flex_one(tg)
      # Table 1-CHARLS. / Figure S2A-CHARLS. / Figure S-CHARLS.
      out <- gsub(
        paste0("^((?:Table|Figure)\\s+(?:S?[0-9]+[A-Za-z]?|S)?)-(?:", flex, ")(\\.)"),
        "\\1\\2",
        out,
        ignore.case = TRUE,
        perl = TRUE
      )
      # 误套：Figure S1. S-CHARLS. caption → Figure S1. caption
      out <- gsub(
        paste0("\\.\\s*S-(?:", flex, ")\\.\\s*"),
        ". ",
        out,
        ignore.case = TRUE,
        perl = TRUE
      )
      out <- gsub(
        paste0("-(?:", flex, ")(?=\\.)"),
        "",
        out,
        ignore.case = TRUE,
        perl = TRUE
      )
    }
    out <- gsub("\\s{2,}", " ", out)
    out <- sub("^((?:Table|Figure)\\s+S)\\.\\s*", "\\1. ", out, perl = TRUE)
    out
  }
  n <- 0L
  # Tables xlsx
  tab_dirs <- unique(c(
    if (dir.exists(file.path(root, "Tables"))) file.path(root, "Tables") else character(0),
    if (grepl("/Tables$", root)) root else character(0)
  ))
  for (td in tab_dirs) {
    files <- list.files(td, pattern = "\\.xlsx$", full.names = TRUE, ignore.case = TRUE)
    for (f in files) {
      new_bn <- strip_bn(basename(f))
      dest <- file.path(td, new_bn)
      if (!identical(basename(f), new_bn)) {
        if (file.exists(dest) && !identical(normalizePath(f, winslash = "/"),
                                            normalizePath(dest, winslash = "/", mustWork = FALSE))) {
          unlink(dest)
        }
        if (isTRUE(file.rename(f, dest))) {
          n <- n + 1L
          f <- dest
        } else if (isTRUE(file.copy(f, dest, overwrite = TRUE))) {
          unlink(f)
          n <- n + 1L
          f <- dest
        }
      }
      # A1 标题去库名：字节级替换 sharedStrings（避免 openpyxl/ET 损坏 drawing）
      tryCatch(
        {
          py <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
          if (!nzchar(py)) py <- getwd()
          helper <- file.path(py, "python", "pub_strip_db_in_xlsx_title.py")
          if (file.exists(helper)) {
            system2("python3", c(helper, f), stdout = FALSE, stderr = FALSE)
          } else if (requireNamespace("openxlsx", quietly = TRUE)) {
            d <- tryCatch(openxlsx::read.xlsx(f, colNames = FALSE, rows = 1, cols = 1),
                          error = function(e) NULL)
            t1 <- if (!is.null(d) && nrow(d)) as.character(d[1, 1]) else ""
            t1b <- strip_bn(t1)
            if (nzchar(t1) && !identical(t1, t1b) &&
                exists("pub_xlsx_edit_cells", mode = "function")) {
              pub_xlsx_edit_cells(f, data.frame(row = 1L, col = 1L, value = t1b))
            }
          }
        },
        error = function(e) NULL
      )
    }
  }
  # Figures：pdf/png/tiff/image_information + 根平铺
  fig_root <- if (dir.exists(file.path(root, "Figures"))) {
    file.path(root, "Figures")
  } else if (grepl("/Figures$", root)) {
    root
  } else {
    character(0)
  }
  if (length(fig_root) && dir.exists(fig_root)) {
    subdirs <- c(
      fig_root,
      file.path(fig_root, c("pdf", "png", "tiff", "image_information"))
    )
    for (fd in subdirs) {
      if (!dir.exists(fd)) next
      files <- list.files(fd, full.names = TRUE, no.. = TRUE)
      files <- files[!dir.exists(files)]
      for (f in files) {
        new_bn <- strip_bn(basename(f))
        if (identical(basename(f), new_bn)) next
        dest <- file.path(fd, new_bn)
        if (file.exists(dest) && !identical(normalizePath(f, winslash = "/"),
                                            normalizePath(dest, winslash = "/", mustWork = FALSE))) {
          unlink(dest)
        }
        if (isTRUE(file.rename(f, dest)) || isTRUE(file.copy(f, dest, overwrite = TRUE))) {
          if (file.exists(dest) && file.exists(f) &&
              !identical(normalizePath(f, winslash = "/"), normalizePath(dest, winslash = "/"))) {
            unlink(f)
          }
          n <- n + 1L
          # md 标题同步
          if (grepl("\\.md$", dest, ignore.case = TRUE)) {
            lines <- tryCatch(readLines(dest, warn = FALSE, encoding = "UTF-8"), error = function(e) NULL)
            if (!is.null(lines) && length(lines) && grepl("^#\\s*Figure", lines[[1L]])) {
              lines[[1L]] <- paste0("# ", sub("\\.md$", "", new_bn, ignore.case = TRUE))
              writeLines(lines, dest, useBytes = TRUE)
            }
          }
        }
      }
    }
  }
  if (requireNamespace("cli", quietly = TRUE) && n > 0L) {
    cli::cli_alert_success("单库发表去库名: {n} 个文件 @ {root}")
  }
  invisible(n)
}

#' 指标级 summary_results 目录名
ml_index_summary_results_dirname <- function(config = NULL) {
  pub <- config$pub %||% list()
  bc <- config$ml_batch %||% config$incidence_batch %||% list()
  nm <- as.character(
    pub$index_summary_results_dir %||%
      bc$index_summary_results_dir %||%
      "summary_results"
  )[1L]
  if (!nzchar(nm)) nm <- "summary_results"
  nm
}

#' 是否在 finalize 后写指标级 summary_results
#'
#' 交付面：`by_index/【success】<INDEX>/summary_results/`（白名单五件套）。
#' 发病/预后 dual-batch、**双库/单库 ML** 均默认开（须在 by_index 下，勿只落课题根）。
#' 显式 `write_index_summary_results=FALSE` 可关。
ml_index_summary_results_enabled <- function(config = NULL) {
  bc <- config$ml_batch %||% config$incidence_batch %||% config$survival_batch %||% list()
  pub <- config$pub %||% list()
  if (!is.null(bc$write_index_summary_results)) {
    return(isTRUE(bc$write_index_summary_results))
  }
  if (!is.null(pub$write_index_summary_results)) {
    return(isTRUE(pub$write_index_summary_results))
  }
  ## 发病 / 预后 / ML dual-batch：默认写指标级 summary_results
  if (!is.null(config$incidence_batch) ||
      !is.null(config$survival_batch) ||
      !is.null(config$ml_batch)) {
    return(TRUE)
  }
  TRUE
}

#' 同步指标根 Tables/Figures → summary_results，并写 Methods / 软件版本后白名单修剪
#'
#' @param index_root by_index/【success】INDEX 或裸名 INDEX
#' @param config 可选；用于四目录 dpi、目录名与 Methods 字段
#' @param figures_tables_only TRUE 时仅留 Figures/Tables（旧行为）；
#'   默认 FALSE = 完整交付白名单（含 Methods / 软件版本 / 中期 PDF）
#' @param write_methods 是否写出 Methods_statistical_analysis.md + 软件版本（默认 TRUE）
#' @param methods_lines 可选课题自定义 Methods 行；NULL 时用 ml_index_methods_statistical_lines
#' @return summary_results 绝对路径
ml_finalize_index_summary_results <- function(index_root,
                                              config = NULL,
                                              figures_tables_only = FALSE,
                                              write_methods = TRUE,
                                              methods_lines = NULL) {
  index_root <- as.character(index_root %||% "")[1L]
  if (!nzchar(index_root) || !dir.exists(index_root)) {
    stop("ml_finalize_index_summary_results: index_root 无效: ", index_root)
  }
  index_root <- normalizePath(index_root, winslash = "/", mustWork = TRUE)
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) eng <- getwd()
  .ml_src <- function(rel) {
    p <- file.path(eng, rel)
    if (file.exists(p)) source(p, local = FALSE)
  }
  if (!exists("pub_prune_delivery_root", mode = "function")) {
    .ml_src("R/pub_delivery_prune.R")
  }
  if (!exists("pub_write_software_versions", mode = "function")) {
    .ml_src("R/pub_software_versions.R")
  }
  if (!exists("pub_figure_ensure_formats", mode = "function")) {
    .ml_src("R/pub_figure_export.R")
  }

  ## 单库：指标根先剥掉 -CHARLS/-NHANES/-NPC 等库名，再同步到 summary_results
  .do_strip <- exists("pub_config_is_single_db", mode = "function") &&
    isTRUE(pub_config_is_single_db(config))
  if (isTRUE(.do_strip)) {
    tryCatch(
      pub_strip_db_tags_from_delivery(index_root, config = config),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results: 去库名失败: {e$message}")
        }
      }
    )
  }
  ## 命名 options：单库禁止后续 block 再写 -库名
  if (exists("pub_apply_naming_options", mode = "function")) {
    tryCatch(pub_apply_naming_options(config), error = function(e) NULL)
  }
  sum_nm <- ml_index_summary_results_dirname(config)
  sum_root <- file.path(index_root, sum_nm)
  dir.create(sum_root, recursive = TRUE, showWarnings = FALSE)

  ## 确保指标根 Figures 四目录齐全
  fig_src <- file.path(index_root, "Figures")
  ## 默认 PDF-only（2026-11-02）；仅当指标根已有 png/tiff 或显式 TRUE 才保留栅格
  if (!is.list(config)) config <- list()
  if (!is.list(config$pub_figures)) config$pub_figures <- list()
  has_png <- dir.exists(file.path(fig_src, "png")) &&
    length(list.files(file.path(fig_src, "png"), pattern = "\\.png$", ignore.case = TRUE)) > 0L
  has_tiff <- dir.exists(file.path(fig_src, "tiff")) &&
    length(list.files(file.path(fig_src, "tiff"), pattern = "\\.tiff?$", ignore.case = TRUE)) > 0L
  if (is.null(config$pub_figures$export_png)) {
    config$pub_figures$export_png <- isTRUE(has_png)
  }
  if (is.null(config$pub_figures$export_tiff)) {
    config$pub_figures$export_tiff <- isTRUE(has_tiff)
  }
  if (is.null(config$pub_figures$dpi)) config$pub_figures$dpi <- 600L
  ## 当前指标名 → Methods 暴露（禁止批量名单首项污染）
  bn0 <- basename(index_root)
  ix_guess <- sub("^\u3010(success|failed)\u3011\\s*", "", bn0)
  ix_guess <- sub("^\\[(success|failed)\\]\\s*", "", ix_guess, ignore.case = TRUE)
  if (!is.list(config$project)) config$project <- list()
  if (!nzchar(as.character(config$project$index_var %||% "")[1L]) && nzchar(ix_guess)) {
    config$project$index_var <- ix_guess
  }
  config$`_current_index` <- ix_guess
  ## ML 图定稿：S2A/B→S1、删错号 Figure 3 亚组（每次 finalize 强制）
  if (dir.exists(fig_src)) {
    if (!exists("incidence_batch_curate_ml_pub_figures_dir", mode = "function")) {
      .ml_src("R/incidence_dual_batch_runner.R")
    }
    if (exists("incidence_batch_curate_ml_pub_figures_dir", mode = "function")) {
      tryCatch(
        incidence_batch_curate_ml_pub_figures_dir(fig_src, cfg = config),
        error = function(e) {
          if (requireNamespace("cli", quietly = TRUE)) {
            cli::cli_alert_warning("summary_results: ML 图 curate 失败: {e$message}")
          }
        }
      )
    }
  }
  if (dir.exists(fig_src) && exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(
      pub_figure_ensure_formats(fig_src, config = config),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results: 四目录补齐失败: {e$message}")
        }
      }
    )
  }

  tab_src <- file.path(index_root, "Tables")
  tab_dst <- file.path(sum_root, "Tables")
  fig_dst <- file.path(sum_root, "Figures")
  dir.create(tab_dst, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dst, recursive = TRUE, showWarnings = FALSE)

  ## Tables：只同步发表 xlsx；先把指标根内题与文件名对齐（防 S* 错号）
  if (!exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    .ml_src("R/pub_xlsx_surgical.R")
  }
  if (dir.exists(tab_src) &&
      exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    tryCatch(
      pub_sync_xlsx_a1_titles_to_filenames(tab_src),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results: 表题同步失败: {e$message}")
        }
      }
    )
  }
  if (dir.exists(tab_src)) {
    if (!exists("pub_dedup_identical_tables", mode = "function")) {
      .ml_src("R/pub_dedup_identical_tables.R")
    }
    if (exists("pub_dedup_identical_tables", mode = "function")) {
      tryCatch(pub_dedup_identical_tables(tab_src, dry_run = FALSE), error = function(e) NULL)
    }
    xlsx <- list.files(tab_src, pattern = "\\.xlsx$", full.names = TRUE, ignore.case = TRUE)
    xlsx <- xlsx[!grepl("/_archive", xlsx)]
    for (f in xlsx) {
      file.copy(f, file.path(tab_dst, basename(f)), overwrite = TRUE)
    }
  }
  if (dir.exists(tab_dst) &&
      exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    tryCatch(pub_sync_xlsx_a1_titles_to_filenames(tab_dst), error = function(e) NULL)
  }

  ## Figures：整树同步（含 pdf/png/tiff/image_information）
  if (dir.exists(fig_src)) {
    unlink(fig_dst, recursive = TRUE, force = TRUE)
    ## file.copy(src_dir, parent) → parent/basename(src_dir)
    file.copy(fig_src, sum_root, recursive = TRUE, overwrite = TRUE)
    if (dir.exists(fig_dst) &&
        exists("incidence_batch_curate_ml_pub_figures_dir", mode = "function")) {
      tryCatch(
        incidence_batch_curate_ml_pub_figures_dir(fig_dst, cfg = config),
        error = function(e) NULL
      )
    }
    if (dir.exists(fig_dst) && exists("pub_figure_ensure_formats", mode = "function")) {
      tryCatch(
        pub_figure_ensure_formats(fig_dst, config = config),
        error = function(e) NULL
      )
    }
  }

  ## Shiny：指标根 Shiny/（或根级 ShinyApp/）→ summary_results（交付白名单保留）
  shiny_src <- file.path(index_root, "Shiny")
  shiny_app_src <- file.path(index_root, "ShinyApp")
  if (dir.exists(shiny_src)) {
    shiny_dst <- file.path(sum_root, "Shiny")
    if (dir.exists(shiny_dst)) unlink(shiny_dst, recursive = TRUE, force = TRUE)
    ok_sh <- isTRUE(file.copy(shiny_src, sum_root, recursive = TRUE, overwrite = TRUE))
    if (isTRUE(ok_sh) && requireNamespace("cli", quietly = TRUE)) {
      cli::cli_alert_success("summary_results: 已同步 Shiny/")
    }
  } else if (dir.exists(shiny_app_src)) {
    shiny_dst <- file.path(sum_root, "ShinyApp")
    if (dir.exists(shiny_dst)) unlink(shiny_dst, recursive = TRUE, force = TRUE)
    ok_sh <- isTRUE(file.copy(shiny_app_src, sum_root, recursive = TRUE, overwrite = TRUE))
    if (isTRUE(ok_sh) && requireNamespace("cli", quietly = TRUE)) {
      cli::cli_alert_success("summary_results: 已同步 ShinyApp/")
    }
  }

  ## 同步后再剥一次库名（防止 copy 带回旧 -NPC 名）
  if (isTRUE(.do_strip)) {
    tryCatch(
      pub_strip_db_tags_from_delivery(sum_root, config = config),
      error = function(e) NULL
    )
  }

  ## 汇总只留主文/必要补充：剔除 ML panel、Prognosis 校准/DCA、重复 LASSO、单层 KM
  ## 必须传 config：发病 NHANES 不得按 ML 默认删 Boxplot/S2 ROC（COPD MCMI 2026-11）
  if (dir.exists(fig_dst)) {
    if (!exists("incidence_batch_purge_non_delivery_figures", mode = "function")) {
      .ml_src("R/incidence_dual_batch_runner.R")
    }
    if (exists("incidence_batch_purge_non_delivery_figures", mode = "function")) {
      tryCatch(
        incidence_batch_purge_non_delivery_figures(fig_dst, config = config),
        error = function(e) {
          if (requireNamespace("cli", quietly = TRUE)) {
            cli::cli_alert_warning("summary_results 图清理跳过: {e$message}")
          }
        }
      )
    }
  }

  if (dir.exists(fig_dst) && exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(
      pub_figure_ensure_formats(fig_dst, config = config),
      error = function(e) NULL
    )
  }
  ## ensure_formats 可能从旧根再生成冗余 panel → 再清一次
  if (dir.exists(fig_dst) &&
      exists("incidence_batch_purge_non_delivery_figures", mode = "function")) {
    tryCatch(
      incidence_batch_purge_non_delivery_figures(fig_dst, config = config),
      error = function(e) NULL
    )
  }

  ## 保留指标根已有中期 PDF
  mid_src <- list.files(index_root, pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE)
  mid_src <- c(mid_src, list.files(index_root, pattern = "(?i)midterm.*\\.pdf$", full.names = TRUE))
  for (f in unique(mid_src)) {
    if (file.exists(f)) {
      file.copy(f, file.path(sum_root, basename(f)), overwrite = TRUE)
    }
  }

  ## Methods + 软件版本（交付白名单）
  if (isTRUE(write_methods) && !isTRUE(figures_tables_only)) {
    if (is.null(methods_lines) || !length(methods_lines)) {
      methods_lines <- ml_index_methods_statistical_lines(config)
    }
    md_path <- file.path(sum_root, "Methods_statistical_analysis.md")
    writeLines(as.character(methods_lines), md_path, useBytes = TRUE)
    if (exists("pub_write_software_versions", mode = "function")) {
      tryCatch(
        pub_write_software_versions(sum_root, project_root = NULL, config = config),
        error = function(e) NULL
      )
    }
    if (exists("pub_write_methods_software_section", mode = "function")) {
      st <- tolower(trimws(as.character((config$project %||% list())$study_type %||% "")[1L]))
      is_tcf_soft <- isTRUE((config$ml_tcf_sklearn_rscv %||% list())$enable) ||
        identical(tolower(as.character((config$methods %||% list())$kind %||% "")[1L]), "tcf")
      roles <- if (isTRUE(is_tcf_soft)) {
        c(
          mice = "Multiple imputation (logistic_mi / MICE; train-fit)",
          ggplot2 = "Publication figures",
          patchwork = "Multi-panel layout",
          openxlsx = "SCI three-line tables",
          pROC = "ROC helpers (where used)",
          dplyr = "Data wrangling"
        )
      } else if (identical(st, "prognosis")) {
        c(
          mice = "Multiple imputation (m=5; Rubin pool for Cox)",
          survival = "Cox proportional hazards / Kaplan-Meier",
          glmnet = "LASSO-Cox / penalized Cox",
          xgboost = "XGBoost-Cox",
          randomForestSRC = "Random survival forest",
          rms = "Restricted cubic splines",
          pROC = "Time-dependent ROC / AUC",
          forestploter = "Subgroup forest plots",
          ggplot2 = "Publication figures",
          patchwork = "Multi-panel layout",
          openxlsx = "SCI three-line tables",
          car = "Variance inflation factors"
        )
      } else {
        mi_m <- suppressWarnings(as.integer((config$imputation %||% list())$m %||% 5L)[1L])
        mice_lab <- if (is.finite(mi_m) && mi_m < 2L) {
          "Single imputation by chained equations (one completed dataset)"
        } else {
          "Multiple imputation (Rubin pool for regression when m >= 2)"
        }
        roles_inc <- c(
          mice = mice_lab,
          survey = "NHANES complex survey design",
          rms = "Restricted cubic splines",
          pROC = "ROC / AUC / DeLong",
          forestploter = "Subgroup forest plots",
          ggplot2 = "Publication figures",
          patchwork = "Multi-panel layout",
          openxlsx = "SCI three-line tables",
          car = "Variance inflation factors"
        )
        pipe_blocks <- as.character((config$pipeline %||% list())$blocks %||% character(0))
        if (any(grepl("lasso|glmnet", pipe_blocks, ignore.case = TRUE))) {
          roles_inc <- c(roles_inc, glmnet = "LASSO / elastic net")
        }
        roles_inc
      }
      ## 非 NHANES 课题去掉 survey 角色
      db <- toupper(as.character((config$project %||% list())$database %||% "")[1L])
      if (!identical(db, "NHANES")) roles <- roles[names(roles) != "survey"]
      soft_tmp <- tempfile(fileext = ".md")
      tryCatch(
        {
          pub_write_methods_software_section(
            out_path = soft_tmp,
            roles = roles,
            extra_pkgs = names(roles),
            append_to = md_path
          )
          if (file.exists(soft_tmp)) unlink(soft_tmp)
          sec <- file.path(sum_root, "Methods_software_section.md")
          if (file.exists(sec)) unlink(sec)
        },
        error = function(e) NULL
      )
    }
  }

  ## 白名单修剪
  if (!exists("pub_prune_delivery_root", mode = "function")) {
    .ml_src("R/pub_delivery_prune.R")
  }
  if (exists("pub_delivery_normalize_fig_tab_dirs", mode = "function")) {
    tryCatch(pub_delivery_normalize_fig_tab_dirs(sum_root), error = function(e) NULL)
  }
  if (exists("pub_delivery_clean_tables_xlsx_only", mode = "function")) {
    tryCatch(pub_delivery_clean_tables_xlsx_only(sum_root), error = function(e) NULL)
  }
  ## 展示层 scrub：禁下划线 + 禁中文表 + image_information（引擎级，全指标）
  if (!exists("pub_delivery_scrub_display", mode = "function") &&
      !exists("pub_delivery_scrub_tables_underscores", mode = "function")) {
    .ml_src("R/pub_delivery_prune.R")
  }
  if (!exists("pub_xlsx_scrub_underscores_dir", mode = "function")) {
    .ml_src("R/pub_xlsx_surgical.R")
  }
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(
      pub_delivery_scrub_display(sum_root),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results display scrub: {e$message}")
        }
      }
    )
  } else if (exists("pub_delivery_scrub_tables_underscores", mode = "function")) {
    tryCatch(
      pub_delivery_scrub_tables_underscores(sum_root),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results underscore scrub: {e$message}")
        }
      }
    )
  }
  ## 全项目默认：Data/ + 项目信息.md 进 summary_results
  if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
    .ix_root <- dirname(sum_root)
    .proj_root <- dirname(dirname(.ix_root))
    tryCatch(
      pub_delivery_ensure_project_assets(sum_root, project_root = .proj_root),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results project assets: {e$message}")
        }
      }
    )
  }
  ## 自动中期：必须落在 summary_results/ 根目录（禁止只写 reports/）
  .mid_src <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "."),
    "R", "ml_dual_midterm.R"
  )
  if (!file.exists(.mid_src)) {
    .mid_src <- file.path(getwd(), "R", "ml_dual_midterm.R")
  }
  if (file.exists(.mid_src) && !exists("ml_dual_write_midterm_report", mode = "function")) {
    try(source(.mid_src, local = FALSE), silent = TRUE)
  }
  if (exists("ml_dual_midterm_enabled", mode = "function") &&
      isTRUE(ml_dual_midterm_enabled(config)) &&
      exists("ml_dual_write_midterm_report", mode = "function")) {
    .ix_nm <- basename(index_root)
    .ix_nm <- sub("^\u3010success\u3011", "", .ix_nm)
    .ix_nm <- sub("^【success】", "", .ix_nm)
    .already <- length(list.files(sum_root, pattern = "\u4e2d\u671f.*\\.pdf$", ignore.case = TRUE)) > 0L
    if (!isTRUE(.already)) {
      tryCatch(
        ml_dual_write_midterm_report(
          sum_root,
          config = config,
          index_name = .ix_nm,
          client = (config$project %||% list())$client %||%
            config$midterm_client %||% NULL,
          outcome_lab = (config$project %||% list())$disease %||%
            config$disease %||% NULL,
          no_date = isTRUE((config$pub %||% list())$midterm_no_date %||% TRUE)
        ),
        error = function(e) {
          if (requireNamespace("cli", quietly = TRUE)) {
            cli::cli_alert_warning("summary_results midterm: {e$message}")
          }
        }
      )
    }
  }
  if (exists("pub_prune_delivery_root", mode = "function")) {
    tryCatch(
      pub_prune_delivery_root(
        sum_root,
        dry_run = FALSE,
        figures_tables_only = isTRUE(figures_tables_only)
      ),
      error = function(e) {
        if (requireNamespace("cli", quietly = TRUE)) {
          cli::cli_alert_warning("summary_results prune: {e$message}")
        }
      }
    )
  } else if (isTRUE(figures_tables_only)) {
    ents <- list.files(sum_root, all.files = TRUE, no.. = TRUE)
    for (nm in setdiff(ents, c("Figures", "Tables"))) {
      unlink(file.path(sum_root, nm), recursive = TRUE, force = TRUE)
    }
  }

  n_tab <- length(list.files(tab_dst, pattern = "\\.xlsx$", ignore.case = TRUE))
  n_pdf <- length(list.files(file.path(fig_dst, "pdf"), pattern = "\\.pdf$", ignore.case = TRUE))
  has_md <- file.exists(file.path(sum_root, "Methods_statistical_analysis.md"))
  has_soft <- file.exists(file.path(sum_root, "Methods_software_versions.txt"))
  if (requireNamespace("cli", quietly = TRUE)) {
    cli::cli_alert_success(
      paste0(
        "指标 summary_results: ", sum_root,
        "（Tables xlsx=", n_tab, ", Figures pdf=", n_pdf,
        ", Methods=", has_md, ", software=", has_soft, "）"
      )
    )
  }
  if (n_tab < 1L || n_pdf < 1L) {
    warning(
      "ml_finalize_index_summary_results: 表或图为空 (xlsx=", n_tab, ", pdf=", n_pdf, ")",
      call. = FALSE
    )
  }
  invisible(sum_root)
}

#' finalize 挂点：从 config + ix 定位指标根并写 summary_results
ml_batch_finalize_index_summary_results <- function(root, config, ix) {
  if (!isTRUE(ml_index_summary_results_enabled(config))) {
    return(invisible(NULL))
  }
  index_root <- if (exists("incidence_batch_index_output_root", mode = "function")) {
    incidence_batch_index_output_root(config, ix)
  } else {
    file.path(root, "by_index", as.character(ix)[1L])
  }
  if (!is_absolute_path(index_root)) {
    index_root <- file.path(root, index_root)
  }
  if (!dir.exists(index_root)) {
    ## success 改名后
    alt <- file.path(
      dirname(index_root),
      paste0("\u3010success\u3011", as.character(ix)[1L])
    )
    if (dir.exists(alt)) index_root <- alt
  }
  if (!exists("export_pub_figures", mode = "function") &&
      !exists("pub_figure_ensure_formats", mode = "function")) {
    eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = root)
    pf <- file.path(eng, "R", "pub_figure_export.R")
    if (file.exists(pf)) source(pf, local = FALSE)
  }
  ml_finalize_index_summary_results(index_root, config = config)
}
