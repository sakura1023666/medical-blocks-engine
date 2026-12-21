###############################################################################
# tj_joint_lit_digits.R
# 联合轨迹发病交付小数位：对齐对标文献表图口径（HR/CI 2 位；基线与逐波描述 2 位
# 保留尾零；P 3 位或 <0.001；C/NRI 3 位；IDI 4 位；AIC/BIC/OCC 1 位；
# Entropy/AvePP 2 位；最小类占比百分数 2 位；功效 1 位或 100%）。
# 发表面禁止编程下划线。本文件只格式化展示字符串，不改模型估计。
###############################################################################

tj_joint_lit_digit_scheme <- function() {
  list(
    hr = 2L,
    p = 3L,
    desc = 2L,
    desc_keep_trailing_zero = TRUE,
    percent = 1L,
    smd = 3L,
    aic_bic = 1L,
    entropy_avepp = 2L,
    occ = 1L,
    min_class_prop_pct = 2L,
    c_stat = 3L,
    nri = 3L,
    idi = 4L,
    power_pct = 1L,
    followup_weeks = 1L
  )
}

tj_joint_fmt_num <- function(x, digits = 2L, keep_trailing_zero = TRUE) {
  x <- suppressWarnings(as.numeric(x)[1L])
  if (!is.finite(x)) return("NA")
  digits <- as.integer(digits)[1L]
  if (!isTRUE(keep_trailing_zero) && x == round(x) && abs(x) >= 100)
    return(format(round(x), scientific = FALSE, trim = TRUE))
  formatC(x, format = "f", digits = digits, flag = "")
}

tj_joint_fmt_hr <- function(hr, lo, hi, digits = NULL) {
  if (is.null(digits)) digits <- tj_joint_lit_digit_scheme()$hr
  hr <- suppressWarnings(as.numeric(hr)[1L])
  lo <- suppressWarnings(as.numeric(lo)[1L])
  hi <- suppressWarnings(as.numeric(hi)[1L])
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi) || hr <= 0 || lo <= 0)
    return("Not estimable")
  # 极宽区间仍报点估计；不作 HR>50 截断，避免主表与森林图口径分裂
  paste0(
    tj_joint_fmt_num(hr, digits, TRUE), " (",
    tj_joint_fmt_num(lo, digits, TRUE), ", ",
    tj_joint_fmt_num(hi, digits, TRUE), ")"
  )
}

tj_joint_fmt_p <- function(p) {
  p <- suppressWarnings(as.numeric(p)[1L])
  if (!is.finite(p)) return("-")
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  sprintf("%.3f", p)
}

tj_joint_fmt_desc_pair <- function(med, q1, q3, digits = NULL) {
  if (is.null(digits)) digits <- tj_joint_lit_digit_scheme()$desc
  paste0(
    tj_joint_fmt_num(med, digits, TRUE), " [",
    tj_joint_fmt_num(q1, digits, TRUE), ", ",
    tj_joint_fmt_num(q3, digits, TRUE), "]"
  )
}

tj_joint_display_label <- function(s) {
  s <- as.character(s)
  if (exists("pipeline_display_label", mode = "function")) {
    out <- tryCatch(pipeline_display_label(s), error = function(e) NULL)
    if (!is.null(out)) s <- out
  }
  gsub("_", " ", s, fixed = TRUE)
}
