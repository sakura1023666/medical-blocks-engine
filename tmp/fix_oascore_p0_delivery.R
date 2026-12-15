#!/usr/bin/env Rscript
# One-off surgical fix for OAScore_z summary_results P0 items (Case/%, T3 continuous, T1 footnote)
source("R/pub_xlsx_surgical.R")
base <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Tables"
root <- "/mnt/e/01block/01Block-new-Final"

case_files <- c(
  "Table 2-NHANES. Weighted logistic regression of OAScore and Osteoarthritis (NHANES quartile, svyglm).xlsx",
  "Table 2-HRS. Logistic regression analysis of OAScore and Disease Group - quartile (GLM).xlsx",
  "Table 3-NHANES. Weighted logistic regression of OAScore and Osteoarthritis (NHANES quartile, svyglm, RCS groups).xlsx",
  "Table 3-HRS. Logistic regression analysis of OAScore and Disease Group - quartile (GLM, RCS cutoff groups).xlsx",
  "Table S8-NHANES. Unweighted logistic regression of OAScore and Osteoarthritis.xlsx"
)

note_n <- paste0(
  "n (%) = unweighted group counts (percentage of analytic sample). ",
  "Quartile cut-points used survey-weighted quantiles where applicable; ",
  "percentages near 25% reflect weighted quartile design, not OA case rates."
)

for (fn in case_files) {
  path <- file.path(base, fn)
  d <- openxlsx::read.xlsx(path, colNames = FALSE)
  last_nonempty <- max(which(apply(d, 1, function(r) any(!is.na(r) & nzchar(as.character(r))))))
  already <- any(grepl("unweighted group counts", as.character(unlist(d)), ignore.case = TRUE))
  eds <- data.frame(row = 3L, col = 3L, value = "n (%)", stringsAsFactors = FALSE)
  if (!already) {
    eds <- rbind(eds, data.frame(row = last_nonempty + 1L, col = 1L, value = note_n, stringsAsFactors = FALSE))
  }
  v <- pub_xlsx_edit_cells(path, eds, root = root)
  cat("Case->n(%):", fn, " readable=", v$readable, " corrupt=", v$corrupt_cells, "\n")
}

# P0-1: T3-NHANES continuous = T2 continuous
t3 <- file.path(
  base,
  "Table 3-NHANES. Weighted logistic regression of OAScore and Osteoarthritis (NHANES quartile, svyglm, RCS groups).xlsx"
)
d3 <- openxlsx::read.xlsx(t3, colNames = FALSE)
last_nonempty <- max(which(apply(d3, 1, function(r) any(!is.na(r) & nzchar(as.character(r))))))
ed_cont <- data.frame(
  row = c(5L, 5, 5, 5, 5, 5, 5, 5, 5, 5),
  col = c(1L, 4, 5, 6, 7, 8, 9, 10, 11, 12),
  value = c(
    "OAScore continuous (per 1 SD; same as Table 2)",
    "2.95", "(2.83,3.08)", "<0.001",
    "2.75", "(2.62,2.87)", "<0.001",
    "2.49", "(2.37,2.62)", "<0.001"
  ),
  stringsAsFactors = FALSE
)
note3 <- paste0(
  "Continuous OR is the survey-weighted logistic OR per 1 SD of OAScore z ",
  "(identical specification to Table 2 continuous row). ",
  "Binary rows use the RCS primary cutoff grouping."
)
if (!any(grepl("identical specification to Table 2", as.character(unlist(d3))))) {
  ed_cont <- rbind(
    ed_cont,
    data.frame(row = last_nonempty + 1L, col = 1L, value = note3, stringsAsFactors = FALSE)
  )
}
v <- pub_xlsx_edit_cells(t3, ed_cont, root = root)
cat("T3 continuous fix: readable=", v$readable, " corrupt=", v$corrupt_cells, "\n")

t3h <- file.path(
  base,
  "Table 3-HRS. Logistic regression analysis of OAScore and Disease Group - quartile (GLM, RCS cutoff groups).xlsx"
)
d3h <- openxlsx::read.xlsx(t3h, colNames = FALSE)
last_h <- max(which(apply(d3h, 1, function(r) any(!is.na(r) & nzchar(as.character(r))))))
ed_h <- data.frame(
  row = 5L, col = 1L,
  value = "OAScore continuous (per 1 SD; same as Table 2)",
  stringsAsFactors = FALSE
)
if (!any(grepl("matches Table 2 continuous", as.character(unlist(d3h))))) {
  ed_h <- rbind(
    ed_h,
    data.frame(
      row = last_h + 1L, col = 1L,
      value = "Continuous OR matches Table 2 continuous row; binary rows use the RCS primary cutoff grouping.",
      stringsAsFactors = FALSE
    )
  )
}
v <- pub_xlsx_edit_cells(t3h, ed_h, root = root)
cat("T3-HRS label: readable=", v$readable, "\n")

fn_new <- paste0(
  "Continuous variables are presented as median (interquartile range) ",
  "(all continuous covariates were non-normal by Table S2). ",
  "Categorical variables are presented as count (percentage)."
)
for (fn in c(
  "Table 1-HRS. Baseline characteristics of Osteoarthritis.xlsx",
  "Table 1-NHANES. Weighted Baseline Characteristics of Participants Categorized by - OA Status.xlsx"
)) {
  path <- file.path(base, fn)
  d <- openxlsx::read.xlsx(path, colNames = FALSE)
  edits <- list()
  for (i in seq_len(nrow(d))) {
    for (j in seq_len(ncol(d))) {
      v <- d[i, j]
      if (!is.na(v) && grepl("mean \\(standard deviation\\) or median", as.character(v), ignore.case = TRUE)) {
        edits[[length(edits) + 1L]] <- data.frame(row = i, col = j, value = fn_new, stringsAsFactors = FALSE)
      }
    }
  }
  if (!length(edits)) {
    cat("No mean/SD footnote in", fn, "\n")
    next
  }
  v <- pub_xlsx_edit_cells(path, do.call(rbind, edits), root = root)
  cat("T1 footnote:", fn, " ok=", v$readable, "\n")
}

cat("\n=== VERIFY ===\n")
for (fn in case_files[1:4]) {
  d <- openxlsx::read.xlsx(file.path(base, fn), colNames = FALSE)
  cat(fn, "\n  hdr=", d[3, 3], "\n  cont=", paste(as.character(unlist(d[5, 1:12])), collapse = " | "), "\n")
}
