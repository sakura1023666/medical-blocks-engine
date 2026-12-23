###############################################################################
#  competing_pub_export — 文献级 Figure 1–9 + Table 1–4 + 清理废图
###############################################################################

block_competing_pub_export <- function(ctx, ...) {
  bl <- ctx$config$competing_risk %||% list()
  cfg <- ctx$config
  root <- cfg$project$root %||% getwd()
  if (!exists(".competing_pub_forest_lai", mode = "function")) {
    source(file.path(root, "R/competing_risk_pub.R"), local = FALSE)
  }
  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data)) stop("competing_pub_export: 无数据", call. = FALSE)
  index_var <- bl$index_var %||% "TyG"
  time_var <- bl$time_var %||% "competing_time_28d"
  event_col <- bl$event_type_col %||% "competing_status_28d"
  exp_var <- bl$exposure_var %||% paste0(index_var, "_quartile")
  traj_var <- bl$trajectory_var %||% paste0(index_var, "_trajectory")
  primary <- as.integer(bl$primary_cause %||% 1L)[1L]
  death <- as.integer(bl$death_cause %||% 2L)[1L]
  horizon <- as.numeric(bl$cif_horizon %||% bl$followup_days %||% 28)[1L]
  horizons <- as.integer(bl$model_horizons %||% c(7L, 14L, 28L))
  db <- .competing_pub_db(cfg)
  footnote_dual <- .competing_cov_footnote(ctx, dual_section = TRUE)
  footnote_single <- .competing_cov_footnote(ctx, dual_section = FALSE)
  # 死亡双模型：cause-specific Cox + Fine-Gray（竞争事件=主事件如 CRRT）
  primary_lbl0 <- as.character(bl$primary_event_label %||% "primary event")[1L]
  if (isTRUE(bl$discharge_as_censor %||% FALSE)) {
    footnote_mortality_dual <- paste0(
      footnote_dual,
      " | Mortality: Fine-Gray (M1-3) treats ", primary_lbl0,
      " as competing event (discharge censored); ",
      "cause-specific Cox (M4-6) codes death as failure and censors ", primary_lbl0,
      "/discharge. Unadjusted CIF may reverse vs adjusted HRs when baseline severity differs by group."
    )
  } else {
    footnote_mortality_dual <- paste0(
      footnote_dual,
      " | Mortality: Fine-Gray (M1-3) treats ", primary_lbl0,
      " as competing event; cause-specific Cox (M4-6) censors non-death events. ",
      "Unadjusted CIF may reverse vs adjusted HRs when baseline severity differs by group."
    )
  }
  covs_m3 <- ctx$results$competing_model_covs$m3 %||% character(0)

  out_root <- cfg$project$output_dir %||% ctx$root_output_dir %||% "Output"
  tab_dir <- file.path(out_root, "Tables")
  fig_dir <- file.path(out_root, "Figures")
  # checkpoint 可能把 ctx 输出指到 step 子目录；当前 ctx 输出优先于 project$output_dir
  if (!is.null(ctx$output_dir_tables) && nzchar(as.character(ctx$output_dir_tables)[1L])) {
    tab_dir <- as.character(ctx$output_dir_tables)[1L]
  }
  if (!is.null(ctx$output_dir_figures) && nzchar(as.character(ctx$output_dir_figures)[1L])) {
    fig_dir <- as.character(ctx$output_dir_figures)[1L]
  }
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  # ---- Tables 1/3：SCI 三线（优先用 block 结果重写，避免被扁平 csv 覆盖）----
  .competing_drop_baseline_leak_rows <- function(tab) {
    if (is.null(tab) || !is.data.frame(tab) || !nrow(tab)) return(tab)
    vn <- names(tab)[1L]
    lab <- as.character(tab[[vn]])
    leak <- grepl(
      "(?i)^(stay[ _]?id|futime|fu[ _]?time|dn(\\s*=.*)?|kar)(\\b|,|$)",
      lab, perl = TRUE
    )
    tab[!leak, , drop = FALSE]
  }
  if (!exists(".competing_baseline_upgrade_table_labels", mode = "function")) {
    try(source(file.path(root, "Blocks/47_competing_risk/14block_competing_baseline_quartile.R"), local = FALSE), silent = TRUE)
  }
  t1 <- .competing_drop_baseline_leak_rows(ctx$results$competing_baseline_quartile$table)
  if (exists(".competing_baseline_upgrade_table_labels", mode = "function")) {
    t1 <- .competing_baseline_upgrade_table_labels(t1)
  }
  if (!is.null(t1) && nrow(t1)) {
    t1_path <- file.path(tab_dir, sprintf("Table 1-%s. Baseline characteristics by %s quartile.xlsx", db, index_var))
    .competing_pub_write_xlsx(
      t1,
      t1_path,
      title = sprintf("Table 1-%s. Baseline characteristics by %s quartile", db, index_var)
    )
    if (!exists(".competing_baseline_append_xlsx_footnote", mode = "function")) {
      try(source(file.path(root, "Blocks/47_competing_risk/14block_competing_baseline_quartile.R"), local = FALSE), silent = TRUE)
    }
    if (exists(".competing_baseline_append_xlsx_footnote", mode = "function")) {
      .competing_baseline_append_xlsx_footnote(
        t1_path, .competing_baseline_mortality_footnote(data, exp_var, bl)
      )
    }
  }
  t3 <- .competing_drop_baseline_leak_rows(ctx$results$competing_baseline_trajectory$table)
  if (exists(".competing_baseline_upgrade_table_labels", mode = "function")) {
    t3 <- .competing_baseline_upgrade_table_labels(t3)
  }
  if (!is.null(t3) && nrow(t3)) {
    t3_path <- file.path(tab_dir, sprintf("Table 3-%s. Baseline characteristics by %s trajectory.xlsx", db, index_var))
    .competing_pub_write_xlsx(
      t3,
      t3_path,
      title = sprintf("Table 3-%s. Baseline characteristics by %s trajectory", db, index_var)
    )
    if (exists(".competing_baseline_append_xlsx_footnote", mode = "function")) {
      .competing_baseline_append_xlsx_footnote(
        t3_path, .competing_baseline_mortality_footnote(data, traj_var, bl)
      )
    }
  }

  # ---- Tables 2/4：7/14/28-day CIF (%) + Gray P（cmprsk::cuminc）----
  if (exp_var %in% names(data)) {
    .competing_write_cif_mortality_xlsx(
      file.path(tab_dir, sprintf("Table 2-%s. CIF of mortality by %s quartile.xlsx", db, index_var)),
      data, time_var, event_col, exp_var, death,
      horizons = horizons,
      title = sprintf("Table 2-%s. CIF of mortality by %s quartile", db, index_var),
      value_lab = "Cumulative incidence (%)"
    )
  }
  if (traj_var %in% names(data)) {
    .competing_write_cif_mortality_xlsx(
      file.path(tab_dir, sprintf("Table 4-%s. CIF of mortality by %s trajectory.xlsx", db, index_var)),
      data, time_var, event_col, traj_var, death,
      horizons = horizons,
      title = sprintf("Table 4-%s. CIF of mortality by %s trajectory", db, index_var),
      value_lab = "Cumulative incidence (%)"
    )
  }

  # ---- Figure 1 ----
  fig1 <- file.path(fig_dir, sprintf("Figure 1-%s. Flowchart of patient selection.pdf", db))
  src_fc <- file.path(fig_dir, "Fig1_Flowchart_raw.pdf")
  if (file.exists(src_fc)) {
    if (!identical(normalizePath(src_fc, mustWork = FALSE), normalizePath(fig1, mustWork = FALSE)))
      file.copy(src_fc, fig1, overwrite = TRUE)
  }

  m123 <- ctx$results$competing_models_123$table
  m123d <- ctx$results$competing_models_123_death$table
  m123_tr <- ctx$results$competing_models_123_trajectory$table
  m123d_tr <- ctx$results$competing_models_123_death_trajectory$table

  primary_lbl <- as.character(bl$primary_event_label %||% "diabetes")[1L]
  if (!nzchar(primary_lbl)) primary_lbl <- "diabetes"

  # ---- Table 5/6：主推断 Fine-Gray 宽表（与 Fig2/7 同构，禁长表 dump）----
  .competing_export_fg_main_wide <- function(tab, path, title) {
    if (is.null(tab) || !is.data.frame(tab) || !nrow(tab)) return(invisible(FALSE))
    if (!exists(".competing_write_supp_models_xlsx", mode = "function")) return(invisible(FALSE))
    sk <- ctx$results$competing_model_covs$m3 %||% character(0)
    fn <- paste0(
      footnote_single,
      if (!grepl("[.]$", trimws(footnote_single))) "." else "",
      " When a confidence interval would collapse to identical rounded bounds, when rounding would make an interval appear to include 1 while the unrounded interval does not, or when rounding a P value to 3 decimal places would change whether it is below 0.05, extra decimal places are shown."
    )
    .competing_write_supp_models_xlsx(
      path,
      sections = list(
        list(
          tab = tab, method = "competing",
          skeleton_vars = sk,
          section_title = "Fine-Gray competing-risk regression (primary inference)",
          extra_note = "Main analytic sample (no extreme-value trim)"
        )
      ),
      horizons = horizons, model_ids = 1:3, covs_footnote = fn
    )
    # 表内 A1 对齐文件名题
    if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
      try(pub_sync_xlsx_a1_titles_to_filenames(dirname(path)), silent = TRUE)
    }
    invisible(TRUE)
  }
  .competing_export_fg_main_wide(
    m123,
    file.path(tab_dir, sprintf(
      "Table 5-%s. Fine-Gray association of %s quartile with %s.xlsx", db, index_var, primary_lbl
    )),
    title = sprintf(
      "Table 5-%s. Fine-Gray association of %s quartile with %s", db, index_var, primary_lbl
    )
  )
  .competing_export_fg_main_wide(
    m123_tr,
    file.path(tab_dir, sprintf(
      "Table 6-%s. Fine-Gray association of %s trajectory with %s.xlsx", db, index_var, primary_lbl
    )),
    title = sprintf(
      "Table 6-%s. Fine-Gray association of %s trajectory with %s", db, index_var, primary_lbl
    )
  )

  # Fig2 primary-event quartile Competing M1-3
  .competing_pub_forest_lai(
    m123,
    sprintf("Figure 2-%s. Association of %s quartile with %s", db, index_var, primary_lbl),
    file.path(fig_dir, sprintf("Figure 2-%s. Association of %s quartile with %s.pdf", db, index_var, primary_lbl)),
    horizons = horizons, dual_section = FALSE, footnote = footnote_single
  )

  # Fig3 RCS 2x3：单一规范文件名（含主事件+死亡），不再复制「for AKI」歧义副本
  fig3_path <- file.path(
    fig_dir,
    sprintf("Figure 3-%s. Natural cubic spline dose-response of %s for %s and mortality.pdf",
            db, index_var, primary_lbl)
  )
  .competing_pub_rcs_grid(
    data, index_var, time_var, event_col, primary, death, horizons, covs_m3,
    sprintf("Figure 3-%s. Natural cubic spline dose-response of %s", db, index_var),
    fig3_path,
    primary_lab = primary_lbl
  )
  # 清理历史歧义/重复 Figure 3（含旧 RCS 图题）
  old_fig3 <- list.files(
    fig_dir,
    pattern = sprintf("^Figure 3-%s\\.", db),
    full.names = TRUE
  )
  old_fig3 <- setdiff(normalizePath(old_fig3, mustWork = FALSE),
                      normalizePath(fig3_path, mustWork = FALSE))
  if (length(old_fig3)) unlink(old_fig3)

  # Fig4 CIF + risk table
  if (exp_var %in% names(data)) {
    tryCatch(
      .competing_pub_cif_with_risk_table(
        data, time_var, event_col, exp_var, death, horizon,
        sprintf("Figure 4-%s. CIF of mortality by %s quartile", db, index_var),
        file.path(fig_dir, sprintf("Figure 4-%s. CIF of mortality by %s quartile.pdf", db, index_var))
      ),
      error = function(e) cli::cli_alert_warning("Fig4 failed: {e$message}")
    )
  }

  # Fig5 mortality quartile dual
  tryCatch(
    .competing_pub_forest_lai(
      m123d,
      sprintf("Figure 5-%s. Association of %s quartile with mortality", db, index_var),
      file.path(fig_dir, sprintf("Figure 5-%s. Association of %s quartile with mortality.pdf", db, index_var)),
      horizons = horizons, dual_section = TRUE, footnote = footnote_mortality_dual
    ),
    error = function(e) cli::cli_alert_warning("Fig5 failed: {e$message}")
  )

  # Fig6 trajectory curves
  long <- ctx$results$competing_index_long$long
  traj_info <- ctx$results$competing_trajectory_class %||% list()
  fig6 <- file.path(fig_dir, sprintf("Figure 6-%s. Trajectory of %s.pdf", db, index_var))
  tryCatch({
    if (exists(".competing_pdf_open", mode = "function")) {
      .competing_pdf_open(fig6, width = 7.5, height = 5.5)
    } else {
      pdf(fig6, width = 7.5, height = 5.5)
    }
    if (!is.null(long) && nrow(long) && traj_var %in% names(data)) {
      id_col <- ctx$results$competing_index_long$id_col %||% (cfg$data$id_column %||% "ID")
      val_col <- if ("value" %in% names(long)) "value" else index_var
      m <- unique(data[, c(id_col, traj_var), drop = FALSE])
      long2 <- merge(long, m, by = id_col, all.x = TRUE)
      long2 <- long2[!is.na(long2[[traj_var]]) & is.finite(long2[[val_col]]), , drop = FALSE]
      groups <- levels(factor(long2[[traj_var]]))
      pref <- c("Decreasing", "Stable", "Increasing", "Low", "Middle", "High")
      groups <- c(intersect(pref, groups), setdiff(groups, pref))
      cols <- if (exists(".competing_cif_group_colors", mode = "function")) {
        .competing_cif_group_colors(groups)
      } else {
        grDevices::hcl.colors(max(1L, length(groups)), "Dark 3")
      }
      # 先算各组日均曲线，纵轴自适应到曲线范围（而非个体极端值），避免均值线被压平
      agg_list <- lapply(groups, function(g) {
        sub <- long2[long2[[traj_var]] == g, , drop = FALSE]
        if (!nrow(sub)) return(NULL)
        stats::aggregate(sub[[val_col]], by = list(day = sub$day), FUN = mean, na.rm = TRUE)
      })
      names(agg_list) <- groups
      curve_vals <- unlist(lapply(agg_list, function(a) if (is.null(a)) NULL else a$x), use.names = FALSE)
      yr <- range(curve_vals, na.rm = TRUE)
      if (!all(is.finite(yr)) || diff(yr) == 0) yr <- range(long2[[val_col]], na.rm = TRUE)
      if (!all(is.finite(yr)) || diff(yr) == 0) yr <- c(0, 1)
      pad <- diff(yr) * 0.08
      yr <- c(yr[1] - pad, yr[2] + pad)
      xr <- range(long2$day, na.rm = TRUE)
      if (!all(is.finite(xr))) xr <- c(1, 28)
      # 叠加各类 LMM BLUP 类均值轨迹（与聚类同源；禁止逐人 OLS 均值）
      fit_list <- if (exists(".competing_lmm_blup_class_curves", mode = "function")) {
        .competing_lmm_blup_class_curves(
          long2, unique(data[, c(id_col, traj_var), drop = FALSE]),
          id_col = id_col, day_col = "day", value_col = val_col, traj_col = traj_var
        )
      } else {
        NULL
      }
      if (is.null(fit_list)) fit_list <- stats::setNames(vector("list", length(groups)), groups)
      fit_vals <- unlist(lapply(fit_list, function(a) if (is.null(a)) NULL else a$y), use.names = FALSE)
      if (length(fit_vals) && any(is.finite(fit_vals))) {
        yr <- range(c(curve_vals, fit_vals), na.rm = TRUE)
        pad <- diff(yr) * 0.08
        if (is.finite(pad) && pad > 0) yr <- c(yr[1] - pad, yr[2] + pad)
      }
      .traj_main <- if (exists(".competing_pub_want_embedded_title", mode = "function") &&
                         isTRUE(.competing_pub_want_embedded_title(cfg))) {
        sprintf("Figure 6. Trajectory of %s (K=%s)", index_var,
                traj_info$optimal_K %||% length(groups))
      } else {
        ""
      }
      plot(1, type = "n", xlim = xr, ylim = yr,
           xlab = "Day", ylab = index_var,
           main = .traj_main)
      for (i in seq_along(groups)) {
        agg <- agg_list[[i]]
        if (is.null(agg) || !nrow(agg)) next
        lines(agg$day, agg$x, col = cols[i], lwd = 2, lty = 1)
        fitg <- fit_list[[i]]
        if (!is.null(fitg) && nrow(fitg)) {
          lines(fitg$day, fitg$y, col = cols[i], lwd = 2, lty = 2)
        }
      }
      legend(
        "topright",
        legend = c(groups, "Solid: observed day-mean", "Dashed: LMM BLUP class mean"),
        col = c(cols, "grey25", "grey25"),
        lty = c(rep(1L, length(groups)), 1L, 2L),
        lwd = 2, bty = "n", cex = 0.72
      )
      mtext(
        "Class labels follow LMM BLUP mean slopes (dashed); solid = observed day-means",
        side = 1, line = 3.6, cex = 0.62
      )
    } else {
      plot.new(); title(main = "Figure 6 (no trajectory data)")
    }
    dev.off()
  }, error = function(e) {
    if (dev.cur() > 1) try(dev.off(), silent = TRUE)
    cli::cli_alert_warning("Fig6 failed: {e$message}")
  })

  # Fig7 primary-event trajectory
  tryCatch(
    .competing_pub_forest_lai(
      m123_tr %||% m123,
      sprintf("Figure 7-%s. Association of %s trajectory with %s", db, index_var, primary_lbl),
      file.path(fig_dir, sprintf("Figure 7-%s. Association of %s trajectory with %s.pdf", db, index_var, primary_lbl)),
      horizons = horizons, term_pat = "T[2-9]|Stable|Increasing",
      dual_section = FALSE, footnote = footnote_single
    ),
    error = function(e) cli::cli_alert_warning("Fig7 failed: {e$message}")
  )

  # Fig8
  if (traj_var %in% names(data)) {
    tryCatch(
      .competing_pub_cif_with_risk_table(
        data, time_var, event_col, traj_var, death, horizon,
        sprintf("Figure 8-%s. CIF of mortality by %s trajectory", db, index_var),
        file.path(fig_dir, sprintf("Figure 8-%s. CIF of mortality by %s trajectory.pdf", db, index_var))
      ),
      error = function(e) cli::cli_alert_warning("Fig8 failed: {e$message}")
    )
  }

  # Fig9 mortality trajectory dual M1-6
  tryCatch(
    .competing_pub_forest_lai(
      m123d_tr %||% m123d,
      sprintf("Figure 9-%s. Association of %s trajectory with mortality", db, index_var),
      file.path(fig_dir, sprintf("Figure 9-%s. Association of %s trajectory with mortality.pdf", db, index_var)),
      horizons = horizons, term_pat = "T[2-9]|Stable|Increasing",
      dual_section = TRUE, footnote = footnote_mortality_dual
    ),
    error = function(e) cli::cli_alert_warning("Fig9 failed: {e$message}")
  )

  # 竞争风险定稿只交主文 Figure 1–9（对齐 Lai）；不要 Missing/LASSO/RF 等 Figure S*
  .competing_purge_supp_figs <- function(dir) {
    if (!dir.exists(dir)) return(invisible(NULL))
    fs <- list.files(dir, full.names = TRUE, recursive = FALSE)
    if (!length(fs)) return(invisible(NULL))
    bn <- basename(fs)
    drop <- grepl(
      "(?i)(^Figure\\s*S|Missing\\s*value|LassoGenes|LassoModel|Random\\s*forest|S2[A-G]\\.)",
      bn,
      perl = TRUE
    )
    # 根目录非 Figure N- 的散落 PDF 一并清
    drop <- drop | (grepl("(?i)\\.pdf$", bn, perl = TRUE) & !grepl("^Figure [0-9]+-", bn))
    drop <- drop | (grepl("(?i)\\.md$", bn, perl = TRUE) & grepl("(?i)(^Figure\\s*S|Lasso|Missing|Random\\s*forest)", bn, perl = TRUE))
    if (any(drop)) unlink(fs[drop])
  }
  .competing_purge_supp_figs(fig_dir)
  .competing_purge_supp_figs(file.path(fig_dir, "pdf"))
  .competing_purge_supp_figs(file.path(fig_dir, "image_information"))

  # 清理非文献命名图（仅保留 Figure 1–9-…）
  junk <- list.files(fig_dir, full.names = TRUE)
  keep <- grepl("^Figure [0-9]+-", basename(junk)) | dir.exists(junk)
  unlink(junk[!keep])

  # 交付 Tables 白名单（Lai 主文 + MOESM1–6）；其余移到同级 *_delivery_workspace
  .competing_prune_delivery_tables <- function(tab_dir, index_var, db) {
    keep_re <- paste0(
      "^(",
      "Table [1-6]-", db, "\\.",
      "|Table S[1-6]-", db, "\\.",
      ")"
    )
    fs <- list.files(tab_dir, full.names = TRUE, recursive = FALSE)
    fs <- fs[file.exists(fs) & !dir.exists(fs)]
    if (!length(fs)) return(invisible(character(0)))
    bn <- basename(fs)
    keep <- grepl(keep_re, bn, perl = TRUE) & grepl("\\.xlsx$", bn, ignore.case = TRUE)
    drop <- fs[!keep]
    if (length(drop)) {
      unit_root <- dirname(tab_dir)
      ws <- file.path(
        dirname(unit_root),
        paste0(basename(unit_root), "_delivery_workspace"),
        "Tables_internal"
      )
      dir.create(ws, recursive = TRUE, showWarnings = FALSE)
      for (p in drop) {
        dest <- file.path(ws, basename(p))
        if (file.exists(dest)) unlink(dest)
        file.rename(p, dest)
      }
      cli::cli_alert_info("Tables 定稿白名单：移出 {length(drop)} 个非交付文件 → {ws}")
    }
    invisible(bn[keep])
  }
  tabs_kept <- .competing_prune_delivery_tables(tab_dir, index_var, db)

  figs <- sort(list.files(fig_dir, pattern = "^Figure [0-9]+-", full.names = FALSE))
  tabs <- sort(list.files(tab_dir, pattern = "^(Table [1-6]-|Table S[1-6]-)", full.names = FALSE))
  tabs <- tabs[grepl("\\.xlsx$", tabs, ignore.case = TRUE)]
  tabs <- tabs[file.exists(file.path(tab_dir, tabs)) & !dir.exists(file.path(tab_dir, tabs))]

  # Manifest / 协变量说明不进交付 Tables，写到 delivery_workspace
  unit_root <- dirname(tab_dir)
  ws_meta <- file.path(dirname(unit_root), paste0(basename(unit_root), "_delivery_workspace"))
  dir.create(ws_meta, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(
    data.frame(type = c(rep("Figure", length(figs)), rep("Table", length(tabs))), file = c(figs, tabs)),
    file.path(ws_meta, "00_Literature_Output_Manifest.csv"), row.names = FALSE
  )
  writeLines(
    c(footnote_dual,
      sprintf("trajectory: method=%s; optimal_K=%s; labels=%s",
              traj_info$method %||% "NA",
              traj_info$optimal_K %||% "NA",
              paste(traj_info$labels %||% character(0), collapse = ", "))),
    file.path(ws_meta, "00_Model_Covariates.txt")
  )
  dbg <- ctx$results$competing_model_covs$footnote_debug %||% ""
  if (nzchar(as.character(dbg)[1L])) {
    writeLines(as.character(dbg), file.path(ws_meta, "00_Model_Covariates_debug.txt"))
  }

  ctx$results$competing_pub_export <- list(
    figures = figs, tables = tabs,
    footnote = footnote_dual, footnote_single = footnote_single
  )

  # 多库：根 Figures 仍有 -DB 成对 PDF 时先拼图，再四目录发表导出
  pdfs_tagged <- list.files(fig_dir, pattern = "\\.pdf$", ignore.case = TRUE)
  per_db_pat <- "-[A-Za-z0-9_]+\\."
  dbs_have <- character(0)
  if (length(pdfs_tagged) && any(grepl(per_db_pat, pdfs_tagged, perl = TRUE))) {
    tags <- regmatches(pdfs_tagged, gregexpr(per_db_pat, pdfs_tagged, perl = TRUE))
    dbs_have <- unique(unlist(lapply(tags, function(x) sub("^-(.*)\\.$", "\\1", x))))
    dbs_have <- dbs_have[nzchar(dbs_have)]
  }
  combined_flag <- length(dbs_have) >= 2L
  if (combined_flag) {
    if (!exists("dual_db_combine_paired_figures", mode = "function")) {
      comb_src <- file.path(root, "R/dual_db_combine_figures.R")
      if (file.exists(comb_src)) source(comb_src, local = FALSE)
    }
    if (exists("dual_db_combine_paired_figures", mode = "function")) {
      tryCatch(
        dual_db_combine_paired_figures(out_root, cfg, figures_dir = fig_dir),
        error = function(e) cli::cli_alert_warning("竞争风险拼图跳过: {e$message}")
      )
    }
  }

  if (!exists("export_pub_figures", mode = "function")) {
    src <- file.path(root, "R/pub_figure_export.R")
    if (file.exists(src)) source(src, local = FALSE)
  }
  if (exists("export_pub_figures", mode = "function")) {
    tryCatch(
      export_pub_figures(
        fig_dir,
        meta = list(
          exposure = cfg$project$exposure_var %||% "",
          outcome = cfg$data$outcome_column %||% "",
          databases = if (combined_flag) dbs_have else (cfg$project$database %||% character(0)),
          combined = combined_flag
        ),
        config = cfg
      ),
      error = function(e) cli::cli_alert_warning("发表图导出跳过: {e$message}")
    )
  }

  cli::cli_alert_success("文献级导出完成: {length(figs)} figures / {length(tabs)} tables")

  # 单库 unit 级 summary_results（去库名 + 禁下划线 + Times + Methods + prune）
  # 双库拼图课题可设 competing$write_unit_summary_results = FALSE，改走双库收口
  cr_cfg <- cfg$competing %||% list()
  write_sum <- cr_cfg$write_unit_summary_results
  if (is.null(write_sum)) write_sum <- !isTRUE((cfg$dual_db %||% list())$enable)
  if (isTRUE(write_sum)) {
    fin_src <- file.path(root, "R/competing_risk_pub_finalize.R")
    if (file.exists(fin_src)) source(fin_src, local = FALSE)
    if (exists("competing_finalize_unit_summary_results", mode = "function")) {
      tryCatch(
        {
          sum_path <- competing_finalize_unit_summary_results(out_root, config = cfg)
          pub_mt <- cfg$pub %||% list()
          mt <- pub_mt$midterm %||% list()
          if (exists("competing_write_midterm_project_info", mode = "function")) {
            competing_write_midterm_project_info(
              sum_path,
              exposure = index_var,
              client = as.character(mt$client %||% pub_mt$midterm_client %||% "静")[1L],
              no_date = if (!is.null(mt$no_date)) isTRUE(mt$no_date) else isTRUE(pub_mt$midterm_no_date %||% TRUE),
              database = db,
              outcome_lab = sprintf(
                "%s-day %s (competing with %s)",
                as.character(horizon %||% 28L)[1L],
                primary_lbl,
                as.character(bl$competing_event_label %||% "death")[1L]
              )
            )
          }
          cli::cli_alert_success("unit summary_results: {sum_path}")
        },
        error = function(e) cli::cli_alert_warning("unit summary_results 跳过: {e$message}")
      )
    }
  }

  ctx
}

register_block("competing_pub_export", block_competing_pub_export, "文献级 Figure/Table 导出")
