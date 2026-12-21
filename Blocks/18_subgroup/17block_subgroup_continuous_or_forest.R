###############################################################################
#  subgroup_continuous_or_forest — 连续暴露亚组 logistic OR 森林图
#
#  register_block: "subgroup_continuous_or_forest"
#  典型位置: logistic / ML 关联之后
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$imputed %||% ctx$data$cleaned
#
#  subgroup_continuous_or_forest = list(
#    enable = TRUE,
#    outcome_col = "event",
#    exposure_col = "Index",
#    overall_covariates = c("Age", "Gender"),
#    strata_covariates = c("Age", "Gender"),   # 层内自动剔除分层变量自身
#    strata = list(
#      list(title = "Age", col = "Age_Group")
#    ),
#    min_n = 18L,
#    min_events = 2L,
#    forest_xlim = c(0.2, 5),
#    forest_ticks = c(0.5, 1, 2, 4),
#    plot_engine = "ggplot",        # ggplot：稀疏对数刻度，避免 forestploter 刻度堆叠
#    figure_stem = "Figure 5. Subgroup analyses"
#  )
#
#  准完全分离 / 非有限 OR → 图面 NE（禁止伪 CI）
#  Overall 与层内调整集分开写；层内不得把分层变量再放进协变量
#  OR 展示 3 位；刻度只用 0.5/1/2/4，禁止 0.25 挤在一起
###############################################################################

.sgcof17_fmt_p <- function(p) {
  vapply(p, function(x) {
    if (!is.finite(x)) return("\u2014")
    if (x < 0.001) "<0.001" else sprintf("%.3f", x)
  }, character(1))
}

.sgcof17_fit <- function(dat, outcome, exposure, covars, min_n, min_events) {
  n <- nrow(dat)
  ev <- sum(dat[[outcome]] == 1L, na.rm = TRUE)
  ne <- sum(dat[[outcome]] == 0L, na.rm = TRUE)
  empty <- list(OR = NA_real_, lo = NA_real_, hi = NA_real_, P = NA_real_,
                N = n, NE = TRUE)
  if (n < min_n || ev < min_events || ne < min_events) return(empty)
  covars <- covars[covars %in% names(dat)]
  rhs <- paste(c(exposure, covars), collapse = "+")
  fml <- stats::as.formula(paste(outcome, "~", rhs))
  fit <- tryCatch(stats::glm(fml, data = dat, family = stats::binomial()),
                  error = function(e) NULL)
  if (is.null(fit)) return(empty)
  sm <- tryCatch(summary(fit)$coefficients, error = function(e) NULL)
  if (is.null(sm) || !exposure %in% rownames(sm)) return(empty)
  b <- sm[exposure, 1]; se <- sm[exposure, 2]; p <- sm[exposure, 4]
  or <- exp(b); lo <- exp(b - 1.96 * se); hi <- exp(b + 1.96 * se)
  if (!all(is.finite(c(or, lo, hi, se))) || se > 10 || or > 1e3 || or < 1e-3) {
    return(empty)
  }
  list(OR = or, lo = lo, hi = hi, P = p, N = n, NE = FALSE)
}

.sgcof17_pint <- function(dat, outcome, exposure, strata_col, covars) {
  dat <- dat[!is.na(dat[[strata_col]]), , drop = FALSE]
  if (nrow(dat) < 30L || length(unique(dat[[strata_col]])) < 2L) return(NA_real_)
  covars <- setdiff(covars[covars %in% names(dat)], strata_col)
  rhs0 <- paste(c(exposure, covars), collapse = "+")
  rhs1 <- paste(c(paste0(exposure, "*", strata_col), covars), collapse = "+")
  m0 <- tryCatch(stats::glm(stats::as.formula(paste(outcome, "~", rhs0)),
                            data = dat, family = stats::binomial()),
                 error = function(e) NULL)
  m1 <- tryCatch(stats::glm(stats::as.formula(paste(outcome, "~", rhs1)),
                            data = dat, family = stats::binomial()),
                 error = function(e) NULL)
  if (is.null(m0) || is.null(m1)) return(NA_real_)
  an <- tryCatch(stats::anova(m0, m1, test = "LRT"), error = function(e) NULL)
  if (is.null(an) || nrow(an) < 2L) return(NA_real_)
  as.numeric(an$`Pr(>Chi)`[2])
}

block_subgroup_continuous_or_forest <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$subgroup_continuous_or_forest %||% cfg$subgroup %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)

  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data) || !is.data.frame(data)) {
    stop("subgroup_continuous_or_forest: 无数据", call. = FALSE)
  }
  outcome <- as.character(bl$outcome_col %||% cfg$incidence$outcome_var %||% "event")[1L]
  exposure <- as.character(bl$exposure_col %||% cfg$incidence$index_var %||% "")[1L]
  if (!outcome %in% names(data) || !nzchar(exposure) || !exposure %in% names(data)) {
    stop("subgroup_continuous_or_forest: 缺结局或暴露列", call. = FALSE)
  }
  data[[outcome]] <- as.integer(data[[outcome]])
  data[[exposure]] <- suppressWarnings(as.numeric(data[[exposure]]))

  ov_cov <- as.character(bl$overall_covariates %||% c("Age", "Gender"))
  st_cov <- as.character(bl$strata_covariates %||% ov_cov)
  min_n <- as.integer(bl$min_n %||% 18L)
  min_ev <- as.integer(bl$min_events %||% 2L)
  strata <- bl$strata %||% list()

  rows <- list()
  ov <- .sgcof17_fit(data, outcome, exposure, ov_cov, min_n, min_ev)
  rows[[1]] <- data.frame(
    Subgroup = "Overall", N = ov$N,
    OR = ov$OR, lo = ov$lo, hi = ov$hi, P = ov$P,
    Pint = NA_real_, is_header = FALSE, is_overall = TRUE, NE = ov$NE,
    stringsAsFactors = FALSE
  )
  for (sp in strata) {
    title <- as.character(sp$title %||% sp$col)[1L]
    col <- as.character(sp$col %||% "")[1L]
    if (!nzchar(col) || !col %in% names(data)) next
    dat <- data[!is.na(data[[col]]), , drop = FALSE]
    pint <- .sgcof17_pint(dat, outcome, exposure, col, st_cov)
    rows[[length(rows) + 1L]] <- data.frame(
      Subgroup = title, N = NA_integer_,
      OR = NA_real_, lo = NA_real_, hi = NA_real_, P = NA_real_,
      Pint = pint, is_header = TRUE, is_overall = FALSE, NE = FALSE,
      stringsAsFactors = FALSE
    )
    levs <- sp$levels %||% unique(as.character(dat[[col]]))
    cov_i <- setdiff(st_cov, c(col, sp$drop_covariates %||% character(0)))
    if (identical(col, "Age_Group")) cov_i <- setdiff(cov_i, "Age")
    if (col %in% c("Gender", "Sex")) cov_i <- setdiff(cov_i, c("Gender", "Sex"))
    for (lv in levs) {
      sub <- dat[as.character(dat[[col]]) == as.character(lv), , drop = FALSE]
      r <- .sgcof17_fit(sub, outcome, exposure, cov_i, min_n, min_ev)
      rows[[length(rows) + 1L]] <- data.frame(
        Subgroup = paste0("  ", lv), N = r$N,
        OR = r$OR, lo = r$lo, hi = r$hi, P = r$P,
        Pint = NA_real_, is_header = FALSE, is_overall = FALSE, NE = r$NE,
        stringsAsFactors = FALSE
      )
    }
  }
  tab <- do.call(rbind, rows)
  tab$`OR (95% CI)` <- ifelse(
    tab$is_header, "",
    ifelse(tab$NE | !is.finite(tab$OR), "NE",
           sprintf("%.3f (%.3f\u2013%.3f)", tab$OR, tab$lo, tab$hi))
  )
  tab$P_txt <- ifelse(tab$is_header, "", ifelse(tab$NE, "\u2014", .sgcof17_fmt_p(tab$P)))
  tab$Pint_txt <- ifelse(tab$is_header, .sgcof17_fmt_p(tab$Pint), "")
  tab$N_txt <- ifelse(tab$is_header | is.na(tab$N), "", as.character(tab$N))

  out_dir <- ctx$output_dir %||% "."
  tab_dir <- file.path(out_dir, "Tables")
  fig_dir <- file.path(out_dir, "Figures")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(tab, file.path(tab_dir, "Table_subgroup_continuous_or.csv"),
                   row.names = FALSE)

  stem <- as.character(bl$figure_stem %||% "Figure 5. Subgroup analyses")[1L]
  pdf_path <- file.path(fig_dir, paste0(stem, ".pdf"))
  plot_engine <- as.character(bl$plot_engine %||% "ggplot")[1L]
  xlim <- as.numeric(bl$forest_xlim %||% c(0.2, 5))
  ticks <- as.numeric(bl$forest_ticks %||% c(0.5, 1, 2, 4))
  fig_h <- max(7.4, 0.28 * nrow(tab) + 2.6)
  font_f <- if (exists("resolve_plot_font_family", mode = "function")) {
    resolve_plot_font_family("Times New Roman")
  } else {
    "serif"
  }
  if (identical(plot_engine, "ggplot") && requireNamespace("ggplot2", quietly = TRUE)) {
    df <- tab
    df$y <- rev(seq_len(nrow(df)))
    x_lab <- 0.02
    x_forest_lo <- 0.24
    x_forest_hi <- 0.62
    or_to_x <- function(or) {
      lo <- log10(xlim[1]); hi <- log10(xlim[2])
      x_forest_lo + (log10(pmin(pmax(or, xlim[1]), xlim[2])) - lo) / (hi - lo) *
        (x_forest_hi - x_forest_lo)
    }
    forest_df <- df[!df$is_header & is.finite(df$OR), , drop = FALSE]
    forest_df$x <- or_to_x(forest_df$OR)
    forest_df$xmin <- or_to_x(forest_df$lo)
    forest_df$xmax <- or_to_x(forest_df$hi)
    y_min <- min(df$y); y_max <- max(df$y)
    y_axis <- y_min - 1.35
    tick_df <- data.frame(x = or_to_x(ticks), lab = as.character(ticks), stringsAsFactors = FALSE)
    hdr_y <- y_max + 1.05
    p <- ggplot2::ggplot() +
      ggplot2::geom_text(
        data = df,
        ggplot2::aes(x = x_lab, y = y, label = Subgroup,
                     fontface = ifelse(is_header | is_overall, 2, 1)),
        hjust = 0, size = 3.05, family = font_f
      ) +
      ggplot2::annotate("segment", x = or_to_x(1), xend = or_to_x(1),
                        y = y_min - 0.45, yend = y_max + 0.45,
                        linetype = "dashed", color = "grey45", linewidth = 0.4) +
      ggplot2::annotate("segment", x = x_forest_lo, xend = x_forest_hi,
                        y = y_axis, yend = y_axis, color = "black", linewidth = 0.45) +
      ggplot2::geom_segment(data = tick_df,
                            ggplot2::aes(x = x, xend = x, y = y_axis, yend = y_axis - 0.18),
                            inherit.aes = FALSE, linewidth = 0.4) +
      ggplot2::geom_text(data = tick_df, ggplot2::aes(x = x, y = y_axis - 0.48, label = lab),
                         size = 3.0, family = font_f, inherit.aes = FALSE) +
      ggplot2::geom_segment(data = forest_df,
                            ggplot2::aes(x = xmin, xend = xmax, y = y, yend = y),
                            color = "#1B4F72", linewidth = 0.55, inherit.aes = FALSE) +
      ggplot2::geom_point(data = forest_df[!forest_df$is_overall, , drop = FALSE],
                          ggplot2::aes(x = x, y = y),
                          shape = 15, size = 2.0, color = "#1B4F72", inherit.aes = FALSE) +
      ggplot2::geom_point(data = forest_df[forest_df$is_overall, , drop = FALSE],
                          ggplot2::aes(x = x, y = y),
                          shape = 18, size = 3.2, color = "#1B4F72", inherit.aes = FALSE) +
      ggplot2::geom_text(data = df, ggplot2::aes(x = 0.675, y = y, label = N_txt),
                         size = 2.9, family = font_f) +
      ggplot2::geom_text(data = df, ggplot2::aes(x = 0.725, y = y, label = `OR (95% CI)`),
                         size = 2.75, family = font_f, hjust = 0) +
      ggplot2::geom_text(data = df, ggplot2::aes(x = 0.895, y = y, label = P_txt),
                         size = 2.75, family = font_f) +
      ggplot2::geom_text(data = df, ggplot2::aes(x = 0.97, y = y, label = Pint_txt),
                         size = 2.75, family = font_f, fontface = "bold") +
      ggplot2::annotate("text", x = 0.675, y = hdr_y, label = "N", fontface = "bold",
                        size = 3.0, family = font_f) +
      ggplot2::annotate("text", x = 0.725, y = hdr_y, label = "OR (95% CI)", fontface = "bold",
                        size = 3.0, family = font_f, hjust = 0) +
      ggplot2::annotate("text", x = 0.895, y = hdr_y, label = "P", fontface = "bold",
                        size = 3.0, family = font_f) +
      ggplot2::annotate("text", x = 0.97, y = hdr_y, label = "P for\ninteraction",
                        fontface = "bold", size = 2.7, family = font_f, lineheight = 0.9) +
      ggplot2::coord_cartesian(xlim = c(0, 1.02), ylim = c(y_axis - 1.2, hdr_y + 0.35),
                               expand = FALSE, clip = "off") +
      ggplot2::theme_void(base_family = font_f)
    ggplot2::ggsave(pdf_path, p, width = 11.2, height = fig_h,
                    device = grDevices::cairo_pdf, bg = "white")
  } else if (requireNamespace("forestploter", quietly = TRUE) &&
             requireNamespace("grid", quietly = TRUE)) {
    disp <- tab
    disp$` ` <- paste(rep(" ", 18), collapse = " ")
    or_plot <- ifelse(tab$is_header | tab$NE, NA_real_, tab$OR)
    lo_plot <- ifelse(tab$is_header | tab$NE, NA_real_, tab$lo)
    hi_plot <- ifelse(tab$is_header | tab$NE, NA_real_, tab$hi)
    p <- forestploter::forest(
      data = disp[, c("Subgroup", "N_txt", "OR (95% CI)", "P_txt", "Pint_txt", " ")],
      est = or_plot, lower = lo_plot, upper = hi_plot,
      sizes = 0.35, ci_column = 6L, ref_line = 1,
      xlim = xlim, ticks_at = ticks
    )
    if (exists("pipeline_pdf_device", mode = "function")) {
      pipeline_pdf_device(pdf_path, width = 11, height = fig_h)
    } else {
      grDevices::cairo_pdf(pdf_path, width = 11, height = fig_h)
    }
    print(p)
    grDevices::dev.off()
  }

  ctx$results$subgroup_continuous_or_forest <- tab
  cli::cli_alert_success("subgroup_continuous_or_forest: {nrow(tab)} 行")
  ctx
}

register_block(
  "subgroup_continuous_or_forest",
  block_subgroup_continuous_or_forest,
  "连续暴露亚组 logistic OR 森林图（分离层 NE）"
)
