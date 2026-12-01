###############################################################################
#  sensitivity_exclude_early_death_cox — 剔除随访早期死亡后重估 Cox
#
#  register_block: "sensitivity_exclude_early_death_cox"
#  典型流水线: 主 Cox 之后（逆因果 / 患病效应敏感性）
#
#  默认剔除 event==1 且 time <= landmark_years 的个体；不重置时间原点。
#
#  纯函数:
#    sens_exclude_early_death(d, time_var, event_var, landmark_years = 1)
#
#  config$sensitivity_exclude_early_death = list(
#    landmark_years = 1,
#    time_var = "futime_years",
#    event_var = "fustatus",
#    rhs = NULL,
#    exposure_var = "Sleep_Group",
#    covs = character(0)
#  )
###############################################################################

sens_exclude_early_death <- function(d, time_var = "futime_years", event_var = "fustatus",
                                     landmark_years = 1) {
  d <- as.data.frame(d)
  t <- suppressWarnings(as.numeric(d[[time_var]]))
  e <- as.integer(d[[event_var]])
  lm <- as.numeric(landmark_years)[1L]
  drop <- !is.na(e) & e == 1L & is.finite(t) & t <= lm
  out <- d[!drop, , drop = FALSE]
  attr(out, "n_dropped_early_death") <- sum(drop, na.rm = TRUE)
  attr(out, "landmark_years") <- lm
  out
}

block_sensitivity_exclude_early_death_cox <- function(ctx, ...) {
  bl <- ctx$config$sensitivity_exclude_early_death %||% list()
  d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(d)) stop("sensitivity_exclude_early_death_cox: 无数据", call. = FALSE)
  if (!requireNamespace("survival", quietly = TRUE)) stop("请安装 survival", call. = FALSE)
  time_var <- as.character(bl$time_var %||% "futime_years")[1L]
  event_var <- as.character(bl$event_var %||% "fustatus")[1L]
  lm <- as.numeric(bl$landmark_years %||% 1)[1L]
  d2 <- sens_exclude_early_death(d, time_var, event_var, lm)
  rhs <- bl$rhs
  if (is.null(rhs) || !nzchar(as.character(rhs)[1L])) {
    expo <- as.character(bl$exposure_var %||% "Sleep_Group")[1L]
    covs <- as.character(bl$covs %||% character(0))
    rhs <- paste(c(expo, covs), collapse = " + ")
  }
  need <- unique(c(time_var, event_var, all.vars(stats::as.formula(paste("~", rhs)))))
  d2 <- d2[stats::complete.cases(d2[, intersect(need, names(d2)), drop = FALSE]) &
             is.finite(d2[[time_var]]) & d2[[time_var]] > 0, , drop = FALSE]
  fml <- stats::as.formula(paste0("survival::Surv(", time_var, ", ", event_var, ") ~ ", rhs))
  fit <- tryCatch(survival::coxph(fml, data = d2, ties = "efron"), error = function(e) NULL)
  if (is.null(fit)) stop("sensitivity_exclude_early_death_cox: Cox 拟合失败", call. = FALSE)
  s <- summary(fit)
  tab <- data.frame(
    term = rownames(s$conf.int),
    HR = round(s$conf.int[, "exp(coef)"], 3),
    lo = round(s$conf.int[, "lower .95"], 3),
    hi = round(s$conf.int[, "upper .95"], 3),
    p = signif(s$coefficients[, "Pr(>|z|)"], 3),
    landmark_years = lm,
    n = nrow(d2),
    deaths = sum(d2[[event_var]] == 1L, na.rm = TRUE),
    n_dropped_early_death = as.integer(attr(d2, "n_dropped_early_death") %||% NA_integer_),
    stringsAsFactors = FALSE
  )
  out <- file.path(
    ctx$config$project$output_dir %||% "Output", "Tables",
    sprintf("Table_Sensitivity_exclude_death_within_%sy_cox.csv", lm)
  )
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(tab, out, row.names = FALSE)
  ctx$results$sensitivity_exclude_early_death_cox <- list(table = tab, path = out)
  cli::cli_alert_success("剔除 {lm}y 内死亡后 Cox 完成")
  ctx
}

register_block(
  "sensitivity_exclude_early_death_cox",
  block_sensitivity_exclude_early_death_cox,
  "剔除早期死亡 Cox 敏感性"
)
