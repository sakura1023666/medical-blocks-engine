#!/usr/bin/env Rscript
# Remirror Hashimoto Results_Summary to Feiler Environ Res 2026 roles
# (strict A: exposure → DN). See reports/fig_table_keymap_feiler2026_to_hashimoto_DN.md

suppressPackageStartupMessages({
  library(ggplot2)
  library(qgcomp)
})

root <- "/mnt/e/01block/01Block-new-Final"
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
source(file.path(root, "Blocks/35_environment/qgcomp/01block_qgcomp_environment.R"), local = FALSE)
source(file.path(root, "Blocks/35_environment/bkmr/02block_bkmr_analysis.R"), local = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
unit <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026"
ckpt <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
rs <- file.path(unit, "Results_Summary")
tab_dir <- file.path(rs, "Tables")
fig_dir <- file.path(rs, "Figures", "pdf")
md_dir <- file.path(rs, "Figures", "image_information")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)

# wipe previous mis-numbered delivery (keep Methods*)
old_tabs <- list.files(tab_dir, full.names = TRUE)
old_figs <- list.files(fig_dir, full.names = TRUE)
old_mds <- list.files(md_dir, full.names = TRUE)
unlink(c(old_tabs, old_figs, old_mds), force = TRUE)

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

disp <- function(x) gsub("_", " ", as.character(x), fixed = TRUE)

# ── load analysis objects ──────────────────────────────────────────────────
glm_cp <- readRDS(file.path(ckpt, "glm_environment_quartile.rds"))$ctx$results
qg_cp <- readRDS(file.path(ckpt, "qgcomp_environment.rds"))$ctx$results
bk_cp <- readRDS(file.path(ckpt, "bkmr_analysis.rds"))$ctx$results
ps_cp <- readRDS(file.path(ckpt, "environment_parent_sum.rds"))$ctx$results
vc_cp <- readRDS(file.path(ckpt, "voc_correlation.rds"))$ctx$results
sg_cp <- readRDS(file.path(ckpt, "subgroup_environment_or.rds"))$ctx$results

# parse continuous Model2 OR from glm_environment_table
parse_glm_continuous <- function(tb) {
  if (!is.data.frame(tb) || nrow(tb) < 3L) return(NULL)
  # row1 headers mixed; locate "XXX continuous" rows
  c1 <- as.character(tb[[1L]])
  out <- list()
  for (i in seq_along(c1)) {
    lab <- trimws(c1[[i]])
    if (!grepl("continuous$", lab, ignore.case = TRUE)) next
    expo <- sub("\\s*continuous\\s*$", "", lab, ignore.case = TRUE)
    or2 <- suppressWarnings(as.numeric(tb[[10L]][i]))
    ci2 <- as.character(tb[[11L]][i])
    p2 <- as.character(tb[[12L]][i])
    m <- regmatches(ci2, regexec("\\(?\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*\\)?", ci2))[[1]]
    lo <- if (length(m) >= 3) as.numeric(m[2]) else NA_real_
    hi <- if (length(m) >= 3) as.numeric(m[3]) else NA_real_
    pnum <- suppressWarnings(as.numeric(gsub("[^0-9.eE-]", "", gsub("P\\s*<\\s*0\\.001", "0.0005", p2, ignore.case = TRUE))))
    out[[length(out) + 1L]] <- data.frame(
      Exposure = expo, Stratum = "Overall", OR = or2, CI_low = lo, CI_high = hi,
      P = pnum, stringsAsFactors = FALSE
    )
  }
  if (!length(out)) return(NULL)
  do.call(rbind, out)
}

forest_df <- parse_glm_continuous(glm_cp$glm_environment_table)
# attach sex/race OR from subgroup tables if present
sg_tabs <- sg_cp$subgroup_or_tables %||% list()
# fallback: read xlsx via openxlsx if list empty
if (!length(sg_tabs)) {
  gpath <- file.path(unit, "_tail/step17_subgroup_environment_or/Tables/Table_S_Subgroup_Gender.xlsx")
  rpath <- file.path(unit, "_tail/step17_subgroup_environment_or/Tables/Table_S_Subgroup_Race.xlsx")
  if (requireNamespace("openxlsx", quietly = TRUE)) {
    if (file.exists(gpath)) sg_tabs$Gender <- tryCatch(openxlsx::read.xlsx(gpath), error = function(e) NULL)
    if (file.exists(rpath)) sg_tabs$Race <- tryCatch(openxlsx::read.xlsx(rpath), error = function(e) NULL)
  }
}

parse_subgroup_or_rows <- function(df, stratum_prefix) {
  if (is.null(df) || !is.data.frame(df) || nrow(df) < 2L) return(NULL)
  # Heuristic: first col exposure; look for OR/CI/P columns repeating per stratum
  nm <- names(df)
  expo <- as.character(df[[1L]])
  # find columns named OR or containing OR
  or_cols <- which(grepl("^OR$|\\.OR$|_OR$", nm, ignore.case = TRUE) | nm == "OR")
  if (!length(or_cols)) or_cols <- which(toupper(nm) == "OR")
  # openxlsx may give X3,X4...; use known layout: Environmental Toxicants, Hashimoto, No Hashimoto, OR, CI, P ...
  if (!length(or_cols)) {
    # try positional: every block of 6 cols starting at 4
    out <- list()
    # Gender table: Male block then Female block
    # cols: 1 expo, 2 case, 3 ctrl, 4 OR, 5 CI, 6 P, 7 case, 8 ctrl, 9 OR, 10 CI, 11 P
    if (ncol(df) >= 11) {
      for (blk in list(
        list(stratum = paste0(stratum_prefix, " 1"), or = 4L, ci = 5L, p = 6L),
        list(stratum = paste0(stratum_prefix, " 2"), or = 9L, ci = 10L, p = 11L)
      )) {
        for (i in seq_len(nrow(df))) {
          e <- trimws(expo[[i]])
          if (!nzchar(e) || grepl("Environmental|Toxicant|^$", e, ignore.case = TRUE)) next
          or <- suppressWarnings(as.numeric(df[[blk$or]][i]))
          ci <- as.character(df[[blk$ci]][i])
          m <- regmatches(ci, regexec("([0-9.eE+-]+)\\s*[-–,]\\s*([0-9.eE+-]+)", ci))[[1]]
          lo <- if (length(m) >= 3) as.numeric(m[2]) else NA_real_
          hi <- if (length(m) >= 3) as.numeric(m[3]) else NA_real_
          p <- suppressWarnings(as.numeric(df[[blk$p]][i]))
          if (!is.finite(or)) next
          out[[length(out) + 1L]] <- data.frame(
            Exposure = e, Stratum = blk$stratum, OR = or, CI_low = lo, CI_high = hi,
            P = p, stringsAsFactors = FALSE
          )
        }
      }
    }
    if (!length(out)) return(NULL)
    return(do.call(rbind, out))
  }
  NULL
}

# Better: use subgroup_or_combined if data.frame
sg_comb <- sg_cp$subgroup_or_combined
if (is.data.frame(sg_comb) && nrow(sg_comb)) {
  write.csv(sg_comb, "/tmp/hashimoto_subgroup_combined.csv", row.names = FALSE)
  message("subgroup_or_combined cols: ", paste(names(sg_comb), collapse = ", "))
}

# ── Figure 1: individual continuous Model2 OR forest (overall) ─────────────
# Feiler Fig1 = overall + sex + race; we plot overall now and facet if sg available
if (!is.null(forest_df) && nrow(forest_df)) {
  forest_df$Exposure <- factor(forest_df$Exposure, levels = rev(unique(forest_df$Exposure)))
  p1 <- ggplot(forest_df, aes(x = OR, y = Exposure)) +
    geom_vline(xintercept = 1, linetype = 2, color = "grey50") +
    geom_errorbarh(aes(xmin = CI_low, xmax = CI_high), height = 0.2, color = "#223D6C") +
    geom_point(size = 2.2, color = "#223D6C") +
    scale_x_log10() +
    labs(
      title = "Individual toxicants and Hashimoto (DN)",
      subtitle = "Survey-weighted logistic, Model 2; continuous exposure",
      x = "OR (95% CI)", y = NULL
    ) +
    theme_bw() +
    theme(text = element_text(family = ff), plot.title = element_text(family = ff, face = "bold"))
  save_gg(p1, file.path(fig_dir, "Figure 1. Individual exposures and Hashimoto.pdf"), 7.5, 5.5)
  # also export Table S2 continuous+quartile source
}

# ── No main-text Fig.2 parent-sum (user 2026-11-30): sums stay S4–S7 only ──
# Renumber: former Fig.3 qgcomp → Fig.2; former Fig.4 BKMR → Fig.3
unlink(file.path(fig_dir, "Figure 2. Grouped parent-compound exposures and Hashimoto.pdf"))
unlink(file.path(md_dir, "Figure 2. Grouped parent-compound exposures and Hashimoto.md"))

# ── Figure 2: qgcomp bootstrap MSM (Feiler Fig.3 style); weights → S9 ─────
# Prefer precomputed boot fit from rebuild_hashimoto_fig1/fig2 scripts.
boot_cp <- file.path(ckpt, "qgcomp_boot_feiler_fig2.rds")
if (file.exists(boot_cp)) {
  pack <- readRDS(boot_cp)
  fitb <- pack$fit
  p2 <- plot(fitb, suppressprint = TRUE) +
    labs(
      title = "Quantile g-computation mixture and Hashimoto (DN)",
      x = "Joint exposure quantile", y = "Predicted risk of Hashimoto (Y)"
    ) +
    theme_classic(base_family = ff) +
    theme(text = element_text(family = ff), plot.title = element_text(family = ff, face = "bold"))
  save_gg(p2, file.path(fig_dir, "Figure 2. qgcomp mixture and Hashimoto.pdf"), 7.2, 4.8)
} else {
  message("WARN: missing qgcomp_boot_feiler_fig2.rds — Fig2 not redrawn (run rebuild script)")
}
wts <- qg_cp$qgcomp_weights_df
if (is.data.frame(wts) && nrow(wts)) {
  p_s9 <- .qgc39_plot_weights(wts) +
    labs(title = "qgcomp mixture weights for Hashimoto") +
    theme(text = element_text(family = ff, size = 12), plot.title = element_text(family = ff, face = "bold"))
  save_gg(p_s9, file.path(fig_dir, "Figure S9. qgcomp mixture weights.pdf"), 6.5, max(4, 0.35 * nrow(wts) + 1.5))
}

# ── Figure 3: BKMR overall ─────────────────────────────────────────────────
fig3 <- file.path(fig_dir, "Figure 3. BKMR overall mixture and Hashimoto.pdf")
pipeline_pdf_device(fig3, width = 6, height = 4, family = ff)
.bkmr38_plot_overall(bk_cp$risks_overall, "Hashimoto")
grDevices::dev.off()
pub_figure_normalize_pdf(fig3, max_edge_in = 11, stack_pages = TRUE)
message("FIG ", basename(fig3))
# drop legacy Fig.4 filename if present
unlink(file.path(fig_dir, "Figure 4. BKMR overall mixture and Hashimoto.pdf"))
unlink(file.path(md_dir, "Figure 4. BKMR overall mixture and Hashimoto.md"))

# ── Figure S1 flowchart ───────────────────────────────────────────────────
copy_as(
  file.path(unit, "_tail/step18_attrition_flowchart/Figures/Figure 1. Flowchart.pdf"),
  file.path(fig_dir, "Figure S1. Participant flowchart.pdf")
)
# normalize + Times already done earlier on delivery fig1; re-copy from Results if better
alt <- file.path(unit, "Results_Summary_delivery_workspace")
# use unit _tail then ensure size
pub_figure_normalize_pdf(file.path(fig_dir, "Figure S1. Participant flowchart.pdf"), max_edge_in = 11, stack_pages = TRUE)

# ── Figure S2 correlation ─────────────────────────────────────────────────
corr_matrix <- vc_cp$voc_corr_matrix
if (!is.null(corr_matrix)) {
  fig_s2 <- file.path(fig_dir, "Figure S2. Correlation of Environmental Toxicants.pdf")
  col_pal <- grDevices::colorRampPalette(c("#134B87", "#FFFFFF", "red"))(200)
  pipeline_pdf_device(fig_s2, width = 10, height = 10, family = ff)
  corrplot::corrplot(
    corr_matrix, method = "circle", addCoef.col = "black",
    tl.srt = 45, tl.col = "black", tl.cex = 0.9, col = col_pal
  )
  grDevices::dev.off()
  pub_figure_normalize_pdf(fig_s2, max_edge_in = 11, stack_pages = TRUE)
  message("FIG S2")
}

# ── Figure S3 DAG ─────────────────────────────────────────────────────────
copy_as(
  file.path(unit, "_shared/step10_dag_minimal_adjust/Figures/Figure_S3_DAG_Adjustment.pdf"),
  file.path(fig_dir, "Figure S3. DAG Adjustment.pdf")
)
# redraw without underscores
force_keep <- disp(c("Age", "Gender"))
adjust_set <- disp(glm_cp$Model2Factors %||% character(0))
fig_s3 <- file.path(fig_dir, "Figure S3. DAG Adjustment.pdf")
pipeline_pdf_device(fig_s3, width = 8, height = 5, family = ff)
par(mar = c(1, 1, 3, 1))
plot.new()
title(main = "Minimal adjustment set (post UV to VIF to DAG)", cex.main = 1, family = ff)
rect(0.05, 0.55, 0.30, 0.85, border = "black")
text(0.175, 0.70, "Exposures\n(VOC / sums)", cex = 0.9, family = ff)
rect(0.70, 0.55, 0.95, 0.85, border = "black")
text(0.825, 0.70, "Outcome\nDN", cex = 0.9, family = ff)
arrows(0.30, 0.70, 0.70, 0.70, length = 0.1)
rect(0.35, 0.15, 0.65, 0.45, border = "steelblue", lwd = 2)
lab <- paste(c("Forced:", paste(force_keep, collapse = ", "), "", "Adjust:", paste(adjust_set, collapse = ", ")), collapse = "\n")
text(0.50, 0.30, lab, cex = 0.65, family = ff)
arrows(0.50, 0.45, 0.175, 0.55, length = 0.08, col = "steelblue")
arrows(0.50, 0.45, 0.825, 0.55, length = 0.08, col = "steelblue")
mtext("Exploratory schematic; not a formal dagitty identification proof", side = 1, line = -1, cex = 0.7, col = "gray40", family = ff)
grDevices::dev.off()

# ── Figure S4–S7: each parent-sum as small forest (Feiler S4–S8 role) ─────
if (is.data.frame(ps) && nrow(ps)) {
  for (i in seq_len(nrow(ps))) {
    one <- ps[i, , drop = FALSE]
    one$lab <- disp(one$Exposure)
    sn <- sprintf("Figure S%d. %s and Hashimoto.pdf", 3L + i, gsub("_", " ", one$Exposure))
    # S4 starts at 4 → 3+i with i=1 → S4
    sn <- sprintf("Figure S%d. Parent sum %s and Hashimoto.pdf", 3L + i, disp(one$Exposure))
    p <- ggplot(one, aes(x = OR, y = lab)) +
      geom_vline(xintercept = 1, linetype = 2, color = "grey50") +
      geom_errorbarh(aes(xmin = CI_low, xmax = CI_high), height = 0.15, color = "#8B4513") +
      geom_point(size = 2.5, color = "#8B4513") +
      scale_x_log10() +
      labs(title = paste0(disp(one$Exposure), " (exploratory)"), x = "OR (95% CI)", y = NULL) +
      theme_bw() + theme(text = element_text(family = ff))
    save_gg(p, file.path(fig_dir, sn), 7, 2.8)
  }
}

# ── Figure S11 / S12: BKMR singvar + dose-response (Feiler S11 role) ─────
if (!is.null(bk_cp$risks_singvar)) {
  p5 <- .bkmr38_plot_singvar(bk_cp$risks_singvar) +
    theme(text = element_text(family = ff), aspect.ratio = 1)
  save_gg(p5, file.path(fig_dir, "Figure S11. BKMR single-predictor risk estimates.pdf"), 5.5, 5.5)
}
if (!is.null(bk_cp$pred_resp_univar)) {
  n_vars <- length(unique(bk_cp$pred_resp_univar$variable))
  n_cols <- min(4L, n_vars)
  n_rows <- ceiling(n_vars / n_cols)
  p6 <- .bkmr38_plot_doseresponse(bk_cp$pred_resp_univar) +
    theme(text = element_text(family = ff))
  save_gg(
    p6,
    file.path(fig_dir, "Figure S12. BKMR predictor-response functions.pdf"),
    n_cols * 4.5, n_rows * 4.5
  )
}

# ── Tables (Feiler S1–S7 roles) ────────────────────────────────────────────
# Table 1
copy_as(
  file.path(unit, "_shared/step07_baseline_nhanes/Tables/Table 1-NHANES. Weighted Baseline Characteristics of Participants Categorized by - Hashimoto Status.xlsx"),
  file.path(tab_dir, "Table 1. Baseline characteristics of participants by Hashimoto.xlsx")
)
# Table S1 exposure distribution
copy_as(
  file.path(unit, "_shared/step17_environment_characteristics/Tables/Table Environment Characteristics.xlsx"),
  file.path(tab_dir, "Table S1. Distribution of Environmental Toxicants.xlsx")
)
# Table S2 individual associations = GLM selection
copy_as(
  file.path(unit, "_shared/step14_glm_environment_quartile/Tables/Table S4 GLM Environment Selection.xlsx"),
  file.path(tab_dir, "Table S2. Individual toxicant associations with Hashimoto.xlsx")
)
# Table S3 correlation matrix as xlsx
if (!is.null(corr_matrix) && requireNamespace("openxlsx", quietly = TRUE)) {
  cm <- as.data.frame(corr_matrix)
  cm <- cbind(Variable = rownames(cm), cm)
  openxlsx::write.xlsx(cm, file.path(tab_dir, "Table S3. Correlation among Environmental Toxicants.xlsx"))
  message("TAB S3")
}
# Table S4 parent sum
if (is.data.frame(ps) && requireNamespace("openxlsx", quietly = TRUE)) {
  openxlsx::write.xlsx(ps, file.path(tab_dir, "Table S4. Parent-compound sum associations with Hashimoto.xlsx"))
  message("TAB S4")
}
# Table S5 qgcomp
if (requireNamespace("openxlsx", quietly = TRUE)) {
  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "psi")
  openxlsx::writeData(wb, "psi", or_tb)
  openxlsx::addWorksheet(wb, "weights")
  openxlsx::writeData(wb, "weights", wts)
  openxlsx::saveWorkbook(wb, file.path(tab_dir, "Table S5. qgcomp mixture associations with Hashimoto.xlsx"), overwrite = TRUE)
  message("TAB S5")
}
# Table S6 PIP
copy_as(
  file.path(unit, "_shared/step16_bkmr_analysis/Tables/Table BKMR PIP.xlsx"),
  file.path(tab_dir, "Table S6. BKMR posterior inclusion probabilities.xlsx")
)
# Table S7 Rhat — try from bkmr_fit
bf <- tryCatch(readRDS(file.path(ckpt, "bkmr_fit.rds"))$ctx$results, error = function(e) NULL)
rhat <- bf$bkmr_rhat_table %||% bf$rhat_table %||% NULL
if (is.null(rhat) && requireNamespace("openxlsx", quietly = TRUE)) {
  openxlsx::write.xlsx(
    data.frame(
      Note = "BKMR Rhat table not exported by fit block in this run; treat BKMR as exploratory pending convergence diagnostics.",
      stringsAsFactors = FALSE
    ),
    file.path(tab_dir, "Table S7. BKMR convergence diagnostics placeholder.xlsx")
  )
  message("TAB S7 placeholder")
} else if (!is.null(rhat) && requireNamespace("openxlsx", quietly = TRUE)) {
  openxlsx::write.xlsx(rhat, file.path(tab_dir, "Table S7. BKMR convergence diagnostics.xlsx"))
}

# Sex/race subgroup tables as Feiler-aligned supplements (not replacing S2)
copy_as(
  file.path(unit, "_tail/step17_subgroup_environment_or/Tables/Table_S_Subgroup_Gender.xlsx"),
  file.path(tab_dir, "Table S2b. Individual toxicant associations stratified by Gender.xlsx")
)
copy_as(
  file.path(unit, "_tail/step17_subgroup_environment_or/Tables/Table_S_Subgroup_Race.xlsx"),
  file.path(tab_dir, "Table S2c. Individual toxicant associations stratified by Race.xlsx")
)

# ── image_information stubs ────────────────────────────────────────────────
write_md <- function(stem, face, ctx) {
  writeLines(c(
    paste0("# ", stem),
    "",
    "## 图面说明",
    face,
    "",
    "## 分析上下文",
    ctx
  ), file.path(md_dir, paste0(stem, ".md")), useBytes = TRUE)
}
for (f in list.files(fig_dir, pattern = "\\.pdf$")) {
  stem <- sub("\\.pdf$", "", f)
  write_md(
    stem,
    paste0("交付图：", stem, "。角色对齐 Feiler Environ Res 2026 → 桥本 DN 键对照。"),
    "暴露：尿液校正环境毒物；结局：桥本 DN；数据库：NHANES；权重 new Weight=WTSA2YR/C（2011-2012 尿 VOC/PAH/砷/金属 subsample A）。"
  )
}

# ensure formats
export_pub_figures(file.path(rs, "Figures"), config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 11)))

message("REMIIRROR DONE")
message("Figures: ", paste(list.files(fig_dir), collapse = " | "))
message("Tables: ", paste(list.files(tab_dir), collapse = " | "))
