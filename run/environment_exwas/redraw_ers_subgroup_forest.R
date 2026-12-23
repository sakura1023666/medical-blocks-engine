#!/usr/bin/env Rscript
# 薄入口：组装 analytic+ERS 后调用 block ers_subgroup_forest
# 业务逻辑只在 Blocks/39_environment/glm/03block_ers_subgroup_forest.R
#
#   Rscript run/environment_exwas/redraw_ers_subgroup_forest.R \
#     --data-dir /path/to/data --out /path/to/summary_or_Output \
#     --ers-rds /path/to/ERS_adaptive_enet_fit.rds \
#     [--model2-path /path/to/Model2_selection_path.txt]
#
args <- commandArgs(trailingOnly = TRUE)
opt <- list(
  data_dir = NULL, out = NULL, ers_rds = NULL, model2_path = NULL,
  disease = "pancancer", min_age = 20L
)
i <- 1L
while (i <= length(args)) {
  a <- args[[i]]
  if (a == "--data-dir" && i < length(args)) {
    opt$data_dir <- args[[i + 1L]]; i <- i + 2L
  } else if (a == "--out" && i < length(args)) {
    opt$out <- args[[i + 1L]]; i <- i + 2L
  } else if (a == "--ers-rds" && i < length(args)) {
    opt$ers_rds <- args[[i + 1L]]; i <- i + 2L
  } else if (a == "--model2-path" && i < length(args)) {
    opt$model2_path <- args[[i + 1L]]; i <- i + 2L
  } else if (a == "--disease" && i < length(args)) {
    opt$disease <- args[[i + 1L]]; i <- i + 2L
  } else if (a == "--min-age" && i < length(args)) {
    opt$min_age <- as.integer(args[[i + 1L]]); i <- i + 2L
  } else {
    stop("未知参数: ", a, call. = FALSE)
  }
}
if (is.null(opt$data_dir) || is.null(opt$out) || is.null(opt$ers_rds)) {
  stop("需要 --data-dir --out --ers-rds", call. = FALSE)
}

ROOT <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
source(file.path(ROOT, "R/environment_exwas_core.R"), local = FALSE)
source(file.path(ROOT, "R/environment_exwas_aligned.R"), local = FALSE)
source(file.path(ROOT, "R/environment_exwas_toxicant.R"), local = FALSE)
source(file.path(ROOT, "R/environment_exwas_toxicant_downstream.R"), local = FALSE)
source(file.path(ROOT, "Blocks/39_environment/glm/03block_ers_subgroup_forest.R"), local = FALSE)

built <- exwas_tox_build_cancer_table(opt$disease, opt$data_dir, opt$min_age)
d0 <- built$data
d0 <- d0[is.finite(exwas_to_num(d0$URXUCR)) & exwas_to_num(d0$URXUCR) > 0, ]
d0 <- d0[is.finite(exwas_to_num(d0$WTSA2YR)) & exwas_to_num(d0$WTSA2YR) > 0, ]
tox <- intersect(built$tox_cols, names(d0))
d1 <- exwas_tox_creatinine_adjust(d0, tox)$data
scr <- exwas_tox_screen_transform(d1, tox)
person <- exwas_tox_drop_person_missing(
  scr$data, scr$keep, 1 / 3, "cycle", sub("_(ln|bin)$", "", scr$keep)
)
df <- person$data
dag <- intersect(
  c("Gender", "Race", "Education", "Marital_Status",
    "PIR_cat", "BMI_cat", "Alcohol_drinking", "eGFR"),
  names(df)
)
df <- exwas_aligned_as_model_frame(df, dag)
if (!"SDMVSTRA_cyc" %in% names(df) && "SDMVSTRA" %in% names(df)) {
  df$SDMVSTRA_cyc <- df$SDMVSTRA
}
covars_m2 <- c("Gender", "Race", "PIR_cat", "Alcohol_drinking", "eGFR")
if (!is.null(opt$model2_path) && file.exists(opt$model2_path)) {
  hit <- grep("^stepwise=", readLines(opt$model2_path, warn = FALSE), value = TRUE)
  if (length(hit)) {
    covars_m2 <- intersect(
      strsplit(sub("^stepwise=", "", hit[[1]]), ",", fixed = TRUE)[[1]],
      names(df)
    )
  }
}
ers_fit <- readRDS(opt$ers_rds)
df$ERS <- exwas_tox_score_ers(
  df, ers_fit$beta,
  center = ers_fit$center, scale = ers_fit$scale, is_binary = ers_fit$is_binary
)
iq <- stats::IQR(df$ERS, na.rm = TRUE)
if (!is.finite(iq) || iq <= 0) iq <- 1
df$ERS_IQR <- df$ERS / iq

ctx <- list(
  data = list(imputed = df),
  results = list(exwas_outcome = "DN", Model2Factors = covars_m2),
  config = list(
    project = list(output_dir = opt$out),
    ers_subgroup_forest = list(covars_model2 = covars_m2, tight_canvas = TRUE)
  )
)
ctx <- block_ers_subgroup_forest(ctx)
message("DONE ers_subgroup_forest → ", ctx$results$ers_subgroup_forest$figure)
