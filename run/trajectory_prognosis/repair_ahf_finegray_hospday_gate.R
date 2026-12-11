#!/usr/bin/env Rscript
# Repair AHF Table S31 / Figure S9 Fine-Gray coding:
# still inpatient at day 28 (hosp_day > 28) → admin censor (ignore inconsistent day_of_death).
#
#   Rscript run/trajectory_prognosis/repair_ahf_finegray_hospday_gate.R

suppressPackageStartupMessages({
  options(warn = 1)
  library(survival)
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
source("R/pub_figure_export.R")

proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
sr <- file.path(proj, "summary_all")
tab_dir <- file.path(sr, "Tables")
internal_candidates <- c(
  file.path(sr, "_internal/cross_class_patient_level.csv"),
  file.path(proj, "summary_all_delivery_workspace/_cross_engine/cross_class_patient_level.csv"),
  file.path(proj, "summary_all_delivery_workspace/20261210_204709/_internal/cross_class_patient_level.csv")
)
cross_path <- internal_candidates[file.exists(internal_candidates)][1]
stopifnot(is.character(cross_path), nzchar(cross_path))

.cov <- c("APSIII", "CHARLSON", "Weight", "HR")
.rhs_cov <- paste(.cov, collapse = " + ")
.fmt_hr <- function(hr, lo, hi) {
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return("NE")
  sprintf("%.3f (%.3f, %.3f)", hr, lo, hi)
}
.fmt_p <- function(p) {
  p <- suppressWarnings(as.numeric(p)[1])
  if (length(p) != 1L || is.na(p) || !is.finite(p)) return("—")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}
.yesno <- function(x) {
  if (is.logical(x)) return(as.integer(x))
  if (is.numeric(x)) return(as.integer(x > 0))
  xl <- tolower(trimws(as.character(x)))
  as.integer(xl %in% c("1", "yes", "y", "true", "t"))
}
.fit_cox <- function(df, rhs) {
  fml <- as.formula(paste0("Surv(surv_time, surv_event) ~ ", rhs))
  tryCatch(coxph(fml, data = df, ties = "efron"), error = function(e) NULL)
}
.cox_hr_row <- function(fit, term, label, n, events) {
  empty <- data.frame(
    Contrast = label, N = n, Events = events,
    `HR (95% CI)` = "NE", P = "—",
    check.names = FALSE, stringsAsFactors = FALSE
  )
  if (is.null(fit) || !inherits(fit, "coxph")) return(empty)
  sm <- tryCatch(summary(fit)$coefficients, error = function(e) NULL)
  if (is.null(sm)) return(empty)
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

.fg_build <- function(df) {
  d <- df
  dead <- .yesno(d$is_hosp_dead)
  t_death <- suppressWarnings(as.numeric(d$day_of_death))
  t_hosp <- suppressWarnings(as.numeric(d$hosp_day))
  if (all(is.na(t_hosp))) t_hosp <- suppressWarnings(as.numeric(d$hosp_survival_day))
  t <- rep(28, nrow(d))
  status <- rep(0L, nrow(d))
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

.load_d02 <- function(path) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  d <- e$data_imp
  d$subject_id <- as.character(d$subject_id)
  d
}

.cross <- utils::read.csv(cross_path, stringsAsFactors = FALSE)
.cross$subject_id <- as.character(.cross$subject_id)
.extra_cols <- c("CRRT", "CKD", "Diabetes", "is_hosp_dead", "day_of_death",
                 "hosp_day", "hosp_survival_day", "hospital_expire_flag")
.d02_m <- .load_d02(file.path(sr, "Data/mimic/D02_AHF_MIMIC_surv28.RData"))
.d02_e <- .load_d02(file.path(sr, "Data/eicu/D02_AHF_EICU_surv28.RData"))

.mimic <- merge(
  .cross,
  .d02_m[, intersect(names(.d02_m), c("subject_id", .extra_cols)), drop = FALSE],
  by = "subject_id", all.x = TRUE
)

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
                                      "survival_time_28d", .cov, .extra_cols,
                                      "surv_event", "surv_time")), drop = FALSE],
  by = "subject_id", all.x = TRUE
)
if (!"surv_event" %in% names(.eicu)) {
  .eicu$surv_event <- as.integer(.eicu$survival_28d %in% c(1, "1", TRUE))
  .eicu$surv_time <- suppressWarnings(as.numeric(.eicu$survival_time_28d))
}

.fg_rows <- function(df, cohort) {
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

  # audit anomalous 18-class: hosp_day>28 & day_of_death<=28 & is_hosp_dead
  dead <- .yesno(d$is_hosp_dead)
  td <- suppressWarnings(as.numeric(d$day_of_death))
  th <- suppressWarnings(as.numeric(d$hosp_day))
  anom <- which(dead == 1L & is.finite(td) & td <= 28 & is.finite(th) & th > 28)
  cat(sprintf("[%s] N=%d FG death=%d discharge=%d censor=%d; hosp>28&dod<=28 still FG-death=%d\n",
              cohort, nrow(d), sum(d$fg_status == 1), sum(d$fg_status == 2), sum(d$fg_status == 0),
              sum(d$fg_status[anom] == 1)))

  fit <- tryCatch(
    cmprsk::crr(ftime = d$fg_time, fstatus = d$fg_status, cov1 = covmat, failcode = 1, cencode = 0),
    error = function(e) {
      message(cohort, " Fine-Gray failed: ", e$message)
      NULL
    }
  )
  fcox <- .fit_cox(d, paste0("clsEg1 + ", .rhs_cov))
  cox_row <- .cox_hr_row(fcox, "clsEg1", "eGFR class 1 vs 2 (Sodium class 2)", nrow(d), sum(d$surv_event))

  if (is.null(fit)) {
    shr <- "NE"; p <- "—"
  } else {
    cn <- names(fit$coef)
    ii <- match("clsEg1", cn); if (is.na(ii)) ii <- 1L
    b <- as.numeric(fit$coef[ii])
    se <- as.numeric(sqrt(diag(as.matrix(fit$var)))[ii])
    pv <- 2 * pnorm(-abs(b / se))
    shr <- .fmt_hr(exp(b), exp(b - 1.96 * se), exp(b + 1.96 * se))
    if (!is.finite(b) || !is.finite(se) || abs(b) > 5 || se > 2 || exp(b) < 1e-3 || exp(b) > 100) {
      shr <- "NE"; pv <- NA_real_
    }
    p <- .fmt_p(pv)
  }

  rbind(
    data.frame(
      Cohort = cohort, Model = "Fine-Gray (discharge competing)",
      Contrast = "eGFR class 1 vs 2 (Sodium class 2)",
      N = nrow(d), Events_death = sum(d$fg_status == 1), Events_discharge = sum(d$fg_status == 2),
      `Effect (95% CI)` = shr, P = p,
      check.names = FALSE, stringsAsFactors = FALSE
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
out <- file.path(tab_dir, "Table S31. Fine-Gray sensitivity for in-hospital death with discharge competing.xlsx")
if (file.exists(out)) file.remove(out)
sci_xlsx_single_header_booktabs(
  filepath = out,
  title = "Table S31. Fine-Gray sensitivity for in-hospital death with discharge competing",
  df_body = .s31,
  footnotes = c(
    "Event of interest: in-hospital death within 28 days; competing event: live discharge before day 28; administrative censoring otherwise.",
    "Coding gate: if hospital length of stay > 28 days, follow-up is administratively censored at day 28 (inconsistent day_of_death \u2264 28 does not override).",
    "Subdistribution HR from cmprsk::crr among Sodium class 2; covariates APSIII, CHARLSON, Weight, HR.",
    "Cox row uses the primary 28-day in-hospital death endpoint on the same subset."
  )
)
print(.s31)

# Patch Methods sentence if present
md <- file.path(sr, "Methods_statistical_analysis.md")
if (file.exists(md)) {
  txt <- readLines(md, warn = FALSE, encoding = "UTF-8")
  hit <- grepl("Table S31 reports Fine", txt, fixed = TRUE)
  if (any(hit)) {
    txt[hit] <- paste0(
      "Table S31 reports Fine–Gray subdistribution HRs treating live discharge as a competing event ",
      "(cmprsk::crr) alongside the primary Cox estimate; patients still hospitalized beyond day 28 are ",
      "administratively censored at day 28 so that day_of_death cannot override hospital length of stay."
    )
    writeLines(txt, md, useBytes = TRUE)
  }
}

cat("OK wrote ", out, "\n", sep = "")
