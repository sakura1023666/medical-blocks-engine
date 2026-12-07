###############################################################################
#  parallel_path_sem — 真平行路径 SEM（两中介同进结局方程）
#
#  register_block: "parallel_path_sem"
#  方法目录: Blocks/20_mediation/
#  与 parallel_competing_mediation（分离单中介 mediate/bootstrap）不同：
#    本块 = lavaan 联合 SEM：Y ~ M1 + M2 + X + covs
#
#  config$parallel_path_sem = list(
#    exposure = "PHQ15",
#    mediators = c("SSD12", "Whiteley8"),
#    outcome = "WHODAS",
#    covariates = c("age", "sex_f"),   # 数值/哑变量列；字符 sex 可自动→sex_f
#    sex_col = "sex",                  # 若需从 sex 生成 sex_f
#    estimator = "MLR",
#    run_fiml = TRUE,
#    run_mice = TRUE,
#    mice_m = 5L, mice_maxit = 10L, mice_seed = 42L,
#    run_product_boot = TRUE,
#    boot_B = 2000L, boot_seed = 1234L,
#    class_col = "LCA_class",          # 非空则仅保留非 NA 剖面行
#    drop_na_class = TRUE
#  )
#
#  写出: ctx$results$parallel_path_sem
#    $estimates (lavaan defined effects)
#    $sensitivity (CC / FIML / MI Rubin)
#    $boot_summary (可选 product bootstrap)
###############################################################################

block_parallel_path_sem <- function(ctx, ...) {
  if (!requireNamespace("lavaan", quietly = TRUE)) {
    stop("parallel_path_sem: 需要 lavaan", call. = FALSE)
  }

  cfg <- ctx$config
  bl <- cfg$parallel_path_sem %||% list()
  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data)) stop("parallel_path_sem: 无数据", call. = FALSE)

  x <- as.character(bl$exposure %||% "")[1L]
  ms <- as.character(bl$mediators %||% character(0))
  y <- as.character(bl$outcome %||% "")[1L]
  if (!nzchar(x) || !nzchar(y) || length(ms) < 2L) {
    stop("parallel_path_sem: exposure/outcome/mediators 配置不完整", call. = FALSE)
  }
  ms <- ms[ms %in% names(data)]
  if (length(ms) < 2L) stop("parallel_path_sem: 有效中介 < 2", call. = FALSE)
  m1 <- ms[[1L]]
  m2 <- ms[[2L]]

  class_col <- as.character(bl$class_col %||% "LCA_class")[1L]
  if (isTRUE(bl$drop_na_class %||% TRUE) && class_col %in% names(data)) {
    data <- data[!is.na(data[[class_col]]), , drop = FALSE]
  }

  # sex → sex_f if requested / present
  sex_col <- as.character(bl$sex_col %||% "sex")[1L]
  if (!"sex_f" %in% names(data) && sex_col %in% names(data)) {
    data$sex_f <- as.integer(tolower(as.character(data[[sex_col]])) == "female")
  }

  covs <- as.character(bl$covariates %||% c("age", "sex_f"))
  covs <- covs[covs %in% names(data)]
  if (!length(covs)) {
    stop("parallel_path_sem: 无有效 covariates（常需 age + sex_f）", call. = FALSE)
  }

  need <- unique(c(x, y, m1, m2, covs))
  dd <- data[, need, drop = FALSE]
  for (v in need) dd[[v]] <- suppressWarnings(as.numeric(dd[[v]]))
  dd_cc <- dd[stats::complete.cases(dd), , drop = FALSE]
  if (nrow(dd_cc) < 50L) stop("parallel_path_sem: 完整病例 < 50", call. = FALSE)

  cov_txt <- paste(covs, collapse = " + ")
  model <- paste0(
    m1, " ~ a1*", x, " + ", cov_txt, "\n",
    m2, " ~ a2*", x, " + ", cov_txt, "\n",
    y, " ~ b1*", m1, " + b2*", m2, " + cp*", x, " + ", cov_txt, "\n",
    "ind_m1 := a1*b1\n",
    "ind_m2 := a2*b2\n",
    "diff := ind_m1 - ind_m2\n",
    "tot := ind_m1 + ind_m2 + cp\n",
    "prop_m1 := ind_m1 / tot\n",
    "prop_m2 := ind_m2 / tot\n"
  )

  estimator <- as.character(bl$estimator %||% "MLR")[1L]
  fit_cc <- lavaan::sem(model, data = dd_cc, estimator = estimator)
  pe <- lavaan::parameterEstimates(fit_cc, ci = TRUE)
  .getp <- function(lhs) {
    hit <- pe[pe$lhs == lhs & pe$op == ":=", , drop = FALSE]
    if (!nrow(hit)) return(NULL)
    hit[1, ]
  }
  defined_lhs <- c("ind_m1", "ind_m2", "diff", "tot", "prop_m1", "prop_m2")
  est_rows <- lapply(defined_lhs, function(nm) {
    r <- .getp(nm)
    if (is.null(r)) return(NULL)
    data.frame(
      path = nm,
      est = r$est, se = r$se, lo = r$ci.lower, hi = r$ci.upper, p = r$pvalue,
      method = "Complete-case MLR",
      n = nrow(dd_cc),
      stringsAsFactors = FALSE
    )
  })
  estimates <- do.call(rbind, est_rows[!vapply(est_rows, is.null, logical(1))])

  sens <- list()
  sens[["Complete-case MLR"]] <- estimates

  if (isTRUE(bl$run_fiml %||% TRUE)) {
    fit_fiml <- tryCatch(
      lavaan::sem(model, data = dd, missing = "fiml", estimator = estimator),
      error = function(e) NULL
    )
    if (!is.null(fit_fiml)) {
      pe_f <- lavaan::parameterEstimates(fit_fiml, ci = TRUE)
      rows_f <- lapply(c("ind_m1", "ind_m2", "diff"), function(nm) {
        hit <- pe_f[pe_f$lhs == nm & pe_f$op == ":=", , drop = FALSE]
        if (!nrow(hit)) return(NULL)
        r <- hit[1, ]
        data.frame(
          path = nm, est = r$est, se = r$se, lo = r$ci.lower, hi = r$ci.upper,
          p = r$pvalue, method = "FIML (lavaan missing=fiml)",
          n = as.integer(lavaan::nobs(fit_fiml)),
          stringsAsFactors = FALSE
        )
      })
      sens[["FIML"]] <- do.call(rbind, rows_f[!vapply(rows_f, is.null, logical(1))])
    }
  }

  if (isTRUE(bl$run_mice %||% TRUE) && requireNamespace("mice", quietly = TRUE)) {
    m_mi <- as.integer(bl$mice_m %||% 5L)
    maxit <- as.integer(bl$mice_maxit %||% 10L)
    seed_mi <- as.integer(bl$mice_seed %||% cfg$seed %||% 42L)
    set.seed(seed_mi)
    imp <- mice::mice(dd, m = m_mi, maxit = maxit, printFlag = FALSE, seed = seed_mi)
    tall <- list()
    for (k in seq_len(m_mi)) {
      dk <- mice::complete(imp, k)
      fk <- tryCatch(lavaan::sem(model, data = dk, estimator = estimator), error = function(e) NULL)
      if (is.null(fk)) next
      pe_k <- lavaan::parameterEstimates(fk)
      pe_k <- pe_k[pe_k$op == ":=" & pe_k$lhs %in% c("ind_m1", "ind_m2", "diff"), c("lhs", "est", "se")]
      pe_k$m <- k
      tall[[length(tall) + 1L]] <- pe_k
    }
    if (length(tall)) {
      tall <- do.call(rbind, tall)
      mi_rows <- lapply(c("ind_m1", "ind_m2", "diff"), function(path) {
        sub <- tall[tall$lhs == path, , drop = FALSE]
        if (!nrow(sub)) return(NULL)
        Q <- mean(sub$est)
        U <- mean(sub$se^2)
        B <- stats::var(sub$est)
        Tvar <- U + (1 + 1 / m_mi) * B
        se <- sqrt(Tvar)
        df <- if (!is.finite(B) || B < 1e-12) Inf else (m_mi - 1) * (1 + U / ((1 + 1 / m_mi) * B))^2
        tcrit <- if (is.finite(df)) stats::qt(0.975, df) else 1.959964
        z <- Q / se
        p <- if (is.finite(df)) 2 * stats::pt(-abs(z), df) else 2 * stats::pnorm(-abs(z))
        data.frame(
          path = path, est = Q, se = se, lo = Q - tcrit * se, hi = Q + tcrit * se,
          p = p, method = sprintf("MICE m=%d + Rubin", m_mi),
          n = nrow(dd), stringsAsFactors = FALSE
        )
      })
      sens[["MICE_Rubin"]] <- do.call(rbind, mi_rows[!vapply(mi_rows, is.null, logical(1))])
    }
  }

  boot_summary <- NULL
  if (isTRUE(bl$run_product_boot %||% TRUE)) {
    B <- as.integer(bl$boot_B %||% 2000L)
    seed_b <- as.integer(bl$boot_seed %||% cfg$seed %||% 1234L)
    set.seed(seed_b)
    n_an <- nrow(dd_cc)
    boot <- matrix(NA_real_, B, 4L)
    colnames(boot) <- c("ind_m1", "ind_m2", "diff", "tot")
    fml_m1 <- stats::as.formula(paste0(m1, " ~ ", x, " + ", cov_txt))
    fml_m2 <- stats::as.formula(paste0(m2, " ~ ", x, " + ", cov_txt))
    fml_y <- stats::as.formula(paste0(y, " ~ ", m1, " + ", m2, " + ", x, " + ", cov_txt))
    for (b in seq_len(B)) {
      db <- dd_cc[sample.int(n_an, n_an, replace = TRUE), , drop = FALSE]
      fit1 <- tryCatch(stats::lm(fml_m1, data = db), error = function(e) NULL)
      fit2 <- tryCatch(stats::lm(fml_m2, data = db), error = function(e) NULL)
      fity <- tryCatch(stats::lm(fml_y, data = db), error = function(e) NULL)
      if (is.null(fit1) || is.null(fit2) || is.null(fity)) next
      a1 <- stats::coef(fit1)[[x]]
      a2 <- stats::coef(fit2)[[x]]
      b1c <- stats::coef(fity)[[m1]]
      b2c <- stats::coef(fity)[[m2]]
      cp <- stats::coef(fity)[[x]]
      is1 <- a1 * b1c
      is2 <- a2 * b2c
      boot[b, ] <- c(is1, is2, is1 - is2, is1 + is2 + cp)
    }
    boot <- boot[stats::complete.cases(boot), , drop = FALSE]
    if (nrow(boot) > 10L) {
      boot_summary <- data.frame(
        path = colnames(boot),
        boot_mean = colMeans(boot),
        boot_lo = apply(boot, 2, stats::quantile, 0.025),
        boot_hi = apply(boot, 2, stats::quantile, 0.975),
        n_boot = nrow(boot),
        seed = seed_b,
        stringsAsFactors = FALSE
      )
    }
  }

  sensitivity_df <- do.call(rbind, sens)
  out_dir <- file.path(ctx$output_dir %||% ".", "Tables")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(
    estimates,
    file.path(out_dir, "Table_parallel_path_sem_estimates.csv"),
    row.names = FALSE
  )
  if (!is.null(sensitivity_df) && nrow(sensitivity_df)) {
    utils::write.csv(
      sensitivity_df,
      file.path(out_dir, "Table_parallel_path_sem_sensitivity.csv"),
      row.names = FALSE
    )
  }
  if (!is.null(boot_summary)) {
    utils::write.csv(
      boot_summary,
      file.path(out_dir, "Table_parallel_path_sem_product_boot.csv"),
      row.names = FALSE
    )
  }

  ctx$results$parallel_path_sem <- list(
    model = model,
    mediators = c(m1, m2),
    exposure = x,
    outcome = y,
    covariates = covs,
    n_cc = nrow(dd_cc),
    estimates = estimates,
    sensitivity = sensitivity_df,
    boot_summary = boot_summary,
    fit_cc = fit_cc
  )
  cli::cli_alert_success(
    "parallel_path_sem: joint SEM n_cc={nrow(dd_cc)}; M1={m1} M2={m2}"
  )
  ctx
}

register_block(
  "parallel_path_sem",
  block_parallel_path_sem,
  "真平行路径 SEM（两中介同进结局；可选 FIML/MI/product bootstrap）"
)
