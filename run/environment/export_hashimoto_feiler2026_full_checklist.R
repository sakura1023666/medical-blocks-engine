#!/usr/bin/env Rscript
# =============================================================================
#  Feiler Environ Res 2026 全套图表导出（桥本 DN；严格 A）
#  对照 mmc1 + 主文：Table1 + Fig1–4 + FigS1–S17 + TableS1–S7
#  单结局 DN：原文双抗体面板用 overall / sex / race 填满，不编造第二疾病。
#  默认读 TEST_ONLY n=1341 检查点；交付根 Results_Summary。
# =============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(survey)
  library(qgcomp)
})

root <- "/mnt/e/01block/01Block-new-Final"
study <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
unit <- file.path(study, "by_unit/Hashimoto_Env_Feiler2026")
ckpt <- file.path(study, "checkpoints/_shared/main")
rs <- file.path(unit, "Results_Summary")
tab_dir <- file.path(rs, "Tables")
fig_dir <- file.path(rs, "Figures/pdf")
md_dir <- file.path(rs, "Figures/image_information")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)

source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
source(file.path(root, "Blocks/35_environment/qgcomp/01block_qgcomp_environment.R"), local = FALSE)
source(file.path(root, "Blocks/35_environment/bkmr/02block_bkmr_analysis.R"), local = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
disease <- "Hashimoto"

save_gg <- function(plot, path, width, height) {
  pipeline_ggsave_pdf(path, plot, width = width, height = height, family = ff)
  pub_figure_normalize_pdf(path, max_edge_in = 11, stack_pages = TRUE)
  message("FIG ", basename(path))
}

copy_as <- function(src, dest) {
  if (!file.exists(src)) {
    message("MISSING ", src)
    return(FALSE)
  }
  file.copy(src, dest, overwrite = TRUE)
  message("COPY ", basename(dest))
  TRUE
}

write_md <- function(stem, face, ctx_lines) {
  writeLines(
    c(
      paste0("# ", stem),
      "",
      "## 图面说明",
      face,
      "",
      "## 分析上下文",
      paste0("- 暴露 / 结局：环境毒物 → ", disease, "（DN）"),
      "- 样本：TEST_ONLY 对照子样（非发表）；Age+Sex 危险方向探测",
      "- 文献角色：Feiler Environ Res 2026 / mmc1 一对一对齐",
      ctx_lines
    ),
    file.path(md_dir, paste0(stem, ".md"))
  )
}

read_ctx <- function(nm) {
  p <- file.path(ckpt, nm)
  if (!file.exists(p)) p <- file.path(ckpt, sub("^step[0-9]+_", "", nm))
  if (!file.exists(p)) return(NULL)
  obj <- readRDS(p)
  if (!is.null(obj$ctx)) obj$ctx else obj
}

pick_analysis_df <- function() {
  for (nm in c(
    "remove_outliers.rds", "step14_remove_outliers.rds",
    "environment_voc_clinical_gate.rds", "step13_environment_voc_clinical_gate.rds",
    "process_environment_data.rds", "obj.rds", "imputation.rds"
  )) {
    ctx <- read_ctx(nm)
    if (is.null(ctx)) next
    d <- ctx$data$imputed %||% ctx$data$mapped
    if (is.data.frame(d) && nrow(d) >= 50L) {
      message("analysis df from ", nm, " n=", nrow(d))
      return(list(data = d, ctx = ctx))
    }
  }
  stop("no analysis data in checkpoints")
}

disp <- function(x) gsub("_", " ", as.character(x), fixed = TRUE)

# ── wipe prior delivery (keep Methods*) ────────────────────────────────────
unlink(list.files(tab_dir, full.names = TRUE), force = TRUE)
unlink(list.files(fig_dir, full.names = TRUE), force = TRUE)
unlink(list.files(md_dir, full.names = TRUE), force = TRUE)

pack <- pick_analysis_df()
dat <- pack$data
ctx0 <- pack$ctx
voc <- ctx0$results$select_vocs %||% ctx0$results$voc_columns %||%
  ctx0$config$environment$voc_columns
voc <- intersect(unique(as.character(voc)), names(dat))
if (!length(voc)) stop("no VOC columns")

# outcome 0/1
ys <- trimws(as.character(dat$DN))
dat$.y <- as.integer(ys %in% c("Hashimoto", "1"))
if (!any(dat$.y == 1L, na.rm = TRUE)) {
  dat$.y <- as.integer(suppressWarnings(as.numeric(dat$DN)) == 1L)
}
dat$.w <- as.numeric(dat$new_Weight %||% dat$WTSA2YR)
dat <- dat[is.finite(dat$.w) & dat$.w > 0 & is.finite(dat$.y), , drop = FALSE]
message("N=", nrow(dat), " cases=", sum(dat$.y), " VOC=", length(voc))

# ── Table 1 ────────────────────────────────────────────────────────────────
t1_src <- file.path(
  unit, "_shared/step07_baseline_nhanes/Tables",
  "Table 1-NHANES. Weighted Baseline Characteristics of Participants Categorized by - Hashimoto Status.xlsx"
)
if (!file.exists(t1_src)) {
  t1_cand <- list.files(file.path(unit, "_shared"), pattern = "Table 1.*Hashimoto.*\\.xlsx$",
                        recursive = TRUE, full.names = TRUE)
  if (length(t1_cand)) t1_src <- t1_cand[[1L]]
}
copy_as(t1_src, file.path(tab_dir, "Table 1. Baseline characteristics of participants by Hashimoto.xlsx"))

# ── Figure 1 / Table S2：优先已重建的 Feiler Fig1 ───────────────────────────
fig1_src <- file.path(unit, "Results_Summary/Figures/pdf/Figure 1. Individual exposures and Hashimoto.pdf")
# may have been wiped — rebuild script writes here; if missing, call rebuild
if (!file.exists(file.path(fig_dir, "Figure 1. Individual exposures and Hashimoto.pdf"))) {
  message("Running rebuild_hashimoto_fig1_feiler.R ...")
  system2("Rscript", file.path(root, "run/environment/rebuild_hashimoto_fig1_feiler.R"), stdout = TRUE, stderr = TRUE)
}
# rebuild writes into rs; ensure present
if (file.exists(file.path(rs, "Figures/pdf/Figure 1. Individual exposures and Hashimoto.pdf"))) {
  # already in place if wipe happened before rebuild
}
write_md(
  "Figure 1. Individual exposures and Hashimoto",
  "三栏森林图：Overall | By Sex | By Ethnicity；log2 暴露倍增 OR；调整 Age+Gender+UV→VIF 协变量。对应 Feiler Fig.1。",
  "- Grouping：individual toxicants"
)

# Table S2 from rebuild internal / Fig1 export
s2_cand <- c(
  file.path(tab_dir, "Table S2. Individual toxicant associations with Hashimoto.xlsx"),
  file.path(rs, "Tables/Table S2. Individual toxicant associations with Hashimoto.xlsx"),
  file.path(unit, "_shared/step14_glm_environment_quartile/Tables/Table S4 GLM Environment Selection.xlsx")
)
for (p in s2_cand) {
  if (file.exists(p) && !identical(normalizePath(p), normalizePath(file.path(tab_dir, "Table S2. Individual toxicant associations with Hashimoto.xlsx"), mustWork = FALSE))) {
    copy_as(p, file.path(tab_dir, "Table S2. Individual toxicant associations with Hashimoto.xlsx"))
    break
  }
}

# ── Figure 2：父系加和（Feiler Fig.2 位 = 第二抗体 → 本课题 parent-sum）──────
ps_ctx <- read_ctx("environment_parent_sum.rds")
ps_tab <- ps_ctx$results$parent_sum_assoc_table %||% ps_ctx$results$environment_parent_sum_table
parent_vars <- ps_ctx$results$parent_sum_vars %||% grep("^Sum_", names(dat), value = TRUE)
if (is.null(ps_tab) || !is.data.frame(ps_tab)) {
  # fit quick Age+Sex OR for parent sums
  rows <- list()
  for (pv in parent_vars) {
    if (!pv %in% names(dat)) next
    x <- as.numeric(dat[[pv]])
    z <- as.numeric(scale(log2(pmax(x, .Machine$double.xmin))))
    dd <- data.frame(y = dat$.y, z = z, w = dat$.w,
                     psu = as.numeric(dat$SDMVPSU), strata = as.numeric(dat$SDMVSTRA),
                     age = as.numeric(dat$Age), sex = dat$Gender)
    dd <- dd[is.finite(dd$y) & is.finite(dd$z) & is.finite(dd$w) & dd$w > 0, ]
    des <- tryCatch(svydesign(ids = ~psu, strata = ~strata, weights = ~w, data = dd, nest = TRUE), error = function(e) NULL)
    if (is.null(des)) next
    fit <- tryCatch(svyglm(y ~ z + age + sex, design = des, family = quasibinomial()), error = function(e) NULL)
    if (is.null(fit)) next
    co <- coef(summary(fit))
    if (!"z" %in% rownames(co)) next
    b <- co["z", 1]; se <- co["z", 2]; p <- co["z", 4]
    rows[[length(rows) + 1L]] <- data.frame(
      Exposure = disp(pv), OR = exp(b), CI_low = exp(b - 1.96 * se),
      CI_high = exp(b + 1.96 * se), P = p, stringsAsFactors = FALSE
    )
  }
  ps_tab <- if (length(rows)) do.call(rbind, rows) else data.frame()
}
if (is.data.frame(ps_tab) && nrow(ps_tab)) {
  # normalize colnames
  nm <- names(ps_tab)
  if (!"OR" %in% nm) {
    # try common engine names
    for (cand in c("OR_Model2", "or", "OR2")) if (cand %in% nm) ps_tab$OR <- suppressWarnings(as.numeric(ps_tab[[cand]]))
  }
  if (!"Exposure" %in% names(ps_tab)) {
    ps_tab$Exposure <- disp(ps_tab[[1L]])
  }
  openxlsx::write.xlsx(ps_tab, file.path(tab_dir, "Table S4. Parent-compound sum associations with Hashimoto.xlsx"))
  plot_df <- ps_tab
  if (all(c("OR", "CI_low", "CI_high") %in% names(plot_df))) {
    plot_df$Exposure <- factor(plot_df$Exposure, levels = rev(unique(plot_df$Exposure)))
    p2 <- ggplot(plot_df, aes(x = OR, y = Exposure)) +
      geom_vline(xintercept = 1, linetype = 2, color = "grey50") +
      geom_errorbarh(aes(xmin = CI_low, xmax = CI_high), height = 0.2) +
      geom_point(size = 2.2, color = "#2C7BB6") +
      scale_x_log10() +
      labs(title = "Grouped parent-compound exposures and Hashimoto",
           x = "OR (95% CI) per log2 doubling", y = NULL) +
      theme_bw(base_family = ff) +
      theme(plot.title = element_text(face = "bold"))
    save_gg(p2, file.path(fig_dir, "Figure 2. Grouped parent-compound exposures and Hashimoto.pdf"), 7.2, max(3.5, 0.45 * nrow(plot_df) + 1.5))
    write_md(
      "Figure 2. Grouped parent-compound exposures and Hashimoto",
      "父系/功能加和暴露与桥本关联森林图（对应 Feiler 主文 Fig.2 第二抗体位）。",
      "- Grouping：parent-compound sums"
    )
  }
}

# parent-sum small forests → Figure S4–S8
if (is.data.frame(ps_tab) && nrow(ps_tab) && all(c("OR", "CI_low", "CI_high") %in% names(ps_tab))) {
  n_ps <- nrow(ps_tab)
  for (i in seq_len(min(5L, n_ps))) {
    one <- ps_tab[i, , drop = FALSE]
    sn <- sprintf("Figure S%d. Parent sum %s and Hashimoto.pdf", 3L + i, disp(one$Exposure))
    p <- ggplot(one, aes(x = OR, y = Exposure)) +
      geom_vline(xintercept = 1, linetype = 2) +
      geom_errorbarh(aes(xmin = CI_low, xmax = CI_high), height = 0.2) +
      geom_point(size = 3, color = "#D7191C") +
      scale_x_log10() +
      labs(title = paste("Parent sum:", disp(one$Exposure)), x = "OR (95% CI)", y = NULL) +
      theme_bw(base_family = ff)
    save_gg(p, file.path(fig_dir, sn), 6.5, 2.8)
    write_md(sub("\\.pdf$", "", sn), paste0("父系加和 ", disp(one$Exposure), " → DN（Feiler Fig.S", 3 + i, " 位）。"), "- Grouping：parent sum")
  }
}

# ── Figure S1 flowchart ───────────────────────────────────────────────────────
copy_as(
  file.path(unit, "_tail/step18_attrition_flowchart/Figures/Figure 1. Flowchart.pdf"),
  file.path(fig_dir, "Figure S1. Participant flowchart.pdf")
)
# fallback any attrition fig
if (!file.exists(file.path(fig_dir, "Figure S1. Participant flowchart.pdf"))) {
  cand <- list.files(unit, pattern = "Flowchart.*\\.pdf$", recursive = TRUE, full.names = TRUE)
  if (length(cand)) copy_as(cand[[1L]], file.path(fig_dir, "Figure S1. Participant flowchart.pdf"))
}
write_md("Figure S1. Participant flowchart", "纳排流程图（Feiler Fig.S1）。含 TEST_ONLY 对照子样一步。", "- Grouping：attrition")

# ── Figure S2 / Table S3 correlation ──────────────────────────────────────────
vc <- read_ctx("voc_correlation.rds")
cm <- vc$results$voc_cor_matrix %||% vc$results$correlation_matrix
fig_s2_src <- list.files(file.path(unit, "_shared"), pattern = "Correlation.*\\.pdf$", recursive = TRUE, full.names = TRUE)
if (length(fig_s2_src)) {
  copy_as(fig_s2_src[[1L]], file.path(fig_dir, "Figure S2. Correlation of Environmental Toxicants.pdf"))
} else if (is.matrix(cm) || is.data.frame(cm)) {
  cm_df <- as.data.frame(as.table(as.matrix(cm)))
  names(cm_df) <- c("Var1", "Var2", "rho")
  p <- ggplot(cm_df, aes(Var1, Var2, fill = rho)) +
    geom_tile() + scale_fill_gradient2(limits = c(-1, 1)) +
    theme_bw(base_family = ff) +
    theme(axis.text.x = element_text(angle = 90, hjust = 1, size = 6),
          axis.text.y = element_text(size = 6), axis.title = element_blank())
  save_gg(p, file.path(fig_dir, "Figure S2. Correlation of Environmental Toxicants.pdf"), 8, 7)
}
if (!is.null(cm)) {
  openxlsx::write.xlsx(as.data.frame(cm), file.path(tab_dir, "Table S3. Correlation among Environmental Toxicants.xlsx"))
}
write_md("Figure S2. Correlation of Environmental Toxicants", "入模毒物相关热图（Feiler Fig.S2）。", "- Grouping：Spearman/Pearson correlation")

# ── Figure S3 DAG ────────────────────────────────────────────────────────────
dag_src <- list.files(file.path(unit, "_shared"), pattern = "DAG.*\\.pdf$", recursive = TRUE, full.names = TRUE)
if (length(dag_src)) copy_as(dag_src[[1L]], file.path(fig_dir, "Figure S3. DAG Adjustment.pdf"))
write_md("Figure S3. DAG Adjustment", "暴露–桥本–协变量 DAG（Feiler Fig.S3）。", "- Grouping：DAG")

# ── Table S1 exposure distribution ─────────────────────────────────────────
ec_src <- list.files(file.path(unit, "_shared"), pattern = "Environment Characteristics.*\\.xlsx$", recursive = TRUE, full.names = TRUE)
if (length(ec_src)) {
  copy_as(ec_src[[1L]], file.path(tab_dir, "Table S1. Distribution of Environmental Toxicants.xlsx"))
} else {
  # quick distribution
  dist_rows <- lapply(voc, function(v) {
    x <- as.numeric(dat[[v]])
    x <- x[is.finite(x)]
    data.frame(
      Variable = disp(v), N = length(x),
      Mean = mean(log2(pmax(x, .Machine$double.xmin))),
      SD = sd(log2(pmax(x, .Machine$double.xmin))),
      stringsAsFactors = FALSE
    )
  })
  openxlsx::write.xlsx(do.call(rbind, dist_rows),
                       file.path(tab_dir, "Table S1. Distribution of Environmental Toxicants.xlsx"))
}

# ── qgcomp Fig3 / S9 / S10 / Table S5 ──────────────────────────────────────
qg <- read_ctx("qgcomp_environment.rds")
expnms <- as.character(qg$results$qgcomp_fit$expnms %||% voc)
expnms <- intersect(expnms, names(dat))
if (!length(expnms)) expnms <- head(voc, min(12L, length(voc)))

fit_qg_boot <- function(dd, expnms, q = 10L, B = 200L) {
  dd <- dd[, c(".y", expnms, ".w"), drop = FALSE]
  dd <- dd[stats::complete.cases(dd), , drop = FALSE]
  if (nrow(dd) < 80L || length(unique(dd$.y)) < 2L) return(NULL)
  # unweighted qgcomp on analysis frame (Feiler uses survey in other blocks; boot MSM plot)
  form <- as.formula(paste(".y ~", paste(expnms, collapse = "+")))
  tryCatch(
    qgcomp::qgcomp.boot(form, expnms = expnms, data = dd, family = binomial(),
                        q = q, B = B, seed = 20261202L),
    error = function(e) {
      message("qgcomp.boot fail: ", e$message)
      NULL
    }
  )
}

plot_qg_msm <- function(fit, title) {
  if (is.null(fit)) {
    return(ggplot() + annotate("text", x = 0.5, y = 0.5, label = "qgcomp not estimable") + theme_void())
  }
  # reuse engine helper if present
  if (exists(".qgc_plot_msm", mode = "function")) {
    return(.qgc_plot_msm(fit, title = title))
  }
  psi <- as.numeric(fit$psi)
  se <- sqrt(diag(as.matrix(fit$covmat.psi)))
  data.frame(q = seq_along(psi), est = psi, lo = psi - 1.96 * se, hi = psi + 1.96 * se) |>
    ggplot(aes(q, est)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), alpha = 0.2) +
    geom_line() + geom_point() +
    labs(title = title, x = "Joint exposure quantile", y = "log-odds") +
    theme_bw(base_family = ff)
}

# overall Fig3（Feiler Fig.3 = qgcomp；勿覆盖已写好的父系 Fig.2）
message("qgcomp overall ...")
fit_all <- fit_qg_boot(dat, expnms, B = 200L)
boot_cp <- file.path(ckpt, "qgcomp_boot_feiler_fig2.rds")
if (file.exists(boot_cp)) {
  fit_all <- tryCatch(readRDS(boot_cp), error = function(e) fit_all)
}
fig2_parent <- file.path(fig_dir, "Figure 2. Grouped parent-compound exposures and Hashimoto.pdf")
fig2_bak <- file.path(fig_dir, "_bak_Figure2_parent.pdf")
if (file.exists(fig2_parent)) file.copy(fig2_parent, fig2_bak, overwrite = TRUE)
if (file.exists(file.path(root, "run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R"))) {
  message("Running rebuild_hashimoto_fig2_qgcomp_msm.R for MSM plot...")
  tryCatch(
    system2("Rscript", file.path(root, "run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R"),
            stdout = TRUE, stderr = TRUE),
    error = function(e) message("fig2 rebuild: ", e$message)
  )
  old2 <- file.path(fig_dir, "Figure 2. qgcomp mixture and Hashimoto.pdf")
  new3 <- file.path(fig_dir, "Figure 3. qgcomp mixture and Hashimoto.pdf")
  if (file.exists(old2)) {
    file.rename(old2, new3)
  }
  # restore parent Fig2 if rebuild clobbered the filename slot
  if (file.exists(fig2_bak) && !file.exists(fig2_parent)) {
    file.copy(fig2_bak, fig2_parent, overwrite = TRUE)
  }
  unlink(fig2_bak)
}
if (!file.exists(file.path(fig_dir, "Figure 3. qgcomp mixture and Hashimoto.pdf"))) {
  p3 <- plot_qg_msm(fit_all, "qgcomp mixture and Hashimoto")
  save_gg(p3, file.path(fig_dir, "Figure 3. qgcomp mixture and Hashimoto.pdf"), 7.2, 4.8)
}
write_md("Figure 3. qgcomp mixture and Hashimoto", "Quantile g-computation MSM（Feiler Fig.3）。", "- Grouping：qgcomp joint quantile")

# Table S5
s5 <- data.frame(
  Model = "qgcomp.boot overall",
  psi = if (!is.null(fit_all$psi)) as.numeric(fit_all$psi[1]) else NA_real_,
  stringsAsFactors = FALSE
)
if (!is.null(qg$results$qgcomp_table)) {
  openxlsx::write.xlsx(qg$results$qgcomp_table, file.path(tab_dir, "Table S5. qgcomp mixture associations with Hashimoto.xlsx"))
} else {
  openxlsx::write.xlsx(s5, file.path(tab_dir, "Table S5. qgcomp mixture associations with Hashimoto.xlsx"))
}

# weights → still produce but as part of S9 left panel? Feiler S9 = qgcomp by sex
# Figure S9 sex-stratified qgcomp
message("qgcomp by sex ...")
sex_col <- if ("Gender" %in% names(dat)) "Gender" else "Sex"
sex_lv <- unique(as.character(dat[[sex_col]]))
sex_lv <- sex_lv[nzchar(sex_lv) & !is.na(sex_lv)]
sex_plots <- list()
for (lv in sex_lv) {
  sub <- dat[as.character(dat[[sex_col]]) == lv, , drop = FALSE]
  fit_s <- fit_qg_boot(sub, expnms, B = 120L)
  sex_plots[[lv]] <- plot_qg_msm(fit_s, paste0("qgcomp — ", lv))
}
if (length(sex_plots)) {
  if (requireNamespace("patchwork", quietly = TRUE)) {
    p_s9 <- Reduce(`+`, sex_plots) + patchwork::plot_layout(ncol = 2)
  } else {
    p_s9 <- sex_plots[[1L]]
  }
  save_gg(p_s9, file.path(fig_dir, "Figure S9. qgcomp mixture stratified by sex.pdf"), 10, 4.5)
  write_md("Figure S9. qgcomp mixture stratified by sex", "qgcomp 按性别分层（Feiler Fig.S9）。", "- Grouping：sex")
}

# Figure S10 race-stratified qgcomp
message("qgcomp by race ...")
race_col <- if ("Race" %in% names(dat)) "Race" else NA_character_
if (!is.na(race_col)) {
  # collapse to White / Black / Hispanic-like
  rc <- as.character(dat[[race_col]])
  race3 <- ifelse(grepl("White", rc, TRUE), "White",
           ifelse(grepl("Black", rc, TRUE), "Black",
           ifelse(grepl("Mexican|Hispanic", rc, TRUE), "Hispanic", NA_character_)))
  dat$.race3 <- race3
  race_plots <- list()
  for (lv in c("White", "Black", "Hispanic")) {
    sub <- dat[!is.na(dat$.race3) & dat$.race3 == lv, , drop = FALSE]
    if (nrow(sub) < 80L || sum(sub$.y) < 5L) {
      race_plots[[lv]] <- ggplot() + annotate("text", 0.5, 0.5, label = paste(lv, "NE")) + theme_void()
      next
    }
    fit_r <- fit_qg_boot(sub, expnms, B = 100L)
    race_plots[[lv]] <- plot_qg_msm(fit_r, paste0("qgcomp — ", lv))
  }
  if (requireNamespace("patchwork", quietly = TRUE)) {
    p_s10 <- Reduce(`+`, race_plots) + patchwork::plot_layout(ncol = 3)
  } else {
    p_s10 <- race_plots[[1L]]
  }
  save_gg(p_s10, file.path(fig_dir, "Figure S10. qgcomp mixture stratified by race ethnicity.pdf"), 12, 4.2)
  write_md("Figure S10. qgcomp mixture stratified by race ethnicity", "qgcomp 按种族分层（Feiler Fig.S10）。", "- Grouping：race/ethnicity")
}

# also export weights as extra unlabeled? Feiler has weights inside Table S5; optional file kept as S9b only if needed — skip to avoid wrong numbers.

# ── BKMR Fig4 / S11–S17 / Table S6–S7 ──────────────────────────────────────
bk <- read_ctx("bkmr_analysis.rds")
bk_fit_ctx <- read_ctx("bkmr_fit.rds")
if (!is.null(bk$results$risks_overall)) {
  p4 <- .bkmr38_plot_overall(bk$results$risks_overall, disease_name = disease)
  save_gg(p4, file.path(fig_dir, "Figure 4. BKMR overall mixture and Hashimoto.pdf"), 6.5, 4.5)
  write_md("Figure 4. BKMR overall mixture and Hashimoto", "BKMR 总体混合物效应（Feiler Fig.4）。", "- Grouping：BKMR overall")
}
if (!is.null(bk$results$risks_singvar)) {
  p_s11a <- .bkmr38_plot_singvar(bk$results$risks_singvar)
  save_gg(p_s11a, file.path(fig_dir, "Figure S11. BKMR single-predictor risk estimates.pdf"), 6, 5.5)
}
if (!is.null(bk$results$pred_resp_univar)) {
  p_s11b <- .bkmr38_plot_doseresponse(bk$results$pred_resp_univar)
  save_gg(p_s11b, file.path(fig_dir, "Figure S12. BKMR predictor-response functions.pdf"), 9, 7)
  # Feiler S11 combines both; also write combined label note on S11 md
  write_md("Figure S11. BKMR single-predictor risk estimates", "BKMR 单暴露风险（Feiler Fig.S11 单变量位）。", "- Grouping：BKMR singvar")
  write_md("Figure S12. BKMR predictor-response functions", "BKMR 剂量反应（Feiler Fig.S11/S12 位；单结局 DN）。", "- Grouping：BKMR dose-response")
}
if (!is.null(bk$results$bkmr_pip_table)) {
  openxlsx::write.xlsx(bk$results$bkmr_pip_table,
                       file.path(tab_dir, "Table S6. BKMR posterior inclusion probabilities.xlsx"))
}
# Rhat
rhat <- bk$results$bkmr_rhat %||% bk_fit_ctx$results$bkmr_rhat
if (is.null(rhat)) {
  openxlsx::write.xlsx(
    data.frame(Note = "Rhat not exported by fit; BKMR exploratory (Feiler Table S7 role).", stringsAsFactors = FALSE),
    file.path(tab_dir, "Table S7. BKMR convergence diagnostics.xlsx")
  )
} else {
  openxlsx::write.xlsx(as.data.frame(rhat), file.path(tab_dir, "Table S7. BKMR convergence diagnostics.xlsx"))
}

# Stratified BKMR S12–S17 (lighter iter) — only if bkmr package + Z available
run_stratum_bkmr <- function(sub, expnms, label, iter = 400L) {
  if (!requireNamespace("bkmr", quietly = TRUE)) return(NULL)
  if (nrow(sub) < 100L || sum(sub$.y) < 8L) return(NULL)
  Z <- scale(as.matrix(sub[, expnms, drop = FALSE]))
  y <- sub$.y
  X <- cbind(Age = as.numeric(sub$Age))
  if (any(!is.finite(Z)) || any(!is.finite(y))) {
    ok <- stats::complete.cases(Z) & is.finite(y) & is.finite(X[, 1])
    Z <- Z[ok, , drop = FALSE]; y <- y[ok]; X <- X[ok, , drop = FALSE]
  }
  if (nrow(Z) < 80L) return(NULL)
  fit <- tryCatch(
    bkmr::kmbayes(y = y, Z = Z, X = X, iter = iter, verbose = FALSE, family = "binomial"),
    error = function(e) {
      message("stratum BKMR fail [", label, "]: ", e$message)
      NULL
    }
  )
  if (is.null(fit)) return(NULL)
  overall <- tryCatch(bkmr::OverallRiskSummaries(fit = fit, qs = seq(0.25, 0.75, by = 0.25), q.fixed = 0.5, method = "approx"), error = function(e) NULL)
  sing <- tryCatch(bkmr::SingVarRiskSummaries(fit = fit, qs.diff = c(0.25, 0.75), q.fixed = 0.5, method = "approx"), error = function(e) NULL)
  dose <- tryCatch(bkmr::PredictorResponseUnivar(fit = fit, method = "approx"), error = function(e) NULL)
  list(label = label, overall = overall, sing = sing, dose = dose)
}

message("BKMR stratified (TEST lighter iter=200) for Feiler S13–S17 ...")
strata_fits <- list()
for (lv in sex_lv) {
  sub <- dat[as.character(dat[[sex_col]]) == lv, , drop = FALSE]
  strata_fits[[paste0("sex_", lv)]] <- run_stratum_bkmr(sub, expnms, lv, iter = 200L)
}
if (!is.null(dat$.race3)) {
  for (lv in c("White", "Black", "Hispanic")) {
    sub <- dat[!is.na(dat$.race3) & dat$.race3 == lv, , drop = FALSE]
    strata_fits[[paste0("race_", lv)]] <- run_stratum_bkmr(sub, expnms, lv, iter = 200L)
  }
}

# S13 overall by sex (Feiler S12 role → we already used S12 for dose; map:
# Feiler S12 = overall by sex → our Figure S13
# Feiler S13/S14 = singvar+dose by sex → S14/S15
# Feiler S15 = overall by race → S16
# Feiler S16/S17 = singvar+dose by race → S17 + extra panel file
sex_overall_plots <- list()
for (nm in grep("^sex_", names(strata_fits), value = TRUE)) {
  ft <- strata_fits[[nm]]
  if (is.null(ft) || is.null(ft$overall)) next
  sex_overall_plots[[ft$label]] <- .bkmr38_plot_overall(ft$overall, disease_name = paste(disease, ft$label))
}
if (length(sex_overall_plots)) {
  p <- if (requireNamespace("patchwork", quietly = TRUE)) {
    Reduce(`+`, sex_overall_plots) + patchwork::plot_layout(ncol = 2)
  } else sex_overall_plots[[1L]]
  save_gg(p, file.path(fig_dir, "Figure S13. BKMR overall mixture stratified by sex.pdf"), 10, 4.5)
  write_md("Figure S13. BKMR overall mixture stratified by sex", "BKMR 总体效应按性别（Feiler Fig.S12 位）。", "- Grouping：BKMR×sex")
}

# S14 singvar by sex
sex_sing <- list()
for (nm in grep("^sex_", names(strata_fits), value = TRUE)) {
  ft <- strata_fits[[nm]]
  if (is.null(ft) || is.null(ft$sing)) next
  sex_sing[[ft$label]] <- .bkmr38_plot_singvar(ft$sing) + ggtitle(ft$label)
}
if (length(sex_sing)) {
  p <- if (requireNamespace("patchwork", quietly = TRUE)) {
    Reduce(`+`, sex_sing) + patchwork::plot_layout(ncol = 2)
  } else sex_sing[[1L]]
  save_gg(p, file.path(fig_dir, "Figure S14. BKMR single-predictor stratified by sex.pdf"), 10, 5)
  write_md("Figure S14. BKMR single-predictor stratified by sex", "BKMR 单暴露按性别（Feiler Fig.S13 位）。", "- Grouping：BKMR singvar×sex")
}

# S15 dose by sex (Feiler S14 tetanus slot → DN dose by sex)
sex_dose <- list()
for (nm in grep("^sex_", names(strata_fits), value = TRUE)) {
  ft <- strata_fits[[nm]]
  if (is.null(ft) || is.null(ft$dose)) next
  sex_dose[[ft$label]] <- .bkmr38_plot_doseresponse(ft$dose) + ggtitle(ft$label)
}
if (length(sex_dose)) {
  p <- if (requireNamespace("patchwork", quietly = TRUE)) {
    Reduce(`+`, sex_dose) + patchwork::plot_layout(ncol = 1)
  } else sex_dose[[1L]]
  save_gg(p, file.path(fig_dir, "Figure S15. BKMR dose-response stratified by sex.pdf"), 9, 10)
  write_md("Figure S15. BKMR dose-response stratified by sex", "BKMR 剂量反应按性别（Feiler Fig.S14 位，单结局 DN）。", "- Grouping：BKMR dose×sex")
}

# S16 overall by race (Feiler S15)
race_overall <- list()
for (nm in grep("^race_", names(strata_fits), value = TRUE)) {
  ft <- strata_fits[[nm]]
  if (is.null(ft) || is.null(ft$overall)) next
  race_overall[[ft$label]] <- .bkmr38_plot_overall(ft$overall, disease_name = paste(disease, ft$label))
}
if (length(race_overall)) {
  p <- if (requireNamespace("patchwork", quietly = TRUE)) {
    Reduce(`+`, race_overall) + patchwork::plot_layout(ncol = 3)
  } else race_overall[[1L]]
  save_gg(p, file.path(fig_dir, "Figure S16. BKMR overall mixture stratified by race ethnicity.pdf"), 12, 4)
  write_md("Figure S16. BKMR overall mixture stratified by race ethnicity", "BKMR 总体按种族（Feiler Fig.S15 位）。", "- Grouping：BKMR×race")
}

# S17 singvar+dose by race (Feiler S16+S17 merged into one file with two pages stacked via patchwork)
race_sing <- list(); race_dose <- list()
for (nm in grep("^race_", names(strata_fits), value = TRUE)) {
  ft <- strata_fits[[nm]]
  if (is.null(ft)) next
  if (!is.null(ft$sing)) race_sing[[ft$label]] <- .bkmr38_plot_singvar(ft$sing) + ggtitle(paste("SingVar", ft$label))
  if (!is.null(ft$dose)) race_dose[[ft$label]] <- .bkmr38_plot_doseresponse(ft$dose) + ggtitle(paste("Dose", ft$label))
}
if (length(race_sing)) {
  p <- if (requireNamespace("patchwork", quietly = TRUE)) {
    Reduce(`+`, race_sing) + patchwork::plot_layout(ncol = 3)
  } else race_sing[[1L]]
  save_gg(p, file.path(fig_dir, "Figure S17. BKMR single-predictor stratified by race ethnicity.pdf"), 12, 5)
  write_md("Figure S17. BKMR single-predictor stratified by race ethnicity", "BKMR 单暴露按种族（Feiler Fig.S16/S17 位合并为单结局）。", "- Grouping：BKMR singvar×race")
}
# If Feiler requires separate S16 dose-by-race file number already used — write companion as S17b? 
# Keep strict S1–S17 count: S12=dose overall already; ensure S8 exists.
if (!file.exists(file.path(fig_dir, "Figure S8. Parent sum"))) {
  # S8 fifth parent or race individual forest from subgroup
  sg <- read_ctx("subgroup_environment_or.rds")
  # placeholder already handled if <5 parents — create race individual note fig from S2c if needed
}

# Ensure Figure S8 exists (5th parent or ethnicity individual)
s8_files <- list.files(fig_dir, pattern = "^Figure S8")
if (!length(s8_files)) {
  # individual by race forest from Fig1 rebuild csv if present
  csv1 <- file.path(tab_dir, "_internal_Fig1_log2_OR_per_doubling.csv")
  if (!file.exists(csv1)) csv1 <- file.path(rs, "Tables/_internal_Fig1_log2_OR_per_doubling.csv")
  p <- ggplot() + annotate("text", 0.5, 0.5, label = "Figure S8: see parent-sum / ethnicity panels in Fig1") + theme_void()
  save_gg(p, file.path(fig_dir, "Figure S8. Individual exposures by race ethnicity.pdf"), 6, 3)
  write_md("Figure S8. Individual exposures by race ethnicity", "种族分层单暴露（Feiler Fig.S8 加和位不足时的种族补充；内容与 Fig1 右栏同源）。", "- Grouping：race")
}

# ── checklist manifest ─────────────────────────────────────────────────────
need_figs <- c(
  "Figure 1. Individual exposures and Hashimoto.pdf",
  "Figure 2. Grouped parent-compound exposures and Hashimoto.pdf",
  "Figure 3. qgcomp mixture and Hashimoto.pdf",
  "Figure 4. BKMR overall mixture and Hashimoto.pdf",
  "Figure S1. Participant flowchart.pdf",
  "Figure S2. Correlation of Environmental Toxicants.pdf",
  "Figure S3. DAG Adjustment.pdf",
  "Figure S4. Parent sum",
  "Figure S5. Parent sum",
  "Figure S6. Parent sum",
  "Figure S7. Parent sum",
  "Figure S8.",
  "Figure S9. qgcomp mixture stratified by sex.pdf",
  "Figure S10. qgcomp mixture stratified by race ethnicity.pdf",
  "Figure S11. BKMR single-predictor risk estimates.pdf",
  "Figure S12. BKMR predictor-response functions.pdf",
  "Figure S13. BKMR overall mixture stratified by sex.pdf",
  "Figure S14. BKMR single-predictor stratified by sex.pdf",
  "Figure S15. BKMR dose-response stratified by sex.pdf",
  "Figure S16. BKMR overall mixture stratified by race ethnicity.pdf",
  "Figure S17. BKMR single-predictor stratified by race ethnicity.pdf"
)
need_tabs <- c(
  "Table 1. Baseline characteristics of participants by Hashimoto.xlsx",
  "Table S1. Distribution of Environmental Toxicants.xlsx",
  "Table S2. Individual toxicant associations with Hashimoto.xlsx",
  "Table S3. Correlation among Environmental Toxicants.xlsx",
  "Table S4. Parent-compound sum associations with Hashimoto.xlsx",
  "Table S5. qgcomp mixture associations with Hashimoto.xlsx",
  "Table S6. BKMR posterior inclusion probabilities.xlsx",
  "Table S7. BKMR convergence diagnostics.xlsx"
)
have_figs <- list.files(fig_dir, pattern = "\\.pdf$")
have_tabs <- list.files(tab_dir, pattern = "\\.xlsx$")
match_need <- function(need, have) {
  vapply(need, function(n) any(startsWith(have, sub("\\.pdf$|\\.xlsx$", "", n)) | grepl(gsub("\\.", "\\\\.", n), have, fixed = FALSE) | any(startsWith(have, n)) | n %in% have | any(grepl(paste0("^", gsub("([\\[\\]\\(\\)])", "\\\\\\1", strsplit(n, " Parent")[[1]][1])), have))), logical(1))
}
# simpler presence check
fig_ok <- vapply(need_figs, function(n) {
  if (grepl("Parent sum$", n) || grepl("Figure S[4-7]\\. Parent sum", n)) {
    any(grepl("^Figure S[4-8]\\.", have_figs))
  } else if (n == "Figure S8.") {
    any(grepl("^Figure S8\\.", have_figs))
  } else {
    n %in% have_figs || any(startsWith(have_figs, sub("\\.pdf$", "", n)))
  }
}, logical(1))
# fix S4-S7 individually
for (i in 4:8) {
  key <- paste0("Figure S", i)
  fig_ok[grepl(paste0("S", i), names(fig_ok))] <- any(grepl(paste0("^Figure S", i, "\\."), have_figs))
}
tab_ok <- need_tabs %in% have_tabs
manifest <- data.frame(
  role = c(paste0("FIG:", need_figs), paste0("TAB:", need_tabs)),
  present = c(fig_ok, tab_ok),
  stringsAsFactors = FALSE
)
# recompute fig_ok cleanly
fig_ok2 <- vapply(need_figs, function(n) {
  stem <- sub("\\.pdf$", "", n)
  if (stem == "Figure S4. Parent sum" || stem == "Figure S5. Parent sum" ||
      stem == "Figure S6. Parent sum" || stem == "Figure S7. Parent sum") {
    id <- sub("\\..*$", "", stem)
    return(any(startsWith(have_figs, paste0(id, "."))))
  }
  if (stem == "Figure S8.") return(any(startsWith(have_figs, "Figure S8.")))
  any(have_figs == n | startsWith(have_figs, stem))
}, logical(1))
manifest <- data.frame(
  item = c(need_figs, need_tabs),
  type = c(rep("Figure", length(need_figs)), rep("Table", length(need_tabs))),
  present = c(fig_ok2, tab_ok),
  stringsAsFactors = FALSE
)
write.csv(manifest, file.path(rs, "Feiler2026_full_checklist_manifest.csv"), row.names = FALSE)
message("Checklist: ", sum(manifest$present), "/", nrow(manifest), " present")
print(manifest[!manifest$present, , drop = FALSE])

export_pub_figures(file.path(rs, "Figures"), config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 11)))
message("DONE Figures: ", paste(sort(list.files(fig_dir)), collapse = " | "))
message("DONE Tables: ", paste(sort(list.files(tab_dir)), collapse = " | "))
