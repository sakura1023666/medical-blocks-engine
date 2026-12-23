###############################################################################
#  mediation_linear_bootstrap — 连续结局中介（lm–lm）+ bootstrap CI
#
#  register_block: "mediation_linear_bootstrap"
#  方法目录: Blocks/23_mediation/
#  发病 logistic 中介仍走 mediation_incidence；本块专用于连续 Y。
#
#  config$mediation_linear_bootstrap = list(
#    enable = TRUE,
#    outcome = "Score",
#    exposures = c("X1", "X2"),
#    mediators = c("M_primary", "M_sens"),
#    covariates = c("Age", "Sex"),
#    bootstrap = 2000L,
#    seed = 42L,
#    table_filename = "Table. Mediation.xlsx",
#    figure_enable = TRUE,
#    figure_stem = "Figure. Mediation path",
#    figure_exposure = NULL,        # NULL → exposures[1]
#    figure_mediator = NULL,        # NULL → mediators[1]
#    primary_mediators = NULL       # 非空时其余 mediator 标 Sensitivity
#  )
#
#  ACME 不显著时不画路径图（与中介门控同口径）。
###############################################################################

.mlb_fmt_p <- function(p) {
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  if (!is.finite(p)) return("")
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  sprintf("%.3f", p)
}
.mlb_fmt_est <- function(x, d = 3L) {
  if (!is.finite(x)) return("NE")
  sprintf(paste0("%.", d, "f"), x)
}
.mlb_fmt_ci <- function(lo, hi, d = 3L) {
  if (!is.finite(lo) || !is.finite(hi)) return("")
  sprintf(paste0("(%.", d, "f, %.", d, "f)"), lo, hi)
}

.mlb_fit_one <- function(dat, xname, mname, yname, covars, boots, seed) {
  use <- unique(c(xname, mname, yname, covars))
  dd <- dat[stats::complete.cases(dat[, use, drop = FALSE]), , drop = FALSE]
  dd$X <- dd[[xname]]
  dd$M <- dd[[mname]]
  dd$Y <- dd[[yname]]
  cov_rhs <- if (length(covars)) paste("+", paste(covars, collapse = " + ")) else ""
  m_mod <- stats::lm(stats::as.formula(paste("M ~ X", cov_rhs)), data = dd)
  y_mod <- stats::lm(stats::as.formula(paste("Y ~ X + M", cov_rhs)), data = dd)
  set.seed(seed)
  med <- mediation::mediate(m_mod, y_mod, treat = "X", mediator = "M", boot = TRUE, sims = boots)
  list(n = nrow(dd), med = med, s = summary(med), m_mod = m_mod, y_mod = y_mod)
}

block_mediation_linear_bootstrap <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$mediation_linear_bootstrap %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  if (!requireNamespace("mediation", quietly = TRUE)) {
    stop("mediation_linear_bootstrap: 需要 mediation 包", call. = FALSE)
  }
  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data)) stop("mediation_linear_bootstrap: 无数据", call. = FALSE)
  y <- as.character(bl$outcome %||% "")[1L]
  expos <- as.character(bl$exposures %||% character(0))
  meds <- as.character(bl$mediators %||% character(0))
  covs <- as.character(bl$covariates %||% character(0))
  covs <- covs[covs %in% names(data)]
  boots <- as.integer(bl$bootstrap %||% 2000L)
  seed <- as.integer(bl$seed %||% 42L)

  rows <- list()
  fits <- list()
  for (x in expos) {
    for (m in meds) {
      if (!all(c(x, m, y) %in% names(data))) next
      obj <- .mlb_fit_one(data, x, m, y, covs, boots, seed)
      key <- paste(x, m, sep = "|")
      fits[[key]] <- obj
      s <- obj$s
      prim <- as.character(bl$primary_mediators %||% character(0))
      role <- if (!length(prim) || m %in% prim) "Primary" else "Sensitivity"
      rows[[length(rows) + 1L]] <- data.frame(
        Role = role,
        Exposure = gsub("_", " ", x, fixed = TRUE),
        Mediator = gsub("_", " ", m, fixed = TRUE),
        N = obj$n,
        Path = c("ACME (indirect)", "ADE (direct)", "Total effect", "Prop. mediated"),
        Estimate = c(
          .mlb_fmt_est(s$d0), .mlb_fmt_est(s$z0), .mlb_fmt_est(s$tau.coef),
          ifelse(is.finite(s$n0), .mlb_fmt_est(s$n0), "NE")
        ),
        `95% CI` = c(
          .mlb_fmt_ci(s$d0.ci[1], s$d0.ci[2]),
          .mlb_fmt_ci(s$z0.ci[1], s$z0.ci[2]),
          .mlb_fmt_ci(s$tau.ci[1], s$tau.ci[2]),
          if (is.finite(s$n0)) .mlb_fmt_ci(s$n0.ci[1], s$n0.ci[2]) else ""
        ),
        P = c(.mlb_fmt_p(s$d0.p), .mlb_fmt_p(s$z0.p), .mlb_fmt_p(s$tau.p), .mlb_fmt_p(s$n0.p)),
        stringsAsFactors = FALSE, check.names = FALSE
      )
    }
  }
  tab <- if (length(rows)) do.call(rbind, rows) else data.frame()
  ctx$results$mediation_linear_bootstrap <- list(table = tab, fits = fits)

  out_dir <- cfg$project$output_dir %||% "."
  fn <- bl$table_filename %||% "Table_mediation_linear.xlsx"
  fp <- file.path(out_dir, "Tables", fn)
  dir.create(dirname(fp), recursive = TRUE, showWarnings = FALSE)
  if (nrow(tab) && exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = fp, title = sub("\\.xlsx$", "", fn), df_body = tab,
      footnotes = c(
        sprintf("Outcome continuous. Covariates: %s.", paste(gsub("_", " ", covs), collapse = ", ")),
        sprintf("Nonparametric bootstrap %d (seed %d). ACME = indirect; ADE = direct.", boots, seed),
        "Association / mediation estimates only; no causal claim."
      )
    )
  }

  if (isTRUE(bl$figure_enable %||% TRUE) && requireNamespace("ggplot2", quietly = TRUE)) {
    fx <- as.character(bl$figure_exposure %||% expos[[1L]])[1L]
    fm <- as.character(bl$figure_mediator %||% meds[[1L]])[1L]
    obj <- fits[[paste(fx, fm, sep = "|")]]
    if (!is.null(obj) && is.finite(obj$s$d0.p) && obj$s$d0.p < 0.05) {
      s <- obj$s
      a_path <- stats::coef(obj$m_mod)[["X"]]
      b_path <- stats::coef(obj$y_mod)[["M"]]
      fig <- ggplot2::ggplot() +
        ggplot2::annotate("rect", xmin = 0.4, xmax = 2.0, ymin = 3.2, ymax = 4.2,
                          fill = "#FCE8DE", color = "#E07A5F") +
        ggplot2::annotate("text", x = 1.2, y = 3.7, label = gsub("_", " ", fx),
                          fontface = "bold", size = 4.2, family = "serif") +
        ggplot2::annotate("rect", xmin = 4.0, xmax = 6.2, ymin = 3.2, ymax = 4.2,
                          fill = "#FCE8DE", color = "#E07A5F") +
        ggplot2::annotate("text", x = 5.1, y = 3.7, label = gsub("_", " ", fm),
                          fontface = "bold", size = 3.8, family = "serif") +
        ggplot2::annotate("rect", xmin = 7.8, xmax = 9.8, ymin = 3.2, ymax = 4.2,
                          fill = "#FCE8DE", color = "#E07A5F") +
        ggplot2::annotate("text", x = 8.8, y = 3.7, label = gsub("_", " ", y),
                          fontface = "bold", size = 4.2, family = "serif") +
        ggplot2::annotate("segment", x = 2.05, xend = 3.95, y = 3.7, yend = 3.7,
                          arrow = grid::arrow(length = grid::unit(0.18, "cm")), color = "#444444") +
        ggplot2::annotate("segment", x = 6.25, xend = 7.75, y = 3.7, yend = 3.7,
                          arrow = grid::arrow(length = grid::unit(0.18, "cm")), color = "#444444") +
        ggplot2::annotate("segment", x = 2.0, xend = 7.8, y = 3.15, yend = 3.15,
                          arrow = grid::arrow(length = grid::unit(0.18, "cm")), color = "#888888") +
        ggplot2::annotate("text", x = 3.0, y = 4.0,
                          label = sprintf("a = %s", .mlb_fmt_est(a_path)),
                          size = 3.2, family = "serif") +
        ggplot2::annotate("text", x = 7.0, y = 4.0,
                          label = sprintf("b = %s", .mlb_fmt_est(b_path)),
                          size = 3.2, family = "serif") +
        ggplot2::annotate(
          "text", x = 5.0, y = 2.7,
          label = sprintf(
            "Indirect (ACME) = %s %s; P = %s\nDirect (ADE) = %s %s; P = %s\nTotal = %s %s; P = %s",
            .mlb_fmt_est(s$d0), .mlb_fmt_ci(s$d0.ci[1], s$d0.ci[2]), .mlb_fmt_p(s$d0.p),
            .mlb_fmt_est(s$z0), .mlb_fmt_ci(s$z0.ci[1], s$z0.ci[2]), .mlb_fmt_p(s$z0.p),
            .mlb_fmt_est(s$tau.coef), .mlb_fmt_ci(s$tau.ci[1], s$tau.ci[2]), .mlb_fmt_p(s$tau.p)
          ),
          size = 3.1, family = "serif", lineheight = 1.15
        ) +
        ggplot2::coord_cartesian(xlim = c(0, 10.2), ylim = c(2.2, 4.6)) +
        ggplot2::theme_void(base_family = "serif")
      stem <- bl$figure_stem %||% "Figure. Mediation path"
      fig_dir <- file.path(out_dir, "Figures")
      dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
      ff <- if (exists("resolve_plot_font_family", mode = "function")) {
        resolve_plot_font_family("Times New Roman")
      } else {
        "Times"
      }
      ggplot2::ggsave(
        file.path(fig_dir, paste0(stem, ".pdf")),
        fig, width = 9.2, height = 3.6, device = grDevices::cairo_pdf, bg = "white"
      )
    }
  }
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block(
    "mediation_linear_bootstrap",
    block_mediation_linear_bootstrap,
    description = "Linear-outcome mediation with bootstrap CI"
  )
}
