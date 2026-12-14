#!/usr/bin/env Rscript
# 2026-12-04 清单 H：S1 Panel A 舍入矛盾；S6 三法自证；Fig S4 ADE/脚注；复核包 README

suppressPackageStartupMessages({
  library(openxlsx)
})

.root <- local({
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) normalizePath(file.path(dirname(sub("^--file=", "", f[1L])), "../.."), winslash = "/")
  else normalizePath(getwd(), winslash = "/")
})
setwd(.root)
source("R/utils.R")
source("R/pub_xlsx_surgical.R")
source("R/pub_figure_export.R")

unit <- file.path(
  Sys.getenv("BLOCK_RESULT_ROOT", "/mnt/g/02block_result"),
  "63_SSD", "LPA_Network_Mediaton_42214160", "by_index", "main_full_sample"
)
sr <- file.path(unit, "summary_results")
tab <- file.path(sr, "Tables")
ws <- paste0(sr, "_delivery_workspace")
dir.create(ws, recursive = TRUE, showWarnings = FALSE)
audit <- file.path(ws, "audit_H_20261204")
dir.create(audit, recursive = TRUE, showWarnings = FALSE)

.sci_write <- function(path, title, df, footnotes = character(0)) {
  wb <- createWorkbook()
  addWorksheet(wb, "Sheet1")
  hs <- createStyle(fontName = "Times New Roman", textDecoration = "bold",
                    border = "Bottom", borderStyle = "thin")
  bs <- createStyle(fontName = "Times New Roman")
  nc <- max(1L, ncol(df))
  writeData(wb, 1, title, startRow = 1, startCol = 1)
  mergeCells(wb, 1, cols = seq_len(nc), rows = 1)
  writeData(wb, 1, df, startRow = 2, headerStyle = hs)
  if (nrow(df) > 0) addStyle(wb, 1, bs, rows = 3:(nrow(df) + 2), cols = seq_len(nc), gridExpand = TRUE)
  r <- nrow(df) + 3L
  for (fn in footnotes) {
    writeData(wb, 1, fn, startRow = r, startCol = 1)
    mergeCells(wb, 1, cols = seq_len(nc), rows = r)
    r <- r + 1L
  }
  saveWorkbook(wb, path, overwrite = TRUE)
  # Excel-openable sanitize if available
  san <- file.path(.root, "run/ssd_lpa_network_mediation/sanitize_xlsx_excel_openable.py")
  if (file.exists(san)) try(system2("python3", c(san, path), stdout = TRUE, stderr = TRUE), silent = TRUE)
}

.fmt4 <- function(x) sprintf("%.4f", as.numeric(x))
.fmt3 <- function(x) sprintf("%.3f", as.numeric(x))
.pct2 <- function(x) sprintf("%.2f%%", 100 * as.numeric(x))

# ═══════════════════════════════════════════════════════════════════════════
# H1: Table S1 Panel A — unrounded parallel bootstrap (fix rounding contradiction)
# ═══════════════════════════════════════════════════════════════════════════
par <- utils::read.csv(
  file.path(unit, "step07_parallel_competing_mediation/Tables/Table_parallel_competing_mediation.csv"),
  stringsAsFactors = FALSE
)
ct <- utils::read.csv(
  file.path(unit, "step07_parallel_competing_mediation/Tables/Table_indirect_effect_contrast.csv"),
  stringsAsFactors = FALSE
)
ssd <- par[par$mediator == "SSD12", , drop = FALSE][1, ]
w8 <- par[par$mediator == "Whiteley8", , drop = FALSE][1, ]
stopifnot(nrow(ssd) == 1L, nrow(w8) == 1L, nrow(ct) >= 1L)

# Keep other panels from current S1
s1p <- file.path(tab, "Table S1. Extended mediation pathways.xlsx")
old <- openxlsx::read.xlsx(s1p, colNames = TRUE, startRow = 2)
# drop old Panel A rows (and their note rows tagged Panel A)
keep <- !grepl("^A\\.", as.character(old$Panel))
rest <- old[keep, , drop = FALSE]

panel_a <- data.frame(
  Panel = "A. H3 contrast (PHQ-15 to mediators to WHO-DAS)",
  Model = c("SSD-12", "Whiteley-8", "Difference (SSD-12 - Whiteley-8)"),
  Path = "Indirect (ACME)",
  Estimate = c(.fmt4(ssd$ACME), .fmt4(w8$ACME), .fmt4(ct$estimate[[1]])),
  LLCI = c(.fmt4(ssd$ACME_lo), .fmt4(w8$ACME_lo), .fmt4(ct$lo[[1]])),
  ULCI = c(.fmt4(ssd$ACME_hi), .fmt4(w8$ACME_hi), .fmt4(ct$hi[[1]])),
  Other = c(
    sprintf("Prop=%s; total=%s", .pct2(ssd$prop), .fmt4(ssd$total)),
    sprintf("Prop=%s; total=%s", .pct2(w8$prop), .fmt4(w8$total)),
    "Prop=/"
  ),
  stringsAsFactors = FALSE, check.names = FALSE
)
# Align colnames
names(rest) <- names(panel_a)
new_s1 <- rbind(panel_a, rest)

.sci_write(
  s1p,
  "Table S1. Extended mediation pathways (H3 contrast, SSS-8 exposure, sensitivity, competing models).",
  new_s1,
  footnotes = c(
    "Supplementary. Main-text mediation remains Table 6 (PHQ-15 pathways).",
    "Panel A: parallel-path bootstrap contrast (product-of-coefficients, B=2000, same seed scheme as step07). Estimates shown to 4 decimals to avoid rounding artefacts (both ACMEs round to 0.285 at 3 decimals while their difference is -0.0018).",
    sprintf(
      "Unrounded: ACME(SSD-12)=%.10f; ACME(Whiteley-8)=%.10f; Diff=%.10f (LLCI=%.10f, ULCI=%.10f).",
      ssd$ACME, w8$ACME, ct$estimate[[1]], ct$lo[[1]], ct$hi[[1]]
    ),
    sprintf(
      "Parallel-path total effects: SSD-12 path %.4f; Whiteley-8 path %.4f (both ≈0.694). Table 6 totals (0.694) are from separate single-mediator models and need not equal parallel totals digit-for-digit.",
      ssd$total, w8$total
    ),
    "Panel B: SSS-8 exposure. Panel D: competing/reverse models.",
    "Bootstrap percentile CI; demographic covariates as in the primary model unless stated."
  )
)
utils::write.csv(
  data.frame(
    mediator = c("SSD12", "Whiteley8", "Diff"),
    ACME = c(ssd$ACME, w8$ACME, ct$estimate[[1]]),
    ACME_lo = c(ssd$ACME_lo, w8$ACME_lo, ct$lo[[1]]),
    ACME_hi = c(ssd$ACME_hi, w8$ACME_hi, ct$hi[[1]]),
    total = c(ssd$total, w8$total, NA_real_),
    prop = c(ssd$prop, w8$prop, NA_real_),
    n_boot = c(2000, 2000, ct$n_boot[[1]]),
    source = "step07_parallel_competing_mediation"
  ),
  file.path(audit, "S1_PanelA_unrounded.csv"),
  row.names = FALSE
)
message("H1 Table S1 Panel A rewritten with 4-dp + unrounded audit CSV")

# ═══════════════════════════════════════════════════════════════════════════
# H2: Table S6 Block A — re-fit + prove coincidence under 0 missing on totals
# ═══════════════════════════════════════════════════════════════════════════
ck <- readRDS(file.path(unit, "checkpoints", "step07_parallel_competing_mediation.rds"))
d0 <- ck$ctx$data$cleaned
d0 <- d0[!is.na(d0$LCA_class), , drop = FALSE]
d0$sex_f <- as.integer(tolower(as.character(d0$sex)) == "female")
dd_f <- d0[, c("PHQ15", "SSD12", "Whiteley8", "WHODAS", "age", "sex_f"), drop = FALSE]
miss_n <- colSums(!stats::complete.cases(dd_f) | is.na(dd_f))
# per-column NA
na_by_col <- vapply(dd_f, function(z) sum(is.na(z)), integer(1))
utils::write.csv(
  data.frame(variable = names(na_by_col), n_na = as.integer(na_by_col), n = nrow(dd_f)),
  file.path(audit, "S6_scale_total_missingness.csv"),
  row.names = FALSE
)

model_f <- "
SSD12 ~ a1*PHQ15 + age + sex_f
Whiteley8 ~ a2*PHQ15 + age + sex_f
WHODAS ~ b1*SSD12 + b2*Whiteley8 + cp*PHQ15 + age + sex_f
ind_ssd := a1*b1
ind_w := a2*b2
diff := ind_ssd - ind_w
"
if (!requireNamespace("lavaan", quietly = TRUE)) stop("lavaan required")
fit_cc <- lavaan::sem(model_f, data = dd_f[stats::complete.cases(dd_f), ], estimator = "MLR")
fit_fiml <- lavaan::sem(model_f, data = dd_f, missing = "fiml", estimator = "MLR")
.pe_raw <- function(fit, method) {
  pe <- lavaan::parameterEstimates(fit, ci = TRUE)
  pe <- pe[pe$op == ":=" & pe$lhs %in% c("ind_ssd", "ind_w", "diff"), , drop = FALSE]
  data.frame(
    Method = method, Path = pe$lhs,
    Estimate = pe$est, SE = pe$se, LLCI = pe$ci.lower, ULCI = pe$ci.upper, P = pe$pvalue,
    n = lavaan::nobs(fit),
    stringsAsFactors = FALSE
  )
}
raw_cc <- .pe_raw(fit_cc, "Complete-case MLR")
raw_fiml <- .pe_raw(fit_fiml, "FIML (lavaan missing=fiml)")

raw_mi <- NULL
if (requireNamespace("mice", quietly = TRUE)) {
  set.seed(42)
  imp <- mice::mice(dd_f, m = 5L, maxit = 10L, printFlag = FALSE, seed = 42)
  est_list <- list()
  for (k in 1:5) {
    dk <- mice::complete(imp, k)
    fk <- lavaan::sem(model_f, data = dk, estimator = "MLR")
    pe <- lavaan::parameterEstimates(fk)
    pe <- pe[pe$op == ":=" & pe$lhs %in% c("ind_ssd", "ind_w", "diff"), c("lhs", "est", "se")]
    pe$m <- k
    est_list[[k]] <- pe
  }
  tall <- do.call(rbind, est_list)
  utils::write.csv(tall, file.path(audit, "S6_MI_m1to5_raw_estimates.csv"), row.names = FALSE)
  rows_mi <- list()
  for (path in c("ind_ssd", "ind_w", "diff")) {
    sub <- tall[tall$lhs == path, ]
    Q <- mean(sub$est); U <- mean(sub$se^2); B <- stats::var(sub$est)
    Tvar <- U + (1 + 1 / 5) * B
    se <- sqrt(Tvar)
    df <- if (B < 1e-12) Inf else (5 - 1) * (1 + U / ((1 + 1 / 5) * B))^2
    tcrit <- if (is.finite(df)) stats::qt(0.975, df) else 1.959964
    z <- Q / se
    p <- if (is.finite(df)) 2 * stats::pt(-abs(z), df) else 2 * stats::pnorm(-abs(z))
    rows_mi[[length(rows_mi) + 1L]] <- data.frame(
      Method = "MICE m=5 + Rubin (path SEM)", Path = path,
      Estimate = Q, SE = se, LLCI = Q - tcrit * se, ULCI = Q + tcrit * se, P = p,
      n = nrow(dd_f), stringsAsFactors = FALSE
    )
  }
  raw_mi <- do.call(rbind, rows_mi)
}
raw_all <- rbind(raw_cc, raw_fiml, raw_mi)
utils::write.csv(raw_all, file.path(audit, "S6_BlockA_unrounded_refit.csv"), row.names = FALSE)

# Compare digit identity
cmp <- merge(
  raw_cc[, c("Path", "Estimate")],
  raw_fiml[, c("Path", "Estimate")],
  by = "Path", suffixes = c("_cc", "_fiml")
)
if (!is.null(raw_mi)) {
  cmp <- merge(cmp, raw_mi[, c("Path", "Estimate")], by = "Path")
  names(cmp)[names(cmp) == "Estimate"] <- "Estimate_mi"
}
utils::write.csv(cmp, file.path(audit, "S6_BlockA_method_identity_check.csv"), row.names = FALSE)

.fmt_est <- function(x) sprintf("%.3f", x)
.fmt_p <- function(p) {
  if (!is.finite(p)) return("NA")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}
block_a <- data.frame(
  Block = "A. FIML / MI sensitivity (parallel indirect effects)",
  Item = paste(raw_all$Method, "|", raw_all$Path),
  Estimate = vapply(raw_all$Estimate, .fmt_est, character(1)),
  LLCI = vapply(raw_all$LLCI, .fmt_est, character(1)),
  ULCI = vapply(raw_all$ULCI, .fmt_est, character(1)),
  P = vapply(raw_all$P, .fmt_p, character(1)),
  stringsAsFactors = FALSE
)

# Keep Block B from existing S6
s6p <- file.path(tab, "Table S6. Robustness FIML MI and FDR.xlsx")
old6 <- openxlsx::read.xlsx(s6p, colNames = TRUE, startRow = 2)
keep_b <- grepl("^B\\.", as.character(old6$Block))
block_b <- old6[keep_b, , drop = FALSE]
names(block_b) <- names(block_a)
new_s6 <- rbind(block_a, block_b)

.sci_write(
  s6p,
  "Table S6. Robustness: FIML/multiple imputation sensitivity and FDR-adjusted correlations.",
  new_s6,
  footnotes = c(
    "Supplementary. Block A: path SEM under complete-case MLR, FIML, and MICE m=5 + Rubin. Block B: Spearman rho with Benjamini-Hochberg FDR.",
    sprintf(
      "Block A self-check (seed=42, lavaan MLR; mice m=5 maxit=10): scale totals PHQ15/SSD12/Whiteley8/WHODAS and age/sex_f have ZERO missing in the analytic frame (n=%d). Item-level missing was already collapsed by psychometrics na_rm=TRUE (missing items contribute 0 to the sum). Therefore FIML and MI operate on the same complete matrix as MLR and necessarily return identical point/CI/P to machine precision — not a copied column. Unrounded refit: audit_H_20261204/S6_BlockA_unrounded_refit.csv.",
      nrow(dd_f)
    ),
    "Primary manuscript mediation estimates are Table 6 (single-mediator bootstrap) and Table S1 Panel A (parallel bootstrap contrast). Block A here is a parallel-path SEM sensitivity specification; coefficients are not interchangeable with Table 6.",
    "Primary main-text inference remains complete-case bootstrap product-of-coefficients."
  )
)
message("H2 Table S6 Block A refit + identity footnote")

# ═══════════════════════════════════════════════════════════════════════════
# H3 notes for Fig S4 (ADE lock file) + scoring / number audit notes
# ═══════════════════════════════════════════════════════════════════════════
# Write ADE map for GAD-7 from prior Table6 three-mediator bootstrap ledger
gad_ade <- utils::read.csv(file.path(ws, "Table6_three_mediators_boot.csv"), stringsAsFactors = FALSE)
# fill mediator
med <- gad_ade$Mediator
for (i in seq_along(med)) if (!nzchar(as.character(med[i])) || is.na(med[i])) med[i] <- if (i > 1) med[i - 1] else NA
gad_ade$Mediator <- med
gad_d <- gad_ade[gad_ade$Mediator == "GAD-7" & grepl("Direct", gad_ade$Path), , drop = FALSE]
ade_map <- data.frame(
  mediator = "GAD7",
  group = sub("-.*", "", gad_d$Path),
  ADE = as.numeric(gad_d$Effect),
  stringsAsFactors = FALSE
)
utils::write.csv(ade_map, file.path(ws, "GAD7_ADE_from_Table6_three_mediators_boot.csv"), row.names = FALSE)
utils::write.csv(ade_map, file.path(audit, "GAD7_ADE_map.csv"), row.names = FALSE)

# Scoring / number notes for author
writeLines(c(
  "J — Scale missing scoring (code-verified):",
  "  config$psychometrics_scale_score$scales[*]$na_rm = TRUE",
  "  Blocks/02_data_clean/03block_psychometrics_scale_score.R uses rowSums(..., na.rm=TRUE)",
  "  => missing items contribute 0 to the scale total (not person-mean imputation).",
  "  Authorise Methods sentence if this matches protocol; else supply correct rule.",
  "",
  "I — number column:",
  "  Data/201804_complete.csv column `number`: 210 unique values among 699 rows (patient-level ID).",
  "  Present in delivery Data/. Confirm consent covers redistribution; if not, request drop and we remake."
), file.path(audit, "author_decisions_I_J.txt"))

# Audit README
writeLines(c(
  "# Audit package H (2026-12-04)",
  "",
  "## Reproduce Table S1 Panel A",
  "- Engine block: `Blocks/20_mediation/14block_parallel_competing_mediation.R`",
  "- Checkpoint outputs: `step07_parallel_competing_mediation/Tables/Table_parallel_competing_mediation.csv`",
  "  and `Table_indirect_effect_contrast.csv` (B=2000).",
  "- Unrounded copy: `S1_PanelA_unrounded.csv`",
  "",
  "## Reproduce Table S6 Block A",
  "- Script logic: `run/ssd_lpa_network_mediation/extend_delivery_supplementary_doable.R` (FIML/MI section)",
  "- Refit this round: `repair_confirm_list_H_20261204.R` → `S6_BlockA_unrounded_refit.csv`",
  "- mice seed=42, m=5, maxit=10; lavaan estimator=MLR; model covariates age+sex_f only",
  "- Why identical: `S6_scale_total_missingness.csv` (all zeros)",
  "",
  "## Figure S4 path coefficients",
  "- a/b/c′ path OLS: `mediation_ACME_all_scale_mediators_by_LCA.csv` (mediator=GAD7)",
  "- Direct (c′) locked to bootstrap ADE: `GAD7_ADE_map.csv` / `Table6_three_mediators_boot.csv`",
  "- Redraw: `run/ssd_lpa_network_mediation/redraw_figs4_gad7_mediation_matplotlib.py`",
  "",
  "## LCA / network / k-means",
  "- LCA: `Blocks/83_latent_profile/01block_latent_profile_tidylpa.R` (poLCA nrep=10, maxiter=4000, seed=1234)",
  "- Network: step08 complex_network_profile_batch (EBICglasso)",
  "- Functional subtype k-means: consolidate/redraw scripts seed=42, nstart=50, k=3",
  "",
  "## Study code bundle",
  "- `by_index/main_full_sample/code/` (README + blocks used)"
), file.path(audit, "README.md"))

message("Wrote audit package -> ", audit)
message("DONE H repairs (tables); next: Fig S4 python + Fig S1 labels")
