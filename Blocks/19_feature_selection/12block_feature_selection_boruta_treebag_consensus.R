###############################################################################
#  feature_selection_boruta_treebag_consensus — Boruta ∩ Treebag 共识 + 审计图
#
#  register_block: "feature_selection_boruta_treebag_consensus"
#  方法目录: Blocks/19_feature_selection/
#  仅在训练集筛选；强制保留特征可配。禁止课题目录再写一套 Boruta/Treebag。
#
#  config$feature_selection_boruta_treebag_consensus = list(
#    enable = TRUE,
#    outcome_col = "event",
#    candidates = NULL,             # NULL → 除结局/ID/split 外数值列
#    force_keep = character(0),
#    target_n_min = 6L,
#    target_n_max = 8L,
#    boruta_max_runs = 200L,
#    boruta_ntree = 500L,
#    treebag_nbagg = 100L,
#    seed = 42L,
#    figure_stem = "Figure S1. Boruta Treebag"
#  )
###############################################################################

.fsbtc_disp <- function(x) gsub("_", " ", as.character(x), fixed = TRUE)

block_feature_selection_boruta_treebag_consensus <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$feature_selection_boruta_treebag_consensus %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)
  if (!requireNamespace("Boruta", quietly = TRUE) || !requireNamespace("caret", quietly = TRUE)) {
    stop("feature_selection_boruta_treebag_consensus: 需要 Boruta 与 caret", call. = FALSE)
  }
  data <- ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data)) stop("feature_selection_boruta_treebag_consensus: 无训练数据", call. = FALSE)
  ycol <- as.character(bl$outcome_col %||% "event")[1L]
  if (!ycol %in% names(data)) stop("缺结局列 ", ycol, call. = FALSE)
  cand <- as.character(bl$candidates %||% character(0))
  if (!length(cand)) {
    drop <- unique(c(ycol, cfg$data$id_column %||% "ID", "split", "Group"))
    cand <- setdiff(names(data), drop)
  }
  cand <- cand[cand %in% names(data)]
  force_keep <- intersect(as.character(bl$force_keep %||% character(0)), cand)
  nmin <- as.integer(bl$target_n_min %||% 6L)
  nmax <- as.integer(bl$target_n_max %||% 8L)
  seed <- as.integer(bl$seed %||% 42L)
  set.seed(seed)

  fs_x <- data[, cand, drop = FALSE]
  for (cn in names(fs_x)) {
    if (is.character(fs_x[[cn]]) || is.factor(fs_x[[cn]])) {
      fs_x[[cn]] <- suppressWarnings(as.numeric(fs_x[[cn]]))
    }
  }
  fs_y <- factor(as.integer(data[[ycol]]), levels = c(0L, 1L), labels = c("ctrl", "case"))
  fs_df <- cbind(fs_x, event = as.integer(data[[ycol]]))

  bt <- Boruta::Boruta(
    event ~ ., data = fs_df,
    maxRuns = as.integer(bl$boruta_max_runs %||% 200L),
    doTrace = 0L,
    ntree = as.integer(bl$boruta_ntree %||% 500L)
  )
  boruta_conf <- Boruta::getSelectedAttributes(bt, withTentative = FALSE)
  boruta_tent <- setdiff(Boruta::getSelectedAttributes(bt, withTentative = TRUE), boruta_conf)
  boruta_imp <- Boruta::attStats(bt)

  tb_ctrl <- caret::trainControl(method = "cv", number = 5L)
  tb_fit <- caret::train(
    x = fs_x, y = fs_y, method = "treebag", metric = "Accuracy",
    trControl = tb_ctrl, nbagg = as.integer(bl$treebag_nbagg %||% 100L)
  )
  tb_vi <- caret::varImp(tb_fit, scale = TRUE)$importance
  tb_vi$feature <- rownames(tb_vi)
  imp_col <- if ("Overall" %in% names(tb_vi)) "Overall" else names(tb_vi)[1L]
  tb_vi <- tb_vi[order(-tb_vi[[imp_col]]), , drop = FALSE]
  tb_cut <- stats::median(tb_vi[[imp_col]], na.rm = TRUE)
  treebag_sel <- tb_vi$feature[tb_vi[[imp_col]] >= tb_cut]
  if (length(treebag_sel) < nmin) treebag_sel <- utils::head(tb_vi$feature, nmin)

  consensus <- intersect(boruta_conf, treebag_sel)
  final_feats <- unique(c(force_keep, consensus))
  final_feats <- final_feats[final_feats %in% cand]
  pool_rank <- unique(c(boruta_conf, boruta_tent, treebag_sel, tb_vi$feature))
  pool_rank <- pool_rank[pool_rank %in% cand]
  pool_rank <- pool_rank[order(match(pool_rank, tb_vi$feature))]
  while (length(final_feats) < nmin && length(pool_rank)) {
    add <- setdiff(pool_rank, final_feats)[1L]
    if (is.na(add)) break
    final_feats <- c(final_feats, add)
  }
  if (length(final_feats) > nmax) {
    extra <- setdiff(final_feats, force_keep)
    extra <- extra[order(match(extra, tb_vi$feature))]
    keep_n <- nmax - length(force_keep)
    final_feats <- unique(c(force_keep, utils::head(extra, max(0L, keep_n))))
  }
  final_feats <- final_feats[final_feats %in% cand]

  audit <- data.frame(
    feature = cand,
    boruta_decision = as.character(boruta_imp[cand, "decision"]),
    boruta_meanImp = as.numeric(boruta_imp[cand, "meanImp"]),
    in_boruta_confirmed = cand %in% boruta_conf,
    in_boruta_tentative = cand %in% boruta_tent,
    in_treebag = cand %in% treebag_sel,
    treebag_importance = as.numeric(tb_vi[[imp_col]][match(cand, tb_vi$feature)]),
    in_consensus = cand %in% consensus,
    in_final = cand %in% final_feats,
    force_kept = cand %in% force_keep,
    stringsAsFactors = FALSE
  )

  ctx$results$feature_selection_final <- final_feats
  ctx$results$feature_selection_by_model <- list(boruta = boruta_conf, treebag = treebag_sel)
  ctx$results$fs_boruta_treebag_audit <- audit
  ctx$results$boruta_model <- bt
  ctx$results$treebag_model <- tb_fit

  out_dir <- cfg$project$output_dir %||% "."
  utils::write.csv(audit, file.path(out_dir, "fs_boruta_treebag_audit.csv"), row.names = FALSE)
  utils::write.csv(
    data.frame(feature = final_feats, stringsAsFactors = FALSE),
    file.path(out_dir, "ml_final_features.csv"), row.names = FALSE
  )

  if (requireNamespace("ggplot2", quietly = TRUE)) {
    font_f <- if (exists("resolve_plot_font_family", mode = "function")) {
      resolve_plot_font_family("Times New Roman")
    } else {
      "serif"
    }
    audit$label <- .fsbtc_disp(audit$feature)
    audit$selected <- audit$in_final
    audit$boruta_decision <- factor(
      audit$boruta_decision, levels = c("Confirmed", "Tentative", "Rejected")
    )
    audit$boruta_meanImp <- pmax(as.numeric(audit$boruta_meanImp), 0)
    audit <- audit[order(-audit$treebag_importance, na.last = TRUE), ]
    audit$label <- factor(audit$label, levels = rev(unique(as.character(audit$label))))
    theme_pub <- ggplot2::theme_classic(base_family = font_f, base_size = 10) +
      ggplot2::theme(
        plot.title = ggplot2::element_text(face = "bold", size = 12, hjust = 0),
        legend.position = "top",
        legend.title = ggplot2::element_blank()
      )
    p_a <- ggplot2::ggplot(audit, ggplot2::aes(label, treebag_importance, fill = selected)) +
      ggplot2::geom_col(width = 0.78, color = NA) +
      ggplot2::coord_flip() +
      ggplot2::scale_fill_manual(
        values = c(`TRUE` = "#1B4F72", `FALSE` = "#D0D5DB"),
        breaks = c(TRUE, FALSE),
        labels = c("Final model", "Not retained")
      ) +
      ggplot2::labs(x = NULL, y = "Treebag relative importance", title = "A") +
      theme_pub
    p_b <- ggplot2::ggplot(audit, ggplot2::aes(label, boruta_meanImp, fill = boruta_decision)) +
      ggplot2::geom_col(width = 0.78, color = NA) +
      ggplot2::geom_point(
        data = audit[audit$selected, , drop = FALSE],
        ggplot2::aes(label, boruta_meanImp),
        inherit.aes = FALSE, shape = 23, size = 2.0, fill = "#922B21", color = "#922B21"
      ) +
      ggplot2::coord_flip() +
      ggplot2::scale_fill_manual(
        values = c(Confirmed = "#1B4F72", Tentative = "#E67E22", Rejected = "#D0D5DB"),
        drop = FALSE
      ) +
      ggplot2::labs(x = NULL, y = "Boruta mean importance", title = "B") +
      theme_pub
    fig_dir <- file.path(out_dir, "Figures")
    dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
    stem <- bl$figure_stem %||% "Figure S1. Boruta Treebag"
    out_pdf <- file.path(fig_dir, paste0(stem, ".pdf"))
    if (requireNamespace("gridExtra", quietly = TRUE)) {
      grDevices::cairo_pdf(out_pdf, width = 8.6, height = 5.0, family = font_f)
      gridExtra::grid.arrange(p_a, p_b, ncol = 2, widths = c(1.05, 1))
      grDevices::dev.off()
    } else {
      ggplot2::ggsave(out_pdf, p_a, width = 7.2, height = 5.4,
                      device = grDevices::cairo_pdf, bg = "white")
    }
  }
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block(
    "feature_selection_boruta_treebag_consensus",
    block_feature_selection_boruta_treebag_consensus,
    description = "Boruta intersection Treebag consensus with audit figure"
  )
}
