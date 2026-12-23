###############################################################################
#  手写 GEE.R / kml3d_part.R / make_fig3 / step04 一比一绘图函数
#  由 multimorbidity_* blocks source；输出文件名对齐手写 Deliverables
###############################################################################

.mm_hs_fig_dirs <- function(ctx) {
  root <- ctx$config$project$output_dir %||% "Output"
  dirs <- c(
    file.path(root, "Figures", "pdf"),
    file.path(root, "Figures", "HandStyle"),
    file.path(root, "summary_results", "Figures", "pdf")
  )
  for (d in dirs) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  dirs
}

.mm_hs_ggsave <- function(filename, plot, width, height, dirs) {
  for (d in dirs) {
    ggplot2::ggsave(file.path(d, filename), plot, width = width, height = height)
  }
  invisible(TRUE)
}

.mm_hs_map_baseline_group <- function(term, cat_col = "Multimorbidity_cat") {
  x <- sub(paste0("^", cat_col), "", as.character(term))
  ifelse(grepl("Depression.?only|Depression_only", x, ignore.case = TRUE), "Depression only",
  ifelse(grepl("Frailty.?only|Frailty_only|Obesity.?alone", x, ignore.case = TRUE), "Frailty only",
  ifelse(grepl("^Both$|Comorbidity", x, ignore.case = TRUE), "Comorbidity",
  ifelse(grepl("Neither", x, ignore.case = TRUE), "Neither", x))))
}

.mm_hs_map_model <- function(model) {
  m <- as.character(model)
  ifelse(m %in% c("Model1", "Crude", "Crude model"), "Crude model",
  ifelse(m %in% c("Model2", "Model 1"), "Model 1",
  ifelse(m %in% c("Model3", "Model 2"), "Model 2", m)))
}

.mm_hs_sig <- function(p) {
  ifelse(is.na(p), "",
         ifelse(p < 0.001, "***", ifelse(p < 0.01, "**", ifelse(p < 0.05, "*", ""))))
}

## ---- Figure1: 基线四分类三模型森林图（GEE.R）----
.mm_plot_baseline_forest_hand <- function(tab, cat_col, fig_dirs, cohort = "CHARLS") {
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(NULL))
  if (!"OR" %in% names(tab)) return(invisible(NULL))
  plot_dat <- tab[grepl(paste0("^", cat_col), tab$term), , drop = FALSE]
  if (!nrow(plot_dat)) return(invisible(NULL))
  plot_dat$Group <- .mm_hs_map_baseline_group(plot_dat$term, cat_col)
  plot_dat <- plot_dat[plot_dat$Group %in% c("Depression only", "Frailty only", "Comorbidity"), , drop = FALSE]
  plot_dat$model <- factor(.mm_hs_map_model(plot_dat$model),
                           levels = c("Crude model", "Model 1", "Model 2"))
  plot_dat$Group <- factor(plot_dat$Group, levels = c("Depression only", "Frailty only", "Comorbidity"))
  plot_dat$OR_show <- plot_dat$OR
  plot_dat$low_show <- plot_dat$OR_lo
  plot_dat$high_show <- plot_dat$OR_hi
  plot_dat$sig <- .mm_hs_sig(plot_dat$p)
  # 按 model 计算 label_x
  plot_dat <- do.call(rbind, lapply(split(plot_dat, plot_dat$model), function(d) {
    rng <- max(d$high_show, na.rm = TRUE) - min(d$low_show, na.rm = TRUE)
    if (!is.finite(rng) || rng <= 0) rng <- 0.1
    d$label_x <- d$high_show + 0.06 * rng
    d
  }))

  p_forest <- ggplot2::ggplot(plot_dat, ggplot2::aes(x = OR_show, y = Group, color = Group)) +
    ggplot2::geom_vline(xintercept = 1, linetype = 2, color = "grey40") +
    ggplot2::geom_errorbarh(ggplot2::aes(xmin = low_show, xmax = high_show),
                            height = 0.18, linewidth = 0.6) +
    ggplot2::geom_point(size = 2.8) +
    ggplot2::geom_text(ggplot2::aes(x = label_x, label = sig), color = "black", size = 5, hjust = 0) +
    ggplot2::facet_grid(model ~ ., scales = "free_x") +
    ggplot2::scale_color_manual(values = c(
      "Depression only" = "#F4B01C", "Frailty only" = "#56B4E9", "Comorbidity" = "#CC79A7"
    )) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.08, 0.2))) +
    ggplot2::labs(
      title = "Figure 1. GEE estimates for baseline depression-frailty status",
      subtitle = "Reference group: Neither condition",
      x = "Odds Ratio (OR)", y = NULL, color = NULL
    ) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      legend.position = "bottom",
      strip.background = ggplot2::element_rect(fill = "grey95", color = "grey60"),
      axis.text.y = ggplot2::element_text(size = 11),
      plot.title = ggplot2::element_text(face = "bold")
    )
  .mm_hs_ggsave("Figure1_ForestPlot_ThreeModels.pdf", p_forest, 9, 8, fig_dirs)
  # 兼容旧文件名
  .mm_hs_ggsave("Figure 2. Baseline multimorbidity GEE.pdf", p_forest, 9, 8, fig_dirs)
  invisible(p_forest)
}

## ---- Fig1: CH + spaghetti（kml3d_part.R）----
.mm_plot_traj_fig1_kmlstyle <- function(mat_z, waves, cluster_vec, ids, mat_raw,
                                        col_a, col_b, ch_tab, cohort, fig_dirs,
                                        seed = 20260331L, nb_redraw = 25L,
                                        fr_cut = 0.25, dep_cut = 10) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(NULL))
  if (!requireNamespace("patchwork", quietly = TRUE)) {
    tryCatch(utils::install.packages("patchwork", repos = "https://cloud.r-project.org", quiet = TRUE),
             error = function(e) NULL)
  }
  best_k <- length(unique(cluster_vec))
  letters_lab <- LETTERS[seq_len(best_k)]
  # 簇命名：对齐手写 kml3d_part（均值相对切点 → Non/Both/...）
  n_w <- length(waves)
  fr_cut <- suppressWarnings(as.numeric(fr_cut)[1L]); if (!is.finite(fr_cut)) fr_cut <- 0.25
  dep_cut <- suppressWarnings(as.numeric(dep_cut)[1L]); if (!is.finite(dep_cut)) dep_cut <- 10
  cl_df <- data.frame(
    cluster = as.integer(cluster_vec),
    mean_fr = rowMeans(mat_raw[, seq_len(n_w), drop = FALSE], na.rm = TRUE),
    mean_dep = rowMeans(mat_raw[, n_w + seq_len(n_w), drop = FALSE], na.rm = TRUE)
  )
  agg <- stats::aggregate(cbind(mean_fr, mean_dep) ~ cluster, cl_df, mean)
  # Letter / Severity 按 mean_fr, mean_dep 升序
  o <- order(agg$mean_fr, agg$mean_dep)
  agg <- agg[o, , drop = FALSE]
  agg$Letter <- letters_lab[seq_len(nrow(agg))]
  agg$Joint_Severity <- seq_len(nrow(agg))
  fr_lev <- ifelse(agg$mean_fr >= fr_cut, "Frailty", "Non Frailty")
  dep_lev <- ifelse(agg$mean_dep >= dep_cut, "Depression", "Non Depression")
  agg$Joint_Trajectory_Group <- ifelse(
    fr_lev == "Non Frailty" & dep_lev == "Non Depression", "Non Depression, Non Frailty",
    ifelse(fr_lev == "Non Frailty" & dep_lev == "Depression", "Depression only",
    ifelse(fr_lev == "Frailty" & dep_lev == "Non Depression", "Frailty only",
           "Both Depression and Frailty"))
  )
  # 同名时加字母区分
  dup <- duplicated(agg$Joint_Trajectory_Group) | duplicated(agg$Joint_Trajectory_Group, fromLast = TRUE)
  if (any(dup)) {
    agg$Joint_Trajectory_Group[dup] <- paste0(agg$Joint_Trajectory_Group[dup], " (", agg$Letter[dup], ")")
  }

  # CH by reroll：对每个 k 多抽 nb_redraw 次（对齐手写）
  k_cand <- if (!is.null(ch_tab) && nrow(ch_tab)) as.integer(ch_tab$k) else 2:min(8L, nrow(mat_z) - 1L)
  k_cand <- unique(k_cand[k_cand >= 2L & k_cand < nrow(mat_z)])
  ch_rows <- list()
  for (k in k_cand) {
    for (rr in seq_len(as.integer(nb_redraw)[1L])) {
      set.seed(as.integer(seed)[1L] + k * 1000L + rr)
      km <- tryCatch(stats::kmeans(mat_z, centers = k, nstart = 1L, iter.max = 50L), error = function(e) NULL)
      if (is.null(km)) next
      ch <- .mm_calinski_harabasz(mat_z, km$cluster)
      ch_rows[[length(ch_rows) + 1L]] <- data.frame(k = k, reroll = rr, calinski_harabasz = ch)
    }
  }
  ch_long <- if (length(ch_rows)) do.call(rbind, ch_rows) else {
    data.frame(k = ch_tab$k, reroll = 1L, calinski_harabasz = ch_tab$CH)
  }

  p_ch_reroll <- ggplot2::ggplot(
    ch_long[!is.na(ch_long$calinski_harabasz), ],
    ggplot2::aes(x = reroll, y = calinski_harabasz, color = factor(k), group = factor(k))
  ) +
    ggplot2::geom_line(linewidth = 0.5) +
    ggplot2::labs(title = "Calinski-Harabasz (by reroll)", x = "Rerolling",
                  y = "Calinski-Harabasz", color = "k") +
    ggplot2::theme_bw(base_size = 10) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", size = 10))

  # long for spaghetti
  long <- do.call(rbind, lapply(seq_along(ids), function(i) {
    data.frame(
      ID = ids[i],
      Joint_Cluster = as.integer(cluster_vec[i]),
      wave = waves,
      time_ord = seq_along(waves),
      Frailty = as.numeric(mat_raw[i, seq_len(n_w)]),
      Depression_total = as.numeric(mat_raw[i, n_w + seq_len(n_w)]),
      stringsAsFactors = FALSE
    )
  }))
  long <- merge(long, agg[, c("cluster", "Letter", "Joint_Trajectory_Group")],
                by.x = "Joint_Cluster", by.y = "cluster", all.x = TRUE)
  set.seed(as.integer(seed)[1L])
  spaghetti_dat <- do.call(rbind, lapply(split(long, long$Joint_Cluster), function(d) {
    keep_ids <- unique(d$ID)
    if (length(keep_ids) > 100L) keep_ids <- sample(keep_ids, 100L)
    d[d$ID %in% keep_ids, , drop = FALSE]
  }))
  mean_lines <- stats::aggregate(
    cbind(Frailty, Depression_total) ~ Joint_Cluster + wave + time_ord + Letter + Joint_Trajectory_Group,
    data = long, FUN = mean, na.rm = TRUE
  )
  cols <- grDevices::hcl.colors(best_k, "Dark 3")
  names(cols) <- as.character(sort(unique(cluster_vec)))
  leg_labs <- agg$Joint_Trajectory_Group[match(as.integer(names(cols)), agg$cluster)]

  p_spag_frailty <- ggplot2::ggplot() +
    ggplot2::geom_line(data = spaghetti_dat,
                       ggplot2::aes(x = time_ord, y = Frailty, group = ID),
                       alpha = 0.12, linewidth = 0.25, color = "grey20") +
    ggplot2::geom_line(data = mean_lines,
                       ggplot2::aes(x = time_ord, y = Frailty, color = factor(Joint_Cluster), group = Joint_Cluster),
                       linewidth = 1.1) +
    ggplot2::geom_point(data = mean_lines,
                        ggplot2::aes(x = time_ord, y = Frailty, color = factor(Joint_Cluster)), size = 2.2) +
    ggplot2::geom_text(
      data = mean_lines[mean_lines$time_ord == max(mean_lines$time_ord), ],
      ggplot2::aes(x = time_ord + 0.12, y = Frailty, label = Letter, color = factor(Joint_Cluster)),
      size = 3, fontface = "bold", show.legend = FALSE
    ) +
    ggplot2::scale_x_continuous(breaks = seq_along(waves), labels = seq_along(waves)) +
    ggplot2::scale_color_manual(values = cols, labels = leg_labs) +
    ggplot2::labs(x = "Times", y = "Frailty Index", color = NULL, title = "Frailty trajectories") +
    ggplot2::theme_bw(base_size = 10) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", size = 10),
                   legend.position = "top", legend.text = ggplot2::element_text(size = 8))

  p_spag_bmi <- ggplot2::ggplot() +
    ggplot2::geom_line(data = spaghetti_dat,
                       ggplot2::aes(x = time_ord, y = Depression_total, group = ID),
                       alpha = 0.12, linewidth = 0.25, color = "grey20") +
    ggplot2::geom_line(data = mean_lines,
                       ggplot2::aes(x = time_ord, y = Depression_total, color = factor(Joint_Cluster), group = Joint_Cluster),
                       linewidth = 1.1) +
    ggplot2::geom_point(data = mean_lines,
                        ggplot2::aes(x = time_ord, y = Depression_total, color = factor(Joint_Cluster)), size = 2.2) +
    ggplot2::geom_text(
      data = mean_lines[mean_lines$time_ord == max(mean_lines$time_ord), ],
      ggplot2::aes(x = time_ord + 0.12, y = Depression_total, label = Letter, color = factor(Joint_Cluster)),
      size = 3, fontface = "bold", show.legend = FALSE
    ) +
    ggplot2::scale_x_continuous(breaks = seq_along(waves), labels = seq_along(waves)) +
    ggplot2::scale_color_manual(values = cols, labels = leg_labs) +
    ggplot2::labs(x = "Times", y = "CES-D score", color = NULL, title = "Depression trajectories") +
    ggplot2::theme_bw(base_size = 10) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", size = 10),
                   legend.position = "top", legend.text = ggplot2::element_text(size = 8))

  if (requireNamespace("patchwork", quietly = TRUE)) {
    p_kml <- (p_ch_reroll | (p_spag_frailty / p_spag_bmi)) +
      patchwork::plot_layout(widths = c(1, 1.4)) +
      patchwork::plot_annotation(
        title = paste0(cohort, " joint trajectories (Frailty + Depression (CES-D)), n=", length(ids)),
        theme = ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, size = 11))
      )
  } else {
    p_kml <- p_spag_frailty
  }
  .mm_hs_ggsave("Figure_KMLstyle_CH_and_Spaghetti.pdf", p_kml, 12, 8, fig_dirs)
  .mm_hs_ggsave("Fig1_KMLstyle_CH_Spaghetti.pdf", p_kml, 12, 8, fig_dirs)
  invisible(list(plot = p_kml, cluster_names = agg, mean_lines = mean_lines, long = long))
}

## ---- Fig2 / Figure 3: 当前双面板版式 + 均值±SD ribbon（对齐 Joint_Trajectory_Plot 带宽定义）----
.mm_plot_traj_fig2_by_wave <- function(long, cohort, fig_dirs, base_size = 11) {
  if (!requireNamespace("ggplot2", quietly = TRUE) || is.null(long) || !nrow(long)) return(invisible(NULL))
  summ <- do.call(rbind, lapply(split(long, list(long$Joint_Trajectory_Group, long$wave), drop = TRUE), function(d) {
    data.frame(
      Joint_Trajectory_Group = d$Joint_Trajectory_Group[1],
      wave = d$wave[1],
      Frailty_m = mean(d$Frailty, na.rm = TRUE),
      Frailty_sd = stats::sd(d$Frailty, na.rm = TRUE),
      Dep_m = mean(d$Depression_total, na.rm = TRUE),
      Dep_sd = stats::sd(d$Depression_total, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  }))
  overall <- do.call(rbind, lapply(split(long, long$wave), function(d) {
    data.frame(
      wave = d$wave[1],
      Frailty_m = mean(d$Frailty, na.rm = TRUE),
      Dep_m = mean(d$Depression_total, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  }))
  grp_levels <- sort(unique(as.character(summ$Joint_Trajectory_Group)))
  purples <- grDevices::colorRampPalette(c("#C5B3E0", "#5C3D7A"))(max(length(grp_levels), 1L))
  names(purples) <- grp_levels

  p_fr <- ggplot2::ggplot(summ, ggplot2::aes(x = factor(wave), y = Frailty_m,
                                             color = Joint_Trajectory_Group, group = Joint_Trajectory_Group)) +
    ggplot2::geom_ribbon(
      ggplot2::aes(ymin = Frailty_m - Frailty_sd, ymax = Frailty_m + Frailty_sd,
                   fill = Joint_Trajectory_Group),
      alpha = 0.2, color = NA
    ) +
    ggplot2::geom_line(linewidth = 0.9) + ggplot2::geom_point(size = 2) +
    ggplot2::geom_line(data = overall, ggplot2::aes(x = factor(wave), y = Frailty_m, group = 1),
                       inherit.aes = FALSE, linetype = "dashed", color = "grey45", linewidth = 0.6) +
    ggplot2::geom_point(data = overall, ggplot2::aes(x = factor(wave), y = Frailty_m),
                        inherit.aes = FALSE, color = "grey45", size = 2) +
    ggplot2::scale_color_manual(values = purples, name = "Joint Trajectory Group") +
    ggplot2::scale_fill_manual(values = purples, name = "Joint Trajectory Group") +
    # 文案对齐手写 kml3d_part.R → Joint_Trajectory_Plot.pdf
    ggplot2::labs(title = "Frailty Trajectories by Joint Cluster",
                  x = "Wave", y = "Mean Frailty Index") +
    ggplot2::theme_bw(base_size = base_size) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, size = base_size + 1),
                   legend.position = "bottom",
                   legend.text = ggplot2::element_text(size = base_size - 2))

  p_dep <- ggplot2::ggplot(summ, ggplot2::aes(x = factor(wave), y = Dep_m,
                                              color = Joint_Trajectory_Group, group = Joint_Trajectory_Group)) +
    ggplot2::geom_ribbon(
      ggplot2::aes(ymin = Dep_m - Dep_sd, ymax = Dep_m + Dep_sd,
                   fill = Joint_Trajectory_Group),
      alpha = 0.2, color = NA
    ) +
    ggplot2::geom_line(linewidth = 0.9) + ggplot2::geom_point(size = 2) +
    ggplot2::geom_line(data = overall, ggplot2::aes(x = factor(wave), y = Dep_m, group = 1),
                       inherit.aes = FALSE, linetype = "dashed", color = "grey45", linewidth = 0.6) +
    ggplot2::geom_point(data = overall, ggplot2::aes(x = factor(wave), y = Dep_m),
                        inherit.aes = FALSE, color = "grey45", size = 2) +
    ggplot2::scale_color_manual(values = purples, name = "Joint Trajectory Group") +
    ggplot2::scale_fill_manual(values = purples, name = "Joint Trajectory Group") +
    ggplot2::labs(title = "Depression Trajectories by Joint Cluster",
                  x = "Wave", y = "Mean CES-D score") +
    ggplot2::theme_bw(base_size = base_size) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, size = base_size + 1),
                   legend.position = "bottom",
                   legend.text = ggplot2::element_text(size = base_size - 2))

  if (requireNamespace("patchwork", quietly = TRUE)) {
    p <- p_fr + p_dep +
      patchwork::plot_layout(ncol = 2, guides = "collect") +
      patchwork::plot_annotation(
        title = paste0("Figure 1: Joint Frailty-Depression Trajectory Clusters (KmL3D) - ", cohort),
        theme = ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", hjust = 0.5, size = base_size + 3))
      )
  } else p <- p_fr
  .mm_hs_ggsave("Fig2_Trajectories_Frailty_Depression_by_Wave.pdf", p, 16, 7, fig_dirs)
  .mm_hs_ggsave("Fig_Trajectories_Frailty_Depression_by_Wave.pdf", p, 16, 7, fig_dirs)
  .mm_hs_ggsave("Figure 3. Joint trajectories Kml3D.pdf", p, 16, 7, fig_dirs)
  .mm_hs_ggsave("Joint_Trajectory_Plot.pdf", p, 16, 7, fig_dirs)
  invisible(p)
}

## ---- Fig3: 轨迹 GEE 三模型森林（organize_results make_forest）----
.mm_plot_traj_fig3_forest <- function(tab, cl_col, fig_dirs, cohort = "CHARLS",
                                      analysis_label = "Main Analysis",
                                      ref_lab = NULL, group_labels = NULL) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(NULL))
  if (!"OR" %in% names(tab)) return(invisible(NULL))
  d <- tab[grepl(paste0("^", cl_col), tab$term) | grepl("^cluster", tab$term), , drop = FALSE]
  if (!nrow(d)) return(invisible(NULL))
  d$Group <- sub(paste0("^", cl_col), "", d$term)
  d$Group <- sub("^cluster", "", d$Group)
  if (!is.null(group_labels) && length(group_labels)) {
    map <- group_labels
    d$Group <- ifelse(d$Group %in% names(map), map[d$Group], d$Group)
  }
  d$Model <- factor(.mm_hs_map_model(d$model), levels = c("Crude model", "Model 1", "Model 2"))
  d$sig <- .mm_hs_sig(d$p)
  d$estimate_exp <- d$OR
  d$conf.low_exp <- d$OR_lo
  d$conf.high_exp <- d$OR_hi

  p <- ggplot2::ggplot(d, ggplot2::aes(x = estimate_exp, y = Group, color = Group)) +
    ggplot2::geom_vline(xintercept = 1, linetype = 2, color = "grey40") +
    ggplot2::geom_errorbarh(ggplot2::aes(xmin = conf.low_exp, xmax = conf.high_exp), height = 0.18) +
    ggplot2::geom_point(size = 2.8) +
    ggplot2::geom_text(ggplot2::aes(x = conf.high_exp * 1.15, label = sig),
                       color = "black", size = 5, hjust = 0) +
    ggplot2::facet_wrap(~Model, ncol = 1, scales = "free_x") +
    ggplot2::scale_x_log10() +
    ggplot2::labs(
      title = paste0(cohort, " ", analysis_label, ": Joint Frailty-Depression trajectories and sarcopenia"),
      subtitle = paste0("Reference: ", ref_lab %||% "lowest joint burden"),
      x = "OR (log scale)", y = NULL, color = NULL
    ) +
    ggplot2::theme_bw(base_size = 12) +
    ggplot2::theme(legend.position = "none",
                   plot.title = ggplot2::element_text(face = "bold", hjust = 0.5))
  .mm_hs_ggsave("Fig3_Forest_OR.pdf", p, 10, 9, fig_dirs)
  .mm_hs_ggsave("Fig_Forest_GEE_OR_Main.pdf", p, 10, 9, fig_dirs)
  .mm_hs_ggsave("Figure 4. Trajectory GEE forest.pdf", p, 10, 9, fig_dirs)
  invisible(p)
}

## ---- 亚组森林（step04 ForestPlot_Subgroup_Rigorous，完整严谨）----
.mm_plot_subgroup_forest_rigorous <- function(sub_res, fig_dirs, forest_dir,
                                              cohort = "CHARLS", best_k = NA,
                                              ref_lbl = "reference",
                                              baseline_wave = NA,
                                              follow_waves = character(0)) {
  if (!requireNamespace("ggplot2", quietly = TRUE) || is.null(sub_res) || !nrow(sub_res)) {
    return(invisible(NULL))
  }
  need <- c("estimate_exp", "conf.low_exp", "conf.high_exp", "Variable", "Subgroup",
            "Joint_Trajectory_Group", "Sig")
  if (!all(need %in% names(sub_res))) return(invisible(NULL))

  fd <- sub_res
  fd$block <- paste0(fd$Variable, " | ", fd$Subgroup)

  # 分面顺序：按 Joint_Severity
  if ("Joint_Severity" %in% names(fd)) {
    ord <- unique(fd[order(fd$Joint_Severity), c("Joint_Trajectory_Group", "Joint_Severity")])
    facet_levels <- as.character(ord$Joint_Trajectory_Group)
  } else {
    facet_levels <- unique(as.character(fd$Joint_Trajectory_Group))
  }
  fd$Joint_Trajectory_Group <- factor(fd$Joint_Trajectory_Group, levels = facet_levels)
  fd <- fd[order(fd$Joint_Trajectory_Group, fd$Variable, fd$Subgroup), , drop = FALSE]
  fd$block <- factor(fd$block, levels = rev(unique(as.character(fd$block))))

  plot_or_min <- 0.05; plot_or_max <- 5
  xmin <- max(plot_or_min, min(fd$conf.low_exp, na.rm = TRUE) * 0.90)
  xmax <- min(plot_or_max, max(fd$conf.high_exp, na.rm = TRUE) * 1.30)
  if (!is.finite(xmin) || xmin <= 0) xmin <- plot_or_min
  if (!is.finite(xmax) || xmax <= xmin) xmax <- max(2, xmin * 2)
  xmin <- min(xmin, 1); xmax <- max(xmax, 1.5)
  plot_xlim <- c(xmin, xmax)
  candidate_breaks <- c(0.05, 0.10, 0.20, 0.25, 0.50, 1, 2, 4, 5)
  plot_breaks <- candidate_breaks[candidate_breaks >= plot_xlim[1] & candidate_breaks <= plot_xlim[2]]
  if (length(plot_breaks) < 3) {
    plot_breaks <- c(0.1, 0.5, 1, 2, 4)
    plot_breaks <- plot_breaks[plot_breaks >= plot_xlim[1] & plot_breaks <= plot_xlim[2]]
  }
  fd$label_x <- pmin(fd$conf.high_exp * 1.08, plot_xlim[2] * 0.97)

  fmt_axis_num <- function(x) {
    out <- format(x, scientific = FALSE, trim = TRUE)
    sub("\\.0+$", "", out)
  }

  p <- ggplot2::ggplot(fd, ggplot2::aes(x = estimate_exp, y = block)) +
    ggplot2::facet_wrap(~ Joint_Trajectory_Group, ncol = 2, scales = "free_y") +
    ggplot2::geom_vline(xintercept = 1, linetype = 2, color = "gray40") +
    ggplot2::geom_errorbarh(
      ggplot2::aes(xmin = conf.low_exp, xmax = conf.high_exp),
      height = 0.18, linewidth = 0.5, color = "#4A74C9"
    ) +
    ggplot2::geom_point(size = 2.6, color = "#4A74C9") +
    ggplot2::geom_text(
      ggplot2::aes(x = label_x, label = Sig),
      color = "black", size = 3.6, hjust = 0
    ) +
    ggplot2::scale_x_log10(
      limits = plot_xlim, breaks = plot_breaks, labels = fmt_axis_num,
      expand = ggplot2::expansion(mult = c(0.02, 0.15))
    ) +
    ggplot2::labs(
      title = paste0(cohort, " Subgroup Forest Plot (Non-reference vs Reference; k=", best_k, ")"),
      subtitle = paste0(
        "Reference: ", ref_lbl,
        ". Subgroup variables from baseline wave ", baseline_wave,
        "; GEE outcome from follow-up waves ", paste(follow_waves, collapse = ", "),
        ". Each facet = one non-reference trajectory vs reference."
      ),
      x = "Odds Ratio (95% CI, log scale)", y = NULL
    ) +
    ggplot2::theme_bw(base_size = 11) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", hjust = 0.5),
      plot.subtitle = ggplot2::element_text(hjust = 0.5),
      panel.grid.minor.x = ggplot2::element_blank(),
      strip.text = ggplot2::element_text(face = "bold", size = 9)
    )

  n_facets <- length(levels(fd$Joint_Trajectory_Group))
  max_rows <- max(table(fd$Joint_Trajectory_Group))
  plot_h <- min(28, max(7, 2.2 + 0.42 * max_rows) * ceiling(n_facets / 2) / 1.15)
  plot_w <- if (n_facets <= 2) 11 else 13

  dirs <- unique(c(as.character(fig_dirs), forest_dir))
  dirs <- dirs[nzchar(dirs) & !is.na(dirs)]
  .mm_hs_ggsave("ForestPlot_Subgroup_Rigorous.pdf", p, plot_w, plot_h, dirs)
  .mm_hs_ggsave("Figure_Trajectory_Subgroup_Forest.pdf", p, plot_w, plot_h, dirs)
  .mm_hs_ggsave("Figure 3. Figure_Trajectory_Subgroup_Forest.pdf", p, plot_w, plot_h, dirs)
  invisible(p)
}
