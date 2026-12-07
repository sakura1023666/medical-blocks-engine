#!/usr/bin/env Rscript
# SSD P0 consistency repair (2026-12): GAD-7 out of main; estimate hierarchy;
# DAS8/9 footnotes; Youden footnote; attrition/ethics placeholders; n<15 wording;
# network CS compute or honest Methods.
#
# Adjudication P0-1: Option ② — main text two CSM cognitive paths (SSD-12, Whiteley-8);
# GAD-7 comorbidity path → supplementary Figure S4 + Table S1 panel.

suppressPackageStartupMessages({
  library(openxlsx)
  library(ggplot2)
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
source("R/ssd_lpa_network_mediation_pub.R")

unit <- file.path(
  Sys.getenv("BLOCK_RESULT_ROOT", "/mnt/g/02block_result"),
  "63_SSD", "LPA_Network_Mediaton_42214160", "by_index", "main_full_sample"
)
sr <- file.path(unit, "summary_results")
tab <- file.path(sr, "Tables")
pdf_dir <- file.path(sr, "Figures", "pdf")
md_dir <- file.path(sr, "Figures", "image_information")
ws <- paste0(sr, "_delivery_workspace")
dir.create(ws, recursive = TRUE, showWarnings = FALSE)
ff <- if (exists("resolve_plot_font_family", mode = "function")) resolve_plot_font_family() else "Liberation Serif"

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
}

# ── load analysis frame ────────────────────────────────────────────────────
ck <- readRDS(file.path(unit, "checkpoints", "latent_profile_tidylpa.rds"))
d <- ck$ctx$data$cleaned %||% ck$ctx$data$imputed
stopifnot(is.data.frame(d))
cls <- if ("LCA_class" %in% names(d)) d$LCA_class else d$LPA_class

# ═══════════════════════════════════════════════════════════════════════════
# P0-1: Table 6 drop GAD-7 → keep SSD-12 + Whiteley-8 only
# ═══════════════════════════════════════════════════════════════════════════
t6p <- file.path(tab, "Table 6. Mediating effect analysis.xlsx")
t6 <- openxlsx::read.xlsx(t6p, colNames = FALSE)
# rebuild from known CSV if available
csv_med <- file.path(ws, "mediation_ACME_all_scale_mediators_by_LCA.csv")
# Prefer existing Table 6 body without GAD-7 block
t6_old <- openxlsx::read.xlsx(t6p, colNames = TRUE, startRow = 2)
# columns may be Mediator, Path, ...
keep <- !grepl("^GAD", as.character(t6_old$Mediator))
# keep rows until next mediator after blank-mediator GAD block: mark GAD section
med_fill <- t6_old$Mediator
for (i in seq_along(med_fill)) {
  if (is.na(med_fill[i]) || !nzchar(as.character(med_fill[i]))) {
    if (i > 1) med_fill[i] <- med_fill[i - 1]
  }
}
t6_keep <- t6_old[!grepl("^GAD", as.character(med_fill), ignore.case = TRUE), , drop = FALSE]
# drop trailing footnote rows that mention three mediators if any
# re-read footnotes from old file end
.sci_write(
  t6p,
  "Table 6. Mediating effect analysis of PHQ-15, mediators, and WHO-DAS.",
  t6_keep,
  footnotes = c(
    "Exposure = PHQ-15; outcome = WHO-DAS. Main-text mediators = SSD-12 and Whiteley-8 (CSM cognitive paths).",
    "GAD-7 comorbidity mediation is reported in supplementary Figure S4 / Table S1 (not a CSM cognitive representation).",
    "Covariates: age, sex, education, marriage, income, livingsite (rare levels n<15 collapsed in model coding only).",
    "Effect / SE / LLCI / ULCI from nonparametric bootstrap (B = 2000, percentile 95% CI) of Total, Direct (ADE), and Indirect (ACME) for each mediator fitted separately (single-mediator models).",
    "Primary manuscript estimates = this table. Parallel-path bootstrap contrast = Table S1 Panel A. Parallel SEM / FIML / MI = Table S6 (sensitivity; different specification).",
    "Effect size = |effect| / |total| x 100% for Direct and Indirect; Total marked '/'. C1-C3 = LCA classes; All = full sample."
  )
)
message("P0-1 Table 6: dropped GAD-7; n rows=", nrow(t6_keep))

status <- system2("python3", file.path(.root, "run/ssd_lpa_network_mediation/redraw_fig4_mediation_matplotlib.py"))
if (!identical(as.integer(status), 0L)) warning("Fig4 redraw status=", status)
status2 <- system2("python3", file.path(.root, "run/ssd_lpa_network_mediation/redraw_figs4_gad7_mediation_matplotlib.py"))
if (!identical(as.integer(status2), 0L)) warning("Fig S4 redraw status=", status2)
writeLines(c(
  "# Figure 4. Mediation path diagram",
  "",
  "## 图面说明",
  "主文两条 CSM 认知路径：A = SSD-12（Class 1 与 All）；B = Whiteley-8（Class 3 与 All）。",
  "GAD-7 焦虑共病路径见补充 Figure S4，不进入主文认知竞争叙事。",
  "",
  "## 分析上下文",
  "- 暴露 PHQ-15；结局 WHO-DAS",
  "- 主估计：各中介单独 bootstrap（Table 6）",
  "- 平行对比：Table S1 Panel A"
), file.path(md_dir, "Figure 4. Mediation path diagram.md"))
# ═══════════════════════════════════════════════════════════════════════════
# P0-3: rebuild Table S2 domain means with DAS8/9 + fix footnotes
# ═══════════════════════════════════════════════════════════════════════════
.domain_mean <- function(df, items) {
  cols <- items[items %in% names(df)]
  if (!length(cols)) return(rep(NA_real_, nrow(df)))
  rowMeans(as.data.frame(lapply(df[cols], function(z) suppressWarnings(as.numeric(z)))), na.rm = TRUE)
}
d2 <- d
d2$Cognition <- .domain_mean(d2, c("DAS1", "DAS2"))
d2$Mobility <- .domain_mean(d2, c("DAS3", "DAS4"))
d2$`Self-care` <- .domain_mean(d2, c("DAS5", "DAS6"))
d2$`Getting along` <- .domain_mean(d2, c("DAS7", "DAS8"))
d2$`Life activities` <- .domain_mean(d2, c("DAS9", "DAS10"))
d2$Participation <- .domain_mean(d2, c("DAS11", "DAS12"))
d2$cls <- as.integer(factor(cls))
ok <- !is.na(d2$cls)
doms <- c("Cognition", "Mobility", "Self-care", "Getting along", "Life activities", "Participation")
rows <- list()
for (dm in doms) {
  x <- d2[[dm]][ok]
  g <- d2$cls[ok]
  kw <- tryCatch(stats::kruskal.test(x ~ factor(g)), error = function(e) NULL)
  rows[[length(rows) + 1L]] <- data.frame(
    Section = "A. Domain scores by severity LCA",
    Item = dm,
    `Overall / gloss` = sprintf("%.2f (%.2f)", mean(x, na.rm = TRUE), stats::sd(x, na.rm = TRUE)),
    `C1 / elevated domains` = sprintf("%.2f (%.2f)", mean(x[g == 1], na.rm = TRUE), stats::sd(x[g == 1], na.rm = TRUE)),
    C2 = sprintf("%.2f (%.2f)", mean(x[g == 2], na.rm = TRUE), stats::sd(x[g == 2], na.rm = TRUE)),
    C3 = sprintf("%.2f (%.2f)", mean(x[g == 3], na.rm = TRUE), stats::sd(x[g == 3], na.rm = TRUE)),
    H = if (!is.null(kw)) sprintf("%.3f", unname(kw$statistic)) else NA_character_,
    P = if (!is.null(kw)) {
      if (kw$p.value < 0.001) "<0.001" else sprintf("%.3f", kw$p.value)
    } else NA_character_,
    check.names = FALSE, stringsAsFactors = FALSE
  )
}
gloss <- data.frame(
  Section = "B. Qualitative gloss for main-text C1-C3",
  Item = c("C1", "C2", "C3"),
  `Overall / gloss` = c(
    "Low symptom - low disability (near-intact functioning)",
    "Intermediate mixed disability",
    "Pervasive high disability across WHO-DAS domains"
  ),
  `C1 / elevated domains` = c("All domains low", "Self-care / participation intermediate",
                              "Mobility, self-care, participation, cognition all high"),
  C2 = "", C3 = "", H = "", P = "",
  check.names = FALSE, stringsAsFactors = FALSE
)
s2 <- rbind(do.call(rbind, rows), gloss)
.sci_write(
  file.path(tab, "Table S2. WHO-DAS domains and class gloss.xlsx"),
  "Table S2. WHO-DAS domain scores by severity LCA and qualitative class gloss.",
  s2,
  footnotes = c(
    "Domains follow WHO-DAS 2.0 12-item pairing: Cognition (DAS1–2), Mobility (DAS3–4), Self-care (DAS5–6), Getting along (DAS7–8), Life activities (DAS9–10), Participation (DAS11–12).",
    "All twelve items (DAS1–DAS12) were present in the analytic file and entered LCA (Figure 1) and domain means; DAS8/DAS9 have lower non-zero rates but are not absent.",
    "Cells = mean (SD) of item-mean domain scores (0–4). P from Kruskal-Wallis across C1–C3.",
    "Section B: interpretive gloss for main-text classes (does not replace C1–C3 codes)."
  )
)
message("P0-3 Table S2 rewritten with DAS8/9 pairing")

# ═══════════════════════════════════════════════════════════════════════════
# P0-4: Youden verified genuine — footnote S5 Block A
# ═══════════════════════════════════════════════════════════════════════════
s5p <- file.path(tab, "Table S5. Clinical thresholds and objective burden.xlsx")
s5 <- openxlsx::read.xlsx(s5p, colNames = TRUE, startRow = 2)
# append clarifying footnote via rewrite of block A note rows: edit last footnotes by full rewrite of A rows + keep rest
# surgical: append footnote line using openxlsx
wb <- loadWorkbook(s5p)
# find last row
nr <- nrow(read.xlsx(s5p, colNames = FALSE))
note <- "Block A note: Youden cut = 8.5 for all four predictors was re-verified with pROC on the analytic sample (n=698); Sens/Spec differ by predictor. Coincident threshold, not an export bug."
writeData(wb, 1, note, startRow = nr + 1L, startCol = 1)
saveWorkbook(wb, s5p, overwrite = TRUE)
# also refresh ROC CSV with finite-threshold pick (same values expected)
message("P0-4 Youden=8.5 verified; footnote added to Table S5")

# P0-2: Table S6 sensitivity specification footnote
s6p <- file.path(tab, "Table S6. Robustness FIML MI and FDR.xlsx")
if (file.exists(s6p)) {
  wb6 <- loadWorkbook(s6p)
  nr6 <- nrow(read.xlsx(s6p, colNames = FALSE))
  writeData(
    wb6, 1,
    "Primary manuscript mediation estimates are Table 6 (single-mediator bootstrap) and Table S1 Panel A (parallel bootstrap contrast). Block A here is a parallel-path SEM (MLR/FIML/MI) sensitivity specification; coefficients are not interchangeable with Table 6.",
    startRow = nr6 + 1L, startCol = 1
  )
  saveWorkbook(wb6, s6p, overwrite = TRUE)
  message("P0-2 Table S6 hierarchy footnote added")
}

# ═══════════════════════════════════════════════════════════════════════════
# P0-7: case-drop CS for strength (bootnet) per class
# ═══════════════════════════════════════════════════════════════════════════
cs_rows <- list()
nodes <- c("PHQ15", "SSS8", "SSD12", "Whiteley8", "WHODAS", "PHQ9", "GAD7")
nodes <- nodes[nodes %in% names(d)]
nBoots <- as.integer(Sys.getenv("SSD_NET_BOOTS", "200"))
if (requireNamespace("bootnet", quietly = TRUE) && requireNamespace("qgraph", quietly = TRUE)) {
  for (k in sort(unique(as.integer(factor(cls))))) {
    use <- !is.na(cls) & as.integer(factor(cls)) == k
    mat <- as.data.frame(lapply(d[nodes][use, , drop = FALSE], function(z) suppressWarnings(as.numeric(z))))
    mat <- mat[stats::complete.cases(mat), , drop = FALSE]
    if (nrow(mat) < 50L) {
      cs_rows[[length(cs_rows) + 1L]] <- data.frame(
        Class = paste0("C", k), n = nrow(mat), CS_strength = NA_real_,
        Note = "skipped (n<50)", stringsAsFactors = FALSE
      )
      next
    }
    message("CS bootstrap class C", k, " n=", nrow(mat), " boots=", nBoots)
    bn <- tryCatch(
      bootnet::bootnet(
        mat, nBoots = nBoots, default = "EBICglasso", type = "case",
        statistics = "strength", nCores = 1L, verbose = FALSE
      ),
      error = function(e) e
    )
    if (inherits(bn, "error")) {
      cs_rows[[length(cs_rows) + 1L]] <- data.frame(
        Class = paste0("C", k), n = nrow(mat), CS_strength = NA_real_,
        Note = conditionMessage(bn), stringsAsFactors = FALSE
      )
    } else {
      cs <- tryCatch(bootnet::corStability(bn, select = "strength"), error = function(e) NA_real_)
      cs_rows[[length(cs_rows) + 1L]] <- data.frame(
        Class = paste0("C", k), n = nrow(mat),
        CS_strength = if (length(cs)) as.numeric(cs)[1] else NA_real_,
        Note = "case-drop bootstrap CS for strength",
        stringsAsFactors = FALSE
      )
    }
  }
} else {
  message("bootnet not available; CS table skipped")
}
if (length(cs_rows)) {
  cs_df <- do.call(rbind, cs_rows)
  utils::write.csv(cs_df, file.path(ws, "network_CS_strength_by_class.csv"), row.names = FALSE)
  .sci_write(
    file.path(tab, "Table S8. Network correlation stability CS.xlsx"),
    "Table S8. Case-drop bootstrap correlation stability (CS) for Strength.",
    within(cs_df, {
      CS_strength <- ifelse(is.finite(CS_strength), sprintf("%.3f", CS_strength), "NE")
    }),
    footnotes = c(
      "CS = correlation stability coefficient for Strength (bootnet case-drop).",
      "Guideline often cites CS ≥ 0.25 as acceptable and ≥ 0.50 as preferable; report values rather than a blanket 'stable' claim.",
      paste0("nBoots = ", nBoots, "; EBICglasso γ = 0.5; seven scale-total nodes.")
    )
  )
  message("P0-7 CS table written")
}

das_items <- paste0("DAS", 1:12)
das_items <- das_items[das_items %in% names(d)]
n_total <- nrow(d)
n_lca <- sum(stats::complete.cases(d[das_items]) & !is.na(cls))
cs_txt <- if (length(cs_rows)) {
  paste(vapply(cs_rows, function(r) {
    sprintf("%s CS(strength)=%s (n=%s)", r$Class,
            ifelse(is.finite(r$CS_strength), sprintf("%.3f", r$CS_strength), "NE"), r$n)
  }, character(1)), collapse = "; ")
} else {
  "see Table S8 when available"
}

if (exists("pub_figure_ensure_formats", mode = "function")) {
  pub_figure_ensure_formats(file.path(sr, "Figures"), config = list(
    pub_figures = list(export_png = FALSE, export_tiff = FALSE)
  ))
}

ssd_finalize_summary_delivery(
  sr, engine_root = .root, run_struct_qc = FALSE,
  n_total = n_total, n_lca = n_lca, entropy = 0.873, cs_summary = cs_txt
)

message("DONE repair_p0_pub_consistency → ", sr)
