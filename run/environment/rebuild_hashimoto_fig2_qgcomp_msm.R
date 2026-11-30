#!/usr/bin/env Rscript
# Rebuild delivery Figure 2 to Feiler Fig.3 style:
#   qgcomp bootstrap MSM fit vs joint exposure quantile
#   (not the noboot weights butterfly — that moves to Figure S9)

suppressPackageStartupMessages({
  library(qgcomp)
  library(ggplot2)
})
source("/mnt/e/01block/01Block-new-Final/R/utils.R")
source("/mnt/e/01block/01Block-new-Final/R/pub_figure_export.R")
source("/mnt/e/01block/01Block-new-Final/Blocks/35_environment/qgcomp/01block_qgcomp_environment.R", local = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
ckpt <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
rs <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026/Results_Summary"
fig_dir <- file.path(rs, "Figures/pdf")
md_dir <- file.path(rs, "Figures/image_information")
tab_dir <- file.path(rs, "Tables")

# data + select_vocs from existing qgcomp / process / glm
qg0 <- readRDS(file.path(ckpt, "qgcomp_environment.rds"))
ctx0 <- qg0$ctx
old_fit <- ctx0$results$qgcomp_fit
expnms <- as.character(old_fit$expnms)
stopifnot(length(expnms) >= 2L)

# prefer process data (n=1757) then align complete cases like block
pr <- readRDS(file.path(ckpt, "process_environment_data.rds"))
dat <- pr$ctx$data$imputed
if (is.null(dat)) dat <- pr$ctx$data$cleaned
cfg <- ctx0$config
outcome <- as.character(cfg$data$outcome_column %||% "DN")[1L]
dat$.y <- as.integer(trimws(as.character(dat[[outcome]])) == "Hashimoto")

# Feiler adjust set
covars <- intersect(c("Age", "Gender", "Race", "PIR"), names(dat))
keep <- unique(c(".y", expnms, covars))
dd <- dat[, keep, drop = FALSE]
for (v in expnms) dd[[v]] <- as.numeric(dd[[v]])
dd <- dd[stats::complete.cases(dd), , drop = FALSE]
# positive exposures
ok <- Reduce(`&`, lapply(expnms, function(v) is.finite(dd[[v]]) & dd[[v]] > 0))
dd <- dd[ok, , drop = FALSE]
message("qgcomp n=", nrow(dd), " events=", sum(dd$.y), " vocs=", length(expnms),
        " covars=", paste(covars, collapse = "+"))

# Feiler: one-decile increase → q=10; keep seed stable
q <- 10L
B <- as.integer(Sys.getenv("HASHIMOTO_QGCOMP_B", "200"))
seed <- 2023L
set.seed(seed)
rhs <- paste(c(expnms, covars), collapse = " + ")
fml <- stats::as.formula(paste(".y ~", rhs))
message("fitting qgcomp.boot q=", q, " B=", B, " ...")
fit <- qgcomp::qgcomp.boot(
  f = fml,
  expnms = expnms,
  data = dd,
  family = stats::binomial(),
  q = q,
  B = B,
  seed = seed,
  parallel = FALSE
)
print(fit)

# MSM-style plot (Feiler Fig.3)
p <- plot(fit, suppressprint = TRUE)
p <- p +
  labs(
    title = "Quantile g-computation mixture and Hashimoto (DN)",
    subtitle = sprintf(
      "Adjusted for %s; q=%d deciles; B=%d bootstrap. psi logOR=%.3f (%.2f, %.2f), P=%.3f",
      paste(covars, collapse = ", "), q, B,
      as.numeric(fit$psi[1]), fit$ci[1], fit$ci[2], as.numeric(fit$pval[1])
    ),
    x = "Joint exposure quantile",
    y = "log-odds of Hashimoto (Y)"
  ) +
  theme_classic(base_family = ff) +
  theme(
    text = element_text(family = ff),
    plot.title = element_text(family = ff, face = "bold", size = 11),
    plot.subtitle = element_text(family = ff, size = 8),
    legend.position = "right"
  )

out2 <- file.path(fig_dir, "Figure 2. qgcomp mixture and Hashimoto.pdf")
# drop old weights fig2
pipeline_ggsave_pdf(out2, p, width = 7.2, height = 4.8, family = ff)
pub_figure_normalize_pdf(out2, max_edge_in = 11, stack_pages = TRUE)
message("wrote ", out2)

# Weights butterfly → supplementary S9 (was wrongly used as main Fig2)
wts <- tryCatch({
  # rebuild weights df from boot fit (pos/neg weights still present)
  .qgc39_extract_weights_df(fit)
}, error = function(e) ctx0$results$qgcomp_weights_df)
if (is.data.frame(wts) && nrow(wts)) {
  p_w <- .qgc39_plot_weights(wts) +
    labs(title = "qgcomp mixture weights for Hashimoto (supplement)") +
    theme(text = element_text(family = ff), plot.title = element_text(family = ff, face = "bold"))
  out_s9 <- file.path(fig_dir, "Figure S9. qgcomp mixture weights.pdf")
  pipeline_ggsave_pdf(out_s9, p_w, width = 6.5, height = max(4, 0.35 * nrow(wts) + 1.5), family = ff)
  pub_figure_normalize_pdf(out_s9, max_edge_in = 11, stack_pages = TRUE)
  message("wrote ", out_s9)
}

# Update Table S5 with boot psi
or_row <- data.frame(
  Variable = "psi1 (mixture, per quantile)",
  OR = exp(as.numeric(fit$psi[1])),
  Lower_CI = exp(fit$ci[1]),
  Upper_CI = exp(fit$ci[2]),
  P = as.numeric(fit$pval[1]),
  stringsAsFactors = FALSE
)
# also keep weights sheet-ish in one table
openxlsx::write.xlsx(
  list(psi = or_row, weights = wts),
  file.path(tab_dir, "Table S5. qgcomp mixture associations with Hashimoto.xlsx"),
  overwrite = TRUE
)

# image_information
md2 <- c(
  "# Figure 2. qgcomp mixture and Hashimoto",
  "",
  "## 图面说明",
  "",
  "Quantile g-computation（bootstrap）MSM 拟合图，版式对齐 Feiler Environ Res 2026 Fig.3：横轴 Joint exposure quantile，纵轴结局模型线性预测（本课题为 Hashimoto 的 log-odds），含 MSM fit、model confidence band、pointwise 95% CI。",
  sprintf("单结局单面板（原文 A/B 对应两抗体；本课题仅 DN）。q=%d（十分位，对齐原文 one-decile）、B=%d、调整 %s。", q, B, paste(covars, collapse = ", ")),
  sprintf("图上混合物效应：psi logOR=%.3f（95%% CI %.2f–%.2f），P=%.3f；OR=%.3f。", as.numeric(fit$psi[1]), fit$ci[1], fit$ci[2], as.numeric(fit$pval[1]), exp(as.numeric(fit$psi[1]))),
  "",
  "## 分析上下文",
  "",
  "- 暴露：入选 VOC 混合物（肌酐校正）",
  "- 结局：Hashimoto（DN）",
  sprintf("- 样本量：完整病例 n=%s", format(nrow(dd), big.mark = ",")),
  "- Grouping：qgcomp joint exposure quantile",
  "- 数据库：NHANES",
  "- 拼图：单库单面板（对应原文 Fig.3 双结局之一）"
)
writeLines(md2, file.path(md_dir, "Figure 2. qgcomp mixture and Hashimoto.md"))

# save fit for reuse
saveRDS(list(fit = fit, n = nrow(dd), q = q, B = B, covars = covars, expnms = expnms, seed = seed),
        file.path(ckpt, "qgcomp_boot_feiler_fig2.rds"))
message("DONE")
