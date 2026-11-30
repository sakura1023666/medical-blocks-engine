#!/usr/bin/env Rscript
# 一次性：Hashimoto Feiler2026 交付图 Helvetica/Arial → Times 系重导
# 数据来自 checkpoints；不重训 BKMR/qgcomp。

suppressPackageStartupMessages({
  library(ggplot2)
})

root <- "/mnt/e/01block/01Block-new-Final"
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "Blocks/35_environment/bkmr/02block_bkmr_analysis.R"), local = FALSE)
source(file.path(root, "Blocks/35_environment/qgcomp/01block_qgcomp_environment.R"), local = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
message("plot font family = ", ff)

unit <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026"
rs_pdf <- file.path(unit, "Results_Summary", "Figures", "pdf")
dir.create(rs_pdf, recursive = TRUE, showWarnings = FALSE)

save_gg <- function(plot, path, width, height) {
  pipeline_ggsave_pdf(path, plot, width = width, height = height, family = ff)
  message("wrote ", basename(path), " size=", file.info(path)$size)
}

# ── BKMR Fig4/5/6 ──────────────────────────────────────────────────────────
bkmr_cp <- file.path(unit, "by_voc/URXUMO/checkpoints/bkmr_analysis.rds")
bk <- readRDS(bkmr_cp)$ctx$results
disease <- "Hashimoto"

# Fig4 overall (base graphics)
fig4 <- file.path(rs_pdf, "Figure 4. The combined effect of Environmental Toxicants on Hashimoto risk.pdf")
pipeline_pdf_device(fig4, width = 6, height = 4, family = ff)
.bkmr38_plot_overall(bk$risks_overall, disease)
grDevices::dev.off()
message("wrote ", basename(fig4))

# Fig5 singvar
fig5 <- file.path(rs_pdf, "Figure 5. Association of individual Environmental Toxicants with Hashimoto.pdf")
p5 <- .bkmr38_plot_singvar(bk$risks_singvar) +
  theme(
    text = element_text(family = ff),
    axis.title = element_text(family = ff, size = 12),
    axis.text = element_text(family = ff, size = 11),
    legend.title = element_text(family = ff, size = 11),
    legend.text = element_text(family = ff, size = 11),
    aspect.ratio = 1
  )
save_gg(p5, fig5, 5, 5)

# Fig6 dose-response
fig6 <- file.path(rs_pdf, "Figure 6. Dose-response of individual Environmental Toxicants with Hashimoto.pdf")
n_vars <- length(unique(bk$pred_resp_univar$variable))
n_cols <- min(4L, n_vars)
n_rows <- ceiling(n_vars / n_cols)
p6 <- .bkmr38_plot_doseresponse(bk$pred_resp_univar) +
  theme(
    text = element_text(family = ff),
    axis.title = element_text(family = ff, size = 12),
    axis.text = element_text(family = ff, size = 9),
    strip.text = element_text(family = ff, size = 10)
  )
save_gg(p6, fig6, n_cols * 5, n_rows * 5)

# ── qgcomp Fig8 ────────────────────────────────────────────────────────────
qg <- readRDS(file.path(
  dirname(unit), "..", "checkpoints", "_shared", "main", "qgcomp_environment.rds"
))
# path may be wrong — try absolute
qg_cp <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/qgcomp_environment.rds"
qg <- readRDS(qg_cp)$ctx$results
wts <- qg$qgcomp_weights_df
fig8 <- file.path(rs_pdf, "Figure 8. QGC model weights of screened Environmental Toxicants on Hashimoto.pdf")
p8 <- .qgc39_plot_weights(wts) +
  theme(text = element_text(family = ff, size = 12))
save_gg(p8, fig8, 7, 5)

# ── S2 correlation ─────────────────────────────────────────────────────────
vc_cp <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/voc_correlation.rds"
vc <- readRDS(vc_cp)$ctx$results
corr_matrix <- vc$voc_corr_matrix
fig_s2 <- file.path(rs_pdf, "Figure S2. Correlation of Environmental Toxicants.pdf")
col_pal <- grDevices::colorRampPalette(c("#134B87", "#FFFFFF", "red"))(200)
pipeline_pdf_device(fig_s2, width = 12, height = 12, family = ff)
corrplot::corrplot(
  corr_matrix, method = "circle", addCoef.col = "black",
  tl.srt = 45, tl.col = "black", tl.cex = 1, col = col_pal
)
grDevices::dev.off()
message("wrote ", basename(fig_s2))

# ── S3 DAG ─────────────────────────────────────────────────────────────────
dag_cp <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/dag_minimal_adjust.rds"
dag <- readRDS(dag_cp)$ctx$results
force_keep <- dag$dag_force_keep %||% dag$force_keep %||% c("Age", "Gender")
adjust_set <- dag$dag_adjust_set %||% dag$final_features %||% dag$Model2Factors %||% character(0)
# fallback from final_features.RData
if (!length(adjust_set)) {
  ff_path <- file.path(unit, "_shared/step10_dag_minimal_adjust/final_features.RData")
  if (file.exists(ff_path)) {
    e <- new.env()
    load(ff_path, envir = e)
    adjust_set <- e$final_features %||% e$Model2Factors %||% character(0)
  }
}
fig_s3 <- file.path(rs_pdf, "Figure S3. DAG Adjustment.pdf")
pipeline_pdf_device(fig_s3, width = 8, height = 5, family = ff)
par(mar = c(1, 1, 3, 1))
plot.new()
title(main = "Minimal adjustment set (post UV\to VIF\to DAG)", cex.main = 1, family = ff)
rect(0.05, 0.55, 0.30, 0.85, border = "black")
text(0.175, 0.70, "Exposures\n(VOC / sums)", cex = 0.9, family = ff)
rect(0.70, 0.55, 0.95, 0.85, border = "black")
text(0.825, 0.70, "Outcome\nDN", cex = 0.9, family = ff)
arrows(0.30, 0.70, 0.70, 0.70, length = 0.1)
rect(0.35, 0.15, 0.65, 0.45, border = "steelblue", lwd = 2)
lab <- paste(c("Forced:", paste(force_keep, collapse = ", "),
               "", "Adjust:", paste(adjust_set, collapse = ", ")),
             collapse = "\n")
text(0.50, 0.30, lab, cex = 0.7, family = ff)
arrows(0.50, 0.45, 0.175, 0.55, length = 0.08, col = "steelblue")
arrows(0.50, 0.45, 0.825, 0.55, length = 0.08, col = "steelblue")
mtext("Exploratory schematic; not a formal dagitty identification proof",
      side = 1, line = -1, cex = 0.7, col = "gray40", family = ff)
grDevices::dev.off()
message("wrote ", basename(fig_s3), " adjust_n=", length(adjust_set))

# ── S1 missing overview from imputed data ──────────────────────────────────
imp_rdata <- file.path(unit, "_shared/step05_imputation/D01_AfterMI_Data.RData")
fig_s1 <- file.path(rs_pdf, "Figure S1. Variable missing value overview.pdf")
if (file.exists(imp_rdata) && requireNamespace("naniar", quietly = TRUE)) {
  e <- new.env()
  load(imp_rdata, envir = e)
  # prefer pre-MI if present; else use imputed and show mostly complete
  data_plot <- e$data_before_mi %||% e$data_mice %||% e$data_imp %||% e$D01 %||% NULL
  if (is.null(data_plot)) {
    nms <- ls(e)
    message("imp objects: ", paste(nms, collapse = ", "))
    for (nm in nms) {
      ob <- e[[nm]]
      if (is.data.frame(ob) && nrow(ob) > 10) {
        data_plot <- ob
        message("using ", nm, " for S1")
        break
      }
    }
  }
  if (!is.null(data_plot)) {
    if (nrow(data_plot) > 5000) {
      set.seed(42)
      data_plot <- data_plot[sample.int(nrow(data_plot), 5000), , drop = FALSE]
    }
    # drop id-like cols if too many
    if (ncol(data_plot) > 80) {
      data_plot <- data_plot[, seq_len(80), drop = FALSE]
    }
    p_s1 <- naniar::vis_miss(data_plot, cluster = FALSE, warn_large_data = FALSE) +
      theme(
        text = element_text(family = ff),
        axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 8, family = ff)
      ) +
      labs(title = "Missing value overview in NHANES cohort")
    n_samples <- nrow(data_plot)
    n_vars <- ncol(data_plot)
    fig_h <- max(6, min(20, n_samples / 50))
    fig_w <- max(8, min(30, n_vars * 0.8))
    save_gg(p_s1, fig_s1, fig_w, fig_h)
  }
} else {
  message("skip S1: no naniar or no AfterMI rdata")
}

# ── Fig7 RCS from per-VOC checkpoints ──────────────────────────────────────
vocs <- c("URX1DC", "URX2MH", "URXAAM", "URXAMC", "URXMB2", "URXP10", "URXUMO")
fmt_p <- function(p) {
  if (is.null(p) || length(p) < 1 || is.na(p[1])) return("NA")
  p <- as.numeric(p[1])
  if (!is.finite(p)) return("NA")
  if (p < 0.001) return("<0.001")
  sprintf("%.3f", p)
}
for (v in vocs) {
  cp <- file.path(unit, "by_voc", v, "checkpoints", "rcs_nhanes.rds")
  if (!file.exists(cp)) {
    message("missing RCS cp ", v)
    next
  }
  x <- readRDS(cp)
  nr <- x$ctx$results$nhanes_rcs
  ps <- x$ctx$results$rcs_nhanes_panel_stats
  panels <- list()
  for (nm in c("crude", "model1", "model2")) {
    res <- nr[[nm]]$res
    if (is.null(res) || !nrow(res)) next
    title <- switch(nm, crude = "Crude Model", model1 = "Model 1", model2 = "Model 2", nm)
    st <- ps[[switch(nm, crude = "Crude", model1 = "Model1", model2 = "Model2", nm)]]
    p_ov <- fmt_p(st$p_overall %||% nr[[nm]]$p_overall)
    p_nl <- fmt_p(st$p_nonlinear %||% nr[[nm]]$p_nonlin)
    cut <- nr$primary_cutoff
    p <- ggplot(res, aes(x = x, y = yhat)) +
      geom_ribbon(aes(ymin = lower, ymax = upper), fill = "#9ECAE1", alpha = 0.5) +
      geom_line(color = "#08519C", linewidth = 0.9) +
      geom_hline(yintercept = 1, linetype = 2, color = "grey50") +
      labs(title = title, x = v, y = "OR (95%CI)") +
      annotate("text", x = -Inf, y = Inf, hjust = -0.05, vjust = 1.4,
               label = paste0("P-overall = ", p_ov, "\nP-nonlinear = ", p_nl),
               family = ff, size = 3.2) +
      theme_bw() +
      theme(
        text = element_text(family = ff),
        plot.title = element_text(family = ff, size = 11),
        axis.title = element_text(family = ff),
        axis.text = element_text(family = ff),
        panel.grid = element_blank()
      )
    if (identical(nm, "model2") && is.finite(as.numeric(cut)[1])) {
      p <- p + geom_vline(xintercept = as.numeric(cut)[1], linetype = 3, color = "grey40")
    }
    panels[[nm]] <- p
  }
  if (!length(panels)) next
  if (requireNamespace("patchwork", quietly = TRUE)) {
    comb <- Reduce(`+`, panels) + patchwork::plot_layout(nrow = 1)
  } else {
    comb <- panels[[1]]
  }
  out <- file.path(rs_pdf, paste0("Figure 7. RCS plot between ", v, " and Hashimoto.pdf"))
  w <- 5 * length(panels)
  save_gg(comb, out, w, 5)
}

message("DONE redraw Times fonts")
