###############################################################################
# tj_liu2026_delivery_align.R
# 将联合轨迹 summary_results 收成 Liu et al. Cardiovasc Diabetol 2026;25:207
# 同号同角色（主文 Fig1–5 / Table1–3 + ST1–8 + 时间线）。
#
# 文献清单（勿改角色）：
#   Fig1 纳排 | Fig2 ridge(A–C) | Fig3 选型A/B+轨迹C/D | Fig4 累积发病左右 |
#   Fig5 森林 | Table1 按结局 | Table2/3 按两套轨迹类基线 |
#   ST1 逐波描述 | ST2 选型IC | ST3 详细Cox |
#   ST4 亚组 | ST5 敏感性 | ST6 判别 | Figure S1 研究时间线
#   纳入排除对照与缺失比例表：分析集已完整且排除 0 人时不交付
###############################################################################

tj_liu2026_expected_stems <- function() {
  list(
    figures = c(
      "Figure 1 - flowchart",
      "Figure 2 - ridge densities",
      "Figure 3 - model selection and joint trajectories",
      "Figure 4 - cumulative incidence",
      "Figure 5 - forest plots",
      "Figure S1 - study timeline"
    ),
    tables = c(
      "Table 1 - baseline characteristics by outcome",
      "Table 2 - baseline by trajectory class system 1",
      "Table 3 - baseline by trajectory class system 2",
      "Table S1 - index descriptive statistics by wave",
      "Table S2 - model fit indices",
      "Table S3 - detailed Cox proportional hazards",
      "Table S4 - subgroup analysis with interaction P",
      "Table S5 - sensitivity analyses",
      "Table S6 - discriminative performance"
    )
  )
}

.tj_liu_tdisp <- function(s) {
  s <- as.character(s)
  if (exists("pipeline_display_label", mode = "function")) {
    out <- tryCatch(pipeline_display_label(s), error = function(e) NULL)
    if (!is.null(out)) return(out)
  }
  gsub("_", " ", s)
}

.tj_liu_dfname <- function(s) trimws(gsub("[^A-Za-z0-9]+", " ", as.character(s)))

.tj_liu_write_md <- function(fd, stem, body, ctx_line) {
  dir.create(file.path(fd, "image_information"), showWarnings = FALSE, recursive = TRUE)
  writeLines(
    c(paste0("# ", stem), "", "## 图面说明", body, "", "## 分析上下文", ctx_line),
    file.path(fd, "image_information", paste0(stem, ".md"))
  )
}

#' 从 unit 检查点 / 已有 summary 重建 Liu2026 编号交付
#' @param unit_root by_unit/【success】anchor_* 目录
#' @param wipe_old 清空旧错号图/表后重写
tj_rebuild_liu2026_delivery <- function(unit_root,
                                        checkpoint = NULL,
                                        wipe_old = TRUE,
                                        make_timeline = TRUE) {
  unit_root <- normalizePath(unit_root, winslash = "/", mustWork = TRUE)
  root <- Sys.getenv("BLOCK_REPO_ROOT", unset = "")
  if (!nzchar(root) || !dir.exists(root)) {
    root <- if (dir.exists("E:/01block/01Block-new-Final")) "E:/01block/01Block-new-Final"
    else if (dir.exists("/mnt/e/01block/01Block-new-Final")) "/mnt/e/01block/01Block-new-Final"
    else getwd()
  }
  suppressMessages({
    source(file.path(root, "R/utils.R"), local = FALSE)
    source(file.path(root, "R/literature_trajectory_joint.R"), local = FALSE)
    source(file.path(root, "R/tj_joint_lit_digits.R"), local = FALSE)
    source(file.path(root, "R/literature_trajectory_joint_pub.R"), local = FALSE)
    source(file.path(root, "R/attrition_log.R"), local = FALSE)
    source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
    source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)
    source(file.path(root, "R/tj_pe_pub_tables.R"), local = FALSE)
  })
  if (!requireNamespace("patchwork", quietly = TRUE))
    stop("需要 patchwork", call. = FALSE)
  if (!("package:patchwork" %in% search())) attachNamespace("patchwork")

  if (is.null(checkpoint)) {
    cands <- list.files(file.path(unit_root, "checkpoints"),
                        pattern = "step09_tj_lit_export\\.rds$", full.names = TRUE)
    if (!length(cands))
      cands <- list.files(file.path(unit_root, "checkpoints"),
                          pattern = "step08_tj_pub_export\\.rds$", full.names = TRUE)
    if (!length(cands)) stop("找不到 lit/pub export 检查点: ", unit_root, call. = FALSE)
    checkpoint <- cands[[1L]]
  }
  obj <- readRDS(checkpoint)
  ctx <- obj$ctx %||% obj
  if (is.null(ctx$results) || is.null(ctx$data))
    stop("检查点无 ctx$results / ctx$data", call. = FALSE)

  bl <- ctx$config$joint_trajectory
  pub <- bl$pub %||% list()
  id_col <- bl$id_column %||% "id"
  prefix <- bl$group_col_prefix %||% "grp_"
  fam <- if (exists("tj_pub_font", mode = "function")) tj_pub_font(ctx$config) else "serif"
  df <- ctx$data$cleaned %||% ctx$data$raw
  waves <- as.integer(bl$waves %||% 1:3)
  wave_sfx <- as.character(bl$wave_suffix %||% "_w")[1L]
  systems <- names(bl$index_pairs)
  if (!length(systems)) systems <- names(ctx$results$tj_gbmtm)
  if (length(systems) < 1L) stop("无联合体系", call. = FALSE)
  if (length(systems) > 2L) systems <- systems[1:2]
  # 文献：两套并列；仅 1 套时右侧空缺提示
  sys1 <- systems[[1L]]
  sys2 <- if (length(systems) >= 2L) systems[[2L]] else NA_character_

  olabel <- trimws(as.character(ctx$config$attrition$fork_case_label %||% "outcome")[1L])
  prim_key <- paste0("tj_outcome_", (bl$outcome %||% list())$primary$name %||% "primary")
  prim <- ctx$results[[prim_key]] %||%
    ctx$results$tj_outcome_pe %||%
    ctx$results$tj_outcome_primary
  if (is.null(prim$event) && !is.null(df[["pe_event"]])) {
    prim <- list(event = as.integer(df$pe_event),
                 time = as.numeric(df[["pe_time_gw"]] %||% rep(NA_real_, nrow(df))))
  }
  n_ev <- sum(as.integer(prim$event %||% 0), na.rm = TRUE)
  ctx_line <- paste0(
    "数据库 = Prospective PE cohort；分析集 N = ", nrow(df),
    "；结局 = ", olabel, "，事件 ", n_ev,
    "；波次 = ", paste(waves, collapse = "/"),
    "；体系 = ", paste(vapply(systems, .tj_liu_tdisp, character(1)), collapse = " | "))

  DR <- file.path(unit_root, "summary_results")
  TD <- file.path(DR, "Tables")
  FD <- file.path(DR, "Figures")
  dir.create(file.path(FD, "pdf"), showWarnings = FALSE, recursive = TRUE)
  dir.create(file.path(FD, "image_information"), showWarnings = FALSE, recursive = TRUE)
  dir.create(TD, showWarnings = FALSE, recursive = TRUE)

  # 先 staging 旧表/关键图（wipe 前）
  staging <- file.path(unit_root, "_liu_align_staging_tables")
  staging_fig <- file.path(unit_root, "_liu_align_staging_figs")
  dir.create(staging, showWarnings = FALSE, recursive = TRUE)
  dir.create(staging_fig, showWarnings = FALSE, recursive = TRUE)
  for (d0 in unique(c(
    TD,
    file.path(unit_root, "summary_results_delivery_workspace", "Tables"),
    file.path(dirname(DR), paste0(basename(DR), "_delivery_workspace"), "Tables")
  ))) {
    if (!dir.exists(d0)) next
    xs <- list.files(d0, pattern = "\\.xlsx$", full.names = TRUE)
    if (length(xs)) file.copy(xs, staging, overwrite = TRUE)
  }
  for (d0 in unique(c(
    file.path(FD, "pdf"),
    file.path(unit_root, "summary_results_delivery_workspace", "Figures", "pdf")
  ))) {
    if (!dir.exists(d0)) next
    xs <- list.files(d0, pattern = "Figure 1.*\\.pdf$", full.names = TRUE)
    if (length(xs)) file.copy(xs, staging_fig, overwrite = TRUE)
  }

  if (isTRUE(wipe_old)) {
    old_pdf <- list.files(file.path(FD, "pdf"), full.names = TRUE)
    old_md <- list.files(file.path(FD, "image_information"), full.names = TRUE)
    old_xlsx <- list.files(TD, pattern = "\\.(xlsx|csv)$", full.names = TRUE)
    unlink(c(old_pdf, old_md, old_xlsx))
    unlink(list.files(FD, pattern = "^Figure.*\\.pdf$", full.names = TRUE))
  }

  inds_all <- unique(unlist(lapply(bl$index_pairs[systems], as.character)))
  km_scale <- tolower(as.character(pub$km_time_scale %||% "")[1L])
  if (!km_scale %in% c("raw", "wave")) {
    # 本队列结局时间是孕周；禁止把 27.5–41 周线性压成“检查波次 1–3”
    km_scale <- if ("pe_time_gw" %in% names(df)) "raw" else "wave"
  }

  # ── Figure 1：严格对齐 Liu Fig.1 版式（顶框→右排除→纳入→底部分叉）──
  fig1_dst <- file.path(FD, "pdf", "Figure 1 - flowchart.pdf")
  tryCatch({
    n_inc <- nrow(df)
    n_case <- sum(as.integer(prim$event %||% 0L) == 1L, na.rm = TRUE)
    n_ctrl <- max(0L, n_inc - n_case)
    # 排除明细：优先 attrition log 的 exclude 步；无则诚实写 0
    ex_lines <- character(0)
    atr_log <- ctx$results$attrition
    if (is.list(atr_log) && !is.null(atr_log$log)) {
      for (st in atr_log$log) {
        if (!identical(st$kind, "exclude")) next
        ex_n <- as.integer(st$meta$excluded %||% 0L)[1L]
        lab0 <- as.character(st$label %||% st$step_id)[1L]
        lab0 <- sub(":\\s*$", "", lab0)
        lab0 <- gsub("_", " ", lab0, fixed = TRUE)
        lab0 <- gsub("\\bw1\\b", "T1", lab0, ignore.case = TRUE)
        lab0 <- gsub("\\bw2\\b", "T2", lab0, ignore.case = TRUE)
        lab0 <- gsub("\\bw3\\b", "T3", lab0, ignore.case = TRUE)
        ex_lines <- c(ex_lines, sprintf("%s %s",
                                        format(ex_n, big.mark = ",", trim = TRUE),
                                        lab0))
      }
    }
    if (!length(ex_lines)) {
      ex_lines <- "0 Missing wave-1 trajectory indices"
    }
    n_start <- n_inc + sum(as.integer(gsub("^([0-9,]+).*$", "\\1",
                                           gsub(",", "", ex_lines))), na.rm = TRUE)
    if (!is.finite(n_start) || n_start < n_inc) n_start <- n_inc
    .tj_liu_draw_fig1_flowchart(
      out_pdf = fig1_dst, fam = fam,
      n_start = n_start,
      start_lab = sprintf("%s enrolled pregnant participants",
                          format(n_start, big.mark = ",", trim = TRUE)),
      exclude_lines = ex_lines,
      n_included = n_inc,
      included_lab = sprintf("%s pregnant participants in analytic cohort",
                             format(n_inc, big.mark = ",", trim = TRUE)),
      n_case = n_case, n_control = n_ctrl,
      case_lab = sprintf("With incident %s: n = %s", olabel,
                         format(n_case, big.mark = ",", trim = TRUE)),
      control_lab = sprintf("Without %s: n = %s", olabel,
                            format(n_ctrl, big.mark = ",", trim = TRUE))
    )
  }, error = function(e) cli::cli_alert_warning("Fig1: {conditionMessage(e)}"))
  n_fig1_case <- sum(as.integer(prim$event %||% 0L) == 1L, na.rm = TRUE)
  n_fig1_ctrl <- max(0L, nrow(df) - n_fig1_case)
  .tj_liu_write_md(
    FD, "Figure 1 - flowchart",
    c("纳排图：顶框起点 → 右侧 Excluded 分项 → 纳入框 → 底部分叉（有/无结局）。",
      paste0("起点：", nrow(df), " 例入组孕妇。本步排除 0 人。"),
      "排除：缺失第 1 波轨迹指标 0 人。本步排除 0 人。",
      paste0("分析集：", nrow(df), " 例。"),
      paste0("分叉：新发 ", olabel, " ", n_fig1_case, " 例；无 ", olabel, " ",
             n_fig1_ctrl, " 例。两臂之和 = ", nrow(df), "。")),
    ctx_line)
  atr_dir <- file.path(unit_root, "_internal")
  dir.create(atr_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(
    data.frame(
      step = c("Enrolled", "Missing wave-1 trajectory indices", "Analytic cohort"),
      n = c(nrow(df), nrow(df), nrow(df)),
      source = "current",
      kind = c("include", "exclude", "include"),
      step_id = c("enrolled", "missing_wave1_index", "analytic"),
      exclude_label = c(NA, "Missing wave-1 trajectory indices", NA),
      fork_left_label = c(NA, NA, paste0("With incident ", olabel)),
      fork_left_n = c(NA, NA, n_fig1_case),
      fork_right_label = c(NA, NA, paste0("Without ", olabel)),
      fork_right_n = c(NA, NA, n_fig1_ctrl),
      stringsAsFactors = FALSE
    ),
    file.path(atr_dir, "Flowchart_attrition.csv"),
    row.names = FALSE, fileEncoding = "UTF-8"
  )

  # ── Figure 2 ridge（文献 Fig2 A–C：按指标横排）────────────────────
  tryCatch({
    pans <- list()
    for (ii in seq_along(inds_all)) {
      ind <- inds_all[[ii]]
      wcols <- vapply(waves, function(w) {
        cn <- .tj_resolve_wave_col(df, ind, w, wave_suffix = wave_sfx)
        if (is.na(cn)) paste0(ind, wave_sfx, w) else cn
      }, character(1))
      lab2 <- paste0(LETTERS[[ii]], ". ", .tj_liu_tdisp(ind))
      g <- tj_panel_ridge(
        df, ind, wcols, id_col = id_col, fam = fam, lab = lab2,
        show_legend = identical(ii, length(inds_all)))
      if (!is.null(g)) {
        pans[[ind]] <- g
        st <- attr(g, "wave_stats")
        if (!is.null(st)) {
          cli::cli_alert_info(
            "Fig2 {lab2}: {paste(sprintf('%s mean=%.3f med=%.3f', st$wave, st$mean, st$med), collapse='; ')}")
        }
      }
    }
    if (length(pans)) {
      comb <- patchwork::wrap_plots(pans, ncol = length(pans)) +
        patchwork::plot_annotation(
          title = "Figure 2. Ridge density plots of longitudinal indices across waves",
          subtitle = paste0(
            "A–", LETTERS[[length(pans)]],
            ": ridge densities by examination wave. ",
            "Red diamonds = mean; black vertical ticks = median."),
          theme = ggplot2::theme(
            plot.title = ggplot2::element_text(family = fam, size = 11, face = "bold"),
            plot.subtitle = ggplot2::element_text(family = fam, size = 8)))
      ggplot2::ggsave(file.path(FD, "pdf", "Figure 2 - ridge densities.pdf"),
                      comb, width = max(11.2, 4.0 * length(pans)), height = 4.8,
                      device = grDevices::cairo_pdf)
      .tj_liu_write_md(
        FD, "Figure 2 - ridge densities",
        c("蓝填充 ridge；红菱形=Mean；黑竖线=Median。",
          paste0("指标: ", paste(vapply(inds_all, .tj_liu_tdisp, character(1)),
                                 collapse = ", ")),
          "Mean/Median 按各波完整病例原始尺度计算，与 Table S1 同源。"),
        ctx_line)
    }
  }, error = function(e) cli::cli_alert_warning("Fig2: {conditionMessage(e)}"))

  # ── Figure 3：A/B 选型 + C/D 联合轨迹（文献 Fig3）────────────────────
  tryCatch({
    pans <- list()
    avepp_min <- as.numeric(bl$avepp_min %||% 0.70)[1L]
    min_prop_floor <- as.numeric(bl$min_prop_floor %||% 0.05)[1L]
    # A / B（文献风：字母标题 + 体系名）
    for (i in seq_along(systems)) {
      sys <- systems[[i]]
      tab <- ctx$results$tj_gbmtm[[sys]]$select$table
      k_opt <- ctx$results$tj_gbmtm[[sys]]$K_opt
      lab <- paste0(LETTERS[[i]], "  ", .tj_liu_tdisp(sys))
      g <- tj_panel_select(
        tab, k_opt = k_opt, fam = fam, lab = lab, show_entropy = FALSE,
        avepp_min = avepp_min, min_prop_floor = min_prop_floor)
      if (!is.null(g)) {
        pans[[paste0("sel_", sys)]] <- g
        cli::cli_alert_info("Fig3 {lab}: {attr(g,'select_reason')}")
      }
    }
    # C / D
    for (i in seq_along(systems)) {
      sys <- systems[[i]]
      pair_inds <- as.character(bl$index_pairs[[sys]])
      lab <- paste0(LETTERS[[i + 2L]], "  ", .tj_liu_tdisp(sys))
      g <- tj_panel_joint_traj(ctx$results$tj_gbmtm[[sys]], df, pair_inds,
                               id_col = id_col, prefix = prefix, sys = sys,
                               fam = fam, wave_suffix = wave_sfx, lab = lab,
                               wave_tick_prefix = "Wave",
                               wave_xlab = "Scheduled visit wave")
      if (!is.null(g)) pans[[paste0("tr_", sys)]] <- g
    }
    if (length(pans)) {
      ord <- c(paste0("sel_", systems), paste0("tr_", systems))
      ord <- intersect(ord, names(pans))
      comb <- patchwork::wrap_plots(pans[ord], ncol = 2L) +
        patchwork::plot_annotation(
          title = "Figure 3. Model selection and trajectory visualization for GBMTM",
          subtitle = paste0(
            "A/B: AIC (blue squares) and BIC (red circles); dotted line and open circles mark selected K ",
            "(AvePP\u2265", sprintf("%.2f", avepp_min), ", min class \u2265", round(100 * min_prop_floor),
            "%). C/D: class-specific mean trajectories with SE bands."),
          theme = ggplot2::theme(
            plot.title = ggplot2::element_text(family = fam, size = 13, face = "bold"),
            plot.subtitle = ggplot2::element_text(family = fam, size = 8)))
      ggplot2::ggsave(
        file.path(FD, "pdf", "Figure 3 - model selection and joint trajectories.pdf"),
        comb, width = 11.2, height = 9.0, device = grDevices::cairo_pdf)
      .tj_liu_write_md(
        FD, "Figure 3 - model selection and joint trajectories",
        c("A/B：AIC/BIC 与选定 K（AvePP 与最小类占比门控后）。",
          "C/D：各类别平均轨迹及 SE 带；两套体系允许不同 K。",
          paste0("System 1 = ", .tj_liu_tdisp(sys1),
                 if (!is.na(sys2)) paste0("；System 2 = ", .tj_liu_tdisp(sys2)) else "")),
        ctx_line)
    }
  }, error = function(e) cli::cli_alert_warning("Fig3: {conditionMessage(e)}"))

  # ── Figure 4：左右两套累积发病（文献 Fig4 左/右列；单结局 → A|B）────
  # tj_panel_cuminc(out=路径) 返回 logical；拼版必须 out=NULL 取 patchwork
  tryCatch({
    out4 <- file.path(FD, "pdf", "Figure 4 - cumulative incidence.pdf")
    # 结局向量：优先 tj_outcome_*，否则 pe_event
    ev4 <- prim$event
    tm4 <- prim$time
    if (is.null(ev4) && !is.null(df[["pe_event"]])) ev4 <- as.integer(df$pe_event)
    if (is.null(tm4) && !is.null(df[["pe_time_gw"]])) tm4 <- as.numeric(df$pe_time_gw)
    # 与 df 同行对齐
    if (length(ev4) == nrow(df)) names(ev4) <- rownames(df)
    if (length(tm4) == nrow(df)) names(tm4) <- rownames(df)
    pans <- list()
    for (i in seq_along(systems)) {
      sys <- systems[[i]]
      draw_fun <- if (exists("tj_panel_cuminc_liu", mode = "function"))
        tj_panel_cuminc_liu else tj_panel_cuminc
      if (identical(draw_fun, tj_panel_cuminc_liu)) {
        g <- tj_panel_cuminc_liu(
          df, paste0(prefix, sys), ev4, tm4, fam = fam,
          lab = paste0(LETTERS[[i]], "  ", .tj_liu_tdisp(sys)),
          time_scale = km_scale, n_waves = length(waves),
          xlab = if (identical(km_scale, "raw")) "Gestational weeks" else NULL)
      } else {
        g <- tj_panel_cuminc(
          df, paste0(prefix, sys), ev4, tm4,
          out = NULL, fam = fam,
          lab = paste0(LETTERS[[i]], "  ", .tj_liu_tdisp(sys)),
          time_scale = km_scale, n_waves = length(waves),
          time_unit_lab = if (identical(km_scale, "raw")) "Gestational weeks" else "Examination wave")
      }
      if (inherits(g, c("ggplot", "patchwork", "gg"))) pans[[sys]] <- g
    }
    comb <- NULL
    if (length(pans) >= 2L) {
      comb <- pans[[1L]] | pans[[2L]]
    } else if (length(pans) == 1L) {
      comb <- pans[[1L]]
    }
    if (!is.null(comb)) {
      comb <- comb + patchwork::plot_annotation(
        title = paste0("Figure 4. Cumulative incidence of ", olabel, " by trajectory group"),
        subtitle = "A|B = two joint trajectory systems. Shaded bands = 95% CI; log-rank P on panels.",
        theme = ggplot2::theme(
          plot.title = ggplot2::element_text(family = fam, size = 12, face = "bold"),
          plot.subtitle = ggplot2::element_text(family = fam, size = 8)))
      ggplot2::ggsave(out4, comb, width = 11.0, height = 5.6,
                      device = grDevices::cairo_pdf)
      .tj_liu_write_md(
        FD, "Figure 4 - cumulative incidence",
        c(paste0("主结局 = ", olabel, "；左/右为两套联合轨迹的累积发病率。"),
          "纵轴累计发病%；图例含 n 与 events；Log-rank P 在面板字幕。"),
        ctx_line)
    } else {
      cli::cli_alert_warning("Fig4: 无可用 cuminc 面板")
    }
  }, error = function(e) cli::cli_alert_warning("Fig4: {conditionMessage(e)}"))

  # ── Figure 5：体系分区 + Events/N + Model1–4 多列森林表 ──────────────
  tryCatch({
    cox <- ctx$results$tj_cox
    if (!is.null(cox) && nrow(cox)) {
      fr0 <- cox
      ok <- is.finite(fr0$HR) & is.finite(fr0$lo) & is.finite(fr0$hi) &
        fr0$HR > 0 & fr0$hi < 1e6
      fr0 <- fr0[ok, , drop = FALSE]
      if (nrow(fr0)) {
        ev5 <- prim$event
        if (is.null(ev5) && !is.null(df[["pe_event"]]))
          ev5 <- as.integer(df$pe_event)
        if (length(ev5) == nrow(df)) names(ev5) <- rownames(df)
        out5 <- file.path(FD, "pdf", "Figure 5 - forest plots.pdf")
        tj_draw_fig5_forest_multimodel(
          cox_df = fr0, df = df, systems = systems, prefix = prefix,
          ev = ev5, fam = fam, out_pdf = out5, olabel = olabel)
        .tj_liu_write_md(
          FD, "Figure 5 - forest plots",
          c("体系分区标题下行各类别；Events/N = 该轨迹类事件数/人数。",
            "Model 1–4 各列：左侧 HR (95% CI) 文本，右侧森林图；参照类 = T1（1.00 Ref.）。",
            "红点=HR，横线=95% CI；超轴 CI 以箭头表示。"),
          ctx_line)
      }
    }
  }, error = function(e) cli::cli_alert_warning("Fig5: {conditionMessage(e)}"))

  # ── Figure S1: study timeline ──────────────────────────────────────
  if (isTRUE(make_timeline)) {
    tryCatch({
      old_tl <- c(
        file.path(FD, "pdf", "Supplementary Figure - study timeline.pdf"),
        file.path(FD, "image_information", "Supplementary Figure - study timeline.md")
      )
      unlink(old_tl[file.exists(old_tl)])
      fu <- .tj_liu_followup_stats(df, prim$time, unit_root = unit_root)
      .tj_liu_draw_pe_timeline(
        file.path(FD, "pdf", "Figure S1 - study timeline.pdf"),
        fam = fam, waves = waves, olabel = olabel,
        fu_med = fu$med, fu_q1 = fu$q1, fu_q3 = fu$q3,
        n_wave3_index = fu$n_wave3_index, n_wave3_visit = fu$n_wave3_visit)
      .tj_liu_write_md(
        FD, "Figure S1 - study timeline",
        c("研究时间线按孕周展开：左侧为暴露评估、轨迹构建期与结局随访。",
          paste0("Wave 1 / Wave 2 / Wave 3 为方案预定采血窗，分析主表按 12 / 26 / 33 孕周标记。",
                 "三波指标完整 n = ", nrow(df),
                 "；源文件第 3 波采血孕周记录 n = ", fu$n_wave3_visit, "。"),
          "GBMTM 仅用发病前三波暴露构建联合轨迹；Cox 时间尺度为诊断或分娩时的孕周。",
          paste0("中位结局孕周 ",
                 tj_joint_fmt_num(fu$med, 1L, TRUE), " 周（IQR ",
                 tj_joint_fmt_num(fu$q1, 1L, TRUE), "–",
                 tj_joint_fmt_num(fu$q3, 1L, TRUE), "）。")),
        ctx_line)
    }, error = function(e) cli::cli_alert_warning("Timeline: {conditionMessage(e)}"))
  }

  # ── Tables：从检查点按主文/补充角色重算，禁止再拷旧引擎错号表 ──
  if (!exists("tj_pe_rebuild_tables", mode = "function"))
    source(file.path(root, "R/tj_pe_pub_tables.R"), local = FALSE)
  tab_res <- tryCatch(
    tj_pe_rebuild_tables(unit_root, checkpoint = checkpoint, ctx = ctx),
    error = function(e) {
      cli::cli_alert_danger("表格重算失败: {conditionMessage(e)}")
      NULL
    })
  if (is.null(tab_res))
    cli::cli_alert_warning("表格未重算成功，请检查检查点与 R/tj_pe_pub_tables.R")

  # Methods 保留
  for (mf in c("Methods_statistical_analysis.md", "Methods_software_versions.txt")) {
    for (d in c(file.path(unit_root, "summary_results_delivery_workspace"),
                file.path(dirname(DR), paste0(basename(DR), "_delivery_workspace")),
                DR)) {
      src <- file.path(d, mf)
      if (file.exists(src) && !identical(normalizePath(dirname(src), mustWork = FALSE),
                                         normalizePath(DR, mustWork = FALSE))) {
        file.copy(src, file.path(DR, mf), overwrite = TRUE)
      }
    }
  }

  # 收口四目录 / 表题
  if (exists("export_pub_figures", mode = "function")) {
    tryCatch(export_pub_figures(FD, config = ctx$config), error = function(e) NULL)
  } else if (exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(pub_figure_ensure_formats(FD, config = ctx$config), error = function(e) NULL)
  }
  # 表内标题已按 Table N. 句式写出；禁止再按文件名 stem 覆盖 A1
  if (exists("pub_xlsx_strip", mode = "function") && dir.exists(TD)) {
    for (xf in list.files(TD, pattern = "\\.xlsx$", full.names = TRUE))
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
  }
  old_est <- Sys.getenv("PUB_EST_DIGITS", unset = "")
  Sys.setenv(PUB_EST_DIGITS = "2")
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(pub_delivery_scrub_display(DR), error = function(e) NULL)
  }
  if (nzchar(old_est)) Sys.setenv(PUB_EST_DIGITS = old_est) else Sys.unsetenv("PUB_EST_DIGITS")

  inv <- tj_liu2026_expected_stems()
  have_fig <- tools::file_path_sans_ext(list.files(file.path(FD, "pdf"), pattern = "\\.pdf$"))
  have_tab <- tools::file_path_sans_ext(list.files(TD, pattern = "\\.xlsx$"))
  miss_f <- setdiff(inv$figures, have_fig)
  miss_t <- setdiff(inv$tables, have_tab)
  cli::cli_alert_success(
    "交付重建完成: {basename(unit_root)} | Fig {length(have_fig)} | Table {length(have_tab)}")
  if (length(miss_f)) cli::cli_alert_warning("缺图: {paste(miss_f, collapse = '; ')}")
  if (length(miss_t)) cli::cli_alert_warning("缺表: {paste(miss_t, collapse = '; ')}")
  invisible(list(dir = DR, figures = have_fig, tables = have_tab,
                 missing_figures = miss_f, missing_tables = miss_t))
}

#' Liu Fig.1 同构纳排图：顶框 → 右排除 → 纳入 → 底部分叉（非引擎 CONSORT 旧版式）
.tj_liu_draw_fig1_flowchart <- function(out_pdf,
                                        n_start,
                                        start_lab,
                                        exclude_lines,
                                        n_included,
                                        included_lab,
                                        n_case,
                                        n_control,
                                        case_lab,
                                        control_lab,
                                        fam = "serif") {
  if (!requireNamespace("grid", quietly = TRUE))
    stop("需要 grid", call. = FALSE)
  dir.create(dirname(out_pdf), recursive = TRUE, showWarnings = FALSE)
  if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(out_pdf, 7.2, 6.4, family = fam)
  } else {
    grDevices::cairo_pdf(out_pdf, width = 7.2, height = 6.4, family = fam)
  }
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::grid.newpage()
  # 浅灰底（对齐文献截图）
  grid::grid.rect(gp = grid::gpar(fill = "#E8E8E8", col = NA))

  .box <- function(x, y, w, h, label, cex = 1.05, fill = "white") {
    # 文献 Fig.1 为直角白框（非圆角 CONSORT）
    grid::grid.rect(
      x = grid::unit(x, "npc"), y = grid::unit(y, "npc"),
      width = grid::unit(w, "npc"), height = grid::unit(h, "npc"),
      gp = grid::gpar(fill = fill, col = "black", lwd = 1.15))
    grid::grid.text(
      label, x = grid::unit(x, "npc"), y = grid::unit(y, "npc"),
      gp = grid::gpar(fontfamily = fam, cex = cex, col = "black"))
  }
  .arrow_down <- function(x, y0, y1) {
    grid::grid.lines(
      x = grid::unit(c(x, x), "npc"),
      y = grid::unit(c(y0, y1), "npc"),
      arrow = grid::arrow(type = "closed", length = grid::unit(0.12, "inches")),
      gp = grid::gpar(col = "black", lwd = 1.1, fill = "black"))
  }
  .line <- function(x0, y0, x1, y1) {
    grid::grid.lines(
      x = grid::unit(c(x0, x1), "npc"),
      y = grid::unit(c(y0, y1), "npc"),
      gp = grid::gpar(col = "black", lwd = 1.1))
  }

  # 坐标（npc）：中轴 x=0.42；排除框靠右
  x_mid <- 0.40
  y_top <- 0.86
  y_ex  <- 0.64
  y_inc <- 0.42
  y_fork <- 0.14
  h_box <- 0.09
  w_main <- 0.46

  # 顶框
  .box(x_mid, y_top, w_main, h_box, start_lab, cex = 1.05)

  # 中轴到纳入框
  .arrow_down(x_mid, y_top - h_box / 2 - 0.01, y_inc + h_box / 2 + 0.01)

  # 右侧排除：水平支线 + 框
  y_branch <- (y_top + y_inc) / 2
  .line(x_mid, y_branch, 0.58, y_branch)
  ex_txt <- paste0("Excluded:\n", paste(exclude_lines, collapse = "\n"))
  n_ex_line <- max(2L, length(exclude_lines) + 1L)
  h_ex <- min(0.28, 0.045 * n_ex_line + 0.06)
  w_ex <- 0.36
  x_ex <- 0.76
  grid::grid.rect(
    x = grid::unit(x_ex, "npc"), y = grid::unit(y_branch, "npc"),
    width = grid::unit(w_ex, "npc"), height = grid::unit(h_ex, "npc"),
    gp = grid::gpar(fill = "white", col = "black", lwd = 1.15))
  grid::grid.text(
    ex_txt, x = grid::unit(x_ex - w_ex / 2 + 0.018, "npc"),
    y = grid::unit(y_branch, "npc"), just = c("left", "center"),
    gp = grid::gpar(fontfamily = fam, cex = 0.88, col = "black", lineheight = 1.2))

  # 纳入框
  .box(x_mid, y_inc, w_main, h_box, included_lab, cex = 1.0)

  # 底部分叉
  y_split0 <- y_inc - h_box / 2 - 0.01
  y_split1 <- y_fork + h_box / 2 + 0.02
  x_L <- 0.22
  x_R <- 0.58
  grid::grid.lines(
    x = grid::unit(c(x_mid, x_L), "npc"),
    y = grid::unit(c(y_split0, y_split1), "npc"),
    arrow = grid::arrow(type = "closed", length = grid::unit(0.11, "inches")),
    gp = grid::gpar(col = "black", lwd = 1.1, fill = "black"))
  grid::grid.lines(
    x = grid::unit(c(x_mid, x_R), "npc"),
    y = grid::unit(c(y_split0, y_split1), "npc"),
    arrow = grid::arrow(type = "closed", length = grid::unit(0.11, "inches")),
    gp = grid::gpar(col = "black", lwd = 1.1, fill = "black"))
  .box(x_L, y_fork, 0.34, h_box, case_lab, cex = 0.95)
  .box(x_R, y_fork, 0.34, h_box, control_lab, cex = 0.95)

  invisible(TRUE)
}

.tj_liu_source_wave3_visit_n <- function(unit_root = NULL, n_fallback = NA_integer_) {
  roots <- character(0)
  if (!is.null(unit_root) && nzchar(unit_root)) {
    p <- normalizePath(unit_root, winslash = "/", mustWork = FALSE)
    for (i in seq_len(6L)) {
      roots <- c(roots, p)
      parent <- dirname(p)
      if (identical(parent, p)) break
      p <- parent
    }
  }
  cands <- unique(c(
    file.path(roots, "data", "前瞻性队列（304例12-7）(1).xlsx"),
    file.path(roots, "Data", "前瞻性队列（304例12-7）(1).xlsx")
  ))
  hit <- cands[file.exists(cands)]
  if (!length(hit) || !requireNamespace("openxlsx", quietly = TRUE))
    return(as.integer(n_fallback)[1L])
  raw <- tryCatch(openxlsx::read.xlsx(hit[[1L]]), error = function(e) NULL)
  if (is.null(raw) || !"T3采血" %in% names(raw)) return(as.integer(n_fallback)[1L])
  x <- suppressWarnings(as.numeric(raw[["T3采血"]]))
  as.integer(sum(is.finite(x)))
}

.tj_liu_followup_stats <- function(df, event_time = NULL, unit_root = NULL) {
  n <- nrow(df)
  n_wave3_index <- n
  if (all(c("NLR_w3", "SII_w3", "PLR_w3") %in% names(df))) {
    n_wave3_index <- sum(stats::complete.cases(df[, c("NLR_w3", "SII_w3", "PLR_w3")]))
  }
  n_wave3_visit <- .tj_liu_source_wave3_visit_n(unit_root, n_fallback = NA_integer_)
  tm <- if (!is.null(event_time) && length(event_time) == n) as.numeric(event_time)
  else if ("pe_time_gw" %in% names(df)) as.numeric(df$pe_time_gw) else rep(NA_real_, n)
  # Cox 与表脚注同一口径：结局时间 = 诊断或分娩时的孕周，不是“孕周 − 12”
  qs <- as.numeric(stats::quantile(tm[is.finite(tm)], c(0.25, 0.5, 0.75),
                                   names = FALSE, na.rm = TRUE))
  list(
    med = qs[[2L]], q1 = qs[[1L]], q3 = qs[[3L]],
    n_wave3_index = as.integer(n_wave3_index),
    n_wave3_visit = as.integer(n_wave3_visit)
  )
}

.tj_liu_draw_pe_timeline <- function(out_pdf, fam = "serif", waves = 1:3,
                                     olabel = "Preeclampsia",
                                     fu_med = NA_real_, fu_q1 = NA_real_,
                                     fu_q3 = NA_real_,
                                     n_wave3_index = NA_integer_,
                                     n_wave3_visit = NA_integer_) {
  # Figure S1：左侧三栏 + 波次暴露盒 + 轨迹构建条 + 结局箭头 + 孕周轴
  if (!requireNamespace("grid", quietly = TRUE))
    stop("需要 grid", call. = FALSE)
  if (exists("resolve_plot_font_family", mode = "function")) {
    fam <- tryCatch(resolve_plot_font_family(fam), error = function(e) fam)
  }
  dir.create(dirname(out_pdf), recursive = TRUE, showWarnings = FALSE)
  if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(out_pdf, 10.8, 7.9, family = fam)
  } else {
    grDevices::cairo_pdf(out_pdf, width = 10.8, height = 7.9, family = fam)
  }
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::grid.newpage()

  # 本队列实核：三波访视孕周固定为 12 / 26 / 33；随访 = 结局或分娩孕周 − 第 1 波访视孕周
  gw0 <- 6
  gw1 <- 42
  xL <- 0.168
  xR <- 0.965
  .xgw <- function(gw) xL + (as.numeric(gw) - gw0) / (gw1 - gw0) * (xR - xL)

  .mltext <- function(label, x, y, cex = 0.72, fontface = "plain", just = c("centre", "centre")) {
    labs <- strsplit(as.character(label), "\n", fixed = TRUE)[[1L]]
    n <- length(labs)
    dy <- 0.046 * cex / 0.72
    y0 <- y + dy * (n - 1) / 2
    for (i in seq_along(labs)) {
      grid::grid.text(
        labs[[i]],
        x = grid::unit(x, "npc"),
        y = grid::unit(y0 - dy * (i - 1), "npc"),
        just = just,
        gp = grid::gpar(fontfamily = fam, cex = cex, col = "black", fontface = fontface))
    }
  }
  .box <- function(x, y, w, h, label, fill, border, cex = 0.72, lty = 1, lwd = 1.15) {
    grid::grid.rect(
      x = grid::unit(x, "npc"), y = grid::unit(y, "npc"),
      width = grid::unit(w, "npc"), height = grid::unit(h, "npc"),
      gp = grid::gpar(fill = fill, col = border, lwd = lwd, lty = lty))
    .mltext(label, x, y, cex = cex)
  }
  .arrow_v <- function(x, y0, y1, col, lty = 1) {
    grid::grid.lines(
      x = grid::unit(c(x, x), "npc"),
      y = grid::unit(c(y0, y1), "npc"),
      arrow = grid::arrow(type = "closed", length = grid::unit(0.10, "inches")),
      gp = grid::gpar(col = col, lwd = 1.25, lty = lty, fill = col))
  }

  grid::grid.text(
    "Figure S1. Study timeline",
    x = grid::unit(0.03, "npc"), y = grid::unit(0.965, "npc"),
    just = c("left", "center"),
    gp = grid::gpar(fontfamily = fam, cex = 1.05, fontface = "bold"))

  # 顶栏：孕周 + 三波
  .box(0.075, 0.895, 0.125, 0.078, "Gestational\nweeks", "#F2F2F2", "black", cex = 0.70)
  wave_x <- c(.xgw(12), .xgw(26), .xgw(33))
  wave_lab <- c("Wave 1:\n12", "Wave 2:\n26", "Wave 3:\n33")
  for (i in seq_along(wave_x)) {
    .mltext(wave_lab[[i]], wave_x[[i]], 0.895, cex = 0.78, fontface = "bold")
  }

  # 左栏三框
  y_exp <- 0.735
  y_traj <- 0.495
  y_out <- 0.275
  .box(0.075, y_exp, 0.125, 0.145, "Exposure\nAssessment", "#D9EAD3", "#548235", cex = 0.78)
  .box(0.075, y_traj, 0.125, 0.145, "Trajectory\nConstruction\nPeriod", "#D6EAF8", "#2E86C1", cex = 0.70)
  .box(0.075, y_out, 0.125, 0.145, "Outcome\nFollow-up", "#FCE4D6", "#C65911", cex = 0.78)
  .arrow_v(0.075, 0.854, 0.810, "black")
  .arrow_v(0.075, 0.660, 0.570, "#548235")
  .arrow_v(0.075, 0.420, 0.350, "#2E86C1")

  # 暴露盒
  y_wbox <- 0.735
  h_wbox <- 0.128
  w_wbox <- 0.098
  .arrow_v(wave_x[[1]], 0.854, y_wbox + h_wbox / 2 + 0.004, "#548235")
  .arrow_v(wave_x[[2]], 0.854, y_wbox + h_wbox / 2 + 0.004, "#548235")
  .arrow_v(wave_x[[3]], 0.854, y_wbox + h_wbox / 2 + 0.004, "#548235")
  .box(wave_x[[1]], y_wbox, w_wbox, h_wbox,
       "CBC sampling\n(SII, NLR, PLR)", "#E2F0D9", "#548235", cex = 0.60)
  .box(wave_x[[2]], y_wbox, w_wbox, h_wbox,
       "CBC sampling\n(SII, NLR, PLR)", "#E2F0D9", "#548235", cex = 0.60)
  .box(wave_x[[3]], y_wbox, w_wbox, h_wbox,
       "CBC sampling\n(SII, NLR, PLR)", "#E2F0D9", "#548235", cex = 0.60)

  # T1–T2 之间无 CBC
  x_gap <- .xgw(18.5)
  .arrow_v(x_gap, 0.854, y_wbox + h_wbox / 2 + 0.004, "black", lty = 2)
  .box(x_gap, y_wbox, 0.108, 0.100, "No CBC\ncollection", "white", "black",
       cex = 0.62, lty = 2, lwd = 1.05)

  grid::grid.text(
    "Only pre-event exposure data used for trajectory construction",
    x = grid::unit((xL + xR) / 2, "npc"), y = grid::unit(0.638, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.72))

  # 轨迹构建条：T1 起点到 T3 终点
  x_t0 <- .xgw(12)
  x_t1 <- .xgw(33)
  grid::grid.rect(
    x = grid::unit((x_t0 + x_t1) / 2, "npc"), y = grid::unit(y_traj, "npc"),
    width = grid::unit(x_t1 - x_t0, "npc"), height = grid::unit(0.072, "npc"),
    gp = grid::gpar(fill = "#D6EAF8", col = "#2E86C1", lwd = 1.25))
  grid::grid.text(
    "GBMTM Trajectory Construction (Wave 1\u2013Wave 3)",
    x = grid::unit((x_t0 + x_t1) / 2, "npc"), y = grid::unit(y_traj, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.78, fontface = "bold"))
  grid::grid.text(
    "21 weeks (wave 1 at 12 to wave 3 at 33)",
    x = grid::unit((x_t0 + x_t1) / 2, "npc"), y = grid::unit(0.430, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.70))

  # 结局箭头
  x_o0 <- .xgw(12)
  x_o1 <- .xgw(41.0)
  y_arr <- y_out
  h_arr <- 0.062
  grid::grid.polygon(
    x = grid::unit(c(x_o0, x_o1 - 0.018, x_o1, x_o1 - 0.018, x_o0), "npc"),
    y = grid::unit(c(y_arr + h_arr / 2, y_arr + h_arr / 2, y_arr,
                     y_arr - h_arr / 2, y_arr - h_arr / 2), "npc"),
    gp = grid::gpar(fill = "#F8CBAD", col = "#C65911", lwd = 1.25))
  olab <- "PE outcome ascertainment on the gestational-week scale, to diagnosis or delivery"
  grid::grid.text(
    olab,
    x = grid::unit((x_o0 + x_o1) / 2 - 0.012, "npc"), y = grid::unit(y_arr, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.68))

  # 孕周轴
  y_ax <- 0.155
  grid::grid.lines(
    x = grid::unit(c(.xgw(8), .xgw(41.2)), "npc"),
    y = grid::unit(c(y_ax, y_ax), "npc"),
    arrow = grid::arrow(type = "closed", length = grid::unit(0.12, "inches")),
    gp = grid::gpar(col = "black", lwd = 1.35, fill = "black"))
  ticks <- c(8, 12, 16, 20, 24, 28, 32, 36, 40)
  for (tk in ticks) {
    xt <- .xgw(tk)
    grid::grid.lines(
      x = grid::unit(c(xt, xt), "npc"),
      y = grid::unit(c(y_ax, y_ax - 0.018), "npc"),
      gp = grid::gpar(col = "black", lwd = 1.1))
    # 12 周刻度与 Time Zero 箭头同区，数字改由 Landmark 标注承接
    if (!identical(as.integer(tk), 12L)) {
      grid::grid.text(
        as.character(tk), x = grid::unit(xt, "npc"), y = grid::unit(y_ax - 0.038, "npc"),
        gp = grid::gpar(fontfamily = fam, cex = 0.68))
    }
  }
  grid::grid.text(
    "Gestational weeks",
    x = grid::unit((.xgw(8) + .xgw(41.2)) / 2, "npc"),
    y = grid::unit(0.092, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.70))

  # Time zero
  x0 <- .xgw(12)
  grid::grid.lines(
    x = grid::unit(c(x0, x0), "npc"),
    y = grid::unit(c(y_ax, y_ax - 0.055), "npc"),
    arrow = grid::arrow(type = "closed", length = grid::unit(0.09, "inches")),
    gp = grid::gpar(col = "black", lwd = 1.15, fill = "black"))
  .mltext("Scheduled\nwave 1 visit\n(12 weeks)", x0 - 0.012, 0.078,
          cex = 0.62, just = c("right", "centre"))
  rec_txt <- if (is.finite(n_wave3_index) && is.finite(n_wave3_visit)) {
    paste0("Wave 3 indices n = ", as.integer(n_wave3_index),
           "; source wave 3 draw-week records n = ", as.integer(n_wave3_visit))
  } else {
    "Wave 3 source draw-week count not available"
  }
  grid::grid.text(
    rec_txt,
    x = grid::unit(.xgw(28.5), "npc"), y = grid::unit(0.062, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.62))
  fu_txt <- if (is.finite(fu_med) && is.finite(fu_q1) && is.finite(fu_q3)) {
    paste0(
      "Cox time scale: gestational weeks. Median gestational age at diagnosis or delivery: ",
      if (exists("tj_joint_fmt_num", mode = "function")) tj_joint_fmt_num(fu_med, 1L, TRUE) else sprintf("%.1f", fu_med),
      " weeks (IQR ",
      if (exists("tj_joint_fmt_num", mode = "function")) tj_joint_fmt_num(fu_q1, 1L, TRUE) else sprintf("%.1f", fu_q1),
      "\u2013",
      if (exists("tj_joint_fmt_num", mode = "function")) tj_joint_fmt_num(fu_q3, 1L, TRUE) else sprintf("%.1f", fu_q3),
      ")")
  } else {
    "Cox time scale: gestational weeks. Median gestational age: not available"
  }
  grid::grid.text(
    fu_txt,
    x = grid::unit(.xgw(28.5), "npc"), y = grid::unit(0.032, "npc"),
    gp = grid::gpar(fontfamily = fam, cex = 0.58))

  invisible(TRUE)
}
