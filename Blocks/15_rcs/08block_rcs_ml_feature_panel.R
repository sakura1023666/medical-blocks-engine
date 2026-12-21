###############################################################################
#  rcs_ml_feature_panel — ML 终末连续特征 RCS 面板（Crude / Model1 / Model2）
#
#  register_block: "rcs_ml_feature_panel"
#  典型位置: train_validation 之后；默认只用训练集画 RCS
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$train %||% ctx$data$imputed
#
#  rcs_ml_feature_panel = list(
#    enable = TRUE,
#    outcome_col = "y",
#    features = NULL,               # 连续特征；NULL → ml_final_features
#    model1_covariates = c("Age", "Gender"),
#    model2_covariates = NULL,      # NULL → Model2Factors
#    nk = 4L,                       # 发表 Fig2 默认 4 knots
#    x_quantile = c(0.10, 0.90),
#    y_scale = "log10_or",          # log10_or | probability
#    use_train_only = TRUE,
#    figure_stem = "Figure 2. RCS of final-model continuous variables"
#  )
#
#  纵轴默认 log10(OR)，按面板自适应；禁止硬截断造成平顶横线。
#  图上标注 P for overall / P for nonlinear（rms::anova）。
###############################################################################

.rcs08_fmt_p <- function(p) {
  vapply(p, function(x) {
    if (!is.finite(x)) return("NA")
    if (exists("fmt_pval", mode = "function")) {
      fp <- fmt_pval(x)
      if (grepl("^<", fp)) return(fp)
      return(paste0("= ", fp))
    }
    if (x < 0.001) return("< 0.001")
    sprintf("= %.3f", x)
  }, character(1))
}

.rcs08_one <- function(dat, ycol, expo, covars, nk, qlo, qhi) {
  covars <- setdiff(unique(covars), c(expo, ycol))
  covars <- covars[covars %in% names(dat)]
  dd <- dat[, c(ycol, expo, covars), drop = FALSE]
  dd <- dd[stats::complete.cases(dd), , drop = FALSE]
  if (nrow(dd) < 40L) return(NULL)
  if ("Gender" %in% names(dd)) dd$Gender <- factor(dd$Gender)
  options(datadist = NULL)
  dd_dist <- rms::datadist(dd)
  assign("dd_dist", dd_dist, envir = .GlobalEnv)
  options(datadist = "dd_dist")
  rhs <- paste0("rms::rcs(", expo, ", ", nk, ")")
  if (length(covars)) rhs <- paste(rhs, paste(covars, collapse = " + "), sep = " + ")
  fit <- tryCatch(
    rms::lrm(stats::as.formula(paste(ycol, "~", rhs)), data = dd, x = TRUE, y = TRUE),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  ref <- as.numeric(stats::median(dd[[expo]], na.rm = TRUE))
  xs <- seq(
    as.numeric(stats::quantile(dd[[expo]], qlo, na.rm = TRUE)),
    as.numeric(stats::quantile(dd[[expo]], qhi, na.rm = TRUE)),
    length.out = 120
  )
  pred_args <- list(fit)
  pred_args[[expo]] <- xs
  pr <- tryCatch(do.call(rms::Predict, c(pred_args, list(conf.int = 0.95))), error = function(e) NULL)
  pred_ref <- list(fit)
  pred_ref[[expo]] <- ref
  pr0 <- tryCatch(do.call(rms::Predict, c(pred_ref, list(conf.int = FALSE))), error = function(e) NULL)
  if (is.null(pr) || is.null(pr0)) return(NULL)
  a <- tryCatch(stats::anova(fit), error = function(e) NULL)
  p_ov <- NA_real_
  p_nl <- NA_real_
  if (!is.null(a)) {
    rn <- rownames(a)
    hit <- grep(paste0("^", expo, "$"), rn)
    if (length(hit)) p_ov <- a[hit[1], "P"]
    hitn <- grep("Nonlinear", rn, ignore.case = TRUE)
    if (length(hit) && length(hitn)) {
      hitn2 <- hitn[hitn > hit[1]]
      if (length(hitn2)) p_nl <- a[hitn2[1], "P"]
    } else if (length(hitn)) {
      p_nl <- a[hitn[1], "P"]
    }
  }
  data.frame(
    feature = expo,
    x = xs,
    OR = exp(pr$yhat - pr0$yhat),
    lo = exp(pr$lower - pr0$yhat),
    hi = exp(pr$upper - pr0$yhat),
    yhat = stats::plogis(pr$yhat),
    lower = stats::plogis(pr$lower),
    upper = stats::plogis(pr$upper),
    ref = ref,
    p_overall = p_ov,
    p_nonlinear = p_nl,
    stringsAsFactors = FALSE
  )
}

.rcs08_log10_panel <- function(df, font_f) {
  or_pos <- df$OR[is.finite(df$OR) & df$OR > 0]
  lo_pos <- df$lo[is.finite(df$lo) & df$lo > 0]
  hi_pos <- df$hi[is.finite(df$hi) & df$hi > 0]
  or_max <- max(or_pos, na.rm = TRUE)
  or_min <- min(or_pos, na.rm = TRUE)
  hi_p95 <- if (length(hi_pos)) as.numeric(stats::quantile(hi_pos, 0.95, na.rm = TRUE)) else or_max
  y_lo <- max(1e-3, min(c(or_min, lo_pos), na.rm = TRUE) * 0.85)
  y_hi <- max(or_max * 1.08, hi_p95 * 1.02, 1.5)
  df$lo_d <- ifelse(is.finite(df$lo) & df$lo > 0, df$lo, NA_real_)
  df$hi_d <- ifelse(is.finite(df$hi) & df$hi > 0, df$hi, NA_real_)
  brks <- c(0.001, 0.01, 0.05, 0.1, 0.25, 0.5, 1, 2, 4, 8, 16, 32, 64, 128, 256, 512)
  brks <- brks[brks >= y_lo * 0.85 & brks <= y_hi * 1.08]
  if (length(brks) < 3L) {
    brks <- 10^pretty(log10(c(y_lo, y_hi)), n = 5)
    brks <- brks[brks > 0]
  }
  lab <- sprintf(
    "P for overall %s\nP for nonlinear %s",
    .rcs08_fmt_p(df$p_overall[1]), .rcs08_fmt_p(df$p_nonlinear[1])
  )
  ggplot2::ggplot(df, ggplot2::aes(x = x, y = OR)) +
    ggplot2::geom_ribbon(
      ggplot2::aes(ymin = lo_d, ymax = hi_d),
      fill = "#F5C6AA", alpha = 0.45, color = NA, na.rm = TRUE
    ) +
    ggplot2::geom_line(color = "#E07A5F", linewidth = 0.9) +
    ggplot2::geom_hline(yintercept = 1, linetype = "dashed", color = "grey45", linewidth = 0.35) +
    ggplot2::geom_vline(xintercept = df$ref[1], linetype = "dotted", color = "grey50", linewidth = 0.3) +
    ggplot2::annotate(
      "text", x = -Inf, y = Inf, label = lab,
      hjust = -0.04, vjust = 1.15, size = 2.35, family = font_f
    ) +
    ggplot2::scale_y_continuous(trans = "log10", breaks = brks, labels = brks) +
    ggplot2::coord_cartesian(ylim = c(y_lo, y_hi), expand = TRUE, clip = "on") +
    ggplot2::labs(x = gsub("_", " ", df$feature[1], fixed = TRUE),
                  y = "OR (95% CI)", title = df$model[1]) +
    ggplot2::theme_classic(base_family = font_f, base_size = 9)
}

block_rcs_ml_feature_panel <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$rcs_ml_feature_panel %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  if (!requireNamespace("rms", quietly = TRUE) ||
      !requireNamespace("ggplot2", quietly = TRUE)) {
    stop("rcs_ml_feature_panel: 需要 rms 与 ggplot2", call. = FALSE)
  }

  use_tr <- isTRUE(bl$use_train_only %||% TRUE)
  data <- if (use_tr) (ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned) else {
    ctx$data$imputed %||% ctx$data$cleaned
  }
  if (is.null(data) || !is.data.frame(data)) {
    stop("rcs_ml_feature_panel: 无数据", call. = FALSE)
  }
  ycol <- as.character(bl$outcome_col %||% "y")[1L]
  if (!ycol %in% names(data) && "Group" %in% names(data)) ycol <- "Group"
  if (!ycol %in% names(data) && "event" %in% names(data)) ycol <- "event"
  feats <- as.character(bl$features %||% ctx$results$feature_selection_final %||% character(0))
  feats <- feats[feats %in% names(data)]
  if (!ycol %in% names(data) || !length(feats)) {
    stop("rcs_ml_feature_panel: 缺结局或 features", call. = FALSE)
  }
  m1 <- as.character(bl$model1_covariates %||% ctx$results$Model1Factors %||% c("Age", "Gender"))
  m2 <- as.character(bl$model2_covariates %||% ctx$results$Model2Factors %||% m1)
  nk <- as.integer(bl$nk %||% 4L)
  y_scale <- as.character(bl$y_scale %||% "log10_or")[1L]
  qn <- as.numeric(bl$x_quantile %||% c(0.10, 0.90))

  data[[ycol]] <- as.integer(data[[ycol]])
  panels <- list()
  for (f in feats) {
    for (model in c("Crude Model", "Model 1", "Model 2")) {
      cov <- switch(model,
        `Crude Model` = character(0),
        `Model 1` = setdiff(m1, f),
        setdiff(m2, f)
      )
      one <- .rcs08_one(data, ycol, f, cov, nk, qn[[1]], qn[[2]])
      if (is.null(one)) next
      one$model <- model
      panels[[length(panels) + 1L]] <- one
    }
  }
  if (!length(panels)) stop("rcs_ml_feature_panel: 全部拟合失败", call. = FALSE)
  rc <- do.call(rbind, panels)

  font_f <- if (exists("resolve_plot_font_family", mode = "function")) {
    resolve_plot_font_family("Times New Roman")
  } else {
    "serif"
  }

  if (identical(y_scale, "probability")) {
    p <- ggplot2::ggplot(rc, ggplot2::aes(x = x, y = yhat)) +
      ggplot2::geom_ribbon(ggplot2::aes(ymin = lower, ymax = upper),
                           alpha = 0.2, fill = "#4C78A8") +
      ggplot2::geom_line(color = "#4C78A8", linewidth = 0.8) +
      ggplot2::facet_grid(model ~ feature, scales = "free_x") +
      ggplot2::labs(x = NULL, y = "Predicted probability") +
      ggplot2::theme_bw(base_family = font_f)
  } else {
    rc$feature_lab <- gsub("_", " ", rc$feature, fixed = TRUE)
    plot_list <- list()
    for (f in feats) {
      for (model in c("Crude Model", "Model 1", "Model 2")) {
        sub <- rc[rc$feature == f & rc$model == model, , drop = FALSE]
        if (!nrow(sub)) next
        plot_list[[length(plot_list) + 1L]] <- .rcs08_log10_panel(sub, font_f)
      }
    }
    if (requireNamespace("patchwork", quietly = TRUE)) {
      p <- patchwork::wrap_plots(plot_list, ncol = 3)
    } else {
      p <- ggplot2::ggplot(rc, ggplot2::aes(x = x, y = OR)) +
        ggplot2::geom_ribbon(ggplot2::aes(ymin = lo, ymax = hi),
                             fill = "#F5C6AA", alpha = 0.45, color = NA) +
        ggplot2::geom_line(color = "#E07A5F", linewidth = 0.8) +
        ggplot2::geom_hline(yintercept = 1, linetype = "dashed") +
        ggplot2::scale_y_continuous(trans = "log10") +
        ggplot2::facet_grid(model ~ feature_lab, scales = "free") +
        ggplot2::theme_classic(base_family = font_f)
    }
  }

  fig_dir <- file.path(ctx$output_dir %||% ".", "Figures")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  stem <- as.character(bl$figure_stem %||%
    "Figure 2. RCS of final-model continuous variables")[1L]
  n_expo <- length(feats)
  fig_h <- min(10.8, max(7.5, 1.20 * n_expo + 0.5))
  ggplot2::ggsave(
    file.path(fig_dir, paste0(stem, ".pdf")), p,
    width = 10.2, height = fig_h, device = grDevices::cairo_pdf, bg = "white"
  )
  ctx$results$rcs_ml_feature_panel <- list(n_panels = length(panels), features = feats)
  cli::cli_alert_success("rcs_ml_feature_panel: {length(feats)} 特征 × 3 模型")
  ctx
}

register_block(
  "rcs_ml_feature_panel",
  block_rcs_ml_feature_panel,
  "ML 终末连续特征 RCS 面板"
)
