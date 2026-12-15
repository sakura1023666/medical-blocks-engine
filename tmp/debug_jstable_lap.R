Sys.setenv(MEDICAL_BLOCKS_ROOT = "/home/user02/medical-blocks/engine")
suppressPackageStartupMessages({
  source("/home/user02/medical-blocks/engine/R/nhanes_survey_weight.R")
  source("/home/user02/medical-blocks/engine/R/utils.R")
  source("/home/user02/medical-blocks/engine/R/subgroup_forest_plot.R")
  source("/home/user02/medical-blocks/engine/R/subgroup_vars.R")
})
library(jstable)

ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
cfg <- ae$ctx$config
cfg$logistic$index_var <- "LAP"
cfg$nhanes$survey_weight <- "new_Weight"
d <- ae$ctx$data$mapped
d <- pipeline_align_survey_analytic_rows(d, ctx = list(results = list(), config = cfg), cfg = cfg, label = "dbg")

# Age_Group
d$Age_Group <- factor(ifelse(d$Age < 65, "< 65", "\u2265 65"), levels = c("< 65", "\u2265 65"))
d$Disease01 <- as.integer(as.character(d$Disease_Group) == "Yes")

x <- as.numeric(d$LAP)
br <- as.numeric(quantile(x, c(0, 0.25, 0.5, 0.75, 1), na.rm = TRUE))
d$LAP <- cut(x, breaks = unique(br), include.lowest = TRUE, labels = c("Q1", "Q2", "Q3", "Q4"))
d$LAP <- subgroup_collapse_middle_levels(d$LAP, levels = levels(d$LAP))
print(table(d$LAP))

res <- TableSubgroupMultiGLM(
  formula = Disease01 ~ LAP,
  var_subgroups = c("Age_Group", "Hypertension"),
  data = d,
  family = "binomial"
)
print(res)
res2 <- subgroup_fold_quantile_contrast_rows(res, "LAP", "Q4")
print(res2)
