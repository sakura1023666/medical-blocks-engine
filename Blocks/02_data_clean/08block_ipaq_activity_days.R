###############################################################################
#  ipaq_activity_days — IPAQ 短表活动天数（文本选项 → 0；「每周 N 天」→ N）
#
#  register_block: "ipaq_activity_days"
#  典型位置: data_clean / 问卷导入之后、中介之前
#
#  config$ipaq_activity_days = list(
#    enable = TRUE,
#    vig_raw = "IPAQ_vig_raw",
#    mod_raw = "IPAQ_mod_raw",
#    walk_raw = "IPAQ_walk_raw",
#    missing_as_zero = TRUE,
#    write_to = c("cleaned", "imputed", "raw")
#  )
###############################################################################

ipaq_parse_activity_days <- function(v) {
  if (is.null(v) || !length(v)) return(NA_real_)
  if (is.numeric(v) && length(v) == 1L) {
    if (!is.finite(v)) return(NA_real_)
    return(as.numeric(v))
  }
  s <- trimws(as.character(v)[1L])
  if (!nzchar(s) || s %in% c("/", "NA", "na", "未", "不确定", "不知道/不确定")) {
    return(NA_real_)
  }
  zero_tok <- c("无相关体育活动", "无适量体育活动", "没有步行", "无", "0", "0.0")
  if (s %in% zero_tok) return(0)
  m <- regmatches(s, regexec("每周\\s*([0-9]+)\\s*天", s))[[1L]]
  if (length(m) >= 2L) return(as.numeric(m[2L]))
  m2 <- regmatches(s, regexec("^([0-9]+(?:\\.[0-9]+)?)", s))[[1L]]
  if (length(m2) >= 2L) return(as.numeric(m2[2L]))
  NA_real_
}

block_ipaq_activity_days <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$ipaq_activity_days %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  slots <- bl$write_to %||% c("cleaned", "imputed", "raw")
  miss0 <- isTRUE(bl$missing_as_zero %||% TRUE)
  parse_col <- function(df, raw, dest) {
    if (!raw %in% names(df)) return(df)
    days <- vapply(df[[raw]], ipaq_parse_activity_days, numeric(1))
    if (miss0) days[is.na(days)] <- 0
    df[[dest]] <- days
    df
  }
  for (slot in slots) {
    df <- ctx$data[[slot]]
    if (is.null(df) || !is.data.frame(df)) next
    df <- parse_col(df, bl$vig_raw %||% "IPAQ_vig_raw", "IPAQ_vig_days")
    df <- parse_col(df, bl$mod_raw %||% "IPAQ_mod_raw", "IPAQ_mod_days")
    df <- parse_col(df, bl$walk_raw %||% "IPAQ_walk_raw", "IPAQ_walk_days")
    if (all(c("IPAQ_vig_days", "IPAQ_mod_days", "IPAQ_walk_days") %in% names(df))) {
      df$IPAQ_total_days <- df$IPAQ_vig_days + df$IPAQ_mod_days + df$IPAQ_walk_days
      df$IPAQ_mod_walk_days <- df$IPAQ_mod_days + df$IPAQ_walk_days
    }
    ctx$data[[slot]] <- df
  }
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block(
    "ipaq_activity_days",
    block_ipaq_activity_days,
    description = "Parse IPAQ short-form activity days from free text"
  )
}
