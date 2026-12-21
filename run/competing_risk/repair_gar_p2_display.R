#!/usr/bin/env Rscript
# GAR P2：基线 n(%) 千分位、死亡窗口脚注、Fig3 自然立方样条图题、补充表脚注
# 只写 unit / summary_results_new 白名单；中间稿不进客户交付根

args <- commandArgs(trailingOnly = TRUE)
get_opt <- function(flag, default = NULL) {
  hit <- which(args == flag)
  if (!length(hit) || hit[[1]] >= length(args)) return(default)
  args[[hit[[1]] + 1L]]
}

engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine, BLOCK_REPO_ROOT = engine)
proj <- get_opt("--project", "/mnt/g/02block_result/33_AKI/Competing_risk_CRRT_28d")
unit <- get_opt("--unit-root", file.path(proj, "MIMIC/by_unit/\u3010success\u3011GAR"))
cfg_path <- get_opt("--config", file.path(proj, "config_competing_risk_aki_crrt_mimic.R"))
sum_new <- file.path(proj, "summary_results_new/\u3010success\u3011GAR")

stopifnot(dir.exists(unit), file.exists(cfg_path))

source(file.path(engine, "R/utils.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_xlsx.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub_finalize.R"), local = FALSE)
source(file.path(engine, "R/pub_delivery_prune.R"), local = FALSE)
source(file.path(engine, "R/pub_xlsx_surgical.R"), local = FALSE)
register_block <- function(...) invisible(NULL)
source(file.path(engine, "Blocks/55_competing_risk_full/14block_competing_baseline_quartile.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/15block_competing_baseline_trajectory.R"), local = FALSE)

sys.source(cfg_path, envir = environment())
stopifnot(exists("config") && is.list(config))
config$project$root <- engine
config$project$output_dir <- unit
config$competing_risk$index_var <- "GAR"
config$competing_risk$exposure_var <- "GAR_quartile"
config$competing_risk$trajectory_var <- "GAR_trajectory"
config$competing_risk$supp_extreme_trim_quantile <- 0.01
config <- competing_apply_lai_pub_digits(config)

ck_dir <- file.path(unit, "checkpoints")
cand <- c(
  file.path(ck_dir, "competing_pub_export.rds"),
  file.path(ck_dir, "competing_supp_tables.rds"),
  file.path(ck_dir, "competing_baseline_trajectory.rds")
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
ctx$output_dir_tables <- file.path(unit, "Tables")
ctx$output_dir_figures <- file.path(unit, "Figures")
ctx$output_dir <- unit
message("Loaded checkpoint: ", cand[[1L]])

.edit_last_note <- function(path, transform) {
  if (!file.exists(path) || !requireNamespace("openxlsx", quietly = TRUE)) return(FALSE)
  # skipEmptyRows=FALSE：空行也占行号，避免把脚注写到空白行、旧脚注留在下一行
  cur <- openxlsx::read.xlsx(path, colNames = FALSE, skipEmptyRows = FALSE)
  if (!is.data.frame(cur) || !nrow(cur)) return(FALSE)
  txt <- as.character(cur[[1L]])
  hit <- which(nzchar(trimws(txt)) & !is.na(txt))
  if (!length(hit)) return(FALSE)
  row <- hit[[length(hit)]]
  old <- txt[[row]]
  new <- transform(old)
  if (!nzchar(new) || identical(new, old)) return(FALSE)
  pub_xlsx_edit_cells(
    path,
    data.frame(row = as.integer(row), col = 1L, value = new, stringsAsFactors = FALSE)
  )
  TRUE
}

.extra_digits <- paste0(
  " When a confidence interval would collapse to identical rounded bounds, ",
  "when rounding would make an interval appear to include 1 while the unrounded interval does not, ",
  "or when rounding a P value to 3 decimal places would change whether it is below 0.05, ",
  "extra decimal places are shown."
)
.s1_note <- paste0(
  "Footnote: Unadjusted cause-specific Cox within each stratum (event of interest as failure; ",
  "competing events censored). P for interaction from likelihood-ratio test comparing models ",
  "with vs without exposure\u00d7stratum product terms (primary and mortality endpoints). ",
  "Reference level HR blank; NE = not estimable. ",
  "When a confidence interval would collapse to identical rounded bounds, when rounding would make an interval appear to include 1 while the unrounded interval does not, or when rounding a P value to 3 decimal places would change whether it is below 0.05, extra decimal places are shown."
)

message("=== competing_baseline_quartile / trajectory ===")
ctx <- block_competing_baseline_quartile(ctx)
ctx <- block_competing_baseline_trajectory(ctx)

tab_dir <- file.path(unit, "Tables")
.edit_last_note(
  file.path(tab_dir, "Table 5-MIMIC. Fine-Gray association of GAR quartile with CRRT.xlsx"),
  function(old) {
    if (grepl("extra decimal places are shown", old, fixed = TRUE)) old else paste0(old, .extra_digits)
  }
)
.edit_last_note(
  file.path(tab_dir, "Table 6-MIMIC. Fine-Gray association of GAR trajectory with CRRT.xlsx"),
  function(old) {
    if (grepl("extra decimal places are shown", old, fixed = TRUE)) old else paste0(old, .extra_digits)
  }
)
.edit_last_note(
  file.path(tab_dir, "Table S1-MIMIC. Subgroup analysis by quartile.xlsx"),
  function(old) if (grepl("^Footnote:", old)) .s1_note else old
)
.edit_last_note(
  file.path(tab_dir, "Table S4-MIMIC. Subgroup analysis by trajectory.xlsx"),
  function(old) if (grepl("^Footnote:", old)) .s1_note else old
)
.edit_last_note(
  file.path(tab_dir, "Table S3-MIMIC. Competing-risk Cox sensitivity (extremes handled).xlsx"),
  function(old) gsub("primary Table 5/6 exposure estimates", "primary Table 5 exposure estimates", old, fixed = TRUE)
)
.edit_last_note(
  file.path(tab_dir, "Table S5-MIMIC. Cause-specific and competing-risk Cox by trajectory.xlsx"),
  function(old) gsub("primary Table 5/6 exposure estimates", "primary Table 6 exposure estimates", old, fixed = TRUE)
)

message("=== redraw Figure 3 natural cubic spline ===")
data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
bl <- config$competing_risk
covs_m3 <- ctx$results$competing_model_covs$m3 %||% character(0)
fig_roots <- c(file.path(unit, "Figures"), file.path(unit, "Figures", "pdf"))
for (fd in fig_roots) {
  dir.create(fd, recursive = TRUE, showWarnings = FALSE)
  fig3_path <- file.path(
    fd, "Figure 3-MIMIC. Natural cubic spline dose-response of GAR for CRRT and mortality.pdf"
  )
  .competing_pub_rcs_grid(
    data, "GAR",
    bl$time_var %||% "competing_time_28d",
    bl$event_type_col %||% "competing_status_28d",
    as.integer(bl$primary_cause %||% 1L)[1L],
    as.integer(bl$death_cause %||% 2L)[1L],
    as.integer(bl$model_horizons %||% c(7L, 14L, 28L)),
    covs_m3,
    "Figure 3-MIMIC. Natural cubic spline dose-response of GAR",
    fig3_path,
    primary_lab = "CRRT"
  )
  old_fig3 <- list.files(fd, pattern = "^Figure 3-MIMIC\\.", full.names = TRUE)
  old_fig3 <- setdiff(
    normalizePath(old_fig3, mustWork = FALSE),
    normalizePath(fig3_path, mustWork = FALSE)
  )
  if (length(old_fig3)) unlink(old_fig3)
}

competing_write_methods_md(
  file.path(unit, "Methods_statistical_analysis.md"),
  exposure = "GAR", primary_event = "CRRT", competing_event = "death",
  horizon_days = 28L, database = "MIMIC"
)

message("=== finalize unit summary_results ===")
competing_finalize_unit_summary_results(
  unit_root = unit, config = config, summary_dirname = "summary_results"
)

message("=== mirror → summary_results_new ===")
dir.create(sum_new, recursive = TRUE, showWarnings = FALSE)
src_sum <- file.path(unit, "summary_results")
keep_mid <- list.files(sum_new, pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE)
keep_info <- file.path(sum_new, "\u9879\u76ee\u4fe1\u606f.md")
keep_data <- file.path(sum_new, "Data")
bak_dir <- tempfile("gar_p2_keep_")
dir.create(bak_dir, recursive = TRUE, showWarnings = FALSE)
if (length(keep_mid)) file.copy(keep_mid, bak_dir, overwrite = TRUE)
if (file.exists(keep_info)) file.copy(keep_info, bak_dir, overwrite = TRUE)
if (dir.exists(keep_data)) file.copy(keep_data, bak_dir, recursive = TRUE, overwrite = TRUE)

for (sub in c("Figures", "Tables")) {
  d <- file.path(sum_new, sub)
  if (dir.exists(d)) unlink(d, recursive = TRUE)
  s <- file.path(src_sum, sub)
  if (dir.exists(s)) file.copy(s, sum_new, recursive = TRUE, overwrite = TRUE)
}
file.copy(
  file.path(src_sum, "Methods_statistical_analysis.md"),
  file.path(sum_new, "Methods_statistical_analysis.md"),
  overwrite = TRUE
)
ver <- file.path(src_sum, "Methods_software_versions.txt")
if (file.exists(ver)) {
  file.copy(ver, file.path(sum_new, "Methods_software_versions.txt"), overwrite = TRUE)
}
if (dir.exists(file.path(bak_dir, "Data"))) {
  if (dir.exists(keep_data)) unlink(keep_data, recursive = TRUE)
  file.copy(file.path(bak_dir, "Data"), sum_new, recursive = TRUE, overwrite = TRUE)
}
if (file.exists(file.path(bak_dir, "\u9879\u76ee\u4fe1\u606f.md"))) {
  file.copy(file.path(bak_dir, "\u9879\u76ee\u4fe1\u606f.md"), keep_info, overwrite = TRUE)
}
mid_bak <- list.files(bak_dir, pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE)
if (length(mid_bak)) file.copy(mid_bak, sum_new, overwrite = TRUE)
unlink(bak_dir, recursive = TRUE)

if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  pub_delivery_ensure_project_assets(sum_new, project_root = proj)
}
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

message("DONE sum_new=", sum_new)
message("ROOT: ", paste(sort(list.files(sum_new)), collapse = " | "))
message("Tables:\n", paste(sort(list.files(file.path(sum_new, "Tables"), pattern = "\\.xlsx$")), collapse = "\n"))
message("Fig3:\n", paste(list.files(file.path(sum_new, "Figures"), recursive = TRUE, pattern = "Figure 3"), collapse = "\n"))
