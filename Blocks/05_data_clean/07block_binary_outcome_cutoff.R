###############################################################################
#  binary_outcome_cutoff — 连续量表按预设切点生成 0/1 结局列
#
#  register_block: "binary_outcome_cutoff"
#  典型位置: psychometrics_scale_score / data_clean 之后、imputation 之前
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$cleaned %||% ctx$data$raw
#
#  binary_outcome_cutoff = list(
#    enable = TRUE,
#    source_var = "Score",          # 连续源列
#    cuts = list(
#      list(name = "Y_primary", cutoff = 19, direction = "lt"),  # score < cutoff → 1
#      list(name = "Y_sens",    cutoff = 16, direction = "lt")
#    ),
#    write_to = c("cleaned", "imputed", "raw")
#  )
###############################################################################

block_binary_outcome_cutoff <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$binary_outcome_cutoff %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)

  src <- as.character(bl$source_var %||% "")[1L]
  cuts <- bl$cuts %||% list()
  if (!nzchar(src) || !length(cuts)) {
    stop("binary_outcome_cutoff: 需要 source_var 与 cuts", call. = FALSE)
  }

  .apply <- function(df) {
    if (is.null(df) || !is.data.frame(df) || !src %in% names(df)) return(df)
    x <- suppressWarnings(as.numeric(df[[src]]))
    for (cu in cuts) {
      nm <- as.character(cu$name %||% "")[1L]
      cutv <- suppressWarnings(as.numeric(cu$cutoff %||% NA_real_))[1L]
      dir <- tolower(as.character(cu$direction %||% "lt")[1L])
      if (!nzchar(nm) || !is.finite(cutv)) next
      y <- rep(NA_integer_, length(x))
      ok <- is.finite(x)
      y[ok] <- as.integer(
        switch(dir,
          lt = x[ok] < cutv,
          le = x[ok] <= cutv,
          gt = x[ok] > cutv,
          ge = x[ok] >= cutv,
          x[ok] < cutv
        )
      )
      df[[nm]] <- y
    }
    df
  }

  slots <- as.character(bl$write_to %||% c("cleaned", "imputed", "raw"))
  n_ok <- 0L
  for (slot in unique(slots)) {
    df <- ctx$data[[slot]]
    if (is.null(df) || !is.data.frame(df)) next
    ctx$data[[slot]] <- .apply(df)
    n_ok <- n_ok + 1L
  }
  if (!n_ok) stop("binary_outcome_cutoff: 无可用数据槽", call. = FALSE)

  ctx$results$binary_outcome_cutoff <- list(source_var = src, cuts = cuts)
  cli::cli_alert_success("binary_outcome_cutoff: {src} → {length(cuts)} 个 0/1 列")
  ctx
}

register_block(
  "binary_outcome_cutoff",
  block_binary_outcome_cutoff,
  "连续量表按切点生成二分类结局"
)
