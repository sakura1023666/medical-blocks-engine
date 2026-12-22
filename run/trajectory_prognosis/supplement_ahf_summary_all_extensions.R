#!/usr/bin/env Rscript
# AHF summary_all 补充分析（在现有结果上加表/图，不重提数）
#
#   Rscript run/trajectory_prognosis/supplement_ahf_summary_all_extensions.R
#
# 覆盖：交互 P、按类基线进汇总、增量 C-index/NRI/IDI、7 天死亡、
# CRRT/CKD/DM/入院钠亚组、Fine-Gray、eICU 独立 LCMM BIC 对照。
# 不做：EF / 利尿剂 / 液体（D02 无列）。

suppressPackageStartupMessages({
  options(warn = 1)
  library(dplyr)
  library(survival)
  library(ggplot2)
  library(splines)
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
source("R/firth_cox.R")
source("R/pub_figure_export.R")
source("R/pub_xlsx_surgical.R")

proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
sr <- file.path(proj, "summary_all")
tab_dir <- file.path(sr, "Tables")
fig_pdf <- file.path(sr, "Figures/pdf")
fig_md <- file.path(sr, "Figures/image_information")
internal <- file.path(sr, "_internal")
dir.create(internal, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)

.font <- tryCatch(resolve_plot_font_family(), error = function(e) "Liberation Serif")
.cov <- c("APSIII", "CHARLSON", "Weight", "HR")
.joint_levels <- c(
  "Both class 2 (reference)",
  "eGFR class 1 (Sodium class 2)",
  "Sodium class 1 (any eGFR)"
)

.fmt_hr <- function(hr, lo, hi) {
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return("NE")
  sprintf("%.3f (%.3f, %.3f)", hr, lo, hi)
}
.fmt_p <- function(p) {
  p <- suppressWarnings(as.numeric(p)[1])
  if (length(p) != 1L || is.na(p) || !is.finite(p)) return("—")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}
.fmt_est <- function(x, digits = 3L) {
  if (!is.finite(x)) return("—")
  sprintf(paste0("%.", digits, "f"), x)
}
.fmt_est_p <- function(est, p) {
  ps <- .fmt_p(p)
  if (startsWith(ps, "<") || startsWith(ps, ">")) {
    paste0(.fmt_est(est), " (P", ps, ")")
  } else {
    paste0(.fmt_est(est), " (P = ", ps, ")")
  }
}

.write_tab <- function(df, path, title, footnotes = character()) {
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = path, title = title, df_body = df, footnotes = footnotes
    )
  } else {
    openxlsx::write.xlsx(df, path, overwrite = TRUE)
  }
  invisible(path)
}

.yesno <- function(x) {
  if (is.logical(x)) return(as.integer(x))
  if (is.numeric(x)) return(as.integer(x > 0))
  xl <- tolower(trimws(as.character(x)))
  as.integer(xl %in% c("1", "yes", "y", "true", "t"))
}

.cox_hr_row <- function(fit, term, label, n, events) {
  empty <- data.frame(
    Contrast = label, N = n, Events = events,
    `HR (95% CI)` = "NE", P = "—",
    check.names = FALSE, stringsAsFactors = FALSE
  )
  if (is.null(fit) || !inherits(fit, "coxph")) return(empty)
  sm <- tryCatch(summary(fit)$coefficients, error = function(e) NULL)
  if (is.null(sm) || !is.matrix(sm) && !is.data.frame(sm)) return(empty)
  rn <- rownames(sm)
  hit <- rn[grepl(term, rn, fixed = TRUE)]
  if (!length(hit)) return(empty)
  b <- suppressWarnings(as.numeric(sm[hit[1], "coef"]))
  se <- suppressWarnings(as.numeric(sm[hit[1], "se(coef)"]))
  p <- suppressWarnings(as.numeric(sm[hit[1], "Pr(>|z|)"]))
  if (!is.finite(b) || !is.finite(se) || se > 10 || abs(b) > 20) return(empty)
  data.frame(
    Contrast = label, N = n, Events = events,
    `HR (95% CI)` = .fmt_hr(exp(b), exp(b - 1.96 * se), exp(b + 1.96 * se)),
    P = .fmt_p(p),
    check.names = FALSE, stringsAsFactors = FALSE
  )
}

.fit_cox <- function(df, rhs) {
  fml <- as.formula(paste0("Surv(surv_time, surv_event) ~ ", rhs))
  tryCatch(coxph(fml, data = df, ties = "efron"), error = function(e) NULL)
}

.lr_p <- function(fit0, fit1) {
  if (is.null(fit0) || is.null(fit1)) return(NA_real_)
  an <- tryCatch(anova(fit0, fit1), error = function(e) NULL)
  if (is.null(an)) return(NA_real_)
  pv <- an[["Pr(>|Chi|)"]]
  if (is.null(pv)) pv <- an[["P(>|Chi|)"]]
  suppressWarnings(as.numeric(pv[length(pv)]))
}

.cindex <- function(fit, df) {
  if (is.null(fit)) return(NA_real_)
  tryCatch(as.numeric(concordance(fit, newdata = df)$concordance), error = function(e) {
    tryCatch(as.numeric(summary(fit)$concordance[1]), error = function(e2) NA_real_)
  })
}

# ── 1. 组装 MIMIC / eICU 分析集 ─────────────────────────────────────────────
cli::cli_h1("组装补充分析集")

.cross <- utils::read.csv(file.path(internal, "cross_class_patient_level.csv"),
                          stringsAsFactors = FALSE)
.cross$subject_id <- as.character(.cross$subject_id)

.load_d02 <- function(path) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  d <- e$data_imp
  d$subject_id <- as.character(d$subject_id)
  d
}
.d02_m <- .load_d02(file.path(sr, "Data/mimic/D02_AHF_MIMIC_surv28.RData"))
.d02_e <- .load_d02(file.path(sr, "Data/eicu/D02_AHF_EICU_surv28.RData"))

.extra_cols <- c("CRRT", "CKD", "Diabetes", "is_hosp_dead", "day_of_death",
                 "hosp_day", "hosp_survival_day", "hospital_expire_flag",
                 "icu_los_day", "Age", "Gender")

.mimic <- merge(
  .cross,
  .d02_m[, intersect(names(.d02_m), c("subject_id", .extra_cols)), drop = FALSE],
  by = "subject_id", all.x = TRUE
)
.mimic$db <- "MIMIC"
.mimic$CRRT_bin <- .yesno(.mimic$CRRT)
.mimic$CKD_bin <- .yesno(.mimic$CKD)
.mimic$DM_bin <- .yesno(.mimic$Diabetes)
.mimic$class_Sodium <- factor(.mimic$class_Sodium)
.mimic$class_eGFR <- factor(.mimic$class_eGFR)
.mimic$joint3 <- factor(.mimic$joint3, levels = .joint_levels)

# eICU：Sodium 外验赋值较全；eGFR 外验赋值在 log1p 变换后为 n = 1,440
.asg_s <- utils::read.csv(
  file.path(proj, "by_index/\u3010success\u3011Sodium/eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_Sodium.csv"),
  stringsAsFactors = FALSE
)
.asg_g <- utils::read.csv(
  file.path(proj, "by_index/\u3010success\u3011eGFR/eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_eGFR.csv"),
  stringsAsFactors = FALSE
)
.asg_s$subject_id <- as.character(.asg_s$subject_id)
.asg_g$subject_id <- as.character(.asg_g$subject_id)
.asg_s <- .asg_s[.asg_s$ng == 2 | is.na(.asg_s$ng), , drop = FALSE]
.asg_g <- .asg_g[.asg_g$ng == 2 | is.na(.asg_g$ng), , drop = FALSE]

.eicu_na <- merge(
  .asg_s[, c("subject_id", "trajectory_class")],
  .d02_e[, intersect(names(.d02_e), c("subject_id", "Sodium", "eGFR", "survival_28d",
                                      "survival_time_28d", .cov, .extra_cols)), drop = FALSE],
  by = "subject_id", all.x = TRUE
)
names(.eicu_na)[names(.eicu_na) == "trajectory_class"] <- "class_Sodium"
.eicu_na$class_eGFR <- NA_integer_

.eicu <- merge(
  .asg_s[, c("subject_id", "trajectory_class")],
  .asg_g[, c("subject_id", "trajectory_class")],
  by = "subject_id", suffixes = c("_Sodium", "_eGFR")
)
names(.eicu)[names(.eicu) == "trajectory_class_Sodium"] <- "class_Sodium"
names(.eicu)[names(.eicu) == "trajectory_class_eGFR"] <- "class_eGFR"
.eicu <- merge(
  .eicu,
  .d02_e[, intersect(names(.d02_e), c("subject_id", "Sodium", "eGFR", "survival_28d",
                                      "survival_time_28d", .cov, .extra_cols)), drop = FALSE],
  by = "subject_id", all.x = TRUE
)

.prep_eicu <- function(d) {
  d$db <- "eICU"
  d$surv_event <- as.integer(
    d$survival_28d == 1 | d$survival_28d == "1" |
      tolower(as.character(d$survival_28d)) %in% c("expired", "death", "dead")
  )
  d$surv_time <- as.numeric(d$survival_time_28d)
  d$CRRT_bin <- .yesno(d$CRRT)
  d$CKD_bin <- .yesno(d$CKD)
  d$DM_bin <- .yesno(d$Diabetes)
  d$class_Sodium <- factor(d$class_Sodium)
  if ("class_eGFR" %in% names(d) && any(!is.na(d$class_eGFR))) {
    d$class_eGFR <- factor(d$class_eGFR)
    d$joint3 <- ifelse(
      as.integer(as.character(d$class_Sodium)) == 1L, .joint_levels[3],
      ifelse(as.integer(as.character(d$class_eGFR)) == 1L, .joint_levels[2], .joint_levels[1])
    )
    d$joint3 <- factor(d$joint3, levels = .joint_levels)
  }
  d$Sodium_z <- as.numeric(scale(d$Sodium))
  d$eGFR_z <- as.numeric(scale(d$eGFR))
  d
}
.eicu_na <- .prep_eicu(.eicu_na)
.eicu <- .prep_eicu(.eicu)
# 28 天 Sodium class Cox 与 7 天共用同一指示变量；漏建 clsNa1 会把可估模型误写成 NE
.eicu_na$clsNa1 <- as.integer(as.character(.eicu_na$class_Sodium) == "1")
.eicu$clsNa1 <- as.integer(as.character(.eicu$class_Sodium) == "1")
.mimic$clsNa1 <- as.integer(as.character(.mimic$class_Sodium) == "1")

cli::cli_alert_info(
  "MIMIC n={nrow(.mimic)}; eICU Sodium-assigned n={nrow(.eicu_na)}; eICU Sodium∩eGFR-assigned n={nrow(.eicu)}"
)

# ── 2. 按类基线表晋升进 summary_all ─────────────────────────────────────────
cli::cli_h1("晋升按类基线表 → Table S23–S26")

.promote <- list(
  list(
    src = file.path(proj, "by_index/\u3010success\u3011Sodium/Tables/Table S7-MIMIC. Baseline characteristics by trajectory class (Sodium).xlsx"),
    dst = file.path(tab_dir, "Table S23. Baseline characteristics by Sodium trajectory class in the derivation cohort.xlsx"),
    title = "Table S23. Baseline characteristics by Sodium trajectory class in the derivation cohort"
  ),
  list(
    src = file.path(proj, "by_index/\u3010success\u3011Sodium/Tables/Table S7-eICU. Baseline characteristics by trajectory class (Sodium).xlsx"),
    dst = file.path(tab_dir, "Table S24. Baseline characteristics by Sodium trajectory class in the validation cohort.xlsx"),
    title = "Table S24. Baseline characteristics by Sodium trajectory class in the validation cohort"
  )
)
# S25/S26 must be rebuilt from the locked primary ng = 2 eGFR assignment.
# Copying index Table S10 previously restored a stale 3-class solution.
.s2526 <- system2(
  "Rscript",
  "run/trajectory_prognosis/rebuild_ahf_s25_s26_ng2_baseline.R",
  stdout = TRUE, stderr = TRUE
)
if (!is.null(attr(.s2526, "status")) && attr(.s2526, "status") != 0) {
  stop(paste("S25/S26 ng=2 rebuild:", paste(utils::tail(.s2526, 16), collapse = " | ")))
}
for (.p in .promote) {
  if (!file.exists(.p$src)) {
    cli::cli_alert_warning("缺源表: {.p$src}")
    next
  }
  file.copy(.p$src, .p$dst, overwrite = TRUE)
  tryCatch({
    pub_xlsx_edit_cells(.p$dst, data.frame(row = 1L, col = 1L, value = .p$title, stringsAsFactors = FALSE))
  }, error = function(e) {
    py <- tempfile(fileext = ".py")
    writeLines(c(
      "from openpyxl import load_workbook",
      sprintf("p = %s", deparse(.p$dst)),
      sprintf("t = %s", deparse(.p$title)),
      "wb = load_workbook(p)",
      "ws = wb.active",
      "ws.cell(1, 1).value = t",
      "wb.save(p)"
    ), py)
    system2("python3", py)
    unlink(py)
  })
  cli::cli_alert_success(basename(.p$dst))
}

# 晋升源表可能没有 ng=2 分母脚注；交付表必须写清类别人数与事件数。
.ahf_append_class_footnotes <- function(path, lines) {
  if (!file.exists(path) || !length(lines)) return(invisible(FALSE))
  wb <- openxlsx::loadWorkbook(path)
  sh <- names(wb)[1]
  # skipEmptyRows=FALSE：S23/S24 第 2 行为空，默认读表会少一行并把脚注写到暴露行上。
  dat <- openxlsx::read.xlsx(path, sheet = sh, colNames = FALSE, skipEmptyRows = FALSE)
  labeled <- which(!is.na(dat[[1]]) & nzchar(trimws(as.character(dat[[1]]))))
  last <- if (length(labeled)) max(labeled) else nrow(dat)
  existing <- paste(as.character(dat[[1]]), collapse = "\n")
  add <- lines[!vapply(lines, function(x) grepl(x, existing, fixed = TRUE), logical(1))]
  if (!length(add)) return(invisible(FALSE))
  for (i in seq_along(add)) {
    openxlsx::writeData(wb, sh, add[i], startRow = last + i, startCol = 1, colNames = FALSE)
  }
  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  invisible(TRUE)
}
.ahf_append_class_footnotes(
  file.path(tab_dir, "Table S23. Baseline characteristics by Sodium trajectory class in the derivation cohort.xlsx"),
  c(
    "Baseline by primary JLCM assignment (ng = 2).",
    "Derivation N = 4,763; Class 1 n = 70; Class 2 n = 4,693; primary events = 671.",
    "Continuous variables: median [IQR]; categorical variables: n (%). P from Wilcoxon rank-sum or chi-square / Fisher exact test."
  )
)
.ahf_append_class_footnotes(
  file.path(tab_dir, "Table S24. Baseline characteristics by Sodium trajectory class in the validation cohort.xlsx"),
  c(
    "Baseline by primary JLCM assignment (ng = 2) transferred from the MIMIC discovery model.",
    "Validation N = 1,441; Class 1 n = 20; Class 2 n = 1,421; primary events = 206.",
    "Continuous variables: median [IQR]; categorical variables: n (%). P from Wilcoxon rank-sum or chi-square / Fisher exact test."
  )
)

# ── 3. Sodium × eGFR 交互 ───────────────────────────────────────────────────
cli::cli_h1("Table S27 交互检验")

.mimic$clsNa1 <- as.integer(as.character(.mimic$class_Sodium) == "1")
.mimic$clsEg1 <- as.integer(as.character(.mimic$class_eGFR) == "1")
.rhs_cov <- paste(.cov, collapse = " + ")

.fit_add <- .fit_cox(.mimic, paste0("clsNa1 + clsEg1 + ", .rhs_cov))
.fit_int <- .fit_cox(.mimic, paste0("clsNa1 * clsEg1 + ", .rhs_cov))
.p_int_cls <- .lr_p(.fit_add, .fit_int)

.fit_add_z <- .fit_cox(.mimic, paste0("Sodium_z + eGFR_z + ", .rhs_cov))
.fit_int_z <- .fit_cox(.mimic, paste0("Sodium_z * eGFR_z + ", .rhs_cov))
.p_int_z <- .lr_p(.fit_add_z, .fit_int_z)

# joint3 overall vs eGFR-only among Sodium class 2
.m_s2 <- .mimic[as.character(.mimic$class_Sodium) == "2", , drop = FALSE]
.fit_j <- .fit_cox(.mimic, paste0("joint3 + ", .rhs_cov))
.fit_eg_only <- .fit_cox(.m_s2, paste0("clsEg1 + ", .rhs_cov))

.s27 <- data.frame(
  Test = c(
    "Multiplicative interaction: Sodium class 1 × eGFR class 1 (LR)",
    "Multiplicative interaction: Sodium (per SD) × eGFR (per SD) (LR)",
    "Joint 3-group model (global Wald for joint3)",
    "eGFR class 1 vs class 2 among Sodium class 2"
  ),
  Cohort = "MIMIC derivation",
  N = c(nrow(.mimic), nrow(.mimic), nrow(.mimic), nrow(.m_s2)),
  Events = c(sum(.mimic$surv_event), sum(.mimic$surv_event), sum(.mimic$surv_event), sum(.m_s2$surv_event)),
  Statistic = c(
    .fmt_p(.p_int_cls),
    .fmt_p(.p_int_z),
    {
      if (is.null(.fit_j)) {
        "—"
      } else {
        w <- tryCatch(anova(.fit_j), error = function(e) NULL)
        if (is.null(w)) {
          "—"
        } else {
          ii <- grep("^joint3$", rownames(w))
          if (!length(ii)) ii <- grep("joint3", rownames(w))
          .fmt_p(if (length(ii)) w$`Pr(>|Chi|)`[ii[1]] else NA_real_)
        }
      }
    },
    {
      if (is.null(.fit_eg_only)) {
        "—"
      } else {
        sm <- summary(.fit_eg_only)$coefficients
        .fmt_p(sm[1, "Pr(>|z|)"])
      }
    }
  ),
  Note = c(
    "Nested Cox LR vs additive class indicators + APSIII+CHARLSON+Weight+HR",
    "Nested Cox LR vs additive z-scores + same covariates",
    "Collapsed joint groups used in Table 2/3",
    "eGFR-focused contrast (Sodium class 1 excluded)"
  ),
  stringsAsFactors = FALSE
)
.write_tab(
  .s27,
  file.path(tab_dir, "Table S27. Sodium by eGFR interaction tests in the derivation cohort.xlsx"),
  "Table S27. Sodium by eGFR interaction tests in the derivation cohort",
  footnotes = c(
    "P values from likelihood-ratio tests comparing nested Cox models, or Wald tests as noted.",
    "Covariates: APSIII, CHARLSON, Weight, HR.",
    "Primary endpoint: admission-anchored 28-day in-hospital mortality."
  )
)

# ── 4. 增量判别 C-index / NRI / IDI ─────────────────────────────────────────
cli::cli_h1("Table S28 增量判别")

.disc_one <- function(df, label, mode = c("joint", "sodium")) {
  mode <- match.arg(mode)
  need <- c("surv_time", "surv_event", .cov, "Sodium", "class_Sodium")
  if (mode == "joint") need <- c(need, "eGFR", "class_eGFR", "joint3")
  df <- df[complete.cases(df[, need]), , drop = FALSE]
  df$clsNa1 <- as.integer(as.character(df$class_Sodium) == "1")
  base_rhs <- .rhs_cov
  if (mode == "joint") {
    df$clsEg1 <- as.integer(as.character(df$class_eGFR) == "1")
    m0 <- .fit_cox(df, paste0("Sodium + eGFR + ", base_rhs))
    m1 <- .fit_cox(df, paste0("clsNa1 + clsEg1 + ", base_rhs))
    m2 <- .fit_cox(df, paste0("joint3 + ", base_rhs))
    mm0 <- ~ Sodium + eGFR + APSIII + CHARLSON + Weight + HR
    mm1 <- ~ clsNa1 + clsEg1 + APSIII + CHARLSON + Weight + HR
    lab0 <- "Baseline labs (Sodium + eGFR) + covariates"
    lab1 <- "Trajectory classes (Sodium + eGFR indicators) + covariates"
  } else {
    m0 <- .fit_cox(df, paste0("Sodium + ", base_rhs))
    m1 <- .fit_cox(df, paste0("clsNa1 + ", base_rhs))
    m2 <- NULL
    mm0 <- ~ Sodium + APSIII + CHARLSON + Weight + HR
    mm1 <- ~ clsNa1 + APSIII + CHARLSON + Weight + HR
    lab0 <- "Baseline Sodium + covariates"
    lab1 <- "Sodium trajectory class + covariates"
  }
  c0 <- .cindex(m0, df)
  c1 <- .cindex(m1, df)
  c2 <- if (is.null(m2)) NA_real_ else .cindex(m2, df)

  nri_idi <- list(nri = NA_real_, idi = NA_real_, nri_p = NA_real_, idi_p = NA_real_)
  if (requireNamespace("survIDINRI", quietly = TRUE) && !is.null(m0) && !is.null(m1) && nrow(df) >= 80) {
    indata <- as.matrix(df[, c("surv_time", "surv_event")])
    covs0 <- model.matrix(mm0, data = df)[, -1, drop = FALSE]
    covs1 <- model.matrix(mm1, data = df)[, -1, drop = FALSE]
    res <- tryCatch(
      survIDINRI::IDI.INF(indata, covs0, covs1, t0 = 28, npert = 200, seed1 = 20261210),
      error = function(e) {
        cli::cli_alert_warning("{label} IDI.INF 失败: {e$message}")
        NULL
      }
    )
    if (!is.null(res)) {
      # survIDINRI: m1=IDI, m2=NRI/TXI, m3=median; vector = est, lo, hi, p
      if (!is.null(res$m1)) {
        nri_idi$idi <- suppressWarnings(as.numeric(res$m1[1]))
        nri_idi$idi_p <- suppressWarnings(as.numeric(res$m1[4]))
      }
      if (!is.null(res$m2)) {
        nri_idi$nri <- suppressWarnings(as.numeric(res$m2[1]))
        nri_idi$nri_p <- suppressWarnings(as.numeric(res$m2[4]))
      }
    }
  }

  rows <- rbind(
    data.frame(
      Cohort = label, N = nrow(df), Model = lab0,
      `C-index` = .fmt_est(c0), `ΔC vs labs` = "Ref",
      `NRI (t=28d)` = "Ref", `IDI (t=28d)` = "Ref",
      check.names = FALSE, stringsAsFactors = FALSE
    ),
    data.frame(
      Cohort = label, N = nrow(df), Model = lab1,
      `C-index` = .fmt_est(c1),
      `ΔC vs labs` = .fmt_est(c1 - c0),
      `NRI (t=28d)` = .fmt_est_p(nri_idi$nri, nri_idi$nri_p),
      `IDI (t=28d)` = .fmt_est_p(nri_idi$idi, nri_idi$idi_p),
      check.names = FALSE, stringsAsFactors = FALSE
    )
  )
  if (!is.null(m2)) {
    rows <- rbind(rows, data.frame(
      Cohort = label, N = nrow(df), Model = "Collapsed joint 3 groups + covariates",
      `C-index` = .fmt_est(c2),
      `ΔC vs labs` = .fmt_est(c2 - c0),
      `NRI (t=28d)` = "—", `IDI (t=28d)` = "—",
      check.names = FALSE, stringsAsFactors = FALSE
    ))
  }
  rows
}

.s28 <- rbind(
  .disc_one(.mimic, "MIMIC derivation", "joint"),
  .disc_one(.eicu_na, "eICU validation (Sodium class)", "sodium"),
  .disc_one(.eicu, "eICU validation (Sodium∩eGFR assigned)", "joint")
)
.write_tab(
  .s28,
  file.path(tab_dir, "Table S28. Incremental discrimination of trajectory classes versus baseline labs.xlsx"),
  "Table S28. Incremental discrimination of trajectory classes versus baseline labs",
  footnotes = c(
    "C-index from Cox models; covariates APSIII, CHARLSON, Weight, HR.",
    "NRI/IDI at t = 28 days from survIDINRI::IDI.INF (200 perturbations).",
    "eICU Sodium-class rows are complete cases for Sodium and covariates APSIII, CHARLSON, Weight, and HR (n = 1,269 of 1,441 assigned stays). eICU joint rows require both class assignments and the same complete covariates (n = 1,267 of 1,439 jointly assigned stays).",
    "Collapsed joint model reported for C-index only when both class assignments exist."
  )
)

# ── 5. 亚组 + CRRT ──────────────────────────────────────────────────────────
cli::cli_h1("Table S29 / Figure S8 亚组")

.na_tert <- function(x) {
  qs <- quantile(x, c(1 / 3, 2 / 3), na.rm = TRUE)
  cut(x, breaks = c(-Inf, qs[1], qs[2], Inf),
      labels = c("Admission Sodium T1", "Admission Sodium T2", "Admission Sodium T3"),
      include.lowest = TRUE)
}
.mimic$Na_tert <- .na_tert(.mimic$Sodium)
.eicu$Na_tert <- .na_tert(.eicu$Sodium)

.cox_complete <- function(df, extra = character()) {
  need <- unique(c("surv_time", "surv_event", .cov, extra))
  need <- intersect(need, names(df))
  df[stats::complete.cases(df[, need, drop = FALSE]), , drop = FALSE]
}

.subgroup_rows <- function(df, cohort) {
  out <- list()
  # Overall eGFR class 1 among Sodium class 2; N/Events = Cox complete cases
  d0 <- df[as.character(df$class_Sodium) == "2", , drop = FALSE]
  d0 <- .cox_complete(d0)
  d0$clsEg1 <- as.integer(as.character(d0$class_eGFR) == "1")
  f0 <- .fit_cox(d0, paste0("clsEg1 + ", .rhs_cov))
  out[[length(out) + 1]] <- cbind(
    Cohort = cohort, Subgroup = "Overall (Sodium class 2)", Level = "eGFR class 1 vs 2",
    .cox_hr_row(f0, "clsEg1", "eGFR class 1 vs 2", nrow(d0), sum(d0$surv_event)),
    stringsAsFactors = FALSE
  )

  strata <- list(
    list(name = "CKD", var = "CKD_bin", levels = c(0, 1), labs = c("No", "Yes")),
    list(name = "Diabetes", var = "DM_bin", levels = c(0, 1), labs = c("No", "Yes")),
    list(name = "CRRT", var = "CRRT_bin", levels = c(0, 1), labs = c("No", "Yes")),
    list(name = "Admission Sodium tertile", var = "Na_tert",
         levels = levels(df$Na_tert), labs = levels(df$Na_tert))
  )
  for (st in strata) {
    for (i in seq_along(st$levels)) {
      lv <- st$levels[i]
      lab <- st$labs[i]
      sub <- d0[!is.na(d0[[st$var]]) & d0[[st$var]] == lv, , drop = FALSE]
      extra <- if (identical(st$name, "CRRT")) "CRRT_bin" else character(0)
      sub <- .cox_complete(sub, extra)
      if (nrow(sub) < 30 || sum(sub$surv_event) < 5) {
        out[[length(out) + 1]] <- data.frame(
          Cohort = cohort, Subgroup = st$name, Level = lab,
          Contrast = "eGFR class 1 vs 2", N = nrow(sub), Events = sum(sub$surv_event),
          `HR (95% CI)` = "NE", P = "—",
          check.names = FALSE, stringsAsFactors = FALSE
        )
        next
      }
      sub$clsEg1 <- as.integer(as.character(sub$class_eGFR) == "1")
      # drop CRRT from covariates when stratifying by CRRT
      cov_use <- if (st$name == "CRRT") setdiff(.cov, character(0)) else .cov
      rhs <- paste(c("clsEg1", cov_use), collapse = " + ")
      ff <- .fit_cox(sub, rhs)
      rr <- .cox_hr_row(ff, "clsEg1", "eGFR class 1 vs 2", nrow(sub), sum(sub$surv_event))
      out[[length(out) + 1]] <- cbind(
        Cohort = cohort, Subgroup = st$name, Level = as.character(lab), rr,
        stringsAsFactors = FALSE
      )
    }
  }

  # CRRT-adjusted (not stratified): eGFR class + CRRT + cov
  d0$CRRT_bin <- as.integer(d0$CRRT_bin)
  d_adj <- .cox_complete(d0, "CRRT_bin")
  f_adj <- .fit_cox(d_adj, paste0("clsEg1 + CRRT_bin + ", .rhs_cov))
  out[[length(out) + 1]] <- cbind(
    Cohort = cohort, Subgroup = "CRRT-adjusted model", Level = "All Sodium class 2",
    .cox_hr_row(f_adj, "clsEg1", "eGFR class 1 vs 2 (adj. CRRT)", nrow(d_adj), sum(d_adj$surv_event)),
    stringsAsFactors = FALSE
  )
  # interaction CKD × eGFR class
  d0$CKD_bin <- as.integer(d0$CKD_bin)
  f_add <- .fit_cox(d0, paste0("clsEg1 + CKD_bin + ", .rhs_cov))
  f_ix <- .fit_cox(d0, paste0("clsEg1 * CKD_bin + ", .rhs_cov))
  out[[length(out) + 1]] <- data.frame(
    Cohort = cohort, Subgroup = "Interaction", Level = "eGFR class × CKD",
    Contrast = "LR interaction P", N = nrow(d0), Events = sum(d0$surv_event),
    `HR (95% CI)` = "—", P = .fmt_p(.lr_p(f_add, f_ix)),
    check.names = FALSE, stringsAsFactors = FALSE
  )
  f_add2 <- .fit_cox(d0, paste0("clsEg1 + DM_bin + ", .rhs_cov))
  f_ix2 <- .fit_cox(d0, paste0("clsEg1 * DM_bin + ", .rhs_cov))
  out[[length(out) + 1]] <- data.frame(
    Cohort = cohort, Subgroup = "Interaction", Level = "eGFR class × Diabetes",
    Contrast = "LR interaction P", N = nrow(d0), Events = sum(d0$surv_event),
    `HR (95% CI)` = "—", P = .fmt_p(.lr_p(f_add2, f_ix2)),
    check.names = FALSE, stringsAsFactors = FALSE
  )
  dplyr::bind_rows(out)
}

.s29 <- rbind(
  .subgroup_rows(.mimic, "MIMIC"),
  .subgroup_rows(.eicu, "eICU (Sodium∩eGFR assigned)")
)
.write_tab(
  .s29,
  file.path(tab_dir, "Table S29. Subgroup associations of eGFR class among Sodium class 2.xlsx"),
  "Table S29. Subgroup associations of eGFR class among Sodium class 2",
  footnotes = c(
    "Exposure contrast: eGFR trajectory class 1 vs class 2 among patients assigned Sodium class 2.",
    "Covariates: APSIII, CHARLSON, Weight, HR (CRRT-adjusted row also includes CRRT).",
    "NE = not estimable (sparse events). Interaction P from nested likelihood-ratio tests.",
    "Admission Sodium tertiles cut at cohort-specific 33rd/67th percentiles.",
    "eICU rows use stays with both Sodium and eGFR class assignments. Among Sodium class 2, 1,419 stays were jointly assigned; Cox rows use complete cases for APSIII, CHARLSON, Weight, and HR (n = 1,249; events = 163)."
  )
)

# Forest figure S8 — MIMIC strata with estimable HR
.parse_hr <- function(s) {
  if (is.na(s) || identical(s, "NE") || !nzchar(s)) return(c(NA, NA, NA))
  m <- regmatches(s, regexec("([0-9.]+) \\(([0-9.]+), ([0-9.]+)\\)", s))[[1]]
  if (length(m) < 4) return(c(NA, NA, NA))
  as.numeric(m[2:4])
}
.forest_df <- .s29[.s29$Cohort == "MIMIC" & .s29$`HR (95% CI)` != "NE" &
                     .s29$`HR (95% CI)` != "—" & .s29$Subgroup != "Interaction", ]
.hrv <- t(vapply(.forest_df$`HR (95% CI)`, .parse_hr, numeric(3)))
.forest_df$HR <- .hrv[, 1]
.forest_df$lo <- .hrv[, 2]
.forest_df$hi <- .hrv[, 3]
.forest_df$label <- paste0(.forest_df$Subgroup, ": ", .forest_df$Level)
.forest_df <- .forest_df[is.finite(.forest_df$HR), ]
.forest_df$ord <- seq_len(nrow(.forest_df))

.p_s8 <- ggplot(.forest_df, aes(x = HR, y = reorder(label, -ord))) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey50") +
  geom_errorbarh(aes(xmin = lo, xmax = hi), height = 0.2, colour = "#1f4e79") +
  geom_point(size = 2.2, colour = "#1f4e79") +
  scale_x_log10(breaks = c(0.5, 1, 2, 4, 8)) +
  labs(
    title = "Figure S8. Subgroup HRs for eGFR class 1 vs 2 (MIMIC, Sodium class 2)",
    x = "HR (95% CI), log scale", y = NULL
  ) +
  theme_bw(base_family = .font) +
  theme(
    plot.title = element_text(size = 11, face = "bold"),
    axis.text = element_text(size = 9),
    panel.grid.minor = element_blank()
  )
.s8_path <- file.path(fig_pdf, "Figure S8. Subgroup associations of eGFR class.pdf")
ggsave(.s8_path, .p_s8, width = 9, height = max(4.5, 0.35 * nrow(.forest_df) + 1.5),
       device = grDevices::cairo_pdf, family = .font)
tryCatch(
  pub_figure_write_image_md(
    pdf_path = .s8_path,
    md_dir = fig_md,
    figure_title = "Figure S8. Subgroup associations of eGFR class",
    surface_text = paste0(
      "Forest of covariate-adjusted HRs for eGFR trajectory class 1 versus class 2 ",
      "among MIMIC patients in Sodium class 2, stratified by CKD, diabetes, CRRT, ",
      "and admission Sodium tertile; includes overall and CRRT-adjusted rows. ",
      "Horizontal bars = 95% CI on log scale; vertical dashed line = null (HR = 1)."
    ),
    context = list(
      exposure = "eGFR trajectory class (among Sodium class 2)",
      outcome = "28-day mortality",
      n = sprintf("MIMIC Sodium class 2 subset; see Table S29"),
      grouping = "Subgroup strata",
      database = "MIMIC derivation",
      combined = FALSE
    )
  ),
  error = function(e) {
    writeLines(c(
      "# Figure S8. Subgroup associations of eGFR class",
      "",
      "## 图面说明",
      "MIMIC 中 Sodium class 2 人群内，eGFR class 1 vs 2 的亚组校正 HR 森林图（对应 Table S29）。",
      "",
      "## 分析上下文",
      "- 暴露：eGFR 轨迹类（限 Sodium class 2）",
      "- 结局：入院锚定 28 天院内死亡",
      "- 数据库：MIMIC 推导队列"
    ), file.path(fig_md, "Figure S8. Subgroup associations of eGFR class.md"))
  }
)

# ── 6. 7 天死亡次要结局 ─────────────────────────────────────────────────────
cli::cli_h1("Table S30 / 7 天死亡")

.make_7d <- function(df) {
  d <- df
  # day_of_death available; else use surv_time/event truncated
  t_death <- suppressWarnings(as.numeric(d$day_of_death))
  dead <- .yesno(d$is_hosp_dead)
  if (all(is.na(t_death))) {
    d$surv_time_7 <- pmin(as.numeric(d$surv_time), 7)
    d$surv_event_7 <- as.integer(d$surv_event == 1 & as.numeric(d$surv_time) <= 7)
  } else {
    d$surv_time_7 <- ifelse(dead == 1 & is.finite(t_death), pmin(t_death, 7), pmin(as.numeric(d$surv_time), 7))
    d$surv_event_7 <- as.integer(dead == 1 & is.finite(t_death) & t_death <= 7)
    # fallback if day_of_death missing for some events
    miss <- is.na(d$surv_event_7) | (d$surv_event == 1 & d$surv_event_7 == 0 & as.numeric(d$surv_time) <= 7 & !is.finite(t_death))
    d$surv_event_7[miss] <- as.integer(d$surv_event[miss] == 1 & as.numeric(d$surv_time[miss]) <= 7)
  }
  d$surv_time_7[!is.finite(d$surv_time_7) | d$surv_time_7 <= 0] <- 7
  d
}
.mimic7 <- .make_7d(.mimic)
.eicu7 <- .make_7d(.eicu)

.assoc_7 <- function(df, cohort) {
  d <- df
  d$surv_time <- d$surv_time_7
  d$surv_event <- d$surv_event_7
  d$clsNa1 <- as.integer(as.character(d$class_Sodium) == "1")
  d$clsEg1 <- as.integer(as.character(d$class_eGFR) == "1")
  d <- .cox_complete(d)
  d2 <- d[as.character(d$class_Sodium) == "2", , drop = FALSE]
  rows <- list(
    cbind(Cohort = cohort, Endpoint = "7-day in-hospital death",
          .cox_hr_row(.fit_cox(d, paste0("clsNa1 + ", .rhs_cov)), "clsNa1",
                      "Sodium class 1 vs 2", nrow(d), sum(d$surv_event))),
    cbind(Cohort = cohort, Endpoint = "7-day in-hospital death",
          .cox_hr_row(.fit_cox(d2, paste0("clsEg1 + ", .rhs_cov)), "clsEg1",
                      "eGFR class 1 vs 2 (Sodium class 2)", nrow(d2), sum(d2$surv_event))),
    cbind(Cohort = cohort, Endpoint = "7-day in-hospital death",
          .cox_hr_row(.fit_cox(d, paste0("joint3 + ", .rhs_cov)), "joint3eGFR class 1",
                      "Joint: eGFR class 1 (Sodium class 2)", nrow(d), sum(d$surv_event))),
    cbind(Cohort = cohort, Endpoint = "7-day in-hospital death",
          .cox_hr_row(.fit_cox(d, paste0("joint3 + ", .rhs_cov)), "joint3Sodium class 1",
                      "Joint: Sodium class 1 (any eGFR)", nrow(d), sum(d$surv_event)))
  )
  # also 28d mirror for side-by-side
  d28 <- .cox_complete(df)
  d28$clsNa1 <- as.integer(as.character(d28$class_Sodium) == "1")
  d28$clsEg1 <- as.integer(as.character(d28$class_eGFR) == "1")
  d28b <- d28[as.character(d28$class_Sodium) == "2", , drop = FALSE]
  rows <- c(rows, list(
    cbind(Cohort = cohort, Endpoint = "28-day in-hospital mortality (primary)",
          .cox_hr_row(.fit_cox(d28b, paste0("clsEg1 + ", .rhs_cov)), "clsEg1",
                      "eGFR class 1 vs 2 (Sodium class 2)", nrow(d28b), sum(d28b$surv_event)))
  ))
  dplyr::bind_rows(rows)
}
.eicu7_na <- .make_7d(.eicu_na)
.s30 <- rbind(
  .assoc_7(.mimic7, "MIMIC"),
  # Sodium-focused 7d on larger eICU Sodium set
  {
    d <- .eicu7_na
    d$surv_time <- d$surv_time_7
    d$surv_event <- d$surv_event_7
    d$clsNa1 <- as.integer(as.character(d$class_Sodium) == "1")
    d <- .cox_complete(d)
    d28_na <- .cox_complete(.eicu_na)
    d28_na$clsNa1 <- as.integer(as.character(d28_na$class_Sodium) == "1")
    rbind(
      cbind(Cohort = "eICU (Sodium assigned)", Endpoint = "7-day in-hospital death",
            .cox_hr_row(.fit_cox(d, paste0("clsNa1 + ", .rhs_cov)), "clsNa1",
                        "Sodium class 1 vs 2", nrow(d), sum(d$surv_event))),
      cbind(Cohort = "eICU (Sodium assigned)", Endpoint = "28-day in-hospital mortality (primary)",
            .cox_hr_row(.fit_cox(d28_na, paste0("clsNa1 + ", .rhs_cov)), "clsNa1",
                        "Sodium class 1 vs 2", nrow(d28_na), sum(d28_na$surv_event)))
    )
  },
  .assoc_7(.eicu7, "eICU (Sodium∩eGFR assigned)")
)
.write_tab(
  .s30,
  file.path(tab_dir, "Table S30. Associations with 7-day in-hospital death.xlsx"),
  "Table S30. Associations with 7-day in-hospital death",
  footnotes = c(
    "Secondary endpoint: in-hospital death on or before day 7 after admission; follow-up truncated at 7 days.",
    "Covariates: APSIII, CHARLSON, Weight, HR.",
    "Primary 28-day rows repeated for comparison.",
    "eICU joint/eGFR contrasts use the smaller Sodium∩eGFR assigned subset; Sodium-only rows use the larger Sodium-assigned set. Cox N and events are complete cases for APSIII, CHARLSON, Weight, and HR."
  )
)

# ── 7. Fine-Gray 院内死亡 ───────────────────────────────────────────────────
cli::cli_h1("Table S31 Fine-Gray")

.fg_build <- function(df) {
  # Competing-risk coding for in-hospital death ≤28d (sensitivity only).
  # Priority (fixes day_of_death vs hosp_day mismatch):
  #   1) Still inpatient at day 28 (hosp_day > 28) → admin censor at 28
  #      even if day_of_death ≤ 28 (non-homologous field)
  #   2) In-hospital death with death day ≤ 28 and ≤ hosp_day → failcode 1
  #   3) Live discharge before day 28 → competing event 2
  #   4) Else fall back to primary landmark surv_time / surv_event
  d <- df
  dead <- .yesno(d$is_hosp_dead)
  t_death <- suppressWarnings(as.numeric(d$day_of_death))
  t_hosp <- suppressWarnings(as.numeric(d$hosp_day))
  if (all(is.na(t_hosp))) t_hosp <- suppressWarnings(as.numeric(d$hosp_survival_day))
  t <- rep(28, nrow(d))
  status <- rep(0L, nrow(d)) # 0 censor, 1 death, 2 discharge
  for (i in seq_len(nrow(d))) {
    td <- t_death[i]
    th <- t_hosp[i]
    if (is.finite(th) && th > 28) {
      t[i] <- 28
      status[i] <- 0L
    } else if (
      isTRUE(dead[i] == 1L) && is.finite(td) && td > 0 && td <= 28 &&
        (!is.finite(th) || td <= th + 1e-6)
    ) {
      t[i] <- td
      status[i] <- 1L
    } else if (is.finite(th) && th > 0 && th < 28 && !isTRUE(dead[i] == 1L)) {
      t[i] <- th
      status[i] <- 2L
    } else if (isTRUE(dead[i] == 1L) && is.finite(th) && th > 0 && th <= 28) {
      # hosp dead but day_of_death missing/inconsistent: use hosp_day as death time
      t[i] <- th
      status[i] <- 1L
    } else {
      t[i] <- min(as.numeric(d$surv_time[i]), 28)
      status[i] <- if (isTRUE(d$surv_event[i] == 1L) && t[i] <= 28) 1L else 0L
    }
  }
  d$fg_time <- pmax(t, 0.01)
  d$fg_status <- status
  d
}

.fg_rows <- function(df, cohort) {
  if (!requireNamespace("cmprsk", quietly = TRUE)) {
    return(data.frame(
      Cohort = cohort, Contrast = "cmprsk unavailable",
      `sHR (95% CI)` = "NE", P = "—", check.names = FALSE
    ))
  }
  d <- .fg_build(df)
  d <- d[as.character(d$class_Sodium) == "2", , drop = FALSE]
  d$clsEg1 <- as.integer(as.character(d$class_eGFR) == "1")
  covmat <- as.matrix(cbind(
    clsEg1 = d$clsEg1,
    APSIII = as.numeric(d$APSIII),
    CHARLSON = as.numeric(d$CHARLSON),
    Weight = as.numeric(d$Weight),
    HR = as.numeric(d$HR)
  ))
  ok <- complete.cases(covmat) & is.finite(d$fg_time)
  d <- d[ok, , drop = FALSE]
  covmat <- covmat[ok, , drop = FALSE]
  fit <- tryCatch(
    cmprsk::crr(ftime = d$fg_time, fstatus = d$fg_status, cov1 = covmat, failcode = 1, cencode = 0),
    error = function(e) {
      cli::cli_alert_warning("{cohort} Fine-Gray 失败: {e$message}")
      NULL
    }
  )
  # Cox on same rows for comparison (28d)
  fcox <- .fit_cox(d, paste0("clsEg1 + ", .rhs_cov))
  cox_row <- .cox_hr_row(fcox, "clsEg1", "Cox HR eGFR class 1 vs 2", nrow(d), sum(d$surv_event))
  if (is.null(fit)) {
    return(rbind(
      data.frame(Cohort = cohort, Model = "Fine-Gray", Contrast = "eGFR class 1 vs 2 (Sodium class 2)",
                 N = nrow(d), Events_death = sum(d$fg_status == 1), Events_discharge = sum(d$fg_status == 2),
                 `Effect (95% CI)` = "NE", P = "—", check.names = FALSE),
      data.frame(Cohort = cohort, Model = "Cox (28-day)", Contrast = cox_row$Contrast,
                 N = cox_row$N, Events_death = cox_row$Events, Events_discharge = NA_integer_,
                 `Effect (95% CI)` = cox_row$`HR (95% CI)`, P = cox_row$P, check.names = FALSE)
    ))
  }
  cn <- names(fit$coef)
  ii <- match("clsEg1", cn)
  if (is.na(ii)) ii <- 1L
  b <- as.numeric(fit$coef[ii])
  se <- as.numeric(sqrt(diag(as.matrix(fit$var)))[ii])
  p <- 2 * pnorm(-abs(b / se))
  shr <- .fmt_hr(exp(b), exp(b - 1.96 * se), exp(b + 1.96 * se))
  # sparse validation / separation → NE
  if (!is.finite(b) || !is.finite(se) || abs(b) > 5 || se > 2 || exp(b) < 1e-3 || exp(b) > 100) {
    shr <- "NE"
    p <- NA_real_
  }
  rbind(
    data.frame(
      Cohort = cohort, Model = "Fine-Gray (discharge competing)",
      Contrast = "eGFR class 1 vs 2 (Sodium class 2)",
      N = nrow(d), Events_death = sum(d$fg_status == 1), Events_discharge = sum(d$fg_status == 2),
      `Effect (95% CI)` = shr,
      P = .fmt_p(p), check.names = FALSE, stringsAsFactors = FALSE
    ),
    data.frame(
      Cohort = cohort, Model = "Cox (28-day)",
      Contrast = "eGFR class 1 vs 2 (Sodium class 2)",
      N = cox_row$N, Events_death = cox_row$Events, Events_discharge = NA_integer_,
      `Effect (95% CI)` = cox_row$`HR (95% CI)`, P = cox_row$P,
      check.names = FALSE, stringsAsFactors = FALSE
    )
  )
}
.s31 <- rbind(.fg_rows(.mimic, "MIMIC"), .fg_rows(.eicu, "eICU"))
.write_tab(
  .s31,
  file.path(tab_dir, "Table S31. Fine-Gray sensitivity for in-hospital death with discharge competing.xlsx"),
  "Table S31. Fine-Gray sensitivity for in-hospital death with discharge competing",
  footnotes = c(
    "Event of interest: in-hospital death within 28 days; competing event: live discharge before day 28; administrative censoring otherwise.",
    "Coding gate: if hospital length of stay > 28 days, follow-up is administratively censored at day 28 (inconsistent day of death ≤ 28 does not override).",
    "Subdistribution HR from cmprsk::crr among Sodium class 2; covariates APSIII, CHARLSON, Weight, HR.",
    "Cox row uses the primary 28-day in-hospital mortality endpoint on the same complete-case subset. eICU Fine-Gray and Cox rows require APSIII, CHARLSON, Weight, and HR and therefore use n = 1,249 of 1,419 jointly assigned Sodium class 2 stays. Table S29 and Table S30 eICU Cox rows use the same complete-case sample, so the rounded HR 2.290 (1.642, 3.194) matches.",
    "Fine-Gray death counts can be lower than primary 28-day in-hospital events because Fine-Gray coding uses the hospital-death field: MIMIC 209 primary events were not coded as hospital death (208 treated as live discharge, 1 censored); eICU difference = 3."
  )
)

# Figure S9: 7d vs 28d vs Fine-Gray (MIMIC eGFR class)
.s9_rows <- data.frame(
  label = character(), HR = numeric(), lo = numeric(), hi = numeric(), stringsAsFactors = FALSE
)
.add_s9 <- function(label, hr_str) {
  v <- .parse_hr(hr_str)
  if (all(is.finite(v))) {
    .s9_rows <<- rbind(.s9_rows, data.frame(label = label, HR = v[1], lo = v[2], hi = v[3]))
  }
}
.m30 <- .s30[.s30$Cohort == "MIMIC" & grepl("eGFR class 1 vs 2", .s30$Contrast), ]
for (i in seq_len(nrow(.m30))) .add_s9(paste0(.m30$Endpoint[i], " (Cox)"), .m30$`HR (95% CI)`[i])
.m31 <- .s31[.s31$Cohort == "MIMIC" & grepl("Fine-Gray", .s31$Model), ]
if (nrow(.m31)) .add_s9("Fine-Gray sHR (28d death)", .m31$`Effect (95% CI)`[1])

if (nrow(.s9_rows)) {
  .s9_rows$ord <- seq_len(nrow(.s9_rows))
  .p_s9 <- ggplot(.s9_rows, aes(x = HR, y = reorder(label, -ord))) +
    geom_vline(xintercept = 1, linetype = 2, colour = "grey50") +
    geom_errorbarh(aes(xmin = lo, xmax = hi), height = 0.18, colour = "#9c2f2f") +
    geom_point(size = 2.4, colour = "#9c2f2f") +
    scale_x_log10() +
    labs(
      title = "Figure S9. Secondary endpoint and competing-risk sensitivity (MIMIC)",
      subtitle = "eGFR class 1 vs 2 among Sodium class 2",
      x = "Effect (95% CI), log scale", y = NULL
    ) +
    theme_bw(base_family = .font) +
    theme(plot.title = element_text(size = 11, face = "bold"), panel.grid.minor = element_blank())
  .s9_path <- file.path(fig_pdf, "Figure S9. Secondary endpoint and competing-risk sensitivity.pdf")
  ggsave(.s9_path, .p_s9, width = 9, height = 4.2, device = grDevices::cairo_pdf, family = .font)
  writeLines(c(
    "# Figure S9. Secondary endpoint and competing-risk sensitivity",
    "",
    "## 图面说明",
    "MIMIC Sodium class 2 人群中，eGFR class 1 vs 2 在 7 天院内死亡、28 天院内死亡（Cox）与 Fine-Gray（出院竞争）下的效应量森林图。",
    paste0("图上标注：", paste(sprintf("%s = %.3f", .s9_rows$label, .s9_rows$HR), collapse = "; "), "。"),
    "",
    "## 分析上下文",
    "- 暴露：eGFR 轨迹类（限 Sodium class 2）",
    "- 结局：7 天 / 28 天院内死亡；Fine-Gray 以出院为竞争事件",
    "- 数据库：MIMIC；对应 Table S30–S31"
  ), file.path(fig_md, "Figure S9. Secondary endpoint and competing-risk sensitivity.md"))
}

# ── 8. eICU 独立 LCMM（hlme）BIC 对照 ───────────────────────────────────────
cli::cli_h1("Table S32 eICU 独立 LCMM BIC")

.melt_index <- function(path, prefix) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  w <- e$index_df
  w$subject_id <- as.character(w$subject_id)
  cols <- grep(paste0("^", prefix, "_"), names(w), value = TRUE)
  long <- do.call(rbind, lapply(cols, function(cl) {
    data.frame(
      subject_id = w$subject_id,
      time_day = as.integer(sub(paste0("^", prefix, "_"), "", cl)),
      Value = w[[cl]],
      stringsAsFactors = FALSE
    )
  }))
  long[!is.na(long$Value) & is.finite(long$Value), ]
}

.fit_hlme_grid <- function(long, d02, index_lab) {
  if (!requireNamespace("lcmm", quietly = TRUE)) return(NULL)
  d02$subject_id <- as.character(d02$subject_id)
  keep <- intersect(unique(long$subject_id), d02$subject_id)
  long <- long[long$subject_id %in% keep, ]
  long$subject_id_num <- as.integer(factor(long$subject_id))
  long$scr_std <- as.numeric(scale(long$Value))
  long <- long[long$time_day <= 14L, ]
  long <- long[!duplicated(long[, c("subject_id_num", "time_day")]), ]
  cli::cli_alert_info("{index_lab}: long n={nrow(long)}, ids={dplyr::n_distinct(long$subject_id_num)}")
  out <- list()
  m1 <- tryCatch(
    lcmm::hlme(
      fixed = scr_std ~ ns(time_day, df = 3),
      random = ~ ns(time_day, df = 3),
      subject = "subject_id_num", ng = 1, data = long, verbose = FALSE
    ),
    error = function(e) {
      cli::cli_alert_warning("{index_lab} hlme ng=1: {e$message}")
      NULL
    }
  )
  if (is.null(m1)) return(NULL)
  .pack <- function(m, ng) {
    pp <- tryCatch(as.data.frame(m$pprob), error = function(e) NULL)
    props <- rep(NA_real_, 5)
    ent <- NA_real_
    if (!is.null(pp) && "class" %in% names(pp)) {
      tab <- prop.table(table(factor(as.integer(pp$class), levels = seq_len(ng))))
      props[seq_len(ng)] <- as.numeric(tab) * 100
      pcols <- grep("^prob", names(pp), value = TRUE)
      if (length(pcols)) {
        P <- as.matrix(pp[, pcols, drop = FALSE])
        P[!is.finite(P)] <- 0
        ent <- 1 + mean(rowSums(P * log(pmax(P, 1e-12)), na.rm = TRUE) / log(ng), na.rm = TRUE)
        if (ng == 1) ent <- 1
      }
    }
    data.frame(
      Index = index_lab, `No. of classes` = ng,
      `Log likelihood` = .fmt_est(as.numeric(m$loglik), 1),
      BIC = .fmt_est(as.numeric(m$BIC), 1),
      Entropy = ifelse(is.finite(ent), sprintf("%.6f", ent), "—"),
      `Class 1` = ifelse(is.finite(props[1]), sprintf("%.2f", props[1]), NA),
      `Class 2` = ifelse(is.finite(props[2]), sprintf("%.2f", props[2]), NA),
      `Class 3` = ifelse(is.finite(props[3]), sprintf("%.2f", props[3]), NA),
      check.names = FALSE, stringsAsFactors = FALSE
    )
  }
  out[[1]] <- .pack(m1, 1L)
  for (g in 2:3) {
    mg <- tryCatch(
      lcmm::hlme(
        fixed = scr_std ~ ns(time_day, df = 3),
        mixture = ~ ns(time_day, df = 3),
        random = ~ ns(time_day, df = 3),
        subject = "subject_id_num", ng = g, data = long, B = m1, verbose = FALSE
      ),
      error = function(e) {
        cli::cli_alert_warning("{index_lab} hlme ng={g}: {e$message}")
        NULL
      }
    )
    if (!is.null(mg)) out[[length(out) + 1]] <- .pack(mg, g)
  }
  dplyr::bind_rows(out)
}

.s32_e_na <- .fit_hlme_grid(
  .melt_index(file.path(sr, "Data/eicu/12_Sodium.RData"), "Sodium"),
  .d02_e, "Sodium (eICU independent hlme)"
)
.s32_e_eg <- .fit_hlme_grid(
  .melt_index(file.path(sr, "Data/eicu/12_eGFR.RData"), "eGFR"),
  .d02_e, "eGFR (eICU independent hlme)"
)

# MIMIC derivation BIC excerpt from existing S3/S7 for side-by-side note
.s32 <- dplyr::bind_rows(.s32_e_na, .s32_e_eg)
if (is.null(.s32) || !nrow(.s32)) {
  .s32 <- data.frame(
    Index = "eICU independent hlme",
    Note = "Fit failed; primary validation remains transferred Jointlcmm (Tables S5/S9).",
    stringsAsFactors = FALSE
  )
}
.write_tab(
  .s32,
  file.path(tab_dir, "Table S32. Independent LCMM fit metrics on the validation cohort.xlsx"),
  "Table S32. Independent LCMM fit metrics on the validation cohort",
  footnotes = c(
    "Sensitivity: longitudinal latent-class mixed models (lcmm::hlme) refit independently on eICU days 1–14.",
    "Not Jointlcmm; primary eICU class assignment for all main analyses remains transferred from MIMIC Jointlcmm (Tables S5/S9).",
    "Compare BIC/entropy/class % with derivation Jointlcmm Tables S3/S7 (ng = 2 selected).",
    "On this independent eICU hlme refit, Sodium ng = 2 has the same log-likelihood as the 1-class model and entropy 0.000648; the row is degenerate and is not used for primary class assignment.",
    "Class columns = proportion of people (%)."
  )
)

# ── 9. 落盘内部 CSV ─────────────────────────────────────────────────────────
utils::write.csv(.s29, file.path(internal, "supp_subgroup_s29.csv"), row.names = FALSE)
utils::write.csv(.s30, file.path(internal, "supp_7day_s30.csv"), row.names = FALSE)
utils::write.csv(.s31, file.path(internal, "supp_finegray_s31.csv"), row.names = FALSE)
utils::write.csv(.s28, file.path(internal, "supp_discrimination_s28.csv"), row.names = FALSE)

# 补充脚本里的 ggplot 森林不含 HR/N/P 列；交付面必须回到与 Figure 8 同版式的表格式森林。
.s810 <- system2(
  "python3",
  "run/trajectory_prognosis/redraw_ahf_supp_forests_pub.py",
  stdout = TRUE, stderr = TRUE
)
if (!is.null(attr(.s810, "status")) && attr(.s810, "status") != 0) {
  stop(paste("S8-S10 redraw:", paste(utils::tail(.s810, 16), collapse = " | ")))
}

cli::cli_alert_success("补充分析表图已写入 summary_all Tables/Figures")
invisible(TRUE)
