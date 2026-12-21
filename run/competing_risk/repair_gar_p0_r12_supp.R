#!/usr/bin/env Rscript
# GAR 竞争风险：修复 R12 Handle≡No-handle + Table5/6 FG + RCS P + Methods
# 从 unit checkpoint 续跑 competing_supp_tables → competing_pub_export，再镜像到 summary_results_new

args <- commandArgs(trailingOnly = TRUE)
get_opt <- function(flag, default = NULL) {
  hit <- which(args == flag)
  if (!length(hit) || hit[[1]] >= length(args)) return(default)
  args[[hit[[1]] + 1L]]
}

engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine, BLOCK_REPO_ROOT = engine)
proj <- get_opt(
  "--project",
  "/mnt/g/02block_result/33_AKI/Competing_risk_CRRT_28d"
)
unit <- get_opt(
  "--unit-root",
  file.path(proj, "MIMIC/by_unit/\u3010success\u3011GAR")
)
cfg_path <- get_opt(
  "--config",
  file.path(proj, "config_competing_risk_aki_crrt_mimic.R")
)
sum_new <- file.path(proj, "summary_results_new/\u3010success\u3011GAR")

stopifnot(dir.exists(unit), file.exists(cfg_path))

source(file.path(engine, "R/utils.R"), local = FALSE)
source(file.path(engine, "R/mi_rubin_pool.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_fit.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_xlsx.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub_finalize.R"), local = FALSE)
source(file.path(engine, "R/pub_delivery_prune.R"), local = FALSE)
# block 文件末尾会 register_block；Rscript 下必须先提供空实现
register_block <- function(...) invisible(NULL)
source(file.path(engine, "Blocks/55_competing_risk_full/09block_competing_models_123.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/16block_competing_models_123_death.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/14block_competing_baseline_quartile.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/15block_competing_baseline_trajectory.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/17block_competing_flowchart.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/19block_competing_supp_tables.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/18block_competing_pub_export.R"), local = FALSE)

# 加载 config（写入 config 对象）
sys.source(cfg_path, envir = environment())
stopifnot(exists("config") && is.list(config))
config$project$root <- engine
config$project$output_dir <- unit
config$competing_risk$index_var <- "GAR"
config$competing_risk$exposure_var <- "GAR_quartile"
config$competing_risk$trajectory_var <- "GAR_trajectory"
config$competing_risk$supp_extreme_trim_quantile <- 0.01
config$incidence$index_var <- "GAR"

# 从最近可用 checkpoint 恢复 ctx
ck_dir <- file.path(unit, "checkpoints")
cand <- c(
  file.path(ck_dir, "competing_cox_sensitivity.rds"),
  file.path(ck_dir, "competing_ph_calibration.rds"),
  file.path(ck_dir, "competing_cif_plot.rds"),
  file.path(ck_dir, "competing_rcs.rds"),
  file.path(ck_dir, "competing_models_123_death.rds"),
  file.path(ck_dir, "competing_models_123.rds")
)
cand <- cand[file.exists(cand)]
if (!length(cand)) stop("no usable checkpoint under ", ck_dir)
ck <- readRDS(cand[[1L]])
ctx <- if (is.list(ck) && !is.null(ck$ctx)) ck$ctx else ck
if (is.null(ctx$data) || is.null(ctx$results)) {
  stop("checkpoint missing ctx$data/results: ", cand[[1L]])
}
ctx$config <- config
ctx$root_output_dir <- unit
# checkpoint 可能仍指向 step 子目录；重导必须写回 unit Tables/Figures
ctx$output_dir_tables <- file.path(unit, "Tables")
ctx$output_dir_figures <- file.path(unit, "Figures")
ctx$output_dir <- unit
message("Loaded checkpoint: ", cand[[1L]])

# 证据件：UV + VIF → delivery_workspace
ws <- file.path(dirname(unit), paste0(basename(unit), "_delivery_workspace"), "R12_evidence")
dir.create(ws, recursive = TRUE, showWarnings = FALSE)
uv <- file.path(unit, "step13_univariate_prognosis/Tables")
uv_fs <- list.files(uv, pattern = "\\.xlsx$", full.names = TRUE)
if (length(uv_fs)) file.copy(uv_fs, ws, overwrite = TRUE)
vif_fs <- list.files(file.path(unit, "Tables"), pattern = "VIF|Multicollinearity", full.names = TRUE)
if (length(vif_fs)) file.copy(vif_fs, ws, overwrite = TRUE)
writeLines(c(
  "R12 evidence pack",
  "extreme_handle_rule: exclude index outside p1–p99 (supp_extreme_trim_quantile=0.01); main analysis trim_quantile=0",
  "UV tables: step13_univariate_prognosis",
  "VIF: regenerated in competing_supp_tables"
), file.path(ws, "README_R12_evidence.txt"))

message("=== refit Model 1-6 with full-precision HR (keep locked covariates) ===")
data_fit <- ctx$data$imputed %||% ctx$data$cleaned
bl_fit <- config$competing_risk
covs_fit <- ctx$results$competing_model_covs
if (is.null(covs_fit) || is.null(covs_fit$m3)) {
  covs_fit <- .competing_resolve_model_covs(data_fit, bl_fit, ctx)
}
ctx$results$competing_model_covs <- covs_fit
time_var_fit <- bl_fit$time_var %||% "competing_time_28d"
event_col_fit <- bl_fit$event_type_col %||% "competing_status_28d"
horizons_fit <- as.integer(bl_fit$model_horizons %||% c(7L, 14L, 28L))
idx_fit <- bl_fit$index_var %||% "GAR"
exp_q_fit <- bl_fit$exposure_var %||% "GAR_quartile"
exp_t_fit <- bl_fit$trajectory_var %||% "GAR_trajectory"
tab_dir_fit <- file.path(unit, "Tables")
dir.create(tab_dir_fit, recursive = TRUE, showWarnings = FALSE)
ctx$results$competing_models_123 <- list(table = .competing_fit_models_16(
  data_fit, time_var_fit, event_col_fit, exp_q_fit,
  as.integer(bl_fit$primary_cause %||% 1L)[1L],
  file.path(tab_dir_fit, paste0("Table_Models_123_", idx_fit, "_quartile_CRRT.csv")),
  horizons = horizons_fit, covs_by_model = covs_fit, ctx = ctx, bl = bl_fit
))
ctx$results$competing_models_123_trajectory <- list(table = .competing_fit_models_16(
  data_fit, time_var_fit, event_col_fit, exp_t_fit,
  as.integer(bl_fit$primary_cause %||% 1L)[1L],
  file.path(tab_dir_fit, paste0("Table_Models_123_", idx_fit, "_trajectory_CRRT.csv")),
  horizons = horizons_fit, covs_by_model = covs_fit, ctx = ctx, bl = bl_fit
))
ctx <- block_competing_models_123_death(ctx)

message("=== competing_baseline_quartile / trajectory / flowchart ===")
ctx <- block_competing_baseline_quartile(ctx)
ctx <- block_competing_baseline_trajectory(ctx)
ctx <- tryCatch(block_competing_flowchart(ctx), error = function(e) {
  message("flowchart warn: ", conditionMessage(e)); ctx
})
message("=== competing_supp_tables ===")
ctx <- block_competing_supp_tables(ctx)
message("=== competing_pub_export ===")
ctx <- block_competing_pub_export(ctx)

# 写 Methods（含术语/MICE/RCS/极端值）
competing_write_methods_md(
  file.path(unit, "Tables", "..", "Methods_statistical_analysis.md") |>
    normalizePath(mustWork = FALSE),
  exposure = "GAR",
  primary_event = "CRRT",
  competing_event = "death",
  horizon_days = 28L,
  database = "MIMIC"
)
# unit 根 Methods
competing_write_methods_md(
  file.path(unit, "Methods_statistical_analysis.md"),
  exposure = "GAR", primary_event = "CRRT", competing_event = "death",
  horizon_days = 28L, database = "MIMIC"
)
if (dir.exists(file.path(unit, "summary_results"))) {
  competing_write_methods_md(
    file.path(unit, "summary_results", "Methods_statistical_analysis.md"),
    exposure = "GAR", primary_event = "CRRT", competing_event = "death",
    horizon_days = 28L, database = "MIMIC"
  )
}

# finalize unit summary_results（含 Table5/6 + Data/项目信息）
if (exists("competing_finalize_unit_summary_results", mode = "function")) {
  tryCatch(
    competing_finalize_unit_summary_results(
      unit_root = unit, config = config, summary_dirname = "summary_results"
    ),
    error = function(e) message("finalize unit summary warn: ", conditionMessage(e))
  )
}

# 镜像到 summary_results_new
message("=== mirror → summary_results_new ===")
dir.create(sum_new, recursive = TRUE, showWarnings = FALSE)
src_sum <- file.path(unit, "summary_results")
if (!dir.exists(src_sum)) src_sum <- unit
for (sub in c("Figures", "Tables")) {
  s <- file.path(src_sum, sub)
  d <- file.path(sum_new, sub)
  if (dir.exists(d)) unlink(d, recursive = TRUE)
  if (dir.exists(s)) {
    dir.create(dirname(d), recursive = TRUE, showWarnings = FALSE)
    file.copy(s, sum_new, recursive = TRUE, overwrite = TRUE)
  }
}
# 若 Tables 在 unit 根
if (!length(list.files(file.path(sum_new, "Tables"), pattern = "\\.xlsx$"))) {
  dir.create(file.path(sum_new, "Tables"), recursive = TRUE, showWarnings = FALSE)
  file.copy(
    list.files(file.path(unit, "Tables"), pattern = "\\.xlsx$", full.names = TRUE),
    file.path(sum_new, "Tables"),
    overwrite = TRUE
  )
}
if (!length(list.files(file.path(sum_new, "Figures"), pattern = "\\.pdf$", recursive = TRUE))) {
  dir.create(file.path(sum_new, "Figures"), recursive = TRUE, showWarnings = FALSE)
  file.copy(
    list.files(file.path(unit, "Figures"), pattern = "Figure", full.names = TRUE),
    file.path(sum_new, "Figures"),
    overwrite = TRUE, recursive = TRUE
  )
}
file.copy(
  file.path(unit, "Methods_statistical_analysis.md"),
  file.path(sum_new, "Methods_statistical_analysis.md"),
  overwrite = TRUE
)
ver <- file.path(unit, "summary_results", "Methods_software_versions.txt")
if (!file.exists(ver)) ver <- file.path(src_sum, "Methods_software_versions.txt")
if (file.exists(ver)) {
  file.copy(ver, file.path(sum_new, "Methods_software_versions.txt"), overwrite = TRUE)
}
# 保留中期 PDF / 项目信息 / Data
mid <- list.files(sum_new, pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE)
if (!length(mid)) {
  mid0 <- list.files(file.path(unit, "summary_results"), pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE)
  if (length(mid0)) file.copy(mid0[[1L]], sum_new, overwrite = TRUE)
}
if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  pub_delivery_ensure_project_assets(sum_new, project_root = proj)
}
# MIMIC-only：Data 仅 mimic
if (dir.exists(file.path(sum_new, "Data"))) {
  for (extra in c("eicu", "ext_hirid_amsterdam")) {
    p <- file.path(sum_new, "Data", extra)
    if (dir.exists(p)) unlink(p, recursive = TRUE)
  }
}
if (exists("pub_figure_ensure_formats", mode = "function")) {
  try(pub_figure_ensure_formats(file.path(sum_new, "Figures"), config = config), silent = TRUE)
}
if (exists("pub_prune_delivery_root", mode = "function")) {
  pub_prune_delivery_root(sum_new, keep_raster = FALSE)
}

message("DONE unit=", unit)
message("DONE sum_new=", sum_new)
message("Tables:\n", paste(sort(list.files(file.path(sum_new, "Tables"), pattern = "\\.xlsx$")), collapse = "\n"))
