###############################################################################
# literature_trajectory_joint_pub.R — 联合轨迹发病 对标文献版式产物
#   （Liu et al. 2026 "Joint longitudinal trajectories..." Fig1-5 / ST1-8）
#
# 图面板（拼成主图，单页 ≤ 11 in）：
#   tj_panel_ridge      Fig2 对标：各指标逐波 ridge 密度
#   tj_panel_select     Fig3A/B 对标：逐体系 AIC/BIC（+entropy）vs K
#   tj_panel_joint_traj Fig3C/D 对标：双指标原始尺度 类别均值轨迹（含 SE 带）
#   tj_panel_cuminc     Fig4 对标：累积发病率 1-S(t) + Number at risk
# 表：
#   tj_lit_missing_table   ST2 对标：协变量缺失率
#   tj_lit_wave_desc_table ST3 对标：各指标逐波描述统计
#   tj_lit_merge_ic        ST4 对标：全体系选型标准合并表
#   tj_lit_discrim_table   ST8 对标：C-index / NRI / IDI 判别力比较
#
# 依赖 R/literature_trajectory_joint.R 的 tj_theme；字体/三行表/QC 与 pub_* 铁律一致。
###############################################################################

## ── 面板：Ridge 密度（对标 Liu Fig.2：蓝填充 + 红菱形 Mean + 黑竖线 Median）──
tj_panel_ridge <- function(df, ind, wave_cols, id_col = "id", fam = "serif",
                           lab = NULL, show_legend = TRUE) {
  lab <- lab %||% ind
  if (exists("pipeline_display_label", mode = "function")) {
    lab <- tryCatch(pipeline_display_label(lab), error = function(e) lab)
  }
  rows <- do.call(rbind, lapply(seq_along(wave_cols), function(j) {
    cn <- wave_cols[j]
    if (!cn %in% names(df)) return(NULL)
    data.frame(
      id = as.character(df[[id_col]]),
      wave = paste0("Wave ", j),
      value = suppressWarnings(as.numeric(df[[cn]])),
      ord = as.integer(j),
      stringsAsFactors = FALSE)
  }))
  rows <- rows[is.finite(rows$value), , drop = FALSE]
  if (!nrow(rows)) return(NULL)
  if (!requireNamespace("ggridges", quietly = TRUE)) return(NULL)

  # 早→晚自上而下（文献 Wave2 顶 / Wave6 底）
  w_ord <- sort(unique(rows$ord))
  wlv <- paste0("Wave ", w_ord)
  rows$wave <- factor(rows$wave, levels = rev(wlv))

  # 逐波 Mean / Median（原始尺度，完整病例）
  wdf <- do.call(rbind, lapply(w_ord, function(j) {
    w <- paste0("Wave ", j)
    x <- rows$value[rows$ord == j]
    if (!length(x)) return(NULL)
    data.frame(
      wave = factor(w, levels = levels(rows$wave)),
      med = stats::median(x, na.rm = TRUE),
      mean = mean(x, na.rm = TRUE),
      n = length(x),
      stringsAsFactors = FALSE)
  }))
  # ggridges y 为离散因子：用 group 序号定位标注（rev 后 Wave1 在最上 = 最大序号）
  wdf$ypos <- as.numeric(wdf$wave)

  n_w <- length(wlv)
  # 文献蓝系：早浅晚深（Wave1 顶浅 → Wave末 底深）
  blues <- grDevices::colorRampPalette(c("#BFD9EE", "#6FA8D6", "#2F6FAE", "#1B4F86"))(n_w)
  names(blues) <- wlv

  xr <- range(rows$value, na.rm = TRUE)
  xspan <- diff(xr); if (!is.finite(xspan) || xspan <= 0) xspan <- 1
  # 图例锚点：右上角
  leg_x <- xr[2L] - 0.02 * xspan
  leg_y_mean <- n_w + 0.55
  leg_y_med  <- n_w + 0.22

  gg <- ggplot2::ggplot(rows, ggplot2::aes(x = value, y = wave, fill = wave)) +
    ggridges::geom_density_ridges(
      scale = 1.05, rel_min_height = 0.01,
      color = "grey30", linewidth = 0.3, alpha = 0.95,
      quantile_lines = FALSE, show.legend = FALSE) +
    # Median：黑色竖线段（文献）
    ggplot2::geom_segment(
      data = wdf, inherit.aes = FALSE,
      ggplot2::aes(x = med, xend = med, y = ypos - 0.02, yend = ypos + 0.58),
      colour = "grey10", linewidth = 0.75, lineend = "butt") +
    # Mean：红色菱形（文献）
    ggplot2::geom_point(
      data = wdf, inherit.aes = FALSE,
      ggplot2::aes(x = mean, y = ypos + 0.58),
      shape = 23, size = 2.6, fill = "#E53935", colour = "#B71C1C", stroke = 0.45) +
    ggplot2::scale_fill_manual(values = blues, guide = "none") +
    ggplot2::scale_y_discrete(expand = ggplot2::expansion(mult = c(0.03, 0.22))) +
    ggplot2::scale_x_continuous(expand = ggplot2::expansion(mult = c(0.02, 0.34))) +
    ggplot2::labs(title = lab, x = NULL, y = NULL) +
    tj_theme(fam) +
    ggplot2::theme(
      panel.grid.major.x = ggplot2::element_blank(),
      panel.grid.major.y = ggplot2::element_blank(),
      panel.grid.minor = ggplot2::element_blank(),
      axis.text.y = ggplot2::element_text(size = 9),
      axis.text.x = ggplot2::element_text(size = 8, margin = ggplot2::margin(t = 4)),
      axis.ticks.length = grid::unit(2.2, "pt"),
      plot.title = ggplot2::element_text(size = 11, face = "bold", hjust = 0.5),
      legend.position = "none",
      plot.margin = ggplot2::margin(6, 10, 4, 4))

  if (isTRUE(show_legend)) {
    # 图例放在右扩空白区，避开末刻度与密度尾
    leg_x <- xr[2L] + 0.06 * xspan
    gg <- gg +
      ggplot2::annotate("point", x = leg_x, y = leg_y_mean,
                        shape = 23, size = 2.4, fill = "#E53935",
                        colour = "#B71C1C", stroke = 0.45) +
      ggplot2::annotate("text", x = leg_x + 0.04 * xspan, y = leg_y_mean,
                        label = "Mean", hjust = 0, size = 3.1,
                        family = fam, colour = "grey15") +
      ggplot2::annotate("segment",
                        x = leg_x - 0.02 * xspan, xend = leg_x + 0.02 * xspan,
                        y = leg_y_med, yend = leg_y_med,
                        colour = "grey10", linewidth = 0.9) +
      ggplot2::annotate("text", x = leg_x + 0.04 * xspan, y = leg_y_med,
                        label = "Median", hjust = 0, size = 3.1,
                        family = fam, colour = "grey15")
  }

  attr(gg, "wave_stats") <- wdf
  gg
}

## ── 面板：选型曲线 AIC/BIC vs K（视觉对齐 Liu Fig.3A/B）──────────────────
## 蓝方块 AIC、红圆 BIC、选中 K 红虚线 + 空心红圈标注；theme_bw + 内嵌图例。
tj_panel_select <- function(tab, k_opt = NULL, fam = "serif", lab = NULL,
                            show_entropy = FALSE,
                            avepp_min = 0.70, min_prop_floor = 0.05) {
  if (is.null(tab) || !nrow(tab)) return(NULL)
  d <- data.frame(
    K = as.integer(tab$K),
    AIC = as.numeric(tab$AIC),
    BIC = as.numeric(tab$BIC),
    ENT = as.numeric(tab$entropy),
    min_avepp = as.numeric(tab$min_avepp %||% NA_real_),
    min_prop = as.numeric(tab$min_prop %||% NA_real_),
    stringsAsFactors = FALSE)
  d <- d[is.finite(d$AIC) & is.finite(d$BIC), , drop = FALSE]
  if (!nrow(d)) return(NULL)

  pick_aic <- d$K[which.min(d$AIC)]
  pick_bic <- d$K[which.min(d$BIC)]
  ok <- rep(TRUE, nrow(d))
  if (all(is.finite(d$min_avepp))) ok <- ok & (d$min_avepp >= avepp_min)
  if (all(is.finite(d$min_prop))) ok <- ok & (d$min_prop >= min_prop_floor)
  if (is.null(k_opt) || !k_opt %in% d$K) {
    k_opt <- if (any(ok)) {
      d_ok <- d[ok, , drop = FALSE]
      if (pick_aic %in% d_ok$K) pick_aic else d_ok$K[which.min(d_ok$BIC)]
    } else pick_bic
  }
  k_opt <- as.integer(k_opt)[1L]

  long <- rbind(
    data.frame(K = d$K, metric = "AIC", value = d$AIC, stringsAsFactors = FALSE),
    data.frame(K = d$K, metric = "BIC", value = d$BIC, stringsAsFactors = FALSE))
  long$metric <- factor(long$metric, levels = c("AIC", "BIC"))
  sel_pts <- long[long$K == k_opt, , drop = FALSE]
  y_lab <- max(sel_pts$value, na.rm = TRUE)

  reason <- if (identical(as.integer(k_opt), as.integer(pick_aic)) &&
                identical(as.integer(k_opt), as.integer(pick_bic))) {
    sprintf("Selected K = %d (global min AIC & BIC)", k_opt)
  } else {
    sprintf("Selected K = %d (AvePP\u2265%.2f & min class\u2265%.0f%%; global min AIC=K%d)",
            k_opt, avepp_min, 100 * min_prop_floor, pick_aic)
  }

  col_aic <- "#5B9BD5"
  col_bic <- "#C0392B"
  gg <- ggplot2::ggplot(long, ggplot2::aes(x = K, y = value,
                                           colour = metric, shape = metric,
                                           group = metric)) +
    ggplot2::geom_line(linewidth = 0.95) +
    ggplot2::geom_point(size = 2.8) +
    ggplot2::geom_vline(xintercept = k_opt, linetype = "dotted",
                        colour = col_bic, linewidth = 0.7) +
    ggplot2::geom_point(
      data = sel_pts, shape = 21, size = 4.2, stroke = 1.05,
      fill = NA, colour = col_bic, show.legend = FALSE) +
    ggplot2::annotate(
      "text", x = k_opt + 0.18, y = y_lab,
      label = paste0("K = ", k_opt), vjust = -0.35, hjust = 0,
      colour = col_bic, fontface = "bold", size = 3.6, family = fam) +
    ggplot2::scale_x_continuous(breaks = d$K, name = "Number of groups (K)") +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.04, 0.14))) +
    ggplot2::scale_colour_manual(
      values = c(AIC = col_aic, BIC = col_bic), name = NULL) +
    ggplot2::scale_shape_manual(
      values = c(AIC = 15, BIC = 16), name = NULL) +
    ggplot2::labs(title = lab, x = "Number of groups (K)",
                  y = "Information criterion") +
    ggplot2::theme_bw(base_size = 11, base_family = fam) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_line(colour = "grey90", linewidth = 0.35),
      # Horizontal legend: cairo otherwise emits one AICBIC text run whose
      # inflated bbox collides with the stacked BIC label.
      legend.position = "top",
      legend.direction = "horizontal",
      legend.justification = "right",
      legend.background = ggplot2::element_rect(fill = "white", colour = "grey70",
                                                linewidth = 0.3),
      legend.key.size = grid::unit(0.38, "cm"),
      legend.key.width = grid::unit(0.55, "cm"),
      legend.spacing.x = grid::unit(0.18, "cm"),
      legend.text = ggplot2::element_text(size = 8),
      legend.margin = ggplot2::margin(2, 4, 2, 4),
      legend.box.margin = ggplot2::margin(0, 0, 0, 0),
      plot.title = ggplot2::element_text(size = 12, face = "bold", hjust = 0),
      axis.title = ggplot2::element_text(size = 10),
      axis.text = ggplot2::element_text(size = 9),
      axis.text.x = ggplot2::element_text(size = 9, margin = ggplot2::margin(t = 5)),
      axis.text.y = ggplot2::element_text(size = 9, margin = ggplot2::margin(r = 4)),
      axis.ticks.length = grid::unit(2.4, "pt"),
      plot.margin = ggplot2::margin(8, 10, 6, 6))

  attr(gg, "K_opt") <- k_opt
  attr(gg, "pick_aic") <- pick_aic
  attr(gg, "pick_bic") <- pick_bic
  attr(gg, "select_reason") <- reason
  gg
}

## ── 面板：双指标原始尺度类别均值轨迹（每指标一 y 轴，同面板）────────────────
.tj_resolve_wave_col <- function(df, ind, w, wave_suffix = "_w") {
  cands <- c(
    paste0(ind, wave_suffix, w),
    paste0(ind, "_", w),
    paste0(ind, w)
  )
  hit <- cands[cands %in% names(df)]
  if (length(hit)) hit[[1L]] else NA_character_
}

tj_panel_joint_traj <- function(fitobj, df, inds, id_col = "id", prefix = "grp_",
                                sys = NULL, fam = "serif", lab = NULL,
                                wave_suffix = "_w",
                                wave_tick_prefix = "T",
                                wave_xlab = "Examination wave") {
  gv <- paste0(prefix, sys)
  if (is.null(df[[gv]])) return(NULL)
  lv <- unique(as.character(df[[gv]]))
  lv <- lv[!is.na(lv)]
  lv <- lv[order(as.integer(sub("^T", "", lv)))]
  n_by <- as.integer(table(factor(as.character(df[[gv]]), levels = lv)))
  names(n_by) <- lv
  # 文献风图例：T1 (n=xx)
  leg_lab <- setNames(
    sprintf("%s (n = %s)", lv, format(n_by[lv], big.mark = ",", trim = TRUE)),
    lv)

  waves <- sort(unique(as.integer(fitobj$long$t)))
  if (!length(waves)) waves <- sort(unique(stats::na.omit(as.integer(
    gsub(".*_w", "", grep(paste0(inds[1], wave_suffix), names(df), value = TRUE))))))
  rows <- list()
  for (ind in inds) {
    for (cl in lv) {
      ids <- as.character(df[[id_col]][!is.na(df[[gv]]) &
                                         as.character(df[[gv]]) == cl])
      for (w in waves) {
        cn <- .tj_resolve_wave_col(df, ind, w, wave_suffix = wave_suffix)
        if (is.na(cn) || !nzchar(cn)) next
        v <- suppressWarnings(as.numeric(df[[cn]]))[match(ids, as.character(df[[id_col]]))]
        v <- v[is.finite(v)]
        if (!length(v)) next
        se <- if (length(v) > 1L) stats::sd(v) / sqrt(length(v)) else 0
        rows[[length(rows) + 1L]] <- data.frame(
          ind = ind, wave = as.integer(w), class = cl,
          mean = mean(v), se = se, stringsAsFactors = FALSE)
      }
    }
  }
  dd <- do.call(rbind, rows)
  if (is.null(dd) || !nrow(dd)) return(NULL)
  dd$class <- factor(dd$class, levels = lv)
  dd$class_lab <- factor(leg_lab[as.character(dd$class)], levels = unname(leg_lab))
  dd$ylo <- dd$mean - 1.96 * dd$se
  dd$yhi <- dd$mean + 1.96 * dd$se
  if (exists("pipeline_display_label", mode = "function")) {
    dd$ind <- tryCatch(pipeline_display_label(dd$ind), error = function(e) dd$ind)
  }
  dd$ind <- factor(dd$ind, levels = unique(dd$ind))
  wave_tick_prefix <- as.character(wave_tick_prefix %||% "T")[1L]
  if (!nzchar(wave_tick_prefix)) wave_tick_prefix <- "T"
  sep <- if (identical(wave_tick_prefix, "Wave")) " " else ""
  dd$wave_lab <- factor(
    paste0(wave_tick_prefix, sep, dd$wave),
    levels = paste0(wave_tick_prefix, sep, waves))

  # 文献 Fig.3C/D 配色：浅蓝→深蓝→橙→深红；形：圆/三角/方/菱
  n_cl <- length(lv)
  cols <- c("#6BAED6", "#2171B5", "#E67E22", "#A93226", "#7D3C98", "#1ABC9C")[seq_len(n_cl)]
  shps <- c(16, 17, 15, 18, 8, 3)[seq_len(n_cl)]
  ltys <- rep(c("solid", "dashed"), length.out = n_cl)
  names(cols) <- names(shps) <- names(ltys) <- unname(leg_lab)

  ggplot2::ggplot(
    dd,
    ggplot2::aes(x = wave_lab, y = mean,
                 colour = class_lab, fill = class_lab,
                 shape = class_lab, linetype = class_lab,
                 group = class_lab)) +
    ggplot2::geom_ribbon(
      ggplot2::aes(ymin = ylo, ymax = yhi),
      alpha = 0.18, colour = NA, show.legend = FALSE) +
    ggplot2::geom_line(linewidth = 0.95) +
    ggplot2::geom_point(size = 2.6) +
    ggplot2::facet_wrap(~ind, scales = "free_y", ncol = length(unique(dd$ind))) +
    ggplot2::scale_colour_manual(values = cols, name = NULL) +
    ggplot2::scale_fill_manual(values = cols, name = NULL, guide = "none") +
    ggplot2::scale_shape_manual(values = shps, name = NULL) +
    ggplot2::scale_linetype_manual(values = ltys, name = NULL) +
    ggplot2::labs(title = lab, x = as.character(wave_xlab %||% "Examination wave")[1L], y = NULL) +
    ggplot2::theme_bw(base_size = 11, base_family = fam) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_line(colour = "grey92", linewidth = 0.3),
      strip.background = ggplot2::element_rect(fill = "grey92", colour = "grey70"),
      strip.text = ggplot2::element_text(face = "bold", size = 10),
      legend.position = "bottom",
      legend.direction = "horizontal",
      legend.text = ggplot2::element_text(size = 8),
      legend.key.width = grid::unit(1.1, "cm"),
      plot.title = ggplot2::element_text(size = 12, face = "bold", hjust = 0),
      axis.title = ggplot2::element_text(size = 10),
      axis.text = ggplot2::element_text(size = 9),
      axis.text.x = ggplot2::element_text(size = 9, margin = ggplot2::margin(t = 5)),
      axis.ticks.length = grid::unit(2.4, "pt"),
      plot.margin = ggplot2::margin(6, 8, 4, 6))
}

## ── 面板：累积发病（视觉对齐 Liu Fig.4：色阶蓝→红、图例 n/events、纵轴%）──
## 单结局课题用左右两列（A|B）；文献六面 = 三结局×两体系，非算错。
tj_panel_cuminc_liu <- function(df, gv, ev, tm, fam = "serif", lab = NULL,
                                time_scale = c("raw", "wave"), n_waves = 3L,
                                xlab = NULL) {
  time_scale <- match.arg(time_scale)
  suppressMessages(requireNamespace("survival", quietly = TRUE))
  d <- df[!is.na(df[[gv]]), , drop = FALSE]
  d$.ev <- as.integer(ev[match(rownames(d), rownames(df))])
  d$.tm <- as.numeric(tm[match(rownames(d), rownames(df))])
  d <- d[is.finite(d$.tm) & d$.tm > 0 & !is.na(d$.ev), , drop = FALSE]
  if (!nrow(d)) return(NULL)
  lv <- unique(as.character(d[[gv]]))
  lv <- lv[order(as.integer(sub("^T", "", lv)))]
  d[[gv]] <- factor(as.character(d[[gv]]), levels = lv)
  if (nlevels(d[[gv]]) < 2L) return(NULL)

  if (identical(time_scale, "wave")) {
    n_waves <- as.integer(n_waves)[1L]
    if (!is.finite(n_waves) || n_waves < 2L) n_waves <- 3L
    tmin <- min(d$.tm, na.rm = TRUE); tmax <- max(d$.tm, na.rm = TRUE)
    if (is.finite(tmin) && is.finite(tmax) && tmax > tmin) {
      d$.tm <- 1 + (n_waves - 1) * (d$.tm - tmin) / (tmax - tmin)
    } else {
      d$.tm <- rep(as.numeric(n_waves), nrow(d))
    }
    if (is.null(xlab)) xlab <- "Examination wave"
    x_breaks <- seq_len(n_waves)
  } else {
    if (is.null(xlab)) xlab <- "Gestational weeks"
    x_breaks <- NULL
  }

  # 图例：类名 (n=…, events=…)
  n_by <- as.integer(table(d[[gv]]))
  e_by <- as.integer(tapply(d$.ev, d[[gv]], function(z) sum(z == 1L, na.rm = TRUE)))
  leg <- setNames(
    sprintf("%s (n = %s, events = %s)",
            lv,
            format(n_by, big.mark = ",", trim = TRUE),
            format(e_by, big.mark = ",", trim = TRUE)),
    lv)
  d$.grp <- factor(leg[as.character(d[[gv]])], levels = unname(leg))

  # log-rank
  fml <- stats::as.formula("survival::Surv(.tm, .ev) ~ .grp")
  lr <- survival::survdiff(fml, data = d)
  pval <- stats::pchisq(lr$chisq, df = length(lr$n) - 1L, lower.tail = FALSE)
  p_lab <- if (!is.finite(pval)) "Log-rank P = NA"
  else if (pval < 0.001) "Log-rank P < 0.001"
  else sprintf("Log-rank P = %.3f", pval)

  sfit <- survival::survfit(fml, data = d, conf.type = "log-log")
  strata <- rep(names(sfit$strata), times = sfit$strata)
  if (is.null(strata) || !length(strata)) {
    strata <- rep(levels(d$.grp)[1L], length(sfit$time))
  } else {
    strata <- sub("^[^=]*=", "", strata)
  }
  plot_df <- data.frame(
    time = as.numeric(sfit$time),
    surv = as.numeric(sfit$surv),
    lower = as.numeric(sfit$lower),
    upper = as.numeric(sfit$upper),
    strata = factor(strata, levels = levels(d$.grp)),
    stringsAsFactors = FALSE)
  plot_df$cuminc <- (1 - plot_df$surv) * 100
  plot_df$lo <- (1 - plot_df$upper) * 100
  plot_df$hi <- (1 - plot_df$lower) * 100
  zeros <- do.call(rbind, lapply(levels(d$.grp), function(g) {
    data.frame(time = 0, surv = 1, lower = 1, upper = 1,
               strata = factor(g, levels = levels(d$.grp)),
               cuminc = 0, lo = 0, hi = 0, stringsAsFactors = FALSE)
  }))
  plot_df <- rbind(zeros, plot_df)
  plot_df <- plot_df[order(plot_df$strata, plot_df$time), , drop = FALSE]

  n_cl <- nlevels(d$.grp)
  cols <- c("#4E79A7", "#59A14F", "#F28E2B", "#E15759", "#B07AA1", "#9C755F")[seq_len(n_cl)]
  names(cols) <- levels(d$.grp)

  gg <- ggplot2::ggplot(plot_df, ggplot2::aes(x = time, y = cuminc,
                                              colour = strata, fill = strata)) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lo, ymax = hi),
                         alpha = 0.15, colour = NA, show.legend = FALSE) +
    ggplot2::geom_step(linewidth = 0.95, direction = "hv") +
    ggplot2::scale_colour_manual(values = cols, name = NULL) +
    ggplot2::scale_fill_manual(values = cols, guide = "none") +
    ggplot2::scale_y_continuous(
      name = "Cumulative incidence (%)",
      limits = c(0, NA), expand = ggplot2::expansion(mult = c(0.01, 0.08))) +
    ggplot2::labs(title = lab, subtitle = p_lab, x = xlab) +
    ggplot2::theme_bw(base_size = 11, base_family = fam) +
    ggplot2::theme(
      panel.grid.minor = ggplot2::element_blank(),
      panel.grid.major = ggplot2::element_line(colour = "grey92", linewidth = 0.3),
      legend.position = "bottom",
      legend.direction = "vertical",
      legend.text = ggplot2::element_text(size = 7.5),
      legend.key.height = grid::unit(0.35, "cm"),
      plot.title = ggplot2::element_text(size = 12, face = "bold"),
      plot.subtitle = ggplot2::element_text(size = 9, colour = "grey20"),
      axis.title = ggplot2::element_text(size = 10),
      axis.text = ggplot2::element_text(size = 9),
      axis.text.x = ggplot2::element_text(size = 9, margin = ggplot2::margin(t = 5)),
      axis.text.y = ggplot2::element_text(size = 9, margin = ggplot2::margin(r = 4)),
      axis.ticks.length = grid::unit(2.4, "pt"),
      plot.margin = ggplot2::margin(6, 8, 4, 6))
  if (!is.null(x_breaks)) {
    gg <- gg + ggplot2::scale_x_continuous(breaks = x_breaks, limits = range(x_breaks))
  } else {
    gg <- gg + ggplot2::scale_x_continuous(
      breaks = pretty(range(d$.tm), n = 6),
      expand = ggplot2::expansion(mult = c(0.01, 0.03)))
  }
  attr(gg, "logrank_p") <- pval
  attr(gg, "n_events") <- e_by
  gg
}

## ── 面板：累积发病率 1-S(t) + Number at risk（风险表版式对齐 Fig2 survminer）──
tj_panel_cuminc <- function(df, gv, ev, tm, out, fam = "serif", lab = NULL,
                            time_unit_lab = "Follow-up (months)", breaks = NULL,
                            time_scale = c("raw", "wave"), n_waves = 3L) {
  time_scale <- match.arg(time_scale)
  suppressMessages(requireNamespace("survival", quietly = TRUE))
  d <- df[!is.na(df[[gv]]), , drop = FALSE]
  d$.ev <- as.integer(ev[match(rownames(d), rownames(df))])
  d$.tm <- as.numeric(tm[match(rownames(d), rownames(df))])
  d <- d[!is.na(d$.tm) & d$.tm > 0 & !is.na(d$.ev), , drop = FALSE]
  d[[gv]] <- factor(d[[gv]])
  if (nlevels(d[[gv]]) < 2) return(NULL)
  # 波次横轴：与 Fig2 KM 同口径
  if (identical(time_scale, "wave")) {
    n_waves <- as.integer(n_waves)[1L]
    if (!is.finite(n_waves) || n_waves < 2L) n_waves <- 3L
    tmin <- min(d$.tm, na.rm = TRUE); tmax <- max(d$.tm, na.rm = TRUE)
    if (is.finite(tmin) && is.finite(tmax) && tmax > tmin) {
      d$.tm <- 1 + (n_waves - 1) * (d$.tm - tmin) / (tmax - tmin)
    } else {
      d$.tm <- rep(as.numeric(n_waves), nrow(d))
    }
    time_unit_lab <- "Examination wave"
    breaks <- seq_len(n_waves)
  }
  km_fml <- stats::as.formula(paste0("survival::Surv(.tm, .ev) ~ ", gv))
  sfit <- eval(bquote(survival::survfit(.(km_fml), data = d)))
  lr <- survival::survdiff(km_fml, data = d)
  pval <- stats::pchisq(lr$chisq, df = length(lr$n) - 1L, lower.tail = FALSE)
  .fmt_lr_p <- function(p) {
    if (!is.finite(p)) return("NA")
    if (p < 0.001) "< 0.001" else sprintf("= %.3f", p)
  }
  # 与 Fig2 字幕同口径（含空格）
  lab_p <- sprintf("Overall log-rank P %s", .fmt_lr_p(pval))
  lv0 <- levels(d[[gv]])
  if (length(lv0) >= 3L) {
    lo_hi <- c(lv0[1L], lv0[length(lv0)])
    d_pw <- d[as.character(d[[gv]]) %in% lo_hi, , drop = FALSE]
    d_pw[[gv]] <- factor(as.character(d_pw[[gv]]), levels = lo_hi)
    lr_pw <- tryCatch(survival::survdiff(km_fml, data = d_pw), error = function(e) NULL)
    if (!is.null(lr_pw)) {
      p_pw <- stats::pchisq(lr_pw$chisq, df = 1L, lower.tail = FALSE)
      lab_p <- paste0(lab_p, sprintf("; %s vs %s P %s", lo_hi[1], lo_hi[2], .fmt_lr_p(p_pw)))
    }
  }
  # 与 Fig2 相同：清洗 strata 名 + hue_pal 配色
  .sfit_strata_lab <- function(sf) {
    nm <- names(sf$strata)
    if (is.null(nm) || !length(nm)) return(nm)
    cleaned <- sub("^[^=]*=", "", nm)
    if (exists("pipeline_display_label", mode = "function")) {
      cleaned <- tryCatch(pipeline_display_label(cleaned), error = function(e) cleaned)
    }
    cleaned
  }
  sl <- .sfit_strata_lab(sfit)
  if (!is.null(sl) && length(sl) == length(sfit$strata)) {
    names(sfit$strata) <- sl
  }
  cols <- scales::hue_pal()(nlevels(d[[gv]]))
  # 优先 survminer：上=累积发病(fun=event)；风险表参数与 Fig2 tj_km_pdf 同款
  # （不加 risk.table.col，避免表内第二行图例 + 数字分色）
  if (requireNamespace("survminer", quietly = TRUE)) {
    gs_args <- list(
      fit = sfit, data = d, fun = "event", conf.int = TRUE,
      risk.table = TRUE,
      palette = cols, xlab = time_unit_lab, ylab = "Cumulative incidence",
      legend.title = "", ggtheme = tj_theme(fam),
      risk.table.height = 0.28, fontsize = 3.6)
    if (!is.null(breaks) && length(breaks)) {
      gs_args$break.time.by <- if (length(breaks) >= 2L)
        diff(range(breaks)) / (length(breaks) - 1L) else 1
      gs_args$xlim <- range(breaks)
      gs_args$risk.table.xlab <- time_unit_lab
    }
    p <- tryCatch(do.call(survminer::ggsurvplot, gs_args),
                  error = function(e) NULL)
    if (!is.null(p)) {
      p$plot <- p$plot + ggplot2::labs(title = lab, subtitle = lab_p,
                                       x = time_unit_lab,
                                       y = "Cumulative incidence")
      if (!is.null(breaks) && length(breaks)) {
        p$plot <- p$plot + ggplot2::scale_x_continuous(
          breaks = breaks, limits = range(breaks))
      }
      # 与 Fig2 一致：若给了 out 路径，用 print(ggsurvplot) 落盘（版式=原生上下拼）
      if (!is.null(out) && nzchar(as.character(out)[1L])) {
        out_pdf <- as.character(out)[1L]
        dir.create(dirname(out_pdf), recursive = TRUE, showWarnings = FALSE)
        if (exists("pipeline_pdf_device", mode = "function")) {
          pipeline_pdf_device(out_pdf, 6.4, 5.0, family = fam)
        } else {
          grDevices::cairo_pdf(out_pdf, width = 6.4, height = 5.0, family = fam)
        }
        on.exit(grDevices::dev.off(), add = TRUE)
        print(p, newpage = FALSE)
        return(invisible(TRUE))
      }
      # 无 out：返回可 ggsave 的 patchwork（表内去图例，逼近 Fig2）
      if (requireNamespace("patchwork", quietly = TRUE) && !is.null(p$table)) {
        tbl <- p$table +
          ggplot2::labs(x = time_unit_lab, y = NULL) +
          ggplot2::theme(
            legend.position = "none",
            plot.title = ggplot2::element_text(
              family = fam, size = 10, face = "bold", hjust = 0))
        return(p$plot / tbl + patchwork::plot_layout(heights = c(2.2, 0.75)))
      }
      return(p$plot)
    }
  }
  # survminer 失败 → ggplot 回退（风险表仍按 Fig2：分色行名 + 独立下方面板）
  snames <- names(sfit$strata)
  if (is.null(snames)) snames <- as.character(sfit$strata)
  g_lab <- unique(sub("^[^=]*=", "", snames))
  g_lab <- g_lab[order(as.integer(sub("^T", "", g_lab)))]
  t0 <- if (identical(time_scale, "wave")) 1 else 0
  curve <- data.frame(
    t = as.numeric(sfit$time), ci = 1 - as.numeric(sfit$surv),
    lo = 1 - as.numeric(sfit$upper), hi = 1 - as.numeric(sfit$lower),
    class = rep(sub("^[^=]*=", "", snames), as.integer(sfit$strata)),
    stringsAsFactors = FALSE)
  curve <- curve[curve$class %in% g_lab, ]
  base0 <- do.call(rbind, lapply(g_lab, function(gl)
    data.frame(t = t0, ci = 0, lo = 0, hi = 0, class = gl, stringsAsFactors = FALSE)))
  curve <- rbind(base0, curve)
  bad <- is.na(curve$lo) | is.na(curve$hi)
  curve$lo[bad] <- curve$ci[bad]; curve$hi[bad] <- curve$ci[bad]
  curve$class <- factor(curve$class, levels = g_lab)
  if (is.null(breaks)) breaks <- pretty(range(c(t0, d$.tm)), n = 5)
  breaks <- breaks[breaks >= t0 & breaks <= max(d$.tm) * 1.02]
  ntab <- do.call(rbind, lapply(breaks, function(tt) {
    data.frame(
      t = tt, class = g_lab,
      n = vapply(g_lab, function(gl)
        sum(d$.tm[as.character(d[[gv]]) == gl] >= tt), integer(1)),
      stringsAsFactors = FALSE)
  }))
  ntab$class <- factor(ntab$class, levels = g_lab)
  ymax <- min(1, max(curve$ci, na.rm = TRUE) * 1.10)
  if (!is.finite(ymax) || ymax <= 0) ymax <- 1
  gg <- ggplot2::ggplot() +
    ggplot2::geom_ribbon(data = curve,
                         ggplot2::aes(x = t, ymin = lo, ymax = hi, group = class, fill = class),
                         alpha = 0.16, color = NA, show.legend = FALSE) +
    ggplot2::geom_step(data = curve,
                       ggplot2::aes(x = t, y = ci, color = class, group = class),
                       direction = "vh", linewidth = 0.9) +
    ggplot2::scale_color_manual(values = cols, name = NULL, breaks = g_lab) +
    ggplot2::scale_fill_manual(values = cols, guide = "none") +
    ggplot2::coord_cartesian(xlim = range(breaks), ylim = c(0, ymax)) +
    ggplot2::scale_x_continuous(breaks = breaks, name = time_unit_lab) +
    ggplot2::labs(title = lab, subtitle = lab_p, y = "Cumulative incidence") +
    tj_theme(fam) +
    ggplot2::theme(legend.position = "top",
                   axis.title.x = ggplot2::element_blank(),
                   axis.text.x = ggplot2::element_blank(),
                   axis.ticks.x = ggplot2::element_blank(),
                   plot.margin = ggplot2::margin(4, 8, 0, 8))
  tbl <- ggplot2::ggplot(ntab, ggplot2::aes(
      x = t, y = factor(class, levels = rev(g_lab)), label = n, color = class)) +
    ggplot2::geom_text(size = 3.2, family = fam, show.legend = FALSE) +
    ggplot2::scale_color_manual(values = cols, breaks = g_lab, guide = "none") +
    ggplot2::scale_x_continuous(breaks = breaks, limits = range(breaks),
                                name = time_unit_lab) +
    ggplot2::scale_y_discrete(name = NULL) +
    ggplot2::labs(title = "Number at risk") +
    ggplot2::theme_classic(base_family = fam, base_size = 10) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", size = 10, hjust = 0),
                   axis.text.y = ggplot2::element_text(face = "bold", size = 9),
                   plot.margin = ggplot2::margin(2, 8, 6, 8))
  # 行名颜色跟 strata（逼近 survminer risk.table.col=strata）
  if (requireNamespace("ggplot2", quietly = TRUE)) {
    tbl <- tbl + ggplot2::theme(
      axis.text.y = ggplot2::element_text(
        color = cols[match(rev(g_lab), g_lab)], face = "bold", size = 9))
  }
  if (requireNamespace("patchwork", quietly = TRUE)) {
    return(gg / tbl + patchwork::plot_layout(heights = c(2.2, 0.75)))
  }
  gg
}

## ── 表：协变量缺失率（ST2 对标）────────────────────────────────────────────
tj_lit_missing_table <- function(df, vars, labels = NULL) {
  vars <- intersect(as.character(vars), names(df))
  out <- data.frame(
    Variable = vapply(vars, function(v) {
      if (!is.null(labels) && v %in% names(labels)) as.character(labels[[v]])
      else if (exists("pipeline_display_label", mode = "function"))
        tryCatch(pipeline_display_label(v), error = function(e) gsub("[_.]", " ", v))
      else gsub("[_.]", " ", v)
    }, character(1)),
    check.names = FALSE)
  n_total <- nrow(df)
  miss <- vapply(vars, function(v) sum(is.na(df[[v]])), integer(1))
  if (exists("pub_format_int", mode = "function")) {
    out$Total <- pub_format_int(n_total)
    out$Missing <- pub_format_int(miss)
  } else {
    out$Total <- format(n_total, big.mark = ",", trim = TRUE)
    out$Missing <- format(miss, big.mark = ",", trim = TRUE)
  }
  out$`Missing rate, %` <- vapply(miss / max(1L, n_total) * 100,
                                  function(x) sprintf("%.1f", x), character(1))
  out
}

## ── 表：各指标逐波描述统计（ST3 对标）──────────────────────────────────────
tj_lit_wave_desc_table <- function(df, inds, waves, id_col = "id",
                                   wave_suffix = "_w") {
  rows <- list()
  for (ind in inds) for (w in waves) {
    cn <- .tj_resolve_wave_col(df, ind, w, wave_suffix = wave_suffix)
    if (is.na(cn) || !nzchar(cn) || !cn %in% names(df)) next
    x <- suppressWarnings(as.numeric(df[[cn]]))
    if (all(is.na(x))) next
    q <- stats::quantile(x, c(0.25, 0.5, 0.75), na.rm = TRUE)
    rows[[length(rows) + 1L]] <- data.frame(
      Variable = ind, Wave = paste0("Wave ", w),
      N = sum(!is.na(x)), Mean = mean(x, na.rm = TRUE), SD = stats::sd(x, na.rm = TRUE),
      Median = q[2], Q1 = q[1], Q3 = q[3],
      Min = min(x, na.rm = TRUE), Max = max(x, na.rm = TRUE),
      stringsAsFactors = FALSE, check.names = FALSE)
  }
  d <- do.call(rbind, rows)
  if (is.null(d) || !nrow(d)) return(NULL)
  d$N <- if (exists("pub_format_int", mode = "function")) pub_format_int(d$N) else
    format(d$N, big.mark = ",", trim = TRUE)
  fmt <- function(v) vapply(v, function(k) {
    if (exists("tj_joint_fmt_num", mode = "function"))
      return(tj_joint_fmt_num(k, 2L, TRUE))
    if (!is.finite(k)) return("NA")
    formatC(k, format = "f", digits = 2)
  }, character(1))
  d[, c("Mean", "SD", "Median", "Q1", "Q3", "Min", "Max")] <-
    lapply(d[, c("Mean", "SD", "Median", "Q1", "Q3", "Min", "Max")], fmt)
  d
}

## ── 表：全体系选型标准合并（ST4 对标）──────────────────────────────────────
tj_lit_merge_ic <- function(ic_map, k_opt_map = NULL) {
  rows <- list()
  for (sys in names(ic_map)) {
    tab <- ic_map[[sys]]
    if (is.null(tab) || !nrow(tab)) next
    for (ri in seq_len(nrow(tab))) {
      rows[[length(rows) + 1L]] <- data.frame(
        System = sys, K = tab$K[ri], AIC = tab$AIC[ri], BIC = tab$BIC[ri],
        Entropy = tab$entropy[ri],
        MinAvePP = tab$min_avepp[ri], MinOCC = tab$min_occ[ri],
        MinClassProp = tab$min_prop[ri],
        Selected = if (!is.null(k_opt_map) && !is.na(k_opt_map[[sys]]) &&
                       as.integer(tab$K[ri]) == as.integer(k_opt_map[[sys]])) "Yes" else "No",
        stringsAsFactors = FALSE, check.names = FALSE)
    }
  }
  d <- do.call(rbind, rows)
  if (is.null(d) || !nrow(d)) return(NULL)
  d$System <- if (exists("pipeline_display_label", mode = "function"))
    vapply(d$System, function(s) tryCatch(pipeline_display_label(s),
      error = function(e) gsub("_", " ", s)), character(1)) else gsub("_", " ", d$System)
  d$MinClassProp <- sprintf("%.2f%%", 100 * as.numeric(d$MinClassProp))
  d$MinOCC <- vapply(as.numeric(d$MinOCC), function(x)
    if (!is.finite(x)) "NA" else sprintf("%.1f", x), character(1))
  for (cc in c("AIC", "BIC")) d[[cc]] <- sprintf("%.1f", as.numeric(d[[cc]]))
  for (cc in c("Entropy", "MinAvePP"))
    d[[cc]] <- vapply(as.numeric(d[[cc]]), function(x)
      if (!is.finite(x)) "NA" else sprintf("%.3f", x), character(1))
  d
}

## ── 表：判别力比较（ST8 对标）— C-index / NRI / IDI vs base model ──────────
tj_lit_discrim_table <- function(df, systems, prefix, base_covs, ev, tm,
                                 top_n = NULL, time_lab = "gestational weeks") {
  requireNamespace("survival", quietly = TRUE)
  d <- df
  # 结局与时间优先按行对齐（与 cleaned 同行）；rownames match 仅作兜底
  if (length(ev) == nrow(df) && length(tm) == nrow(df)) {
    d$.ev <- as.integer(ev)
    d$.tm <- as.numeric(tm)
  } else {
    d$.ev <- as.integer(ev[match(rownames(d), rownames(df))])
    d$.tm <- as.numeric(tm[match(rownames(d), rownames(df))])
  }
  d <- d[!is.na(d$.tm) & d$.tm > 0 & !is.na(d$.ev), , drop = FALSE]
  bc <- intersect(as.character(base_covs), names(d))
  # M1 不调整（空）时，判别基线回退 Age / age（文献 ST8 = age-only）
  if (!length(bc)) {
    bc <- intersect(c("Age", "age"), names(d))
  }
  if (!length(bc)) return(NULL)
  base_f <- stats::as.formula(paste0(
    "survival::Surv(.tm, .ev) ~ ", paste(bc, collapse = " + ")))
  bfit <- tryCatch(survival::coxph(base_f, data = d, x = TRUE), error = function(e) NULL)
  if (is.null(bfit)) return(NULL)
  b_lp <- as.numeric(stats::predict(bfit, type = "lp"))
  # concordance(coxph) 才是风险方向；Surv ~ lp 默认会把高风险当成“更好”，C 会落到 0.5 以下
  b_cidx <- tryCatch(survival::concordance(bfit)$concordance, error = function(e) NA_real_)
  n_boot <- if (nrow(d) >= 30) 200L else 0L
  sys_in <- as.character(systems)
  sys_in <- sys_in[vapply(sys_in, function(s) paste0(prefix, s) %in% names(df), logical(1))]
  if (!is.null(top_n) && top_n < length(sys_in)) sys_in <- sys_in[seq_len(top_n)]
  out <- data.frame(System = "Base model", Metric = "C-statistic",
                    Value = if (is.finite(b_cidx)) sprintf("%.3f", b_cidx) else "NA",
                    `C-index difference vs base` = "Reference",
                    P = "-", check.names = FALSE, stringsAsFactors = FALSE)
  lp_map <- list()
  for (sys in sys_in) {
    gv <- paste0(prefix, sys)
    if (!gv %in% names(d)) next
    x <- d[[gv]]
    if (is.character(x)) x <- factor(x)
    else x <- as.integer(x)
    d$.cls <- x
    f <- stats::as.formula(paste0(
      "survival::Surv(.tm, .ev) ~ .cls + ", paste(bc, collapse = " + ")))
    fit <- tryCatch(survival::coxph(f, data = d, x = TRUE), error = function(e) NULL)
    if (is.null(fit)) next
    lp <- as.numeric(stats::predict(fit, type = "lp"))
    cc <- tryCatch(survival::concordance(fit), error = function(e) NULL)
    if (is.null(cc)) next
    lp_map[[sys]] <- lp
    dc <- cc$concordance - b_cidx
    out <- rbind(out,
      data.frame(System = sys, Metric = "C-statistic",
                 Value = sprintf("%.3f", cc$concordance),
                 `C-index difference vs base` = sprintf("%.3f", dc),
                 P = "-", check.names = FALSE, stringsAsFactors = FALSE))
    # NRI / IDI（2 类以上时按参照 vs 其余折叠；事件稀少时仅作方向参考）
    nl <- length(stats::na.omit(unique(as.character(d$.cls))))
    if (nl >= 2) {
      lvl <- sort(unique(as.character(stats::na.omit(d$.cls))))
      ref <- lvl[1]
      pb <- plogis(b_lp); pf <- plogis(lp)
      ev1 <- d$.ev == 1
      if (sum(ev1) >= 5 && sum(!ev1) >= 5) {
        up_e <- sum(pf[ev1] > pb[ev1] + 0.01); dn_e <- sum(pf[ev1] < pb[ev1] - 0.01)
        up_n <- sum(pf[!ev1] > pb[!ev1] + 0.01); dn_n <- sum(pf[!ev1] < pb[!ev1] - 0.01)
        nri <- (up_e - dn_e) / max(1L, sum(ev1)) + (dn_n - up_n) / max(1L, sum(!ev1))
        idi <- mean((pf[ev1] - pb[ev1])) - mean((pf[!ev1] - pb[!ev1]))
        out <- rbind(out,
          data.frame(System = sys, Metric = "NRI (category-free)",
                     Value = sprintf("%.3f", nri),
                     `C-index difference vs base` = "-", P = "-",
                     check.names = FALSE, stringsAsFactors = FALSE),
          data.frame(System = sys, Metric = "IDI",
                     Value = sprintf("%.4f", idi),
                     `C-index difference vs base` = "-", P = "-",
                     check.names = FALSE, stringsAsFactors = FALSE))
      }
    }
  }
  # 配对 bootstrap：同一重抽样内 ΔC（system − base）→ 经验双侧 P
  # 结局向量改为与 d 同行（禁止再按 rownames match：清洗后行名常丢失 → 全 NA → n_boot 假 0）
  if (n_boot > 0L && length(lp_map)) {
    set.seed(42L)
    tm_v <- d$.tm; ev_v <- d$.ev
    boot <- lapply(lp_map, function(lp0) numeric(n_boot))
    for (i in seq_len(n_boot)) {
      k <- sample.int(nrow(d), replace = TRUE)
      sb <- tryCatch(survival::concordance(
        survival::Surv(tm_v[k], ev_v[k]) ~ b_lp[k], reverse = TRUE)$concordance,
        error = function(e) NA_real_)
      for (sys in names(lp_map)) {
        ss <- tryCatch(survival::concordance(
          survival::Surv(tm_v[k], ev_v[k]) ~ lp_map[[sys]][k], reverse = TRUE)$concordance,
          error = function(e) NA_real_)
        boot[[sys]][i] <- ss - sb
      }
    }
    for (sys in names(lp_map)) {
      bd <- boot[[sys]][is.finite(boot[[sys]])]
      if (length(bd) < 50) next
      pv <- 2 * min(mean(bd >= 0), mean(bd <= 0))
      ri <- which(out$System == sys & out$Metric == "C-statistic")
      if (length(ri))
        out$P[ri[1]] <- if (pv < 0.001) "<0.001" else sprintf("%.3f", pv)
    }
  }
  out <- out[, setdiff(names(out), "delta"), drop = FALSE]
  out$System <- if (exists("pipeline_display_label", mode = "function"))
    vapply(out$System, function(s) tryCatch(pipeline_display_label(s),
      error = function(e) gsub("_", " ", s)), character(1)) else gsub("_", " ", out$System)
  attr(out, "n_analytic") <- nrow(d)
  attr(out, "n_boot") <- as.integer(n_boot)
  attr(out, "base_covs") <- paste(gsub("[_.]", " ", bc), collapse = " + ")
  attr(out, "time_lab") <- time_lab
  out
}

## ── Figure 5：多列 Model1–4 森林表（版式：体系分区 + Events/N + 四模型 HR/图）──
#' @param cox_df 长表：system, model, class, HR, lo, hi
#' @param df 分析集（含 grp_<system> 列与结局）
#' @param systems 体系名向量（至多 2）
#' @param prefix 分组列前缀，默认 grp_
#' @param ev 结局 0/1 向量（与 df 同行）
#' @param class_lab_fun 可选：class → 展示名
tj_draw_fig5_forest_multimodel <- function(cox_df, df, systems, prefix = "grp_",
                                           ev = NULL, fam = "serif",
                                           out_pdf = NULL, olabel = "outcome",
                                           xlim = NULL, class_lab_fun = NULL) {
  if (!requireNamespace("forestploter", quietly = TRUE))
    stop("需要 forestploter", call. = FALSE)
  if (is.null(cox_df) || !nrow(cox_df)) return(invisible(NULL))
  systems <- as.character(systems)
  systems <- systems[nzchar(systems)]
  if (!length(systems)) return(invisible(NULL))

  .disp_sys <- function(s) {
    if (exists("pipeline_display_label", mode = "function")) {
      tryCatch(pipeline_display_label(s), error = function(e) gsub("_", " ", s, fixed = TRUE))
    } else gsub("_", " ", s, fixed = TRUE)
  }
  .fmt_hr <- function(hr, lo, hi, is_ref = FALSE) {
    if (isTRUE(is_ref)) return("1.00 (Ref.)")
    if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi) || hr <= 0) return("NE")
    if (exists("tj_joint_fmt_hr", mode = "function"))
      return(tj_joint_fmt_hr(hr, lo, hi))
    sprintf("%.2f (%.2f, %.2f)", hr, lo, hi)
  }
  .cls_lab <- function(cl) {
    cl <- as.character(cl)
    if (is.function(class_lab_fun)) {
      tryCatch(as.character(class_lab_fun(cl))[1L], error = function(e) cl)
    } else cl
  }

  if (is.null(ev) && !is.null(df[["pe_event"]])) ev <- as.integer(df$pe_event)
  if (is.null(ev)) ev <- rep(NA_integer_, nrow(df))
  if (length(ev) == nrow(df) && is.null(names(ev))) names(ev) <- rownames(df)
  ev01 <- as.integer(ev[match(rownames(df), names(ev))])
  if (all(is.na(ev01)) && length(ev) == nrow(df)) ev01 <- as.integer(ev)

  models <- c("model1", "model2", "model3", "model4")
  model_labs <- c("Model 1", "Model 2", "Model 3", "Model 4")

  rows <- list()
  is_header <- logical(0)
  est_list <- lapply(seq_along(models), function(i) numeric(0))
  lo_list <- lapply(seq_along(models), function(i) numeric(0))
  hi_list <- lapply(seq_along(models), function(i) numeric(0))

  for (sys in systems) {
    gcol <- paste0(prefix, sys)
    if (!gcol %in% names(df)) next
    cls_all <- unique(as.character(df[[gcol]]))
    cls_all <- cls_all[!is.na(cls_all) & nzchar(cls_all)]
    cls_ord <- cls_all[order(as.integer(sub("^T", "", cls_all)))]
    if (!length(cls_ord)) next

    # 体系标题行
    rows[[length(rows) + 1L]] <- list(
      Subgroup = .disp_sys(sys),
      `Events/N` = "",
      m1 = "", m1sp = "", m2 = "", m2sp = "", m3 = "", m3sp = "", m4 = "", m4sp = ""
    )
    is_header <- c(is_header, TRUE)
    for (i in seq_along(models)) {
      est_list[[i]] <- c(est_list[[i]], NA_real_)
      lo_list[[i]] <- c(lo_list[[i]], NA_real_)
      hi_list[[i]] <- c(hi_list[[i]], NA_real_)
    }

    ref_cl <- cls_ord[[1L]]
    for (cl in cls_ord) {
      idx <- which(as.character(df[[gcol]]) == cl)
      n_i <- length(idx)
      e_i <- sum(ev01[idx] == 1L, na.rm = TRUE)
      en <- sprintf("%s/%s",
                   format(e_i, big.mark = ",", trim = TRUE),
                   format(n_i, big.mark = ",", trim = TRUE))
      is_ref <- identical(cl, ref_cl)
      texts <- character(4L)
      for (mi in seq_along(models)) {
        md <- models[[mi]]
        hit <- cox_df[as.character(cox_df$system) == sys &
                        as.character(cox_df$model) == md &
                        as.character(cox_df$class) == cl, , drop = FALSE]
        if (is_ref) {
          texts[[mi]] <- "1.00 (Ref.)"
          est_list[[mi]] <- c(est_list[[mi]], NA_real_)
          lo_list[[mi]] <- c(lo_list[[mi]], NA_real_)
          hi_list[[mi]] <- c(hi_list[[mi]], NA_real_)
        } else if (nrow(hit)) {
          hr <- as.numeric(hit$HR[[1L]])
          lo <- as.numeric(hit$lo[[1L]])
          hi <- as.numeric(hit$hi[[1L]])
          texts[[mi]] <- .fmt_hr(hr, lo, hi, FALSE)
          # 超大 CI 截断到绘图上限前，交由箭头显示
          est_list[[mi]] <- c(est_list[[mi]], hr)
          lo_list[[mi]] <- c(lo_list[[mi]], lo)
          hi_list[[mi]] <- c(hi_list[[mi]], hi)
        } else {
          texts[[mi]] <- "NE"
          est_list[[mi]] <- c(est_list[[mi]], NA_real_)
          lo_list[[mi]] <- c(lo_list[[mi]], NA_real_)
          hi_list[[mi]] <- c(hi_list[[mi]], NA_real_)
        }
      }
      rows[[length(rows) + 1L]] <- list(
        Subgroup = paste0("  ", .cls_lab(cl)),
        `Events/N` = en,
        m1 = texts[[1L]], m1sp = paste(rep(" ", 18L), collapse = ""),
        m2 = texts[[2L]], m2sp = paste(rep(" ", 18L), collapse = ""),
        m3 = texts[[3L]], m3sp = paste(rep(" ", 18L), collapse = ""),
        m4 = texts[[4L]], m4sp = paste(rep(" ", 18L), collapse = "")
      )
      is_header <- c(is_header, FALSE)
    }
  }
  if (!length(rows)) return(invisible(NULL))

  dt <- do.call(rbind, lapply(rows, function(r) as.data.frame(r, stringsAsFactors = FALSE)))
  # Model N = HR 文本列；相邻空白列 = 森林占位（加宽避免轴刻度叠字）
  names(dt) <- c(
    "Subgroup", "Events/N",
    model_labs[[1L]], " ",
    model_labs[[2L]], "  ",
    model_labs[[3L]], "   ",
    model_labs[[4L]], "    "
  )
  n_sp <- 32L
  sp <- paste(rep(" ", n_sp), collapse = "")
  for (cn in c(" ", "  ", "   ", "    ")) dt[[cn]] <- sp

  # 对数轴：点估计须落在轴内（本队列最高 HR 约 24）；超轴 CI 用箭头
  x_trans <- "log"
  if (is.null(xlim) || length(xlim) != 2L || any(!is.finite(xlim))) {
    hr_max <- suppressWarnings(max(unlist(est_list), na.rm = TRUE))
    if (!is.finite(hr_max) || hr_max <= 1) hr_max <- 8
    xlim_hi <- max(32, 2^ceiling(log2(hr_max * 1.15)))
    xlim <- c(0.25, xlim_hi)
  }
  ticks <- c(0.5, 1, 2, 4, 8, 16, 32, 64)
  ticks <- ticks[ticks >= xlim[1L] & ticks <= xlim[2L]]
  if (length(ticks) < 3L) ticks <- c(1, 2, xlim[2L])

  # 斑马纹：数据行桃/白；体系标题另设灰底
  bg <- rep(c("#FFF5EB", "#FFFFFF"), length.out = nrow(dt))
  bg[is_header] <- "#E8E8E8"

  tm <- forestploter::forest_theme(
    base_size = 9.5,
    base_family = fam,
    ci_pch = 16,
    ci_col = "#C0392B",
    ci_fill = "#C0392B",
    ci_alpha = 1,
    ci_lty = 1,
    ci_lwd = 1.8,
    ci_Theight = 0,
    refline_gp = grid::gpar(lty = "dashed", col = "grey35", lwd = 1),
    xaxis_gp = grid::gpar(fontsize = 8, fontfamily = fam),
    xlab_gp = grid::gpar(fontsize = 8, fontfamily = fam),
    title_gp = grid::gpar(fontsize = 12, fontface = "bold", fontfamily = fam),
    arrow_gp = grid::gpar(fontsize = 7.5, fontfamily = fam, col = "grey25"),
    arrow_label_just = "end",
    core = list(bg_params = list(fill = bg))
  )

  p <- forestploter::forest(
    dt,
    est = est_list,
    lower = lo_list,
    upper = hi_list,
    ci_column = c(4L, 6L, 8L, 10L),
    ref_line = 1,
    arrow_lab = c("Protective", "Risk"),
    xlim = xlim,
    ticks_at = ticks,
    x_trans = x_trans,
    xlab = "Hazard Ratio (95% CI)",
    theme = tm,
    title = paste0("Figure 5. Hazard ratios (95% CI) for ", olabel,
                   " by joint trajectory group")
  )

  hdr_rows <- which(is_header)
  if (length(hdr_rows)) {
    p <- forestploter::edit_plot(
      p, row = hdr_rows, gp = grid::gpar(fontface = "bold", fontsize = 10.5))
  }
  p <- forestploter::edit_plot(
    p, part = "header", gp = grid::gpar(fontface = "bold", fontsize = 9.5))

  if (!is.null(out_pdf) && nzchar(out_pdf)) {
    wh <- tryCatch(forestploter::get_wh(p, unit = "in"), error = function(e) c(16, 7))
    w <- max(16.5, as.numeric(wh[1L]) * 1.05)
    h <- max(5.5, as.numeric(wh[2L]) * 1.08)
    grDevices::cairo_pdf(out_pdf, width = w, height = h)
    on.exit(try(grDevices::dev.off(), silent = TRUE), add = TRUE)
    print(p)
    try(grDevices::dev.off(), silent = TRUE)
    on.exit(NULL)
  }
  invisible(p)
}
