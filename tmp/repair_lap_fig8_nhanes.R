#!/usr/bin/env Rscript
Sys.setenv(MEDICAL_BLOCKS_ROOT = "/home/user02/medical-blocks/engine")
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT")
suppressPackageStartupMessages({
  source(file.path(root, "R/utils.R"))
  source(file.path(root, "R/nhanes_survey_weight.R"))
  source(file.path(root, "R/subgroup_forest_plot.R"))
  source(file.path(root, "R/subgroup_vars.R"))
  library(jstable)
  library(grid)
  library(forestploter)
})

idx_root <- "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/by_index/\u3010success\u3011LAP"
ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
cfg <- ae$ctx$config
cfg$logistic$index_var <- "LAP"
cfg$nhanes$survey_weight <- "new_Weight"

d <- pipeline_align_survey_analytic_rows(
  ae$ctx$data$mapped,
  ctx = list(results = list(), config = cfg),
  cfg = cfg,
  label = "repair_fig8"
)
stopifnot(nrow(d) == 45035L)

d$Age_Group <- factor(
  ifelse(as.numeric(d$Age) < 65, "< 65", "\u2265 65"),
  levels = c("< 65", "\u2265 65")
)
d$Disease01 <- as.integer(as.character(d$Disease_Group) == "Yes")
x <- as.numeric(d$LAP)
br <- as.numeric(stats::quantile(x, c(0, 0.25, 0.5, 0.75, 1), na.rm = TRUE))
d$LAP <- cut(x, breaks = unique(br), include.lowest = TRUE, labels = c("Q1", "Q2", "Q3", "Q4"))
d$LAP <- subgroup_collapse_middle_levels(d$LAP, levels = levels(d$LAP))

res <- TableSubgroupMultiGLM(
  formula = Disease01 ~ LAP,
  var_subgroups = c("Age_Group", "Hypertension"),
  data = d,
  family = "binomial"
)
res <- subgroup_fold_quantile_contrast_rows(res, "LAP", "Q4")
if (nrow(res) && grepl("Overall", as.character(res$Variable[[1]]), ignore.case = TRUE)) {
  res <- res[-1L, , drop = FALSE]
}
if (!"Point Estimate" %in% names(res) && "OR" %in% names(res)) {
  names(res)[names(res) == "OR"] <- "Point Estimate"
}
print(res)

plot_df <- subgroup_prepare_forest_plot_df(res, "OR")
sub_cfg <- list(
  forest_xlim = c(0.2, 12),
  forest_ticks_at = c(0.5, 1, 2, 4, 6, 10),
  forest_x_trans = "log",
  forest_base_size = 9,
  forest_xlim_max = 80
)
arrow_lab <- c(
  "Lower odds (OR<1) - toward No",
  "Higher odds (OR>1) - toward Yes"
)
# empty family → device default (avoid unknown font family crash on pdf())
p <- subgroup_build_one_forest(
  plot_df,
  final_subgroup_vars = c("Age_Group", "Hypertension"),
  sub_cfg = sub_cfg,
  effect_sym = "OR",
  arrow_lab = arrow_lab,
  plot_ff = ""
)

out_pdf <- file.path(idx_root, "NHANES/Figures/Figure 8-NHANES. Subgroup Forest analyses of LAP.pdf")
dir.create(dirname(out_pdf), recursive = TRUE, showWarnings = FALSE)

# Prefer engine PDF device (cairo + serif) when available
opened <- FALSE
if (exists("pipeline_pdf_device", mode = "function")) {
  opened <- isTRUE(tryCatch({
    pipeline_pdf_device(out_pdf, width = 11, height = 4.5)
    TRUE
  }, error = function(e) FALSE))
}
if (!opened && isTRUE(capabilities("cairo"))) {
  grDevices::cairo_pdf(out_pdf, width = 11, height = 4.5, family = "DejaVu Serif")
  opened <- TRUE
}
if (!opened) {
  grDevices::pdf(out_pdf, width = 11, height = 4.5)
}
grid::grid.draw(p)
grDevices::dev.off()

targets <- c(
  file.path(idx_root, "Figures/Figure 8-NHANES. Subgroup Forest analyses of LAP.pdf"),
  file.path(idx_root, "NHANES/step08_subgroup_incidence/Figures/Figure 2-NHANES. Subgroup Forest analyses of LAP.pdf")
)
for (t in targets) {
  dir.create(dirname(t), recursive = TRUE, showWarnings = FALSE)
  file.copy(out_pdf, t, overwrite = TRUE)
}
cat("WROTE", out_pdf, " size", file.info(out_pdf)$size, "\n")
