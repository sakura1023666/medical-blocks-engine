#!/usr/bin/env Rscript
# PE × alteplase — 薄封装：收口逻辑在 R/ipw_dual_db_pub.R
#   Rscript run/ipw_pe_alteplase/finalize_summary_result.R --project <根>
# 默认：Jin 表白名单 + Jin 小数位 + Times/禁下划线 + Data/项目信息 + 中期(无日期) + prune

suppressPackageStartupMessages({
  if (!requireNamespace("cli", quietly = TRUE)) stop("need cli")
})

args <- commandArgs(trailingOnly = TRUE)
.arg <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) return(default)
  args[[i + 1L]]
}
.has <- function(flag) isTRUE(flag %in% args)

proj <- .arg("--project", "G:/02block_result/47_PE/Medication_regimen_model_alteplase_ipw")
if (!dir.exists(proj)) {
  proj <- "/mnt/g/02block_result/47_PE/Medication_regimen_model_alteplase_ipw"
}
stopifnot(dir.exists(proj))

engine <- {
  cands <- c(Sys.getenv("MEDICAL_BLOCKS_ROOT", ""), "E:/01block/01Block-new-Final",
             "/mnt/e/01block/01Block-new-Final")
  cands[dir.exists(cands) & nzchar(cands)][[1L]]
}
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
if (!nzchar(Sys.getenv("MEDICAL_BLOCKS_PYTHON", "")) && file.exists("/usr/bin/python3")) {
  Sys.setenv(MEDICAL_BLOCKS_PYTHON = "/usr/bin/python3")
}

source(file.path(engine, "R/utils.R"), local = TRUE)
source(file.path(engine, "R/pub_software_versions.R"), local = TRUE)
source(file.path(engine, "R/pub_figure_export.R"), local = TRUE)
source(file.path(engine, "R/pub_xlsx_surgical.R"), local = TRUE)
source(file.path(engine, "R/pub_delivery_prune.R"), local = TRUE)
source(file.path(engine, "R/ipw_dual_db_pub.R"), local = TRUE)

client <- .arg("--client", "享受呼吸的快乐")
no_midterm <- .has("--no-midterm")
no_prune <- .has("--no-prune")

methods_lines <- c(
  "# Methods — Statistical analysis",
  "",
  "## Study question",
  "",
  paste0(
    "Among adults with pulmonary embolism (PE) classified as guideline risk groups D or E ",
    "(D1/D2/E1/E2) in ICU databases (MIMIC and eICU), we estimated the association between ",
    "alteplase exposure (prescription or infusion; yes vs no) and 28-day all-cause mortality, ",
    "using propensity-score inverse probability weighting (IPW) aligned with Jin et al. (2026) ",
    "medication-regimen / sIPTW reporting."
  ),
  "",
  "## Data and cohorts",
  "",
  paste0(
    "- **Primary database:** MIMIC-IV ICU; acute PE extraction restricted to guideline D/E ",
    "(D1/D2/E1/E2); D/E pool N=1,158 (D1=186, D2=592, E1=168, E2=212); after dropping missing ",
    "28-day survival time (n=14), analytic N=1,144 (alteplase n=317). Table 1 / KM / Cox share ",
    "this complete-case N."
  ),
  paste0(
    "- **External database:** eICU; same D/E restriction among stays with available ICU baseline ",
    "(D/E with baseline N=1,620; D1=566, D2=354, E1=663, E2=37); after dropping missing 28-day ",
    "survival status (n=15), analytic N=1,605 (alteplase n=103)."
  ),
  paste0(
    "- **Exposure (MAIN):** alteplase yes if either a prescription record or an intravenous ",
    "infusion record is positive; otherwise no. Prescription-only coding is reserved for ",
    "sensitivity if needed."
  ),
  "- **Outcome:** 28-day all-cause death (hospital survival time censored at 28 days).",
  "- Dual-database column harmonization preceded modeling; Table 1 variables were locked to a shared list and order.",
  "- Guideline D/E labels define the analysis population and are excluded from propensity covariates.",
  "",
  "## Missing data",
  "",
  paste0(
    "Multiple imputation by chained equations (MICE; m=5, CART, maxit=5, seed=1234) was used for ",
    "covariates with missingness. The outcome and exposure were not entered into the imputation ",
    "predictor matrix. Weighted/operational displays used the first completed dataset. ",
    "Imputation-before/after baseline screens are retained in unit working folders only and are ",
    "not part of the Jin-aligned publication table pack."
  ),
  "",
  "## Propensity score and weighting",
  "",
  paste0(
    "A logistic propensity-score model for alteplase used Model-2 prognostic covariates ",
    "(from the univariate → VIF → multivariable path). Stabilized IPTW (sIPTW) was applied ",
    "for the primary weighted analyses. Covariate balance before/after weighting is reported ",
    "in Table 1-MIMIC / Table 2-eICU (Overall / No alteplase / Alteplase / P / SMD unweighted & weighted) ",
    "and Figure S1 (PS distribution + SMD Love plot). Balance threshold: absolute SMD < 0.1."
  ),
  "",
  "## Primary association",
  "",
  paste0(
    "IPW-weighted Kaplan–Meier curves and IPW-weighted Cox hazard ratios (Figure 2); ",
    "unweighted KM as sensitivity display (Figure S2). Multivariable Cox ",
    "(Crude / Model 1 = Age / Model 2 = full adjustment) and overlap-weighted Cox ",
    "(ATO via WeightIt) were run as sensitivity analyses and are not numbered as Jin ",
    "supplementary tables."
  ),
  "",
  "## Subgroup, STEPP, calibration",
  "",
  "- **Figure 3:** IPTW-adjusted subgroup forest (locked variables dual-DB aligned).",
  "- **Figure 4:** Age-stratified IPW KM (<65 / ≥65), dual-panel stacked.",
  "- **Figure 5:** STEPP of 28-day survival across Cox linear-predictor composite risk, dual-panel stacked.",
  "- **Figure S3:** Calibration and ROC of the 28-day prediction model, dual-panel stacked.",
  "",
  "## Publication tables (Jin pack) and digit style",
  "",
  "Aligned with Jin et al. main text + Supplementary Appendix; dual-DB continuous numbering:",
  "",
  "| Table | Content |",
  "|-------|---------|",
  "| Table 1-MIMIC | Baseline characteristics before and after sIPTW (development) |",
  "| Table 2-eICU | Baseline characteristics before and after sIPTW (external validation) |",
  "| Table S1-MIMIC | Uno's concordance index at 28 days |",
  "| Table S3-eICU | Uno's concordance index at 28 days |",
  "",
  paste0(
    "Digit style (engine-locked to Jin): categorical % one decimal; continuous mean (SD) two decimals; ",
    "P values NEJM/ICMJE variable digits; unweighted SMD two decimals; weighted SMD three decimals; ",
    "counts with thousands separators; Uno C-index and 95% CI two decimals ",
    "(e.g. 0.68 and (0.64, 0.72)); figure HR/CI two decimals. Display layer: Times New Roman; no underscores."
  ),
  "",
  "## Software",
  "",
  "See `Methods_software_versions.txt` in this folder (R and packages used on the delivered path).",
  "",
  ""
)

res <- ipw_finalize_summary_result(
  project_root = proj,
  followup_days = 28L,
  methods_lines = methods_lines,
  readme_lines = NULL,
  table_keep_mode = "jin_main",
  apply_jin_digits = TRUE,
  write_midterm = !isTRUE(no_midterm),
  midterm_client = client,
  midterm_no_date = TRUE,
  prune_delivery = !isTRUE(no_prune),
  extra_pkgs = c(
    "WeightIt", "survey", "MatchIt", "cobalt",
    "forestploter", "survminer", "magick", "ipw", "tableone"
  ),
  software_roles = c(
    survival = "Cox models / Surv objects",
    survminer = "Kaplan–Meier and risk tables",
    WeightIt = "Overlap weights (ATO)",
    survey = "IPTW-weighted designs / subgroup",
    tableone = "Baseline Table 1 + SMD",
    mice = "Multiple imputation",
    forestploter = "Subgroup forest (Fig 3)",
    ggplot2 = "STEPP / calibration panels",
    magick = "Dual-panel figure composition",
    openxlsx = "SCI three-line xlsx",
    ipw = "Stabilized IPTW utilities"
  )
)
cli::cli_alert_success("summary_result ready -> {res$summary_root}")
print(list(
  tables = list.files(file.path(res$summary_root, "Tables")),
  figures_pdf = list.files(file.path(res$summary_root, "Figures", "pdf")),
  root = list.files(res$summary_root),
  midterm_ok = isTRUE(res$midterm$ok)
))
if (!isTRUE(res$ok)) quit(status = 1L)
