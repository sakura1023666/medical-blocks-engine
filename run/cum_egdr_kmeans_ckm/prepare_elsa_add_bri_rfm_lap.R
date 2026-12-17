#!/usr/bin/env Rscript
# 薄入口：向 ELSA 骨质疏松 cum×k-means 宽表追加 BRI / RFM / LAP 双波列
# 方法本体：R/literature_ckm_cum_egdr.R → ckm_elsa_append_dualwave_bri_rfm_lap()
# 公式对齐 Blocks/00_index/01block_index.R（LAP 女截距=58；禁止再抄 /tmp 版 WC−85）
# 用法:
#   Rscript run/cum_egdr_kmeans_ckm/prepare_elsa_add_bri_rfm_lap.R

suppressPackageStartupMessages({
  if (!requireNamespace("data.table", quietly = TRUE)) stop("需要 data.table")
})

.root <- {
  cand <- c(
    getwd(),
    Sys.getenv("MEDICAL_BLOCKS_ROOT", ""),
    "/mnt/e/01block/01Block-new-Final"
  )
  hit <- cand[nzchar(cand) & file.exists(file.path(cand, "R/literature_ckm_cum_egdr.R"))]
  if (!length(hit)) stop("找不到仓库根（R/literature_ckm_cum_egdr.R）")
  normalizePath(hit[[1L]], winslash = "/", mustWork = TRUE)
}
source(file.path(.root, "R/literature_ckm_cum_egdr.R"), local = FALSE)

.block_result_root <- {
  if (dir.exists("/mnt/g/02block_result")) "/mnt/g/02block_result"
  else if (dir.exists("G:/02block_result")) "G:/02block_result"
  else Sys.getenv("BLOCK_RESULT_ROOT", "/mnt/g/02block_result")
}
proj <- file.path(.block_result_root, "10_osteoporosis", "cum_egdr_kmeans_41654871")
data_dir <- file.path(proj, "data")
wide_path <- file.path(data_dir, "elsa_cum_kmeans_analysis_wide.csv")
rep_dir <- file.path(proj, "reports")
dir.create(rep_dir, recursive = TRUE, showWarnings = FALSE)

wide <- ckm_elsa_append_dualwave_bri_rfm_lap(
  wide_path = wide_path,
  baseline_w4 = file.path(data_dir, "D01_baseline_ELSA4_2008_0813.RData"),
  baseline_w6 = file.path(data_dir, "D01_baseline_ELSA6_2012_0813.RData"),
  cum_mult = 4,
  pool_csv = file.path(rep_dir, "elsa_only_dualwave_index_pool.csv")
)

message(sprintf(
  "已写入 %s；BRI dual=%d RFM dual=%d LAP dual=%d；nrow=%d ncol=%d",
  wide_path,
  sum(is.finite(wide$BRI_t1) & is.finite(wide$BRI_t2)),
  sum(is.finite(wide$RFM_t1) & is.finite(wide$RFM_t2)),
  sum(is.finite(wide$LAP_t1) & is.finite(wide$LAP_t2)),
  nrow(wide), ncol(wide)
))
