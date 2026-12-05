#!/usr/bin/env Rscript
# step14 SPE 多项 logistic OR → 森林图（仅 adjusted，样式对齐 step13）
# Rscript run/61_preeclampsia/run_61_pe_landmark_spe_forest.R

suppressPackageStartupMessages(library(ggplot2))

tab_path <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/step14_landmark_spe_multinomial/Tables/landmark_SPE_multinomial_OR.csv"
out_dir <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/step14_landmark_spe_multinomial/Figures"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

d <- read.csv(tab_path, stringsAsFactors = FALSE)

.lab_expo <- c(
  LM_BMI = "BMI",
  LM_Weight = "Weight",
  LM_Total_Cholesterol = "Total Cholesterol (TC)",
  LM_Triglycerides = "Triglycerides (TG)",
  LM_HDL_Cholesterol = "HDL-C",
  LM_LDL_Cholesterol = "LDL-C",
  LM_FFA_Cholesterol = "FFA",
  LM_Uric_Acid = "Uric Acid (UA)",
  LM_Creatinine = "Creatinine",
  LM_Urea = "Urea",
  LM_Urine_Protein = "Urine Protein"
)
.expo_order <- names(.lab_expo)

.prep <- function(sub) {
  sub <- sub[order(match(sub$exposure, .expo_order)), , drop = FALSE]
  sub$label <- ifelse(sub$exposure %in% names(.lab_expo),
                      unname(.lab_expo[sub$exposure]), sub$exposure)
  sub$label <- factor(sub$label, levels = rev(unique(sub$label)))
  sub$sig <- ifelse(is.finite(sub$P) & sub$P < 0.05 & sub$OR > 1, "pos",
             ifelse(is.finite(sub$P) & sub$P < 0.05 & sub$OR < 1, "neg", "ns"))
  sub$annot <- ifelse(
    is.finite(sub$P) & sub$P < 0.001,
    sprintf("%.2f (%.2f–%.2f), P<0.001", sub$OR, sub$CI_low, sub$CI_high),
    sprintf("%.2f (%.2f–%.2f), P=%.3f", sub$OR, sub$CI_low, sub$CI_high, sub$P)
  )
  sub
}

.plot_one <- function(sub, panel_title, pdf_path,
                      xlim = NULL, x_breaks = NULL, use_log = TRUE) {
  df <- .prep(sub)
  xmax_data <- max(df$CI_high, na.rm = TRUE)
  xmin_data <- min(df$CI_low, na.rm = TRUE)
  if (is.null(xlim)) {
    x_left <- min(0.45, xmin_data * 0.9)
    x_right_axis <- max(4.2, xmax_data * 1.05)
  } else {
    x_left <- xlim[1]; x_right_axis <- xlim[2]
  }
  if (is.null(x_breaks)) {
    x_breaks <- if (use_log) c(0.5, 1.0, 1.5, 2.0, 3.0, 4.0) else pretty(c(x_left, x_right_axis), 6)
  }
  x_annot <- x_right_axis + (x_right_axis - x_left) * 0.06
  cols <- c(pos = "#C0392B", neg = "#2471A3", ns = "#7F8C8D")

  p <- ggplot(df, aes(x = OR, y = label, color = sig)) +
    geom_vline(xintercept = 1, linetype = "dashed", color = "grey55", linewidth = 0.5) +
    geom_errorbar(aes(xmin = CI_low, xmax = CI_high),
                  width = 0.18, linewidth = 0.55, orientation = "y") +
    geom_point(size = 2.6) +
    geom_text(aes(x = x_annot, label = annot),
              hjust = 0, size = 3.1, color = "grey20", show.legend = FALSE) +
    scale_color_manual(
      values = cols,
      breaks = c("pos", "neg", "ns"),
      labels = c("OR>1, P<0.05", "OR<1, P<0.05", "NS"),
      name = NULL
    ) +
    coord_cartesian(xlim = c(x_left, x_right_axis), clip = "off") +
    labs(
      title = panel_title,
      x = if (use_log) {
        "Adjusted OR (95% CI, log scale) — Rubin Pooled (m=5)"
      } else {
        "Adjusted OR (95% CI) — Rubin Pooled (m=5)"
      },
      y = NULL
    ) +
    theme_bw(base_size = 11) +
    theme(
      plot.title = element_text(face = "bold", size = 11, hjust = 0),
      panel.grid.major.y = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_line(color = "grey90", linewidth = 0.3),
      axis.text.y = element_text(color = "black", size = 10),
      legend.position = "bottom",
      plot.margin = margin(10, 170, 10, 10)
    )
  if (use_log) {
    p <- p + scale_x_log10(breaks = x_breaks, labels = as.character(x_breaks))
  } else {
    p <- p + scale_x_continuous(breaks = x_breaks)
  }

  h <- max(3.6, 0.42 * nrow(df) + 2.2)
  ok <- tryCatch({
    ggsave(pdf_path, p, width = 10.5, height = h, device = grDevices::cairo_pdf)
    TRUE
  }, error = function(e) FALSE)
  if (!ok) ggsave(pdf_path, p, width = 10.5, height = h)
  ggsave(sub("\\.pdf$", ".png", pdf_path), p, width = 10.5, height = h, dpi = 180)
  message("Wrote: ", pdf_path)
}

# 合图：同一 Landmark 上 PE 与 SPE 并排（便于比严重度）
.plot_paired <- function(sub, panel_title, pdf_path,
                         xlim = NULL, x_breaks = NULL, use_log = TRUE) {
  sub$contrast_short <- ifelse(grepl("^PE ", sub$contrast), "PE vs Non-PE", "SPE vs Non-PE")
  sub$contrast_short <- factor(sub$contrast_short, levels = c("PE vs Non-PE", "SPE vs Non-PE"))
  sub <- sub[order(match(sub$exposure, .expo_order), sub$contrast_short), , drop = FALSE]
  sub$label <- ifelse(sub$exposure %in% names(.lab_expo),
                      unname(.lab_expo[sub$exposure]), sub$exposure)
  sub$label <- factor(sub$label, levels = rev(unique(sub$label[order(match(sub$exposure, .expo_order))])))
  sub$sig <- ifelse(is.finite(sub$P) & sub$P < 0.05 & sub$OR > 1, "pos",
             ifelse(is.finite(sub$P) & sub$P < 0.05 & sub$OR < 1, "neg", "ns"))
  sub$annot <- ifelse(
    is.finite(sub$P) & sub$P < 0.001,
    sprintf("%.2f (%.2f–%.2f), P<0.001", sub$OR, sub$CI_low, sub$CI_high),
    sprintf("%.2f (%.2f–%.2f), P=%.3f", sub$OR, sub$CI_low, sub$CI_high, sub$P)
  )

  xmax_data <- max(sub$CI_high, na.rm = TRUE)
  xmin_data <- min(sub$CI_low, na.rm = TRUE)
  if (is.null(xlim)) {
    x_left <- min(0.45, xmin_data * 0.9)
    x_right_axis <- max(4.2, xmax_data * 1.05)
  } else {
    x_left <- xlim[1]; x_right_axis <- xlim[2]
  }
  if (is.null(x_breaks)) {
    x_breaks <- if (use_log) c(0.5, 1.0, 1.5, 2.0, 3.0, 4.0) else pretty(c(x_left, x_right_axis), 6)
  }
  x_annot <- x_right_axis + (x_right_axis - x_left) * 0.04
  cols <- c(pos = "#C0392B", neg = "#2471A3", ns = "#7F8C8D")

  p <- ggplot(sub, aes(x = OR, y = label, color = sig, shape = contrast_short)) +
    geom_vline(xintercept = 1, linetype = "dashed", color = "grey55", linewidth = 0.5) +
    geom_errorbar(aes(xmin = CI_low, xmax = CI_high),
                  width = 0.15, linewidth = 0.5, orientation = "y",
                  position = position_dodge(width = 0.55)) +
    geom_point(size = 2.4, position = position_dodge(width = 0.55)) +
    geom_text(
      aes(x = x_annot, label = paste0(contrast_short, ": ", annot), group = contrast_short),
      hjust = 0, size = 2.7, color = "grey20",
      position = position_dodge(width = 0.55),
      show.legend = FALSE
    ) +
    scale_color_manual(
      values = cols,
      breaks = c("pos", "neg", "ns"),
      labels = c("OR>1, P<0.05", "OR<1, P<0.05", "NS"),
      name = NULL
    ) +
    scale_shape_manual(values = c(16, 17), name = NULL) +
    coord_cartesian(xlim = c(x_left, x_right_axis), clip = "off") +
    labs(
      title = panel_title,
      x = if (use_log) {
        "Adjusted OR (95% CI, log scale) — Rubin Pooled (m=5)"
      } else {
        "Adjusted OR (95% CI) — Rubin Pooled (m=5)"
      },
      y = NULL
    ) +
    theme_bw(base_size = 11) +
    theme(
      plot.title = element_text(face = "bold", size = 11, hjust = 0),
      panel.grid.major.y = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_line(color = "grey90", linewidth = 0.3),
      legend.position = "bottom",
      plot.margin = margin(10, 210, 10, 10)
    )
  if (use_log) {
    p <- p + scale_x_log10(breaks = x_breaks, labels = as.character(x_breaks))
  } else {
    p <- p + scale_x_continuous(breaks = x_breaks)
  }

  n_lab <- length(unique(sub$label))
  h <- max(4.5, 0.7 * n_lab + 2.4)
  ok <- tryCatch({
    ggsave(pdf_path, p, width = 11.5, height = h, device = grDevices::cairo_pdf)
    TRUE
  }, error = function(e) FALSE)
  if (!ok) ggsave(pdf_path, p, width = 11.5, height = h)
  ggsave(sub("\\.pdf$", ".png", pdf_path), p, width = 11.5, height = h, dpi = 180)
  message("Wrote: ", pdf_path)
}

# —— 分结局单图 ——
specs <- list(
  list(lm = "LM14", contrast = "PE vs Non-PE",
       title = "A. LM14: PE vs Non-PE (multinomial, adjusted)",
       file = "Figure_SPE_forest_LM14_PE.pdf",
       xlim = c(0.9, 1.2), breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20), log = FALSE),
  list(lm = "LM14", contrast = "SPE vs Non-PE",
       title = "B. LM14: SPE vs Non-PE (multinomial, adjusted)",
       file = "Figure_SPE_forest_LM14_SPE.pdf",
       xlim = c(0.9, 1.2), breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20), log = FALSE),
  list(lm = "LM28", contrast = "PE vs Non-PE",
       title = "A. LM28: PE vs Non-PE (multinomial, adjusted)",
       file = "Figure_SPE_forest_LM28_PE.pdf",
       xlim = NULL, breaks = NULL, log = TRUE),
  list(lm = "LM28", contrast = "SPE vs Non-PE",
       title = "B. LM28: SPE vs Non-PE (multinomial, adjusted)",
       file = "Figure_SPE_forest_LM28_SPE.pdf",
       xlim = NULL, breaks = NULL, log = TRUE),
  list(lm = "LM14_noCHPE", contrast = "PE vs Non-PE",
       title = "LM14_noCHPE: PE vs Non-PE (adjusted)",
       file = "Figure_SPE_forest_LM14_noCHPE_PE.pdf",
       xlim = c(0.9, 1.2), breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20), log = FALSE),
  list(lm = "LM14_noCHPE", contrast = "SPE vs Non-PE",
       title = "LM14_noCHPE: SPE vs Non-PE (adjusted)",
       file = "Figure_SPE_forest_LM14_noCHPE_SPE.pdf",
       xlim = c(0.9, 1.2), breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20), log = FALSE),
  list(lm = "LM28_noCHPE", contrast = "PE vs Non-PE",
       title = "LM28_noCHPE: PE vs Non-PE (adjusted)",
       file = "Figure_SPE_forest_LM28_noCHPE_PE.pdf",
       xlim = NULL, breaks = NULL, log = TRUE),
  list(lm = "LM28_noCHPE", contrast = "SPE vs Non-PE",
       title = "LM28_noCHPE: SPE vs Non-PE (adjusted)",
       file = "Figure_SPE_forest_LM28_noCHPE_SPE.pdf",
       xlim = NULL, breaks = NULL, log = TRUE)
)

for (sp in specs) {
  sub <- d[d$landmark == sp$lm & d$contrast == sp$contrast, , drop = FALSE]
  if (!nrow(sub)) next
  .plot_one(
    sub, sp$title, file.path(out_dir, sp$file),
    xlim = sp$xlim, x_breaks = sp$breaks, use_log = sp$log
  )
}

# —— PE+SPE 合图（主推荐）——
.plot_paired(
  d[d$landmark == "LM14", , drop = FALSE],
  "LM14 multinomial: PE & SPE vs Non-PE (adjusted)",
  file.path(out_dir, "Figure_SPE_forest_LM14_PE_SPE_paired.pdf"),
  xlim = c(0.9, 1.2),
  x_breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20),
  use_log = FALSE
)
.plot_paired(
  d[d$landmark == "LM28", , drop = FALSE],
  "LM28 multinomial: PE & SPE vs Non-PE (adjusted)",
  file.path(out_dir, "Figure_SPE_forest_LM28_PE_SPE_paired.pdf")
)
.plot_paired(
  d[d$landmark == "LM14_noCHPE", , drop = FALSE],
  "LM14_noCHPE multinomial: PE & SPE vs Non-PE",
  file.path(out_dir, "Figure_SPE_forest_LM14_noCHPE_PE_SPE_paired.pdf"),
  xlim = c(0.9, 1.2),
  x_breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20),
  use_log = FALSE
)
.plot_paired(
  d[d$landmark == "LM28_noCHPE", , drop = FALSE],
  "LM28_noCHPE multinomial: PE & SPE vs Non-PE",
  file.path(out_dir, "Figure_SPE_forest_LM28_noCHPE_PE_SPE_paired.pdf")
)

message("Done -> ", out_dir)
