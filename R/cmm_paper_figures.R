###############################################################################
# cmm_paper_figures.R — Liu 2026 CMM 文献图面样式
# 仅覆盖 CMM Figure 1–5 的绘制；人数与统计量仍来自本地分析，不改文献框数。
###############################################################################

cmm_paper_n <- function(n) {
  n <- suppressWarnings(as.numeric(n))
  ifelse(is.finite(n), format(as.integer(round(n)), big.mark = ",", scientific = FALSE, trim = TRUE), "")
}

cmm_paper_wrap <- function(x, width = 28L) {
  x <- as.character(x %||% "")
  if (!nzchar(x) || identical(x, "NA")) return("")
  paste(strwrap(x, width = width), collapse = "\n")
}

cmm_paper_family <- function() {
  if (exists("cmm_plot_family", mode = "function")) return(cmm_plot_family())
  "Times New Roman"
}

cmm_theme_paper <- function(base_size = 9) {
  ff <- cmm_paper_family()
  ggplot2::theme_classic(base_size = base_size, base_family = ff) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(hjust = 0.5, face = "bold", size = base_size + 0.5,
                                         family = ff, margin = ggplot2::margin(b = 3)),
      plot.tag = ggplot2::element_text(face = "bold", size = base_size + 2, family = ff),
      plot.tag.position = c(0.01, 0.99),
      axis.title = ggplot2::element_text(size = base_size, family = ff),
      axis.text = ggplot2::element_text(size = base_size - 0.6, family = ff, colour = "grey15"),
      legend.position = "bottom",
      legend.title = ggplot2::element_text(size = base_size - 0.5, family = ff),
      legend.text = ggplot2::element_text(size = base_size - 0.6, family = ff),
      legend.key.width = grid::unit(0.9, "lines"),
      legend.background = ggplot2::element_blank(),
      legend.box.background = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(6, 8, 4, 8),
      axis.line = ggplot2::element_line(linewidth = 0.35, colour = "grey20")
    )
}

cmm_save_gg <- function(path, plot, width, height) {
  path <- if (exists("cmm_native_path", mode = "function")) cmm_native_path(path) else path
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  ff <- cmm_paper_family()
  grDevices::cairo_pdf(path, width = width, height = height, family = ff)
  on.exit(grDevices::dev.off(), add = TRUE)
  print(plot)
  invisible(path)
}

cmm_cluster_cols <- function() {
  c("1" = "#7BA3D0", "2" = "#E39A8B", "3" = "#8FCB8A")
}

cmm_group_cols3 <- function() {
  c("T1" = "#D62728", "T2" = "#2CA02C", "T3" = "#1F77B4",
    "Class 1" = "#D62728", "Class 2" = "#2CA02C", "Class 3" = "#1F77B4")
}

# ---- Figure 1 ---------------------------------------------------------------

.cmm_fig1_box <- function(x, y, w, h, fill, border, label, fontsize = 8.2, bold_last = FALSE) {
  grid::grid.roundrect(
    x = x, y = y, width = w, height = h,
    r = grid::unit(0.08, "inches"),
    gp = grid::gpar(fill = fill, col = border, lwd = 1.1)
  )
  lines <- strsplit(label, "\n", fixed = TRUE)[[1L]]
  n <- length(lines)
  if (n < 1L) return(invisible(NULL))
  ys <- grid::unit(y, "npc") + ((n:1) - (n + 1) / 2) * grid::unit(0.125, "inches")
  for (i in seq_len(n)) {
    face <- if (bold_last && i == n) "bold" else "plain"
    if (i == 1L && n > 1L) face <- "plain"
    grid::grid.text(
      lines[i], x = x, y = ys[i],
      gp = grid::gpar(fontsize = fontsize, fontfamily = cmm_paper_family(),
                      fontface = face, col = "#2C2C2C", lineheight = 0.95)
    )
  }
  invisible(NULL)
}

.cmm_fig1_arrow_v <- function(x, y0, y1) {
  grid::grid.lines(
    x = grid::unit(c(x, x), "npc"),
    y = grid::unit(c(y0, y1), "npc"),
    arrow = grid::arrow(length = grid::unit(0.08, "inches"), type = "closed"),
    gp = grid::gpar(col = "#333333", lwd = 1.05, fill = "#333333")
  )
}

.cmm_fig1_arrow_h <- function(x0, x1, y) {
  grid::grid.lines(
    x = grid::unit(c(x0, x1), "npc"),
    y = grid::unit(c(y, y), "npc"),
    arrow = grid::arrow(length = grid::unit(0.07, "inches"), type = "closed"),
    gp = grid::gpar(col = "#333333", lwd = 1.0, fill = "#333333")
  )
}

.cmm_fig1_panel_rows <- function(rows, panel_pat) {
  if (!is.data.frame(rows) || !nrow(rows)) return(rows)
  if ("Panel" %in% names(rows)) {
    hit <- grepl(panel_pat, as.character(rows$Panel), ignore.case = TRUE)
    if (any(hit)) return(rows[hit, , drop = FALSE])
  }
  rows
}

cmm_draw_fig1 <- function(rows, path, rows_land = NULL) {
  path <- if (exists("cmm_native_path", mode = "function")) cmm_native_path(path) else path
  if (is.list(rows) && !is.data.frame(rows)) {
    rows_land <- rows[[2L]]
    rows <- rows[[1L]]
  }
  base_rows <- .cmm_fig1_panel_rows(rows, "Wave 1|baseline|A ")
  land_rows <- if (!is.null(rows_land)) rows_land else .cmm_fig1_panel_rows(rows, "Wave 3|landmark|B ")
  if (!nrow(land_rows) || identical(land_rows, base_rows)) {
    land_rows <- rows
  }

  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  ff <- cmm_paper_family()
  grDevices::cairo_pdf(path, width = 11, height = 8.35, family = ff)
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::grid.newpage()
  grid::grid.rect(gp = grid::gpar(fill = "#F6F3EE", col = NA))

  grid::grid.text(
    "Study population and analytic cohorts",
    x = 0.035, y = 0.955, just = c("left", "center"),
    gp = grid::gpar(fontsize = 15, fontface = "bold", fontfamily = ff, col = "#2A2A2A")
  )
  grid::grid.text(
    "Wave 1 baseline analyses and Wave 3 landmark analyses of repeated exposures",
    x = 0.035, y = 0.918, just = c("left", "center"),
    gp = grid::gpar(fontsize = 8.4, fontfamily = ff, col = "#6A6560")
  )

  # cards
  grid::grid.roundrect(
    x = 0.255, y = 0.455, width = 0.46, height = 0.84,
    r = grid::unit(0.12, "inches"),
    gp = grid::gpar(fill = "#FFFEFB", col = "#E4DDD4", lwd = 1)
  )
  grid::grid.roundrect(
    x = 0.745, y = 0.455, width = 0.46, height = 0.84,
    r = grid::unit(0.12, "inches"),
    gp = grid::gpar(fill = "#FFFEFB", col = "#E4DDD4", lwd = 1)
  )

  grid::grid.text(
    "Wave 1 baseline cohort",
    x = 0.055, y = 0.845, just = c("left", "center"),
    gp = grid::gpar(fontsize = 11, fontface = "bold", fontfamily = ff, col = "#2A2A2A")
  )
  grid::grid.text(
    "REPEATED-EXPOSURE ANALYSES",
    x = 0.545, y = 0.858, just = c("left", "center"),
    gp = grid::gpar(fontsize = 7.2, fontface = "bold", fontfamily = ff, col = "#C48472")
  )
  grid::grid.text(
    "Wave 3 landmark cohort",
    x = 0.545, y = 0.828, just = c("left", "center"),
    gp = grid::gpar(fontsize = 11, fontface = "bold", fontfamily = ff, col = "#2A2A2A")
  )

  inc_fill <- "#E7F2E8"
  inc_border <- "#B7D3BC"
  exc_fill <- "#F8E8E0"
  exc_border <- "#E2C2B4"

  # Left chain
  left_labs <- c(
    "Participants from CHARLS at Wave 1",
    "Remaining participants",
    "Remaining participants",
    "Wave 1 baseline cohort",
    "Final participants"
  )
  n_left <- min(5L, nrow(base_rows))
  if (n_left >= 1L) {
    left_labs <- left_labs[seq_len(n_left)]
    if (n_left >= 1L) left_labs[1L] <- "Participants from CHARLS at Wave 1"
    if (n_left >= 4L) left_labs[4L] <- "Wave 1 baseline cohort"
    if (n_left >= 5L) left_labs[5L] <- "Final participants"
  }
  y_left <- seq(0.78, 0.16, length.out = max(n_left, 1L))
  box_w <- 0.22
  box_h <- 0.078
  x_main_l <- 0.175
  x_exc_l <- 0.385
  for (i in seq_len(n_left)) {
    lab <- paste0(left_labs[i], "\nN = ", cmm_paper_n(base_rows$n[i]))
    .cmm_fig1_box(x_main_l, y_left[i], box_w, box_h, inc_fill, inc_border, lab, fontsize = 7.6)
    if (i < n_left) {
      .cmm_fig1_arrow_v(x_main_l, y_left[i] - box_h / 2 - 0.004, y_left[i + 1L] + box_h / 2 + 0.012)
      ex <- base_rows$exclude_label[i + 1L]
      if (!is.na(ex) && nzchar(as.character(ex)) && !identical(as.character(ex), "NA")) {
        mid_y <- (y_left[i] + y_left[i + 1L]) / 2
        .cmm_fig1_arrow_h(x_main_l + box_w / 2 + 0.006, x_exc_l - 0.092, mid_y)
        reason <- cmm_paper_wrap(gsub("; ", "\n", as.character(ex), fixed = TRUE), 28L)
        n_lines <- length(strsplit(reason, "\n", fixed = TRUE)[[1L]])
        eh <- min(0.125, 0.030 + 0.016 * n_lines)
        .cmm_fig1_box(x_exc_l, mid_y, 0.178, eh, exc_fill, exc_border, reason, fontsize = 6.2)
      }
    }
  }

  # Right chain
  right_labs <- c(
    "Wave 1 baseline cohort",
    "Wave 3 landmark cohort",
    "Wave 3 landmark analysis cohort"
  )
  n_right <- min(3L, nrow(land_rows))
  y_right <- c(0.76, 0.60, 0.44)[seq_len(n_right)]
  x_main_r <- 0.655
  x_exc_r <- 0.875
  for (i in seq_len(n_right)) {
    lab_i <- if (i <= length(right_labs)) right_labs[i] else as.character(land_rows$step[i])
    lab <- paste0(lab_i, "\nN = ", cmm_paper_n(land_rows$n[i]))
    .cmm_fig1_box(x_main_r, y_right[i], 0.23, 0.078, inc_fill, inc_border, lab, fontsize = 7.5)
    if (i < n_right) {
      .cmm_fig1_arrow_v(x_main_r, y_right[i] - 0.043, y_right[i + 1L] + 0.051)
      ex <- land_rows$exclude_label[i + 1L]
      if (!is.na(ex) && nzchar(as.character(ex)) && !identical(as.character(ex), "NA")) {
        mid_y <- (y_right[i] + y_right[i + 1L]) / 2
        .cmm_fig1_arrow_h(x_main_r + 0.121, x_exc_r - 0.100, mid_y)
        ex_chr <- as.character(ex)
        if (grepl("No paired Wave 3", ex_chr, fixed = TRUE)) {
          n_tot <- sub(".*\\(n = ([0-9,]+).*", "\\1", ex_chr)
          extra <- sub(".*n = [0-9,]+;? ?", "", ex_chr)
          extra <- gsub("[()]", "", extra)
          reason <- paste0(
            paste0("No paired Wave 3 exposure,\n", if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "hypertension" else "CMM", " by Wave 3, age gate,\nor implausible inputs\nn = "),
            format(as.integer(gsub(",", "", n_tot)), big.mark = ","),
            if (nzchar(extra) && !identical(extra, ex_chr)) paste0("\n", extra) else ""
          )
        } else {
          reason <- cmm_paper_wrap(gsub("; ", "\n", ex_chr, fixed = TRUE), 26L)
        }
        n_lines <- length(strsplit(reason, "\n", fixed = TRUE)[[1L]])
        eh <- min(0.145, 0.032 + 0.015 * n_lines)
        .cmm_fig1_box(x_exc_r, mid_y, 0.188, eh, exc_fill, exc_border, reason, fontsize = 5.9)
      }
    }
  }

  if (n_right >= 1L) {
    .cmm_fig1_arrow_v(x_main_r, y_right[n_right] - 0.043, 0.305)
    .cmm_fig1_box(
      x_main_r, 0.255, 0.28, 0.078, inc_fill, inc_border,
      if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "Follow-up after Wave 3\nthrough Wave 5 to ascertain\nincident hypertension" else "Follow-up after Wave 3\nthrough Wave 5 to ascertain\nincident CMM",
      fontsize = 7.2
    )
    last <- land_rows[n_right, , drop = FALSE]
    fl <- suppressWarnings(as.numeric(last$fork_left_n))
    fr <- suppressWarnings(as.numeric(last$fork_right_n))
    if (is.finite(fl) && is.finite(fr)) {
      grid::grid.lines(
        x = grid::unit(c(x_main_r, x_main_r), "npc"),
        y = grid::unit(c(0.216, 0.185), "npc"),
        gp = grid::gpar(col = "#333333", lwd = 1.05)
      )
      grid::grid.lines(
        x = grid::unit(c(0.575, 0.735), "npc"),
        y = grid::unit(c(0.185, 0.185), "npc"),
        gp = grid::gpar(col = "#333333", lwd = 1.05)
      )
      .cmm_fig1_arrow_v(0.575, 0.185, 0.155)
      .cmm_fig1_arrow_v(0.735, 0.185, 0.155)
      def_l <- if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "No incident hypertension" else "No incident CMM"
      def_r <- if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "Incident hypertension" else "Incident CMM"
      left_fork <- as.character(last$fork_left_label %||% def_l)
      right_fork <- as.character(last$fork_right_label %||% def_r)
      if (is.na(left_fork) || !nzchar(left_fork)) left_fork <- def_l
      if (is.na(right_fork) || !nzchar(right_fork)) right_fork <- def_r
      .cmm_fig1_box(
        0.575, 0.105, 0.145, 0.078, "#F3F6F3", "#C9D5C9",
        paste0(left_fork, "\nn = ", cmm_paper_n(fl)), fontsize = 7.2
      )
      .cmm_fig1_box(
        0.735, 0.105, 0.145, 0.078, inc_fill, inc_border,
        paste0(right_fork, "\nn = ", cmm_paper_n(fr)), fontsize = 7.2
      )
    }
  }
  invisible(path)
}

# ---- Figure 2 ---------------------------------------------------------------

.cmm_hull <- function(df, x, y, grp) {
  if (!nrow(df)) return(df[0, , drop = FALSE])
  parts <- split(df, df[[grp]])
  out <- lapply(parts, function(d) {
    d <- d[is.finite(d[[x]]) & is.finite(d[[y]]), , drop = FALSE]
    if (nrow(d) < 3L) return(d[0, , drop = FALSE])
    d[grDevices::chull(d[[x]], d[[y]]), , drop = FALSE]
  })
  do.call(rbind, out)
}

cmm_draw_fig2 <- function(base, land, km, path) {
  ids <- c("METS_IR", "FI", "METS_IR_FI")
  labs <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  long_labs <- c(labs[1], "Frailty Index", labs[3])
  cols <- cmm_cluster_cols()
  plots <- list()

  for (i in seq_along(ids)) {
    el <- km[[ids[i]]]$elbow
    ed <- data.frame(k = el$k, WCSS = el$WCSS)
    plots[[length(plots) + 1L]] <- ggplot2::ggplot(ed, ggplot2::aes(k, WCSS)) +
      ggplot2::geom_vline(xintercept = 3, linetype = "dashed", colour = "#E07A6A", linewidth = 0.45) +
      ggplot2::geom_line(colour = "#333333", linewidth = 0.45) +
      ggplot2::geom_point(colour = "#333333", size = 1.5) +
        ggplot2::scale_x_continuous(breaks = 1:10) +
      ggplot2::scale_y_continuous(labels = function(z) format(z, scientific = FALSE, big.mark = ",", trim = TRUE)) +
      ggplot2::labs(
        title = paste0(long_labs[i], ": Elbow Plot"),
        x = "Number of Clusters",
        y = "Total Within-Cluster Sum of Squares",
        tag = LETTERS[i]
      ) +
      cmm_theme_paper(8.4)
  }

  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    dd <- data.frame(
      x = land[[sp$w1]], y = land[[sp$w3]],
      Cluster = factor(land[[sp$cls]], levels = 1:3)
    )
    dd <- dd[is.finite(dd$x) & is.finite(dd$y) & !is.na(dd$Cluster), , drop = FALSE]
    hull <- .cmm_hull(dd, "x", "y", "Cluster")
    plots[[length(plots) + 1L]] <- ggplot2::ggplot(dd, ggplot2::aes(x, y, colour = Cluster, fill = Cluster)) +
      ggplot2::geom_polygon(data = hull, ggplot2::aes(group = Cluster), alpha = 0.16, colour = NA) +
      ggplot2::geom_point(size = 0.55, alpha = 0.55, stroke = 0) +
      ggplot2::scale_colour_manual(values = cols) +
      ggplot2::scale_fill_manual(values = cols) +
      ggplot2::labs(
        title = paste0(long_labs[i], ": Three-Cluster Solution"),
        x = paste0(labs[i], " at Wave 1"),
        y = paste0(labs[i], " at Wave 3"),
        tag = LETTERS[i + 3L],
        colour = "Cluster", fill = "Cluster"
      ) +
      cmm_theme_paper(8.4)
  }

  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m1 <- tapply(land[[sp$w1]], land[[sp$cls]], mean, na.rm = TRUE)
    m3 <- tapply(land[[sp$w3]], land[[sp$cls]], mean, na.rm = TRUE)
    td <- data.frame(
      Wave = rep(c(1, 3), each = 3),
      value = c(as.numeric(m1[as.character(1:3)]), as.numeric(m3[as.character(1:3)])),
      Cluster = factor(rep(1:3, 2), levels = 1:3)
    )
    plots[[length(plots) + 1L]] <- ggplot2::ggplot(td, ggplot2::aes(Wave, value, colour = Cluster, group = Cluster)) +
      ggplot2::geom_line(linewidth = 0.7) +
      ggplot2::geom_point(size = 1.8) +
      ggplot2::scale_colour_manual(values = cols) +
      ggplot2::scale_x_continuous(breaks = c(1, 3), labels = c("Wave 1", "Wave 3")) +
      ggplot2::labs(
        title = paste0(long_labs[i], ": Mean Trajectories by Cluster"),
        x = "Time Point",
        y = paste0("Mean ", labs[i]),
        tag = LETTERS[i + 6L],
        colour = "Cluster"
      ) +
      cmm_theme_paper(8.4)
  }

  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    ok <- !is.na(base[[sp$cls]]) & base$event_base %in% c(0, 1)
    cls <- factor(base[[sp$cls]][ok], levels = 1:3)
    ev <- base$event_base[ok]
    tab <- as.data.frame(table(Cluster = cls, Status = ifelse(ev == 1, if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "Hypertension" else "CMM", if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "No hypertension" else "No CMM")),
                         stringsAsFactors = FALSE)
    st_lv <- if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) c("No hypertension", "Hypertension") else c("No CMM", "CMM")
    tab$Status <- factor(tab$Status, levels = st_lv)
    tab$pct <- ave(tab$Freq, tab$Cluster, FUN = function(z) if (sum(z) > 0) 100 * z / sum(z) else 0)
    plots[[length(plots) + 1L]] <- ggplot2::ggplot(tab, ggplot2::aes(Cluster, pct, fill = Status)) +
      ggplot2::geom_col(position = ggplot2::position_dodge(width = 0.72), width = 0.66, colour = NA) +
      ggplot2::geom_text(
        ggplot2::aes(label = sprintf("%.1f%%", pct)),
        position = ggplot2::position_dodge(width = 0.72),
        vjust = -0.35, size = 2.3, family = cmm_paper_family(), colour = "grey20"
      ) +
      fill_vals <- stats::setNames(c("#D6E4F0", "#E7A39A"), st_lv)
      ggplot2::scale_fill_manual(values = fill_vals) +
      ggplot2::scale_y_continuous(limits = c(0, 112), breaks = seq(0, 100, 25),
                                  labels = function(z) paste0(z, "%")) +
      ggplot2::labs(
        title = paste0(labs[i], ": ", if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "hypertension" else "CMM", " outcomes by cluster"),
        x = "Cluster", y = "Proportion",
        tag = LETTERS[i + 9L], fill = NULL
      ) +
      cmm_theme_paper(8.4)
  }

  fig <- patchwork::wrap_plots(plots, ncol = 3) +
    patchwork::plot_annotation(
      title = "K-means Clustering Analyses",
        theme = ggplot2::theme(
          plot.title = ggplot2::element_text(
            hjust = 0.5, face = "bold", size = 13, family = cmm_paper_family()
          )
        )
    )
  cmm_save_gg(path, fig, 10.6, 10.8)
}

# ---- Figure 3 ---------------------------------------------------------------

.cmm_cumhaz_df <- function(d, group) {
  dd <- d[is.finite(d$time_base) & d$time_base > 0 & !is.na(d[[group]]), , drop = FALSE]
  dd$grp <- factor(dd[[group]])
  if (nrow(dd) < 5L || nlevels(dd$grp) < 1L) {
    return(list(curve = data.frame(), p = NA_real_, levels = character()))
  }
  fit <- survival::survfit(survival::Surv(time_base, event_base) ~ grp, data = dd)
  s <- summary(fit)
  curve <- data.frame(
    time = s$time,
    haz = s$cumhaz,
    grp = sub("^grp=", "", as.character(s$strata)),
    stringsAsFactors = FALSE
  )
  # start each stratum at time 0
  starts <- data.frame(time = 0, haz = 0, grp = levels(dd$grp), stringsAsFactors = FALSE)
  curve <- rbind(starts, curve)
  sdif <- survival::survdiff(survival::Surv(time_base, event_base) ~ grp, data = dd)
  p <- 1 - stats::pchisq(sdif$chisq, length(sdif$n) - 1)
  list(curve = curve, p = p, levels = levels(dd$grp))
}

.cmm_fig3_panel <- function(d, group, legend_title, tag) {
  st <- .cmm_cumhaz_df(d, group)
  p_txt <- cmm_fmt_p(st$p)
  p_lab <- if (!nzchar(p_txt)) "Log-rank p = NA" else if (startsWith(p_txt, "<") || startsWith(p_txt, ">")) {
    paste0("Log-rank p ", p_txt)
  } else {
    paste0("Log-rank p = ", p_txt)
  }
  cols <- cmm_group_cols3()
  present <- intersect(names(cols), unique(st$curve$grp))
  if (!length(present)) present <- unique(st$curve$grp)
  y_top <- max(st$curve$haz, na.rm = TRUE)
  if (!is.finite(y_top) || y_top <= 0) y_top <- 0.1
  ggplot2::ggplot(st$curve, ggplot2::aes(time, haz, colour = grp)) +
    ggplot2::geom_step(linewidth = 0.55, direction = "hv") +
    ggplot2::scale_colour_manual(values = cols[present], breaks = present, name = legend_title) +
    ggplot2::annotate(
      "text", x = 0.2, y = y_top * 0.58, label = p_lab,
      hjust = 0, vjust = 0.5, size = 2.45, family = cmm_paper_family(), colour = "grey15"
    ) +
    ggplot2::labs(title = if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "Incident hypertension" else "Incident CMM", x = "Time (years)", y = "Cumulative Hazard", tag = tag) +
    cmm_theme_paper(8) +
    ggplot2::theme(
      legend.position = c(0.02, 0.98),
      legend.justification = c(0, 1),
      legend.background = ggplot2::element_rect(fill = "white", colour = "grey70", linewidth = 0.25),
      legend.title = ggplot2::element_text(size = 6.4, face = "bold"),
      legend.text = ggplot2::element_text(size = 6.2),
      legend.key.height = grid::unit(0.7, "lines"),
      plot.margin = ggplot2::margin(8, 8, 4, 6)
    )
}

cmm_draw_fig3 <- function(base, land, path) {
  # 文献 Fig.3：各面板时间从 Wave 1 起算，并包含 Wave 2–3 首录事件。
  # 累积三分位和两波 class 用基线队列里已有 Wave 3 暴露的人，不再内连接到已剔除早发事件的 landmark。
  m <- base
  if (is.data.frame(land) && "ID" %in% names(base) && "ID" %in% names(land)) {
    keep <- intersect(c("ID", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI",
                        "METS_IR_Class", "FI_Class", "METS_IR_FI_Class"), names(land))
    miss_cum <- !"cum_METS_IR_FI" %in% names(m) || !any(is.finite(m$cum_METS_IR_FI))
    if (miss_cum && length(keep) > 1L) {
      m <- merge(base, land[, keep, drop = FALSE], by = "ID", all.x = TRUE, suffixes = c("", "_L"))
      for (v in c("cum_METS_IR", "cum_FI", "cum_METS_IR_FI",
                  "METS_IR_Class", "FI_Class", "METS_IR_FI_Class")) {
        if (paste0(v, "_L") %in% names(m)) {
          m[[v]] <- ifelse(is.na(m[[v]]) | !is.finite(suppressWarnings(as.numeric(m[[v]]))),
                           m[[paste0(v, "_L")]], m[[v]])
        }
      }
    }
  }
  ids <- c("METS_IR", "FI", "METS_IR_FI")
  labs3 <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  legend_w1 <- c(paste(labs3[1], "tertiles"), "Frailty index tertiles", paste(labs3[3], "tertiles"))
  legend_cum <- c(paste0("cum", labs3[1], " tertiles"), "cumFI tertiles", paste0("cum", labs3[3], " tertiles"))
  legend_cls <- c(paste("Cluster", labs3[1]), "Cluster FI", paste("Cluster", labs3[3]))
  plots <- list()
  tag_i <- 1L
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$tert_b <- cmm_tertile(m[[sp$w1]])
    plots[[length(plots) + 1L]] <- .cmm_fig3_panel(m, "tert_b", legend_w1[i], LETTERS[tag_i])
    tag_i <- tag_i + 1L
  }
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$tert_c <- cmm_tertile(m[[sp$cum]])
    plots[[length(plots) + 1L]] <- .cmm_fig3_panel(m, "tert_c", legend_cum[i], LETTERS[tag_i])
    tag_i <- tag_i + 1L
  }
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$cls_f <- ifelse(is.na(m[[sp$cls]]), NA, paste0("Class ", m[[sp$cls]]))
    plots[[length(plots) + 1L]] <- .cmm_fig3_panel(m, "cls_f", legend_cls[i], LETTERS[tag_i])
    tag_i <- tag_i + 1L
  }
  fig <- patchwork::wrap_plots(plots, ncol = 3)
  cmm_save_gg(path, fig, 10.8, 10.4)
}

# ---- Figure 4 ---------------------------------------------------------------

.cmm_rcs_fit <- function(d, time, event, expo, ref) {
  cov <- cmm_model_covars("m2", paper_glucose = TRUE)
  dd <- cmm_complete(d, c(time, event, expo, cov))
  dd <- dd[is.finite(dd[[time]]) & dd[[time]] > 0, , drop = FALSE]
  knots <- stats::quantile(dd[[expo]], probs = c(0.05, 0.35, 0.65, 0.95), na.rm = TRUE)
  dd$y_time <- dd[[time]]
  dd$y_event <- dd[[event]]
  dd$x <- dd[[expo]]
  keep_cols <- unique(c("y_time", "y_event", "x", cov))
  dd2 <- dd[, keep_cols, drop = FALSE]
  for (cv in cov) {
    if (is.factor(dd2[[cv]]) || is.character(dd2[[cv]])) dd2[[cv]] <- factor(dd2[[cv]])
  }
  if (!requireNamespace("rms", quietly = TRUE)) return(NULL)
  ddist <- rms::datadist(dd2)
  assign("ddist", ddist, envir = .GlobalEnv)
  options(datadist = "ddist")
  assign <- paste(cov, collapse = " + ")
  fml <- stats::as.formula(paste0(
    "survival::Surv(y_time, y_event) ~ rms::rcs(x, parms = c(",
    paste(as.numeric(knots), collapse = ","), ")) + ", assign
  ))
  fit <- tryCatch(rms::cph(fml, data = dd2, x = TRUE, y = TRUE), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  an <- tryCatch(anova(fit), error = function(e) NULL)
  p_all <- NA_real_
  p_nl <- NA_real_
  if (!is.null(an)) {
    rn <- rownames(an)
    if ("x" %in% rn) p_all <- suppressWarnings(as.numeric(an["x", "P"]))
    nl <- grep("Nonlinear", rn, value = TRUE)
    if (length(nl)) p_nl <- suppressWarnings(as.numeric(an[nl[1L], "P"]))
  }
  pred <- tryCatch(rms::Predict(fit, x, ref.zero = TRUE, conf.int = 0.95), error = function(e) NULL)
  if (is.null(pred)) return(NULL)
  yref <- approx(pred$x, pred$yhat, xout = ref, rule = 2)$y
  curve <- data.frame(
    x = pred$x,
    hr = exp(pred$yhat - yref),
    lo = exp(pred$lower - yref),
    hi = exp(pred$upper - yref)
  )
  list(curve = curve, expo = dd[[expo]], p_overall = p_all, p_nonlinear = p_nl, knots = knots, ref = ref)
}

.cmm_fig4_panel <- function(fit, xlab, tag) {
  if (is.null(fit)) {
    return(ggplot2::ggplot() + ggplot2::labs(title = tag) + cmm_theme_paper())
  }
  curve <- fit$curve
  curve <- curve[is.finite(curve$hr) & is.finite(curve$lo) & is.finite(curve$hi) &
                   curve$lo > 0 & curve$hi > 0, , drop = FALSE]
  xref <- fit$ref
  x <- fit$expo[is.finite(fit$expo)]
  hh <- graphics::hist(x, breaks = 36, plot = FALSE)
  y_floor <- 0.09
  y_top_hist <- 0.28
  hist_df <- data.frame(
    xmin = head(hh$breaks, -1),
    xmax = tail(hh$breaks, -1),
    ymin = y_floor,
    ymax = y_floor + (hh$counts / max(hh$counts)) * (y_top_hist - y_floor)
  )
  p_lab <- paste0(
    "P for overall: ", cmm_fmt_p(fit$p_overall), "\n",
    "P for non-linearity: ", cmm_fmt_p(fit$p_nonlinear)
  )
  ref_lab <- sprintf("Ref. point = %.2f", xref)
  y_max <- max(10, max(curve$hi, na.rm = TRUE) * 1.05)
  ggplot2::ggplot(curve, ggplot2::aes(x, hr)) +
    ggplot2::geom_rect(
      data = hist_df,
      ggplot2::aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax),
      inherit.aes = FALSE, fill = "#B9D4EA", colour = NA, alpha = 0.85
    ) +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = lo, ymax = hi), fill = "#F4B6B0", alpha = 0.55) +
    ggplot2::geom_line(colour = "#E24B4B", linewidth = 0.8) +
    ggplot2::geom_hline(yintercept = 1, linetype = "dashed", colour = "#3AA6A0", linewidth = 0.4) +
    ggplot2::geom_vline(xintercept = xref, linetype = "dashed", colour = "#3AA6A0", linewidth = 0.4) +
    ggplot2::annotate(
      "text", x = Inf, y = Inf, label = p_lab,
      hjust = 1.05, vjust = 1.3, size = 2.6, family = cmm_paper_family(),
      fontface = "italic", colour = "grey10", lineheight = 0.95
    ) +
    ggplot2::annotate(
      "text", x = xref, y = 2.4, label = ref_lab,
      hjust = -0.05, vjust = 0, size = 2.5, family = cmm_paper_family(),
      fontface = "italic", colour = "#2F8F8A"
    ) +
    ggplot2::scale_y_log10(
      breaks = c(0.1, 0.2, 0.5, 1, 2, 5, 10),
      labels = c("0.1", "0.2", "0.5", "1.0", "2.0", "5.0", "10.0")
    ) +
    ggplot2::coord_cartesian(
      xlim = range(c(curve$x, hist_df$xmin, hist_df$xmax), na.rm = TRUE),
      ylim = c(y_floor, y_max), clip = "off"
    ) +
    ggplot2::labs(x = xlab, y = "Hazard Ratio", tag = tag) +
    cmm_theme_paper(9) +
    ggplot2::theme(plot.margin = ggplot2::margin(10, 12, 6, 8))
}

cmm_draw_fig4 <- function(base, land, path) {
  ref_b <- stats::median(base$METS_IR_FI_w1, na.rm = TRUE)
  ref_c <- stats::median(land$cum_METS_IR_FI, na.rm = TRUE)
  a <- .cmm_rcs_fit(base, "time_base", "event_base", "METS_IR_FI_w1", ref_b)
  b <- .cmm_rcs_fit(land, "time_land", "event_land", "cum_METS_IR_FI", ref_c)
  labj <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs()[[3]] else "METS-IR-FI"
  fig <- .cmm_fig4_panel(a, labj, "A") + .cmm_fig4_panel(b, paste0("Cum", labj), "B")
  cmm_save_gg(path, fig, 10.6, 5.15)
  invisible(list(
    baseline = if (is.null(a)) NULL else a[c("p_overall", "p_nonlinear", "knots", "ref")],
    cumulative = if (is.null(b)) NULL else b[c("p_overall", "p_nonlinear", "knots", "ref")],
    ref_b = ref_b, ref_c = ref_c
  ))
}

# ---- Figure 5 ---------------------------------------------------------------

.cmm_roc_short <- c(
  "Baseline METS-IR" = "METS-IR",
  "Baseline FI" = "FI",
  "Baseline METS-IR-FI" = "METS-IR-FI",
  "Cumulative METS-IR" = "cumMETS-IR",
  "Cumulative FI" = "cumFI",
  "Cumulative METS-IR-FI" = "cumMETS-IR-FI"
)

.cmm_roc_cols <- c(
  "cumMETS-IR-FI" = "#E24B4B",
  "cumFI" = "#3CB371",
  "METS-IR-FI" = "#3AA6A0",
  "METS-IR" = "#E07A5F",
  "cumMETS-IR" = "#5B8FF9",
  "FI" = "#C77DFF"
)

cmm_refresh_roc_maps <- function() {
  labs <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  short <- stats::setNames(
    c(labs[1], "FI", labs[3], paste0("cum", labs[1]), "cumFI", paste0("cum", labs[3])),
    c(paste("Baseline", labs[1]), "Baseline FI", paste("Baseline", labs[3]),
      paste("Cumulative", labs[1]), "Cumulative FI", paste("Cumulative", labs[3]))
  )
  cols <- stats::setNames(
    c("#E24B4B", "#3CB371", "#3AA6A0", "#E07A5F", "#5B8FF9", "#C77DFF"),
    c(paste0("cum", labs[3]), "cumFI", labs[3], labs[1], paste0("cum", labs[1]), "FI")
  )
  assign(".cmm_roc_short", short, envir = .GlobalEnv)
  assign(".cmm_roc_cols", cols, envir = .GlobalEnv)
  invisible(list(short = short, cols = cols, labs = labs))
}

cmm_draw_fig5 <- function(bundle, path) {
  .maps <- cmm_refresh_roc_maps()
  labs3 <- .maps$labs
  roc_rows <- list()
  auc_map <- list()
  if (is.data.frame(bundle$table)) {
    for (i in seq_len(nrow(bundle$table))) {
      nm <- as.character(bundle$table$Predictor[i])
      short <- unname(.cmm_roc_short[nm] %||% nm)
      auc_txt <- sub(" \\*.*$", "", as.character(bundle$table$AUC[i]))
      auc_num <- suppressWarnings(as.numeric(sub(" .*", "", auc_txt)))
      auc_map[[short]] <- list(label = sprintf("%s  : %.3f", short, auc_num), auc = auc_num)
    }
  }
  for (nm in names(bundle$rocs)) {
    roc <- bundle$rocs[[nm]]$roc
    short <- unname(.cmm_roc_short[nm] %||% nm)
    roc_rows[[length(roc_rows) + 1L]] <- data.frame(
      fpr = 1 - roc$specificities,
      tpr = roc$sensitivities,
      model = short,
      stringsAsFactors = FALSE
    )
  }
  roc_df <- do.call(rbind, roc_rows)
  ord <- names(sort(vapply(auc_map, function(z) z$auc %||% 0, numeric(1)), decreasing = TRUE))
  if (!length(ord)) ord <- unique(roc_df$model)
  roc_df$model <- factor(roc_df$model, levels = ord)
  leg_labs <- vapply(ord, function(s) auc_map[[s]]$label %||% s, character(1))
  cols <- .cmm_roc_cols[ord]
  cols[is.na(cols)] <- "#666666"

  p_roc <- ggplot2::ggplot(roc_df, ggplot2::aes(fpr, tpr, colour = model)) +
    ggplot2::geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = "grey55", linewidth = 0.4) +
    ggplot2::geom_line(linewidth = 0.7) +
    ggplot2::scale_colour_manual(values = cols, labels = leg_labs, name = "AUC") +
    ggplot2::coord_equal(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
    ggplot2::labs(
      title = if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "ROC curve for incident hypertension" else "ROC curve for incident CMM",
      x = "1 - Specificity", y = "Sensitivity", tag = "A"
    ) +
    cmm_theme_paper(9) +
    ggplot2::theme(
      legend.position = c(0.98, 0.04),
      legend.justification = c(1, 0),
      legend.background = ggplot2::element_rect(fill = "white", colour = "grey75", linewidth = 0.25),
      legend.title = ggplot2::element_text(size = 7, face = "bold"),
      legend.text = ggplot2::element_text(size = 6.4),
      legend.key.height = grid::unit(0.72, "lines")
    )

  # DCA
  dca_plot <- ggplot2::ggplot() +
    ggplot2::labs(title = if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$active)) "DCA curve for incident hypertension" else "DCA curve for incident CMM", tag = "B") +
    cmm_theme_paper(9)
  m <- bundle$data
  if (is.data.frame(m) && requireNamespace("dcurves", quietly = TRUE)) {
    m$y <- as.integer(m$event_base == 1)
    preds <- c("METS_IR_w1", "FI_w1", "METS_IR_FI_w1", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI")
    dd <- m[stats::complete.cases(m[, c("y", preds), drop = FALSE]) & m$y %in% c(0, 1), , drop = FALSE]
    pcols <- paste0("p_", preds)
    for (i in seq_along(preds)) {
      fit <- tryCatch(
        stats::glm(stats::as.formula(paste("y ~", preds[i])), data = dd, family = stats::binomial()),
        error = function(e) NULL
      )
      dd[[pcols[i]]] <- if (is.null(fit)) NA_real_ else as.numeric(stats::predict(fit, type = "response"))
    }
    dca <- tryCatch(
      dcurves::dca(
        stats::as.formula(paste("y ~", paste(pcols, collapse = " + "))),
        data = dd, thresholds = seq(0.01, 0.99, 0.01)
      ),
      error = function(e) NULL
    )
    dca_df <- tryCatch(as.data.frame(dca), error = function(e) NULL)
    if (is.null(dca_df) && !is.null(dca$dca)) dca_df <- as.data.frame(dca$dca)
    if (is.data.frame(dca_df) && nrow(dca_df) &&
        all(c("variable", "threshold") %in% names(dca_df))) {
      prev <- mean(dd$y == 1)
      dca_df$net_benefit_std <- dca_df$net_benefit / prev
      nb_col <- "net_benefit_std"
      lab_map <- c(
        p_METS_IR_w1 = labs3[1],
        p_FI_w1 = "FI",
        p_METS_IR_FI_w1 = labs3[3],
        p_cum_METS_IR = paste0("cum", labs3[1]),
        p_cum_FI = "cumFI",
        p_cum_METS_IR_FI = paste0("cum", labs3[3]),
        all = "All",
        none = "None"
      )
      dca_df$variable <- as.character(dca_df$variable)
      dca_df$label <- unname(lab_map[dca_df$variable])
      dca_df$label[is.na(dca_df$label)] <- dca_df$variable[is.na(dca_df$label)]
      dca_df$nb <- dca_df[[nb_col]]
      keep <- dca_df$label %in% c(unname(.cmm_roc_short), "All", "None")
      dca_df <- dca_df[keep & is.finite(dca_df$nb), , drop = FALSE]
      dca_cols <- c(.cmm_roc_cols, All = "#333333", None = "#9A9A9A")
      dca_df$label <- factor(
        dca_df$label,
        levels = c(paste0("cum", labs3[3]), "cumFI", labs3[3], labs3[1], paste0("cum", labs3[1]), "FI", "All", "None")
      )
      ylab <- "Standardized Net Benefit"
      ylim <- c(-0.05, 1.02)
      # cost:benefit ticks used by the paper
      cb_thr <- c(1 / 101, 1 / 5, 2.3 / 3.3, 4 / 5, 100 / 101)
      cb_lab <- c("1:100", "1:4", "2.3:1", "4:1", "100:1")
      dca_plot <- ggplot2::ggplot(dca_df, ggplot2::aes(threshold, nb, colour = label, linetype = label)) +
        ggplot2::geom_hline(yintercept = 0, colour = "grey70", linewidth = 0.3) +
        ggplot2::geom_line(linewidth = 0.65) +
        ggplot2::scale_colour_manual(values = dca_cols, name = NULL) +
        ggplot2::scale_linetype_manual(
          values = c(
            stats::setNames(rep("solid", 6), c(paste0("cum", labs3[3]), "cumFI", labs3[3], labs3[1], paste0("cum", labs3[1]), "FI")),
            "All" = "dashed", "None" = "dashed"
          ),
          name = NULL
        ) +
        ggplot2::scale_x_continuous(
          limits = c(0, 1),
          sec.axis = ggplot2::sec_axis(~ ., breaks = cb_thr, labels = cb_lab, name = "Cost:Benefit Ratio")
        ) +
        ggplot2::coord_cartesian(ylim = ylim) +
        ggplot2::labs(
          title = "DCA curve for incident CMM",
          x = "High Risk Threshold", y = ylab, tag = "B"
        ) +
        cmm_theme_paper(9) +
        ggplot2::theme(
          legend.position = c(0.98, 0.98),
          legend.justification = c(1, 1),
          legend.background = ggplot2::element_rect(fill = "white", colour = "grey75", linewidth = 0.25),
          legend.text = ggplot2::element_text(size = 6.3),
          legend.key.height = grid::unit(0.7, "lines")
        )
    }
  }

  fig <- p_roc + dca_plot
  cmm_save_gg(path, fig, 10.7, 5.05)
}
