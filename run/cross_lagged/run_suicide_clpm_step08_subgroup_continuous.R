#!/usr/bin/env Rscript
# step08 continuous — subgroup forest with Index as continuous (OR per 1-point).
# Does NOT overwrite step08_subgroup (Q4 vs Q1). Writes to step08_subgroup_continuous.
# Age cutoff is 18 (cohort age 1–29).
#
#   CROSS_LAGGED_STUDY_ROOT=... Rscript run/cross_lagged/run_suicide_clpm_step08_subgroup_continuous.R

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
  else normalizePath(getwd(), winslash = "/")
}
script_path <- .init_script_dir()
if (basename(script_path) == "cross_lagged" && basename(dirname(script_path)) == "run") {
  engine_root <- normalizePath(file.path(script_path, "..", ".."), winslash = "/")
} else {
  engine_root <- normalizePath(Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd()), winslash = "/")
}
setwd(engine_root)

study_root <- Sys.getenv("CROSS_LAGGED_STUDY_ROOT", unset = "")
if (!nzchar(study_root)) stop("Set CROSS_LAGGED_STUDY_ROOT", call. = FALSE)
study_root <- normalizePath(study_root, winslash = "/", mustWork = TRUE)
Sys.setenv(CROSS_LAGGED_STUDY_ROOT = study_root, MEDICAL_BLOCKS_ROOT = engine_root)

source(file.path(engine_root, "R/utils.R"), local = FALSE)
source(file.path(engine_root, "R/pub_figure_export.R"), local = FALSE)
source(file.path(engine_root, "run/cross_lagged/suicide_clpm_step_sci_tables.R"), local = FALSE)
if (!exists("register_block", mode = "function")) {
  register_block <- function(...) invisible(NULL)
}
source(file.path(engine_root, "Blocks/18_subgroup/05block_subgroup_incidence_continuous.R"), local = FALSE)

.cfg_env <- new.env(parent = globalenv())
sys.source(file.path(study_root, "config_suicide_clpm.R"), envir = .cfg_env)
config <- .cfg_env$config
if (exists("pipeline_apply_pub_digits", mode = "function")) pipeline_apply_pub_digits(config)
options(pipeline.database_name = "Outpatient")

y_col <- "C-SSRS ideation, 1st"
y_safe <- "CSSRS_1st"
exposures <- c("HAMD-17 total, Index", "HAMA-14 total, Index")
safe_index <- c("HAMD-17 total, Index" = "HAMD17_Index", "HAMA-14 total, Index" = "HAMA14_Index")
rename_sub <- c(
  "Family history" = "Family_history",
  "First Episode" = "First_Episode",
  "Ever hospitalized" = "Ever_hospitalized",
  "Current medication" = "Current_medication"
)
# Age is numeric; continuous block requires factor/character — use Age_Group
# (created inside the block from Age with age_cutoff).
subgroup_vars <- c(
  "Age_Group", "Sex", "Education", "Marriage", "Smoke",
  "Family_history", "First_Episode", "Ever_hospitalized",
  "Current_medication", "Moodstaberlizers", "BZDs"
)

# Separate folder — never touch step08_subgroup
step_dir <- file.path(study_root, "step08_subgroup_continuous")
tab_dir <- file.path(step_dir, "Tables")
fig_dir <- file.path(step_dir, "Figures")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

e <- new.env(parent = emptyenv())
load(file.path(study_root, "step02_imputation/dabiao.RData"), envir = e)
df <- e$dabiao
if (!y_col %in% names(df)) stop("Missing outcome", call. = FALSE)
if (is.character(df[[y_col]]) || is.factor(df[[y_col]])) {
  lab <- trimws(as.character(df[[y_col]]))
  df[[y_col]] <- as.integer(lab %in% c("1", "Yes", "yes", "YES", "A", "是"))
}
df[[y_col]] <- as.integer(df[[y_col]])
if (nrow(df) != 643L) stop("Expected N=643, got ", nrow(df), call. = FALSE)
df[[y_safe]] <- df[[y_col]]
for (i in names(rename_sub)) {
  if (i %in% names(df)) names(df)[names(df) == i] <- unname(rename_sub[[i]])
}
for (i in names(safe_index)) df[[safe_index[[i]]]] <- as.numeric(df[[i]])

config$incidence$outcome_var <- y_safe
config$data$outcome_column <- y_safe
config$project$disease <- "C-SSRS ideation at 1st"
config$project$analysis_group <- "1"
config$project$reference_group <- "0"
config$subgroup$var_source <- "required"
config$subgroup$required_subgroup_vars <- subgroup_vars
config$subgroup$age_cutoff <- 18L
config$subgroup$level_order <- list(Age_Group = c("< 18", "\u2265 18"))
config$subgroup$index_exposure <- "continuous"
config$subgroup$export_table <- TRUE
# Continuous per-point OR: keep all strata (no Q4/Q1 exclude_levels)
config$subgroup$exclude_levels <- NULL
# Tight OR-scale axis so per-point CI bars read longer.
# HAMD Fig2: [0.9, 1.4]; HAMA Fig3: [0.9, 1.3]
config$subgroup$forest_arrow_lab <- c("OR < 1", "OR > 1")
config$subgroup$forest_xlim_continuous <- c(0.9, 1.4)
config$subgroup$forest_xlim <- c(0.9, 1.4)
config$subgroup$forest_xlim_fixed <- TRUE
config$subgroup$forest_x_trans <- "none"
config$subgroup$forest_ref_line <- 1
config$subgroup$forest_ticks_at <- c(0.9, 1.0, 1.1, 1.2, 1.3, 1.4)
config$subgroup$forest_tick_pad_mult <- 1.0
.xlim_by_exposure <- list(
  "HAMD-17 total, Index" = list(xlim = c(0.9, 1.4), ticks = c(0.9, 1.0, 1.1, 1.2, 1.3, 1.4)),
  "HAMA-14 total, Index" = list(xlim = c(0.9, 1.3), ticks = c(0.9, 1.0, 1.1, 1.2, 1.3))
)

.write_readme <- function(path) {
  writeLines(c(
    "step08_subgroup_continuous",
    "",
    "Continuous-index subgroup forests (OR per 1-point of Index HAMD-17 / HAMA-14).",
    "Forest x-axis: HAMD [0.9, 1.4]; HAMA [0.9, 1.3]; forest_xlim_fixed (no tick pad).",
    "Does not replace step08_subgroup (Q4 vs Q1).",
    "Analytic N = 643 outpatient; C-SSRS ideation = item 2 at 1st.",
    "Age cutoff = 18.",
    paste0("Generated: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"))
  ), path)
}
.write_readme(file.path(step_dir, "README.txt"))

if (!exists("subgroup_prepare_forest_plot_df", mode = "function") ||
    !exists("subgroup_render_forest_figure", mode = "function")) {
  source(file.path(engine_root, "R/subgroup_forest_plot.R"), local = FALSE)
}

# Fresh figures each run (do not accumulate drafts)
unlink(list.files(fig_dir, pattern = "\\.(pdf|png|tiff)$", full.names = TRUE, recursive = TRUE))

for (x in exposures) {
  x_safe <- unname(safe_index[[x]])
  config$logistic$index_var <- x_safe
  config$incidence$index_var <- x_safe
  config$prediction$index_vars <- x_safe
  short <- if (grepl("^HAMD", x)) "HAMD-17" else "HAMA-14"
  ax <- .xlim_by_exposure[[x]]
  if (!is.null(ax)) {
    config$subgroup$forest_xlim <- ax$xlim
    config$subgroup$forest_xlim_continuous <- ax$xlim
    config$subgroup$forest_ticks_at <- ax$ticks
  }
  fig_cap <- paste0("Subgroup Forest analyses of ", x, " (continuous, OR per 1-point)")
  config$subgroup$figure_caption <- fig_cap
  config$subgroup$table_filename <- paste0(
    "Table. Subgroup analysis of ", short, " total, Index continuous.xlsx"
  )
  config$subgroup$table_title <- paste0(
    "Subgroup analysis of ", x, " for C-SSRS ideation at 1st (OR per 1-point)"
  )
  ctx <- list(
    config = config,
    data = list(imputed = df),
    results = list(),
    output_dir = step_dir,
    output_dir_tables = tab_dir,
    output_dir_figures = fig_dir,
    current_block = "subgroup_incidence_continuous"
  )
  ctx <- block_subgroup_incidence_continuous(ctx)
  if (is.null(ctx$results$subgroup)) stop("Subgroup failed for ", x, call. = FALSE)
  message("[step08 continuous] ", x, " vars: ", paste(ctx$results$subgroup_vars_used, collapse = ", "))

  # Drop the block's default OR-scale draft figure(s); keep only the log(OR) redraw below
  draft_pat <- paste0("Subgroup analyses of ", gsub("_", " ", x_safe, fixed = TRUE))
  drafts <- list.files(fig_dir, pattern = "\\.pdf$", full.names = TRUE, recursive = TRUE)
  drafts <- drafts[grepl(draft_pat, basename(drafts), fixed = TRUE)]
  if (length(drafts)) {
    unlink(drafts)
    message("[step08 continuous] removed ", length(drafts), " draft OR-scale figure(s)")
  }

  # Redraw on OR scale with tight fixed xlim [0.9, 1.4] (longer CI bars)
  res_or <- ctx$results$subgroup
  plot_df <- subgroup_prepare_forest_plot_df(res_or, "OR")
  if (is.null(plot_df)) stop("Forest prepare failed for ", x, call. = FALSE)
  sub_cfg_plot <- config$subgroup
  subgroup_render_forest_figure(
    ctx, plot_df, ctx$results$subgroup_vars_used, sub_cfg_plot,
    fig_caption = fig_cap,
    effect_sym = "OR",
    arrow_lab = c("OR < 1", "OR > 1")
  )
  message(
    "[step08 continuous] redrawn OR axis [",
    paste(config$subgroup$forest_xlim, collapse = ", "),
    "] for ", x
  )
}
suicide_clpm_flush_sci_tables()

# Keep only final redrawn forests; normalize to Figure 2 / Figure 3
final_pdfs <- list.files(fig_dir, pattern = "Subgroup Forest analyses.*\\.pdf$",
                         full.names = TRUE, recursive = TRUE)
other_pdfs <- setdiff(
  list.files(fig_dir, pattern = "\\.pdf$", full.names = TRUE, recursive = TRUE),
  final_pdfs
)
if (length(other_pdfs)) unlink(other_pdfs)
final_pdfs <- sort(final_pdfs)
if (length(final_pdfs) >= 1L) {
  dest1 <- file.path(dirname(final_pdfs[[1L]]),
    "Figure 2-Outpatient. Subgroup Forest analyses of HAMD-17 total, Index (continuous).pdf")
  if (!identical(normalizePath(final_pdfs[[1L]], mustWork = FALSE),
                 normalizePath(dest1, mustWork = FALSE))) {
    if (file.exists(dest1)) file.remove(dest1)
    file.rename(final_pdfs[[1L]], dest1)
  }
}
if (length(final_pdfs) >= 2L) {
  dest2 <- file.path(dirname(final_pdfs[[2L]]),
    "Figure 3-Outpatient. Subgroup Forest analyses of HAMA-14 total, Index (continuous).pdf")
  src2 <- if (file.exists(final_pdfs[[2L]])) final_pdfs[[2L]] else {
    list.files(dirname(dest2), pattern = "HAMA-14.*Forest analyses.*\\.pdf$", full.names = TRUE)[1L]
  }
  if (nzchar(src2 %||% "") && file.exists(src2) &&
      !identical(normalizePath(src2, mustWork = FALSE),
                 normalizePath(dest2, mustWork = FALSE))) {
    if (file.exists(dest2)) file.remove(dest2)
    file.rename(src2, dest2)
  }
}

export_pub_figures(fig_dir, meta = list(
  exposure = "HAMD-17 total, Index and HAMA-14 total, Index (continuous)",
  outcome = "C-SSRS ideation at 1st",
  outcome_column = y_col,
  grouping = "continuous OR per 1-point; forest axis OR [0.9, 1.4]",
  n_by_db = c(Outpatient = nrow(df)),
  n_total = nrow(df),
  combined = FALSE,
  databases = "Outpatient",
  tables_dir = tab_dir
), config = config, purge = TRUE)
st <- pub_figure_formats_status(fig_dir)
if (length(st$bad_dpi)) stop("DPI below 600: ", paste(st$bad_dpi, collapse = ", "), call. = FALSE)

# Guard: original Q4 folder untouched
orig <- file.path(study_root, "step08_subgroup")
if (!dir.exists(orig)) warning("Original step08_subgroup missing (unexpected)")
message("[step08 continuous] DONE ", step_dir)
message("[step08 continuous] Original Q4 folder preserved: ", orig)
