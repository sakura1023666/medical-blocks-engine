###############################################################################
#  latent_profile_standardized_profiles — 标准化类均值剖面图（须画出全部 K 条曲线）
#
#  register_block: "latent_profile_standardized_profiles"
#  典型位置: latent_profile_tidylpa 之后
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$imputed %||% ctx$data$cleaned（含 class_col 与 items）
#  require_results = ctx$results$latent_profile$best_k
#
#  latent_profile_standardized_profiles = list(
#    enable = TRUE,
#    items = NULL,                  # NULL → latent_profile$items
#    class_col = NULL,              # NULL → latent_profile$class_col
#    item_labels = NULL,            # 展示名；禁止编程下划线
#    figure_stem = "Figure S2. LPA profiles"
#  )
#
#  出图后断言曲线条数 == K；缺类即停（曾出现 G=5 只画出 4 条）
###############################################################################

block_latent_profile_standardized_profiles <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$latent_profile_standardized_profiles %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("latent_profile_standardized_profiles: 需要 ggplot2", call. = FALSE)
  }

  data <- ctx$data$imputed %||% ctx$data$cleaned
  lp <- ctx$results$latent_profile %||% list()
  items <- as.character(bl$items %||% lp$items %||% character(0))
  class_col <- as.character(bl$class_col %||% lp$class_col %||% "LPA_class")[1L]
  items <- items[items %in% names(data)]
  if (is.null(data) || !class_col %in% names(data) || length(items) < 2L) {
    stop("latent_profile_standardized_profiles: 缺 class_col 或 items", call. = FALSE)
  }

  keep <- stats::complete.cases(data[, c(items, class_col), drop = FALSE])
  df <- data[keep, , drop = FALSE]
  cls <- as.integer(df[[class_col]])
  k <- as.integer(lp$best_k %||% max(cls, na.rm = TRUE))
  if (length(unique(cls)) != k) {
    stop("latent_profile_standardized_profiles: 分类数 ", length(unique(cls)),
         " != K=", k, call. = FALSE)
  }

  X <- as.data.frame(lapply(df[items], function(z) suppressWarnings(as.numeric(z))))
  Z <- as.data.frame(scale(X))
  labs <- as.character(bl$item_labels %||% gsub("_", " ", items, fixed = TRUE))
  if (length(labs) != length(items)) labs <- gsub("_", " ", items, fixed = TRUE)
  names(Z) <- labs

  means <- lapply(seq_len(k), function(kk) {
    colMeans(Z[cls == kk, , drop = FALSE], na.rm = TRUE)
  })
  plot_df <- do.call(rbind, lapply(seq_len(k), function(i) {
    data.frame(
      Class = factor(paste("Class", i), levels = paste("Class", seq_len(k))),
      item = factor(labs, levels = labs),
      mean = as.numeric(means[[i]]),
      stringsAsFactors = FALSE
    )
  }))
  n_series <- length(unique(plot_df$Class))
  if (n_series != k) {
    stop("latent_profile_standardized_profiles: 剖面曲线 ", n_series, " != K=", k,
         call. = FALSE)
  }

  font_f <- if (exists("resolve_plot_font_family", mode = "function")) {
    resolve_plot_font_family("Times New Roman")
  } else {
    "serif"
  }
  p <- ggplot2::ggplot(plot_df, ggplot2::aes(item, mean, group = Class, colour = Class)) +
    ggplot2::geom_hline(yintercept = 0, linetype = "dashed", colour = "grey55") +
    ggplot2::geom_line(linewidth = 0.9) +
    ggplot2::geom_point(size = 2) +
    ggplot2::labs(
      title = sprintf("LPA profiles (G = %d, standardized)", k),
      x = NULL, y = "Mean standardized score", colour = NULL
    ) +
    ggplot2::theme_bw(base_family = font_f) +
    ggplot2::theme(
      axis.text.x = ggplot2::element_text(angle = 25, hjust = 1),
      legend.position = "bottom"
    )

  fig_dir <- file.path(ctx$output_dir %||% ".", "Figures")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  stem <- as.character(bl$figure_stem %||% "Figure S2. LPA profiles")[1L]
  ggplot2::ggsave(file.path(fig_dir, paste0(stem, ".pdf")), p,
                  width = 8.2, height = 4.8, device = grDevices::cairo_pdf)
  ctx$results$latent_profile_standardized_profiles <- list(k = k, n_series = n_series)
  cli::cli_alert_success("latent_profile_standardized_profiles: K={k} 曲线={n_series}")
  ctx
}

register_block(
  "latent_profile_standardized_profiles",
  block_latent_profile_standardized_profiles,
  "标准化潜剖面类均值图（强制画出全部 K 类）"
)
