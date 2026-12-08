#!/usr/bin/env Rscript
# 在 curate 之后，按主检查点把 Fig1/2/3/S1/S2 的 image_information 写实。
`%||%` <- function(a, b) if (is.null(a)) b else a
study <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- study[file.exists(study)][1L]
ck <- file.path(study, "checkpoints/_shared/main")
rs_roots <- c(
  file.path(study, "by_unit/Hashimoto_Env_Feiler2026/Results_Summary"),
  file.path(study, "by_unit/Hashimoto_Env_Feiler2026/KEEP_n1000_toxin_heavy_0p60/Results_Summary")
)

ro <- readRDS(file.path(ck, "remove_outliers.rds"))$ctx
dat <- ro$data$imputed %||% ro$data$cleaned
n <- nrow(dat)
voc <- as.character(ro$results$select_vocs)
qg <- readRDS(file.path(ck, "qgcomp_boot_feiler_fig2.rds"))
psi <- as.numeric(qg$fit$psi)[1]
ci <- as.numeric(qg$fit$ci)
or <- exp(psi)
ba <- readRDS(file.path(ck, "bkmr_analysis.rds"))$ctx
hi <- as.data.frame(ba$results$risks_overall)
hi <- hi[which.max(hi$quantile), , drop = FALSE]
lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
hi95 <- as.numeric(hi$est) + 1.96 * as.numeric(hi$sd)
n_bk <- length(ba$results$bkmr_y)
voc_bk <- as.character(ba$results$bkmr_select_vocs %||% voc)

# Fig1 ORs from internal csv if present
fig1_csv <- file.path(rs_roots[[1]], "Tables/_internal_Fig1_log2_OR_per_doubling.csv")
fig1_lines <- character(0)
if (file.exists(fig1_csv)) {
  d1 <- utils::read.csv(fig1_csv, stringsAsFactors = FALSE)
  # tolerate common colnames
  nm <- names(d1)
  vcol <- nm[tolower(nm) %in% c("variable", "voc", "exposure", "term")][1]
  orcol <- nm[tolower(nm) %in% c("or", "estimate")][1]
  locol <- nm[grepl("lo|lower|lcl|ci_low", tolower(nm))][1]
  hicol <- nm[grepl("hi|upper|ucl|ci_high", tolower(nm))][1]
  pcol <- nm[tolower(nm) %in% c("p", "pval", "p_value", "pvalue")][1]
  if (!is.na(vcol) && !is.na(orcol)) {
    for (i in seq_len(nrow(d1))) {
      fig1_lines <- c(fig1_lines, sprintf(
        "- %s: OR=%.3f (%s-%s)%s",
        d1[[vcol]][i], as.numeric(d1[[orcol]][i]),
        if (!is.na(locol)) sprintf("%.3f", as.numeric(d1[[locol]][i])) else "?",
        if (!is.na(hicol)) sprintf("%.3f", as.numeric(d1[[hicol]][i])) else "?",
        if (!is.na(pcol)) sprintf(", P=%s", format(as.numeric(d1[[pcol]][i]), digits = 4)) else ""
      ))
    }
  }
}
if (!length(fig1_lines)) {
  fig1_lines <- paste0("- 入选 VOC：", paste(voc, collapse = ", "))
}

# S2 spearman
Z <- as.matrix(dat[, voc, drop = FALSE])
storage.mode(Z) <- "double"
cm <- stats::cor(Z, use = "pairwise.complete.obs", method = "spearman")
pair_lines <- character(0)
for (i in seq_len(nrow(cm))) {
  for (j in seq_len(i)) {
    pair_lines <- c(pair_lines, sprintf("- %s vs %s = %.2f", rownames(cm)[i], colnames(cm)[j], cm[i, j]))
  }
}

write_one <- function(path, title, face, ctx_lines) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(c(
    paste0("# ", title), "",
    "## 图面说明", face, "",
    "## 分析上下文",
    "- 暴露 / 结局：环境毒物（尿肌酐校正）→ Hashimoto",
    "- 样本：TEST_ONLY 对照子样（非发表）",
    ctx_lines,
    "- 数据库：NHANES 2011–2012；权重 new_Weight=WTSA2YR/C"
  ), path)
}

docs <- list(
  list(
    stem = "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto",
    face = paste0(
      "横轴为调查加权 logistic 的 **OR（95% CI）per doubling**（暴露取肌酐校正后 log2）；虚线 OR=1。\n",
      paste(fig1_lines, collapse = "\n")
    ),
    ctx = c(
      paste0("- 样本量：N=", format(n, big.mark = ",")),
      paste0("- 暴露：", paste(voc, collapse = ", "))
    )
  ),
  list(
    stem = "Figure 2. qgcomp mixture and Hashimoto",
    face = sprintf(
      "图上混合物效应：psi logOR=%.3f（95%% CI %.2f–%.2f）；OR=%.3f。",
      psi, ci[1], ci[2], or
    ),
    ctx = c(
      paste0("- 样本量：完整病例 n=", format(as.integer(qg$n), big.mark = ",")),
      paste0("- 暴露：", paste(voc, collapse = ", ")),
      "- Grouping：qgcomp q=10, B=1000"
    )
  ),
  list(
    stem = "Figure 3. BKMR overall mixture and Hashimoto",
    face = paste0(
      "BKMR OverallRiskSummaries：横轴 joint exposure quantile，纵轴 est（相对中位暴露）；",
      "点估计 ± 1.96·sd。\n",
      sprintf("参数：iter=10000，varsel=TRUE；n=%d；VOC=%s；协变量 lean Model2。\n",
              n_bk, paste(voc_bk, collapse = ", ")),
      sprintf("高分位 q=%.2f：est=%.3f（95%% CI %.3f–%.3f）。",
              hi$quantile, hi$est, lo95, hi95)
    ),
    ctx = c(
      paste0("- 样本量：n=", format(n_bk, big.mark = ",")),
      paste0("- 暴露：", paste(voc_bk, collapse = ", ")),
      sprintf("- 最高分位 lo95=%.3f", lo95)
    )
  ),
  list(
    stem = "Figure S1. Participant flowchart",
    face = paste0(
      "周期优先纳排；终末分析集 n=", format(n, big.mark = ","), "。"
    ),
    ctx = c(paste0("- 样本量：终末 n=", format(n, big.mark = ",")))
  ),
  list(
    stem = "Figure S2. Correlation among environmental toxicants",
    face = paste0(
      "变量：", paste(voc, collapse = ", "), "；n=", n, "。\n",
      paste(pair_lines, collapse = "\n")
    ),
    ctx = c(
      paste0("- 样本量：n=", format(n, big.mark = ",")),
      paste0("- 暴露：", paste(voc, collapse = ", ")),
      "- Grouping：Spearman correlation"
    )
  )
)

for (rs in rs_roots) {
  md_dir <- file.path(rs, "Figures/image_information")
  for (d in docs) {
    write_one(file.path(md_dir, paste0(d$stem, ".md")), d$stem, d$face, d$ctx)
  }
  message("refreshed image_information under ", rs)
}
cat(sprintf("n=%d n_qg=%s n_bkmr=%d psi=%.4f lo95=%.4f\n", n, as.character(qg$n), n_bk, psi, lo95))
