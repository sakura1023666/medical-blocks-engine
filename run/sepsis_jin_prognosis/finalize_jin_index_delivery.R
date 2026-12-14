#!/usr/bin/env Rscript
###############################################################################
# HHR×SOFA 指标交付收口（引擎级挂点）
#  - 表展示 scrub（禁下划线 + Times）
#  - PDF 特征名 scrub（Neutrophil_Count → Neutrophil Count）
#  - 同步 Data/ + 项目信息.md
#  - Methods md / 软件版本 txt（若缺则补）
#  - prune 白名单
#
# 用法：
#   Rscript run/sepsis_jin_prognosis/finalize_jin_index_delivery.R \
#     --project /mnt/g/02block_result/36_sepsis/prediction_41194138 \
#     --index HHR
###############################################################################

args <- commandArgs(trailingOnly = TRUE)
.opt <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) return(default)
  args[[i + 1L]]
}

project <- .opt("--project")
index <- .opt("--index", "HHR")
eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
if (!nzchar(project) || !dir.exists(project)) {
  stop("--project required", call. = FALSE)
}

sr <- file.path(project, "by_index", paste0("【success】", index), "summary_results")
if (!dir.exists(sr)) stop("missing summary_results: ", sr, call. = FALSE)

source(file.path(eng, "R/utils.R"), local = FALSE)
source(file.path(eng, "R/pub_xlsx_surgical.R"), local = FALSE)
source(file.path(eng, "R/pub_delivery_prune.R"), local = FALSE)

## 1) 表 scrub
if (exists("pub_delivery_scrub_display", mode = "function")) {
  message("[1] scrub tables display…")
  tryCatch(pub_delivery_scrub_display(sr, root = eng), error = function(e) {
    warning("scrub_display: ", conditionMessage(e))
  })
}

## 2) PDF 下划线 scrub（图面）
py <- Sys.which("python3")
scrub_py <- file.path(eng, "python/pub_pdf_scrub_display_labels.py")
pdf_dir <- file.path(sr, "Figures", "pdf")
if (nzchar(py) && file.exists(scrub_py) && dir.exists(pdf_dir)) {
  message("[2] scrub figure PDF labels…")
  cmd <- paste(shQuote(py), shQuote(scrub_py), "--dir", shQuote(pdf_dir))
  # also scrub step panels so rebuild can reuse
  root_ix <- dirname(sr)
  for (db in c("MIMIC", "eICU")) {
    for (sub in c(
      file.path(db, "step26_shap_glm", "step_shap_glm"),
      file.path(db, "step25_logistic_nomogram", "step_logistic_nomogram"),
      file.path(db, "Figures")
    )) {
      d <- file.path(root_ix, sub)
      if (dir.exists(d)) cmd <- paste(cmd, "--dir", shQuote(d))
    }
  }
  system(cmd)
}

## 3) Data + 项目信息
message("[3] sync Data + 项目信息…")
pub_delivery_ensure_project_assets(sr, project_root = project)

## 4) Methods（若过短 / 暴露写错则重写 Jin 模板）
methods_md <- file.path(sr, "Methods_statistical_analysis.md")
need_methods <- !file.exists(methods_md)
if (!need_methods) {
  txt <- paste(readLines(methods_md, warn = FALSE), collapse = "\n")
  need_methods <- !grepl(paste0("\\b", index, "\\b"), txt) ||
    grepl("Candidate clinical, imaging", txt, fixed = TRUE) ||
    grepl("dose–response.*Age", txt)
}
if (isTRUE(need_methods)) {
  message("[4] write Jin Methods…")
  r_ver <- paste(R.version$major, R.version$minor, sep = ".")
  lines <- c(
    "# Statistical analysis",
    "",
    "## Study design and cohort",
    "",
    paste0(
      "This dual-database prognostic study evaluated the hematocrit-to-hemoglobin ",
      "ratio (", index, ") in adults with sepsis, using MIMIC-IV for development ",
      "and eICU for external validation. Analytic samples followed the inclusion–",
      "exclusion flowchart (Figure S1). The primary outcome was in-hospital ",
      "all-cause mortality. Secondary 30- and 365-day horizons used database-",
      "specific vital-status sources (see Outcomes)."
    ),
    "",
    "## Exposure, SOFA strata, and outcomes",
    "",
    paste0(
      index, " was calculated as hematocrit divided by hemoglobin (same units as ",
      "in the source extracts). Patients were grouped into ", index, " quartiles ",
      "(Q1 = lowest). Combined Index×SOFA strata followed the HHR×SOFA ",
      "layout (Q1/Q4 crossed with SOFA categories). In-hospital mortality used ",
      "discharge vital status with hospital survival / length of stay as the time ",
      "scale. For MIMIC-IV, 30- and 365-day endpoints used all-cause death dates ",
      "linked in the survival extract (event if death occurred with follow-up ",
      "time ≤30 or ≤365 days; time capped at the horizon)—these may include ",
      "deaths after hospital discharge and are therefore not nested subsets of ",
      "in-hospital deaths. For eICU, post-discharge vital status is not routinely ",
      "available, so 30-/365-day endpoints were coded from in-hospital/ICU death ",
      "flags with the same time caps (hospital-stay landmarks) for operational ",
      "alignment across databases."
    ),
    "",
    "## Missing data",
    "",
    paste0(
      "Covariates were multiply imputed with MICE (predictive mean matching; m = 5; ",
      "maxit = 5; seed = 1234). The outcome and exposure were not used as MICE ",
      "targets. Cox models were fitted on each completed dataset and pooled with ",
      "Rubin's rules. Descriptive tables, RCS, nomogram/SHAP plots, and KM curves ",
      "used the first completed dataset (complete_action = 1)."
    ),
    "",
    "## Association and prediction analyses",
    "",
    paste0(
      "Cox proportional hazards models reported hazard ratios (HRs) with 95% ",
      "confidence intervals. Model I was unadjusted; Model II was uniformly ",
      "adjusted for Age, Gender, and Race in both databases (same set for Table 2, ",
      "Tables S1–S3, and mediation) to avoid over-adjustment by laboratory markers ",
      "or severity scores. Restricted cubic splines described the continuous ",
      index, "–mortality association within SOFA strata (Figure 1). Multivariable ",
      "logistic nomograms and SHAP explanations used the same selected features ",
      "per horizon (Figures 2–3). Mediation of ", index, " via PH used nonparametric ",
      "bootstrap (B = 1,000) in the MIMIC development cohort (Figure 4)."
    ),
    "",
    "## Numerical reporting",
    "",
    paste0(
      "Publication digits follow the engine `pub_digits` profile (aligned with ",
      "Medical Blocks / prior HHR×SOFA deliveries): HRs and 95% CIs use ",
      "three decimal places (including trailing zeros); P values use three ",
      "decimals with `<0.001` / `>0.999` fences (never bare 0); descriptive ",
      "means/SDs/% use up to three decimals with trailing-zero trim; counts use ",
      "thousands separators. Display labels omit programming underscores; ",
      "publication fonts are Times New Roman (Times-compatible embedded serif)."
    ),
    "",
    "## Software",
    "",
    paste0("Analyses were performed in **R version ", paste(R.version$major, R.version$minor, sep = "."),
           "** (", R.version$platform, "). Key packages are listed in ",
           "`Methods_software_versions.txt`.")
  )
  # fix accidental paste break above
  lines <- gsub(
    "continuous \\,\n?\\s*HHR",
    paste0("continuous ", index),
    paste(lines, collapse = "\n")
  )
  # rewrite properly without the broken paste
  lines <- c(
    "# Statistical analysis",
    "",
    "## Study design and cohort",
    "",
    paste0(
      "This dual-database prognostic study evaluated the hematocrit-to-hemoglobin ",
      "ratio (", index, ") in adults with sepsis (Sepsis-3 operational cohort), ",
      "using MIMIC-IV for development and eICU for external validation. Analytic ",
      "samples followed the inclusion–exclusion flowchart (Figure S1). The primary ",
      "outcome was in-hospital all-cause mortality. Secondary 30- and 365-day ",
      "horizons used database-specific vital-status sources (see Outcomes)."
    ),
    "",
    "## Exposure, SOFA strata, and outcomes",
    "",
    paste0(
      index, " was calculated as hematocrit divided by hemoglobin (same units as ",
      "in the source extracts). Patients were grouped into ", index, " quartiles ",
      "(Q1 = lowest). Combined Index×SOFA strata followed the HHR×SOFA ",
      "layout (Q1/Q4 crossed with SOFA categories). In-hospital mortality used ",
      "discharge vital status with hospital survival / length of stay as the time ",
      "scale. For MIMIC-IV, 30- and 365-day endpoints used all-cause death dates ",
      "linked in the survival extract (event if death occurred with follow-up ",
      "time ≤30 or ≤365 days; time capped at the horizon)—these may include ",
      "deaths after hospital discharge and are therefore not nested subsets of ",
      "in-hospital deaths. For eICU, post-discharge vital status is not routinely ",
      "available, so 30-/365-day endpoints were coded from in-hospital/ICU death ",
      "flags with the same time caps (hospital-stay landmarks) for operational ",
      "alignment across databases."
    ),
    "",
    "## Missing data",
    "",
    paste0(
      "Covariates were multiply imputed with MICE (predictive mean matching; m = 5; ",
      "maxit = 5; seed = 1234). The outcome and exposure were not used as MICE ",
      "targets. Cox models were fitted on each completed dataset and pooled with ",
      "Rubin's rules. Descriptive tables, RCS, nomogram/SHAP plots, and KM curves ",
      "used the first completed dataset (complete_action = 1)."
    ),
    "",
    "## Association and prediction analyses",
    "",
    paste0(
      "Cox proportional hazards models reported hazard ratios (HRs) with 95% ",
      "confidence intervals. Model I was unadjusted; Model II was uniformly ",
      "adjusted for Age, Gender, and Race in both databases (same set for Table 2, ",
      "Tables S1–S3, and mediation) to avoid over-adjustment by laboratory markers ",
      "or severity scores. Restricted cubic splines described the continuous ",
      index, "–mortality association within SOFA strata (Figure 1). Multivariable ",
      "logistic nomograms and SHAP explanations used the same selected features ",
      "per horizon (Figures 2–3). Mediation of ", index, " via PH used nonparametric ",
      "bootstrap (B = 1,000) in the MIMIC development cohort (Figure 4)."
    ),
    "",
    "## Numerical reporting",
    "",
    paste0(
      "Publication digits follow the engine pub_digits profile (aligned with ",
      "Medical Blocks / prior HHR×SOFA deliveries): HRs and 95% CIs use ",
      "three decimal places (including trailing zeros); P values use three ",
      "decimals with <0.001 / >0.999 fences (never bare 0); descriptive ",
      "means/SDs/% use up to three decimals with trailing-zero trim; counts use ",
      "thousands separators. Display labels omit programming underscores; ",
      "publication fonts are Times New Roman (Times-compatible embedded serif)."
    ),
    "",
    "## Software",
    "",
    paste0(
      "Analyses were performed in **R ", R.version$version.string, "** (",
      R.version$platform, "). Key packages and roles are listed in ",
      "Methods_software_versions.txt (generated at finalize)."
    ),
    ""
  )
  writeLines(lines, methods_md, useBytes = TRUE)
}

ver_txt <- file.path(sr, "Methods_software_versions.txt")
if (!file.exists(ver_txt) || file.info(ver_txt)$size < 50) {
  message("[4b] write software versions…")
  pkgs <- c(
    "survival", "survminer", "mice", "rms", "Hmisc", "ggplot2", "patchwork",
    "dplyr", "data.table", "openxlsx", "tableone", "mediation", "car",
    "pROC", "shapviz", "fastshap", "forestploter", "gridExtra"
  )
  vers <- vapply(pkgs, function(p) {
    if (requireNamespace(p, quietly = TRUE)) as.character(utils::packageVersion(p)) else "NA"
  }, character(1))
  sink(ver_txt)
  cat("Software versions (analysis environment)\n")
  cat("Generated:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"), "\n")
  cat("R:", R.version$version.string, "\n")
  cat("Platform:", R.version$platform, "\n\n")
  cat("R packages:\n")
  for (p in pkgs) cat(sprintf("  %s %s\n", p, vers[[p]]))
  cat("\nNote: Versions reflect the machine that finalized this index.\n")
  sink()
}

## 4c) Figure S1 必须 quartile（与 Table1/2 硬对齐；禁 tertile 残留）
s1_pdf <- file.path(sr, "Figures", "pdf", "Figure S1. Inclusion exclusion flowchart.pdf")
need_s1 <- TRUE
if (file.exists(s1_pdf)) {
  txt <- tryCatch(
    system2("pdftotext", c("-layout", s1_pdf, "-"), stdout = TRUE, stderr = FALSE),
    error = function(e) character(0)
  )
  need_s1 <- any(grepl("tertile|T1/T3", txt, ignore.case = TRUE)) ||
    !any(grepl("quartile|Q1/Q4", txt, ignore.case = TRUE))
}
if (isTRUE(need_s1)) {
  message("[4c] redraw Figure S1 flowchart (quartile lock)…")
  s1_script <- file.path(eng, "run/sepsis_jin_prognosis/redraw_jin_fig_s1_flowchart.R")
  if (file.exists(s1_script)) {
    status <- system2(
      "Rscript",
      c(s1_script, "--project", project, "--index", index),
      env = c(sprintf("MEDICAL_BLOCKS_ROOT=%s", eng))
    )
    if (!identical(as.integer(status), 0L)) {
      warning("Figure S1 redraw failed; check tertile residue manually")
    }
  }
}

## 5) prune
message("[5] prune delivery root…")
tryCatch(
  pub_prune_delivery_root(sr, figures_tables_only = FALSE),
  error = function(e) warning("prune: ", conditionMessage(e))
)

message("DONE ", sr)
message("NOTE: Nature P0 清零后须跑 Aiya-NB004 中期 PDF，再 prune 一次（Phase 7）。")
invisible(TRUE)
