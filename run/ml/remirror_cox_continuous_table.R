#!/usr/bin/env Rscript
# 薄封装：按终选特征从 horizon/step 目录选型 Cox continuous 表 → 交付路径
# 用法见 docs/reuse/2026-12-15-crc-ml-cox-continuous-remirror-reuse-map.md
#
# Rscript run/ml/remirror_cox_continuous_table.R \
#   --from-root .../rerun_horizon36 \
#   --to ".../summary_results/Tables/Table S11....xlsx" \
#   --features CA199,LMR,LYM,Tumor_Size_cm \
#   --forbid Age,NLR \
#   --title "Table S11. Cox regression for ML continuous features (36-month sensitivity)"

args <- commandArgs(trailingOnly = TRUE)
`%||%` <- function(a, b) if (!is.null(a)) a else b
.get <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) return(default)
  args[[i + 1L]]
}
.split_csv <- function(x) {
  x <- as.character(x %||% "")[1L]
  if (!nzchar(x)) return(character(0))
  trimws(unlist(strsplit(x, ",", fixed = TRUE)))
}

engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(engine) || !dir.exists(file.path(engine, "R"))) {
  engine <- "/mnt/e/01block/01Block-new-Final"
  if (!dir.exists(file.path(engine, "R"))) engine <- "E:/01block/01Block-new-Final"
}
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
setwd(engine)
source("R/pub_xlsx_surgical.R", local = FALSE)
source("R/ml_cox_continuous_pub.R", local = FALSE)

from_root <- .get("--from-root")
to_path <- .get("--to")
features <- .split_csv(.get("--features", ""))
forbid <- .split_csv(.get("--forbid", ""))
title <- .get("--title", NULL)

if (!nzchar(from_root %||% "") || !nzchar(to_path %||% "")) {
  stop("需要 --from-root 与 --to", call. = FALSE)
}

res <- ml_remirror_cox_continuous_table(
  from_root = from_root,
  to_path = to_path,
  expected_features = features,
  forbid_features = forbid,
  title = title
)
message("OK from=", res$from, " -> ", res$to)
