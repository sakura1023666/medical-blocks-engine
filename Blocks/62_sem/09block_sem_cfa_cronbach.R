###############################################################################
#  sem_cfa_cronbach — 多因子 CFA 拟合比较 + 分量表 Cronbach α
#
#  register_block: "sem_cfa_cronbach"
#  方法目录: Blocks/62_sem/
#  典型位置: 问卷计分之后、关联/中介之前
#
#  config$sem_cfa_cronbach = list(
#    enable = TRUE,
#    item_cols = paste0("Q", 1:24),
#    models = list(
#      six = "F1 =~ Q1 + Q2\nF2 =~ Q3 + Q4",
#      five = "F1 =~ Q1 + Q2 + Q3"
#    ),
#    model_labels = c(six = "Six-factor", five = "Five-factor"),
#    subscales = list(ScaleA = c("Q1", "Q2")),
#    estimator = "MLR",
#    table_filename = "Table S. CFA and Cronbach alpha.xlsx"
#  )
###############################################################################

.cfa_fmt_p <- function(p) {
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  if (!is.finite(p)) return("")
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  sprintf("%.3f", p)
}

.cfa_fmt_est <- function(x, d = 3L) {
  if (!is.finite(x)) return("NE")
  sprintf(paste0("%.", d, "f"), x)
}

block_sem_cfa_cronbach <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$sem_cfa_cronbach %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  if (!requireNamespace("lavaan", quietly = TRUE)) {
    stop("sem_cfa_cronbach: 需要 lavaan", call. = FALSE)
  }
  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data)) stop("sem_cfa_cronbach: 无数据", call. = FALSE)
  items <- as.character(bl$item_cols %||% character(0))
  items <- items[items %in% names(data)]
  if (length(items) < 3L) stop("sem_cfa_cronbach: item_cols 不足", call. = FALSE)
  d_cfa <- data[stats::complete.cases(data[, items, drop = FALSE]), , drop = FALSE]
  models <- bl$models %||% list()
  labels <- bl$model_labels %||% names(models)
  est <- as.character(bl$estimator %||% "MLR")[1L]

  fit_one <- function(model) {
    fit <- tryCatch(
      lavaan::cfa(model, data = d_cfa, std.lv = TRUE, estimator = est, check.lv.names = FALSE),
      error = function(e) NULL
    )
    if (is.null(fit)) return(NULL)
    fm <- tryCatch(
      lavaan::fitMeasures(fit, c(
        "chisq", "df", "pvalue", "cfi", "tli", "rmsea", "rmsea.ci.lower",
        "rmsea.ci.upper", "srmr", "aic", "bic"
      )),
      error = function(e) NULL
    )
    list(fit = fit, fm = fm)
  }

  fmt_fit <- function(obj) {
    if (is.null(obj) || is.null(obj$fm)) return("Model did not converge")
    fm <- obj$fm
    sprintf(
      "N=%d; chi-square=%s (df=%s, P=%s); CFI=%s; TLI=%s; RMSEA=%s (%s, %s); SRMR=%s; AIC=%s; BIC=%s",
      nrow(d_cfa),
      .cfa_fmt_est(unname(fm["chisq"]), 2),
      as.character(as.integer(unname(fm["df"]))),
      .cfa_fmt_p(unname(fm["pvalue"])),
      .cfa_fmt_est(unname(fm["cfi"])),
      .cfa_fmt_est(unname(fm["tli"])),
      .cfa_fmt_est(unname(fm["rmsea"])),
      .cfa_fmt_est(unname(fm["rmsea.ci.lower"])),
      .cfa_fmt_est(unname(fm["rmsea.ci.upper"])),
      .cfa_fmt_est(unname(fm["srmr"])),
      .cfa_fmt_est(unname(fm["aic"]), 1),
      .cfa_fmt_est(unname(fm["bic"]), 1)
    )
  }

  rows <- list()
  fits <- list()
  nms <- names(models)
  if (is.null(nms) || !length(nms)) nms <- paste0("model", seq_along(models))
  for (i in seq_along(models)) {
    nm <- nms[[i]]
    fits[[nm]] <- fit_one(models[[i]])
    lab <- if (!is.null(labels) && nm %in% names(labels)) labels[[nm]] else nm
    rows[[length(rows) + 1L]] <- data.frame(
      Block = "CFA model comparison",
      Item = as.character(lab)[1L],
      Value = fmt_fit(fits[[nm]]),
      stringsAsFactors = FALSE
    )
  }

  subscales <- bl$subscales %||% list()
  if (length(subscales) && requireNamespace("psych", quietly = TRUE)) {
    for (nm in names(subscales)) {
      qs <- as.character(subscales[[nm]])
      qs <- qs[qs %in% names(d_cfa)]
      a <- tryCatch(psych::alpha(d_cfa[, qs, drop = FALSE], check.keys = FALSE), error = function(e) NULL)
      mu <- mean(rowMeans(d_cfa[, qs, drop = FALSE], na.rm = TRUE), na.rm = TRUE)
      sdv <- stats::sd(rowMeans(d_cfa[, qs, drop = FALSE], na.rm = TRUE), na.rm = TRUE)
      rows[[length(rows) + 1L]] <- data.frame(
        Block = "Cronbach alpha",
        Item = gsub("_", " ", nm, fixed = TRUE),
        Value = sprintf(
          "Items %s; alpha=%s; mean (SD)=%s (%s)",
          paste(qs, collapse = ", "),
          if (is.null(a)) "NE" else .cfa_fmt_est(a$total$raw_alpha),
          .cfa_fmt_est(mu), .cfa_fmt_est(sdv)
        ),
        stringsAsFactors = FALSE
      )
    }
  }

  tab <- do.call(rbind, rows)
  ctx$results$sem_cfa_cronbach <- list(table = tab, fits = fits, n = nrow(d_cfa))

  out_dir <- cfg$project$output_dir %||% "."
  fn <- bl$table_filename %||% "Table_CFA_Cronbach.xlsx"
  fp <- file.path(out_dir, "Tables", fn)
  dir.create(dirname(fp), recursive = TRUE, showWarnings = FALSE)
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = fp,
      title = sub("\\.xlsx$", "", fn),
      df_body = tab,
      footnotes = c(
        sprintf("CFA complete item rows n = %d. Estimator = %s.", nrow(d_cfa), est),
        "Cronbach alpha computed per subscale on complete item rows."
      )
    )
  }
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block(
    "sem_cfa_cronbach",
    block_sem_cfa_cronbach,
    description = "Multi-factor CFA comparison and subscale Cronbach alpha"
  )
}
