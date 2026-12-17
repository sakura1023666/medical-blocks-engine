###############################################################################
# 00common_ckm_helpers — Blocks/76 唯一 helper 入口（非 register_block）
#
# 方法复用铁律：
# - 本目录 `0*block_*.R` 只挂本文件，禁止各块自行 source 分叉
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
    stop("Blocks/76: missing R/literature_ckm_cum_egdr.R under root=", root, call. = FALSE)
  }
  source(lit, local = FALSE)
  if (file.exists(pub)) {
    source(pub, local = FALSE)
  } else {
    warning("Blocks/76: R/cum_egdr_kmeans_pub.R missing; publication helpers unavailable", call. = FALSE)
  }
  invisible(TRUE)
}

.ckm76_load <- function(ctx = NULL, root = NULL) {
  root <- as.character(
    root %||%
      (if (!is.null(ctx)) ctx$config$project$root else NULL) %||%
      getwd()
  )[1L]
  common <- file.path(root, "Blocks/76_cum_egdr_kmeans_ckm_full/00common_ckm_helpers.R")
  if (file.exists(common)) {
    # already in this file when sourced from same dir; re-entry safe
  }
  .ckm76_source_helpers(root)
}
