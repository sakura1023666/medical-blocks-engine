###############################################################################
#  cox_ph_schoenfeld — 比例风险假设（Schoenfeld / cox.zph）
#
#  register_block: "cox_ph_schoenfeld"
#  典型流水线: 主 Model 3 Cox 之后；发表附表
#
#  纯函数:
#    cox_ph_schoenfeld_table(fit)           # 需已拟合 coxph
#    cox_ph_schoenfeld_fit(d, rhs, time_var, event_var)
#
#  说明: 诊断常用第一个插补完成集、不加权完整病例；与加权主表可并存。
#
#  config$cox_ph_schoenfeld = list(
#    time_var = "futime_years",
#    event_var = "fustatus",
#    rhs = "Sleep_Group + Age + Gender",
#    table_name = "Table_PH_schoenfeld.csv"
#  )
###############################################################################

cox_ph_schoenfeld_table <- function(fit) {
  if (is.null(fit)) return(NULL)
  z <- tryCatch(survival::cox.zph(fit), error = function(e) NULL)
  if (is.null(z)) return(NULL)
  tab <- as.data.frame(z$table)
  data.frame(
    Term = rownames(z$table),
    chisq = as.numeric(tab$chisq),
    df = as.numeric(tab$df),
    p = as.numeric(tab$p),
    stringsAsFactors = FALSE
  )
}

cox_ph_schoenfeld_fit <- function(d, rhs, time_var = "futime_years", event_var = "fustatus") {
  d <- as.data.frame(d)
  need <- unique(c(time_var, event_var, all.vars(stats::as.formula(paste("~", rhs)))))
  d <- d[stats::complete.cases(d[, intersect(need, names(d)), drop = FALSE]) &
           is.finite(d[[time_var]]) & d[[time_var]] > 0, , drop = FALSE]
  if (!nrow(d)) return(NULL)
  fml <- stats::as.formula(paste0("survival::Surv(", time_var, ", ", event_var, ") ~ ", rhs))
  fit <- tryCatch(survival::coxph(fml, data = d, ties = "efron"), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  out <- cox_ph_schoenfeld_table(fit)
  if (!is.null(out)) attr(out, "n") <- nrow(d)
  out
}

block_cox_ph_schoenfeld <- function(ctx, ...) {
  bl <- ctx$config$cox_ph_schoenfeld %||% list()
  d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(d)) stop("cox_ph_schoenfeld: 无数据", call. = FALSE)
  if (!requireNamespace("survival", quietly = TRUE)) stop("请安装 survival", call. = FALSE)
  time_var <- as.character(bl$time_var %||% "futime_years")[1L]
  event_var <- as.character(bl$event_var %||% "fustatus")[1L]
  rhs <- as.character(bl$rhs %||% "Sleep_Group")[1L]
  tab <- cox_ph_schoenfeld_fit(d, rhs, time_var, event_var)
  if (is.null(tab)) stop("cox_ph_schoenfeld: cox.zph 失败", call. = FALSE)
  out_name <- as.character(bl$table_name %||% "Table_PH_schoenfeld.csv")[1L]
  out <- file.path(ctx$config$project$output_dir %||% "Output", "Tables", out_name)
  dir.create(dirname(out), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(tab, out, row.names = FALSE)
  ctx$results$cox_ph_schoenfeld <- list(table = tab, path = out, n = attr(tab, "n"))
  cli::cli_alert_success("Schoenfeld PH 表完成")
  ctx
}

register_block("cox_ph_schoenfeld", block_cox_ph_schoenfeld, "Schoenfeld PH 诊断")
