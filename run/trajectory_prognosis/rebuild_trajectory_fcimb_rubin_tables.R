#!/usr/bin/env Rscript
# 薄 CLI：fcimb Tables S7–S11 Rubin 重导
# 方法在 Blocks/26_trajectory/32block_trajectory_fcimb_rubin_tables.R
#
#   Rscript run/trajectory_prognosis/rebuild_trajectory_fcimb_rubin_tables.R \
#     --proj ... --index WPR

suppressPackageStartupMessages({ options(warn = 1) })
.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)
source("R/utils.R")
source("R/mi_rubin_pool.R")
source("R/trajectory_survival_utils.R")
source("R/trajectory_fcimb_delivery_finalize.R")
source("Blocks/26_trajectory/32block_trajectory_fcimb_rubin_tables.R")

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}

ix <- .get("--index", "WPR")
proj <- .get("--proj", "")
if (!nzchar(proj)) stop("请传 --proj <课题根>", call. = FALSE)
covs_cli <- .get("--covs", "")
covs <- if (nzchar(covs_cli)) trimws(unlist(strsplit(covs_cli, "[,;\\s]+"))) else NULL
cut_days <- as.integer(.get("--cut", "14"))

trajectory_fcimb_rebuild_rubin_tables(
  proj = proj,
  index = ix,
  covariate_vars = covs,
  cut_days = cut_days,
  update_methods = TRUE
)
