#!/usr/bin/env Rscript
# AHF summary_all：交叉表发表级重排（Table 2/3, S21/S22）
#
#   Rscript run/trajectory_prognosis/rebuild_ahf_cross_pub_tables.R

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

sr <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/summary_all"
tab_dir <- file.path(sr, "Tables")
internal <- file.path(sr, "_internal")

.pat <- utils::read.csv(file.path(internal, "cross_class_patient_level.csv"), stringsAsFactors = FALSE)
.prim <- utils::read.csv(file.path(internal, "cross_cox_primary.csv"), stringsAsFactors = FALSE, check.names = FALSE)
.expl <- utils::read.csv(file.path(internal, "cross_cox_exploratory.csv"), stringsAsFactors = FALSE, check.names = FALSE)

.wilson <- function(k, n, z = 1.96) {
  if (n <= 0) return(c(NA_real_, NA_real_))
  p <- k / n
  den <- 1 + z^2 / n
  centre <- p + z^2 / (2 * n)
  half <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2))
  c(100 * (centre - half) / den, 100 * (centre + half) / den)
}

.fmt_pct_ci <- function(k, n) {
  ci <- .wilson(k, n)
  sprintf("%.1f (%.1f–%.1f)", 100 * k / n, ci[1], ci[2])
}

.write_tab <- function(df, path, title, footnotes = character()) {
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = path, title = title, df_body = df, footnotes = footnotes
    )
  } else {
    openxlsx::write.xlsx(df, path, overwrite = TRUE)
  }
}

.joint_levels <- c(
  "Both class 2 (reference)",
  "eGFR class 1 (Sodium class 2)",
  "Sodium class 1 (any eGFR)"
)
.defs <- c(
  "Sodium class 2 and eGFR class 2",
  "eGFR class 1 restricted to Sodium class 2",
  "Sodium class 1 pooled across eGFR classes (rare cells merged)"
)

# ── Table 2 ────────────────────────────────────────────────────────────────
.g <- .pat %>%
  mutate(joint3 = factor(joint3, levels = .joint_levels)) %>%
  group_by(joint3) %>%
  summarise(
    N = n(),
    Deaths = sum(surv_event == 1L),
    .groups = "drop"
  ) %>%
  arrange(joint3)

.tab2 <- data.frame(
  `Joint risk group` = as.character(.g$joint3),
  Definition = .defs,
  `N (%)` = sprintf("%s (%.1f)", format(.g$N, big.mark = ","), 100 * .g$N / sum(.g$N)),
  Deaths = format(.g$Deaths, big.mark = ","),
  `28-day in-hospital mortality, % (95% CI)` = vapply(
    seq_len(nrow(.g)), function(i) .fmt_pct_ci(.g$Deaths[i], .g$N[i]), character(1)
  ),
  check.names = FALSE,
  stringsAsFactors = FALSE
)

# attach adjusted HRs for non-ref from primary
.hr_map <- .prim[.prim$Model == "Collapsed joint groups (adjusted)", , drop = FALSE]
.get_hr <- function(pat) {
  hit <- .hr_map[grepl(pat, .hr_map$Term), , drop = FALSE]
  if (!nrow(hit)) return("Ref")
  hit$`HR (95% CI)`[1]
}
.tab2$`Adjusted HR (95% CI)` <- c(
  "1.00 (Ref)",
  .get_hr("eGFR class 1 \\(Sodium"),
  .get_hr("Sodium class 1 \\(any")
)

.write_tab(
  .tab2,
  file.path(tab_dir, "Table 2. Collapsed joint Sodium eGFR risk groups.xlsx"),
  "Table 2. Collapsed joint Sodium eGFR risk groups",
  c(
    "Primary presentation collapses Sodium class 1 across eGFR because each raw 2×2 cell was sparse (n = 31 and 39).",
    "Mortality CI = Wilson 95% confidence interval.",
    "Adjusted HR from multivariable Cox (APSIII, CHARLSON, Weight, HR) with both class 2 as reference.",
    sprintf(
      "MIMIC derivation cohort: N = %s; deaths = %s (28-day in-hospital mortality).",
      format(nrow(.pat), big.mark = ","),
      format(sum(.pat$surv_event == 1L), big.mark = ",")
    ),
    "Raw 2×2 cells are reported in Table S21 / Figure S6."
  )
)

# ── Table 3：分块展示 ──────────────────────────────────────────────────────
.block <- function(title_row, rows) {
  hdr <- data.frame(
    Contrast = title_row,
    Estimator = "",
    `HR (95% CI)` = "",
    P = "",
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  bind_rows(hdr, rows)
}

.row_from <- function(model, term_pat, label, estimator = NULL) {
  hit <- .prim[.prim$Model == model & grepl(term_pat, .prim$Term), , drop = FALSE]
  if (!nrow(hit)) return(NULL)
  r <- hit[1, , drop = FALSE]
  data.frame(
    Contrast = paste0("  ", label),
    Estimator = if (is.null(estimator)) r$Method else estimator,
    `HR (95% CI)` = r$`HR (95% CI)`,
    P = r$P_fmt,
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
}

.tab3 <- bind_rows(
  .block(
    "Collapsed joint groups (covariate-adjusted Cox)",
    bind_rows(
      .row_from("Collapsed joint groups (adjusted)", "eGFR class 1 \\(Sodium", "eGFR class 1 (Sodium class 2) vs both class 2", "Adjusted Cox"),
      .row_from("Collapsed joint groups (adjusted)", "Sodium class 1 \\(any", "Sodium class 1 (any eGFR) vs both class 2", "Adjusted Cox")
    )
  ),
  .block(
    "Firth penalized partial-likelihood contrasts (exposure only)",
    bind_rows(
      .row_from("Firth collapsed: eGFR-high vs both class 2", ".*", "eGFR class 1 (Sodium class 2) vs both class 2", "Firth"),
      .row_from("Firth collapsed: Sodium-high vs both class 2", ".*", "Sodium class 1 (any eGFR) vs both class 2", "Firth")
    )
  ),
  .block(
    "eGFR class models (covariate-adjusted)",
    bind_rows(
      .row_from("eGFR class (adjusted)", "eGFR class 1 vs 2", "eGFR class 1 vs 2", "Adjusted Cox"),
      .row_from(
        "eGFR class + Sodium continuous (mutual)", "eGFR class 1 vs 2",
        "eGFR class 1 vs 2, mutual with Sodium (per 1 SD)", "Adjusted Cox"
      ),
      .row_from(
        "eGFR class + Sodium continuous (mutual)", "Sodium per 1 SD",
        "Sodium per 1 SD, mutual with eGFR class", "Adjusted Cox"
      )
    )
  ),
  .block(
    "Continuous mutual models (per 1 SD; covariate-adjusted)",
    bind_rows(
      .row_from("Continuous mutual (per 1 SD)", "Sodium per 1 SD", "Sodium per 1 SD", "Adjusted Cox"),
      .row_from("Continuous mutual (per 1 SD)", "eGFR per 1 SD", "eGFR per 1 SD", "Adjusted Cox")
    )
  )
)

.write_tab(
  .tab3,
  file.path(tab_dir, "Table 3. Primary joint and eGFR focused associations.xlsx"),
  "Table 3. Primary joint and eGFR focused associations",
  c(
    "Bold section rows identify model families; indented rows are contrasts.",
    "Adjusted Cox models include APSIII, CHARLSON, Weight, and HR.",
    "Firth rows use one-dimensional penalized partial likelihood without covariates.",
    "Primary narrative emphasises eGFR-focused and continuous mutual estimates; large unpenalized Sodium class HRs from the sparse 2×2 layout are confined to Tables S21–S22.",
    "Corresponding forest: Figure 8."
  )
)

# ── Table S21：宽表矩阵 ────────────────────────────────────────────────────
.cells <- .pat %>%
  group_by(class_Sodium, class_eGFR) %>%
  summarise(N = n(), Deaths = sum(surv_event == 1L), .groups = "drop")

.cell_txt <- function(na, eg) {
  hit <- .cells[.cells$class_Sodium == na & .cells$class_eGFR == eg, , drop = FALSE]
  if (!nrow(hit)) return("—")
  sprintf(
    "n = %s; deaths = %s; mortality = %s%%",
    format(hit$N[1], big.mark = ","),
    format(hit$Deaths[1], big.mark = ","),
    sprintf("%.1f", 100 * hit$Deaths[1] / hit$N[1])
  )
}

.tab_s21 <- data.frame(
  `Sodium class` = c("Class 1 (rare)", "Class 2"),
  `eGFR class 1` = c(.cell_txt(1, 1), .cell_txt(2, 1)),
  `eGFR class 2` = c(.cell_txt(1, 2), .cell_txt(2, 2)),
  check.names = FALSE,
  stringsAsFactors = FALSE
)

.write_tab(
  .tab_s21,
  file.path(tab_dir, "Table S21. Exploratory 2 by 2 Sodium eGFR class cross tabulation.xlsx"),
  "Table S21. Exploratory 2 by 2 Sodium eGFR class cross tabulation",
  c(
    "Exploratory cross-tabulation before rare-cell collapse.",
    "Sodium class 1 cells (n = 31 and 39) are sparse and nearly uniformly fatal; primary Table 2 merges these cells.",
    sprintf("Overall N = %s; deaths = %s.", format(nrow(.pat), big.mark = ","), format(sum(.pat$surv_event), big.mark = ",")),
    "Figure S6 provides the corresponding annotated heatmap."
  )
)

# ── Table S22：分块探索 ────────────────────────────────────────────────────
.row_expl <- function(model, term_pat, label) {
  hit <- .expl[.expl$Model == model & grepl(term_pat, .expl$Term), , drop = FALSE]
  if (!nrow(hit)) return(NULL)
  r <- hit[1, , drop = FALSE]
  data.frame(
    Contrast = paste0("  ", label),
    Estimator = r$Method,
    `HR (95% CI)` = r$`HR (95% CI)`,
    P = r$P_fmt,
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
}

.tab_s22 <- bind_rows(
  .block(
    "Unpenalized mutual class model (sparse Sodium class 1)",
    bind_rows(
      .row_expl("Unpenalized mutual classes (sparse Sodium class 1)", "Sodium class 1 vs 2", "Sodium class 1 vs 2"),
      .row_expl("Unpenalized mutual classes (sparse Sodium class 1)", "eGFR class 1 vs 2", "eGFR class 1 vs 2")
    )
  ),
  .block(
    "Unpenalized Sodium class alone",
    .row_expl("Unpenalized Sodium class alone", "Sodium", "Sodium class 1 vs 2")
  ),
  .block(
    "Firth Sodium class contrast (no eGFR class adjustment)",
    .row_expl("Firth Sodium class 1 vs 2 (unadjusted for eGFR class)", ".*", "Sodium class 1 vs 2")
  ),
  .block(
    "Collapsed joint groups (for comparison; also in Table 3)",
    bind_rows(
      .row_from("Collapsed joint groups (adjusted)", "eGFR class 1 \\(Sodium", "eGFR class 1 (Sodium class 2) vs both class 2", "Adjusted Cox"),
      .row_from("Collapsed joint groups (adjusted)", "Sodium class 1 \\(any", "Sodium class 1 (any eGFR) vs both class 2", "Adjusted Cox")
    )
  )
)

.write_tab(
  .tab_s22,
  file.path(tab_dir, "Table S22. Exploratory sparse class Cox and Firth estimates.xlsx"),
  "Table S22. Exploratory sparse class Cox and Firth estimates",
  c(
    "Exploratory estimates. Unpenalized Sodium class 1 HRs are large because the class is rare and almost uniformly fatal.",
    "These contrasts are not used for primary inference; see Tables 2–3 and Figure 8.",
    "Adjusted Cox rows include APSIII, CHARLSON, Weight, and HR. Firth rows are one-dimensional.",
    "Figure S7 shows the corresponding exploratory forest."
  )
)

cli::cli_alert_success("交叉表已重写 → {.file {tab_dir}}")
print(.tab2)
print(.tab3)
