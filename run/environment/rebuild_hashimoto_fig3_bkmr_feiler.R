#!/usr/bin/env Rscript
# Figure 3：Feiler Fig.4 风格 BKMR overall（theme_gray；轴 quantile / est；点+竖误差线）。
# 单结局 Hashimoto → 单面板（原文双抗体 A/B 在本课题无第二结局，不编造）。
# 人数与 VOC 一律来自当前 bkmr_analysis 检查点。

suppressPackageStartupMessages({
  library(ggplot2)
})

`%||%` <- function(a, b) if (is.null(a)) b else a

.root_cand <- c(
  Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""),
  "E:/01block/01Block-new-Final",
  "/mnt/e/01block/01Block-new-Final"
)
.root_cand <- unique(.root_cand[nzchar(.root_cand)])
root <- .root_cand[file.exists(file.path(.root_cand, "R/utils.R"))][1L]
if (!nzchar(root %||% "")) stop("Cannot locate MEDICAL_BLOCKS_ROOT")
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_figure_export.R"), local = FALSE)

.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
if (!nzchar(study %||% "")) stop("study root not found")
unit <- file.path(study, "by_unit/Hashimoto_Env_Feiler2026")
side_ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
side_rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
ckpt <- if (nzchar(side_ck)) side_ck else file.path(study, "checkpoints/_shared/main")
rs <- if (nzchar(side_rs)) side_rs else file.path(unit, "Results_Summary")
fig_dir <- file.path(rs, "Figures/pdf")
md_dir <- file.path(rs, "Figures/image_information")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)

obj <- readRDS(file.path(ckpt, "bkmr_analysis.rds"))
ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
ro <- ctx$results$risks_overall
if (is.null(ro)) stop("risks_overall missing in bkmr_analysis.rds")
df <- as.data.frame(ro)
df$lo <- as.numeric(df$est) - 1.96 * as.numeric(df$sd)
df$hi <- as.numeric(df$est) + 1.96 * as.numeric(df$sd)
n_bk <- length(ctx$results$bkmr_y %||% integer())
voc <- as.character(ctx$results$bkmr_select_vocs %||% ctx$results$select_vocs %||% character())
hi <- df[which.max(df$quantile), , drop = FALSE]
lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
hi95 <- as.numeric(hi$est) + 1.96 * as.numeric(hi$sd)

# Feiler Fig.4 默认 ggplot 观感：theme_gray + quantile/est + point/errorbar
p <- ggplot(df, aes(x = .data$quantile, y = .data$est)) +
  geom_hline(yintercept = 0, linetype = 2, colour = "grey40", linewidth = 0.4) +
  geom_errorbar(aes(ymin = .data$lo, ymax = .data$hi), width = 0.015, linewidth = 0.45) +
  geom_point(size = 2.2, shape = 16) +
  labs(x = "quantile", y = "est") +
  theme_gray(base_size = 12) +
  theme(
    panel.grid.minor = element_blank(),
    plot.title = element_blank(),
    plot.subtitle = element_blank()
  )

out_pdf <- file.path(fig_dir, "Figure 3. BKMR overall mixture and Hashimoto.pdf")
pipeline_ggsave_pdf(out_pdf, p, width = 5.2, height = 4.2)
pub_figure_normalize_pdf(out_pdf, max_edge_in = 11, stack_pages = TRUE)

md_lines <- c(
  "# Figure 3. BKMR overall mixture and Hashimoto",
  "",
  "## 图面说明",
  paste0(
    "BKMR OverallRiskSummaries（Feiler Fig.4 风格：theme_gray；横轴 quantile，纵轴 est；",
    "点估计 + 竖误差线 est±1.96·sd）。单结局故单面板（原文双抗体 A/B 不适用于本课题）。"
  ),
  sprintf(
    "参数：iter=10000，varsel=TRUE；n=%d；VOC=%s；协变量 lean Model2。",
    n_bk, paste(voc, collapse = ", ")
  ),
  sprintf(
    "高分位 q=%.2f：est=%.3f（95%% CI %.3f–%.3f）。",
    hi$quantile, hi$est, lo95, hi95
  ),
  "",
  "## 分析上下文",
  "- 暴露 / 结局：环境毒物（尿肌酐校正）→ Hashimoto",
  "- 样本：TEST_ONLY 对照子样（非发表）",
  paste0("- 样本量：n=", format(n_bk, big.mark = ",")),
  paste0("- 暴露：", paste(voc, collapse = ", ")),
  sprintf("- 最高分位 lo95=%.3f", lo95),
  "- 数据库：NHANES 2011–2012；权重 new_Weight=WTSA2YR/C"
)
writeLines(md_lines, file.path(md_dir, "Figure 3. BKMR overall mixture and Hashimoto.md"))

# 同步覆盖 unit _shared 旧 Fig，避免下次 curate 再抄回 n=676
shared_cands <- c(
  file.path(unit, "_shared/step17_bkmr_analysis/Figures/Figure_BKMR_Overall.pdf"),
  file.path(unit, "_shared/step16_bkmr_analysis/Figures/Figure_BKMR_Overall.pdf"),
  file.path(unit, "_shared/step15_bkmr_analysis/Figures/Figure_BKMR_Overall.pdf"),
  file.path(unit, "_shared/Figures/pdf/Figure_BKMR_Overall.pdf"),
  file.path(unit, "_shared/summary_results/Figures/pdf/Figure_BKMR_Overall.pdf")
)
for (sp in shared_cands) {
  if (file.exists(dirname(sp))) {
    dir.create(dirname(sp), recursive = TRUE, showWarnings = FALSE)
    file.copy(out_pdf, sp, overwrite = TRUE)
  }
}

message(sprintf(
  "wrote Fig3 Feiler-style n=%d voc=%s lo95=%.4f → %s",
  n_bk, paste(voc, collapse = ","), lo95, out_pdf
))
