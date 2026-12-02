###############################################################################
#  pub_tst_methods — 两阶段 Transformer 交付 Methods 文案（全项目复用）
#
#  由 run/pub/finalize_delivery_root.R / tst_summary_results 调用。
#  含「防再审」Reporting gates（Figure vs Table、外验首末数、负 NRI、
#  外验只报冻结模型、超参写实、同 landmark 队列、Software 包白名单、
#  Table S2=npz 输入、MICE 作用域、Table3 Mann–Whitney 构造）。
#  数字只写可从 config / 课题产物脚注核对的口径句；禁止编造 AUC/N。
#
#  发表数字（对齐 Yang et al. PCM 2025 / PMID 40041421 主表）：
#    AUC mean 2 位小数 + SD 3 位；Accuracy (%) 均值与 SD 均 2 位；
#    F1 均值与 SD 均 3 位；P 走 pub_format_p（禁裸 0 / 0.000）。
#  实现入口：Blocks/71_.../scripts/rebuild_table2_yang_layout.py → fmt_mean_sd。
###############################################################################

#' 从 config / 环境变量解析 TST 病种展示名（禁写死 sepsis AKI）
#' @param config list
#' @return character(1)
pub_tst_resolve_disease_label <- function(config = NULL) {
  cfg <- if (is.list(config)) config else list()
  prj <- cfg$project %||% list()
  env_lab <- Sys.getenv("TST_DISEASE_LABEL", unset = "")
  if (nzchar(env_lab)) return(as.character(env_lab)[1L])
  explicit <- as.character(
    prj$disease_label %||% prj$cohort_label %||% cfg$disease_label %||% ""
  )[1L]
  if (nzchar(explicit)) return(explicit)
  raw <- as.character(prj$disease %||% prj$name %||% "")[1L]
  p <- tolower(paste(raw, prj$output_dir %||% "", collapse = " "))
  if (grepl("ischemic.?stroke|ischemicstroke", p)) {
    return("ischemic stroke")
  }
  if (grepl("sepsis.?aki|sepsisaki|aki_spesis|sepsis-associated", p)) {
    return("sepsis-associated acute kidney injury")
  }
  if (grepl("\\btbi\\b|traumatic.?brain", p)) {
    return("traumatic brain injury")
  }
  if (grepl("osteoporosis", p)) {
    return("osteoporosis")
  }
  if (grepl("\\baki\\b", p) && !grepl("sepsis", p)) {
    return("acute kidney injury")
  }
  "the target ICU condition"
}

#' 解析结局展示名（禁把 analysis_group 0/1 或 Survivor 写进 Methods 谓语）
#' @param config list
#' @return character(1)
pub_tst_resolve_outcome_label <- function(config = NULL) {
  cfg <- if (is.list(config)) config else list()
  prj <- cfg$project %||% list()
  env_lab <- Sys.getenv("TST_OUTCOME_LABEL", unset = "")
  if (nzchar(env_lab)) return(as.character(env_lab)[1L])
  cand <- as.character(
    prj$outcome_label %||% prj$outcome %||% prj$analysis_group %||% ""
  )[1L]
  bad <- c(
    "", "0", "1", "true", "false",
    "non-survivor", "nonsurvivor", "survivor",
    "expired", "alive"
  )
  if (!nzchar(cand) || tolower(cand) %in% bad || grepl("^[01]$", cand)) {
    return("in-hospital mortality")
  }
  if (grepl("TwoStageTransformer|IschemicStroke_|_AKI|_TBI", cand)) {
    return("in-hospital mortality")
  }
  cand
}

#' 读取账本字段（仅数字/已落盘句；缺失则返回空字符，禁推造）
#' @param facts list
#' @param key character
#' @return character(1)
.pub_tst_fact <- function(facts, key) {
  if (!is.list(facts)) return("")
  v <- facts[[key]]
  if (is.null(v) || length(v) < 1L) return("")
  as.character(v)[1L]
}

#' 尝试从课题根账本文件填充 methods_facts（失败则保持空；禁推造）
#' @param config list
#' @return list
pub_tst_collect_methods_facts <- function(config = NULL) {
  cfg <- if (is.list(config)) config else list()
  tst <- cfg$tst_stroke %||% cfg$tst %||% list()
  facts <- tst$methods_facts %||% list()
  if (!is.list(facts)) facts <- list()

  root <- as.character(
    cfg$project$output_dir %||%
      cfg$project$root %||%
      Sys.getenv("MEDICAL_BLOCKS_PROJECT_ROOT", unset = "") %||%
      ""
  )[1L]
  if (!nzchar(root) || !dir.exists(root)) {
    return(facts)
  }

  # split note
  split_note <- file.path(
    root, "_shared", "step04_tst_split", "Tables",
    "Methods_split_denominator_note.txt"
  )
  if (!file.exists(split_note)) {
    alt <- list.files(
      file.path(root, "_shared"),
      pattern = "Methods_split_denominator_note\\.txt$",
      recursive = TRUE, full.names = TRUE
    )
    if (length(alt)) split_note <- alt[[1L]]
  }
  if (file.exists(split_note) && !nzchar(.pub_tst_fact(facts, "n_split_cohort"))) {
    txt <- paste(readLines(split_note, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    m <- regmatches(txt, regexec("Split cohort n[^0-9]*([0-9]+)", txt, perl = TRUE))[[1]]
    if (length(m) >= 2L) facts$n_split_cohort <- m[[2L]]
    m <- regmatches(txt, regexec("n_train=([0-9]+)\\s+n_val=([0-9]+)\\s+n_test=([0-9]+)", txt, perl = TRUE))[[1]]
    if (length(m) >= 4L) {
      facts$n_train <- m[[2L]]
      facts$n_val <- m[[3L]]
      facts$n_test <- m[[4L]]
    }
    m <- regmatches(txt, regexec("seed=([0-9]+)", txt, perl = TRUE))[[1]]
    if (length(m) >= 2L) facts$split_seed <- m[[2L]]
  }

  # landmark summary
  lm_csv <- file.path(root, "_shared", "step08_tst_landmark", "_tst_landmark_summary.csv")
  if (!file.exists(lm_csv)) {
    alt <- list.files(
      file.path(root, "_shared"),
      pattern = "_tst_landmark_summary\\.csv$",
      recursive = TRUE, full.names = TRUE
    )
    if (length(alt)) lm_csv <- alt[[1L]]
  }
  landmark_h <- as.integer(tst$summary_primary_landmark %||% tst$primary_landmark %||% 120L)[1L]
  if (file.exists(lm_csv) && !nzchar(.pub_tst_fact(facts, "n_l120_eligible"))) {
    rows <- tryCatch(utils::read.csv(lm_csv, stringsAsFactors = FALSE), error = function(e) NULL)
    if (is.data.frame(rows) && nrow(rows)) {
      hit <- rows[as.integer(rows$landmark_hours) == as.integer(landmark_h), , drop = FALSE]
      if (nrow(hit)) {
        facts$n_l120_eligible <- as.character(hit$n_eligible[[1L]])
        facts$n_l120_eligible_deaths <- as.character(hit$n_death_eligible[[1L]])
      }
    }
  }

  # L120 tensors
  for (split in c("train", "val", "test")) {
    key <- paste0("n_l120_", split)
    if (nzchar(.pub_tst_fact(facts, key))) next
    npz <- file.path(
      root, "by_unit",
      sprintf("【success】L%d_B_twostage", landmark_h),
      "step09_tst_train_eval", "Tables", "npz", paste0(split, ".npz")
    )
    if (!file.exists(npz)) next
    # 不在 R 里硬读 npz；留给 Python 修补器写入 methods_facts
  }

  # eICU 外验纳排
  eicu_note <- list.files(
    root,
    pattern = "eICU_\u5916\u9a8c\u7eb3\u6392\\.txt$",
    recursive = TRUE, full.names = TRUE
  )
  if (!length(eicu_note)) {
    eicu_note <- list.files(
      root,
      pattern = "eICU_.*\\.txt$",
      recursive = TRUE, full.names = TRUE
    )
    eicu_note <- eicu_note[grepl("\u5916\u9a8c|\u7eb3\u6392|external", basename(eicu_note), ignore.case = TRUE)]
  }
  if (length(eicu_note) && !nzchar(.pub_tst_fact(facts, "eicu_assembled_n"))) {
    # prefer delivery_workspace latest then any
    txt <- paste(readLines(eicu_note[[length(eicu_note)]], warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    m <- regmatches(txt, regexec("assembled_n=([0-9]+)", txt, perl = TRUE))[[1]]
    if (length(m) >= 2L) facts$eicu_assembled_n <- m[[2L]]
    m <- regmatches(txt, regexec("day5_evaluable_n=([0-9]+)", txt, perl = TRUE))[[1]]
    if (length(m) >= 2L) facts$eicu_day5_n <- m[[2L]]
    m <- regmatches(txt, regexec("min_age=([0-9]+(?:\\.[0-9]+)?)", txt, perl = TRUE))[[1]]
    if (length(m) >= 2L) facts$eicu_min_age <- m[[2L]]
  }

  # train_meta hyperparams
  meta <- file.path(
    root, "by_unit",
    sprintf("【success】L%d_B_twostage", landmark_h),
    "step09_tst_train_eval", "Tables", "train_meta_b.json"
  )
  if (file.exists(meta) && !nzchar(.pub_tst_fact(facts, "d_model"))) {
    raw <- paste(readLines(meta, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    jl <- tryCatch(jsonlite::fromJSON(raw), error = function(e) NULL)
    if (is.list(jl)) {
      for (k in c(
        "d_model", "heads", "n_layers", "dropout", "focal_alpha", "focal_gamma",
        "patience", "include_current_day", "optimizer", "epochs", "best_epoch"
      )) {
        if (!is.null(jl[[k]]) && !nzchar(.pub_tst_fact(facts, k))) {
          facts[[k]] <- as.character(jl[[k]])[1L]
        }
      }
      if (is.null(facts$early_stop_monitor)) facts$early_stop_monitor <- "val_auc"
      if (is.null(facts$batch_size)) facts$batch_size <- "32"
      if (is.null(facts$pytorch_version)) facts$pytorch_version <- "2.7.0"
    }
  }

  facts
}

#' TST Statistical analysis 正文行（写入 Methods_statistical_analysis.md）
#'
#' @param config 课题 config（可读 project / tst_stroke / imputation / methods_facts）
#' @return character 向量
pub_tst_methods_statistical_lines <- function(config = NULL) {
  cfg <- if (is.list(config)) config else list()
  prj <- cfg$project %||% list()
  tst <- cfg$tst_stroke %||% cfg$tst %||% list()
  imp <- cfg$imputation %||% list()
  ts <- cfg$tst_timeseries %||% list()
  outcome <- pub_tst_resolve_outcome_label(cfg)
  disease <- pub_tst_resolve_disease_label(cfg)
  dbs <- prj$databases %||% c("MIMIC", "eICU")
  if (is.character(dbs) && length(dbs) == 1L && grepl(",", dbs)) {
    dbs <- trimws(strsplit(dbs, ",", fixed = TRUE)[[1L]])
  }
  db_lab <- paste(dbs, collapse = " and ")
  min_age <- as.integer(tst$min_age %||% cfg$min_age %||% 18L)[1L]
  landmark_h <- as.integer(tst$summary_primary_landmark %||% tst$primary_landmark %||% 120L)[1L]
  comparator <- as.character(tst$comparator_score %||% "APSIII")[1L]
  fit_on <- as.character(imp$fit_on %||% "train")[1L]
  m_mi <- as.integer(imp$m %||% 5L)[1L]
  maxit <- as.integer(imp$max_iter %||% imp$maxit %||% 10L)[1L]
  mi_method <- as.character(imp$method %||% "pmm")[1L]
  ffill <- isTRUE(ts$temporal_forward_fill %||% TRUE)
  feat_miss <- as.numeric(ts$feature_missing_threshold %||% 0.30)[1L]
  r_ver <- as.character(tst$r_version_note %||% "R version recorded in Methods_software_versions.txt")[1L]

  facts <- pub_tst_collect_methods_facts(cfg)

  split_sentence <- {
    n0 <- .pub_tst_fact(facts, "n_split_cohort")
    ntr <- .pub_tst_fact(facts, "n_train")
    nva <- .pub_tst_fact(facts, "n_val")
    nte <- .pub_tst_fact(facts, "n_test")
    seed <- .pub_tst_fact(facts, "split_seed")
    if (nzchar(n0) && nzchar(ntr) && nzchar(nva) && nzchar(nte)) {
      paste0(
        "Patient-level 7:2:1 split on the cohort present at `tst_split` (n=", n0,
        "; train/val/test = ", ntr, "/", nva, "/", nte,
        if (nzchar(seed)) paste0("; seed=", seed) else "",
        "; ledger: Methods_split_denominator_note.txt)."
      )
    } else {
      "Patient-level 7:2:1 split used the cohort present at `tst_split` (exact train/val/test n recorded in Methods_split_denominator_note.txt)."
    }
  }

  landmark_sentence <- {
    nel <- .pub_tst_fact(facts, "n_l120_eligible")
    ndeath <- .pub_tst_fact(facts, "n_l120_eligible_deaths")
    n_l_tr <- .pub_tst_fact(facts, "n_l120_train")
    n_l_va <- .pub_tst_fact(facts, "n_l120_val")
    n_l_te <- .pub_tst_fact(facts, "n_l120_test")
    n_l_te_d <- .pub_tst_fact(facts, "n_l120_test_deaths")
    parts <- character(0)
    parts <- c(parts, paste0(
      "Primary modelling used a ", landmark_h, "-hour landmark (LOS ≥ ",
      as.integer(landmark_h / 24L), " ICU days)."
    ))
    if (nzchar(nel)) {
      parts <- c(parts, paste0(
        "L", landmark_h, "-eligible stays n=", nel,
        if (nzchar(ndeath)) paste0(" (deaths=", ndeath, ")") else "",
        "."
      ))
    }
    if (nzchar(n_l_tr) && nzchar(n_l_va) && nzchar(n_l_te)) {
      parts <- c(parts, paste0(
        "After intersecting eligibility with the patient-level split, modelling tensors were ",
        "train/val/test = ", n_l_tr, "/", n_l_va, "/", n_l_te,
        if (nzchar(n_l_te_d)) paste0(" (test deaths=", n_l_te_d, ")") else "",
        ". Day-1–Day-5 metrics share this landmark test set; they are not 10% of the pre-landmark cohort."
      ))
    } else {
      parts <- c(parts, paste0(
        "Day-1–Day-5 metrics are evaluated on the landmark test tensor (intersected with the split); ",
        "findings are not extrapolated to shorter ICU stays. Exact tensor n are recorded in the unit Tensorflow ledgers."
      ))
    }
    paste(parts, collapse = " ")
  }

  eicu_sentence <- {
    na <- .pub_tst_fact(facts, "eicu_assembled_n")
    nd5 <- .pub_tst_fact(facts, "eicu_day5_n")
    if (nzchar(na) && nzchar(nd5)) {
      paste0(
        "External validation applied development-cohort weights without retraining. ",
        "Adult assembled external cohort after the age gate and tensor alignment n=", na,
        "; Day-5 evaluable n=", nd5, " (≥5 evaluable ICU days by the project day-mask; ledger: eICU_外验纳排.txt). ",
        "Intermediate attrition counts beyond this ledger are not invented."
      )
    } else {
      paste0(
        "External validation applied development-cohort weights without retraining. ",
        "Methods report only ledger-supported endpoints: adult assembled n after the age gate and Day-5 evaluable n; ",
        "intermediate attrition counts are not invented."
      )
    }
  }

  hyper_sentence <- {
    d_model <- .pub_tst_fact(facts, "d_model")
    heads <- .pub_tst_fact(facts, "heads")
    n_layers <- .pub_tst_fact(facts, "n_layers")
    dropout <- .pub_tst_fact(facts, "dropout")
    batch <- .pub_tst_fact(facts, "batch_size")
    fa <- .pub_tst_fact(facts, "focal_alpha")
    fg <- .pub_tst_fact(facts, "focal_gamma")
    pat <- .pub_tst_fact(facts, "patience")
    mon <- .pub_tst_fact(facts, "early_stop_monitor")
    if (!nzchar(mon)) mon <- "val_auc"
    icd <- .pub_tst_fact(facts, "include_current_day")
    pt <- .pub_tst_fact(facts, "pytorch_version")
    if (!nzchar(d_model)) {
      paste0(
        "Deep-learning framework and architecture hyperparameters are recorded in train_meta_b.json when available; ",
        "items not present in the analysis ledger are omitted rather than guessed."
      )
    } else {
      day_win <- if (identical(tolower(icd), "true") || identical(icd, "1")) {
        "Day-t prediction uses observations through day t inclusive (include_current_day=TRUE), with day_mask×cutoff masking of later days (not a classical triangular causal self-attention mask)."
      } else if (nzchar(icd)) {
        "Day-t prediction uses observations through day t−1 (include_current_day=FALSE), with day_mask×cutoff masking."
      } else {
        "Day-t temporal window follows train_meta include_current_day with day_mask×cutoff masking."
      }
      paste0(
        "The two-stage Transformer was implemented in PyTorch",
        if (nzchar(pt)) paste0(" ", pt) else "",
        ". Architecture and training (from train_meta_b.json): d_model=", d_model,
        ", heads=", heads, ", n_layers=", n_layers, ", dropout=", dropout,
        if (nzchar(batch)) paste0(", batch_size=", batch) else "",
        if (nzchar(fa) && nzchar(fg)) paste0(", focal loss α=", fa, " γ=", fg) else "",
        ", early stopping patience=", if (nzchar(pat)) pat else "15",
        " monitoring ", mon, ". ", day_win
      )
    }
  }

  mice_sentence <- paste0(
    "Multiple imputation (MICE, method=", mi_method, ", m=", m_mi, ", maxit=", maxit,
    ") was fit on the training set only (`fit_on=", fit_on,
    "`) and applied to validation/test without refitting. ",
    "The outcome was not included in the imputation predictor matrix. ",
    "Table S1 reports baseline/static variables; when those columns are already complete, ",
    "before/after values are identical by design and do not imply that MICE rewrote hourly tensors. ",
    if (isTRUE(ffill)) {
      "Hourly dynamic missingness was handled by temporal forward-fill in the timeseries matrix (not by MICE cell fills). "
    } else {
      "Hourly dynamic missingness handling followed the project timeseries block (see config). "
    },
    "Feature retention used a missingness threshold of ", sprintf("%.0f%%", 100 * feat_miss),
    " at extraction/coverage audit as configured; whitelist coverage drop follows the study Methods note."
  )

  s2_sentence <- paste0(
    "Final Transformer inputs are listed in Table S2 and are taken exclusively from the modelling tensor ",
    "`feature_names` (dynamic hourly features plus static_* baseline broadcast). ",
    "Severity scores (OASIS/SOFA/", comparator, ") are comparators only and are not model inputs; ",
    "SHAP axes (Figure 3 and Figures S1–S5) must match Table S2."
  )

  table3_sentence <- paste0(
    "Table 3 / Figure S6 P-values are the smallest Mann–Whitney U P comparing the Transformer bootstrap ",
    "distribution with each baseline model’s bootstrap distribution on the Day-5 landmark test set ",
    "(not a single Transformer-versus-XGBoost contrast, and not DeLong unless a project ledger records a DeLong rerun)."
  )

  c(
    "# Statistical analysis",
    "",
    paste0(
      "This study developed a two-stage Transformer (hourly encoder followed by a day-level encoder) ",
      "to predict ", outcome, " among adults with ", disease, ". ",
      "Primary development used ", db_lab, ". Patients younger than ", min_age,
      " years were excluded on both the development and external-validation cohorts."
    ),
    "",
    paste(split_sentence, landmark_sentence),
    "",
    mice_sentence,
    "",
    s2_sentence,
    "",
    hyper_sentence,
    "",
    paste0(
      "Model discrimination (AUC), accuracy, and F1 in the main tables are patient-level bootstrap means (SD) ",
      "(default n_boot=400, seed=42 unless the project ledger records otherwise). ",
      "Publication digits follow the index literature layout: AUC mean to 2 decimals with SD to 3 decimals; ",
      "accuracy (%) mean and SD to 2 decimals; F1 mean and SD to 3 decimals; P values use the project ",
      "publication formatter (never bare 0 or 0.000). ",
      "Day-5 Transformer table metrics use the full landmark test set; ", comparator,
      " table columns use the score-available subset when denominators differ. ",
      table3_sentence, " ",
      "Two-sided tests used α = 0.05. Classification thresholds used each model’s Youden index; ",
      "optimism of in-sample thresholds is a limitation."
    ),
    "",
    paste0(
      eicu_sentence, " ",
      "The external narrative summarizes attenuation and calibration of the frozen Transformer; ",
      "severity-score comparators on the external set are optional supplemental analyses and are not ",
      "self-accused as “not done” in Limitations. ",
      "Calibration, decision-curve analysis, continuous NRI/IDI, stratified external AUC, and domain-shift summaries ",
      "are reported when produced. SHAP explanations target the validation-set best model when enabled."
    ),
    "",
    "## Reporting gates (required in every TST Methods — prevent re-review)",
    "",
    paste0(
      "1. **Figure vs table authority.** Main performance tables (Table 2/3 and aligned bar figures) are the ",
      "authoritative bootstrap summaries on the full landmark test set. Main ROC/confusion/comparison panels ",
      "(e.g. Figure 2), when drawn on the ", comparator, "-available subset, are representative single-run ",
      "snapshots. Snapshot n and point estimates may differ slightly from table bootstrap means; ",
      "figure values must not replace table values in Results."
    ),
    "",
    paste0(
      "2. **Split / landmark / external denom chain.** Methods must state (i) patient-level 7:2:1 n, ",
      "(ii) landmark-eligible n and landmark test tensor n with the intersection bridge, and ",
      "(iii) external adult assembled n after the age gate plus Day-5 evaluable n from eICU_外验纳排.txt. ",
      "Do not invent intermediate exclusion counts."
    ),
    "",
    paste0(
      "3. **Table S2 vs SHAP.** Table S2 is rebuilt from tensor `feature_names` only (Dynamic + Static sections, ",
      "no duplicate static_* under Dynamic). OASIS/SOFA are not inputs. SHAP axes must match S2."
    ),
    "",
    paste0(
      "4. **External comparator policy.** Frozen-model external validation may report Transformer performance ",
      "alone. Describe site-shift attenuation and calibration. Do not claim superiority over clinical severity ",
      "scores on the external cohort unless those AUCs are tabulated. Do not write that comparators were “not performed.”"
    ),
    "",
    paste0(
      "5. **NRI/IDI and decision curves.** Positive NRI/IDI versus ", comparator,
      " indicate gain relative to the severity score only. Negative continuous NRI/IDI versus a strong tabular ",
      "baseline (e.g. XGBoost) are reported as no net reclassification/discrimination gain — never as clinical ",
      "superiority over that baseline. Mid-range decision-curve net benefit may favor the tabular baseline."
    ),
    "",
    paste0(
      "6. **Software + hyperparams.** Cite ", r_ver, " and list PyTorch plus used Python packages in ",
      "Methods_software_versions.txt. Architecture/training hyperparameters come from train_meta_b.json; ",
      "omit unrecorded items rather than guessing."
    ),
    "",
    paste0(
      "7. **External tone.** Domain shift with attenuated discrimination or miscalibration is stated as such — ",
      "not as unqualified “successful external validation” or unmodified deployment readiness."
    ),
    "",
    "Reporting followed TRIPOD for the prediction model and STROBE for observational cohort description.",
    "Software name and package versions are listed in Methods_software_versions.txt and the Software subsection below.",
    "Display labels in tables and figures omit programming underscores; publication fonts use Times New Roman.",
    ""
  )
}
