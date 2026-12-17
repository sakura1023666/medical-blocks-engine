###############################################################################
# tj_liu2026_delivery_align.R
# 将联合轨迹 summary_results 收成 Liu et al. Cardiovasc Diabetol 2026;25:207
# 同号同角色（主文 Fig1–5 / Table1–3 + ST1–8 + 时间线）。
#
# 文献清单（勿改角色）：
#   Fig1 纳排 | Fig2 ridge(A–C) | Fig3 选型A/B+轨迹C/D | Fig4 累积发病左右 |
#   Fig5 森林 | Table1 按结局 | Table2/3 按两套轨迹类基线 |
#   ST1 纳入排除 | ST2 缺失 | ST3 逐波描述 | ST4 选型IC | ST5 详细Cox |
#   ST6 亚组 | ST7 敏感性 | ST8 判别 | MOESM2 研究时间线
###############################################################################

tj_liu2026_expected_stems <- function() {
  list(
    figures = c(
      "Figure 1 - flowchart",
      "Figure 2 - ridge densities",
      "Figure 3 - model selection and joint trajectories",
      "Figure 4 - cumulative incidence",
      "Figure 5 - forest plots",
      "Supplementary Figure - study timeline"
    ),
    tables = c(
      "Table 1 - baseline characteristics by outcome",
      "Table 2 - baseline by trajectory class system 1",
      "Table 3 - baseline by trajectory class system 2",
      "Table S1 - included versus excluded participants",
      "Table S2 - missing data proportions",
      "Table S3 - index descriptive statistics by wave",
      "Table S4 - model fit indices",
      "Table S5 - detailed Cox proportional hazards",
      "Table S6 - subgroup analysis with interaction P",
      "Table S7 - sensitivity analyses",
      "Table S8 - discriminative performance"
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
    source(file.path(root, "R/literature_trajectory_joint_pub.R"), local = FALSE)
    source(file.path(root, "R/attrition_log.R"), local = FALSE)
    source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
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
  km_scale <- tolower(as.character(pub$km_time_scale %||% "wave")[1L])
  if (!km_scale %in% c("raw", "wave")) km_scale <- "wave"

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
      ex_lines <- "0 No additional exclusions after enrollment"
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
  .tj_liu_write_md(
    FD, "Figure 1 - flowchart",
    c("纳排图：顶框起点 → 右侧 Excluded 分项 → 纳入框 → 底部分叉（有/无结局）。",
      paste0("分析集 N = ", nrow(df), "；", olabel, " = ",
             sum(as.integer(prim$event %||% 0L) == 1L, na.rm = TRUE))),
    ctx_line)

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
        show_legend = TRUE)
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
                      comb, width = max(10, 3.6 * length(pans)), height = 4.2,
                      device = grDevices::cairo_pdf)
      .tj_liu_write_md(
        FD, "Figure 2 - ridge densities",
        c("蓝填充 ridge；红菱形=Mean；黑竖线=Median。",
          paste0("指标: ", paste(vapply(inds_all, .tj_liu_tdisp, character(1)),
                                 collapse = ", ")),
          "Mean/Median 按各波完整病例原始尺度计算，与 Table S3 同源。"),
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
                               fam = fam, wave_suffix = wave_sfx, lab = lab)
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
            "(AvePP\u2265", avepp_min, ", min class \u2265", round(100 * min_prop_floor),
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
          time_scale = km_scale, n_waves = length(waves))
      } else {
        g <- tj_panel_cuminc(
          df, paste0(prefix, sys), ev4, tm4,
          out = NULL, fam = fam,
          lab = paste0(LETTERS[[i]], "  ", .tj_liu_tdisp(sys)),
          time_scale = km_scale, n_waves = length(waves))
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

  # ── Supplementary Figure: study timeline（对标 MOESM2）──────────────
  if (isTRUE(make_timeline)) {
    tryCatch({
      .tj_liu_draw_pe_timeline(
        file.path(FD, "pdf", "Supplementary Figure - study timeline.pdf"),
        fam = fam, waves = waves, olabel = olabel)
      .tj_liu_write_md(
        FD, "Supplementary Figure - study timeline",
        c("研究时间线：T1/T2/T3 采血构建 GBMTM；随访至子痫前期或分娩。"),
        ctx_line)
    }, error = function(e) cli::cli_alert_warning("Timeline: {conditionMessage(e)}"))
  }

  # ── Tables：从 staging / step 目录重映射为文献 ST/主表编号 ──────────
  src_dirs <- unique(c(
    staging,
    file.path(unit_root, "summary_results_delivery_workspace", "Tables"),
    list.files(unit_root, pattern = "step0[89]_tj_", full.names = TRUE),
    file.path(unit_root, "Tables")
  ))

  .find_src <- function(patterns) {
    for (d in c(staging, src_dirs, TD)) {
      if (!dir.exists(d)) next
      files <- list.files(d, pattern = "\\.xlsx$", full.names = TRUE, recursive = TRUE)
      for (pat in patterns) {
        hit <- files[grepl(pat, basename(files), ignore.case = TRUE)]
        if (length(hit)) return(hit[[1L]])
      }
    }
    NULL
  }
  .copy_as <- function(src, dest_bn, a1_title = NULL) {
    if (is.null(src) || !file.exists(src)) return(FALSE)
    dest <- file.path(TD, dest_bn)
    file.copy(src, dest, overwrite = TRUE)
    # 悬空 drawing 会导致后续 edit 失败；先 strip 再写 A1
    if (exists("pub_xlsx_strip", mode = "function")) {
      tryCatch(pub_xlsx_strip(dest), error = function(e) NULL)
    }
    if (!is.null(a1_title) && exists("pub_xlsx_edit_cells", mode = "function")) {
      tryCatch(
        pub_xlsx_edit_cells(dest, data.frame(row = 1L, col = 1L, value = a1_title,
                                             stringsAsFactors = FALSE)),
        error = function(e) {
          # 兜底：sharedStrings 外科改第一格可见标题
          if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
            tryCatch(pub_sync_xlsx_a1_titles_to_filenames(dirname(dest)),
                     error = function(e2) NULL)
          }
          NULL
        })
    }
    TRUE
  }

  # Table 1 by outcome
  .copy_as(.find_src(c("Table 1 - baseline characteristics by")),
           "Table 1 - baseline characteristics by outcome.xlsx",
           paste0("Table 1. Baseline characteristics of the study population stratified by ",
                  olabel, " status"))

  # Table 2 / 3 = S-class baselines for sys1 / sys2
  sc1 <- .find_src(c(paste0("S-class.*", .tj_liu_dfname(sys1)),
                     paste0("trajectory class - ", .tj_liu_dfname(sys1))))
  if (is.null(sc1))
    sc1 <- .find_src("S-class - baseline by trajectory class")
  sc_all <- list.files(c(staging, src_dirs), pattern = "S-class.*\\.xlsx$",
                       full.names = TRUE, recursive = TRUE)
  sc_all <- unique(sc_all)
  if (length(sc_all) >= 1L) {
    # 按体系名匹配
    hit1 <- sc_all[grepl(.tj_liu_dfname(sys1), basename(sc_all), ignore.case = TRUE)]
    hit2 <- if (!is.na(sys2))
      sc_all[grepl(.tj_liu_dfname(sys2), basename(sc_all), ignore.case = TRUE)] else character(0)
    if (!length(hit1) && length(sc_all)) hit1 <- sc_all[[1L]]
    if (!length(hit2) && length(sc_all) >= 2L) hit2 <- sc_all[[2L]]
    .copy_as(if (length(hit1)) hit1[[1L]] else NULL,
             "Table 2 - baseline by trajectory class system 1.xlsx",
             paste0("Table 2. Baseline characteristics stratified by ",
                    .tj_liu_tdisp(sys1), " joint trajectory groups"))
    .copy_as(if (length(hit2)) hit2[[1L]] else NULL,
             "Table 3 - baseline by trajectory class system 2.xlsx",
             paste0("Table 3. Baseline characteristics stratified by ",
                    if (!is.na(sys2)) .tj_liu_tdisp(sys2) else "system 2",
                    " joint trajectory groups"))
  }

  .copy_as(.find_src(c("Table S6 - included", "included versus excluded")),
           "Table S1 - included versus excluded participants.xlsx",
           "Table S1. Comparison of baseline characteristics between participants included in and excluded from the analytic sample")
  .copy_as(.find_src(c("Table S3 - missing", "missing data proportions")),
           "Table S2 - missing data proportions.xlsx",
           "Table S2. Proportion of missing data for baseline covariates in the analytic sample")
  .copy_as(.find_src(c("Table S4 - index descriptive", "descriptive statistics by wave")),
           "Table S3 - index descriptive statistics by wave.xlsx",
           "Table S3. Descriptive statistics of longitudinal indices by wave")
  .copy_as(.find_src(c("Table S7 - model fit", "model fit indices across")),
           "Table S4 - model fit indices.xlsx",
           "Table S4. Model fit indices for group-based multi-trajectory modeling across K = 2-6")
  .copy_as(.find_src(c("Table 2 - Cox", "Cox models by class")),
           "Table S5 - detailed Cox proportional hazards.xlsx",
           paste0("Table S5. Detailed Cox proportional hazards results for trajectory groups and incident ",
                  olabel))
  .copy_as(.find_src(c("Table 3 - subgroup", "subgroup hazard")),
           "Table S6 - subgroup analysis with interaction P.xlsx",
           "Table S6. Subgroup analysis with interaction P values for trajectory groups and incident outcome")
  # 文献 ST7 = 敏感性主表（含 Fine–Gray 等口径写在 Methods/敏感性行）；交付仅一件，无 S7b
  .copy_as(.find_src(c("Table S1 - sensitivity analyses", "sensitivity analyses-Prospective")),
           "Table S7 - sensitivity analyses.xlsx",
           "Table S7. Sensitivity analysis results for trajectory groups and incident outcome")
  unlink(list.files(TD, pattern = "(?i)S7b|Fine-Gray", full.names = TRUE))
  .copy_as(.find_src(c("Table S5 - discriminative performance", "discriminative performance")),
           "Table S8 - discriminative performance.xlsx",
           "Table S8. Comparison of discriminative performance between the two joint trajectory approaches")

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
  if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    tryCatch(pub_sync_xlsx_a1_titles_to_filenames(TD), error = function(e) NULL)
  }
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(pub_delivery_scrub_display(DR), error = function(e) NULL)
  }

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

.tj_liu_draw_pe_timeline <- function(out_pdf, fam = "serif", waves = 1:3,
                                     olabel = "Preeclampsia") {
  # 简化时间线：T1/T2/T3 暴露 → 随访至结局（对标 MOESM2 结构，非 ELSA 年号）
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(invisible(FALSE))
  wlab <- paste0("T", waves)
  d <- data.frame(
    x = waves, lab = wlab,
    kind = "Exposure (CBC indices)",
    stringsAsFactors = FALSE
  )
  g <- ggplot2::ggplot() +
    ggplot2::annotate("segment", x = min(waves) - 0.3, xend = max(waves) + 1.2,
                      y = 0, yend = 0, linewidth = 1.1) +
    ggplot2::geom_point(data = d, ggplot2::aes(x = x, y = 0),
                        size = 4, colour = "#2E7D32") +
    ggplot2::geom_text(data = d, ggplot2::aes(x = x, y = 0.18, label = lab),
                       family = fam, size = 3.5, fontface = "bold") +
    ggplot2::annotate("label", x = mean(waves), y = 0.55,
                      label = "GBMTM joint trajectories\n(SII / NLR / PLR at T1–T3)",
                      family = fam, size = 3.2, fill = "#E3F2FD") +
    ggplot2::annotate("segment", x = min(waves), xend = max(waves) + 1.0,
                      y = -0.35, yend = -0.35, colour = "#E65100", linewidth = 3,
                      arrow = ggplot2::arrow(length = grid::unit(0.15, "inches"))) +
    ggplot2::annotate("text", x = mean(c(min(waves), max(waves) + 1)), y = -0.55,
                      label = paste0("Outcome ascertainment: incident ", olabel,
                                     " (gestational-week scale)"),
                      family = fam, size = 3.1, colour = "#E65100") +
    ggplot2::annotate("text", x = min(waves) - 0.15, y = -0.12,
                      label = "Landmark: enrolment\n(analytic N)",
                      family = fam, size = 2.8, hjust = 1) +
    ggplot2::lims(x = c(min(waves) - 0.8, max(waves) + 1.4), y = c(-0.8, 0.9)) +
    ggplot2::labs(
      title = "Supplementary Figure. Study timeline",
      subtitle = "Exposure waves T1–T3 for GBMTM; outcome follow-up to delivery") +
    ggplot2::theme_void(base_family = fam) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", size = 12, hjust = 0),
      plot.subtitle = ggplot2::element_text(size = 9, hjust = 0),
      plot.margin = ggplot2::margin(12, 12, 12, 12))
  ggplot2::ggsave(out_pdf, g, width = 9.5, height = 4.2, device = grDevices::cairo_pdf)
  invisible(TRUE)
}
