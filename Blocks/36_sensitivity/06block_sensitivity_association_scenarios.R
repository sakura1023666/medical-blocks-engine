###############################################################################
#  sensitivity_association_scenarios — 关联层预声明敏感性（筛选子集 / 换结局 / 加协变量）
#
#  register_block: "sensitivity_association_scenarios"
#  方法目录: Blocks/36_sensitivity/
#  典型位置: 主关联表之后；禁止课题目录再写一套敏感性 glm/lm
#
#  config$sensitivity_association_scenarios = list(
#    enable = TRUE,
#    scenarios = list(
#      list(name = "Label sensitivity", model = "logistic",
#           outcome = "Y", exposure = "X", covariates = c("Age", "Sex")),
#      list(name = "Age restricted", model = "linear",
#           outcome = "Score", exposure = "X", covariates = c("Sex"),
#           filter = "Age >= 75")
#    ),
#    table_filename = "Table. Sensitivity analyses.xlsx"
#  )
###############################################################################

.sas06_fmt_p <- function(p) {
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  if (!is.finite(p)) return("")
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  sprintf("%.3f", p)
}
.sas06_fmt_est <- function(x, d = 3L) {
  if (!is.finite(x)) return("NE")
  sprintf(paste0("%.", d, "f"), x)
}

block_sensitivity_association_scenarios <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$sensitivity_association_scenarios %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data)) stop("sensitivity_association_scenarios: 无数据", call. = FALSE)
  rows <- list()
  for (sc in bl$scenarios %||% list()) {
    dd <- data
    flt <- as.character(sc$filter %||% "")[1L]
    if (nzchar(flt)) {
      keep <- tryCatch(eval(parse(text = flt), envir = dd), error = function(e) NULL)
      if (is.null(keep)) next
      dd <- dd[which(keep), , drop = FALSE]
    }
    y <- as.character(sc$outcome %||% "")[1L]
    x <- as.character(sc$exposure %||% "")[1L]
    cov <- as.character(sc$covariates %||% character(0))
    cov <- setdiff(cov[cov %in% names(dd)], c(y, x))
    if (!all(c(y, x) %in% names(dd))) next
    use <- unique(c(y, x, cov))
    dd <- dd[stats::complete.cases(dd[, use, drop = FALSE]), , drop = FALSE]
    rhs <- paste(c(x, cov), collapse = " + ")
    model <- as.character(sc$model %||% "linear")[1L]
    fit <- if (identical(model, "logistic")) {
      tryCatch(stats::glm(stats::as.formula(paste(y, "~", rhs)), data = dd, family = stats::binomial()),
               error = function(e) NULL)
    } else {
      tryCatch(stats::lm(stats::as.formula(paste(y, "~", rhs)), data = dd), error = function(e) NULL)
    }
    if (is.null(fit)) next
    sm <- summary(fit)$coefficients
    if (!x %in% rownames(sm)) next
    b <- sm[x, 1]; se <- sm[x, 2]; p <- sm[x, 4]
    est <- if (identical(model, "logistic")) exp(b) else b
    lo <- if (identical(model, "logistic")) exp(b - 1.96 * se) else (b - 1.96 * se)
    hi <- if (identical(model, "logistic")) exp(b + 1.96 * se) else (b + 1.96 * se)
    rows[[length(rows) + 1L]] <- data.frame(
      Analysis = as.character(sc$name %||% "")[1L],
      Exposure = gsub("_", " ", x, fixed = TRUE),
      N = nrow(dd),
      Estimate = .sas06_fmt_est(est),
      `95% CI` = sprintf("(%.3f, %.3f)", lo, hi),
      P = .sas06_fmt_p(p),
      Note = as.character(sc$note %||% paste(model, "adjusted"))[1L],
      stringsAsFactors = FALSE, check.names = FALSE
    )
  }
  tab <- if (length(rows)) do.call(rbind, rows) else data.frame()
  ctx$results$sensitivity_association_scenarios <- tab
  out_dir <- cfg$project$output_dir %||% "."
  fn <- bl$table_filename %||% "Table_sensitivity_association.xlsx"
  fp <- file.path(out_dir, "Tables", fn)
  dir.create(dirname(fp), recursive = TRUE, showWarnings = FALSE)
  if (nrow(tab) && exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = fp, title = sub("\\.xlsx$", "", fn), df_body = tab,
      footnotes = c(
        "Prespecified association-layer sensitivity scenarios.",
        "Logistic rows report OR; linear rows report unstandardized beta."
      )
    )
  }
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block(
    "sensitivity_association_scenarios",
    block_sensitivity_association_scenarios,
    description = "Prespecified association-layer sensitivity scenarios"
  )
}
