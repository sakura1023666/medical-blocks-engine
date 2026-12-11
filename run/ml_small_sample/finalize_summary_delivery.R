#!/usr/bin/env Rscript
# 小样本 ML / 单 summary_results 发表收口（引擎入口）
#
#   Rscript run/ml_small_sample/finalize_summary_delivery.R \
#     --summary ".../all_vars_ml/summary_results" \
#     --project ".../ml_40395549" \
#     --client 绮红 \
#     --midterm-no-date
#
# 展示层：禁下划线 + Times New Roman + pub_digits；
# 交付白名单：Figures/Tables/Methods*/中期PDF/项目信息.md/Data/

args <- commandArgs(trailingOnly = TRUE)
get_opt <- function(flag, default = NULL) {
  hit <- which(args == flag)
  if (!length(hit) || hit[[1]] >= length(args)) return(default)
  i <- hit[[1]] + 1L
  parts <- character(0)
  while (i <= length(args) && !grepl("^--", args[[i]])) {
    parts <- c(parts, args[[i]])
    i <- i + 1L
  }
  if (!length(parts)) return(default)
  paste(parts, collapse = " ")
}
has_flag <- function(flag) flag %in% args

engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(engine) || !dir.exists(file.path(engine, "R"))) {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- sub("^--file=", "", ca[grep("^--file=", ca)])
  if (length(f)) {
    engine <- normalizePath(file.path(dirname(f[[1]]), "..", ".."), winslash = "/", mustWork = FALSE)
  }
}
if (!dir.exists(file.path(engine, "R"))) engine <- "/mnt/e/01block/01Block-new-Final"
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
source(file.path(engine, "R/ml_small_sample_pub_finalize.R"), local = FALSE)

sum_dir <- get_opt("--summary", "")
proj <- get_opt("--project", "")
client <- get_opt("--client", "")
title <- get_opt("--title", "")
no_date <- has_flag("--midterm-no-date") || identical(get_opt("--midterm-no-date", "1"), "1")

if (!nzchar(sum_dir)) stop("需要 --summary <summary_results 目录>", call. = FALSE)
if (!dir.exists(sum_dir)) stop("目录不存在: ", sum_dir, call. = FALSE)
if (!nzchar(proj)) proj <- dirname(sum_dir)

res <- ml_small_sample_pub_finalize(
  summary_root = sum_dir,
  project_root = proj,
  engine_root = engine,
  midterm_client = if (nzchar(client)) client else NULL,
  midterm_no_date = no_date,
  midterm_title = if (nzchar(title)) title else NULL,
  run_structure_qc = !has_flag("--skip-qc"),
  prune = !has_flag("--no-prune"),
  scrub = !has_flag("--no-scrub")
)
message("ml_small_sample_pub_finalize DONE: ", res$summary_root)
