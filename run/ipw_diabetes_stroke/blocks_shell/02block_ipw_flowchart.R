###############################################################################
#  ipw_diabetes_flowchart — IPW 糖尿病队列 CONSORT 流程图（对应文献 Figure 1）
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data   = ctx$data$imputed %||% ctx$data$cleaned
#  require_results = ctx$results$ipw_diabetes_exposure（可选，来自 01block_ipw_diabetes_exposure）
#
#  ipw_diabetes = list(               # 与 01block_ipw_diabetes_exposure 共用
#    exposure_var = "Diabetes_HbA1c",
#    time_var     = "surv_time_28d",  # NULL → ctx$config$survival$time_var
#    event_var    = "surv_event_28d"  # NULL → ctx$config$survival$event_var
#  )
#  ipw_diabetes_flowchart = list(
#    cohort_label     = "Patients with ischemic stroke in MIMIC baseline cohort",
#    figure_number    = 1,            # 固定 Figure 1（CONSORT 流程图）
#    figure_caption   = "Flowchart of patient selection (IPW diabetes cohort)",
#    table_filename   = "Table_IPW_Flowchart_Counts.csv",  # 固定名，不占发表表序号
#    pause_enable        = TRUE,
#    pause_on_no_output  = TRUE
#  )
#
#  register_block: "ipw_diabetes_flowchart"
#  典型位置: iptw_balance → iptw_association → ipw_diabetes_flowchart
#
#  读: ctx$data$imputed %||% ctx$data$cleaned（当前分析集）
#      ctx$results$ipw_diabetes_exposure（暴露派生阶段的队列规模，若存在则优先使用）
#  写: ctx$results$ipw_diabetes_flowchart
#
#  产出:
#    - [main_figure] Figure_1_Flowchart  → pub_figure_filepath_at（固定 Fig.1）+ 基础绘图设备导出 PDF
#    - [固定名]      Table_IPW_Flowchart_Counts.csv → 逐步计数明细（不占发表表序号）
#
#  说明: analysis_exclusion 会在本块之前删除原始 HbA1c 等疾病列（保留派生的
#  Diabetes_HbA1c），因此本块的“HbA1c 相关”计数以 01block_ipw_diabetes_exposure
#  写入 ctx$results$ipw_diabetes_exposure 的快照为准；若该结果不存在，则退化为
#  仅基于当前数据的结局非缺失 / 最终分析集两步计数（原文未明确说明的中间步骤不编造）。
#
#  pause: config$ipw_diabetes_flowchart$pause_enable
###############################################################################

.if02_should_pause <- function(bl_cfg, key, default = TRUE) {
  if (!is.null(bl_cfg$pause_enable) && !isTRUE(bl_cfg$pause_enable)) return(FALSE)
  isTRUE(bl_cfg[[key]] %||% default)
}

.if02_pause <- function(ctx, reason, suggestion, data_snapshot = NULL) {
  snap <- if (is.data.frame(data_snapshot)) utils::head(data_snapshot, 5L) else {
    data.frame(note = "no snapshot")
  }
  ctx$results$pause_point <- list(
    block = "ipw_diabetes_flowchart",
    reason = reason,
    suggestion = suggestion,
    data_snapshot = snap
  )
  stop(
    "PAUSE_FOR_USER_DECISION: ipw_diabetes_flowchart halted. See ctx$results$pause_point. / ",
    "流程图统计异常，请查看 ctx$results$pause_point 并指示下一步操作。",
    call. = FALSE
  )
}

# CONSORT 按 counts 行序逐步画：include / exclude 交错 → Analyzed → 底部分叉
# 真实链示例：全 PE → Excluded(非D/E) → Guideline D/E → Excluded(结局缺失) → Analyzed → 暴露分叉
.if02_draw_flowchart <- function(steps, outfile, title = "Figure 1. CONSORT diagram",
                                 show_title = TRUE) {
  dir.create(dirname(outfile), recursive = TRUE, showWarnings = FALSE)
  steps <- as.data.frame(steps, stringsAsFactors = FALSE)
  stopifnot(all(c("kind", "label", "n") %in% names(steps)))
  main <- steps[steps$kind %in% c("include", "exclude"), , drop = FALSE]
  outc <- steps[steps$kind == "outcome", , drop = FALSE]
  has_fork <- nrow(outc) >= 2L
  if (!nrow(main)) stop(".if02_draw_flowchart: no include/exclude steps", call. = FALSE)

  .wrap <- function(lab, width = 44L) paste(strwrap(as.character(lab)[1L], width = width), collapse = "\n")
  .fmt_n <- function(n) format(as.integer(n), big.mark = ",")
  .n_lines <- function(txt) length(strsplit(as.character(txt), "\n", fixed = TRUE)[[1L]])
  .hw_for_text <- function(txt, cex = 0.7, min_hw = 0.16, max_hw = 0.36) {
    lines <- strsplit(as.character(txt), "\n", fixed = TRUE)[[1L]]
    nch <- max(nchar(lines), 1L, na.rm = TRUE)
    hw <- (nch * 0.0092 * (cex / 0.70)) / 2 + 0.022
    max(min_hw, min(max_hw, hw))
  }

  # Pre-build box texts in row order (skip exclude with n<=0)
  boxes <- list()
  for (i in seq_len(nrow(main))) {
    kind <- as.character(main$kind[[i]])[1L]
    lab <- as.character(main$label[[i]])[1L]
    n <- as.integer(main$n[[i]])[1L]
    if (identical(kind, "exclude")) {
      if (!is.finite(n) || n <= 0L) next
      txt <- .wrap(sprintf("Excluded (N = %s): %s", .fmt_n(n), lab), 42L)
      boxes[[length(boxes) + 1L]] <- list(kind = "exclude", txt = txt, cex = 0.62)
    } else {
      if (grepl("\\([Nn]\\s*=", lab)) {
        txt <- .wrap(lab, 44L)
      } else if (grepl("(?i)^analyzed$", lab)) {
        txt <- sprintf("Analyzed (N = %s)", .fmt_n(n))
      } else {
        txt <- paste0(.wrap(lab, 44L), "\n(N = ", .fmt_n(n), ")")
      }
      boxes[[length(boxes) + 1L]] <- list(kind = "include", txt = txt, cex = 0.68)
    }
  }
  if (!length(boxes)) stop(".if02_draw_flowchart: no drawable boxes", call. = FALSE)

  hs <- vapply(boxes, function(b) {
    max(0.028, 0.014 * .n_lines(b$txt) + 0.012)
  }, numeric(1))
  gap <- 0.032
  fork_gap <- 0.048
  fork_h <- if (has_fork) 0.040 else 0
  top_pad <- if (isTRUE(show_title) && nzchar(as.character(title)[1L])) 0.05 else 0.012
  bot_pad <- 0.018
  # Vertical span of main boxes + connectors + optional fork (npc units)
  span_main <- sum(2 * hs) + gap * max(0L, length(hs) - 1L)
  span_fork <- if (has_fork) fork_gap + 2 * fork_h else 0
  span <- span_main + span_fork
  # Crop ylim to content so bottom whitespace is only bot_pad (not half a page)
  y_hi <- 1
  y_lo <- 1 - top_pad - span - bot_pad
  pdf_w <- 6.2
  # Page height ∝ used span (inches); small margins only
  pdf_h <- 0.42 + span * 7.0
  pdf_h <- max(4.0, min(pdf_h, 8.2))

  grDevices::pdf(outfile, width = pdf_w, height = pdf_h, useDingbats = FALSE)
  on.exit(grDevices::dev.off(), add = TRUE)
  top_mar <- if (isTRUE(show_title) && nzchar(as.character(title)[1L])) 1.4 else 0.22
  op <- graphics::par(mar = c(0.12, 0.35, top_mar, 0.35), family = "serif", xpd = NA)
  on.exit(graphics::par(op), add = TRUE)
  graphics::plot.new()
  graphics::plot.window(xlim = c(0, 1), ylim = c(y_lo, y_hi))
  if (isTRUE(show_title) && nzchar(as.character(title)[1L])) {
    graphics::title(main = title, cex.main = 0.88, font.main = 1)
  }

  xc <- 0.50
  .box <- function(yc, h, txt, cex = 0.78, lwd = 1.0) {
    hw <- .hw_for_text(txt, cex = cex)
    graphics::rect(xc - hw, yc - h, xc + hw, yc + h, border = "black", lwd = lwd, col = "white")
    graphics::text(xc, yc, txt, cex = cex)
  }
  .connect_v <- function(y0, y1) {
    if (!is.finite(y0) || !is.finite(y1) || y0 <= y1 + 0.006) return(invisible(NULL))
    graphics::arrows(xc, y0, xc, y1, length = 0.09, lwd = 1.05, angle = 25)
  }

  y_cursor <- 1 - top_pad
  y_prev_bot <- NA_real_
  y_last_c <- NA_real_
  h_last <- NA_real_
  for (i in seq_along(boxes)) {
    h <- hs[[i]]
    yc <- y_cursor - h
    if (is.finite(y_prev_bot)) .connect_v(y_prev_bot, yc + h)
    .box(yc, h, boxes[[i]]$txt, cex = boxes[[i]]$cex)
    y_prev_bot <- yc - h
    y_last_c <- yc
    h_last <- h
    y_cursor <- y_prev_bot - gap
  }

  if (has_fork && is.finite(y_last_c)) {
    y_bar <- y_last_c - h_last - fork_gap * 0.40
    yf <- y_bar - fork_gap * 0.28 - fork_h
    graphics::arrows(xc, y_last_c - h_last, xc, y_bar, length = 0.08, lwd = 1.05, angle = 25)
    xs <- c(0.28, 0.72)
    graphics::segments(xs[[1L]], y_bar, xs[[2L]], y_bar, lwd = 1.05)
    for (j in seq_len(min(2L, nrow(outc)))) {
      xj <- xs[[j]]
      graphics::arrows(xj, y_bar, xj, yf + fork_h, length = 0.08, lwd = 1.05, angle = 25)
      olab <- as.character(outc$label[[j]])[1L]
      otxt <- if (grepl("\\([Nn]\\s*=", olab)) {
        .wrap(olab, 20L)
      } else {
        paste0(.wrap(olab, 20L), "\n(N = ", .fmt_n(outc$n[[j]]), ")")
      }
      hwj <- .hw_for_text(otxt, cex = 0.66, min_hw = 0.12, max_hw = 0.20)
      graphics::rect(xj - hwj, yf - fork_h, xj + hwj, yf + fork_h,
                     border = "black", lwd = 1.0, col = "white")
      graphics::text(xj, yf, otxt, cex = 0.66)
    }
  }
  invisible(NULL)
}

block_ipw_diabetes_flowchart <- function(ctx, ...) {
  mode <- (ctx$config$attrition %||% list())$specialty_figure_mode %||% "skip_if_generic"
  pipe_blocks <- ctx$pipeline_blocks %||% character(0)
  if (identical(mode, "skip_if_generic") && "attrition_flowchart" %in% pipe_blocks) {
    cli::cli_alert_info("pipeline 含 attrition_flowchart，跳过专用 Figure 1")
    return(ctx)
  }

  cfg <- ctx$config
  bl_cfg <- cfg$ipw_diabetes_flowchart %||% list()
  ipw_cfg <- cfg$ipw_diabetes %||% list()

  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data) || !is.data.frame(data)) {
    if (.if02_should_pause(bl_cfg, "pause_on_no_output", TRUE)) {
      .if02_pause(ctx, "未找到分析数据（ctx$data$imputed 与 cleaned 均为空）。",
                 "请先运行 imputation / ipw_diabetes_exposure。", NULL)
    }
    stop("ipw_diabetes_flowchart: 无分析数据。", call. = FALSE)
  }

  exp_var <- as.character(ipw_cfg$exposure_var %||% "Diabetes_HbA1c")[1L]
  tvar <- as.character(ipw_cfg$time_var %||% cfg$survival$time_var %||% "surv_time_28d")[1L]
  yvar <- as.character(ipw_cfg$event_var %||% cfg$survival$event_var %||% "surv_event_28d")[1L]

  exposure_snap <- ctx$results$ipw_alteplase_exposure %||%
    ctx$results$ipw_diabetes_exposure %||% list()
  n_before_drop <- suppressWarnings(as.integer(
    exposure_snap$n_before_survival_drop %||% exposure_snap$n %||% NA_integer_
  ))
  n_dropped_snap <- suppressWarnings(as.integer(
    exposure_snap$n_dropped_incomplete_survival %||% NA_integer_
  ))
  n_exposure_stage <- suppressWarnings(as.integer(exposure_snap$n %||% NA_integer_))
  if (!is.finite(n_exposure_stage)) n_exposure_stage <- nrow(data)
  if (!is.finite(n_before_drop)) n_before_drop <- n_exposure_stage

  steps <- data.frame(step = integer(0), kind = character(0), label = character(0),
                      n = integer(0), stringsAsFactors = FALSE)
  .add <- function(kind, label, n) {
    steps <<- rbind(steps, data.frame(
      step = nrow(steps) + 1L, kind = kind, label = label, n = as.integer(n),
      stringsAsFactors = FALSE
    ))
  }

  # 可选上游纳排（如全 PE → 非 D/E → Guideline D/E），写入 config$ipw_diabetes_flowchart$upstream_steps
  up <- bl_cfg$upstream_steps %||% bl_cfg$pre_steps %||% NULL
  if (is.data.frame(up) && nrow(up) > 0L) {
    for (i in seq_len(nrow(up))) {
      .add(as.character(up$kind[[i]]), as.character(up$label[[i]]), up$n[[i]])
    }
  } else if (is.list(up) && length(up) > 0L) {
    for (row in up) {
      .add(
        as.character(row$kind %||% "include")[1L],
        as.character(row$label %||% "")[1L],
        row$n %||% NA_integer_
      )
    }
  }

  has_upstream <- nrow(steps) > 0L
  cohort_lbl <- as.character(bl_cfg$cohort_label %||%
    "Patients with ischemic stroke in MIMIC baseline cohort")[1L]
  if (!isTRUE(has_upstream)) {
    # 无上游链时：起点用剔除生存缺失前的人数（若有）
    .add("include", cohort_lbl, n_before_drop)
  } else if (isTRUE(bl_cfg$append_cohort_label %||% FALSE)) {
    .add("include", cohort_lbl, n_before_drop)
  }

  n_missing_time <- if (tvar %in% names(data)) sum(is.na(data[[tvar]])) else 0L
  n_missing_event <- if (yvar %in% names(data)) sum(is.na(data[[yvar]])) else 0L
  n_missing_outcome <- as.integer(n_missing_time + n_missing_event)
  # 暴露块已提前 drop 时，当前 data 无 NA；改用快照剔除数画 Fig1
  if (is.finite(n_dropped_snap) && n_dropped_snap > 0L && n_missing_outcome == 0L) {
    n_missing_outcome <- n_dropped_snap
  }
  if (is.finite(n_missing_outcome) && n_missing_outcome > 0L) {
    miss_lab <- as.character(
      bl_cfg$missing_survival_label %||% "missing 28-day survival time / status"
    )[1L]
    .add("exclude", miss_lab, n_missing_outcome)
  }

  keep_idx <- rep(TRUE, nrow(data))
  if (tvar %in% names(data)) keep_idx <- keep_idx & !is.na(data[[tvar]])
  if (yvar %in% names(data)) keep_idx <- keep_idx & !is.na(data[[yvar]])
  if (exp_var %in% names(data)) keep_idx <- keep_idx & !is.na(data[[exp_var]])
  n_analytic <- sum(keep_idx)
  # 标签跟暴露走：Alteplase 课题勿残留 Diabetes_HbA1c 文案
  is_alteplase <- grepl("alteplase", exp_var, ignore.case = TRUE)
  analytic_lbl <- as.character(
    bl_cfg$analytic_label %||%
      if (is_alteplase) "Analyzed" else if (identical(exp_var, "Diabetes_HbA1c")) {
        "Final analytic cohort with Diabetes_HbA1c defined"
      } else {
        paste0("Final analytic cohort with ", exp_var, " defined")
      }
  )[1L]
  .add("include", analytic_lbl, n_analytic)

  data_analytic <- data[keep_idx, , drop = FALSE]
  # 防御：若仍有未剔行，写回 imputed，保证 Fig1 与 Table1/KM 同 N
  if (n_analytic < nrow(data) && n_analytic > 0L) {
    if (!is.null(ctx$data$imputed)) ctx$data$imputed <- data_analytic
    else ctx$data$cleaned <- data_analytic
    if (!is.null(ctx$data$iptw_weighted) && is.data.frame(ctx$data$iptw_weighted)) {
      idc <- as.character(cfg$data$id_column %||% "ID")[1L]
      if (nzchar(idc) && idc %in% names(ctx$data$iptw_weighted) && idc %in% names(data_analytic)) {
        keep_ids <- as.character(data_analytic[[idc]])
        ctx$data$iptw_weighted <- ctx$data$iptw_weighted[
          as.character(ctx$data$iptw_weighted[[idc]]) %in% keep_ids, , drop = FALSE
        ]
      }
    }
  }
  exp_tab <- if (exp_var %in% names(data_analytic)) {
    table(data_analytic[[exp_var]], useNA = "ifany")
  } else {
    table(character(0))
  }
  n_diabetic <- as.integer(exp_tab[["1"]] %||% exposure_snap$n_diabetes %||% exposure_snap$n_exposed %||% 0L)
  n_nondiabetic <- as.integer(exp_tab[["0"]] %||% max(0L, n_analytic - n_diabetic))

  if (is_alteplase) {
    out_labels <- c(
      sprintf("Alteplase (N = %s)", format(n_diabetic, big.mark = ",")),
      sprintf("No Alteplase (N = %s)", format(n_nondiabetic, big.mark = ","))
    )
  } else if (identical(exp_var, "Diabetes_HbA1c")) {
    out_labels <- c(
      paste0(exp_var, " = 1 (diabetes, HbA1c \u2265 threshold)"),
      paste0(exp_var, " = 0 (no diabetes)")
    )
  } else {
    out_labels <- c(
      paste0(exp_var, " = 1"),
      paste0(exp_var, " = 0")
    )
  }

  counts <- rbind(
    steps[, c("step", "kind", "label", "n")],
    data.frame(
      step = nrow(steps) + 1:2,
      kind = "outcome",
      label = out_labels,
      n = c(n_diabetic, n_nondiabetic),
      stringsAsFactors = FALSE
    )
  )

  tbl_dir <- ctx$output_dir_tables %||% file.path(ctx$output_dir, "Tables")
  fig_dir <- ctx$output_dir_figures %||% file.path(ctx$output_dir, "Figures")
  dir.create(tbl_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  tbl_fn <- as.character(bl_cfg$table_filename %||% "Table_IPW_Flowchart_Counts.csv")[1L]
  tbl_path <- file.path(tbl_dir, tbl_fn)
  tryCatch(
    utils::write.csv(counts, tbl_path, row.names = FALSE),
    error = function(e) cli::cli_alert_warning("流程图计数表写出失败: {e$message}")
  )

  db_lab <- as.character(cfg$project$database %||% "MIMIC")[1L]
  default_cohort_tag <- if (is_alteplase) {
    "IPW alteplase cohort"
  } else if (identical(exp_var, "Diabetes_HbA1c")) {
    "IPW diabetes cohort"
  } else {
    paste0("IPW ", exp_var, " cohort")
  }
  fig_caption <- as.character(bl_cfg$figure_caption %||%
    paste0("Flowchart of patient selection (", db_lab, ", ", default_cohort_tag, ")"))[1L]
  fig_no <- suppressWarnings(as.integer(bl_cfg$figure_number %||% 1L))[1L]

  fig_path <- NULL
  saved <- FALSE
  if (exists("pub_figure_filepath_at", mode = "function") && is.finite(fig_no) && fig_no >= 1L) {
    fig_path <- pub_figure_filepath_at(fig_dir, fig_no, fig_caption, ext = "pdf", bump_counter = TRUE)
  } else if (exists("pub_figure_file", mode = "function")) {
    fig_path <- file.path(fig_dir, pub_figure_file(ctx, "main_figure", fig_caption))
  } else {
    fig_path <- file.path(fig_dir, "Figure_1_Flowchart.pdf")
  }

  tryCatch({
    # 必须传含 outcome 分叉的 counts（勿只传 steps，否则底部分叉丢失）
    .if02_draw_flowchart(counts, fig_path, title = paste0("Figure 1. ", fig_caption))
    saved <- file.exists(fig_path) && isTRUE(file.info(fig_path)$size > 10)
  }, error = function(e) {
    cli::cli_alert_warning("流程图绘制失败: {e$message}")
  })

  if (isTRUE(saved) && exists("mirror_pub_output_to_root", mode = "function")) {
    mirror_pub_output_to_root(ctx, fig_path)
  }

  if (!isTRUE(saved) && .if02_should_pause(bl_cfg, "pause_on_no_output", TRUE)) {
    .if02_pause(ctx, "ipw_diabetes_flowchart 未能生成流程图 PDF。",
               "检查 ipw_diabetes_exposure 是否已运行、time/event 列是否存在。", data_analytic)
  }

  ctx$results$ipw_diabetes_flowchart <- list(
    table = counts,
    steps = steps,
    n_cohort = n_exposure_stage,
    n_analytic = n_analytic,
    n_diabetic = n_diabetic,
    n_nondiabetic = n_nondiabetic,
    figure_path = if (isTRUE(saved)) fig_path else NA_character_,
    table_path = tbl_path
  )
  cli::cli_alert_success(
    "ipw_diabetes_flowchart 完成（analytic n={n_analytic}, diabetes n={n_diabetic}）"
  )
  ctx
}

register_block(
  "ipw_diabetes_flowchart",
  block_ipw_diabetes_flowchart,
  "IPW 糖尿病队列 CONSORT 流程图（Figure 1）"
)
