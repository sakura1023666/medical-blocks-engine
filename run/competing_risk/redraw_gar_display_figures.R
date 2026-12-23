#!/usr/bin/env Rscript
# GAR 分析侧展示返工：只重出 Figure 1–9，不重写 Tables 数值。
# 落盘目标：summary_results_new/【success】GAR
# 用法：Rscript run/competing_risk/redraw_gar_display_figures.R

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

stopifnot(dir.exists(unit), file.exists(cfg_path), dir.exists(engine), dir.exists(sum_new))

source(file.path(engine, "R/utils.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_fit.R"), local = FALSE)
source(file.path(engine, "R/competing_supp_xlsx.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub.R"), local = FALSE)
source(file.path(engine, "R/competing_risk_pub_finalize.R"), local = FALSE)
source(file.path(engine, "R/pub_delivery_prune.R"), local = FALSE)
source(file.path(engine, "R/pub_xlsx_surgical.R"), local = FALSE)
source(file.path(engine, "R/pub_figure_export.R"), local = FALSE)
register_block <- function(...) invisible(NULL)
source(file.path(engine, "Blocks/47_competing_risk/14block_competing_baseline_quartile.R"), local = FALSE)
source(file.path(engine, "Blocks/47_competing_risk/15block_competing_baseline_trajectory.R"), local = FALSE)
source(file.path(engine, "Blocks/47_competing_risk/17block_competing_flowchart.R"), local = FALSE)
source(file.path(engine, "Blocks/47_competing_risk/18block_competing_pub_export.R"), local = FALSE)

sys.source(cfg_path, envir = environment())
stopifnot(exists("config") && is.list(config))
config$project$root <- engine
config$project$output_dir <- unit
config$competing_risk$index_var <- "GAR"
config$competing_risk$exposure_var <- "GAR_quartile"
config$competing_risk$trajectory_var <- "GAR_trajectory"
config$competing$write_unit_summary_results <- FALSE
config <- competing_apply_lai_pub_digits(config)
config$competing_flowchart$baseline_label <-
  "Adult patients with AKI in MIMIC-IV from the competing-risk ICU baseline extract"

ck_dir <- file.path(unit, "checkpoints")
cand <- c(
  file.path(ck_dir, "competing_pub_export.rds"),
  file.path(ck_dir, "step22_competing_pub_export.rds")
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
ctx$output_dir_figures <- file.path(unit, "Figures")
# 表写到临时目录，禁止覆盖已定稿 Tables 数值
tmp_tab <- tempfile("gar_redraw_tables_")
dir.create(tmp_tab, recursive = TRUE, showWarnings = FALSE)
ctx$output_dir_tables <- tmp_tab
ctx$output_dir <- unit
message("Loaded checkpoint: ", cand[[1L]])

# ---- Figure 1 ----
counts_csv <- file.path(sum_new, "Data/derived/Table_Flowchart_Counts_GAR.csv")
if (!file.exists(counts_csv)) {
  counts_csv <- file.path(unit, "Tables", "Table_Flowchart_Counts_GAR.csv")
}
if (!file.exists(counts_csv)) {
  counts_csv <- file.path(
    proj, "MIMIC/by_unit/GAR/step23_competing_cox_sensitivity/Tables/Table_Flowchart_Counts_GAR.csv"
  )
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
    show_title = FALSE,
    baseline_label = as.character(config$competing_flowchart$baseline_label)[1L],
    baseline_n = base_n,
    exclude_items = data.frame(
      label = as.character(excl$label),
      n = as.integer(excl$n),
      stringsAsFactors = FALSE
    ),
    included_n = inc_n,
    included_label_short = "Patients included in this study",
    cross_title = "Cross-sectional analysis",
    cross_groups = stats::setNames(as.integer(cross$n), as.character(cross$label)),
    long_title = "Longitudinal analysis",
    long_groups = stats::setNames(as.integer(longg$n), as.character(longg$label))
  )
} else if (!is.null(ctx$results$competing_flowchart$spec)) {
  spec <- ctx$results$competing_flowchart$spec
  spec$show_title <- FALSE
  spec$baseline_label <- as.character(config$competing_flowchart$baseline_label)[1L]
} else {
  stop("cannot rebuild Fig1: missing flowchart counts CSV and checkpoint spec")
}
fig_dir <- file.path(unit, "Figures")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
raw_pdf <- file.path(fig_dir, "Fig1_Flowchart_raw.pdf")
.competing_flowchart_draw(spec, raw_pdf, title = spec$title)
file.copy(raw_pdf, file.path(fig_dir, "Figure 1-MIMIC. Flowchart of patient selection.pdf"), overwrite = TRUE)
message("Fig1 written")

message("=== redraw Figure 2–9 via competing_pub_export (tables → temp) ===")
ctx <- block_competing_pub_export(ctx)
unlink(tmp_tab, recursive = TRUE)

# Fig1 再盖一次，避免 pub_export 清根目录后 pdf/ 残留旧图
file.copy(raw_pdf, file.path(fig_dir, "Figure 1-MIMIC. Flowchart of patient selection.pdf"), overwrite = TRUE)
dir.create(file.path(fig_dir, "pdf"), recursive = TRUE, showWarnings = FALSE)
file.copy(raw_pdf, file.path(fig_dir, "pdf", "Figure 1-MIMIC. Flowchart of patient selection.pdf"), overwrite = TRUE)

message("=== copy figures → summary_results_new (strip -MIMIC) ===")
sum_fig <- file.path(sum_new, "Figures")
sum_pdf <- file.path(sum_fig, "pdf")
dir.create(sum_pdf, recursive = TRUE, showWarnings = FALSE)
src_pdfs <- list.files(fig_dir, pattern = "^Figure [0-9]+-MIMIC\\..*\\.pdf$", full.names = TRUE)
if (length(src_pdfs) < 9L) {
  src_pdfs <- list.files(file.path(fig_dir, "pdf"), pattern = "^Figure [0-9]+-MIMIC\\..*\\.pdf$", full.names = TRUE)
}
if (length(src_pdfs) < 9L) stop("expected 9 unit PDFs, got ", length(src_pdfs))
# 清 summary 根目录散落 PDF，只留 pdf/
old_root_pdf <- list.files(sum_fig, pattern = "^Figure .*\\.pdf$", full.names = TRUE)
if (length(old_root_pdf)) unlink(old_root_pdf)
for (f in src_pdfs) {
  dest_bn <- sub("^(Figure [0-9]+)-MIMIC\\. ", "\\1. ", basename(f))
  file.copy(f, file.path(sum_pdf, dest_bn), overwrite = TRUE)
}

if (exists("export_pub_figures", mode = "function")) {
  export_pub_figures(
    sum_fig,
    meta = list(
      exposure = "GAR",
      outcome = "CRRT / death",
      databases = "MIMIC",
      combined = FALSE,
      n = 7187L
    ),
    config = config
  )
}
# export 后再盖 Fig1，防止旧 pdf 被较新根目录规则误留
file.copy(raw_pdf, file.path(sum_pdf, "Figure 1. Flowchart of patient selection.pdf"), overwrite = TRUE)

if (exists("competing_write_pub_image_information", mode = "function")) {
  competing_write_pub_image_information(
    sum_new, exposure = "GAR", primary = "CRRT",
    competing_ev = "death", n_analytic = 7187L, database = "MIMIC"
  )
}

.upgrade_xlsx_labels <- function(path) {
  if (!file.exists(path) || !requireNamespace("openxlsx", quietly = TRUE)) {
    stop("missing table: ", path)
  }
  cur <- openxlsx::read.xlsx(path, colNames = FALSE, skipEmptyRows = FALSE)
  labs <- as.character(cur[[1L]])
  new_labs <- vapply(labs, .competing_baseline_upgrade_row_label, character(1))
  hit <- which(!is.na(labs) & labs != new_labs)
  if (!length(hit)) {
    message("labels already upgraded: ", basename(path))
    return(invisible(0L))
  }
  edits <- data.frame(row = as.integer(hit), col = 1L, value = new_labs[hit], stringsAsFactors = FALSE)
  pub_xlsx_edit_cells(path, edits)
  ver <- pub_xlsx_verify(path)
  if (!isTRUE(ver$readable) || !identical(as.integer(ver$corrupt_cells), 0L)) {
    stop("xlsx verify failed: ", path)
  }
  message("upgraded ", length(hit), " labels: ", basename(path))
  invisible(length(hit))
}

message("=== surgical Table 1/3 labels (summary + unit copies) ===")
label_paths <- c(
  file.path(sum_new, "Tables", "Table 1. Baseline characteristics by GAR quartile.xlsx"),
  file.path(sum_new, "Tables", "Table 3. Baseline characteristics by GAR trajectory.xlsx"),
  file.path(unit, "Tables", "Table 1-MIMIC. Baseline characteristics by GAR quartile.xlsx"),
  file.path(unit, "Tables", "Table 3-MIMIC. Baseline characteristics by GAR trajectory.xlsx"),
  file.path(unit, "summary_results", "Tables", "Table 1. Baseline characteristics by GAR quartile.xlsx"),
  file.path(unit, "summary_results", "Tables", "Table 3. Baseline characteristics by GAR trajectory.xlsx")
)
for (p in label_paths) {
  if (file.exists(p)) .upgrade_xlsx_labels(p)
}

if (exists("pub_prune_delivery_root", mode = "function")) {
  pub_prune_delivery_root(sum_new, keep_raster = FALSE)
}

message("DONE sum_new=", sum_new)
message("Figures pdf:\n", paste(sort(list.files(sum_pdf, pattern = "\\.pdf$")), collapse = "\n"))
