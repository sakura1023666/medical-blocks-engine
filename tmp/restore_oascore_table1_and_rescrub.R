#!/usr/bin/env Rscript
# Restore Table1 from NHANES/HRS source, rescrub with fixed engine, re-apply median footnote
source("R/pub_xlsx_surgical.R")
root <- "/mnt/e/01block/01Block-new-Final"
deliv <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Tables"
idx <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z"

copies <- list(
  c(
    file.path(idx, "NHANES/Tables/Table 1-NHANES. Weighted Baseline Characteristics of Participants Categorized by - OA Status.xlsx"),
    file.path(deliv, "Table 1-NHANES. Weighted Baseline Characteristics of Participants Categorized by - OA Status.xlsx")
  ),
  c(
    file.path(idx, "HRS/Tables/Table 1-HRS. Baseline characteristics of Osteoarthritis.xlsx"),
    file.path(deliv, "Table 1-HRS. Baseline characteristics of Osteoarthritis.xlsx")
  )
)
for (pr in copies) {
  stopifnot(file.exists(pr[[1]]))
  ok <- file.copy(pr[[1]], pr[[2]], overwrite = TRUE)
  cat("copy", basename(pr[[1]]), "-> delivery", ok, "\n")
}

# Rescrub with FIXED python
py <- file.path(root, "python/pub_xlsx_scrub_display.py")
for (pr in copies) {
  st <- system2("python3", c(py, pr[[2]]), stdout = TRUE, stderr = TRUE)
  cat(paste(st, collapse = "\n"), "\n")
}

fn_new <- paste0(
  "Continuous variables are presented as median (interquartile range) ",
  "(all continuous covariates were non-normal by Table S2). ",
  "Categorical variables are presented as count (percentage)."
)
for (pr in copies) {
  path <- pr[[2]]
  d <- openxlsx::read.xlsx(path, colNames = FALSE)
  edits <- list()
  for (i in seq_len(nrow(d))) {
    for (j in seq_len(ncol(d))) {
      v <- d[i, j]
      if (!is.na(v) && grepl("mean \\(standard deviation\\) or median|median \\(interquartile range\\)", as.character(v), ignore.case = TRUE)) {
        edits[[length(edits) + 1L]] <- data.frame(row = i, col = j, value = fn_new, stringsAsFactors = FALSE)
      }
    }
  }
  if (length(edits)) {
    v <- pub_xlsx_edit_cells(path, do.call(rbind, edits), root = root)
    cat("footnote", basename(path), v$readable, "\n")
  } else {
    # append if missing
    last <- max(which(apply(d, 1, function(r) any(!is.na(r) & nzchar(as.character(r))))))
    v <- pub_xlsx_edit_cells(path, data.frame(row = last + 1L, col = 1L, value = fn_new, stringsAsFactors = FALSE), root = root)
    cat("footnote appended", basename(path), v$readable, "\n")
  }
}

# Verify no mangled marital/smoke cells
cat("\n=== VERIFY NHANES ===\n")
system2("python3", c("-c", sprintf("
from openpyxl import load_workbook
import subprocess
p=%s
subprocess.check_call(['python3','R/pub_xlsx_tools/xlsx_strip.py',p])
wb=load_workbook(p)
ws=wb.active
for r in range(14,20):
    print(r, [ws.cell(r,c).value for c in range(1,5)])
", shQuote(copies[[1]][[2]])))
