###############################################################################
#  sensitivity_admin_horizon_cox — 行政截尾敏感性（随访截于固定年数）
#
#  register_block: "sensitivity_admin_horizon_cox"
#  典型流水线: 主 Cox 之后
#
#  正确行政截尾：time > horizon 时 time=horizon 且 event=0。
#  （禁止只 pmin(time) 而保留晚期死亡为 event=1。）
#
#  纯函数:
#    sens_admin_censor(time, event, horizon_years)
#    sens_admin_horizon_prepare(d, time_var, event_var, horizon_years)
#
#  config$sensitivity_admin_horizon = list(
#    horizon_years = 5,
#    time_var = "futime_years",
#    event_var = "fustatus",
#    rhs = "Sleep_Group + Age + Gender",   # 或缺则用 exposure_var + covs
#    exposure_var = "Sleep_Group",
#    covs = character(0)
#  )
###############################################################################

sens_admin_censor <- function(time, event, horizon_years) {
  t <- suppressWarnings(as.numeric(time))
  e <- as.integer(event)
  h <- as.numeric(horizon_years)[1L]
  if (!is.finite(h) || h <= 0) stop("sens_admin_censor: horizon_years 无效", call. = FALSE)
  late <- is.finite(t) & t > h
  t2 <- pmin(t, h)
  e2 <- e
  e2[late] <- 0L
  list(time = t2, event = e2, n_censored_late = sum(late, na.rm = TRUE))
}

sens_admin_horizon_prepare <- function(d, time_var = "futime_years", event_var = "fustatus",
                                       horizon_years = 5) {
  d <- as.data.frame(d)
  sc <- sens_admin_censor(d[[time_var]], d[[event_var]], horizon_years)
  d[[time_var]] <- sc$time
  d[[event_var]] <- sc$event
  attr(d, "n_censored_late") <- sc$n_censored_late
  d
}

block_sensitivity_admin_horizon_cox <- function(ctx, ...) {
  bl <- ctx$config$sensitivity_admin_horizon %||% list()
  d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(d)) stop("sensitivity_admin_horizon_cox: 无数据", call. = FALSE)
  if (!requireNamespace("survival", quietly = TRUE)) stop("请安装 survival", call. = FALSE)
  time_var <- as.character(bl$time_var %||% "futime_years")[1L]
  event_var <- as.character(bl$event_var %||% "fustatus")[1L]
  h <- as.numeric(bl$horizon_years %||% 5)[1L]
  d2 <- sens_admin_horizon_prepare(d, time_var, event_var, h)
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
  if (is.null(fit)) stop("sensitivity_admin_horizon_cox: Cox 拟合失败", call. = FALSE)
  s <- summary(fit)
  tab <- data.frame(
    term = rownames(s$conf.int),
    HR = round(s$conf.int[, "exp(coef)"], 3),
    lo = round(s$conf.int[, "lower .95"], 3),
    hi = round(s$conf.int[, "upper .95"], 3),
    p = signif(s$coefficients[, "Pr(>|z|)"], 3),
    horizon_years = h,
    n = nrow(d2),
    n_censored_late = as.integer(attr(d2, "n_censored_late") %||% NA_integer_),
    stringsAsFactors = FALSE
  )
  out <- file.path(
    ctx$config$project$output_dir %||% "Output", "Tables",
    sprintf("Table_Sensitivity_admin_%sy_cox.csv", h)
  )
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(tab, out, row.names = FALSE)
  ctx$results$sensitivity_admin_horizon_cox <- list(table = tab, path = out)
  cli::cli_alert_success("行政截尾 {h}y Cox 完成")
  ctx
}

register_block("sensitivity_admin_horizon_cox", block_sensitivity_admin_horizon_cox,
               "行政截尾 Cox 敏感性")
