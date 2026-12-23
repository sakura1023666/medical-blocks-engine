#!/usr/bin/env Rscript
# Redraw Figure S1 WHO-DAS domain profiles with standard pairing DAS7–8 / DAS9–10
# (align with Table S2). Uses latent_profile checkpoint (has DAS8/DAS9).

suppressPackageStartupMessages({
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
source("R/pub_figure_export.R")

unit <- file.path(
  Sys.getenv("BLOCK_RESULT_ROOT", "/mnt/g/02block_result"),
  "63_SSD", "LPA_Network_Mediaton_42214160", "by_index", "main_full_sample"
)
args <- commandArgs(trailingOnly = TRUE)
i <- match("--project", args)
if (!is.na(i) && i < length(args)) {
  unit <- normalizePath(args[[i + 1L]], winslash = "/", mustWork = TRUE)
}
sr <- file.path(unit, "summary_results")
pdf_dir <- file.path(sr, "Figures", "pdf")
md_dir <- file.path(sr, "Figures", "image_information")
ws <- paste0(sr, "_delivery_workspace")
dir.create(ws, recursive = TRUE, showWarnings = FALSE)
dir.create(pdf_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)

ff <- if (exists("resolve_plot_font_family", mode = "function")) {
  resolve_plot_font_family()
} else {
  "Liberation Serif"
}

ck <- readRDS(file.path(unit, "checkpoints", "latent_profile_tidylpa.rds"))
d <- ck$ctx$data$cleaned
stopifnot(is.data.frame(d), "LCA_class" %in% names(d))
d <- d[!is.na(d$LCA_class), , drop = FALSE]
d$Class <- factor(paste0("C", as.integer(d$LCA_class)), levels = c("C1", "C2", "C3"))

.domain_mean <- function(df, items) {
  cols <- items[items %in% names(df)]
  if (!length(cols)) return(rep(NA_real_, nrow(df)))
  rowMeans(as.data.frame(lapply(df[cols], function(z) suppressWarnings(as.numeric(z)))), na.rm = TRUE)
}

# WHO-DAS 2.0 12-item standard pairing (same as Table S2)
d$Cognition <- .domain_mean(d, c("DAS1", "DAS2"))
d$Mobility <- .domain_mean(d, c("DAS3", "DAS4"))
d$`Self-care` <- .domain_mean(d, c("DAS5", "DAS6"))
d$`Getting along` <- .domain_mean(d, c("DAS7", "DAS8"))
d$`Life activities` <- .domain_mean(d, c("DAS9", "DAS10"))
d$Participation <- .domain_mean(d, c("DAS11", "DAS12"))
doms <- c("Cognition", "Mobility", "Self-care", "Getting along", "Life activities", "Participation")

# QC print vs Table S2 authority cells
for (dm in doms) {
  cat(sprintf(
    "QC %s: C3=%.2f C2=%.2f\n", dm,
    mean(d[[dm]][d$Class == "C3"], na.rm = TRUE),
    mean(d[[dm]][d$Class == "C2"], na.rm = TRUE)
  ))
}

# Align naming with main-text Figure 1 / Table 4 (C1 Low / C2 Moderate / C3 High)
class_lab <- c(
  C1 = "C1 Low",
  C2 = "C2 Moderate",
  C3 = "C3 High"
)
pal <- c(
  "C1 Low" = "#2c7bb6",
  "C2 Moderate" = "#fdae61",
  "C3 High" = "#d7191c"
)

long <- do.call(rbind, lapply(doms, function(dm) {
  data.frame(
    Domain = factor(dm, levels = doms),
    Class = d$Class,
    Score = d[[dm]],
    stringsAsFactors = FALSE
  )
}))
long <- long[is.finite(long$Score), ]
agg <- aggregate(Score ~ Domain + Class, data = long, FUN = function(z) {
  c(mean = mean(z), se = stats::sd(z) / sqrt(length(z)))
})
plot_df <- data.frame(
  Domain = agg$Domain,
  Class = agg$Class,
  mean = agg$Score[, "mean"],
  se = agg$Score[, "se"],
  stringsAsFactors = FALSE
)
plot_df$Domain <- factor(plot_df$Domain, levels = doms)
plot_df$Group_lab <- factor(unname(class_lab[as.character(plot_df$Class)]), levels = unname(class_lab))

p <- ggplot(plot_df, aes(Domain, mean, group = Group_lab, colour = Group_lab)) +
  geom_ribbon(
    aes(ymin = mean - 1.96 * se, ymax = mean + 1.96 * se, fill = Group_lab),
    alpha = 0.12, colour = NA
  ) +
  geom_line(linewidth = 0.95) +
  geom_point(size = 2.4) +
  scale_colour_manual(values = pal) +
  scale_fill_manual(values = pal, guide = "none") +
  scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
  labs(
    title = "Figure S1. WHO-DAS domain profiles by severity class",
    subtitle = "Means with 95% CI; classes = C1 Low / C2 Moderate / C3 High (aligned with Figure 1); domains DAS1-2 / 3-4 / 5-6 / 7-8 / 9-10 / 11-12",
    x = NULL, y = "Domain mean score (0-4)", colour = NULL
  ) +
  theme_bw(base_family = ff, base_size = 11) +
  theme(
    plot.title = element_text(face = "bold", size = 12),
    plot.subtitle = element_text(size = 8.5),
    axis.text.x = element_text(angle = 28, hjust = 1, vjust = 1),
    legend.position = "bottom",
    panel.grid.minor = element_blank()
  )

out_pdf <- file.path(pdf_dir, "Figure S1. WHO-DAS domain profiles.pdf")
if (isTRUE(capabilities("cairo"))) {
  grDevices::cairo_pdf(out_pdf, width = 8.2, height = 5.2, family = ff)
} else {
  grDevices::pdf(out_pdf, width = 8.2, height = 5.2, useDingbats = FALSE)
}
print(p)
grDevices::dev.off()
message("wrote ", out_pdf)

writeLines(c(
  "# Figure S1. WHO-DAS domain profiles",
  "",
  "## 图面说明",
  "按严重度 LCA（C1–C3）绘制 WHO-DAS 六域均分折线及 95% CI 带。",
  "域配对与 Table S2 一致：Cognition (DAS1–2), Mobility (DAS3–4), Self-care (DAS5–6),",
  "Getting along (DAS7–8), Life activities (DAS9–10), Participation (DAS11–12)。",
  "Getting along / Life activities 使用双条目均分（含 DAS8/DAS9），不再用单条目替代。",
  "",
  "## 图上标注",
  sprintf(
    "- Getting along C3/C2 ≈ %.2f / %.2f；Life activities C3/C2 ≈ %.2f / %.2f（与 Table S2 一致）。",
    mean(d$`Getting along`[d$Class == "C3"], na.rm = TRUE),
    mean(d$`Getting along`[d$Class == "C2"], na.rm = TRUE),
    mean(d$`Life activities`[d$Class == "C3"], na.rm = TRUE),
    mean(d$`Life activities`[d$Class == "C2"], na.rm = TRUE)
  ),
  "",
  "## 分析上下文",
  "- 补充图；对应 Table S2。正文 Figure 1 为条目级 LCA 剖面。",
  "- 数据：checkpoints/latent_profile_tidylpa.rds（含 DAS1–DAS12）。"
), file.path(md_dir, "Figure S1. WHO-DAS domain profiles.md"))

# Checklist A: item means 12 x 3
items <- paste0("DAS", 1:12)
item_tab <- do.call(rbind, lapply(items, function(it) {
  x <- suppressWarnings(as.numeric(d[[it]]))
  data.frame(
    Item = it,
    C1_mean = round(mean(x[d$Class == "C1"], na.rm = TRUE), 3),
    C1_SD = round(stats::sd(x[d$Class == "C1"], na.rm = TRUE), 3),
    C2_mean = round(mean(x[d$Class == "C2"], na.rm = TRUE), 3),
    C2_SD = round(stats::sd(x[d$Class == "C2"], na.rm = TRUE), 3),
    C3_mean = round(mean(x[d$Class == "C3"], na.rm = TRUE), 3),
    C3_SD = round(stats::sd(x[d$Class == "C3"], na.rm = TRUE), 3),
    stringsAsFactors = FALSE
  )
}))
utils::write.csv(item_tab, file.path(ws, "checklist_A_LCA_item_means_by_class.csv"), row.names = FALSE)
message("wrote checklist A item means -> ", file.path(ws, "checklist_A_LCA_item_means_by_class.csv"))

if (exists("pub_figure_ensure_formats", mode = "function")) {
  try(pub_figure_ensure_formats(file.path(sr, "Figures"), config = list(
    pub_figures = list(export_png = FALSE, export_tiff = FALSE)
  )), silent = TRUE)
}
