###############################################################################
#  multivariate_linear_continuous — 连续结局线性回归关联表（多模型 + 单暴露）
#
#  register_block: "multivariate_linear_continuous"
#  方法目录: Blocks/07_multivariate/
#
#  config$multivariate_linear_continuous = list(
#    enable = TRUE,
#    outcome = "Score",
#    models = list(
#      list(name = "Model 1", exposures = c("X1", "X2"), covariates = c("Age", "Sex")),
#      list(name = "Model 2", exposures = c("X1", "X2"), covariates = c("Age", "Sex", "BMI"))
#    ),
#    single_exposures = c("X1", "X2"),
#    single_covariates = c("Age", "Sex"),
#    table_filename = "Table. Linear regression.xlsx",
#    vif_filename = "Table. VIF linear models.xlsx",
#    vif_models = c("Model 2")
#  )
###############################################################################

.mlin_fmt_p <- function(p) {
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  if (!is.finite(p)) return("")
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  sprintf("%.3f", p)
}
.mlin_fmt_est <- function(x, d = 3L) {
  if (!is.finite(x)) return("NE")
  sprintf(paste0("%.", d, "f"), x)
}
.mlin_fmt_ci <- function(lo, hi, d = 3L) {
  if (!is.finite(lo) || !is.finite(hi)) return("")
  sprintf(paste0("(%.", d, "f, %.", d, "f)"), lo, hi)
}

.mlin_cell <- function(fit, term) {
  sm <- summary(fit)$coefficients
  if (!term %in% rownames(sm)) return(c(Est = "NE", CI = "", P = ""))
  b <- sm[term, 1]; se <- sm[term, 2]; p <- sm[term, 4]
  c(Est = .mlin_fmt_est(b), CI = .mlin_fmt_ci(b - 1.96 * se, b + 1.96 * se), P = .mlin_fmt_p(p))
}

block_multivariate_linear_continuous <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$multivariate_linear_continuous %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data)) stop("multivariate_linear_continuous: 无数据", call. = FALSE)
  y <- as.character(bl$outcome %||% "")[1L]
  if (!nzchar(y) || !y %in% names(data)) {
    stop("multivariate_linear_continuous: 缺结局列", call. = FALSE)
  }

  rows <- list()
  fits <- list()
  for (md in bl$models %||% list()) {
    expo <- as.character(md$exposures %||% character(0))
    cov <- as.character(md$covariates %||% character(0))
    use <- unique(c(y, expo, cov))
    use <- use[use %in% names(data)]
    dd <- data[stats::complete.cases(data[, use, drop = FALSE]), , drop = FALSE]
    rhs <- c(expo, setdiff(cov, expo))
    fit <- stats::lm(stats::as.formula(paste(y, "~", paste(rhs, collapse = " + "))), data = dd)
    fits[[as.character(md$name)[1L]]] <- fit
    for (tm in expo) {
      cell <- .mlin_cell(fit, tm)
      rows[[length(rows) + 1L]] <- data.frame(
        Block = as.character(md$name)[1L],
        Variable = gsub("_", " ", tm, fixed = TRUE),
        N = nrow(dd),
        Beta = cell[["Est"]],
        `95% CI` = cell[["CI"]],
        P = cell[["P"]],
        stringsAsFactors = FALSE, check.names = FALSE
      )
    }
  }

  singles <- as.character(bl$single_exposures %||% character(0))
  scov <- as.character(bl$single_covariates %||% character(0))
  for (ex in singles) {
    if (!ex %in% names(data)) next
    cov <- setdiff(scov, ex)
    use <- unique(c(y, ex, cov))
    dd <- data[stats::complete.cases(data[, use, drop = FALSE]), , drop = FALSE]
    fit <- stats::lm(
      stats::as.formula(paste(y, "~", paste(c(ex, cov), collapse = " + "))),
      data = dd
    )
    cell <- .mlin_cell(fit, ex)
    rows[[length(rows) + 1L]] <- data.frame(
      Block = "Single-exposure",
      Variable = gsub("_", " ", ex, fixed = TRUE),
      N = nrow(dd),
      Beta = cell[["Est"]],
      `95% CI` = cell[["CI"]],
      P = cell[["P"]],
      stringsAsFactors = FALSE, check.names = FALSE
    )
  }

  tab <- if (length(rows)) do.call(rbind, rows) else data.frame()
  ctx$results$multivariate_linear_continuous <- list(table = tab, fits = fits)

  out_dir <- cfg$project$output_dir %||% "."
  fn <- bl$table_filename %||% "Table_linear_continuous.xlsx"
  fp <- file.path(out_dir, "Tables", fn)
  dir.create(dirname(fp), recursive = TRUE, showWarnings = FALSE)
  if (nrow(tab) && exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = fp, title = sub("\\.xlsx$", "", fn), df_body = tab,
      footnotes = c("Coefficients are unstandardized betas.", "Association estimates only.")
    )
  }

  vif_models <- as.character(bl$vif_models %||% character(0))
  if (length(vif_models) && requireNamespace("car", quietly = TRUE)) {
    vrows <- list()
    for (nm in vif_models) {
      fit <- fits[[nm]]
      if (is.null(fit)) next
      v <- tryCatch(car::vif(fit), error = function(e) NULL)
      if (is.null(v)) next
      if (is.matrix(v)) {
        val <- as.numeric(v[, "GVIF"]^(1 / (2 * v[, "Df"])))
        nms <- rownames(v)
      } else {
        val <- as.numeric(v)
        nms <- names(v)
      }
      vrows[[length(vrows) + 1L]] <- data.frame(
        Model = nm,
        Variable = gsub("_", " ", nms, fixed = TRUE),
        VIF = vapply(val, .mlin_fmt_est, character(1)),
        stringsAsFactors = FALSE
      )
    }
    if (length(vrows)) {
      vtab <- do.call(rbind, vrows)
      vfn <- bl$vif_filename %||% "Table_VIF_linear.xlsx"
      vfp <- file.path(out_dir, "Tables", vfn)
      if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
        sci_xlsx_single_header_booktabs(
          filepath = vfp, title = sub("\\.xlsx$", "", vfn), df_body = vtab,
          footnotes = "GVIF reported when factors present; otherwise VIF."
        )
      }
      ctx$results$multivariate_linear_vif <- vtab
    }
  }
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block(
    "multivariate_linear_continuous",
    block_multivariate_linear_continuous,
    description = "Linear regression association table for a continuous outcome"
  )
}
