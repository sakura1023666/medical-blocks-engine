#!/usr/bin/env Rscript
# Rebuild AHF summary_all Tables S25/S26 from the locked primary ng = 2
# eGFR class assignment. Do not copy stale 3-class index tables.
#
#   Rscript run/trajectory_prognosis/rebuild_ahf_s25_s26_ng2_baseline.R

suppressPackageStartupMessages({
  options(warn = 1)
  library(dplyr)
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
if (file.exists("R/pub_xlsx_surgical.R")) source("R/pub_xlsx_surgical.R")

proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
sr <- file.path(proj, "summary_all")
tab_dir <- file.path(sr, "Tables")
stopifnot(dir.exists(tab_dir))

.load_d02 <- function(path) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  d <- e$data_imp
  d$subject_id <- as.character(d$subject_id)
  d
}

.fmt_p <- function(p) {
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  p <- suppressWarnings(as.numeric(p)[1])
  if (length(p) != 1L || is.na(p) || !is.finite(p)) return("")
  if (p < 0.001) "<0.001" else if (p > 0.999) ">0.999" else sprintf("%.3f", p)
}

.yesno <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.logical(x)) return(factor(ifelse(x, "Yes", "No"), levels = c("No", "Yes")))
  if (is.numeric(x) || is.integer(x)) {
    xx <- suppressWarnings(as.integer(as.character(x)))
    if (all(stats::na.omit(unique(xx)) %in% c(0, 1))) {
      return(factor(ifelse(xx == 1, "Yes", ifelse(xx == 0, "No", NA)), levels = c("No", "Yes")))
    }
    return(factor(x))
  }
  xu <- toupper(trimws(as.character(x)))
  if (all(stats::na.omit(unique(xu)) %in% c("0", "1", "NO", "YES", "N", "Y", "FALSE", "TRUE"))) {
    return(factor(
      ifelse(xu %in% c("1", "YES", "Y", "TRUE"), "Yes",
             ifelse(xu %in% c("0", "NO", "N", "FALSE"), "No", NA)),
      levels = c("No", "Yes")
    ))
  }
  factor(trimws(as.character(x)))
}

.iqr2 <- function(x) {
  x <- suppressWarnings(as.numeric(x))
  x <- x[is.finite(x)]
  if (!length(x)) return("")
  qs <- stats::quantile(x, c(0.5, 0.25, 0.75), names = FALSE, type = 7)
  sprintf("%.2f [%.2f, %.2f]", qs[1], qs[2], qs[3])
}

.n_pct <- function(n, den) {
  n <- as.integer(n)
  if (!is.finite(den) || den <= 0) return(sprintf("%s (NA)", format(n, big.mark = ",", scientific = FALSE)))
  sprintf("%s (%.2f%%)", format(n, big.mark = ",", scientific = FALSE, trim = TRUE), 100 * n / den)
}

.wilcox_p <- function(x, g) {
  ok <- is.finite(x) & !is.na(g)
  if (length(unique(g[ok])) < 2L) return(NA_real_)
  tryCatch(stats::wilcox.test(x[ok] ~ g[ok])$p.value, error = function(e) NA_real_)
}

.chisq_p <- function(x, g) {
  ok <- !is.na(x) & !is.na(g)
  if (length(unique(g[ok])) < 2L || length(unique(x[ok])) < 2L) return(NA_real_)
  tab <- table(x[ok], g[ok])
  tryCatch({
    if (any(tab < 5)) stats::fisher.test(tab, simulate.p.value = TRUE, B = 20000)$p.value
    else stats::chisq.test(tab)$p.value
  }, error = function(e) NA_real_)
}

.section_row <- function(lab, nclass) {
  out <- as.list(c(lab, rep("", nclass + 1L)))
  names(out) <- c("Variable", paste0("Class", seq_len(nclass)), "P")
  as.data.frame(out, stringsAsFactors = FALSE)
}

.build_one <- function(dat, class_col, specs) {
  cls <- as.integer(as.character(dat[[class_col]]))
  levs <- sort(unique(cls[is.finite(cls)]))
  nclass <- length(levs)
  n_by <- vapply(levs, function(k) sum(cls == k, na.rm = TRUE), integer(1))
  headers <- paste0("Class", levs, "\n(N=", format(n_by, big.mark = ",", scientific = FALSE, trim = TRUE), ")")
  rows <- list()
  section_idx <- integer()
  for (sp in specs) {
    if (!is.null(sp$section)) {
      rows[[length(rows) + 1L]] <- .section_row(sp$section, nclass)
      section_idx <- c(section_idx, length(rows))
      next
    }
    v <- sp$var
    if (!v %in% names(dat)) next
    x <- dat[[v]]
    if (identical(sp$type, "cont")) {
      rec <- list(Variable = paste0(sp$lab, ", median [IQR]"))
      for (i in seq_along(levs)) rec[[paste0("Class", levs[i])]] <- .iqr2(x[cls == levs[i]])
      rec$P <- .fmt_p(.wilcox_p(suppressWarnings(as.numeric(x)), factor(cls)))
      rows[[length(rows) + 1L]] <- as.data.frame(rec, stringsAsFactors = FALSE)
    } else {
      xf <- if (identical(sp$type, "yesno")) .yesno(x) else factor(as.character(x))
      rec <- list(Variable = paste0(sp$lab, ", n (%)"))
      for (i in seq_along(levs)) rec[[paste0("Class", levs[i])]] <- ""
      rec$P <- .fmt_p(.chisq_p(xf, factor(cls)))
      rows[[length(rows) + 1L]] <- as.data.frame(rec, stringsAsFactors = FALSE)
      lv <- levels(xf)
      if (identical(sp$type, "yesno")) lv <- c("No", "Yes")
      if (!is.null(sp$levels)) lv <- sp$levels
      for (lab in lv) {
        rec2 <- list(Variable = paste0("   ", lab))
        for (i in seq_along(levs)) {
          den <- n_by[i]
          rec2[[paste0("Class", levs[i])]] <- .n_pct(sum(cls == levs[i] & xf == lab, na.rm = TRUE), den)
        }
        rec2$P <- ""
        rows[[length(rows) + 1L]] <- as.data.frame(rec2, stringsAsFactors = FALSE)
      }
    }
  }
  out <- dplyr::bind_rows(rows)
  names(out) <- c("Variable", headers, "P")
  list(df = out, section_idx = section_idx, n = sum(is.finite(cls)), n_by = n_by, levs = levs)
}

.mimic_specs <- list(
  list(section = "Basic Characteristics"),
  list(var = "Age", lab = "Age", type = "cont"),
  list(var = "Gender", lab = "Gender", type = "cat", levels = c("Female", "Male")),
  list(var = "Race", lab = "Race", type = "cat"),
  list(var = "Language", lab = "Language", type = "cat"),
  list(var = "Weight", lab = "Weight", type = "cont"),
  list(var = "Height", lab = "Height", type = "cont"),
  list(section = "Vital Signs"),
  list(var = "HR", lab = "HR", type = "cont"),
  list(var = "RR", lab = "RR", type = "cont"),
  list(var = "SpO2", lab = "SpO2", type = "cont"),
  list(var = "Temperature", lab = "Temperature", type = "cont"),
  list(var = "NBPS", lab = "NBPS", type = "cont"),
  list(var = "NBPD", lab = "NBPD", type = "cont"),
  list(var = "NBPM", lab = "NBPM", type = "cont"),
  list(var = "Liver_cirrhosis", lab = "Liver cirrhosis", type = "yesno"),
  list(var = "CRRT", lab = "CRRT", type = "yesno"),
  list(section = "Laboratory Tests"),
  list(var = "WBC", lab = "WBC", type = "cont"),
  list(var = "RBC", lab = "RBC", type = "cont"),
  list(var = "Hematocrit", lab = "Hematocrit", type = "cont"),
  list(var = "PlateletCount", lab = "Platelet count", type = "cont"),
  list(var = "RDW", lab = "RDW", type = "cont"),
  list(var = "ALT", lab = "ALT", type = "cont"),
  list(var = "AST", lab = "AST", type = "cont"),
  list(var = "Albumin", lab = "Albumin", type = "cont"),
  list(var = "BilirubinTotal", lab = "Bilirubin total", type = "cont"),
  list(var = "Potassium", lab = "Potassium", type = "cont"),
  list(var = "Chloride", lab = "Chloride", type = "cont"),
  list(var = "CalciumTotal", lab = "Calcium total", type = "cont"),
  list(var = "AnionGap", lab = "Anion gap", type = "cont"),
  list(var = "Glucose", lab = "Glucose", type = "cont"),
  list(var = "Lactate", lab = "Lactate", type = "cont"),
  list(var = "INR", lab = "INR", type = "cont"),
  list(var = "PT", lab = "PT", type = "cont"),
  list(var = "PTT", lab = "PTT", type = "cont"),
  list(var = "APSIII", lab = "APSIII", type = "cont"),
  list(var = "SAPSII", lab = "SAPSII", type = "cont"),
  list(var = "OASIS", lab = "OASIS", type = "cont"),
  list(var = "SIRS", lab = "SIRS", type = "cat", levels = as.character(0:4)),
  list(var = "GCS", lab = "GCS", type = "cont"),
  list(var = "SOFA", lab = "SOFA", type = "cont"),
  list(section = "Comorbidities"),
  list(var = "CHARLSON", lab = "CHARLSON", type = "cont"),
  list(var = "Hypertension", lab = "Hypertension", type = "yesno"),
  list(var = "Diabetes", lab = "Diabetes", type = "yesno"),
  list(var = "Stroke", lab = "Stroke", type = "yesno"),
  list(var = "COPD", lab = "COPD", type = "yesno"),
  list(var = "Pneumonia", lab = "Pneumonia", type = "yesno"),
  list(section = "28-day Outcomes"),
  list(var = "Ventilation", lab = "Mechanical ventilation (ever)", type = "yesno"),
  list(var = "surv_event_f", lab = "28-day in-hospital mortality", type = "cat",
       levels = c("Non-survivor", "Survivor")),
  list(var = "survival_time_28d", lab = "Survival time, days", type = "cont"),
  list(section = "Other"),
  list(var = "Marital_Status", lab = "Marital status", type = "cat"),
  list(var = "PP", lab = "PP", type = "cont"),
  list(var = "NeutrophilCount", lab = "Neutrophil count", type = "cont"),
  list(var = "Lymphocytes", lab = "Lymphocytes", type = "cont"),
  list(var = "MonocyteCount", lab = "Monocyte count", type = "cont"),
  list(var = "MonocytePercent", lab = "Monocyte percent", type = "cont"),
  list(var = "LD", lab = "LD", type = "cont"),
  list(var = "CKMb", lab = "CKMb", type = "cont"),
  list(var = "ALP", lab = "ALP", type = "cont"),
  list(var = "BUN", lab = "BUN", type = "cont"),
  list(var = "Magnesium", lab = "Magnesium", type = "cont"),
  list(var = "Phosphate", lab = "Phosphate", type = "cont"),
  list(var = "PH", lab = "PH", type = "cont"),
  list(var = "PCO2", lab = "PCO2", type = "cont"),
  list(var = "PO2", lab = "PO2", type = "cont"),
  list(var = "TotalCo2", lab = "Total CO2", type = "cont"),
  list(var = "hosp_day", lab = "Hospital stay, days", type = "cont"),
  list(var = "icu_los_day", lab = "ICU stay, days", type = "cont"),
  list(var = "T1DM", lab = "T1DM", type = "yesno"),
  list(var = "T2DM", lab = "T2DM", type = "yesno"),
  list(var = "Myocardial_Infarction", lab = "Myocardial infarction", type = "yesno"),
  list(var = "CKD", lab = "CKD", type = "yesno"),
  list(var = "Acute_Renal_Failure", lab = "Acute renal failure", type = "yesno"),
  list(var = "Malignant_Tumor", lab = "Malignant tumor", type = "yesno"),
  list(var = "Hyperlipidemia", lab = "Hyperlipidemia", type = "yesno"),
  list(var = "Hepatitis", lab = "Hepatitis", type = "yesno"),
  list(var = "Tuberculosis", lab = "Tuberculosis", type = "yesno"),
  list(var = "BaseExcess", lab = "Base excess", type = "cont"),
  list(var = "EosinophilPercent", lab = "Eosinophil percent", type = "cont"),
  list(var = "LymphocytePercent", lab = "Lymphocyte percent", type = "cont"),
  list(var = "NeutrophilPercent", lab = "Neutrophil percent", type = "cont"),
  list(section = "Exposure index"),
  list(var = "eGFR", lab = "eGFR", type = "cont")
)

.eicu_specs <- list(
  list(section = "Basic Characteristics"),
  list(var = "Age", lab = "Age", type = "cont"),
  list(var = "Gender", lab = "Gender", type = "cat", levels = c("Female", "Male")),
  list(var = "Race", lab = "Race", type = "cat"),
  list(var = "Weight", lab = "Weight", type = "cont"),
  list(var = "Height", lab = "Height", type = "cont"),
  list(section = "Vital Signs"),
  list(var = "HR", lab = "HR", type = "cont"),
  list(var = "RR", lab = "RR", type = "cont"),
  list(var = "SpO2", lab = "SpO2", type = "cont"),
  list(var = "Temperature", lab = "Temperature", type = "cont"),
  list(var = "NBPS", lab = "NBPS", type = "cont"),
  list(var = "NBPD", lab = "NBPD", type = "cont"),
  list(var = "NBPM", lab = "NBPM", type = "cont"),
  list(var = "CRRT", lab = "CRRT", type = "yesno"),
  list(section = "Laboratory Tests"),
  list(var = "WBC", lab = "WBC", type = "cont"),
  list(var = "RBC", lab = "RBC", type = "cont"),
  list(var = "Hematocrit", lab = "Hematocrit", type = "cont"),
  list(var = "PlateletCount", lab = "Platelet count", type = "cont"),
  list(var = "RDW", lab = "RDW", type = "cont"),
  list(var = "ALT", lab = "ALT", type = "cont"),
  list(var = "AST", lab = "AST", type = "cont"),
  list(var = "Albumin", lab = "Albumin", type = "cont"),
  list(var = "BilirubinTotal", lab = "Bilirubin total", type = "cont"),
  list(var = "Potassium", lab = "Potassium", type = "cont"),
  list(var = "Chloride", lab = "Chloride", type = "cont"),
  list(var = "CalciumTotal", lab = "Calcium total", type = "cont"),
  list(var = "AnionGap", lab = "Anion gap", type = "cont"),
  list(var = "Glucose", lab = "Glucose", type = "cont"),
  list(var = "APSIII", lab = "APSIII", type = "cont"),
  list(var = "OASIS", lab = "OASIS", type = "cont"),
  list(var = "GCS", lab = "GCS", type = "cont"),
  list(var = "SOFA", lab = "SOFA", type = "cont"),
  list(section = "Comorbidities"),
  list(var = "CHARLSON", lab = "CHARLSON", type = "cat"),
  list(var = "Hypertension", lab = "Hypertension", type = "yesno"),
  list(var = "Diabetes", lab = "Diabetes", type = "yesno"),
  list(var = "Stroke", lab = "Stroke", type = "yesno"),
  list(var = "COPD", lab = "COPD", type = "yesno"),
  list(var = "Pneumonia", lab = "Pneumonia", type = "yesno"),
  list(section = "28-day Outcomes"),
  list(var = "Ventilation", lab = "Mechanical ventilation (ever)", type = "yesno"),
  list(var = "surv_event_f", lab = "28-day in-hospital mortality", type = "cat",
       levels = c("Non-survivor", "Survivor")),
  list(var = "survival_time_28d", lab = "Survival time, days", type = "cont"),
  list(section = "Other"),
  list(var = "PP", lab = "PP", type = "cont"),
  list(var = "NeutrophilCount", lab = "Neutrophil count", type = "cont"),
  list(var = "Lymphocytes", lab = "Lymphocytes", type = "cont"),
  list(var = "TotalProtein", lab = "Total protein", type = "cont"),
  list(var = "Globulin", lab = "Globulin", type = "cont"),
  list(var = "BUN", lab = "BUN", type = "cont"),
  list(var = "UrineVolume", lab = "Urine volume", type = "cont"),
  list(var = "hosp_day", lab = "Hospital stay, days", type = "cont"),
  list(var = "icu_los_day", lab = "ICU stay, days", type = "cont"),
  list(var = "T2DM", lab = "T2DM", type = "yesno"),
  list(var = "Myocardial_Infarction", lab = "Myocardial infarction", type = "yesno"),
  list(var = "CKD", lab = "CKD", type = "yesno"),
  list(var = "Acute_Renal_Failure", lab = "Acute renal failure", type = "yesno"),
  list(var = "Malignant_Tumor", lab = "Malignant tumor", type = "yesno"),
  list(var = "Hyperlipidemia", lab = "Hyperlipidemia", type = "yesno"),
  list(section = "Exposure index"),
  list(var = "eGFR", lab = "eGFR", type = "cont")
)

.prep_common <- function(d) {
  if (!"BUN" %in% names(d) && "UreaNitrogen" %in% names(d)) d$BUN <- d$UreaNitrogen
  if (!"hosp_day" %in% names(d) && "hosp_los_day" %in% names(d)) d$hosp_day <- d$hosp_los_day
  ev <- d$survival_28d
  dead <- ev == 1 | ev == "1" | tolower(as.character(ev)) %in% c("expired", "death", "dead")
  d$surv_event_f <- factor(ifelse(dead, "Non-survivor", "Survivor"),
                           levels = c("Non-survivor", "Survivor"))
  if ("Gender" %in% names(d)) {
    g <- as.character(d$Gender)
    g[g %in% c("F", "f", "0", "female")] <- "Female"
    g[g %in% c("M", "m", "1", "male")] <- "Male"
    d$Gender <- factor(g, levels = c("Female", "Male"))
  }
  d
}

.write_pub <- function(built, path, title, footnotes) {
  df <- built$df
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = path, title = title, df_body = df, footnotes = footnotes
    )
  } else {
    openxlsx::write.xlsx(df, path, overwrite = TRUE)
  }
  invisible(path)
}

# MIMIC derivation: locked ng = 2 assignment
cross <- utils::read.csv(file.path(sr, "_internal/cross_class_patient_level.csv"),
                         stringsAsFactors = FALSE)
cross$subject_id <- as.character(cross$subject_id)
d02m <- .prep_common(.load_d02(file.path(sr, "Data/mimic/D02_AHF_MIMIC_surv28.RData")))
mim <- merge(cross[, c("subject_id", "class_eGFR")], d02m, by = "subject_id", all.x = TRUE)
stopifnot(nrow(mim) == 4763L)
stopifnot(sum(as.integer(mim$class_eGFR) == 1L) == 870L)
stopifnot(sum(as.integer(mim$class_eGFR) == 2L) == 3893L)

# eICU validation: current log1p assignment n = 1,440
asg <- utils::read.csv(
  file.path(proj, "by_index/\u3010success\u3011eGFR/eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_eGFR.csv"),
  stringsAsFactors = FALSE
)
asg$subject_id <- as.character(asg$subject_id)
asg <- asg[asg$ng == 2 | is.na(asg$ng), , drop = FALSE]
d02e <- .prep_common(.load_d02(file.path(sr, "Data/eicu/D02_AHF_EICU_surv28.RData")))
eicu <- merge(asg[, c("subject_id", "trajectory_class")], d02e, by = "subject_id", all.x = TRUE)
names(eicu)[names(eicu) == "trajectory_class"] <- "class_eGFR"
stopifnot(nrow(eicu) == 1440L)
stopifnot(sum(as.integer(eicu$class_eGFR) == 1L) == 380L)
stopifnot(sum(as.integer(eicu$class_eGFR) == 2L) == 1060L)

b25 <- .build_one(mim, "class_eGFR", .mimic_specs)
b26 <- .build_one(eicu, "class_eGFR", .eicu_specs)
ev25 <- sum(mim$surv_event_f == "Non-survivor")
ev26 <- sum(eicu$surv_event_f == "Non-survivor")

.write_pub(
  b25,
  file.path(tab_dir, "Table S25. Baseline characteristics by eGFR trajectory class in the derivation cohort.xlsx"),
  "Table S25. Baseline characteristics by eGFR trajectory class in the derivation cohort",
  c(
    "Baseline by primary JLCM assignment (ng = 2).",
    sprintf(
      "Derivation N = %s; Class 1 n = %s; Class 2 n = %s; primary events = %s.",
      format(b25$n, big.mark = ","), format(b25$n_by[1], big.mark = ","),
      format(b25$n_by[2], big.mark = ","), format(ev25, big.mark = ",")
    ),
    "Continuous variables: median [IQR]; categorical variables: n (%). P from Wilcoxon rank-sum or chi-square / Fisher exact test."
  )
)
.write_pub(
  b26,
  file.path(tab_dir, "Table S26. Baseline characteristics by eGFR trajectory class in the validation cohort.xlsx"),
  "Table S26. Baseline characteristics by eGFR trajectory class in the validation cohort",
  c(
    "Baseline by primary JLCM assignment (ng = 2) transferred from the MIMIC discovery model after log1p transform.",
    sprintf(
      "Validation N = %s; Class 1 n = %s; Class 2 n = %s; primary events = %s.",
      format(b26$n, big.mark = ","), format(b26$n_by[1], big.mark = ","),
      format(b26$n_by[2], big.mark = ","), format(ev26, big.mark = ",")
    ),
    "Continuous variables: median [IQR]; categorical variables: n (%). P from Wilcoxon rank-sum or chi-square / Fisher exact test."
  )
)

if (exists("pub_xlsx_strip", mode = "function")) {
  tryCatch(pub_xlsx_strip(file.path(tab_dir, "Table S25. Baseline characteristics by eGFR trajectory class in the derivation cohort.xlsx")), error = function(e) NULL)
  tryCatch(pub_xlsx_strip(file.path(tab_dir, "Table S26. Baseline characteristics by eGFR trajectory class in the validation cohort.xlsx")), error = function(e) NULL)
}

cli::cli_alert_success(
  "S25/S26 rebuilt on ng=2: derivation {b25$n_by[1]}/{b25$n_by[2]} events {ev25}; validation {b26$n_by[1]}/{b26$n_by[2]} events {ev26}"
)
