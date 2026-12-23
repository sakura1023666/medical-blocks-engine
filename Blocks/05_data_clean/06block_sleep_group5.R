###############################################################################
#  sleep_group5 — 睡眠时长五分类（互斥；参照 [7, 9) h）
#
#  register_block: "sleep_group5"
#  典型流水线: 纳排后、Cox / KM / 亚组之前
#
#  切点（小时）: <5 | [5,6) | [6,7) | [7,9) | >=9
#  内部水平码 "7-8" 保持与历史 Cox 项名兼容；展示标签为 "7-<9 h"。
#
#  纯函数（课题可直接调用，不必走 pipeline）:
#    sleep_group5(hours, ref_first = TRUE)
#    sleep_group5_labels()
#    sleep_group5_apply_dbs(dbs, hours_col = "Sleep_hours", out_col = "Sleep_Group")
#
#  config$sleep_group5 = list(
#    hours_var = "Sleep_hours",
#    out_var   = "Sleep_Group",
#    ref_first = TRUE
#  )
###############################################################################

sleep_group5_levels_cox <- c("7-8", "<5", "5-6", "6-7", ">=9")
sleep_group5_levels_display <- c("<5", "5-6", "6-7", "7-8", ">=9")
sleep_group5_labels <- function() {
  c("<5" = "<5 h", "5-6" = "5-6 h", "6-7" = "6-7 h", "7-8" = "7-<9 h", ">=9" = ">=9 h")
}

sleep_group5 <- function(hours, ref_first = TRUE) {
  h <- suppressWarnings(as.numeric(hours))
  g <- ifelse(
    !is.finite(h), NA_character_,
    ifelse(h < 5, "<5",
           ifelse(h < 6, "5-6",
                  ifelse(h < 7, "6-7",
                         ifelse(h < 9, "7-8", ">=9"))))
  )
  lev <- if (isTRUE(ref_first)) sleep_group5_levels_cox else sleep_group5_levels_display
  factor(g, levels = lev)
}

sleep_group5_apply_dbs <- function(dbs, hours_col = "Sleep_hours", out_col = "Sleep_Group",
                                   ref_first = TRUE) {
  out <- dbs
  for (nm in names(out)) {
    d <- as.data.frame(out[[nm]])
    if (!hours_col %in% names(d)) next
    d[[out_col]] <- sleep_group5(d[[hours_col]], ref_first = ref_first)
    out[[nm]] <- d
  }
  out
}

block_sleep_group5 <- function(ctx, ...) {
  bl <- ctx$config$sleep_group5 %||% list()
  hours_var <- as.character(bl$hours_var %||% "Sleep_hours")[1L]
  out_var <- as.character(bl$out_var %||% "Sleep_Group")[1L]
  ref_first <- isTRUE(bl$ref_first %||% TRUE)
  d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(d) || !hours_var %in% names(d)) {
    cli::cli_alert_warning("sleep_group5: 无数据或缺少 {hours_var}，跳过")
    return(ctx)
  }
  d[[out_var]] <- sleep_group5(d[[hours_var]], ref_first = ref_first)
  ctx$data$imputed <- d
  if (!is.null(ctx$data$cleaned)) ctx$data$cleaned[[out_var]] <- d[[out_var]]
  if (!is.null(ctx$data$raw)) ctx$data$raw[[out_var]] <- d[[out_var]]
  ctx$results$sleep_group5 <- list(
    hours_var = hours_var, out_var = out_var,
    labels = sleep_group5_labels(), n = sum(!is.na(d[[out_var]]))
  )
  cli::cli_alert_success("sleep_group5: 已写 {out_var}")
  ctx
}

register_block("sleep_group5", block_sleep_group5, "睡眠时长五分类")
