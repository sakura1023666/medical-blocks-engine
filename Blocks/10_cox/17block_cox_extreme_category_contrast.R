###############################################################################
#  cox_extreme_category_contrast — 极端类别 vs 参照的二分子集 Cox
#
#  register_block: "cox_extreme_category_contrast"
#  用途: 主分析为多分类时，补充「仅保留参照 + 低于/等于切点者」的对比。
#  子集 ≠ 多分类型样本，数值不必与主表一致。
#
#  纯函数:
#    cox_extreme_category_subset(d, hours_col, cut, ref_lo, ref_hi,
#                                out_col = "expo_ext", ref_level = "ref",
#                                low_prefix = "<")
#
#  睡眠示例: cut=5 或 6；ref=[7,9)；保留 hours<cut 与 [7,9)。
#
#  config$cox_extreme_category_contrast = list(
#    hours_var = "Sleep_hours",
#    cuts = c(5, 6),
#    ref_lo = 7, ref_hi = 9,
#    time_var = "futime_years", event_var = "fustatus",
#    models = list(
#      Model1 = character(0),
#      Model2 = c("Age", "Gender"),
#      Model3 = c("Age", "Gender", "BMI")
#    )
#  )
###############################################################################

cox_extreme_category_subset <- function(d, hours_col, cut, ref_lo = 7, ref_hi = 9,
                                        out_col = "expo_ext",
                                        ref_level = "ref",
                                        low_level = NULL) {
  d <- as.data.frame(d)
  h <- suppressWarnings(as.numeric(d[[hours_col]]))
  cut <- as.numeric(cut)[1L]
  if (is.null(low_level) || !nzchar(low_level)) low_level <- sprintf("<%g", cut)
  g <- rep(NA_character_, length(h))
  g[is.finite(h) & h >= ref_lo & h < ref_hi] <- ref_level
  g[is.finite(h) & h < cut] <- low_level
  d[[out_col]] <- factor(g, levels = c(ref_level, low_level))
  d <- d[!is.na(d[[out_col]]), , drop = FALSE]
  attr(d, "contrast") <- sprintf("%s vs [%g,%g)", low_level, ref_lo, ref_hi)
  attr(d, "cut") <- cut
  d
}

block_cox_extreme_category_contrast <- function(ctx, ...) {
  bl <- ctx$config$cox_extreme_category_contrast %||% list()
  d0 <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(d0)) stop("cox_extreme_category_contrast: 无数据", call. = FALSE)
  if (!requireNamespace("survival", quietly = TRUE)) stop("请安装 survival", call. = FALSE)
  hours_var <- as.character(bl$hours_var %||% "Sleep_hours")[1L]
  time_var <- as.character(bl$time_var %||% "futime_years")[1L]
  event_var <- as.character(bl$event_var %||% "fustatus")[1L]
  cuts <- as.numeric(bl$cuts %||% c(5, 6))
  ref_lo <- as.numeric(bl$ref_lo %||% 7)[1L]
  ref_hi <- as.numeric(bl$ref_hi %||% 9)[1L]
  models <- bl$models %||% list(Model1 = character(0))
  rows <- list()
  for (cut in cuts) {
    dd <- cox_extreme_category_subset(d0, hours_var, cut, ref_lo, ref_hi)
    for (md in names(models)) {
      covs <- as.character(models[[md]] %||% character(0))
      rhs <- paste(c("expo_ext", covs), collapse = " + ")
      need <- unique(c(time_var, event_var, "expo_ext", covs))
      d <- dd[stats::complete.cases(dd[, intersect(need, names(dd)), drop = FALSE]) &
                is.finite(dd[[time_var]]) & dd[[time_var]] > 0, , drop = FALSE]
      if (!nrow(d) || length(unique(d$expo_ext)) < 2L) next
      fml <- stats::as.formula(paste0("survival::Surv(", time_var, ", ", event_var, ") ~ ", rhs))
      fit <- tryCatch(survival::coxph(fml, data = d, ties = "efron"), error = function(e) NULL)
      if (is.null(fit)) next
      s <- summary(fit)
      hit <- grepl("^expo_ext", rownames(s$conf.int))
      if (!any(hit)) next
      i <- which(hit)[1L]
      rows[[length(rows) + 1L]] <- data.frame(
        contrast = attr(dd, "contrast"),
        model = md,
        n = nrow(d),
        deaths = sum(d[[event_var]] == 1L, na.rm = TRUE),
        HR = round(s$conf.int[i, "exp(coef)"], 3),
        lo = round(s$conf.int[i, "lower .95"], 3),
        hi = round(s$conf.int[i, "upper .95"], 3),
        p = signif(s$coefficients[i, "Pr(>|z|)"], 3),
        stringsAsFactors = FALSE
      )
    }
  }
  tab <- if (length(rows)) do.call(rbind, rows) else data.frame()
  out <- file.path(ctx$config$project$output_dir %||% "Output", "Tables",
                   "Table_Cox_extreme_category_contrast.csv")
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(tab, out, row.names = FALSE)
  ctx$results$cox_extreme_category_contrast <- list(table = tab, path = out)
  cli::cli_alert_success("极端类别对比 Cox 完成（{nrow(tab)} 行）")
  ctx
}

register_block(
  "cox_extreme_category_contrast",
  block_cox_extreme_category_contrast,
  "极端类别 vs 参照 Cox"
)
