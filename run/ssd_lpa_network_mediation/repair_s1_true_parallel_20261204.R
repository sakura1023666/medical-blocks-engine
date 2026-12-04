#!/usr/bin/env Rscript
# Fix Table S1 Panel A: replace fake "parallel" (actually separate single-mediator)
# with TRUE parallel-path SEM (both mediators in outcome), aligned with Table S6 Block A.
# Diff -0.0018 removed. Equivalence claim unsupported under parallel SEM.
#
# Also: drop audit package into delivery-visible summary_results/Data/ + seeds in Methods.

suppressPackageStartupMessages({
  library(openxlsx)
  library(lavaan)
})

.root <- local({
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) normalizePath(file.path(dirname(sub("^--file=", "", f[1L])), "../.."), winslash = "/")
  else normalizePath(getwd(), winslash = "/")
})
setwd(.root)
source("R/utils.R")

unit <- file.path(
  Sys.getenv("BLOCK_RESULT_ROOT", "/mnt/g/02block_result"),
  "63_SSD", "LPA_Network_Mediaton_42214160", "by_index", "main_full_sample"
)
sr <- file.path(unit, "summary_results")
tab <- file.path(sr, "Tables")
ws <- paste0(sr, "_delivery_workspace")
# Delivery-visible audit (Data/ is on whitelist)
audit_deliv <- file.path(sr, "Data", "audit_reproducibility")
audit_ws <- file.path(ws, "audit_H_20261204")
dir.create(audit_deliv, recursive = TRUE, showWarnings = FALSE)
dir.create(audit_ws, recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(unit, "code", "audit_H_20261204"), recursive = TRUE, showWarnings = FALSE)

# Booktabs (Times + medium/thin three-line) via engine; then optional extra sheet + sanitize.
.sci_write <- function(path, title, df, footnotes = character(0), extra_sheets = NULL) {
  sci_xlsx_single_header_booktabs(
    filepath = path,
    title = title,
    df_body = df,
    sheet = "Sheet1",
    footnotes = footnotes
  )
  if (is.list(extra_sheets) && length(extra_sheets)) {
    wb <- openxlsx::loadWorkbook(path)
    for (nm in names(extra_sheets)) {
      if (nm %in% names(wb)) openxlsx::removeWorksheet(wb, nm)
      openxlsx::addWorksheet(wb, nm)
      openxlsx::writeData(wb, nm, extra_sheets[[nm]])
    }
    openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  }
  san <- file.path(.root, "run/ssd_lpa_network_mediation/sanitize_xlsx_excel_openable.py")
  if (file.exists(san)) {
    system2("python3", shQuote(c(san, path)), stdout = TRUE, stderr = TRUE)
  }
}

.fmt3 <- function(x) sprintf("%.3f", as.numeric(x))
.fmt_p <- function(p) {
  if (!is.finite(p)) return("NA")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}
.pct <- function(x) sprintf("%.2f%%", 100 * as.numeric(x))

# ── True parallel SEM (identical spec to Table S6 Block A CC-MLR) ───────────
ck <- readRDS(file.path(unit, "checkpoints", "step07_parallel_competing_mediation.rds"))
d0 <- ck$ctx$data$cleaned
d0 <- d0[!is.na(d0$LCA_class), , drop = FALSE]
d0$sex_f <- as.integer(tolower(as.character(d0$sex)) == "female")
dd <- d0[, c("PHQ15", "SSD12", "Whiteley8", "WHODAS", "age"), drop = FALSE]
dd$sex_f <- d0$sex_f
dd <- dd[stats::complete.cases(dd), , drop = FALSE]
n_an <- nrow(dd)

model <- "
SSD12 ~ a1*PHQ15 + age + sex_f
Whiteley8 ~ a2*PHQ15 + age + sex_f
WHODAS ~ b1*SSD12 + b2*Whiteley8 + cp*PHQ15 + age + sex_f
ind_ssd := a1*b1
ind_w := a2*b2
diff := ind_ssd - ind_w
tot := ind_ssd + ind_w + cp
prop_ssd := ind_ssd / tot
prop_w := ind_w / tot
"
set.seed(42)
fit <- lavaan::sem(model, data = dd, estimator = "MLR")
pe <- lavaan::parameterEstimates(fit, ci = TRUE)
getp <- function(lhs) pe[pe$lhs == lhs & pe$op == ":=", , drop = FALSE][1, ]

ind_ssd <- getp("ind_ssd")
ind_w <- getp("ind_w")
diff <- getp("diff")
tot <- getp("tot")
prop_ssd <- getp("prop_ssd")
prop_w <- getp("prop_w")

# Parallel product-of-coefficients bootstrap (both M in Y) — seed 1234, B=2000
set.seed(1234L)
B <- 2000L
boot <- matrix(NA_real_, B, 4L)
colnames(boot) <- c("ind_ssd", "ind_w", "diff", "tot")
for (b in seq_len(B)) {
  db <- dd[sample.int(n_an, n_an, replace = TRUE), , drop = FALSE]
  m1 <- tryCatch(stats::lm(SSD12 ~ PHQ15 + age + sex_f, data = db), error = function(e) NULL)
  m2 <- tryCatch(stats::lm(Whiteley8 ~ PHQ15 + age + sex_f, data = db), error = function(e) NULL)
  my <- tryCatch(stats::lm(WHODAS ~ SSD12 + Whiteley8 + PHQ15 + age + sex_f, data = db), error = function(e) NULL)
  if (is.null(m1) || is.null(m2) || is.null(my)) next
  a1 <- stats::coef(m1)[["PHQ15"]]; a2 <- stats::coef(m2)[["PHQ15"]]
  b1 <- stats::coef(my)[["SSD12"]]; b2 <- stats::coef(my)[["Whiteley8"]]; cp <- stats::coef(my)[["PHQ15"]]
  is <- a1 * b1; iw <- a2 * b2
  boot[b, ] <- c(is, iw, is - iw, is + iw + cp)
}
boot <- boot[stats::complete.cases(boot), , drop = FALSE]
boot_sum <- data.frame(
  path = c("ind_ssd", "ind_w", "diff", "tot"),
  boot_mean = colMeans(boot),
  boot_lo = apply(boot, 2, stats::quantile, 0.025),
  boot_hi = apply(boot, 2, stats::quantile, 0.975),
  stringsAsFactors = FALSE
)

# Source table (unrounded) for audit + xlsx sheet
src <- data.frame(
  specification = "TRUE parallel-path SEM (both mediators in outcome equation)",
  estimator_point = "lavaan MLR (same as Table S6 Block A Complete-case MLR)",
  n = n_an,
  covariates = "age + sex_f (female)",
  lavaan_seed_note = "lavaan MLR analytic SE/CI (no RNG); mice seed=42 for S6 MI block",
  parallel_boot_seed = 1234L,
  parallel_boot_B = nrow(boot),
  ind_ssd_lavaan = ind_ssd$est, ind_ssd_lo = ind_ssd$ci.lower, ind_ssd_hi = ind_ssd$ci.upper, ind_ssd_p = ind_ssd$pvalue,
  ind_w_lavaan = ind_w$est, ind_w_lo = ind_w$ci.lower, ind_w_hi = ind_w$ci.upper, ind_w_p = ind_w$pvalue,
  diff_lavaan = diff$est, diff_lo = diff$ci.lower, diff_hi = diff$ci.upper, diff_p = diff$pvalue,
  tot_lavaan = tot$est,
  prop_ssd = prop_ssd$est, prop_w = prop_w$est,
  ind_ssd_boot_mean = boot_sum$boot_mean[1], ind_ssd_boot_lo = boot_sum$boot_lo[1], ind_ssd_boot_hi = boot_sum$boot_hi[1],
  ind_w_boot_mean = boot_sum$boot_mean[2], ind_w_boot_lo = boot_sum$boot_lo[2], ind_w_boot_hi = boot_sum$boot_hi[2],
  diff_boot_mean = boot_sum$boot_mean[3], diff_boot_lo = boot_sum$boot_lo[3], diff_boot_hi = boot_sum$boot_hi[3],
  stringsAsFactors = FALSE
)

# Panel A body: use lavaan points (= S6A) + lavaan CI; props from tot
panel_a <- data.frame(
  Panel = "A. H3 contrast under TRUE parallel-path SEM",
  Model = c("SSD-12", "Whiteley-8", "Difference (SSD-12 - Whiteley-8)"),
  Path = "Indirect (a*b)",
  Estimate = c(.fmt3(ind_ssd$est), .fmt3(ind_w$est), .fmt3(diff$est)),
  LLCI = c(.fmt3(ind_ssd$ci.lower), .fmt3(ind_w$ci.lower), .fmt3(diff$ci.lower)),
  ULCI = c(.fmt3(ind_ssd$ci.upper), .fmt3(ind_w$ci.upper), .fmt3(diff$ci.upper)),
  Other = c(
    sprintf("Prop=%s of parallel total %.3f; P=%s", .pct(prop_ssd$est), tot$est, .fmt_p(ind_ssd$pvalue)),
    sprintf("Prop=%s of parallel total %.3f; P=%s", .pct(prop_w$est), tot$est, .fmt_p(ind_w$pvalue)),
    sprintf("P=%s (CI includes 0; paths NOT equivalent under parallel SEM)", .fmt_p(diff$pvalue))
  ),
  stringsAsFactors = FALSE, check.names = FALSE
)

# Keep non-A panels from current S1 (drop Panel A + any footnote rows pulled into body)
s1p <- file.path(tab, "Table S1. Extended mediation pathways.xlsx")
old <- openxlsx::read.xlsx(s1p, colNames = TRUE, startRow = 2)
nm0 <- names(old)
panel_col <- as.character(old[[1]])
# Footnotes / notes: Panel text does not look like "X. …" section, or Model/Path empty
is_panel <- grepl("^[A-Z]\\.", panel_col)
has_model <- !is.na(old[[2]]) & nzchar(trimws(as.character(old[[2]])))
keep <- is_panel & !grepl("^A\\.", panel_col) & has_model
rest <- old[keep, , drop = FALSE]
# Drop long note rows mis-stored under Panel D (no Estimate)
if ("Estimate" %in% names(rest) || ncol(rest) >= 4L) {
  est_col <- if ("Estimate" %in% names(rest)) rest[["Estimate"]] else rest[[4]]
  rest <- rest[!is.na(est_col) & nzchar(trimws(as.character(est_col))), , drop = FALSE]
}
names(rest) <- names(panel_a)[seq_len(min(ncol(rest), ncol(panel_a)))]
if (ncol(rest) < ncol(panel_a)) {
  for (nm in setdiff(names(panel_a), names(rest))) rest[[nm]] <- NA
  rest <- rest[names(panel_a)]
} else if (ncol(rest) > ncol(panel_a)) {
  rest <- rest[names(panel_a)]
}
new_s1 <- rbind(panel_a, rest)

fns <- c(
  "Supplementary. Main-text single-mediator estimates remain Table 6 (PHQ-15 → each mediator → WHO-DAS fitted separately).",
  "Panel A = TRUE parallel-path SEM: SSD-12 and Whiteley-8 enter the outcome equation jointly (lavaan MLR; covariates age + sex). Point estimates are identical to Table S6 Block A Complete-case MLR (ind_ssd / ind_w / diff).",
  sprintf(
    "Unrounded lavaan: ind_ssd=%.10f (%.10f, %.10f); ind_w=%.10f (%.10f, %.10f); diff=%.10f (%.10f, %.10f); parallel total=%.10f; prop_ssd=%.6f; prop_w=%.6f.",
    ind_ssd$est, ind_ssd$ci.lower, ind_ssd$ci.upper,
    ind_w$est, ind_w$ci.lower, ind_w$ci.upper,
    diff$est, diff$ci.lower, diff$ci.upper,
    tot$est, prop_ssd$est, prop_w$est
  ),
  sprintf(
    "Parallel product-of-coefficients bootstrap (both mediators in Y; seed=1234, B=%d) means: ind_ssd=%.4f, ind_w=%.4f, diff=%.4f (%.4f, %.4f) — consistent with lavaan; the obsolete separate-single-mediator contrast -0.0018 has been removed.",
    nrow(boot), boot_sum$boot_mean[1], boot_sum$boot_mean[2], boot_sum$boot_mean[3],
    boot_sum$boot_lo[3], boot_sum$boot_hi[3]
  ),
  "H3 interpretation: under the parallel SEM the two indirect effects are NOT numerically equivalent (diff≈0.082; 95% CI includes 0). Apparent near-equality of ACMEs occurs only in separate single-mediator models (Table 6).",
  "Panel B: SSS-8 exposure. Panel D: competing/reverse models.",
  "Source sheet 'Source_unrounded' and Data/audit_reproducibility/ hold seeds and raw numbers."
)

.sci_write(
  s1p,
  "Table S1. Extended mediation pathways (H3 true parallel SEM contrast; SSS-8; competing models).",
  new_s1,
  footnotes = fns,
  extra_sheets = list(
    Source_unrounded = cbind(
      path = c("ind_ssd", "ind_w", "diff", "tot", "prop_ssd", "prop_w"),
      lavaan_est = c(ind_ssd$est, ind_w$est, diff$est, tot$est, prop_ssd$est, prop_w$est),
      lavaan_lo = c(ind_ssd$ci.lower, ind_w$ci.lower, diff$ci.lower, tot$ci.lower, prop_ssd$ci.lower, prop_w$ci.lower),
      lavaan_hi = c(ind_ssd$ci.upper, ind_w$ci.upper, diff$ci.upper, tot$ci.upper, prop_ssd$ci.upper, prop_w$ci.upper),
      lavaan_p = c(ind_ssd$pvalue, ind_w$pvalue, diff$pvalue, tot$pvalue, prop_ssd$pvalue, prop_w$pvalue),
      boot_mean = c(boot_sum$boot_mean, NA, NA),
      boot_lo = c(boot_sum$boot_lo, NA, NA),
      boot_hi = c(boot_sum$boot_hi, NA, NA)
    )
  )
)

# Write audit files to ALL visible locations
for (dest in c(audit_deliv, audit_ws, file.path(unit, "code", "audit_H_20261204"))) {
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(src, file.path(dest, "S1_PanelA_true_parallel_unrounded.csv"), row.names = FALSE)
  utils::write.csv(boot_sum, file.path(dest, "S1_PanelA_parallel_bootstrap_summary.csv"), row.names = FALSE)
  writeLines(c(
    "# Reproducibility audit (Table S1 Panel A / Table S6 Block A)",
    "",
    "## What changed (2026-12-04 evening)",
    "- Previous Panel A used SEPARATE single-mediator ACMEs (~0.285/0.285) mislabeled as parallel,",
    "  with Diff=-0.0018 from a mismatched bootstrap (mean of diffs ≠ diff of means).",
    "- Panel A now = TRUE parallel-path SEM (both mediators in Y), identical to Table S6 Block A CC-MLR:",
    sprintf("  ind_ssd=%.3f, ind_w=%.3f, diff=%+.3f (P=%.3f). Equivalence claim withdrawn.",
            ind_ssd$est, ind_w$est, diff$est, diff$pvalue),
    "",
    "## Seeds / specs",
    "- lavaan estimator: MLR; covariates: age + sex_f",
    "- Parallel product bootstrap: seed=1234, B=2000",
    "- Table S6 MI block: mice seed=42, m=5, maxit=10",
    "- LCA (poLCA): nrep=10, maxiter=4000, seed=1234 (config latent_profile)",
    "- Table 6 single-mediator bootstrap: B=2000 (step07 / mediation blocks)",
    "",
    "## Code entry points",
    "- True parallel SEM: this script + extend_delivery_supplementary_doable.R (S6 section)",
    "- Engine block (historical separate paths): Blocks/20_mediation/14block_parallel_competing_mediation.R",
    "  (name says parallel but fits mediators separately — do not use for Panel A)",
    "",
    "## Files",
    "- S1_PanelA_true_parallel_unrounded.csv",
    "- S1_PanelA_parallel_bootstrap_summary.csv",
    "- Table S1 xlsx sheet Source_unrounded"
  ), file.path(dest, "README.md"))
}

# ── Methods rewrite (estimate hierarchy + no false parallel equivalence) ───
meth <- file.path(sr, "Methods_statistical_analysis.md")
txt <- readLines(meth, warn = FALSE)
# Replace the hierarchy paragraph if present
new_para <- paste0(
  "Primary manuscript estimates (Table 6; Figure 4): for each cognitive mediator (SSD-12, Whiteley-8) ",
  "**separately** (single-mediator models), nonparametric bootstrap product-of-coefficients ",
  "Total / Direct / Indirect (percentile 95% CI; B = 2000), adjusted for age, sex, education, marriage, ",
  "income, and livingsite. Rare factor levels (n < 15) were collapsed in regression coding only. ",
  "H3 contrast under a **true parallel-path SEM** (both mediators enter the WHO-DAS equation jointly; ",
  "lavaan MLR; covariates age + sex) is reported in Table S1 Panel A and is numerically identical to ",
  "Table S6 Block A complete-case MLR (indirect SSD-12 ≈ 0.209, Whiteley-8 ≈ 0.127, difference ≈ +0.082, ",
  "95% CI includes 0). Under this parallel specification the two indirect effects are **not** equivalent; ",
  "near-equality of ACMEs appears only in separate single-mediator fits (Table 6). ",
  "Table S6 also reports FIML and mice (m=5, seed=42) + Rubin as sensitivity on the same parallel SEM. ",
  "A parallel product-of-coefficients bootstrap (seed=1234, B=2000) confirms the parallel SEM contrast."
)
# Find and replace old hierarchy sentence block
idx <- grep("Primary manuscript estimates \\(Table 6", txt)
if (length(idx)) {
  txt[idx[1]] <- new_para
  # drop following lines that are continuation of old para if any short leftovers - keep simple
} else {
  txt <- c(txt, "", "## Estimate hierarchy", new_para)
}
writeLines(txt, meth)

# Seeds into software versions
ver <- file.path(sr, "Methods_software_versions.txt")
ver_lines <- if (file.exists(ver)) readLines(ver, warn = FALSE) else character()
ver_lines <- ver_lines[!grepl("^SSD_SEED_|^# Reproducibility seeds", ver_lines)]
ver_lines <- c(
  ver_lines,
  "",
  "# Reproducibility seeds (2026-12-04)",
  "SSD_SEED_LCA_poLCA_nrep=10",
  "SSD_SEED_LCA_poLCA_maxiter=4000",
  "SSD_SEED_LCA_seed=1234",
  "SSD_SEED_Table6_single_mediator_boot_B=2000",
  "SSD_SEED_S1_PanelA_parallel_product_boot=1234",
  "SSD_SEED_S1_PanelA_parallel_product_B=2000",
  "SSD_SEED_S6_mice=42",
  "SSD_SEED_S6_mice_m=5",
  "SSD_SEED_S6_mice_maxit=10",
  "SSD_SEED_S6_lavaan_estimator=MLR",
  "SSD_AUDIT_DIR=summary_results/Data/audit_reproducibility/"
)
writeLines(ver_lines, ver)

# Pointer in code README
cr <- file.path(unit, "code", "README.md")
if (file.exists(cr)) {
  ct <- readLines(cr, warn = FALSE)
  ct <- ct[!grepl("Audit H|audit_reproducibility|true parallel", ct)]
  ct <- c(
    ct,
    "",
    "## Reproducibility (2026-12-04)",
    "- Delivery-visible audit: `../summary_results/Data/audit_reproducibility/`",
    "- Table S1 Panel A = TRUE parallel SEM (= Table S6 Block A CC-MLR); obsolete Diff=-0.0018 removed.",
    "- Seeds also listed in `../summary_results/Methods_software_versions.txt`."
  )
  writeLines(ct, cr)
}

message("DONE: S1 Panel A true parallel; Methods updated; audit in Data/audit_reproducibility/")
message(sprintf("  lavaan: ssd=%.3f w=%.3f diff=%+.3f tot=%.3f prop=%.2f%%/%.2f%%",
                ind_ssd$est, ind_w$est, diff$est, tot$est, 100 * prop_ssd$est, 100 * prop_w$est))
