#!/usr/bin/env Rscript
suppressPackageStartupMessages(library(ggplot2))
root <- "/mnt/e/01block/01Block-new-Final"
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_figure_export.R"), local = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
unit <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026"
rs_pdf <- file.path(unit, "Results_Summary", "Figures", "pdf")

disp <- function(x) {
  x <- as.character(x %||% character(0))
  if (!length(x)) return(x)
  if (exists("pipeline_display_label", mode = "function")) {
    return(vapply(x, function(z) {
      out <- tryCatch(pipeline_display_label(z), error = function(e) z)
      if (!nzchar(out %||% "")) out <- z
      gsub("_", " ", out, fixed = TRUE)
    }, character(1), USE.NAMES = FALSE))
  }
  gsub("_", " ", x, fixed = TRUE)
}

# ---- S1 ----
imp_rdata <- file.path(unit, "_shared/step05_imputation/D01_AfterMI_Data.RData")
e <- new.env()
load(imp_rdata, envir = e)
data_plot <- e$object
if (!is.data.frame(data_plot)) stop("S1: object is not a data.frame")
if (nrow(data_plot) > 5000L) {
  set.seed(42L)
  data_plot <- data_plot[sample.int(nrow(data_plot), 5000L), , drop = FALSE]
}
if (ncol(data_plot) > 80L) data_plot <- data_plot[, seq_len(80L), drop = FALSE]
names(data_plot) <- disp(names(data_plot))
message("S1 colnames sample: ", paste(head(names(data_plot), 8), collapse = " | "))

p_s1 <- naniar::vis_miss(data_plot, cluster = FALSE, warn_large_data = FALSE) +
  theme(
    text = element_text(family = ff),
    axis.text.x = element_text(angle = 90, hjust = 1, vjust = 0.5, size = 7, family = ff)
  ) +
  labs(title = "Missing value overview in NHANES cohort")
fig_s1 <- file.path(rs_pdf, "Figure S1. Variable missing value overview.pdf")
fig_w <- max(8, min(30, ncol(data_plot) * 0.8))
fig_h <- max(6, min(20, nrow(data_plot) / 50))
pipeline_ggsave_pdf(fig_s1, p_s1, width = fig_w, height = fig_h, family = ff)
pub_figure_normalize_pdf(fig_s1, max_edge_in = 11, stack_pages = TRUE)
message("wrote S1")

# ---- S3 ----
dag_cp <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/dag_minimal_adjust.rds"
dag <- readRDS(dag_cp)$ctx$results
force_keep <- disp(dag$dag_force_keep %||% dag$force_keep %||% c("Age", "Gender"))
adjust_set <- dag$dag_adjust_set %||% dag$final_features %||% dag$Model2Factors %||% character(0)
if (!length(adjust_set)) {
  ff_path <- file.path(unit, "_shared/step10_dag_minimal_adjust/final_features.RData")
  if (file.exists(ff_path)) {
    ee <- new.env()
    load(ff_path, envir = ee)
    adjust_set <- ee$final_features %||% character(0)
  }
}
adjust_set <- disp(adjust_set)
message("S3 adjust: ", paste(adjust_set, collapse = "; "))

fig_s3 <- file.path(rs_pdf, "Figure S3. DAG Adjustment.pdf")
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
lab <- paste(
  c("Forced:", paste(force_keep, collapse = ", "), "",
    "Adjust:", paste(adjust_set, collapse = ", ")),
  collapse = "\n"
)
text(0.50, 0.30, lab, cex = 0.65, family = ff)
arrows(0.50, 0.45, 0.175, 0.55, length = 0.08, col = "steelblue")
arrows(0.50, 0.45, 0.825, 0.55, length = 0.08, col = "steelblue")
mtext(
  "Exploratory schematic; not a formal dagitty identification proof",
  side = 1, line = -1, cex = 0.7, col = "gray40", family = ff
)
grDevices::dev.off()
pub_figure_normalize_pdf(fig_s3, max_edge_in = 11, stack_pages = TRUE)
message("wrote S3")
message("DONE")
