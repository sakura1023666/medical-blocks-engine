#!/usr/bin/env Rscript
# Rebuild delivery Figure 2 to Feiler Fig.3 style:
#   qgcomp bootstrap MSM fit vs joint exposure quantile
#   (not the noboot weights butterfly — that moves to Figure S9)

suppressPackageStartupMessages({
  library(qgcomp)
  library(ggplot2)
})
.root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(.root)) {
  .cand <- c(
    "E:/01block/01Block-new-Final",
    "/mnt/e/01block/01Block-new-Final"
  )
  for (.p in .cand) if (file.exists(file.path(.p, "R/utils.R"))) { .root <- .p; break }
}
if (!nzchar(.root)) stop("Cannot locate MEDICAL_BLOCKS_ROOT")
source(file.path(.root, "R/utils.R"))
source(file.path(.root, "R/pub_figure_export.R"))
source(file.path(.root, "R/hashimoto_env_covariates.R"))
source(file.path(.root, "Blocks/35_environment/qgcomp/01block_qgcomp_environment.R"), local = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
if (!nzchar(study %||% "")) stop("study root not found")
side_ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
side_rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
ckpt <- if (nzchar(side_ck)) side_ck else file.path(study, "checkpoints/_shared/main")
rs <- if (nzchar(side_rs)) side_rs else file.path(study, "by_unit/Hashimoto_Env_Feiler2026/Results_Summary")
fig_dir <- file.path(rs, "Figures/pdf")
md_dir <- file.path(rs, "Figures/image_information")
tab_dir <- file.path(rs, "Tables")

# Prefer glm / remove_outliers / qgcomp analysis frame (Feiler IQR 后可 <1000)
pick_pack <- NULL
for (nm in c(
  "glm_environment_quartile.rds", "qgcomp_environment.rds",
  "remove_outliers.rds", "process_environment_data.rds"
)) {
  p <- file.path(ckpt, nm)
  if (!file.exists(p)) next
  ctx <- readRDS(p)$ctx
  d <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.data.frame(d) && nrow(d) >= 100L) {
    pick_pack <- list(data = d, config = ctx$config, results = ctx$results, src = nm)
    break
  }
}
if (is.null(pick_pack)) stop("no analysis data for Fig2")
dat <- pick_pack$data
cfg <- pick_pack$config
message("Fig2 data from ", pick_pack$src, " n=", nrow(dat))
outcome <- as.character(cfg$data$outcome_column %||% "DN")[1L]
y_raw <- dat[[outcome]]
if (is.numeric(y_raw) || is.integer(y_raw)) {
  dat$.y <- as.integer(y_raw == 1L)
} else {
  dat$.y <- as.integer(trimws(as.character(y_raw)) %in% c("Hashimoto", "1"))
}

expnms <- NULL
gr <- pick_pack$results
for (k in c("select_vocs_final", "select_vocs_glm", "select_vocs", "select_vocs_clinical_gate")) {
  if (!is.null(gr[[k]]) && length(gr[[k]])) {
    expnms <- as.character(gr[[k]])
    break
  }
}
if (is.null(expnms) || length(expnms) < 2L) {
  glm_cp <- file.path(ckpt, "glm_environment_quartile.rds")
  if (file.exists(glm_cp)) {
    gr2 <- readRDS(glm_cp)$ctx$results
    for (k in c("select_vocs_final", "select_vocs_glm", "select_vocs")) {
      if (!is.null(gr2[[k]]) && length(gr2[[k]])) {
        expnms <- as.character(gr2[[k]])
        break
      }
    }
  }
}
if (is.null(expnms) || length(expnms) < 2L) {
  qg0 <- readRDS(file.path(ckpt, "qgcomp_environment.rds"))
  expnms <- as.character(qg0$ctx$results$qgcomp_fit$expnms)
}
expnms <- intersect(unique(expnms), names(dat))
# 不再 a-priori 剔除六个代谢物；混合物 = GLM/clinical_gate 通过集
message("qgcomp mixture VOCs: ", paste(expnms, collapse = ", "))
stopifnot(length(expnms) >= 2L)

covars <- intersect(
  c("Age", "Gender", "Antihypertensive_agents", "Lipid_lowering_agents"),
  names(dat)
)
message("Model2 covariates: ", paste(covars, collapse = ", "))

keep <- unique(c(".y", expnms, covars))
dd <- dat[, keep, drop = FALSE]
for (v in expnms) dd[[v]] <- as.numeric(dd[[v]])
dd <- dd[stats::complete.cases(dd), , drop = FALSE]
ok <- Reduce(`&`, lapply(expnms, function(v) is.finite(dd[[v]]) & dd[[v]] > 0))
dd <- dd[ok, , drop = FALSE]
message("qgcomp n=", nrow(dd), " events=", sum(dd$.y), " vocs=", length(expnms),
        " covars=", paste(covars, collapse = "+"))

# Feiler Methods：one-decile increase → q=10；bootstrap = 1000（原文 §2）
q <- 10L
B <- as.integer(Sys.getenv("HASHIMOTO_QGCOMP_B", "1000"))
if (!is.finite(B) || B < 200L) B <- 1000L
seed <- 2023L
set.seed(seed)
rhs <- paste(c(expnms, covars), collapse = " + ")
fml <- stats::as.formula(paste(".y ~", rhs))
message("fitting qgcomp.boot q=", q, " B=", B, " (Feiler default 1000) ...")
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
covars_lab <- vapply(covars, pipeline_display_label, character(1))
.psi_fig <- as.numeric(fit$psi)[1L]
.lo_fig <- as.numeric(fit$ci)[1L]
.hi_fig <- as.numeric(fit$ci)[2L]
.pv_fig <- NA_real_
if (!is.null(fit$pval)) {
  nm <- names(fit$pval)
  if (!is.null(nm) && "psi1" %in% nm) .pv_fig <- as.numeric(fit$pval[["psi1"]])
  else if (length(fit$pval) >= 2L) .pv_fig <- as.numeric(fit$pval)[2L]
}
if (!is.finite(.pv_fig)) {
  .se <- tryCatch(sqrt(as.numeric(as.matrix(fit$covmat.psi)[1, 1])), error = function(e) NA_real_)
  if (is.finite(.se) && .se > 0) .pv_fig <- 2 * stats::pnorm(-abs(.psi_fig / .se))
}
.p_lab_fig <- if (exists("pub_format_p", mode = "function")) {
  pub_format_p(.pv_fig)
} else if (is.finite(.pv_fig) && .pv_fig < 0.001) {
  "<0.001"
} else if (is.finite(.pv_fig)) {
  sprintf("%.3f", .pv_fig)
} else {
  "NA"
}
p <- plot(fit, suppressprint = TRUE)
# 包默认纵轴是 Odds(Y=1) + scale_y_log10()；勿改成 log-odds（会误导解读）
# 效应量/P 放 caption，避免长 subtitle 被裁成 P=0.000
p <- p +
  labs(
    title = "Quantile g-computation mixture and Hashimoto",
    subtitle = sprintf(
      "Adjusted for %s; q=%d deciles; B=%d bootstrap.",
      paste(covars_lab, collapse = ", "), q, B
    ),
    caption = sprintf(
      "psi logOR = %.3f (95%% CI %.2f, %.2f); P %s; OR = %.3f per decile increase.",
      .psi_fig, .lo_fig, .hi_fig, .p_lab_fig, exp(.psi_fig)
    ),
    x = "Joint exposure quantile",
    y = "Odds (Hashimoto)"
  ) +
  theme_classic(base_family = ff) +
  theme(
    text = element_text(family = ff),
    plot.title = element_text(family = ff, face = "bold", size = 11),
    plot.subtitle = element_text(family = ff, size = 8),
    plot.caption = element_text(family = ff, size = 8, hjust = 0),
    legend.position = "right"
  )

# 单结局：原文 Fig.3 → 本课题主文 Figure 2
out2 <- file.path(fig_dir, "Figure 2. qgcomp mixture and Hashimoto.pdf")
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

# Update Table S5 with boot psi（展示列禁下划线；P 必须取 psi1，勿用 Intercept）
.pv <- NA_real_
if (!is.null(fit$pval)) {
  nm <- names(fit$pval)
  if (!is.null(nm) && "psi1" %in% nm) .pv <- as.numeric(fit$pval[["psi1"]])
  else if (length(fit$pval) >= 2L) .pv <- as.numeric(fit$pval)[2L]
  else .pv <- as.numeric(fit$pval)[1L]
}
or_row <- data.frame(
  Variable = "psi1 (mixture, per quantile)",
  OR = sprintf("%.3f", exp(as.numeric(fit$psi[1]))),
  `Lower CI` = sprintf("%.3f", exp(fit$ci[1])),
  `Upper CI` = sprintf("%.3f", exp(fit$ci[2])),
  P = if (exists("pub_format_p")) pub_format_p(.pv) else format.pval(.pv, digits = 3, eps = 0.001),
  check.names = FALSE,
  stringsAsFactors = FALSE
)
if (is.data.frame(wts) && nrow(wts)) {
  names(wts) <- gsub("_", " ", names(wts), fixed = TRUE)
}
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
  "Quantile g-computation（bootstrap）MSM 拟合图：横轴 Joint exposure quantile，纵轴 Odds (Hashimoto)，含 MSM fit、model confidence band、pointwise 95% CI。",
  sprintf("单结局单面板。q=%d（十分位）、B=%d、调整 %s。", q, B, paste(covars_lab, collapse = ", ")),
  {
    .psi <- as.numeric(fit$psi)[1L]
    .lo <- as.numeric(fit$ci)[1L]
    .hi <- as.numeric(fit$ci)[2L]
    .pv <- NA_real_
    if (!is.null(fit$pval)) {
      nm <- names(fit$pval)
      if (!is.null(nm) && "psi1" %in% nm) .pv <- as.numeric(fit$pval[["psi1"]])
      else if (length(fit$pval) >= 2L) .pv <- as.numeric(fit$pval)[2L]
      else .pv <- as.numeric(fit$pval)[1L]
    }
    if (!is.finite(.pv) || (.pv < 1e-8 && abs(.psi) < 0.5)) {
      .se <- tryCatch(sqrt(as.numeric(as.matrix(fit$covmat.psi)[1, 1])), error = function(e) NA_real_)
      if (is.finite(.se) && .se > 0) .pv <- 2 * pnorm(-abs(.psi / .se))
    }
    .p_lab <- if (!is.finite(.pv)) "NA" else if (.pv < 0.001) "<0.001" else sprintf("%.3f", .pv)
    sprintf("图上混合物效应：psi logOR=%.3f（95%% CI %.2f–%.2f），P=%s；OR=%.3f。", .psi, .lo, .hi, .p_lab, exp(.psi))
  },
  "",
  "## 分析上下文",
  "",
  "- 暴露：入选 VOC 混合物（肌酐校正）",
  "- 结局：Hashimoto",
  sprintf("- 样本量：完整病例 n=%s", format(nrow(dd), big.mark = ",")),
  "- Grouping：qgcomp joint exposure quantile",
  "- 数据库：NHANES",
  "- 拼图：单库单面板（原文 Fig.3 → 本课题 Figure 2）"
)
writeLines(md2, file.path(md_dir, "Figure 2. qgcomp mixture and Hashimoto.md"))

# save fit for reuse
saveRDS(list(fit = fit, n = nrow(dd), q = q, B = B, covars = covars, expnms = expnms, seed = seed),
        file.path(ckpt, "qgcomp_boot_feiler_fig2.rds"))
message("DONE")
