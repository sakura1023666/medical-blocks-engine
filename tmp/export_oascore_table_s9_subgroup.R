#!/usr/bin/env Rscript
# Export Table S9 subgroup from Figure 3 text + HRS step table (SCI three-line via openxlsx)
suppressPackageStartupMessages({
  library(openxlsx)
})
source("R/utils.R") # Times styles if available

out_dir <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Tables"
fig_txt <- "/tmp/fig3_oa.txt"
stopifnot(file.exists(fig_txt))
lines <- readLines(fig_txt, warn = FALSE)

# Parse NHANES block lines that look like: Level  Count  Pct  OR (lo to hi)  P
parse_side <- function(side = c("NHANES", "HRS")) {
  side <- match.arg(side)
  # crude: take all content lines; identify by known level tokens order from Fig3
  # Better structured parse from full text dump already harvested
  NULL
}

nhanes <- data.frame(
  Variable = c(
    "Gender", " Female", " Male",
    "Marital Status", " Unmarried", " Married",
    "Smoking", " Never", " Former", " Current",
    "Race", " Mexican American", " Non-Hispanic Black", " Non-Hispanic White",
    " Other Hispanic", " Other Race",
    "Hypertension", " No", " Yes",
    "Diabetes", " No", " Borderline", " Yes"
  ),
  Count = c(
    NA, 18243, 16736,
    NA, 15682, 19297,
    NA, 18866, 8988, 7125,
    NA, 5825, 6400, 17444, 2677, 2633,
    NA, 22807, 12172,
    NA, 29985, 760, 4234
  ),
  Percent = c(
    NA, 52.2, 47.8,
    NA, 44.8, 55.2,
    NA, 53.9, 25.7, 20.4,
    NA, 16.7, 18.3, 49.9, 7.7, 7.5,
    NA, 65.2, 34.8,
    NA, 85.7, 2.2, 12.1
  ),
  `OR (95% CI)` = c(
    NA, "29.09 (21.19–39.93)", "19.74 (13.90–28.04)",
    NA, "27.21 (19.75–37.49)", "24.39 (17.55–33.89)",
    NA, "34.87 (24.41–49.81)", "13.70 (9.05–20.74)", "17.91 (11.79–27.21)",
    NA, "23.99 (12.70–45.29)", "13.17 (8.35–20.77)", "27.01 (19.59–37.24)",
    "9.96 (4.63–21.44)", "19.48 (7.41–51.23)",
    NA, "32.15 (24.07–42.95)", "8.42 (5.99–11.85)",
    NA, "37.92 (28.65–50.18)", "10.80 (3.09–37.75)", "4.32 (2.89–6.47)"
  ),
  `P value` = c(
    NA, "<0.001", "<0.001",
    NA, "<0.001", "<0.001",
    NA, "<0.001", "<0.001", "<0.001",
    NA, "<0.001", "<0.001", "<0.001", "<0.001", "<0.001",
    NA, "<0.001", "<0.001",
    NA, "<0.001", "<0.001", "<0.001"
  ),
  `P for interaction` = c(
    "0.943", NA, NA,
    "0.453", NA, NA,
    "0.433", NA, NA, NA,
    "0.804", NA, NA, NA, NA, NA,
    "0.004", NA, NA,
    "0.386", NA, NA, NA
  ),
  check.names = FALSE,
  stringsAsFactors = FALSE
)

hrs <- data.frame(
  Variable = c(
    "Gender", " Female", " Male",
    "Marital Status", " Non-married", " Married",
    "Smoking", " No", " Yes",
    "Race", " White", " Black", " Other",
    "Hypertension", " No", " Yes",
    "Diabetes", " No", " Yes"
  ),
  Count = c(
    NA, 3232, 2136,
    NA, 1972, 3396,
    NA, 4611, 757,
    NA, 4370, 715, 283,
    NA, 2313, 3055,
    NA, 4243, 1125
  ),
  Percent = c(
    NA, 60.2, 39.8,
    NA, 36.7, 63.3,
    NA, 85.9, 14.1,
    NA, 81.4, 13.3, 5.3,
    NA, 43.1, 56.9,
    NA, 79.0, 21.0
  ),
  `OR (95% CI)` = c(
    NA, "1.69 (1.47–1.95)", "1.36 (1.13–1.63)",
    NA, "1.41 (1.18–1.70)", "1.59 (1.38–1.83)",
    NA, "1.56 (1.38–1.75)", "1.16 (0.84–1.60)",
    NA, "1.61 (1.43–1.82)", "0.73 (0.52–1.02)", "1.53 (0.86–2.70)",
    NA, "1.70 (1.43–2.03)", "1.36 (1.17–1.57)",
    NA, "1.60 (1.41–1.81)", "1.41 (1.10–1.80)"
  ),
  `P value` = c(
    NA, "<0.001", "0.001",
    NA, "<0.001", "<0.001",
    NA, "<0.001", "0.365",
    NA, "<0.001", "0.064", "0.145",
    NA, "<0.001", "<0.001",
    NA, "<0.001", "0.007"
  ),
  `P for interaction` = c(
    "0.063", NA, NA,
    "0.319", NA, NA,
    "0.093", NA, NA,
    "<0.001", NA, NA, NA,
    "0.048", NA, NA,
    "0.369", NA, NA
  ),
  check.names = FALSE,
  stringsAsFactors = FALSE
)

write_sci <- function(df, path, title, footnotes) {
  wb <- createWorkbook()
  addWorksheet(wb, "Sheet1")
  hdr_style <- createStyle(fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
                           border = "bottom", borderStyle = "thin")
  body_style <- createStyle(fontName = "Times New Roman", fontSize = 11)
  title_style <- createStyle(fontName = "Times New Roman", fontSize = 12, textDecoration = "bold")
  writeData(wb, 1, title, startRow = 1, startCol = 1)
  addStyle(wb, 1, title_style, rows = 1, cols = 1)
  writeData(wb, 1, df, startRow = 3, startCol = 1, colNames = TRUE, keepNA = FALSE)
  addStyle(wb, 1, hdr_style, rows = 3, cols = seq_len(ncol(df)), gridExpand = TRUE)
  nr <- nrow(df)
  addStyle(wb, 1, body_style, rows = 4:(3 + nr), cols = seq_len(ncol(df)), gridExpand = TRUE)
  # top/bottom rules around header
  for (i in seq_along(footnotes)) {
    writeData(wb, 1, footnotes[i], startRow = 4 + nr + i, startCol = 1)
    addStyle(wb, 1, body_style, rows = 4 + nr + i, cols = 1)
  }
  setColWidths(wb, 1, cols = seq_len(ncol(df)), widths = "auto")
  saveWorkbook(wb, path, overwrite = TRUE)
}

fn_common <- c(
  "Contrast = highest versus lowest OAScore z quartile within each stratum on the full analytic sample.",
  "Counts are unweighted stratum n; OR (95% CI) and P match Figure 3 panel values.",
  "P for interaction tests exposure–stratum interaction on the full sample."
)

write_sci(
  nhanes,
  file.path(out_dir, "Table S9-NHANES. Subgroup forest analyses of OAScore z (Quartile).xlsx"),
  "Table S9-NHANES. Subgroup forest analyses of OAScore z (Quartile)",
  c(fn_common, "Survey-weighted logistic models (svyglm) within NHANES strata.")
)
write_sci(
  hrs,
  file.path(out_dir, "Table S9-HRS. Subgroup forest analyses of OAScore z (Quartile).xlsx"),
  "Table S9-HRS. Subgroup forest analyses of OAScore z (Quartile)",
  c(fn_common, "Unweighted logistic models (GLM) within HRS strata.",
    "Smoking No/Yes = 4,611/757 after single imputation (canonical completed dataset).")
)
cat("Wrote Table S9-NHANES and Table S9-HRS\n")
