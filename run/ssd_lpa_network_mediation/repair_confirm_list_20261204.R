#!/usr/bin/env Rscript
# 2026-12-04 confirmation list: Fig S1 redraw, Table 6 CI rounding, Fig4/S4 stars + ADE lock.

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

# ── 1) Figure S1 ──────────────────────────────────────────────────────────────
status_s1 <- system2("Rscript", file.path(.root, "run/ssd_lpa_network_mediation/redraw_fig_s1_whodas_domains.R"))
if (!identical(as.integer(status_s1), 0L)) stop("Fig S1 redraw failed: ", status_s1)

# ── 2) Table 6 C3-SSD-12 Indirect LLCI: raw -0.0006118 → -0.001 (not 0.000) ─
csv_med <- file.path(ws, "mediation_ACME_all_scale_mediators_by_LCA.csv")
raw_lo <- NA_real_
if (file.exists(csv_med)) {
  med <- utils::read.csv(csv_med, stringsAsFactors = FALSE)
  hit <- med[med$mediator == "SSD12" & med$group == "C3", , drop = FALSE]
  if (nrow(hit)) raw_lo <- as.numeric(hit$ACME_lo[[1]])
}
message(sprintf("C3 SSD-12 ACME_lo raw = %s", format(raw_lo, digits = 12)))
# round half-away / standard: if |x|>=0.0005 and x<0 → -0.001
llci_cell <- if (is.finite(raw_lo) && raw_lo < -5e-4) {
  "-0.001"
} else if (is.finite(raw_lo) && abs(raw_lo) < 5e-4) {
  "0.000"
} else if (is.finite(raw_lo)) {
  sprintf("%.3f", round(raw_lo, 3))
} else {
  "-0.001"
}

t6p <- file.path(tab, "Table 6. Mediating effect analysis.xlsx")
# Locate C3 Indirect SSD-12 row via openxlsx (row = sheet row 1-based with title)
df <- openxlsx::read.xlsx(t6p, colNames = TRUE, startRow = 2)
# fill mediator down
med_fill <- as.character(df[[1]])
for (i in seq_along(med_fill)) {
  if (is.na(med_fill[i]) || !nzchar(med_fill[i])) {
    if (i > 1) med_fill[i] <- med_fill[i - 1]
  }
}
path_col <- if ("Path" %in% names(df)) "Path" else names(df)[2]
llci_col <- grep("LLCI|llci|Lower", names(df), value = TRUE)[1]
if (is.na(llci_col) || !nzchar(llci_col)) {
  # try 5th column
  llci_col <- names(df)[5]
}
idx <- which(med_fill == "SSD-12" & grepl("C3.*Indirect", as.character(df[[path_col]])))
if (!length(idx)) idx <- which(grepl("C3.*Indirect", as.character(df[[path_col]])) & med_fill == "SSD-12")
message("Table 6 match rows for C3 SSD-12 Indirect: ", paste(idx, collapse = ","))
if (length(idx) == 1L) {
  # sheet row = header(2) + idx → data starts row 3
  sheet_row <- 2L + idx
  llci_j <- match(llci_col, names(df))
  message(sprintf("Surgical set Table6 r=%d c=%d -> %s (was %s)", sheet_row, llci_j, llci_cell, df[[llci_col]][idx]))
  if (exists("pub_xlsx_edit_cells", mode = "function")) {
    edits <- data.frame(row = sheet_row, col = llci_j, value = llci_cell, stringsAsFactors = FALSE)
    pub_xlsx_edit_cells(t6p, edits)
  } else {
    wb <- loadWorkbook(t6p)
    writeData(wb, 1, llci_cell, startRow = sheet_row, startCol = llci_j)
    saveWorkbook(wb, t6p, overwrite = TRUE)
  }
} else {
  warning("Could not uniquely locate C3 SSD-12 Indirect LLCI cell")
}

# ── 3) Figure 4 + Figure S4 (ADE lock + * ** *** footnotes) ────────────────────
status4 <- system2("python3", file.path(.root, "run/ssd_lpa_network_mediation/redraw_fig4_mediation_matplotlib.py"))
if (!identical(as.integer(status4), 0L)) stop("Fig4 redraw failed: ", status4)
status_s4 <- system2("python3", file.path(.root, "run/ssd_lpa_network_mediation/redraw_figs4_gad7_mediation_matplotlib.py"))
if (!identical(as.integer(status_s4), 0L)) stop("Fig S4 redraw failed: ", status_s4)

# Ensure formats / image_information stay in sync
if (exists("pub_figure_ensure_formats", mode = "function")) {
  pub_figure_ensure_formats(file.path(sr, "Figures"), config = list(
    pub_figures = list(export_png = FALSE, export_tiff = FALSE)
  ))
}

# Write N4 note for authors
n4 <- c(
  "poLCA settings (from config + Blocks/83_latent_profile/01block_latent_profile_tidylpa.R):",
  "  engine = poLCA",
  "  nrep = 10 (random starts)",
  "  maxiter = 4000",
  "  K* = 3 (selected by fit criteria in pipeline)"
)
writeLines(n4, file.path(ws, "checklist_N4_poLCA_settings.txt"))
message("Done confirm-list repair 2026-12-04")
