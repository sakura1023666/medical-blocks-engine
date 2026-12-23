###############################################################################
#  competing_risk_pub.R — Lai 风格 Figure 绘图工具（森林图 / RCS / CIF+风险表）
###############################################################################

.competing_pub_db <- function(cfg) {
  db <- as.character((cfg$project %||% list())$database %||% "MIMIC")[1L]
  if (!nzchar(db)) "MIMIC" else db
}

#' 单库图内题去掉 Figure N-DB 后缀（文件名可仍带库名，由 finalize strip）
.competing_pub_strip_fig_db_title <- function(title) {
  title <- as.character(title %||% "")[1L]
  sub("^(Figure [0-9]+)-[A-Za-z0-9]+\\. ", "\\1. ", title)
}

#' 期刊图题只出现在图注；默认不把 Figure N 烘焙进图面（防报告侧重编号后内嵌旧号）
.competing_pub_want_embedded_title <- function(cfg = NULL, flag = NULL) {
  if (!is.null(flag)) return(isTRUE(flag))
  if (is.list(cfg)) {
    cr <- cfg$competing_risk %||% list()
    if (!is.null(cr$pub_figure_embedded_title)) {
      return(isTRUE(cr$pub_figure_embedded_title))
    }
  }
  FALSE
}

.competing_traj_class_order <- function(groups) {
  pref <- c("Decreasing", "Stable", "Increasing", "Low", "Middle", "High")
  groups <- unique(as.character(groups))
  groups <- groups[!is.na(groups) & nzchar(groups)]
  c(intersect(pref, groups), setdiff(groups, pref))
}

#' 轨迹三类固定色：Decreasing 玫红 / Stable 绿 / Increasing 蓝（轨迹图与 CIF 共用）
.competing_traj_class_colors <- function(groups) {
  pal <- c(Decreasing = "#E16A86", Stable = "#50A315", Increasing = "#009ADE")
  groups <- as.character(groups)
  if (length(groups) && all(groups %in% names(pal))) {
    return(unname(pal[groups]))
  }
  cols <- grDevices::hcl.colors(max(3L, length(groups)), "Dark 3")[seq_along(groups)]
  cols
}

.competing_cif_strata_levels <- function(x) {
  x <- unique(as.character(x))
  x <- x[!is.na(x) & nzchar(x)]
  if (any(grepl("^Q[1-4]$", x))) {
    pref <- paste0("Q", 1:4)
    return(c(intersect(pref, x), setdiff(x, pref)))
  }
  .competing_traj_class_order(x)
}

.competing_cif_group_colors <- function(groups) {
  groups <- as.character(groups)
  traj_hit <- groups %in% c("Decreasing", "Stable", "Increasing")
  if (length(groups) && all(traj_hit)) {
    return(.competing_traj_class_colors(groups))
  }
  grDevices::hcl.colors(max(1L, length(groups)), "Dark 3")
}

#' 各类 LMM BLUP 类均值轨迹（固定效应 + 随机效应），禁止用逐人 OLS 均值冒充
.competing_lmm_blup_class_curves <- function(long, traj_map,
                                             id_col = "ID",
                                             day_col = "day",
                                             value_col = "value",
                                             traj_col = "trajectory") {
  if (!requireNamespace("lme4", quietly = TRUE)) return(NULL)
  if (is.null(long) || !is.data.frame(long) || !nrow(long)) return(NULL)
  if (is.null(traj_map) || !is.data.frame(traj_map) || !nrow(traj_map)) return(NULL)
  need_l <- c(id_col, day_col, value_col)
  need_t <- c(id_col, traj_col)
  if (!all(need_l %in% names(long)) || !all(need_t %in% names(traj_map))) return(NULL)
  d <- long[, need_l, drop = FALSE]
  d[[id_col]] <- as.character(d[[id_col]])
  d[[day_col]] <- suppressWarnings(as.numeric(d[[day_col]]))
  d[[value_col]] <- suppressWarnings(as.numeric(d[[value_col]]))
  d <- d[is.finite(d[[day_col]]) & is.finite(d[[value_col]]), , drop = FALSE]
  if (nrow(d) < 50L) return(NULL)
  names(d)[names(d) == id_col] <- "ID"
  names(d)[names(d) == day_col] <- "day"
  names(d)[names(d) == value_col] <- "y"
  fit <- tryCatch(
    lme4::lmer(y ~ day + (1 + day | ID), data = d),
    error = function(e) tryCatch(
      lme4::lmer(y ~ day + (1 | ID), data = d),
      error = function(e2) NULL
    )
  )
  if (is.null(fit)) return(NULL)
  re <- tryCatch(as.data.frame(lme4::ranef(fit)$ID), error = function(e) NULL)
  if (is.null(re) || !nrow(re)) return(NULL)
  fx <- tryCatch(lme4::fixef(fit), error = function(e) NULL)
  if (is.null(fx)) return(NULL)
  blup <- data.frame(
    ID = as.character(rownames(re)),
    intercept = as.numeric(fx[["(Intercept)"]]) + if ("(Intercept)" %in% names(re)) re[["(Intercept)"]] else re[[1L]],
    slope = as.numeric(if ("day" %in% names(fx)) fx[["day"]] else 0) +
      if ("day" %in% names(re)) re[["day"]] else 0,
    stringsAsFactors = FALSE
  )
  mp <- unique(traj_map[, need_t, drop = FALSE])
  names(mp)[names(mp) == id_col] <- "ID"
  names(mp)[names(mp) == traj_col] <- "traj"
  mp$ID <- as.character(mp$ID)
  mp$traj <- as.character(mp$traj)
  mm <- merge(blup, mp, by = "ID")
  mm <- mm[!is.na(mm$traj) & nzchar(mm$traj), , drop = FALSE]
  if (!nrow(mm)) return(NULL)
  groups <- .competing_traj_class_order(unique(mm$traj))
  days <- sort(unique(as.integer(d$day)))
  out <- lapply(groups, function(g) {
    sub <- mm[mm$traj == g, , drop = FALSE]
    if (!nrow(sub)) return(NULL)
    int_m <- mean(sub$intercept, na.rm = TRUE)
    sl_m <- mean(sub$slope, na.rm = TRUE)
    data.frame(
      traj = g, day = days, y = int_m + sl_m * days,
      mean_intercept = int_m, mean_slope = sl_m, n = nrow(sub),
      stringsAsFactors = FALSE
    )
  })
  names(out) <- groups
  out
}

.competing_pub_write_xlsx <- function(df, path, title = NULL) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  if (is.null(title) || !nzchar(title)) {
    title <- sub("\\.xlsx$", "", basename(path))
  }
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    tryCatch({
      sci_xlsx_single_header_booktabs(path, title = title, df_body = as.data.frame(df, stringsAsFactors = FALSE))
      return(invisible(path))
    }, error = function(e) NULL)
  }
  if (requireNamespace("openxlsx", quietly = TRUE)) {
    wb <- openxlsx::createWorkbook()
    openxlsx::addWorksheet(wb, "Table", gridLines = FALSE)
    openxlsx::writeData(wb, "Table", title, startRow = 1, colNames = FALSE)
    openxlsx::mergeCells(wb, "Table", rows = 1, cols = 1:max(1L, ncol(df)))
    openxlsx::writeData(wb, "Table", df, startRow = 3, colNames = TRUE)
    hs <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
                                border = "TopBottom", borderStyle = c("medium", "thin"),
                                halign = "center", valign = "center")
    bs <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11, halign = "center")
    openxlsx::addStyle(wb, "Table", hs, rows = 3, cols = 1:ncol(df), gridExpand = TRUE)
    if (nrow(df) > 0) {
      openxlsx::addStyle(wb, "Table", bs, rows = 4:(3 + nrow(df)), cols = 1:ncol(df), gridExpand = TRUE)
    }
    openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  } else {
    utils::write.csv(df, sub("\\.xlsx$", ".csv", path), row.names = FALSE, fileEncoding = "UTF-8")
  }
  invisible(path)
}

.competing_scrub_footnote_display <- function(fn) {
  fn <- as.character(fn %||% "")[1L]
  if (!nzchar(fn)) return(fn)
  toks <- unique(unlist(regmatches(
    fn, gregexpr("[A-Za-z][A-Za-z0-9]*(?:_[A-Za-z0-9]+)+", fn, perl = TRUE)
  )))
  for (t in toks) {
    lab <- if (exists("pipeline_display_label", mode = "function")) {
      pipeline_display_label(t)
    } else {
      gsub("_", " ", t, fixed = TRUE)
    }
    if (nzchar(lab) && !identical(lab, t)) fn <- gsub(t, lab, fn, fixed = TRUE)
  }
  # 兜底：残留编程下划线改空格
  fn <- gsub("([A-Za-z0-9])_([A-Za-z0-9])", "\\1 \\2", fn, perl = TRUE)
  fn
}

.competing_cov_footnote <- function(ctx, dual_section = TRUE) {
  covs <- ctx$results$competing_model_covs
  fn <- if (!is.null(covs$footnote) && nzchar(as.character(covs$footnote)[1L])) {
    as.character(covs$footnote)[1L]
  } else {
    "Model 1/4: unadjusted; Model 2/5: demographics; Model 3/6: demographics + selected covariates"
  }
  # 剥调试尾注（历史结果可能仍含）
  fn <- sub("\\s*\\[model3_sig_search:[^\\]]*\\]", "", fn, perl = TRUE)
  fn <- trimws(fn)
  # Fig2/7 仅 Model 1–3：勿写 Model 1/4 模板
  if (!isTRUE(dual_section)) {
    fn <- gsub("Model 1/4", "Model 1", fn, fixed = TRUE)
    fn <- gsub("Model 2/5", "Model 2", fn, fixed = TRUE)
    fn <- gsub("Model 3/6", "Model 3", fn, fixed = TRUE)
  }
  .competing_scrub_footnote_display(fn)
}

#' Lai 风格多时点森林图；可选双段（Competing / Standard）与 Model1–6
.competing_pub_forest_lai <- function(tab, title, outfile, horizons = c(7, 14, 28),
                                      term_pat = "Q[2-4]|T[2-9]|Stable|Increasing",
                                      methods = NULL,
                                      footnote = NULL,
                                      dual_section = FALSE) {
  # Lai 2025 Fig2/5/7/9：横版紧凑森林；斑马底色；参照行留空；线性 HR 轴；
  # HR 文案 "1.35(0.97-1.88)"（无空格）。
  dir.create(dirname(outfile), recursive = TRUE, showWarnings = FALSE)
  title <- gsub("_", " ", title, fixed = TRUE)
  title <- sub("^(Figure [0-9]+)-[A-Za-z0-9]+\\. ", "\\1. ", title)
  footnote <- if (!is.null(footnote)) .competing_scrub_footnote_display(footnote) else footnote
  .ff <- if (exists("resolve_plot_font_family", mode = "function")) {
    resolve_plot_font_family()
  } else {
    "serif"
  }
  if (is.null(tab) || !nrow(tab) || !"HR" %in% names(tab)) {
    if (exists("pipeline_pdf_device", mode = "function")) pipeline_pdf_device(outfile, 10, 4)
    else grDevices::pdf(outfile, width = 10, height = 4, family = .ff)
    on.exit(dev.off(), add = TRUE)
    plot.new(); title(main = paste0(title, "\n(no data)"))
    return(invisible(NULL))
  }
  d <- as.data.frame(tab)
  if (!"horizon" %in% names(d)) d$horizon <- 28L
  d$HR <- suppressWarnings(as.numeric(d$HR))
  d$lo <- suppressWarnings(as.numeric(d$HR_low %||% NA_real_))
  d$hi <- suppressWarnings(as.numeric(d$HR_high %||% NA_real_))
  d$p  <- suppressWarnings(as.numeric(d$p %||% NA_real_))
  ok <- is.finite(d$HR) & is.finite(d$lo) & is.finite(d$hi)
  d <- d[ok, , drop = FALSE]
  keep <- grepl(term_pat, d$term, ignore.case = TRUE)
  if (any(keep)) d <- d[keep, , drop = FALSE]
  if (!nrow(d)) {
    if (exists("pipeline_pdf_device", mode = "function")) pipeline_pdf_device(outfile, 10, 4)
    else grDevices::pdf(outfile, width = 10, height = 4, family = .ff)
    on.exit(dev.off(), add = TRUE)
    plot.new(); title(main = paste0(title, "\n(no finite exposure terms)"))
    return(invisible(NULL))
  }

  d$level <- sub(".*?((Q[1-4])|(T[0-9]+)|(Decreasing|Stable|Increasing)).*", "\\1", d$term, ignore.case = TRUE)
  if (any(grepl("^Q", d$level))) {
    levels_order <- c("Q1", "Q2", "Q3", "Q4"); ref_lv <- "Q1"
  } else if (any(grepl("^T", d$level, ignore.case = TRUE))) {
    nums <- suppressWarnings(as.integer(sub("^[Tt]", "", d$level)))
    nums <- nums[is.finite(nums)]
    kmax <- if (length(nums)) max(nums) else 2L
    levels_order <- paste0("T", seq_len(max(2L, kmax))); ref_lv <- "T1"
  } else {
    levels_order <- c("Decreasing", "Stable", "Increasing"); ref_lv <- "Decreasing"
  }
  horizons <- as.integer(horizons)
  hz_lab <- function(h) {
    if (identical(as.integer(h), max(as.integer(horizons)))) {
      if (h >= 365L) "Overall follow-up duration" else paste0(h, "-day")
    } else {
      paste0(h, "-day")
    }
  }

  if (isTRUE(dual_section) && "method" %in% names(d) && "model_id" %in% names(d)) {
    sections <- list(
      list(title = "Fine-Gray competing-risk regression", ids = 1:3),
      list(title = "Cause-specific Cox regression", ids = 4:6)
    )
  } else if (isTRUE(dual_section) && "method" %in% names(d)) {
    sections <- list(
      list(title = "Fine-Gray competing-risk regression", method = "competing",
           models = c("Model 1", "Model 2", "Model 3")),
      list(title = "Cause-specific Cox regression", method = "standard",
           models = c("Model 4", "Model 5", "Model 6"))
    )
  } else {
    if ("model_id" %in% names(d)) {
      d <- d[d$model_id %in% 1:3 | d$model %in% c("Model 1", "Model 2", "Model 3"), , drop = FALSE]
    }
    sections <- list(list(
      title = "Fine-Gray competing-risk regression",
      ids = 1:3, models = c("Model 1", "Model 2", "Model 3")
    ))
  }

  row_df <- do.call(rbind, lapply(sections, function(sec) {
    rows <- list()
    if (!is.null(sec$title)) {
      rows[[length(rows) + 1L]] <- data.frame(
        section = sec$title, model = NA_character_, level = NA_character_,
        is_section = TRUE, is_header = FALSE, zebra = FALSE, stringsAsFactors = FALSE
      )
    }
    mods <- if (!is.null(sec$ids) && "model_id" %in% names(d)) {
      paste("Model", sec$ids)
    } else {
      sec$models %||% c("Model 1", "Model 2", "Model 3")
    }
    for (m in mods) {
      rows[[length(rows) + 1L]] <- data.frame(
        section = sec$title %||% "", model = m, level = NA_character_,
        is_section = FALSE, is_header = TRUE, zebra = FALSE, stringsAsFactors = FALSE
      )
      for (j in seq_along(levels_order)) {
        rows[[length(rows) + 1L]] <- data.frame(
          section = sec$title %||% "", model = m, level = levels_order[[j]],
          is_section = FALSE, is_header = FALSE,
          zebra = (j %% 2L == 0L), stringsAsFactors = FALSE
        )
      }
    }
    do.call(rbind, rows)
  }))

  n_row <- nrow(row_df)
  y_at <- rev(seq_len(n_row))
  n_h <- length(horizons)
  # Lai 横版：宽而扁；行高紧凑
  page_w <- 17.2
  page_h <- max(4.8, min(12.5, 0.28 * n_row + 2.4))
  if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(outfile, width = page_w, height = page_h)
  } else {
    grDevices::pdf(outfile, width = page_w, height = page_h, family = .ff)
  }
  .dev_id <- grDevices::dev.cur()
  par(family = .ff)

  widths <- c(1.55, rep(c(2.15, 1.55, 0.72), n_h))
  layout(matrix(seq_len(1L + 3L * n_h), nrow = 1L), widths = widths)
  op <- par(mar = c(3.6, 0.12, 3.0, 0.12), oma = c(2.6, 0.2, 0.35, 0.2))
  on.exit(.competing_close_opened_device(.dev_id, op), add = TRUE)

  col_sec <- "#D0D0D0"
  col_hdr <- "#E6E6E6"
  col_zebra <- "#F2F2F2"

  .shade_row <- function(i, xmin, xmax) {
    if (isTRUE(row_df$is_section[i])) {
      rect(xmin, y_at[i] - 0.5, xmax, y_at[i] + 0.5, col = col_sec, border = NA)
    } else if (isTRUE(row_df$is_header[i])) {
      rect(xmin, y_at[i] - 0.5, xmax, y_at[i] + 0.5, col = col_hdr, border = NA)
    } else if (isTRUE(row_df$zebra[i])) {
      rect(xmin, y_at[i] - 0.5, xmax, y_at[i] + 0.5, col = col_zebra, border = NA)
    }
  }

  # 左标签
  plot(1, type = "n", xlim = c(0, 1), ylim = c(0.5, n_row + 0.5), axes = FALSE, xlab = "", ylab = "")
  for (i in seq_len(n_row)) {
    .shade_row(i, 0, 1)
    if (isTRUE(row_df$is_section[i])) {
      text(0.02, y_at[i], row_df$section[i], adj = 0, font = 2, cex = 0.92)
    } else if (isTRUE(row_df$is_header[i])) {
      text(0.06, y_at[i], row_df$model[i], adj = 0, font = 2, cex = 0.95)
    } else {
      text(0.18, y_at[i], row_df$level[i], adj = 0, cex = 0.88)
    }
  }
  mtext("Model", side = 3, line = 0.55, font = 2, cex = 1.05, adj = 0)

  .lookup <- function(m, h, lv, section_title = NULL) {
    mid <- suppressWarnings(as.integer(sub("Model\\s*", "", m)))
    hit <- rep(TRUE, nrow(d))
    if ("model_id" %in% names(d) && is.finite(mid)) hit <- hit & d$model_id == mid
    else hit <- hit & grepl(paste0("^", gsub("([()])", "\\\\\\1", m), "$"), d$model)
    hit <- hit & d$horizon == h & grepl(paste0("^", lv, "$"), d$level, ignore.case = TRUE)
    if (!is.null(section_title) && grepl("Competing", section_title) && "method" %in% names(d))
      hit <- hit & d$method == "competing"
    if (!is.null(section_title) &&
        grepl("proportional|Standard|Cause-specific|cause-specific", section_title, ignore.case = TRUE) &&
        "method" %in% names(d))
      hit <- hit & d$method == "standard"
    if (!any(hit)) return(NULL)
    d[which(hit)[1L], , drop = FALSE]
  }

  for (hi in seq_along(horizons)) {
    h <- horizons[hi]
    sub_h <- d[d$horizon == h, , drop = FALSE]
    # Lai：线性 HR 轴（非 log）
    xmax <- suppressWarnings(max(c(2, sub_h$hi), na.rm = TRUE))
    if (!is.finite(xmax) || xmax < 1.5) xmax <- 2
    xmax <- ceiling(xmax * 1.05 * 2) / 2
    xlim <- c(0, xmax)

    plot(1, type = "n", xlim = xlim, ylim = c(0.5, n_row + 0.5), axes = FALSE, xlab = "", ylab = "")
    for (i in seq_len(n_row)) .shade_row(i, xlim[1], xlim[2])
    abline(v = 1, lty = 2, col = "grey45", lwd = 1)
    axis(1, cex.axis = 0.78)
    for (i in seq_len(n_row)) {
      if (isTRUE(row_df$is_section[i]) || isTRUE(row_df$is_header[i])) next
      lv <- row_df$level[i]
      if (identical(lv, ref_lv)) next
      rr <- .lookup(row_df$model[i], h, lv, row_df$section[i])
      if (is.null(rr) || !is.finite(rr$HR[1])) next
      arrows(rr$lo[1], y_at[i], rr$hi[1], y_at[i], code = 3, angle = 90, length = 0.03, lwd = 1.2)
      points(rr$HR[1], y_at[i], pch = 15, cex = 0.95)
    }
    mtext(hz_lab(h), side = 3, line = 1.45, font = 2, cex = 0.95)
    mtext("HR", side = 3, line = 0.25, cex = 0.78)

    plot(1, type = "n", xlim = c(0, 1), ylim = c(0.5, n_row + 0.5), axes = FALSE, xlab = "", ylab = "")
    for (i in seq_len(n_row)) .shade_row(i, 0, 1)
    mtext("HR (95% CI)", side = 3, line = 0.55, font = 2, cex = 0.82)
    for (i in seq_len(n_row)) {
      if (isTRUE(row_df$is_section[i]) || isTRUE(row_df$is_header[i])) next
      # Lai：参照行完全留空（不写 Reference）
      if (identical(row_df$level[i], ref_lv)) next
      rr <- .lookup(row_df$model[i], h, row_df$level[i], row_df$section[i])
      if (is.null(rr) || !is.finite(rr$HR[1])) next
      hr_txt <- if (exists(".competing_supp_fmt_hr_ci", mode = "function")) {
        .competing_supp_fmt_hr_ci(rr$HR[1], rr$lo[1], rr$hi[1])
      } else {
        sprintf("%.2f(%.2f-%.2f)", rr$HR[1], rr$lo[1], rr$hi[1])
      }
      text(0.5, y_at[i], hr_txt, cex = 0.78)
    }

    plot(1, type = "n", xlim = c(0, 1), ylim = c(0.5, n_row + 0.5), axes = FALSE, xlab = "", ylab = "")
    for (i in seq_len(n_row)) .shade_row(i, 0, 1)
    mtext("P", side = 3, line = 0.55, font = 2, cex = 0.82)
    for (i in seq_len(n_row)) {
      if (isTRUE(row_df$is_section[i]) || isTRUE(row_df$is_header[i])) next
      if (identical(row_df$level[i], ref_lv)) next
      rr <- .lookup(row_df$model[i], h, row_df$level[i], row_df$section[i])
      if (is.null(rr) || !is.finite(rr$p[1])) next
      p_txt <- if (exists(".competing_supp_fmt_p", mode = "function")) {
        .competing_supp_fmt_p(rr$p[1])
      } else if (exists("pub_format_p", mode = "function")) {
        pub_format_p(rr$p[1], digits = 3L)
      } else if (is.finite(rr$p[1]) && rr$p[1] < 0.001) {
        "<0.001"
      } else {
        sprintf("%.3f", rr$p[1])
      }
      text(0.5, y_at[i], p_txt, cex = 0.78)
    }
  }

  # 图题放脚注区（Lai 图面本身无大标题；文件名/图注承担题名）
  if (!is.null(footnote) && nzchar(footnote)) {
    fn <- as.character(footnote)[1L]
    if (nchar(fn) > 160L) {
      cut <- max(60L, min(160L, max(gregexpr(", ", substr(fn, 1, 160))[[1L]])))
      mtext(substr(fn, 1, cut), side = 1, outer = TRUE, line = 0.7, cex = 0.62, adj = 0)
      mtext(substr(fn, cut + 1L, nchar(fn)), side = 1, outer = TRUE, line = 1.55, cex = 0.62, adj = 0)
    } else {
      mtext(fn, side = 1, outer = TRUE, line = 1.1, cex = 0.62, adj = 0)
    }
  }
  invisible(NULL)
}

#' 关图设备：先恢复 par，再关指定 device。
#' 本环境 on.exit(add=TRUE) 按登记顺序执行；若先 dev.off 再 par()，
#' par() 会在无设备时打开默认 pdf（Rplots.pdf），后续图的 text() 会失败。
.competing_close_opened_device <- function(dev_id, op = NULL) {
  if (!is.null(op)) try(graphics::par(op), silent = TRUE)
  ids <- as.integer(grDevices::dev.list())
  if (is.finite(dev_id) && as.integer(dev_id) %in% ids) {
    try(grDevices::dev.off(as.integer(dev_id)), silent = TRUE)
  }
  invisible(NULL)
}

.competing_pdf_open <- function(outfile, width, height) {
  .ff <- if (exists("resolve_plot_font_family", mode = "function")) {
    resolve_plot_font_family()
  } else {
    "serif"
  }
  if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(outfile, width = width, height = height)
  } else {
    grDevices::pdf(outfile, width = width, height = height, family = .ff)
  }
  par(family = .ff)
  invisible(.ff)
}

#' Figure 3: 2×3 natural cubic spline（主事件 7/14/28 + 死亡 7/14/28），可带 Model3 协变量
#' 双库统一版式：面板标题 A) CRRT — 7-day；xlab=index_lab；ylab=HR；红色 CI 带
.competing_pub_rcs_grid <- function(data, index_var, time_var, event_col,
                                    primary, death, horizons = c(7, 14, 28),
                                    covs = character(0), title, outfile,
                                    primary_lab = "Diabetes",
                                    death_lab = "Mortality",
                                    index_lab = NULL) {
  dir.create(dirname(outfile), recursive = TRUE, showWarnings = FALSE)
  .competing_pdf_open(outfile, width = 11.0, height = 7.2)
  .dev_id <- grDevices::dev.cur()
  op <- par(
    mfrow = c(2, 3),
    mar = c(4.0, 3.6, 2.4, 0.6),
    oma = c(0.15, 0.15, 0.15, 0.15),
    mgp = c(2.0, 0.6, 0),
    tcl = -0.3,
    bty = "l"
  )
  on.exit(.competing_close_opened_device(.dev_id, op), add = TRUE)
  primary_lab <- as.character(primary_lab %||% "Diabetes")[1L]
  if (!nzchar(primary_lab)) primary_lab <- "Diabetes"
  death_lab <- as.character(death_lab %||% "Mortality")[1L]
  if (!nzchar(death_lab)) death_lab <- "Mortality"
  if (is.null(index_lab) || !nzchar(as.character(index_lab)[1L])) {
    iv <- as.character(index_var)[1L]
    index_lab <- if (grepl("(?i)^baseline[_ ]?gar$", iv)) {
      "GAR"
    } else if (exists("pipeline_display_label", mode = "function")) {
      pipeline_display_label(iv)
    } else {
      gsub("_", " ", iv)
    }
  }
  idx_lab <- as.character(index_lab)[1L]
  panels <- list(
    list(cause = primary, lab = primary_lab, letters = c("A", "B", "C")),
    list(cause = death, lab = death_lab, letters = c("D", "E", "F"))
  )
  # 与 MIMIC 交付 RCS 同色：深红曲线 + 浅红 CI
  col_line <- "#B03A2E"
  col_band <- grDevices::adjustcolor(col_line, 0.22)
  for (pn in panels) {
    for (i in seq_along(horizons)) {
      h <- horizons[i]
      d <- data
      t0 <- suppressWarnings(as.numeric(d[[time_var]]))
      e0 <- suppressWarnings(as.integer(d[[event_col]]))
      d[[time_var]] <- pmin(t0, h)
      e1 <- e0; e1[is.na(t0) | t0 > h] <- 0L
      d[[event_col]] <- e1
      d$evt <- as.integer(d[[event_col]] == pn$cause)
      use_covs <- intersect(covs, names(d))
      keep <- c(index_var, time_var, "evt", use_covs)
      dd <- d[stats::complete.cases(d[keep]), , drop = FALSE]
      lab <- sprintf("%s) %s — %d-day", pn$letters[i], pn$lab, as.integer(h))
      if (nrow(dd) < 40L || !requireNamespace("survival", quietly = TRUE)) {
        plot.new(); title(main = lab, cex.main = 1.05); next
      }
      rhs <- paste(c(paste0("splines::ns(", index_var, ", df=3)"), use_covs), collapse = " + ")
      fit <- tryCatch(
        survival::coxph(as.formula(paste0("Surv(", time_var, ", evt) ~ ", rhs)), data = dd),
        error = function(e) NULL
      )
      if (is.null(fit)) { plot.new(); title(main = lab, cex.main = 1.05); next }
      xx <- seq(stats::quantile(dd[[index_var]], 0.05, na.rm = TRUE),
                stats::quantile(dd[[index_var]], 0.95, na.rm = TRUE), length.out = 80)
      nd <- as.data.frame(matrix(NA, nrow = length(xx), ncol = length(use_covs) + 1L))
      names(nd) <- c(index_var, use_covs)
      nd[[index_var]] <- xx
      for (cv in use_covs) {
        if (is.numeric(dd[[cv]])) nd[[cv]] <- median(dd[[cv]], na.rm = TRUE)
        else nd[[cv]] <- names(sort(table(dd[[cv]]), decreasing = TRUE))[1]
      }
      pr <- tryCatch(predict(fit, newdata = nd, type = "lp", se.fit = TRUE), error = function(e) NULL)
      if (is.null(pr)) { plot.new(); title(main = lab, cex.main = 1.05); next }
      ref_x <- stats::median(dd[[index_var]], na.rm = TRUE)
      ref <- which.min(abs(xx - ref_x))
      hr <- exp(pr$fit - pr$fit[ref])
      lo <- exp((pr$fit - 1.96 * pr$se.fit) - pr$fit[ref])
      hi <- exp((pr$fit + 1.96 * pr$se.fit) - pr$fit[ref])
      yr <- range(c(lo, hi, 1), na.rm = TRUE)
      if (!all(is.finite(yr)) || diff(yr) == 0) yr <- c(0.5, 2)
      plot(xx, hr, type = "n", xlab = idx_lab, ylab = "HR",
           main = lab, ylim = yr, cex.main = 1.05, cex.lab = 1.0, cex.axis = 0.9,
           las = 1)
      polygon(c(xx, rev(xx)), c(lo, rev(hi)), col = col_band, border = NA)
      lines(xx, hr, lwd = 2.2, col = col_line)
      abline(h = 1, lty = 2, col = "grey50")
      # P-overall（样条联合）+ P-nonlinear（样条 vs 线性）
      p_lab <- tryCatch({
        fit_lin <- survival::coxph(
          stats::as.formula(paste0(
            "Surv(", time_var, ", evt) ~ ",
            paste(c(index_var, use_covs), collapse = " + ")
          )),
          data = dd
        )
        a_ov <- stats::anova(fit)
        p_ov <- if ("P" %in% names(a_ov)) {
          as.numeric(a_ov$P[grep(index_var, rownames(a_ov), fixed = TRUE)][1L])
        } else {
          NA_real_
        }
        if (!is.finite(p_ov)) {
          # 回退：样条项联合 Wald
          cn <- names(stats::coef(fit))
          hit <- grepl(paste0("^ns\\(", index_var), cn) | grepl(paste0("ns\\(", index_var), cn)
          if (!any(hit)) hit <- grepl(index_var, cn, fixed = TRUE)
          if (any(hit)) {
            cf <- stats::coef(fit)[hit]
            V <- as.matrix(stats::vcov(fit))[hit, hit, drop = FALSE]
            w <- as.numeric(t(cf) %*% solve(V) %*% cf)
            p_ov <- stats::pchisq(w, df = length(cf), lower.tail = FALSE)
          }
        }
        a_nl <- stats::anova(fit_lin, fit, test = "Chisq")
        p_nl <- as.numeric(a_nl$`Pr(>|Chi|)`[2L])
        fmtp <- function(p) {
          if (!is.finite(p)) return("NA")
          if (exists("pub_format_p", mode = "function")) {
            return(pub_format_p(p, digits = 3L))
          }
          if (p < 0.001) return("<0.001")
          sprintf("%.3f", p)
        }
        c(
          sprintf("P-overall = %s", fmtp(p_ov)),
          sprintf("P-nonlinear = %s", fmtp(p_nl))
        )
      }, error = function(e) NULL)
      if (!is.null(p_lab) && length(p_lab) && all(nzchar(p_lab))) {
        usr <- par("usr")
        x_lab <- usr[1] + 0.02 * diff(usr[1:2])
        y_top <- usr[4] - 0.06 * diff(usr[3:4])
        dy <- 0.075 * diff(usr[3:4])
        text(x_lab, y_top, p_lab[[1L]], adj = c(0, 1), cex = 0.72)
        if (length(p_lab) >= 2L) {
          text(x_lab, y_top - dy, p_lab[[2L]], adj = c(0, 1), cex = 0.72)
        }
      }
    }
  }
  invisible(NULL)
}

#' Figure 6: 轨迹日均曲线（纵轴只跟各组日均，不被个体极端值撑开）
.competing_pub_trajectory_curves <- function(long, traj_map, id_col = "id",
                                             day_col = "day", value_col = "value",
                                             traj_col = "GAR_trajectory",
                                             index_lab = "GAR", title, outfile,
                                             group_levels = c("Decreasing", "Stable", "Increasing"),
                                             xlab = "Day",
                                             show_title = FALSE) {
  dir.create(dirname(outfile), recursive = TRUE, showWarnings = FALSE)
  .competing_pdf_open(outfile, width = 7.5, height = 5.5)
  on.exit({ if (grDevices::dev.cur() > 1) try(grDevices::dev.off(), silent = TRUE) }, add = TRUE)
  long <- as.data.frame(long)
  traj_map <- as.data.frame(traj_map)
  need_l <- c(id_col, day_col, value_col)
  need_t <- c(id_col, traj_col)
  if (!all(need_l %in% names(long)) || !all(need_t %in% names(traj_map))) {
    plot.new(); title(main = paste0(title, "\n(missing columns)")); return(invisible(NULL))
  }
  m <- unique(traj_map[, need_t, drop = FALSE])
  long2 <- merge(long[, need_l, drop = FALSE], m, by = id_col, all.x = TRUE)
  long2 <- long2[!is.na(long2[[traj_col]]) & is.finite(long2[[day_col]]) &
                   is.finite(long2[[value_col]]), , drop = FALSE]
  if (!nrow(long2)) {
    plot.new(); title(main = paste0(title, "\n(no trajectory data)")); return(invisible(NULL))
  }
  # 去掉极端值对日均的拉动（展示层；不改轨迹分型）
  q <- stats::quantile(long2[[value_col]], c(0.01, 0.99), na.rm = TRUE)
  if (all(is.finite(q)) && q[2] > q[1]) {
    long2[[value_col]] <- pmin(pmax(long2[[value_col]], q[1]), q[2])
  }
  present <- unique(as.character(long2[[traj_col]]))
  groups <- group_levels[group_levels %in% present]
  if (!length(groups)) groups <- sort(present)
  long2[[traj_col]] <- factor(as.character(long2[[traj_col]]), levels = groups)
  cols <- .competing_cif_group_colors(groups)
  agg_list <- lapply(groups, function(g) {
    sub <- long2[long2[[traj_col]] == g, , drop = FALSE]
    if (!nrow(sub)) return(NULL)
    stats::aggregate(sub[[value_col]], by = list(day = sub[[day_col]]), FUN = mean, na.rm = TRUE)
  })
  names(agg_list) <- groups
  curve_vals <- unlist(lapply(agg_list, function(a) if (is.null(a)) NULL else a$x), use.names = FALSE)
  yr <- range(curve_vals, na.rm = TRUE)
  if (!all(is.finite(yr)) || diff(yr) == 0) yr <- range(long2[[value_col]], na.rm = TRUE)
  if (!all(is.finite(yr)) || diff(yr) == 0) yr <- c(0, 1)
  pad <- max(diff(yr) * 0.08, 1)
  yr <- c(yr[1] - pad, yr[2] + pad)
  xr <- range(long2[[day_col]], na.rm = TRUE)
  if (!all(is.finite(xr))) xr <- c(1, 28)
  top_mar <- if (isTRUE(show_title) && nzchar(as.character(title %||% "")[1L])) 3.0 else 1.2
  op <- par(mar = c(4.2, 4.0, top_mar, 1.2), family = if (exists("resolve_plot_font_family", mode = "function")) resolve_plot_font_family() else "serif", bty = "l")
  on.exit(par(op), add = TRUE)
  plot(1, type = "n", xlim = xr, ylim = yr,
       xlab = xlab, ylab = index_lab,
       main = if (isTRUE(show_title)) title else "",
       cex.main = 1.1, cex.lab = 1.05, las = 1)
  for (i in seq_along(groups)) {
    agg <- agg_list[[i]]
    if (is.null(agg) || !nrow(agg)) next
    lines(agg$day, agg$x, col = cols[i], lwd = 2.4)
  }
  legend("topright", legend = groups, col = cols, lty = 1, lwd = 2.4, bty = "n", cex = 0.95)
  invisible(NULL)
}

#' CIF + 底部 At Risk / Events 联合表（紧凑风险表 + 自适应 y 轴）
.competing_pub_cif_with_risk_table <- function(data, time_var, event_col, strata, cause,
                                               horizon, title, outfile,
                                               times = NULL,
                                               show_title = FALSE,
                                               xlab = "Days since ICU admission") {
  dir.create(dirname(outfile), recursive = TRUE, showWarnings = FALSE)
  title <- gsub("_", " ", title, fixed = TRUE)
  title <- .competing_pub_strip_fig_db_title(title)
  if (!isTRUE(show_title)) title <- ""
  xlab <- as.character(xlab %||% "Days since ICU admission")[1L]
  d <- data[!is.na(data[[strata]]) & !is.na(data[[time_var]]) & !is.na(data[[event_col]]), , drop = FALSE]
  if (!nrow(d) || !is.finite(horizon) || horizon <= 0) {
    .competing_pdf_open(outfile, width = 8, height = 6); plot.new(); title(main = paste0(title, "\n(no data)")); dev.off()
    return(invisible(NULL))
  }
  raw_lv <- gsub("_", " ", as.character(d[[strata]]), fixed = TRUE)
  lev <- .competing_cif_strata_levels(raw_lv)
  d[[strata]] <- factor(raw_lv, levels = lev)
  groups <- levels(d[[strata]])
  if (!length(groups)) {
    .competing_pdf_open(outfile, width = 8, height = 6); plot.new(); title(main = paste0(title, "\n(no strata)")); dev.off()
    return(invisible(NULL))
  }
  cols <- .competing_cif_group_colors(groups)
  names(cols) <- groups

  if (is.null(times) || !length(times)) {
    times <- seq(0, horizon, by = max(1, floor(horizon / 6)))
  }
  times <- sort(unique(c(0, times[is.finite(times) & times <= horizon], horizon)))
  times <- times[is.finite(times)]
  if (!length(times)) times <- c(0, horizon)

  at_risk <- matrix(NA_integer_, nrow = length(groups), ncol = length(times),
                    dimnames = list(groups, as.character(times)))
  events <- at_risk
  for (gi in seq_along(groups)) {
    g <- groups[gi]
    sub <- d[d[[strata]] == g, , drop = FALSE]
    for (j in seq_along(times)) {
      t <- times[j]
      at_risk[gi, j] <- sum(sub[[time_var]] >= t, na.rm = TRUE)
      events[gi, j] <- sum(sub[[event_col]] == cause & sub[[time_var]] <= t, na.rm = TRUE)
    }
  }

  # 先算 CIF 以便自适应 y 轴
  curve_list <- list()
  y_max <- 0.05
  if (requireNamespace("cmprsk", quietly = TRUE)) {
    tryCatch({
      ci <- cmprsk::cuminc(ftime = d[[time_var]], fstatus = d[[event_col]], group = d[[strata]])
      nm <- names(ci)
      cause_nm <- nm[grepl(paste0(" ", cause, "$"), nm)]
      if (!length(cause_nm)) cause_nm <- nm[!nm %in% "Tests"]
      for (k in seq_along(cause_nm)) {
        est <- ci[[cause_nm[k]]]$est
        gnm <- sub(paste0(" ", cause, "$"), "", cause_nm[k])
        gnm <- gsub("_", " ", gnm, fixed = TRUE)
        col_k <- if (gnm %in% names(cols)) cols[[gnm]] else cols[((k - 1) %% length(cols)) + 1]
        curve_list[[k]] <- list(time = ci[[cause_nm[k]]]$time, est = est,
                                col = col_k, group = gnm)
        if (length(est)) y_max <- max(y_max, max(est, na.rm = TRUE), na.rm = TRUE)
      }
    }, error = function(e) NULL)
  }
  if (!length(curve_list) && requireNamespace("survival", quietly = TRUE)) {
    d$evt <- as.integer(d[[event_col]] == cause)
    fit <- survival::survfit(as.formula(paste0("Surv(", time_var, ", evt) ~ ", strata)), data = d)
    # survfit multi-strata: extract max 1-surv
    y_max <- max(y_max, 1 - min(fit$surv, na.rm = TRUE), na.rm = TRUE)
  }
  if (!is.finite(y_max) || y_max <= 0) y_max <- 0.5
  # 向上取整到较美观刻度，至少留 10% 余量，不超过 1
  y_top <- min(1, ceiling(y_max * 1.12 * 20) / 20)
  if (y_top < y_max * 1.05) y_top <- min(1, y_max * 1.15)
  if (y_top < 0.1) y_top <- 0.1

  .competing_pdf_open(outfile, width = 8.8, height = 7.2)
  on.exit(dev.off(), add = TRUE)
  # 风险表更矮更紧凑；底边距留给完整 x 轴题，避免与刻度数字叠字
  layout(matrix(c(1, 2, 3, 4), nrow = 2, byrow = TRUE),
         widths = c(1.1, 4.8), heights = c(4.15, 1.25))
  pad_r <- max(horizon * 0.04, 1.0)
  xlim_plot <- c(0, horizon + pad_r)
  n_g <- length(groups)
  # 两块紧挨：At Risk 上半、Events 下半，行距压缩
  y_at_title <- 0.98
  y_ev_title <- 0.48
  ys_at <- if (n_g == 1L) 0.80 else seq(0.88, 0.58, length.out = n_g)
  ys_ev <- if (n_g == 1L) 0.28 else seq(0.38, 0.10, length.out = n_g)

  top_mar <- if (nzchar(title)) 2.4 else 0.8
  par(mar = c(3.6, 0.15, top_mar, 0.05))
  plot.new()
  text(0.65, 0.5, "Cumulative incidence", srt = 90, cex = 1.0)

  par(mar = c(3.6, 0.55, top_mar, 1.0))
  plot(1, type = "n", xlim = xlim_plot, ylim = c(0, y_top),
       xlab = "", ylab = "", main = title, xaxs = "i", yaxs = "i", axes = FALSE)
  axis(2)
  axis(1, at = times)
  mtext(xlab, side = 1, line = 2.35, cex = 0.85)
  box()
  if (length(curve_list)) {
    for (k in seq_along(curve_list)) {
      lines(curve_list[[k]]$time, curve_list[[k]]$est, col = curve_list[[k]]$col, lwd = 2)
    }
  } else if (requireNamespace("survival", quietly = TRUE)) {
    d$evt <- as.integer(d[[event_col]] == cause)
    fit <- survival::survfit(as.formula(paste0("Surv(", time_var, ", evt) ~ ", strata)), data = d)
    lines(fit, fun = "event", col = cols, lwd = 2, conf.int = FALSE)
  }
  legend("topleft", legend = groups, col = cols, lty = 1, lwd = 2, bty = "n", cex = 0.75)

  par(mar = c(0.15, 0.15, 0.02, 0.05))
  plot(1, type = "n", xlim = c(0, 1), ylim = c(0, 1), axes = FALSE, xlab = "", ylab = "")
  text(0.98, y_at_title, "At Risk", adj = 1, font = 2, cex = 0.68)
  text(0.98, y_ev_title, "Events", adj = 1, font = 2, cex = 0.68)
  for (gi in seq_along(groups)) {
    text(0.98, ys_at[gi], groups[gi], adj = 1, cex = 0.62)
    text(0.98, ys_ev[gi], groups[gi], adj = 1, cex = 0.62)
  }

  par(mar = c(0.15, 0.55, 0.02, 1.0))
  plot(1, type = "n", xlim = xlim_plot, ylim = c(0, 1),
       axes = FALSE, xlab = "", ylab = "", xaxs = "i", yaxs = "i")
  for (gi in seq_along(groups)) {
    x_num <- ifelse(times <= 0, 0.35, times)
    text(x_num, ys_at[gi], as.character(at_risk[gi, ]), cex = 0.60)
    text(x_num, ys_ev[gi], as.character(events[gi, ]), cex = 0.60)
  }
  invisible(list(at_risk = at_risk, events = events, times = times, y_top = y_top))
}

#' 竞争风险 Figure 1–9 image_information：覆盖模板桩，数字只取交付表/图文本
competing_write_pub_image_information <- function(sum_root,
                                                  exposure = "GAR",
                                                  primary = "CRRT",
                                                  competing_ev = "death",
                                                  n_analytic = NA_integer_,
                                                  database = "MIMIC") {
  sum_root <- as.character(sum_root %||% "")[1L]
  fig_root <- file.path(sum_root, "Figures")
  ii <- file.path(fig_root, "image_information")
  pdf_dir <- file.path(fig_root, "pdf")
  if (!dir.exists(pdf_dir)) pdf_dir <- fig_root
  dir.create(ii, recursive = TRUE, showWarnings = FALSE)
  n_txt <- if (is.finite(n_analytic)) {
    if (exists("pub_format_int", mode = "function")) {
      pub_format_int(as.integer(n_analytic))
    } else {
      format(as.integer(n_analytic), big.mark = ",", scientific = FALSE, trim = TRUE)
    }
  } else {
    "见 Table 1 / Figure 1"
  }
  ctx_lines <- function(grp) {
    c(
      "## 分析上下文",
      paste0("- 暴露: ", exposure),
      paste0("- 结局: ", primary, "（", competing_ev, " 为竞争事件；死亡终点则 ", primary, " 为竞争事件）"),
      paste0("- 样本量: 分析集 N=", n_txt),
      paste0("- Grouping: ", grp),
      paste0("- 数据库: ", database),
      "- 拼图: 否（单库）"
    )
  }
  pdf_txt <- function(stem) {
    hits <- list.files(pdf_dir, pattern = paste0("^", gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", stem), ".*\\.pdf$"), full.names = TRUE)
    if (!length(hits)) {
      hits <- list.files(pdf_dir, pattern = "\\.pdf$", full.names = TRUE)
      hits <- hits[grepl(stem, basename(hits), fixed = TRUE)]
    }
    if (!length(hits) || !nzchar(Sys.which("pdftotext"))) return("")
    tf <- tempfile(fileext = ".txt")
    on.exit(unlink(tf), add = TRUE)
    ok <- tryCatch({
      # 本机 R 的 system2 会走 shell；路径含空格必须 shQuote
      cmd <- paste("pdftotext -layout", shQuote(hits[[1L]]), shQuote(tf))
      status <- system(cmd, ignore.stdout = TRUE, ignore.stderr = TRUE)
      identical(as.integer(status), 0L) && file.exists(tf)
    }, error = function(e) FALSE)
    if (!isTRUE(ok)) return("")
    paste(readLines(tf, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  }
  write_md <- function(stem, body) {
    writeLines(c(paste0("# ", stem), "", body), file.path(ii, paste0(stem, ".md")), useBytes = TRUE)
  }
  # Fig1：逐步 n 与排除人数必须写实，禁止只 dump pdftotext
  .fmt_n <- function(x) {
    x <- suppressWarnings(as.integer(x)[1L])
    if (!is.finite(x)) return("未收获")
    if (exists("pub_format_int", mode = "function")) pub_format_int(x) else {
      format(x, big.mark = ",", scientific = FALSE, trim = TRUE)
    }
  }
  fc_cands <- c(
    Sys.glob(file.path(sum_root, "Data", "derived", "Table_Flowchart_Counts_*.csv")),
    Sys.glob(file.path(sum_root, "Tables", "Table_Flowchart_Counts_*.csv"))
  )
  fc_cands <- fc_cands[file.exists(fc_cands)]
  fig1_steps <- character(0)
  if (length(fc_cands)) {
    steps <- tryCatch(
      utils::read.csv(fc_cands[[1L]], stringsAsFactors = FALSE),
      error = function(e) NULL
    )
    if (is.data.frame(steps) && nrow(steps) && all(c("kind", "n") %in% names(steps))) {
      inc <- steps[steps$kind == "include", , drop = FALSE]
      excl <- steps[steps$kind == "exclude", , drop = FALSE]
      if (nrow(inc) >= 1L) {
        start_lab <- as.character(inc$label[[1L]])
        start_lab <- sub("CRRT competing-risk", "competing-risk", start_lab, fixed = TRUE)
        fig1_steps <- c(
          fig1_steps,
          paste0("- 起点 n = ", .fmt_n(inc$n[[1L]]), "（", start_lab, "）")
        )
      }
      prev_n <- if (nrow(inc) >= 1L) suppressWarnings(as.integer(inc$n[[1L]])) else NA_integer_
      if (nrow(excl)) {
        for (i in seq_len(nrow(excl))) {
          this_ex <- suppressWarnings(as.integer(excl$n[[i]]))
          remain <- if (is.finite(prev_n) && is.finite(this_ex)) prev_n - this_ex else NA_integer_
          fig1_steps <- c(
            fig1_steps,
            paste0(
              "- 排除：", as.character(excl$label[[i]]),
              "（本步排除 ", .fmt_n(this_ex), " 人；剩余 n = ", .fmt_n(remain), "）"
            )
          )
          if (is.finite(remain)) prev_n <- remain
        }
      }
      if (nrow(inc) >= 2L) {
        fig1_steps <- c(
          fig1_steps,
          paste0("- 纳入分析 n = ", .fmt_n(inc$n[[2L]]), "（", as.character(inc$label[[2L]]), "）")
        )
      }
      cq <- steps[steps$kind == "cross_quartile", , drop = FALSE]
      if (nrow(cq)) {
        fig1_steps <- c(
          fig1_steps,
          paste0(
            "- 横断面分叉：",
            paste(sprintf("%s n=%s", cq$label, vapply(cq$n, .fmt_n, character(1))), collapse = "；")
          )
        )
      }
      lt <- steps[steps$kind == "long_trajectory", , drop = FALSE]
      if (nrow(lt)) {
        fig1_steps <- c(
          fig1_steps,
          paste0(
            "- 纵向分叉：",
            paste(sprintf("%s n=%s", lt$label, vapply(lt$n, .fmt_n, character(1))), collapse = "；")
          )
        )
      }
    }
  }
  if (!length(fig1_steps)) {
    fig1_steps <- paste0("- 逐步人数未收获：缺 Table_Flowchart_Counts CSV；图面分析集 N=", n_txt)
  }
  t1 <- pdf_txt("Figure 1")
  t1_lines <- if (nzchar(t1)) {
    ln <- trimws(unlist(strsplit(t1, "\n", fixed = TRUE)))
    ln <- ln[nzchar(ln) & ln != "\f"]
    paste(ln, collapse = "；")
  } else {
    paste0("分析集 N=", n_txt)
  }
  write_md(
    "Figure 1. Flowchart of patient selection",
    c(
      "## 图面说明",
      "纳排流程图。主列纳入、右侧 Exclude 与底部分叉人数以图面与纳排 CSV 为准。",
      "### 逐步人数",
      fig1_steps,
      paste0("图面文字：", t1_lines),
      "",
      ctx_lines("纳排后四分位与轨迹分叉")
    )
  )
  specs <- list(
    list(stem = "Figure 2. Association of GAR quartile with CRRT", grp = "GAR 四分位；Fine-Gray Model 1–3；7/14/28 天",
         desc = "主事件 Fine-Gray 森林图（四分位）。图面含家族行 Fine-Gray competing-risk regression；HR 与 P 与 Table 5 同源。"),
    list(stem = "Figure 3. Natural cubic spline dose-response of GAR for CRRT and mortality", grp = "连续 GAR；natural cubic spline ns df=3",
         desc = "六面板自然立方样条剂量-反应（splines::ns，df = 3）：上排 CRRT 7/14/28 天，下排死亡 7/14/28 天。各面板标注 P-overall 与 P-nonlinear。"),
    list(stem = "Figure 4. CIF of mortality by GAR quartile", grp = "GAR 四分位；死亡 CIF",
         desc = "按四分位的死亡累积发生率曲线，底部为 At Risk 与 Events。点估计与 Table 2 同源。"),
    list(stem = "Figure 5. Association of GAR quartile with mortality", grp = "GAR 四分位；死亡终点 Fine-Gray 与病因别 Cox",
         desc = "死亡终点双家族森林图：Fine-Gray（CRRT 为竞争事件）与 cause-specific Cox。"),
    list(stem = "Figure 6. Trajectory of GAR", grp = "轨迹三类日均曲线",
         desc = "Decreasing / Stable / Increasing 三类 GAR 日均轨迹。类名按拟合均值轨迹命名，可与观测日均曲线有视觉差异。"),
    list(stem = "Figure 7. Association of GAR trajectory with CRRT", grp = "轨迹三类；Fine-Gray Model 1–3；参照 Decreasing",
         desc = "主事件 Fine-Gray 森林图（轨迹）。图面含家族行；HR 与 P 与 Table 6 同源。"),
    list(stem = "Figure 8. CIF of mortality by GAR trajectory", grp = "轨迹三类；死亡 CIF",
         desc = "按轨迹类别的死亡累积发生率曲线，底部为 At Risk 与 Events。点估计与 Table 4 同源。"),
    list(stem = "Figure 9. Association of GAR trajectory with mortality", grp = "轨迹三类；死亡终点 Fine-Gray 与病因别 Cox",
         desc = "死亡终点双家族森林图（轨迹）。未调整 CIF 与调整后 HR 方向可能因基线严重度混杂而不一致。")
  )
  for (sp in specs) {
    extra <- character(0)
    tx <- pdf_txt(sub("\\..*$", "", sp$stem))
    if (grepl("Figure 3", sp$stem) && nzchar(tx)) {
      ps <- unlist(regmatches(tx, gregexpr("P[- ]?(overall|nonlinear)\\s*=\\s*[^\\n]+", tx, perl = TRUE, ignore.case = TRUE)))
      if (length(ps)) extra <- c("### 图上标注", paste0("- ", trimws(ps)))
    }
    if (nzchar(tx)) {
      ln <- trimws(unlist(strsplit(tx, "\n", fixed = TRUE)))
      ln <- ln[nzchar(ln)]
      if (length(ln)) extra <- c(extra, "### 图面文字摘录", paste(ln, collapse = "；"))
    }
    write_md(sp$stem, c("## 图面说明", sp$desc, extra, "", ctx_lines(sp$grp)))
  }
  stale_fig3 <- list.files(ii, pattern = "^Figure 3\\..*RCS", full.names = TRUE)
  if (length(stale_fig3)) unlink(stale_fig3)
  invisible(ii)
}

#' Table 2/4：Group × 7/14/28-day CIF (%) + P（cmprsk::cuminc；禁 crude rate / 1−KM）
.competing_write_cif_mortality_xlsx <- function(path, data, time_var, event_col, strata, cause,
                                                horizons = c(7L, 14L, 28L), title = NULL,
                                                value_lab = "Cumulative incidence (%)") {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  if (is.null(title) || !nzchar(title)) title <- sub("\\.xlsx$", "", basename(path))
  title <- gsub("_", " ", title, fixed = TRUE)
  d <- data[!is.na(data[[strata]]) & !is.na(data[[time_var]]) & !is.na(data[[event_col]]), , drop = FALSE]
  d[[strata]] <- factor(gsub("_", " ", as.character(d[[strata]]), fixed = TRUE))
  groups <- levels(d[[strata]])
  horizons <- as.integer(horizons)
  hlab <- paste0(horizons, "-day")

  if (!requireNamespace("cmprsk", quietly = TRUE)) {
    stop("CIF_TABLE_NEED_CMPRSK: Table 2/4 须 cmprsk::cuminc，禁止 crude rate", call. = FALSE)
  }
  ci <- tryCatch(
    cmprsk::cuminc(ftime = d[[time_var]], fstatus = d[[event_col]], group = d[[strata]]),
    error = function(e) stop("CIF_CUMINC_FAIL: ", conditionMessage(e), call. = FALSE)
  )
  .cif_at <- function(group_lab, h) {
    # cuminc 名形如 "Q1 1" / "Decreasing 1"（group + cause）
    nm <- names(ci)
    cand <- nm[grepl(paste0("^", gsub("([\\W])", "\\\\\\1", group_lab), " ", cause, "$"), nm)]
    if (!length(cand)) {
      cand <- nm[grepl(paste0(gsub("([\\W])", "\\\\\\1", group_lab), ".*", cause), nm)]
    }
    if (!length(cand) || identical(cand[1], "Tests")) return(NA_real_)
    obj <- ci[[cand[1]]]
    if (is.null(obj) || !length(obj$time)) return(NA_real_)
    idx <- max(which(obj$time <= h), 0L)
    if (!idx) return(0)
    as.numeric(obj$est[idx]) * 100
  }
  mort <- matrix(NA_real_, nrow = length(groups), ncol = length(horizons),
                 dimnames = list(groups, hlab))
  pvals <- setNames(rep(NA_real_, length(horizons)), hlab)
  # 各时点：timepoints 取 CIF+var，做组间点态 Wald（禁把单一整体 Gray P 复制填三列）
  gray_overall <- NA_real_
  if (!is.null(ci$Tests) && NROW(ci$Tests) >= 1L) {
    rn <- rownames(ci$Tests)
    row_i <- if (!is.null(rn) && any(as.character(rn) == as.character(cause))) {
      which(as.character(rn) == as.character(cause))[1L]
    } else 1L
    gray_overall <- tryCatch(as.numeric(ci$Tests[row_i, "pv"]), error = function(e) NA_real_)
  }
  tp <- tryCatch(cmprsk::timepoints(ci, times = horizons), error = function(e) NULL)
  .pointwise_wald_p <- function(est_vec, var_vec) {
    ok <- is.finite(est_vec) & is.finite(var_vec) & var_vec > 0
    if (sum(ok) < 2L) return(NA_real_)
    p <- as.numeric(est_vec[ok])
    v <- as.numeric(var_vec[ok])
    w <- 1 / v
    pbar <- sum(w * p) / sum(w)
    chisq <- sum(w * (p - pbar)^2)
    df <- length(p) - 1L
    stats::pchisq(chisq, df = df, lower.tail = FALSE)
  }
  for (j in seq_along(horizons)) {
    h <- horizons[j]
    for (gi in seq_along(groups)) {
      mort[gi, j] <- round(.cif_at(groups[gi], h), 1)
    }
    pj <- NA_real_
    if (!is.null(tp) && !is.null(tp$est) && !is.null(tp$var)) {
      rnm <- rownames(tp$est)
      hit <- grepl(paste0(" ", cause, "$"), rnm)
      if (sum(hit) >= 2L) {
        col_j <- as.character(h)
        if (!col_j %in% colnames(tp$est) && NCOL(tp$est) >= j) {
          # timepoints 列名可能是 "7" 已匹配；否则按位置
          est_j <- tp$est[hit, j, drop = TRUE]
          var_j <- tp$var[hit, j, drop = TRUE]
        } else {
          est_j <- tp$est[hit, col_j, drop = TRUE]
          var_j <- tp$var[hit, col_j, drop = TRUE]
        }
        pj <- .pointwise_wald_p(est_j, var_j)
      }
    }
    if (!is.finite(pj)) pj <- gray_overall
    pvals[j] <- pj
  }

  # 双层表头：每时点 2 列（mortality, P）
  nc <- 1L + 2L * length(horizons)
  h1 <- c("Group", rep("", nc - 1L))
  h2 <- c("", rep("", nc - 1L))
  for (j in seq_along(horizons)) {
    c0 <- 2L + (j - 1L) * 2L
    h1[c0] <- hlab[j]
    h2[c0] <- value_lab
    h2[c0 + 1L] <- "P"
  }
  body <- matrix("", nrow = length(groups), ncol = nc)
  for (gi in seq_along(groups)) {
    body[gi, 1] <- groups[gi]
    for (j in seq_along(horizons)) {
      c0 <- 2L + (j - 1L) * 2L
      body[gi, c0] <- if (is.finite(mort[gi, j])) format(mort[gi, j], nsmall = 1) else ""
      if (gi == 1L && is.finite(pvals[j])) {
        pv <- pvals[j]
        body[gi, c0 + 1L] <- if (pv < 0.001) "<0.001" else sprintf("%.3f", pv)
      }
    }
  }

  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "Table", gridLines = FALSE)
  openxlsx::writeData(wb, "Table", title, startRow = 1, colNames = FALSE)
  openxlsx::mergeCells(wb, "Table", rows = 1, cols = 1:nc)
  openxlsx::writeData(wb, "Table", rbind(h1, h2), startRow = 3, colNames = FALSE)
  openxlsx::mergeCells(wb, "Table", rows = 3:4, cols = 1)
  for (j in seq_along(horizons)) {
    c0 <- 2L + (j - 1L) * 2L
    openxlsx::mergeCells(wb, "Table", rows = 3, cols = c0:(c0 + 1L))
  }
  openxlsx::writeData(wb, "Table", as.data.frame(body, stringsAsFactors = FALSE),
                      startRow = 5, colNames = FALSE)

  title_st <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 12,
                                    textDecoration = "bold", halign = "left", valign = "center")
  head_st <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11,
                                   textDecoration = "bold", halign = "center", valign = "center",
                                   border = "TopBottom", borderStyle = c("medium", "thin"))
  body_st <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11,
                                   halign = "center", valign = "center")
  left_st <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11,
                                   halign = "left", valign = "center")
  bot_st <- openxlsx::createStyle(fontName = "Times New Roman", fontSize = 11,
                                  halign = "center", valign = "center",
                                  border = "Bottom", borderStyle = "medium")
  openxlsx::addStyle(wb, "Table", title_st, rows = 1, cols = 1:nc, gridExpand = TRUE)
  openxlsx::addStyle(wb, "Table", head_st, rows = 3:4, cols = 1:nc, gridExpand = TRUE)
  if (length(groups) > 1L) {
    openxlsx::addStyle(wb, "Table", body_st, rows = 5:(3 + length(groups)), cols = 1:nc, gridExpand = TRUE)
    openxlsx::addStyle(wb, "Table", left_st, rows = 5:(3 + length(groups)), cols = 1, gridExpand = TRUE)
  }
  openxlsx::addStyle(wb, "Table", bot_st, rows = 4 + length(groups), cols = 1:nc, gridExpand = TRUE, stack = TRUE)
  openxlsx::addStyle(wb, "Table", left_st, rows = 4 + length(groups), cols = 1, stack = TRUE)
  openxlsx::setColWidths(wb, "Table", cols = 1, widths = 14)
  openxlsx::setColWidths(wb, "Table", cols = 2:nc, widths = 14)
  openxlsx::setRowHeights(wb, "Table", rows = 3:4, heights = 16)
  openxlsx::setRowHeights(wb, "Table", rows = 5:(4 + length(groups)), heights = 15)
  fn_row <- 5L + length(groups)
  openxlsx::writeData(
    wb, "Table",
    sprintf(
      paste0(
        "Footnote: Values are cumulative incidence (%%) from cmprsk::cuminc (not crude rates or 1-KM). ",
        "P at each horizon = pointwise Wald test of equality of CIFs across groups ",
        "(inverse-variance weights from cmprsk::timepoints); overall Gray P = %s."
      ),
      if (is.finite(gray_overall)) {
        if (gray_overall < 0.001) "<0.001" else sprintf("%.3f", gray_overall)
      } else {
        "NA"
      }
    ),
    startRow = fn_row, colNames = FALSE
  )
  openxlsx::addStyle(
    wb, "Table",
    openxlsx::createStyle(fontName = "Times New Roman", fontSize = 9, wrapText = TRUE),
    rows = fn_row, cols = 1, stack = TRUE
  )
  openxlsx::mergeCells(wb, "Table", rows = fn_row, cols = 1:nc)
  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  invisible(path)
}
