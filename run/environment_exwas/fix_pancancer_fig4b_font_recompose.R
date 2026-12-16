#!/usr/bin/env Rscript
# 方案 b：只重画 Figure 4B 标注（去 α̂ 豆腐框）并用已有分面板重拼 Figure 4
ROOT <- "/mnt/e/01block/01Block-new-Final"
BASE <- "/mnt/g/02block_result/58_cancer/environment_41380607"
source(file.path(ROOT, "R/utils.R"))
suppressPackageStartupMessages(library(ggplot2))

out_ds <- file.path(BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/_downstream")
panel_dir <- file.path(out_ds, "fig4_panels")
fig_pdf <- file.path(BASE, "summary_results/Figures/pdf")
dir.create(fig_pdf, recursive = TRUE, showWarnings = FALSE)

ers_fit <- readRDS(file.path(out_ds, "ERS_adaptive_enet_fit.rds"))
.font <- resolve_plot_font_family("Times New Roman")

ap <- ers_fit$alpha_path
ap <- ap[is.finite(ap$cvm), , drop = FALSE]
cvm0 <- min(ap$cvm, na.rm = TRUE)
ap$cvm_rel <- (ap$cvm / cvm0 - 1) * 100
ap$lo_rel <- ((ap$cvm - ap$cvsd) / cvm0 - 1) * 100
ap$hi_rel <- ((ap$cvm + ap$cvsd) / cvm0 - 1) * 100
ylab_b <- "CV error increase vs best alpha (%)"
if (!any(is.finite(ap$cvm_rel)) || diff(range(ap$cvm_rel, na.rm = TRUE)) < 1e-9) {
  ap$cvm_rel <- ap$cvm
  ap$lo_rel <- ap$cvm - ap$cvsd
  ap$hi_rel <- ap$cvm + ap$cvsd
  ylab_b <- "Cross-validation binomial loss"
}
yr_b <- range(c(ap$lo_rel, ap$hi_rel), na.rm = TRUE)
pad_b <- max(0.15, diff(yr_b) * 0.12)
p4b <- ggplot(ap, aes(alpha, cvm_rel)) +
  geom_ribbon(aes(ymin = lo_rel, ymax = hi_rel),
              fill = "#9ECAE1", alpha = 0.35, na.rm = TRUE) +
  geom_line(color = "#08519C", linewidth = 0.9, na.rm = TRUE) +
  geom_point(aes(size = pmax(1, nzero)), color = "#08519C", na.rm = TRUE) +
  geom_vline(xintercept = ers_fit$alpha, linetype = 2, color = "#B2182B") +
  geom_hline(yintercept = 0, linetype = 3, color = "grey55") +
  # 竖线左侧、略靠右（贴近竖线但不压线）
  annotate(
    "text",
    x = max(0.02, ers_fit$alpha - 0.055),
    y = max(ap$hi_rel, na.rm = TRUE) * 0.88,
    label = sprintf("alpha-hat=%.2f", ers_fit$alpha),
    hjust = 1, vjust = 0.5, color = "#B2182B", family = .font, size = 2.2
  ) +
  scale_size_continuous(name = "Non-zero\ncoefs", range = c(2, 5.5)) +
  coord_cartesian(ylim = c(yr_b[1] - pad_b * 0.6, yr_b[2] + pad_b * 0.85), clip = "on") +
  labs(x = "alpha", y = ylab_b) +
  theme_bw(base_family = .font, base_size = 11) +
  theme(
    panel.grid.minor = element_blank(),
    plot.title = element_blank(),
    legend.position = "right",
    plot.margin = margin(4, 6, 4, 4)
  )

b_path <- file.path(panel_dir, "Figure 4B. Elastic-net alpha tuning.pdf")
pipeline_pdf_device(b_path, width = 7.6, height = 5.0, family = "Times New Roman")
print(p4b)
grDevices::dev.off()
message("rewrote ", b_path)

# 4F：收紧边距与画布，减少拼图空白
sg_path <- file.path(
  BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/Tables/Table. ERS subgroup associations.csv"
)
if (!file.exists(sg_path)) {
  sg_path <- file.path(out_ds, "fig4_panels/../Table_ERS_subgroup_m1_simple.csv")
}
if (file.exists(file.path(BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/Tables/Table. ERS subgroup associations.csv"))) {
  sg <- utils::read.csv(
    file.path(BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/Tables/Table. ERS subgroup associations.csv"),
    stringsAsFactors = FALSE
  )
  lab_map <- c(
    Overall = "Overall", Male = "Male", Female = "Female",
    Age_lt60 = "Age < 65", Age_ge60 = "Age \u2265 65",
    Age_lt65 = "Age < 65", Age_ge65 = "Age \u2265 65",
    Alcohol_yes = "Alcohol: yes", Alcohol_no = "Alcohol: no"
  )
  sg$lab <- ifelse(sg$stratum %in% names(lab_map), lab_map[sg$stratum], sg$stratum)
  sg$lab <- factor(sg$lab, levels = rev(unique(sg$lab)))
  xmaxf <- max(sg$hi, na.rm = TRUE) * 1.08
  p4f <- ggplot(sg, aes(OR, lab, xmin = lo, xmax = hi)) +
    geom_vline(xintercept = 1, linetype = 2, color = "grey55") +
    geom_errorbar(aes(xmin = lo, xmax = hi), orientation = "y", width = 0.18, color = "#2166AC") +
    geom_point(size = 2.1, color = "#2166AC") +
    coord_cartesian(xlim = c(min(0.55, min(sg$lo, na.rm = TRUE) * 0.98), xmaxf)) +
    labs(x = "Odds ratio (per IQR of ERS)", y = NULL) +
    theme_bw(base_family = .font, base_size = 10) +
    theme(
      panel.grid.minor = element_blank(),
      plot.title = element_blank(),
      plot.margin = margin(2, 4, 2, 2),
      axis.text.y = element_text(size = 9),
      axis.title.x = element_text(size = 9)
    )
  f_path <- file.path(panel_dir, "Figure 4F. ERS subgroup forest.pdf")
  # 行数少 → 更矮画布，减少周边空白
  pipeline_pdf_device(f_path, width = 6.2, height = 3.6, family = "Times New Roman")
  print(p4f)
  grDevices::dev.off()
  message("rewrote ", f_path, " (tighter canvas)")
}

files <- c(
  "Figure 4A. Toxicant correlation.pdf",
  "Figure 4B. Elastic-net alpha tuning.pdf",
  "Figure 4C. Elastic-net lambda path.pdf",
  "Figure 4D. ERS forest.pdf",
  "Figure 4E. ERS RCS.pdf",
  "Figure 4F. ERS subgroup forest.pdf"
)
for (fn in files) {
  if (!file.exists(file.path(panel_dir, fn))) stop("缺面板: ", fn, call. = FALSE)
}

py <- tempfile(fileext = ".py")
writeLines(c(
  "import fitz, os",
  sprintf("base = r'%s'", panel_dir),
  sprintf("out_dir = r'%s'", fig_pdf),
  sprintf("files = %s", paste0("['", paste(files, collapse = "', '"), "']")),
  "W, H, margin, title_h = 11*72, 7.4*72, 12, 0",
  "cols, rows = 3, 2",
  "cw = (W - margin*(cols+1)) / cols",
  "ch = (H - title_h - margin*(rows+1)) / rows",
  "out = fitz.open()",
  "page = out.new_page(width=W, height=H)",
  "labels = 'ABCDEF'",
  "fontfile = '/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf'",
  "if not os.path.exists(fontfile):",
  "    fontfile = '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'",
  "for i, fn in enumerate(files):",
  "    r, c = divmod(i, 3)",
  "    x0 = margin + c * (cw + margin)",
  "    y0 = title_h + margin + r * (ch + margin)",
  "    rect = fitz.Rect(x0, y0 + 16, x0 + cw, y0 + ch)",
  "    src = fitz.open(os.path.join(base, fn))",
  "    page.show_pdf_page(rect, src, 0, keep_proportion=True)",
  "    page.insert_text((x0 + 4, y0 + 12), labels[i], fontsize=14, fontfile=fontfile, fontname='liberationserif-bold')",
  "    src.close()",
  "out_path = os.path.join(out_dir, 'Figure 4. ERS panels A-F.pdf')",
  "out.save(out_path); out.close(); print('wrote', out_path)"
), py)
status <- system2("python3", py)
if (!identical(as.integer(status), 0L)) stop("collage failed", call. = FALSE)

# refresh md
writeLines(c(
  "# Figure 4. ERS panels A-F",
  "",
  "## 图面说明",
  "上三下三：A 全池 63 毒物弦图(|r|>0.3)；B gcdnet α-CV（标注 alpha-hat，避免特殊字符豆腐框）；C adaptive gcdnet λ 路径；D ERS 加权 logistic；E 剂量反应 OR；F Model2 调整后亚组。",
  "方案 b：维持六面板；仅修字体/标注可读性。",
  "",
  "## 分析上下文",
  "ERS 全暴露池；Z-score；Model2=Gender+Race+PIR cat+Alcohol drinking+eGFR。"
), file.path(BASE, "summary_results/Figures/image_information/Figure 4. ERS panels A-F.md"))

txt <- paste(system2("pdftotext", c(file.path(fig_pdf, "Figure 4. ERS panels A-F.pdf"), "-"), stdout = TRUE), collapse = " ")
message("[Fig4] has tofu-like empty box near alpha? check label: ", grepl("alpha-hat", txt, fixed = TRUE))
message("DONE Fig4B font + recompose")
