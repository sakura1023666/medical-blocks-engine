#!/usr/bin/env Rscript
suppressPackageStartupMessages({
  library(pROC)
  library(ggplot2)
  library(patchwork)
})
source("R/utils.R")
ff <- resolve_plot_font_family("Times New Roman")
cat("font=", ff, "\n")

nh_path <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Data/Nhanes/D05_ready_for_MI_NHANES.RData"
hr_path <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Data/HRS/D08_HRS_with_OAScore_le013.RData"

e_nh <- new.env(); load(nh_path, envir = e_nh)
e_hr <- new.env(); load(hr_path, envir = e_hr)
cat("NH objects:", paste(ls(e_nh), collapse = ", "), "\n")
cat("HR objects:", paste(ls(e_hr), collapse = ", "), "\n")

pick_df <- function(en) {
  nms <- ls(en)
  # prefer largest data.frame with OAScore
  best <- NULL; best_n <- -1
  for (nm in nms) {
    x <- en[[nm]]
    if (!is.data.frame(x)) next
    cn <- names(x)
    if (!any(grepl("OAScore", cn, ignore.case = TRUE))) next
    if (nrow(x) > best_n) { best <- x; best_n <- nrow(x) }
  }
  best
}

nh <- pick_df(e_nh)
hr <- pick_df(e_hr)
stopifnot(!is.null(nh), !is.null(hr))
cat("NH n=", nrow(nh), " cols sample:", paste(head(names(nh), 20), collapse = ","), "\n")
cat("HR n=", nrow(hr), " cols sample:", paste(head(names(hr), 20), collapse = ","), "\n")

resolve_cols <- function(df) {
  ix <- intersect(c("OAScore_z", "OAScore.z", "OAScore"), names(df))
  if (!length(ix)) {
    ix <- names(df)[grepl("^OAScore", names(df), ignore.case = TRUE)]
  }
  outc <- intersect(c("Osteoarthritis", "Disease_Group", "OA", "y_oa", "fustatus"), names(df))
  if (!length(outc)) {
    outc <- names(df)[grepl("Osteo|Disease_Group|^OA$|y_oa", names(df), ignore.case = TRUE)]
  }
  list(ix = ix[1], out = outc[1])
}

roc_panel <- function(df, title, expected_auc = NULL) {
  cols <- resolve_cols(df)
  cat(title, " ix=", cols$ix, " out=", cols$out, "\n")
  x <- suppressWarnings(as.numeric(df[[cols$ix]]))
  y_raw <- df[[cols$out]]
  y <- if (is.numeric(y_raw) || is.logical(y_raw)) {
    as.integer(y_raw)
  } else {
    yr <- as.character(y_raw)
    as.integer(yr %in% c("OA", "Osteoarthritis", "1", "Yes", "yes"))
  }
  # Prefer analysis-complete HRS n=5368 if larger raw present
  if (!is.null(df$OAScore_z) && sum(is.finite(as.numeric(df$OAScore_z))) < nrow(df)) {
    # no-op; filtered below via ok
  }
  ok <- is.finite(x) & !is.na(y)
  x <- x[ok]; y <- y[ok]
  r <- pROC::roc(y, x, quiet = TRUE, direction = "auto")
  ci <- pROC::ci.auc(r)
  coords <- pROC::coords(r, "best", ret = c("threshold", "sensitivity", "specificity"), best.method = "youden")
  auc_v <- as.numeric(pROC::auc(r))
  cat(sprintf("  AUC=%.3f CI=%.3f-%.3f thr=%.4f\n", auc_v, ci[1], ci[3], as.numeric(coords["threshold"])))
  dd <- data.frame(
    fpr = 1 - r$specificities,
    tpr = r$sensitivities
  )
  lab <- sprintf("AUC = %.3f\n95%% CI: [%.3f, %.3f]\nCutoff: %.3f", auc_v, ci[1], ci[3], as.numeric(coords["threshold"]))
  list(
    plot = ggplot(dd, aes(fpr, tpr)) +
      geom_path(linewidth = 0.7, color = "#1f4e79") +
      geom_abline(slope = 1, intercept = 0, linetype = 2, color = "grey50") +
      coord_equal(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
      labs(title = title, x = "1 - Specificity", y = "Sensitivity") +
      annotate("text", x = 0.62, y = 0.22, label = lab, hjust = 0, size = 3.2, family = ff) +
      theme_classic(base_family = ff, base_size = 11) +
      theme(
        plot.title = element_text(face = "bold", size = 12),
        axis.title = element_text(size = 11),
        axis.text = element_text(size = 10)
      ),
    metrics = data.frame(
      Cohort = title,
      N = length(y),
      Events = sum(y == 1L),
      AUC = sprintf("%.3f", auc_v),
      AUC_CI = sprintf("%.3f–%.3f", ci[1], ci[3]),
      Youden_cutoff = sprintf("%.3f", as.numeric(coords["threshold"])),
      stringsAsFactors = FALSE
    )
  )
}

p_nh <- roc_panel(nh, "A. NHANES")
p_hr <- roc_panel(hr, "B. HRS")

out_pdf <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Figures/pdf/Figure S2. ROC curve for OAScore z.pdf"
g <- p_nh$plot + p_hr$plot + plot_annotation(
  title = "ROC curve for OAScore z",
  theme = theme(plot.title = element_text(family = ff, face = "bold", size = 13))
)
grDevices::cairo_pdf(out_pdf, width = 10, height = 4.8, family = ff)
print(g)
grDevices::dev.off()
cat("wrote", out_pdf, "\n")
print(system2("pdffonts", shQuote(out_pdf), stdout = TRUE))

# Table S10
tab <- rbind(p_nh$metrics, p_hr$metrics)
wb <- openxlsx::createWorkbook()
openxlsx::addWorksheet(wb, "Sheet1")
title <- "Table S10. ROC performance of OAScore z (Youden)"
st_t <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 12, textDecoration = "bold")
st_b <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11)
openxlsx::writeData(wb, 1, title, startRow = 1, startCol = 1)
openxlsx::addStyle(wb, 1, st_t, rows = 1, cols = 1)
openxlsx::writeData(wb, 1, tab, startRow = 3, startCol = 1)
openxlsx::addStyle(wb, 1, st_b, rows = 3:(3 + nrow(tab)), cols = 1:ncol(tab), gridExpand = TRUE)
openxlsx::writeData(
  wb, 1,
  "HRS AUC is descriptive only; primary HRS external check is association OR (Table 2/3), not discrimination.",
  startRow = 6, startCol = 1
)
openxlsx::addStyle(wb, 1, st_b, rows = 6, cols = 1)
out_xlsx <- "/mnt/g/02block_result/04_Osteoarthritis/incidence_38341157/by_index/OAScore_z/summary_results/Tables/Table S10. ROC performance of OAScore z (Youden).xlsx"
openxlsx::saveWorkbook(wb, out_xlsx, overwrite = TRUE)
cat("wrote", out_xlsx, "\n")
