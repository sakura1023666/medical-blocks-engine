###############################################################################
#  trajectory_value_transform.R — JLCM 指标变换与发表图回变换
#
#  发现集 JLCM 可对单指标做 log1p（如 AHF eGFR）。外验 predictClass、
#  dynpred newdata 必须用同一变换。发表轨迹 / 动态预测纵轴回变换到原单位。
###############################################################################

if (!exists("%||%", mode = "function")) {
  `%||%` <- function(a, b) if (!is.null(a)) a else b
}

trajectory_resolve_value_transform <- function(config, index) {
  cfg <- config %||% list()
  ix <- as.character(index %||% "")[1L]
  by <- cfg$trajectory_jlcm$value_transform_by_index %||% list()
  if (is.list(by) && nzchar(ix) && !is.null(by[[ix]])) {
    method <- tolower(as.character(by[[ix]])[1L])
    if (nzchar(method)) return(method)
  }
  tolower(as.character(cfg$trajectory_jlcm$value_transform %||% "none")[1L])
}

trajectory_apply_index_transform <- function(x, config, index) {
  method <- trajectory_resolve_value_transform(config, index)
  x <- suppressWarnings(as.numeric(x))
  if (identical(method, "log1p")) return(log1p(pmax(x, 0)))
  x
}

#' 图面显示：若数值仍停在 log1p 模型尺度，则回到原单位
trajectory_backtransform_for_display <- function(x, config, index) {
  method <- trajectory_resolve_value_transform(config, index)
  x <- suppressWarnings(as.numeric(x))
  if (!identical(method, "log1p")) return(x)
  ok <- is.finite(x)
  if (!any(ok)) return(x)
  # 已是原单位（eGFR 日常 > 8）时不再 expm1，避免二次回变换
  if (as.numeric(stats::quantile(x[ok], 0.95, names = FALSE)) >= 8) return(x)
  out <- x
  out[ok] <- expm1(x[ok])
  out
}

trajectory_ensure_value_transform <- function() {
  if (exists("trajectory_apply_index_transform", mode = "function")) {
    return(invisible(TRUE))
  }
  cand <- c(
    file.path(getwd(), "R", "trajectory_value_transform.R"),
    file.path(Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""), "R", "trajectory_value_transform.R")
  )
  hit <- cand[file.exists(cand)][1L]
  if (!is.na(hit) && nzchar(hit)) source(hit, local = FALSE)
  invisible(exists("trajectory_apply_index_transform", mode = "function"))
}
