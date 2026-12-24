###############################################################################
# ckm_block_helpers — 两波累积 / k-means / CMM 方法块唯一 helper 入口（非 register_block）
# 路径: R/ckm_block_helpers.R
#
# 方法复用铁律：
# - 两波累积 / k-means / CMM 方法块只挂本文件，禁止各块自行 source 分叉
# - 跨课题函数仍落在 `R/literature_ckm_cum_egdr.R` + `R/cum_egdr_kmeans_pub.R`
# - 发表定稿 CLI：`run/cum_egdr_kmeans_ckm/rebuild_publication*.R`（薄编排）
# - 禁止在课题 `scripts/`、`/tmp`、`run/.../_archive/` 堆方法逻辑
# - Smoke 展示 Never/Current；森林/Table3 走 08block → pub helpers
# - ELSA BRI/RFM/LAP 双波追加：`ckm_elsa_*` 在 literature（勿在本目录再抄公式）
# - RFM Scheme B：config force_adjust + pub Methods 自动节；类别推断=性别分层
###############################################################################

.ckm76_source_helpers <- function(root = NULL) {
  root <- as.character(root %||% getwd())[1L]
  lit <- file.path(root, "R/literature_ckm_cum_egdr.R")
  pub <- file.path(root, "R/cum_egdr_kmeans_pub.R")
  if (!file.exists(lit)) {
    stop("ckm helpers: missing R/literature_ckm_cum_egdr.R under root=", root, call. = FALSE)
  }
  source(lit, local = FALSE)
  if (file.exists(pub)) {
    source(pub, local = FALSE)
  } else {
    warning("ckm helpers: R/cum_egdr_kmeans_pub.R missing; publication helpers unavailable", call. = FALSE)
  }
  cmm_prof <- file.path(root, "R/cmm_profile.R")
  if (file.exists(cmm_prof)) source(cmm_prof, local = FALSE)
  cmm <- file.path(root, "R/cmm_metsir_fi_cum.R")
  if (file.exists(cmm)) source(cmm, local = FALSE)
  cmm_fig <- file.path(root, "R/cmm_paper_figures.R")
  if (file.exists(cmm_fig)) source(cmm_fig, local = FALSE)
  cmm_tab <- file.path(root, "R/cmm_paper_tables.R")
  if (file.exists(cmm_tab)) source(cmm_tab, local = FALSE)
  cmm_tab <- file.path(root, "R/cmm_paper_tables.R")
  if (file.exists(cmm_tab)) source(cmm_tab, local = FALSE)
  invisible(TRUE)
}

.ckm76_load <- function(ctx = NULL, root = NULL) {
  root <- as.character(
    root %||%
      (if (!is.null(ctx)) ctx$config$project$root else NULL) %||%
      getwd()
  )[1L]
  common <- file.path(root, "R/ckm_block_helpers.R")
  if (file.exists(common)) {
    # already in this file when sourced from same dir; re-entry safe
  }
  .ckm76_source_helpers(root)
}
