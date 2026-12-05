#!/usr/bin/env Rscript
# Landmark adjusted OR 森林图（参考样式：ggplot + 右标注 + 红/蓝/灰显著性）
# Rscript run/61_preeclampsia/run_61_pe_landmark_or_forest.R

suppressPackageStartupMessages(library(ggplot2))

tab_path <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/step13_landmark_mi_or_roc_binary/Tables/landmark_OR_Rubin.csv"
out_dir <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/step13_landmark_mi_or_roc_binary/Figures"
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

.fmt_p <- function(p) {
  ifelse(p < 0.001, "<0.001", sprintf("%.3f", p))
}

.prep <- function(sub) {
  sub <- sub[sub$model == "adjusted", , drop = FALSE]
  sub <- sub[order(match(sub$exposure, .expo_order)), , drop = FALSE]
  sub$label <- ifelse(sub$exposure %in% names(.lab_expo),
                      unname(.lab_expo[sub$exposure]), sub$exposure)
  sub$label <- factor(sub$label, levels = rev(sub$label))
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
    x_left <- xlim[1]
    x_right_axis <- xlim[2]
  }
  if (is.null(x_breaks)) {
    x_breaks <- if (use_log) c(0.5, 1.0, 1.5, 2.0, 3.0, 4.0) else pretty(c(x_left, x_right_axis), 6)
  }
  # 右侧文字放在坐标轴外
  x_annot <- x_right_axis + (x_right_axis - x_left) * 0.06

  cols <- c(pos = "#C0392B", neg = "#2471A3", ns = "#7F8C8D")

  p <- ggplot(df, aes(x = OR, y = label, color = sig)) +
    geom_vline(xintercept = 1, linetype = "dashed", color = "grey55", linewidth = 0.5) +
    geom_errorbar(
      aes(xmin = CI_low, xmax = CI_high),
      width = 0.18, linewidth = 0.55, orientation = "y"
    ) +
    geom_point(size = 2.6) +
    geom_text(
      aes(x = x_annot, label = annot),
      hjust = 0, size = 3.1, color = "grey20",
      show.legend = FALSE
    ) +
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
      plot.title = element_text(face = "bold", size = 12, hjust = 0),
      panel.grid.major.y = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_line(color = "grey90", linewidth = 0.3),
      axis.text.y = element_text(color = "black", size = 10),
      axis.text.x = element_text(color = "black"),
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
  if (!ok || !file.exists(pdf_path) || file.info(pdf_path)$size < 100) {
    ggsave(pdf_path, p, width = 10.5, height = h)
  }
  png_path <- sub("\\.pdf$", ".png", pdf_path)
  ggsave(png_path, p, width = 10.5, height = h, dpi = 180)
  message("Wrote: ", pdf_path)
}

# LM14：OR 贴近 1，横轴收紧到 0.9–1.2（线性 OR；口误 -0.1 按 0.9 处理）
.plot_one(
  d[d$landmark == "LM14", , drop = FALSE],
  "A. LM14 Adjusted aOR Across Exposures (New-Onset PE)",
  file.path(out_dir, "Figure_landmark_OR_forest_LM14_adjusted.pdf"),
  xlim = c(0.9, 1.2),
  x_breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20),
  use_log = FALSE
)
.plot_one(
  d[d$landmark == "LM28", , drop = FALSE],
  "A. LM28 Adjusted aOR Across Exposures (New-Onset PE)",
  file.path(out_dir, "Figure_landmark_OR_forest_LM28_adjusted.pdf")
)

# noCHPE 敏感性
.plot_one(
  d[d$landmark == "LM14_noCHPE", , drop = FALSE],
  "LM14 Adjusted aOR (exclude CH+PE)",
  file.path(out_dir, "Figure_landmark_OR_forest_LM14_noCHPE_adjusted.pdf"),
  xlim = c(0.9, 1.2),
  x_breaks = c(0.90, 0.95, 1.00, 1.05, 1.10, 1.15, 1.20),
  use_log = FALSE
)
.plot_one(
  d[d$landmark == "LM28_noCHPE", , drop = FALSE],
  "LM28 Adjusted aOR (exclude CH+PE)",
  file.path(out_dir, "Figure_landmark_OR_forest_LM28_noCHPE_adjusted.pdf")
)

# 清理旧的 crude_adjusted / 合图（避免混淆）
old <- c(
  "Figure_landmark_OR_forest_LM14_crude_adjusted.pdf",
  "Figure_landmark_OR_forest_LM28_crude_adjusted.pdf",
  "Figure_landmark_OR_forest_LM14_LM28_adjusted.pdf"
)
for (f in old) {
  p <- file.path(out_dir, f)
  if (file.exists(p)) file.remove(p)
}

message("Done -> ", out_dir)
