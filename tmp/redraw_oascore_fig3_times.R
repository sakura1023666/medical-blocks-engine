#!/usr/bin/env Rscript
# Redraw OAScore Fig3 panels with Times/Liberation Serif (fix Arial P0)
suppressPackageStartupMessages({
  library(forestploter)
  library(grid)
})
source("R/utils.R")
ff <- resolve_plot_font_family("Times New Roman")
cat("font=", ff, "\n")

out_dir <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Figures/pdf"
tmp_dir <- "/tmp/oascore_fig3_times"
dir.create(tmp_dir, showWarnings = FALSE, recursive = TRUE)

parse_or <- function(s) {
  s <- gsub("–", "-", s, fixed = TRUE)
  m <- regmatches(s, regexec("^([0-9.]+)\\s*\\(([0-9.]+)\\s*[-–to]+\\s*([0-9.]+)\\)$", s))[[1]]
  if (length(m) < 4) return(c(NA_real_, NA_real_, NA_real_))
  as.numeric(m[2:4])
}

build_side <- function(rows, xlim, title, outfile) {
  n <- nrow(rows)
  est <- lower <- upper <- rep(NA_real_, n)
  for (i in seq_len(n)) {
    if (!is.na(rows$or_txt[i]) && nzchar(rows$or_txt[i])) {
      v <- parse_or(rows$or_txt[i])
      est[i] <- v[1]; lower[i] <- v[2]; upper[i] <- v[3]
    }
  }
  dt <- data.frame(
    Variable = rows$Variable,
    Count = ifelse(is.na(rows$Count), "", as.character(rows$Count)),
    Percent = ifelse(is.na(rows$Percent), "", sprintf("%.1f", rows$Percent)),
    `OR (95% CI)` = ifelse(is.na(rows$or_txt), "", rows$or_txt),
    `P value` = ifelse(is.na(rows$P), "", rows$P),
    `P for interaction` = ifelse(is.na(rows$Pint), "", rows$Pint),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  # blank spacer col for CI
  dt$` ` <- paste(rep(" ", 20), collapse = "")
  ci_col <- which(names(dt) == " ")
  tm <- forest_theme(
    base_size = 10,
    base_family = ff,
    ci_pch = 15,
    ci_col = "#2C3E50",
    refline_gp = gpar(col = "grey50", lty = 2),
    xaxis_gp = gpar(fontsize = 9, fontfamily = ff),
    xlab_gp = gpar(fontsize = 9, fontfamily = ff),
    title_gp = gpar(fontsize = 11, fontface = "bold", fontfamily = ff)
  )
  p <- forest(
    dt,
    est = est,
    lower = lower,
    upper = upper,
    ci_column = ci_col,
    ref_line = 1,
    xlim = xlim,
    ticks_at = if (max(xlim) > 10) c(0, 10, 20, 30, 40, 50, 60) else c(0, 1, 2, 3, 4),
    title = title,
    theme = tm,
    arrow_lab = c("Lower odds (OR<1) - toward No OA", "Higher odds (OR>1) - toward OA")
  )
  h <- max(8, n * 0.32 + 2.2)
  w <- 11
  grDevices::cairo_pdf(outfile, width = w, height = h, family = ff)
  plot(p)
  grDevices::dev.off()
  cat("wrote", outfile, "\n")
}

nhanes <- data.frame(
  Variable = c(
    "Gender", "  Female", "  Male",
    "Marital Status", "  Unmarried", "  Married",
    "Smoking", "  Never", "  Former", "  Current",
    "Race", "  Mexican American", "  Non-Hispanic Black", "  Non-Hispanic White",
    "  Other Hispanic", "  Other Race",
    "Hypertension", "  No", "  Yes",
    "Diabetes", "  No", "  Borderline", "  Yes"
  ),
  Count = c(NA, 18243, 16736, NA, 15682, 19297, NA, 18866, 8988, 7125, NA, 5825, 6400, 17444, 2677, 2633, NA, 22807, 12172, NA, 29985, 760, 4234),
  Percent = c(NA, 52.2, 47.8, NA, 44.8, 55.2, NA, 53.9, 25.7, 20.4, NA, 16.7, 18.3, 49.9, 7.7, 7.5, NA, 65.2, 34.8, NA, 85.7, 2.2, 12.1),
  or_txt = c(NA, "29.09 (21.19-39.93)", "19.74 (13.90-28.04)", NA, "27.21 (19.75-37.49)", "24.39 (17.55-33.89)", NA, "34.87 (24.41-49.81)", "13.70 (9.05-20.74)", "17.91 (11.79-27.21)", NA, "23.99 (12.70-45.29)", "13.17 (8.35-20.77)", "27.01 (19.59-37.24)", "9.96 (4.63-21.44)", "19.48 (7.41-51.23)", NA, "32.15 (24.07-42.95)", "8.42 (5.99-11.85)", NA, "37.92 (28.65-50.18)", "10.80 (3.09-37.75)", "4.32 (2.89-6.47)"),
  P = c(NA, "<0.001", "<0.001", NA, "<0.001", "<0.001", NA, "<0.001", "<0.001", "<0.001", NA, "<0.001", "<0.001", "<0.001", "<0.001", "<0.001", NA, "<0.001", "<0.001", NA, "<0.001", "<0.001", "<0.001"),
  Pint = c("0.943", NA, NA, "0.453", NA, NA, "0.433", NA, NA, NA, "0.804", NA, NA, NA, NA, NA, "0.004", NA, NA, "0.386", NA, NA, NA),
  stringsAsFactors = FALSE
)

hrs <- data.frame(
  Variable = c(
    "Gender", "  Female", "  Male",
    "Marital Status", "  Non-married", "  Married",
    "Smoking", "  No", "  Yes",
    "Race", "  White", "  Black", "  Other",
    "Hypertension", "  No", "  Yes",
    "Diabetes", "  No", "  Yes"
  ),
  Count = c(NA, 3232, 2136, NA, 1972, 3396, NA, 4611, 757, NA, 4370, 715, 283, NA, 2313, 3055, NA, 4243, 1125),
  Percent = c(NA, 60.2, 39.8, NA, 36.7, 63.3, NA, 85.9, 14.1, NA, 81.4, 13.3, 5.3, NA, 43.1, 56.9, NA, 79.0, 21.0),
  or_txt = c(NA, "1.69 (1.47-1.95)", "1.36 (1.13-1.63)", NA, "1.41 (1.18-1.70)", "1.59 (1.38-1.83)", NA, "1.56 (1.38-1.75)", "1.16 (0.84-1.60)", NA, "1.61 (1.43-1.82)", "0.73 (0.52-1.02)", "1.53 (0.86-2.70)", NA, "1.70 (1.43-2.03)", "1.36 (1.17-1.57)", NA, "1.60 (1.41-1.81)", "1.41 (1.10-1.80)"),
  P = c(NA, "<0.001", "0.001", NA, "<0.001", "<0.001", NA, "<0.001", "0.365", NA, "<0.001", "0.064", "0.145", NA, "<0.001", "<0.001", NA, "<0.001", "0.007"),
  Pint = c("0.063", NA, NA, "0.319", NA, NA, "0.093", NA, NA, "<0.001", NA, NA, NA, "0.048", NA, NA, "0.369", NA, NA),
  stringsAsFactors = FALSE
)

pn <- file.path(tmp_dir, "fig3_nhanes.pdf")
ph <- file.path(tmp_dir, "fig3_hrs.pdf")
build_side(nhanes, c(0, 60), "A. NHANES", pn)
build_side(hrs, c(0, 4), "B. HRS", ph)

source("R/dual_db_combine_figures.R")
out_pdf <- file.path(out_dir, "Figure 3. Subgroup forest analyses of OAScore z (Quartile).pdf")
.dual_db_compose_pair_pdf_vector(
  path_a = pn, path_b = ph, out_path = out_pdf, layout = "side",
  label_a = NULL, label_b = NULL, crop_whitespace = TRUE
)
cat("composed ->", out_pdf, "\n")
print(system2("pdffonts", out_pdf, stdout = TRUE))
