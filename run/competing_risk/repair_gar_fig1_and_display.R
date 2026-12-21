#!/usr/bin/env Rscript
# GAR：修复 Figure 1 裁边、基线展示名、死亡率脚注、亚组 n(%)、死亡森林脚注与 Fig6 图例顺序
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

stopifnot(dir.exists(unit), file.exists(cfg_path), dir.exists(engine))

source(file.path(engine, "R/utils.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_fit.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_xlsx.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub_finalize.R"), local = FALSE)
source(file.path(engine, "R/pub_delivery_prune.R"), local = FALSE)
source(file.path(engine, "R/pub_xlsx_surgical.R"), local = FALSE)
source(file.path(engine, "R/pub_figure_export.R"), local = FALSE)
register_block <- function(...) invisible(NULL)
source(file.path(engine, "Blocks/55_competing_risk_full/14block_competing_baseline_quartile.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/15block_competing_baseline_trajectory.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/17block_competing_flowchart.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/18block_competing_pub_export.R"), local = FALSE)
source(file.path(engine, "Blocks/55_competing_risk_full/19block_competing_supp_tables.R"), local = FALSE)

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
  file.path(ck_dir, "competing_supp_tables.rds")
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

.edit_last_note <- function(path, transform) {
  if (!file.exists(path) || !requireNamespace("openxlsx", quietly = TRUE)) return(FALSE)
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

message("=== baseline tables (Troponin T labels + mortality footnote) ===")
ctx <- block_competing_baseline_quartile(ctx)
ctx <- block_competing_baseline_trajectory(ctx)

message("=== Figure 1 flowchart redraw ===")
# 旧 checkpoint 可能只有早期 steps_draw，不含 Lai 版 spec；优先用已核验的纳排 CSV
counts_csv <- file.path(
  proj, "MIMIC/by_unit/GAR/step23_competing_cox_sensitivity/Tables/Table_Flowchart_Counts_GAR.csv"
)
if (!file.exists(counts_csv)) {
  counts_csv <- file.path(unit, "Tables", "Table_Flowchart_Counts_GAR.csv")
}
if (file.exists(counts_csv)) {
  steps <- utils::read.csv(counts_csv, stringsAsFactors = FALSE)
  excl <- steps[steps$kind == "exclude", , drop = FALSE]
  cross <- steps[steps$kind == "cross_quartile", , drop = FALSE]
  longg <- steps[steps$kind == "long_trajectory", , drop = FALSE]
  base_n <- as.integer(steps$n[steps$kind == "include"][1L])
  inc_n <- as.integer(steps$n[steps$kind == "include"][2L])
  spec <- list(
    title = "Figure 1. Flowchart of patient selection",
    baseline_label = as.character(
      (config$competing_flowchart %||% list())$baseline_label %||%
        "Adult patients with AKI in MIMIC-IV from the CRRT competing-risk ICU baseline extract"
    )[1L],
    baseline_n = base_n,
    exclude_items = data.frame(
      label = as.character(excl$label),
      n = as.integer(excl$n),
      stringsAsFactors = FALSE
    ),
    included_n = inc_n,
    cross_title = as.character((config$competing_flowchart %||% list())$cross_title %||% "Cross-sectional analysis")[1L],
    cross_groups = stats::setNames(as.integer(cross$n), as.character(cross$label)),
    long_title = as.character((config$competing_flowchart %||% list())$long_title %||% "Longitudinal analysis")[1L],
    long_groups = stats::setNames(as.integer(longg$n), as.character(longg$label))
  )
} else if (!is.null(ctx$results$competing_flowchart$spec)) {
  spec <- ctx$results$competing_flowchart$spec
  spec$title <- "Figure 1. Flowchart of patient selection"
} else {
  stop("cannot rebuild Fig1: missing flowchart counts CSV and checkpoint spec")
}
fig_dir <- file.path(unit, "Figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
raw_pdf <- file.path(fig_dir, "Fig1_Flowchart_raw.pdf")
pub_pdf <- file.path(fig_dir, "Figure 1-MIMIC. Flowchart of patient selection.pdf")
.competing_flowchart_draw(spec, raw_pdf, title = spec$title)
file.copy(raw_pdf, pub_pdf, overwrite = TRUE)
dir.create(file.path(fig_dir, "pdf"), recursive = TRUE, showWarnings = FALSE)
file.copy(raw_pdf, file.path(fig_dir, "pdf", "Figure 1-MIMIC. Flowchart of patient selection.pdf"), overwrite = TRUE)
message("Fig1 written: ", pub_pdf)

message("=== redraw forests + Fig6 via competing_pub_export (preserve Fig1) ===")
# pub_export 会从 Fig1_Flowchart_raw 再拷一次 Figure 1；已用新图覆盖 raw
ctx <- block_competing_pub_export(ctx)

message("=== rebuild supplementary S1–S5 (n(%) + Handle n digits) ===")
ctx <- block_competing_supp_tables(ctx)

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

# 再保一次 Fig1（pub_export / ensure_formats 可能复写）
file.copy(raw_pdf, pub_pdf, overwrite = TRUE)
file.copy(raw_pdf, file.path(fig_dir, "pdf", "Figure 1-MIMIC. Flowchart of patient selection.pdf"), overwrite = TRUE)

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
bak_dir <- tempfile("gar_fig1_keep_")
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

# 最终再覆盖交付 Fig1，避免 finalize 拷到旧图
sum_fig1 <- file.path(sum_new, "Figures", "pdf", "Figure 1. Flowchart of patient selection.pdf")
if (file.exists(raw_pdf)) {
  dir.create(dirname(sum_fig1), recursive = TRUE, showWarnings = FALSE)
  file.copy(raw_pdf, sum_fig1, overwrite = TRUE)
  file.copy(raw_pdf, file.path(sum_new, "Figures", "Figure 1. Flowchart of patient selection.pdf"), overwrite = TRUE)
}

if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  pub_delivery_ensure_project_assets(sum_new, project_root = proj)
}
if (dir.exists(file.path(sum_new, "Data"))) {
  for (extra in c("eicu", "ext_hirid_amsterdam")) {
    p <- file.path(sum_new, "Data", extra)
    if (dir.exists(p)) unlink(p, recursive = TRUE)
  }
}
if (exists("export_pub_figures", mode = "function")) {
  try(
    export_pub_figures(
      file.path(sum_new, "Figures"),
      meta = list(
        exposure = "GAR",
        outcome = "CRRT / death",
        databases = "MIMIC",
        combined = FALSE,
        n = 7187L
      ),
      config = config
    ),
    silent = TRUE
  )
} else if (exists("pub_figure_ensure_formats", mode = "function")) {
  try(pub_figure_ensure_formats(file.path(sum_new, "Figures"), config = config), silent = TRUE)
}
if (exists("competing_write_pub_image_information", mode = "function")) {
  try(
    competing_write_pub_image_information(
      sum_new, exposure = "GAR", primary = "CRRT",
      competing_ev = "death", n_analytic = 7187L, database = "MIMIC"
    ),
    silent = TRUE
  )
}
# ensure_formats 后再盖一次 Fig1
if (file.exists(raw_pdf) && file.exists(sum_fig1)) {
  file.copy(raw_pdf, sum_fig1, overwrite = TRUE)
}
if (exists("pub_prune_delivery_root", mode = "function")) {
  pub_prune_delivery_root(sum_new, keep_raster = FALSE)
}

message("DONE sum_new=", sum_new)
message("ROOT: ", paste(sort(list.files(sum_new)), collapse = " | "))
message("Tables:\n", paste(sort(list.files(file.path(sum_new, "Tables"), pattern = "\\.xlsx$")), collapse = "\n"))
message("Figures pdf:\n", paste(sort(list.files(file.path(sum_new, "Figures", "pdf"), pattern = "\\.pdf$")), collapse = "\n"))
