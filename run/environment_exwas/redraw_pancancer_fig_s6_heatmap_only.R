#!/usr/bin/env Rscript
# Figure S6：63 毒物相关热图（无 Smoke 叠加字）；配色与 S2 一致（正蓝负红）
#   Rscript run/environment_exwas/redraw_pancancer_fig_s6_heatmap_only.R
#
ROOT <- "/mnt/e/01block/01Block-new-Final"
BASE <- "/mnt/g/02block_result/58_cancer/environment_41380607"
setwd(ROOT)
source("R/environment_exwas_core.R")
source("R/environment_exwas_aligned.R")
source("R/environment_exwas_toxicant.R")
source("R/exwas_pub_digits.R")
source("R/utils.R")

suppressPackageStartupMessages({
  library(ComplexHeatmap)
  library(circlize)
  library(grid)
})

fig_pdf <- file.path(BASE, "summary_results/Figures/pdf")
fig_md <- file.path(BASE, "summary_results/Figures/image_information")
dir.create(fig_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)

.font <- resolve_plot_font_family("Times New Roman")
message("[S6] build analytic")
built <- exwas_tox_build_cancer_table("pancancer", file.path(BASE, "data"), 20L)
d0 <- built$data
d0 <- d0[is.finite(exwas_to_num(d0$URXUCR)) & exwas_to_num(d0$URXUCR) > 0, ]
d0 <- d0[is.finite(exwas_to_num(d0$WTSA2YR)) & exwas_to_num(d0$WTSA2YR) > 0, ]
tox <- intersect(built$tox_cols, names(d0))
d1 <- exwas_tox_creatinine_adjust(d0, tox)$data
scr <- exwas_tox_screen_transform(d1, tox)
person <- exwas_tox_drop_person_missing(
  scr$data, scr$keep, 1 / 3, "cycle", sub("_(ln|bin)$", "", scr$keep)
)
df <- person$data
cols <- intersect(scr$keep, names(df))
bare <- sub("_(ln|bin)$", "", cols)
lab_map <- stats::setNames(as.character(built$code$Exposure), as.character(built$code$Labels))
fam_map <- stats::setNames(as.character(built$code$Family), as.character(built$code$Labels))
disp <- exwas_display_label(ifelse(bare %in% names(lab_map), unname(lab_map[bare]), bare))
fam <- ifelse(bare %in% names(fam_map), unname(fam_map[bare]), "Other")
ord <- order(fam, disp)
cols <- cols[ord]; disp <- make.unique(disp[ord]); fam <- fam[ord]

Xm <- df[, cols, drop = FALSE]
for (nm in names(Xm)) Xm[[nm]] <- exwas_to_num(Xm[[nm]])
R <- suppressWarnings(stats::cor(as.matrix(Xm), use = "pairwise.complete.obs"))
rownames(R) <- colnames(R) <- disp

# 与 S2 同向：负红 / 正蓝
col_fun <- circlize::colorRamp2(
  c(-1, -0.5, 0, 0.5, 1),
  c("#67001F", "#B2182B", "#F7F7F7", "#4393C3", "#053061")
)

ht <- ComplexHeatmap::Heatmap(
  R,
  name = "Correlation\ncoefficient",
  col = col_fun,
  na_col = "grey85",
  cluster_rows = FALSE,
  cluster_columns = FALSE,
  show_row_names = TRUE,
  show_column_names = TRUE,
  row_names_gp = grid::gpar(fontsize = 5.2, fontfamily = .font),
  column_names_gp = grid::gpar(fontsize = 5.2, fontfamily = .font),
  column_names_rot = 90,
  heatmap_legend_param = list(
    title_gp = grid::gpar(fontsize = 9, fontfamily = .font),
    labels_gp = grid::gpar(fontsize = 8, fontfamily = .font),
    legend_height = grid::unit(40, "mm")
  ),
  border = FALSE,
  rect_gp = grid::gpar(col = NA)
)

out <- file.path(fig_pdf, "Figure S6. Smoke toxicant correlation.pdf")
pipeline_pdf_device(out, width = 11.0, height = 10.2, family = "Times New Roman")
ComplexHeatmap::draw(ht, padding = grid::unit(c(2, 2, 2, 2), "mm"))
# grey NA note
grid::grid.text(
  "Grey cells = pairwise correlation not estimable (insufficient overlapping measurements).",
  x = 0.02, y = 0.01, just = c("left", "bottom"),
  gp = grid::gpar(fontsize = 7, fontfamily = .font, col = "grey30")
)
grDevices::dev.off()
message("wrote ", out)

writeLines(c(
  "# Figure S6. Smoke toxicant correlation",
  "",
  "## 图面说明",
  paste0(
    "63 项筛选毒物两两 Pearson 相关热图（非 Smoke 叠加连线；无图面 Smoke 字样）。",
    "配色与 Figure S2 一致：负相关红、正相关蓝；灰色 = 成对样本不足无法估计。",
    "色条标题 = Correlation coefficient。化学名已规范化。"
  ),
  "",
  "## 分析上下文",
  paste0("泛癌分析集；尿肌酐调整后筛选暴露；N 行用于相关 ≈ ", nrow(Xm), "；维数 ", ncol(R), "×", ncol(R), "。")
), file.path(fig_md, "Figure S6. Smoke toxicant correlation.md"))
message("DONE S6 heatmap-only")
