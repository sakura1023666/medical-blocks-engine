###############################################################################
#  km_strata — 多水平分层变量批量 Kaplan–Meier（含 strata_defs 派生分组）。
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$imputed %||% ctx$data$cleaned
#  写: ctx$data$km_strata_derived（仅 ID + 派生/分层列 + time/event，不污染 imputed）
#
#  km_strata = list(
#    strata_vars   = c("RAR_quartile"),                    # 要画 KM 的列（仅此列表出图）
#    strata_vars_by_branch = list(                         # 可选：按 ctx$results$cox_branch 切换
#      extend_quartile = c("RAR_quartile"),
#      extend_tertile  = c("RAR_tertile")
#    ),
#    strata_defs   = list(                                 # 派生分组定义（须与 strata_vars 名一致）
#      Age_Group = list(
#        source = "Age", type = "cut_manual",
#        breaks = c(25, 35, 45),
#        labels = c("< 25", "25-34", "35-44", "\u2265 45"),
#        levels = c("< 25", "25-34", "35-44", "\u2265 45")
#      ),
#      AMH_factor = list(
#        source = "AMH", type = "cut_quantile",
#        probs = c(0, .25, .5, .75, 1),
#        labels = c("AMH Q1", "AMH Q2", "AMH Q3", "AMH Q4")
#      ),
#      Specimen_Bag = list(
#        source = "Specimen_Bag", type = "factor_relabel",
#        levels = c(0, 1), labels = c("No Bag", "Bag")
#      ),
#      Dysmenorrhea_VAS = list(
#        source = "Dysmenorrhea_VAS", type = "case_when",
#        rules = list(
#          list(op = "range", min = 0, max = 3, label = "Mild (0-3)"),
#          list(op = "range", min = 4, max = 6, label = "Moderate (4-6)"),
#          list(op = "range", min = 7, max = 10, label = "Severe (7-10)")
#        ),
#        levels = c("Mild (0-3)", "Moderate (4-6)", "Severe (7-10)")
#      )
#    ),
#    time_var = "RFS_Months", event_var = "Is_Recurrence_factor",
#    event_value = 1, time_divisor = 12,
#    fun = "pct", palette = c("#4E79A7", ...),
#    risk_table = TRUE, fallback_no_pval = TRUE,
#    export_combined = TRUE, combined_ncol = 3, combined_nrow = 4,
#    combined_omit_nonsignificant = FALSE,  # TRUE：合并图只留 Log-rank P < logrank_alpha
#    logrank_alpha = 0.05,
#    single_filename_template = "KM Plot {strata}.pdf",  # 不占 main/supp Figure 编号
#    figure_number = 4L,  # 固定主文 Figure 4（双库各自 -eICU / -MIMIC）
#    figure_caption_template = "Kaplan-Meier curves of {index} {method} and mortality in {disease}",
#    single_use_main_figure = TRUE,  # template 为空时 TRUE→pub_figure_file；FALSE→默认 template
#    combined 仍用 main_figure（如 Figure 3. Combined KM Plots）
#    pause_enable = TRUE, pause_on_no_figures = TRUE
#  ),
#
#  strata_defs$type: identity | factor_relabel | cut_manual | cut_quantile | case_when
#  case_when$rules$op: range | lt | lte | gte | gt | eq | in
#
#  register_block: "km_strata"
###############################################################################

.kms02_should_pause <- function(bl_cfg, key, default = TRUE) {
  if (!is.null(bl_cfg$pause_enable) && !isTRUE(bl_cfg$pause_enable)) return(FALSE)
  isTRUE(bl_cfg[[key]] %||% default)
}

.kms02_pause <- function(ctx, reason, suggestion, data_snapshot = NULL) {
  snap <- if (is.data.frame(data_snapshot)) utils::head(data_snapshot, 5L) else
    data.frame(note = "no snapshot")
  ctx$results$pause_point <- list(
    block = "km_strata", reason = reason,
    suggestion = suggestion, data_snapshot = snap
  )
  stop(
    "PAUSE_FOR_USER_DECISION: See ctx$results$pause_point. / ",
    "发现异常或阴性结果，请查看 ctx$results$pause_point 并指示下一步操作。",
    call. = FALSE
  )
}

.kms02_sanitize_legend <- function(x) {
  if (!length(x)) return(x)
  v <- as.character(x)
  v <- gsub("<", "\u2039", v, fixed = TRUE)
  v <- gsub(">", "\u203a", v, fixed = TRUE)
  v <- gsub("\uff1c", "\u2039", v, fixed = TRUE)
  v <- gsub("\uff1e", "\u203a", v, fixed = TRUE)
  v
}

.kms02_coerce_event_01 <- function(x, cfg, event_var) {
  if (is.numeric(x)) {
    ux <- unique(stats::na.omit(as.numeric(x)))
    if (length(ux) && all(ux %in% c(0, 1))) return(as.numeric(x))
    stop("km_strata: ", event_var, " 非 0/1 数值编码。")
  }
  if (is.logical(x)) return(as.integer(x))
  xc <- trimws(as.character(x))
  ref_lbl <- trimws(cfg$project$reference_group %||% "")
  ana_lbl <- trimws(cfg$project$analysis_group %||% "")
  out <- rep(NA_integer_, length(xc))
  if (nzchar(ana_lbl)) out[xc == ana_lbl] <- 1L
  if (nzchar(ref_lbl)) out[xc == ref_lbl] <- 0L
  if (nzchar(ana_lbl)) out[tolower(xc) == tolower(ana_lbl) & is.na(out)] <- 1L
  if (nzchar(ref_lbl)) out[tolower(xc) == tolower(ref_lbl) & is.na(out)] <- 0L
  if (!nzchar(ana_lbl) && !nzchar(ref_lbl)) {
    ev <- cfg$km_strata$event_value %||% cfg$survival$event_value %||% 1
    if (is.numeric(ev)) {
      out[suppressWarnings(as.numeric(xc)) == ev] <- 1L
      out[suppressWarnings(as.numeric(xc)) != ev & !is.na(suppressWarnings(as.numeric(xc)))] <- 0L
    }
  }
  out[is.na(xc)] <- NA_integer_
  out
}

#' 从分层列名还原暴露标签（Age_quartile / "Age quartile" → "Age"）
#' 多连续特征 KM 时禁止一律用 survival$index_var（否则图例全写成 AMH）
.kms02_index_label_from_strata <- function(strata_col) {
  sc <- as.character(strata_col)[1L]
  if (!nzchar(sc)) return(NULL)
  if (grepl("_(tertile|quartile|binary)$| (tertile|quartile|binary)$", sc,
            perl = TRUE, ignore.case = TRUE)) {
    sc <- sub("_(tertile|quartile|binary)$", "", sc, perl = TRUE, ignore.case = TRUE)
    sc <- sub(" (tertile|quartile|binary)$", "", sc, perl = TRUE, ignore.case = TRUE)
    return(gsub("_", " ", trimws(sc), fixed = TRUE))
  }
  NULL
}

.kms02_index_var_from_ctx <- function(ctx, cfg, strata_col) {
  derived <- .kms02_index_label_from_strata(strata_col)
  if (!is.null(derived) && nzchar(derived)) return(derived)
  ix <- cfg$survival$index_var %||% cfg$km_strata$index_var %||% NULL
  if (!is.null(ix) && nzchar(as.character(ix)[1L])) return(as.character(ix)[1L])
  gsub("_", " ", as.character(strata_col)[1L], fixed = TRUE)
}

.kms02_method_label <- function(strata_col) {
  sc <- as.character(strata_col)[1L]
  # 兼容 ANLR_quartile / "ANLR quartile"，只返回 method 词，避免标题变成 "ANLR ANLR quartile"
  if (grepl("tertile", sc, ignore.case = TRUE)) return("tertile")
  if (grepl("quartile", sc, ignore.case = TRUE)) return("quartile")
  if (grepl("binary|dichotom", sc, ignore.case = TRUE)) return("binary")
  gsub("_", " ", sc, fixed = TRUE)
}

.kms02_figure_caption <- function(ctx, cfg, bl_cfg, strata_col, index_var) {
  tpl <- as.character(bl_cfg$figure_caption_template %||% "")[1L]
  disease <- gsub("_", " ", cfg$project$disease %||% cfg$project$analysis_group %||% "patients")
  method <- .kms02_method_label(strata_col)
  strata_lab <- gsub("_", " ", as.character(strata_col)[1L], fixed = TRUE)
  if (nzchar(tpl)) {
    out <- tpl
    out <- gsub("\\{index\\}", index_var, out, fixed = FALSE)
    out <- gsub("\\{method\\}", method, out, fixed = FALSE)
    out <- gsub("\\{disease\\}", disease, out, fixed = FALSE)
    out <- gsub("\\{strata\\}", strata_lab, out, fixed = FALSE)
    return(out)
  }
  paste0(
    "Kaplan\u2013Meier curves of ", index_var, " ", method,
    " and mortality in ", disease
  )
}

.kms02_cut_by_breaks <- function(x, breaks, labels) {
  breaks <- as.numeric(breaks)
  labels <- as.character(labels)
  if (!length(breaks) || !length(labels)) return(NULL)
  x <- suppressWarnings(as.numeric(x))
  # 与 cox_quartile / pipeline_quartile_factor 一致：左闭右开，切点值进入较高组
  if (exists("pipeline_quantile_group_factor", mode = "function") &&
      length(labels) %in% c(3L, 4L)) {
    method <- if (length(labels) == 4L) "quartile" else "tertile"
    fac <- tryCatch(
      pipeline_quantile_group_factor(x, method = method, breaks = breaks),
      error = function(e) NULL
    )
    if (!is.null(fac)) return(fac)
  }
  if (length(labels) != length(breaks) + 1L) return(NULL)
  factor(
    cut(
      x,
      breaks = c(-Inf, breaks, Inf),
      labels = labels, right = FALSE, include.lowest = TRUE
    ),
    levels = labels
  )
}

.kms02_try_strata_from_cox <- function(dat, col, index_var, ctx) {
  cg <- ctx$results$cox_grouping %||% NULL
  br <- ctx$results$cox_index_breaks %||% NULL
  if (is.null(cg) || is.null(br) || !length(br)) return(NULL)
  ix <- as.character(index_var)[1L]
  want <- switch(as.character(cg$method %||% ""),
    tertile = paste0(ix, "_tertile"),
    quartile = paste0(ix, "_quartile"),
    NULL)
  if (is.null(want) || col != want || !ix %in% names(dat)) return(NULL)
  lv <- as.character(cg$group_levels %||% NULL)
  if (!length(lv)) {
    lv <- if (identical(cg$method, "tertile")) c("T1", "T2", "T3") else c("Q1", "Q2", "Q3", "Q4")
  }
  fac <- .kms02_cut_by_breaks(dat[[ix]], br, lv)
  if (is.null(fac)) return(NULL)
  levels(fac) <- .kms02_sanitize_legend(levels(fac))
  fac
}

#' 单张 KM 文件名（不调用 pub_next_id，不占 Figure / Figure S 序号）
.kms02_single_km_filepath <- function(fig_dir, strata_col, template = NULL) {
  label <- gsub("_", " ", as.character(strata_col)[1L], fixed = TRUE)
  tpl <- as.character(template %||% "KM Plot {strata}.pdf")[1L]
  fn <- gsub("\\{strata\\}", label, tpl, fixed = FALSE)
  if (!grepl("\\.[Pp][Dd][Ff]$", fn)) fn <- paste0(fn, ".pdf")
  if (exists(".inject_db_into_pub_label", mode = "function")) {
    fn <- .inject_db_into_pub_label(fn, sanitize_for_file = TRUE)
  }
  file.path(fig_dir, fn)
}

.kms02_resolve_single_km_path <- function(ctx, fig_dir, strata_col, bl_cfg, cfg) {
  tpl <- bl_cfg$single_filename_template
  if (!is.null(tpl) && nzchar(tpl)) {
    return(.kms02_single_km_filepath(fig_dir, strata_col, tpl))
  }
  fig_no <- suppressWarnings(as.integer(bl_cfg$figure_number %||% NA_integer_))
  fig_kind <- as.character(bl_cfg$figure_kind %||% "main_figure")[1L]
  if (!nzchar(fig_kind)) fig_kind <- "main_figure"
  if (is.finite(fig_no) && fig_no >= 1L &&
      exists("pub_figure_filepath_at", mode = "function")) {
    ix <- .kms02_index_var_from_ctx(ctx, cfg, strata_col)
    cap <- .kms02_figure_caption(ctx, cfg, bl_cfg, strata_col, ix)
    return(pub_figure_filepath_at(
      fig_dir, fig_no, cap, ext = "pdf", bump_counter = TRUE, kind = fig_kind
    ))
  }
  if (isTRUE(bl_cfg$single_use_main_figure %||% identical(fig_kind, "main_figure"))) {
    cap <- paste0("KM Plot ", gsub("_", " ", strata_col, fixed = TRUE))
    return(file.path(fig_dir, pub_figure_file(ctx, fig_kind, cap)))
  }
  .kms02_single_km_filepath(fig_dir, strata_col, "KM Plot {strata}.pdf")
}

.kms02_strip_strata_labels <- function(labels, var_name) {
  v <- trimws(as.character(labels))
  if (!length(v)) return(v)
  pe <- paste0(var_name, "=")
  hit <- startsWith(v, pe)
  v[hit] <- trimws(substring(v[hit], nchar(pe) + 1L))
  hit2 <- startsWith(v, var_name)
  v[hit2] <- trimws(substring(v[hit2], nchar(var_name) + 1L))
  v <- sub("^=+", "", v)
  has_eq <- grepl("=", v, fixed = TRUE)
  v[has_eq] <- sub("^[^=]+=", "", v[has_eq])
  .kms02_sanitize_legend(trimws(v))
}

.kms02_logrank_p_numeric <- function(formula, data) {
  sd <- tryCatch(survival::survdiff(formula, data = data), error = function(e) NULL)
  if (is.null(sd)) return(NA_real_)
  ch <- sd$chisq
  df <- length(sd$n) - 1L
  if (!is.finite(ch) || ch < 0 || df < 1L) return(NA_real_)
  pv <- stats::pchisq(ch, df = df, lower.tail = FALSE)
  if (!is.finite(pv)) return(NA_real_)
  min(max(pv, 0), 1)
}

.kms02_safe_logrank_p <- function(formula, data) {
  pv <- .kms02_logrank_p_numeric(formula, data)
  if (!is.finite(pv)) return("Log-rank p = NA")
  # 与 pub_digits / fmt_pval 对齐：默认 3 位；极小值 <0.001（禁止 6 位如 0.034887）
  p_lab <- if (exists("fmt_pval", mode = "function")) {
    as.character(fmt_pval(pv))[1L]
  } else if (exists("pub_format_p", mode = "function")) {
    as.character(pub_format_p(pv))[1L]
  } else if (isTRUE(pv < 0.001)) {
    "<0.001"
  } else {
    formatC(pv, digits = 3L, format = "f")
  }
  # fmt_pval 已含 "<0.001"；勿写成 "Log-rank p = <0.001"；统一 "Log-rank p < 0.001"
  if (startsWith(p_lab, "<") || startsWith(p_lab, ">")) {
    op <- substr(p_lab, 1L, 1L)
    rest <- sub("^[<>]\\s*", "", p_lab)
    paste0("Log-rank p ", op, " ", rest)
  } else {
    paste0("Log-rank p = ", p_lab)
  }
}

.kms02_pdf_open <- function(path, width, height, family = "Times New Roman") {
  ff <- as.character(family %||% "Times New Roman")[1L]
  if (!nzchar(ff)) ff <- "Times New Roman"
  # cairo 可嵌入系统 Times New Roman；失败再回退 pdf()+Times
  opened <- FALSE
  if (isTRUE(capabilities("cairo"))) {
    opened <- tryCatch({
      grDevices::cairo_pdf(file = path, width = width, height = height, family = ff)
      TRUE
    }, error = function(e) FALSE)
  }
  if (!isTRUE(opened)) {
    ff2 <- if (exists("resolve_plot_font_family", mode = "function")) {
      resolve_plot_font_family(ff)
    } else {
      "Times"
    }
    grDevices::pdf(
      file = path, width = width, height = height, family = ff2,
      useDingbats = FALSE, onefile = TRUE, compress = TRUE, version = "1.7"
    )
  }
  invisible(TRUE)
}

## survminer geom_text/pval 常硬落 Arial；写盘前钉 Times + grob 递归强制
.kms02_force_ggplot_times <- function(g, family = "Times New Roman") {
  if (is.null(g) || !inherits(g, "ggplot")) return(g)
  ff <- as.character(family %||% "Times New Roman")[1L]
  if (!nzchar(ff)) ff <- "Times New Roman"
  for (i in seq_along(g$layers)) {
    tryCatch({
      g$layers[[i]]$aes_params$family <- ff
    }, error = function(e) NULL)
  }
  g + ggplot2::theme(
    text = ggplot2::element_text(family = ff),
    plot.title = ggplot2::element_text(family = ff),
    plot.subtitle = ggplot2::element_text(family = ff),
    axis.text = ggplot2::element_text(family = ff),
    axis.title = ggplot2::element_text(family = ff),
    legend.text = ggplot2::element_text(family = ff),
    legend.title = ggplot2::element_text(family = ff),
    strip.text = ggplot2::element_text(family = ff)
  )
}

.kms02_print_surv_obj_times <- function(obj, family = "Times New Roman") {
  ff <- as.character(family %||% "Times New Roman")[1L]
  if (!nzchar(ff)) ff <- "Times New Roman"
  if (requireNamespace("ggplot2", quietly = TRUE)) {
    try(ggplot2::update_geom_defaults("text", list(family = ff)), silent = TRUE)
    try(ggplot2::update_geom_defaults("label", list(family = ff)), silent = TRUE)
  }
  if (inherits(obj, "ggsurvplot")) {
    if (!is.null(obj$plot)) obj$plot <- .kms02_force_ggplot_times(obj$plot, ff)
    if (!is.null(obj$table)) obj$table <- .kms02_force_ggplot_times(obj$table, ff)
    if (!is.null(obj$cumevents)) obj$cumevents <- .kms02_force_ggplot_times(obj$cumevents, ff)
    if (!is.null(obj$cumcensor)) obj$cumcensor <- .kms02_force_ggplot_times(obj$cumcensor, ff)
    ## 转 grob 再钉 fontfamily，消 survminer 残留 Arial
    g <- tryCatch({
      if (requireNamespace("survminer", quietly = TRUE)) {
        ## arrange 单张 → gtable
        survminer::arrange_ggsurvplots(list(obj), print = FALSE, ncol = 1L, nrow = 1L)
      } else {
        NULL
      }
    }, error = function(e) NULL)
    if (!is.null(g) && exists(".pipeline_force_grob_fontfamily", mode = "function")) {
      grid::grid.draw(.pipeline_force_grob_fontfamily(g, ff))
      return(invisible(obj))
    }
    print(obj, newpage = FALSE)
    return(invisible(obj))
  }
  if (inherits(obj, c("gtable", "grob", "gTree", "gList"))) {
    if (exists(".pipeline_force_grob_fontfamily", mode = "function")) {
      grid::grid.draw(.pipeline_force_grob_fontfamily(obj, ff))
    } else {
      grid::grid.draw(obj)
    }
    return(invisible(obj))
  }
  if (inherits(obj, c("ggplot", "gg", "patchwork"))) {
    g <- tryCatch(ggplot2::ggplotGrob(obj), error = function(e) NULL)
    if (!is.null(g) && exists(".pipeline_force_grob_fontfamily", mode = "function")) {
      grid::grid.draw(.pipeline_force_grob_fontfamily(g, ff))
      return(invisible(obj))
    }
  }
  print(obj)
  invisible(obj)
}

.kms02_write_pdf_atomic <- function(obj, path, width, height,
                                    family = "Times New Roman") {
  tmp <- tempfile(pattern = "km_", fileext = ".pdf")
  tryCatch({
    .kms02_pdf_open(tmp, width, height, family = family)
    .kms02_print_surv_obj_times(obj, family = family)
    grDevices::dev.off()
    fi <- file.info(tmp)
    if (is.na(fi$size) || fi$size < 200L) stop("临时 PDF 过小")
    if (file.exists(path)) unlink(path, force = TRUE)
    if (!file.copy(tmp, path, overwrite = TRUE)) stop("无法复制 PDF")
    invisible(path)
  }, finally = {
    if (grDevices::dev.cur() > 1L) try(grDevices::dev.off(), silent = TRUE)
    if (file.exists(tmp)) unlink(tmp, force = TRUE)
  })
}

.kms02_match_case_rule <- function(x, rule) {
  op <- tolower(rule$op %||% "range")
  if (op == "range") {
    mn <- rule$min %||% -Inf
    mx <- rule$max %||% Inf
    !is.na(x) & x >= mn & x <= mx
  } else if (op == "lt") {
    !is.na(x) & x < rule$value
  } else if (op == "lte") {
    !is.na(x) & x <= rule$value
  } else if (op == "gt") {
    !is.na(x) & x > rule$value
  } else if (op == "gte") {
    !is.na(x) & x >= rule$value
  } else if (op == "eq") {
    !is.na(x) & x == rule$value
  } else if (op == "in") {
    !is.na(x) & x %in% unlist(rule$values)
  } else {
    rep(FALSE, length(x))
  }
}

.kms02_apply_case_when <- function(x, rules) {
  out <- rep(NA_character_, length(x))
  for (rule in rules) {
    lab <- rule$label %||% NULL
    if (is.null(lab)) next
    hit <- .kms02_match_case_rule(x, rule)
    out[hit & is.na(out)] <- as.character(lab)
  }
  out
}

.kms02_apply_cut_manual <- function(x, breaks, labels) {
  if (length(labels) != length(breaks) + 1L) {
    stop("cut_manual: labels 长度须为 breaks + 1")
  }
  out <- rep(NA_character_, length(x))
  brk <- as.numeric(breaks)
  for (i in seq_along(labels)) {
    if (i == 1L) {
      mask <- !is.na(x) & x < brk[1L]
    } else if (i < length(labels)) {
      mask <- !is.na(x) & x >= brk[i - 1L] & x < brk[i]
    } else {
      mask <- !is.na(x) & x >= brk[length(brk)]
    }
    out[mask] <- labels[i]
  }
  out
}

.kms02_to_factor <- function(vec, levels = NULL) {
  if (!is.null(levels) && length(levels)) {
    factor(vec, levels = levels)
  } else {
    factor(vec)
  }
}

.kms02_apply_strata_def <- function(dat, out_col, def) {
  src  <- def$source %||% out_col
  type <- tolower(def$type %||% "identity")
  if (!src %in% names(dat)) {
    cli::cli_alert_warning("strata_defs${out_col}: 源列 {src} 不存在，跳过")
    return(NULL)
  }
  x <- dat[[src]]
  vec <- switch(type,
    identity = as.character(x),
    factor_relabel = {
      lv <- def$levels %||% levels(def$labels)
      lb <- def$labels %||% lv
      factor(x, levels = lv, labels = lb)
    },
    cut_manual = .kms02_apply_cut_manual(
      suppressWarnings(as.numeric(x)),
      def$breaks, def$labels
    ),
    tertile_factor = {
      if (!exists("pipeline_tertile_factor", mode = "function")) {
        stop("km_strata: tertile_factor 需要 pipeline_tertile_factor", call. = FALSE)
      }
      as.character(pipeline_tertile_factor(
        suppressWarnings(as.numeric(x)),
        breaks = def$breaks_full %||% def$breaks
      ))
    },
    quartile_factor = {
      if (!exists("pipeline_quartile_factor", mode = "function")) {
        stop("km_strata: quartile_factor 需要 pipeline_quartile_factor", call. = FALSE)
      }
      as.character(pipeline_quartile_factor(
        suppressWarnings(as.numeric(x)),
        breaks = def$breaks_full %||% def$breaks
      ))
    },
    cut_quantile = {
      probs <- def$probs %||% c(0, 0.25, 0.5, 0.75, 1)
      br <- unique(stats::quantile(
        suppressWarnings(as.numeric(x)), probs = probs, na.rm = TRUE
      ))
      if (length(br) < 2L) rep(NA_character_, length(x)) else {
        cut(
          suppressWarnings(as.numeric(x)),
          breaks = br, labels = def$labels,
          include.lowest = isTRUE(def$include_lowest %||% TRUE),
          right = isTRUE(def$right %||% FALSE)
        )
      }
    },
    case_when = .kms02_apply_case_when(
      suppressWarnings(as.numeric(x)),
      def$rules %||% list()
    ),
    stop("km_strata: 未知 strata_defs$type: ", type)
  )
  if (inherits(vec, "factor")) vec else .kms02_to_factor(vec, def$levels)
}

#' 按 cox_branch 选 strata_vars；仅 strata_vars 参与出图（strata_defs 只负责派生列）
.kms02_resolve_strata_vars <- function(bl_cfg, ctx) {
  branch <- as.character(ctx$results$cox_branch %||% "")[1L]
  by_branch <- bl_cfg$strata_vars_by_branch %||% NULL
  if (is.list(by_branch) && nzchar(branch) && !is.null(by_branch[[branch]])) {
    return(unique(trimws(as.character(unlist(by_branch[[branch]])))))
  }
  unique(trimws(as.character(bl_cfg$strata_vars %||% character(0))))
}

.kms02_prepare_strata_column <- function(dat, col, strata_defs, ctx = NULL, index_var = NULL) {
  # 优先使用 cox_quartile 已写入的分位列（与 Table 2 / S10 完全同一分组）
  if (col %in% names(dat) && is.factor(dat[[col]])) {
    lv <- as.character(levels(dat[[col]]))
    if (length(lv) >= 2L && all(lv %in% c("Q1", "Q2", "Q3", "Q4", "T1", "T2", "T3"))) {
      x <- dat[[col]]
      levels(x) <- .kms02_sanitize_legend(levels(x))
      return(x)
    }
  }
  if (!is.null(ctx) && !is.null(index_var) && nzchar(index_var)) {
    fac <- .kms02_try_strata_from_cox(dat, col, index_var, ctx)
    if (!is.null(fac)) return(fac)
  }
  if (col %in% names(strata_defs)) {
    fac <- .kms02_apply_strata_def(dat, col, strata_defs[[col]])
    if (is.null(fac)) return(NULL)
    return(fac)
  }
  if (!col %in% names(dat)) {
    cli::cli_alert_warning("分层列 {col} 不在数据中且无 strata_defs，跳过")
    return(NULL)
  }
  x <- dat[[col]]
  if (!is.factor(x)) x <- factor(as.character(x))
  levels(x) <- .kms02_sanitize_legend(levels(x))
  x
}

.kms02_max_at_risk_time <- function(fit) {
  s <- tryCatch(summary(fit, extend = TRUE), error = function(e) NULL)
  if (!is.null(s) && length(s$time) && length(s$n.risk)) {
    t <- suppressWarnings(as.numeric(s$time))
    r <- suppressWarnings(as.numeric(s$n.risk))
    if (length(t) == length(r)) {
      keep <- is.finite(t) & is.finite(r) & r > 0
      if (any(keep)) return(max(t[keep], na.rm = TRUE))
    }
  }
  tb <- tryCatch(as.matrix(summary(fit)$table), error = function(e) NULL)
  if (!is.null(tb) && "records" %in% colnames(tb)) {
    mx <- suppressWarnings(max(as.numeric(tb[, "records"]), na.rm = TRUE))
    if (is.finite(mx) && mx > 0) return(mx)
  }
  NA_real_
}

.kms02_resolve_time_axis <- function(fit, rt_plot, time_col, time_div, bl_cfg, km_cfg) {
  auto_x <- isTRUE(bl_cfg$auto_xlim %||% km_cfg$auto_xlim %||% TRUE)
  auto_br <- isTRUE(bl_cfg$auto_break_time %||% km_cfg$auto_break_time %||% TRUE)
  cfg_xlim <- bl_cfg$xlim %||% km_cfg$xlim
  cfg_break <- bl_cfg$break_time_by %||% km_cfg$break_time_by
  div <- if (is.finite(time_div) && time_div > 0) time_div else 1

  data_max <- suppressWarnings(max(as.numeric(rt_plot[[time_col]]) / div, na.rm = TRUE))
  risk_max <- .kms02_max_at_risk_time(fit)
  upper <- risk_max
  if (!is.finite(upper)) upper <- data_max
  else if (is.finite(data_max)) upper <- min(upper, data_max)
  if (!is.finite(upper) || upper <= 0) upper <- max(data_max, 1, na.rm = TRUE)

  pad <- max(1, ceiling(upper * 0.05))
  auto_upper <- ceiling(upper + pad)

  if (auto_x || is.null(cfg_xlim)) {
    xlim <- c(0, auto_upper)
  } else {
    xlim <- as.numeric(cfg_xlim)
    if (length(xlim) < 2L) xlim <- c(0, auto_upper)
    xlim[2] <- min(xlim[2], auto_upper)
    if (diff(xlim) <= 0) xlim <- c(0, auto_upper)
  }

  if (auto_br || is.null(cfg_break)) {
    span <- diff(xlim)
    break_by <- if (span <= 28) 7 else if (span <= 84) 14 else if (span <= 168) 28 else
      max(7L, ceiling(span / 8))
  } else {
    break_by <- as.numeric(cfg_break)[1]
  }
  list(xlim = xlim, break_time_by = break_by)
}

.kms02_plot_one_strata <- function(rt_plot, plot_col, display_name, formula, bl_cfg, palette,
                                    font_family, km_cfg, time_col, time_div = 1,
                                    for_combined = FALSE, config = NULL) {
  suppressPackageStartupMessages({
    library(survival)
    library(survminer)
    library(ggplot2)
  })

  fit <- survival::survfit(formula, data = rt_plot)
  fit$call$formula <- formula

  # 图例 N/E = 全随访总人数与总事件（与 Table 1 / Cox 同源）；禁止用 28 天 landmark 事件数
  cnt <- if (exists("pipeline_km_stratum_counts", mode = "function")) {
    pipeline_km_stratum_counts(fit)
  } else {
    data.frame(n = as.integer(fit$n), n_event = as.integer(fit$n.event))
  }
  sn <- .kms02_strip_strata_labels(names(fit$strata) %||% levels(rt_plot[[plot_col]]), plot_col)
  if (!length(sn) || length(sn) != nrow(cnt)) {
    sn <- as.character(levels(rt_plot[[plot_col]]))
  }
  n_lab <- min(length(sn), nrow(cnt))
  labs <- sprintf("%s (N=%d, E=%d)", sn[seq_len(n_lab)], cnt$n[seq_len(n_lab)],
                  cnt$n_event[seq_len(n_lab)])
  labs <- .kms02_sanitize_legend(labs)

  med_values <- summary(fit)$table
  has_na_med <- if (is.matrix(med_values)) any(is.na(med_values[, "median"])) else
    is.na(med_values["median"])
  # 配置优先；默认 none（对齐发表参考图，不画中位生存虚线）
  median_line <- as.character(
    bl_cfg$surv_median_line %||% km_cfg$surv_median_line %||% "none"
  )[1L]
  if (!median_line %in% c("none", "hv", "h", "v")) median_line <- "none"
  if (identical(median_line, "hv") && isTRUE(has_na_med)) median_line <- "none"

  fun_arg <- bl_cfg$fun %||% "pct"
  if (identical(fun_arg, "none") || identical(fun_arg, NULL)) fun_arg <- NULL

  ## 横轴单位跟 time_var / config；禁止默认 Time (d) 却在 RFS_Months 上画 0–60
  .kms02_default_xlab <- function(tv) {
    tv <- tolower(as.character(tv %||% "")[1L])
    if (grepl("month", tv, fixed = TRUE)) return("Time (months)")
    if (grepl("year", tv, fixed = TRUE)) return("Time (years)")
    "Follow-up time (days)"
  }
  xlab <- bl_cfg$xlab %||% km_cfg$xlab %||% .kms02_default_xlab(time_col)
  ylab <- bl_cfg$ylab %||% km_cfg$ylab %||% "Survival probability (%)"
  time_axis <- .kms02_resolve_time_axis(fit, rt_plot, time_col, time_div, bl_cfg, km_cfg)
  km_xlim <- time_axis$xlim
  km_break <- time_axis$break_time_by
  km_ylim <- suppressWarnings(as.numeric(bl_cfg$ylim %||% km_cfg$ylim %||% numeric(0)))
  if (!(length(km_ylim) >= 2L && all(is.finite(km_ylim[1:2])) && km_ylim[2L] > km_ylim[1L])) {
    km_ylim <- NULL
  } else {
    km_ylim <- km_ylim[1:2]
  }
  # 合并图默认关风险表（多面板挤）；单面板或显式 risk_table_on_combined=TRUE 时可开
  risk_on_combined <- isTRUE(bl_cfg$risk_table_on_combined %||% FALSE)
  risk_tbl <- isTRUE(bl_cfg$risk_table %||% TRUE) && (!for_combined || risk_on_combined)
  risk_y_text <- isTRUE(bl_cfg$risk_table_y_text %||% TRUE)
  legend_in_table <- isTRUE(bl_cfg$risk_table_legend_in_table %||% FALSE)
  risk_y_col <- isTRUE(bl_cfg$risk_table_y_text_col %||% risk_y_text)
  legend_pos <- as.character(bl_cfg$legend_position %||% if (legend_in_table) "none" else "top")[1L]
  fallback <- isTRUE(bl_cfg$fallback_no_pval %||% TRUE)

  # 图例/标题按本面板分层列还原变量名；禁止一律用 survival$index_var（多连续 KM 会全写成 AMH）
  ix_lab <- if (!is.null(config)) {
    .kms02_index_var_from_ctx(NULL, config, display_name)
  } else {
    .kms02_index_label_from_strata(display_name) %||%
      gsub("_", " ", as.character(display_name)[1L], fixed = TRUE)
  }
  subtitle_raw <- bl_cfg$plot_subtitle_template %||% bl_cfg$subtitle %||% ""
  if (nzchar(as.character(subtitle_raw)[1L]) && !is.null(config)) {
    subtitle_raw <- gsub("\\{index\\}", ix_lab, as.character(subtitle_raw)[1L], fixed = FALSE)
    subtitle_raw <- gsub("\\{method\\}", .kms02_method_label(display_name), subtitle_raw, fixed = FALSE)
    subtitle_raw <- gsub(
      "\\{disease\\}",
      gsub("_", " ", config$project$disease %||% config$project$analysis_group %||% "patients"),
      subtitle_raw, fixed = FALSE
    )
  } else {
    subtitle_raw <- ""
  }

  meth <- .kms02_method_label(display_name)
  # 参考发表图图例标题：如 "BAR quartile" / "ANLR quartile"
  legend_title_raw <- as.character(
    bl_cfg$legend_title %||% paste(ix_lab, meth)
  )[1L]

  title_raw <- if (for_combined) {
    display_name
  } else if (!is.null(bl_cfg$title) && nzchar(as.character(bl_cfg$title)[1L])) {
    as.character(bl_cfg$title)[1L]
  } else {
    # 默认标题对齐发表参考图：Survival Analysis by {index} quartile
    paste0("Survival Analysis by ", ix_lab, " ", meth)
  }

  ## 全图强制 Times New Roman（cairo_pdf 可嵌入；禁止 mono/sans/Helvetica）
  ff <- as.character(font_family %||% "Times New Roman")[1L]
  if (!nzchar(ff)) ff <- "Times New Roman"
  .kms02_tnr_theme <- function(base_size = 11, title_size = NULL) {
    title_size <- title_size %||% base_size
    ggplot2::theme_classic(base_size = base_size, base_family = ff) +
      ggplot2::theme(
        text = ggplot2::element_text(family = ff),
        plot.title = ggplot2::element_text(
          hjust = 0.5, face = "bold", family = ff, size = title_size
        ),
        legend.text = ggplot2::element_text(family = ff),
        legend.title = ggplot2::element_text(family = ff),
        strip.text = ggplot2::element_text(family = ff),
        axis.text = ggplot2::element_text(family = ff),
        axis.title = ggplot2::element_text(family = ff),
        panel.grid = ggplot2::element_blank()
      )
  }
  gg_km <- .kms02_tnr_theme(12)
  tbl_km <- .kms02_tnr_theme(10)

  build_plot <- function(with_risk, show_pval) {
    pv <- if (isTRUE(show_pval)) .kms02_safe_logrank_p(formula, rt_plot) else FALSE
    risk_h <- suppressWarnings(as.numeric(bl_cfg$risk_table_height %||% 0.32)[1L])
    if (!is.finite(risk_h) || risk_h <= 0 || risk_h >= 1) risk_h <- 0.32
    # fun=pct 时 y 为 0–100；pval 放左下角略高于 x 轴
    pval_xy <- NULL
    if (!for_combined) {
      pval_xy <- suppressWarnings(as.numeric(bl_cfg$pval_coord %||% c(NA, NA)))
      if (length(pval_xy) < 2L || !all(is.finite(pval_xy[1:2]))) {
        x0 <- if (length(km_xlim) >= 1L && is.finite(km_xlim[1L])) km_xlim[1L] else 0
        pval_xy <- c(x0 + max(diff(km_xlim) * 0.01, 0.3), 8)
      }
    }
    size_ln <- suppressWarnings(as.numeric(bl_cfg$size %||% 0.9)[1L])
    if (!is.finite(size_ln) || size_ln <= 0) size_ln <- 0.9
    censor_sz <- suppressWarnings(as.numeric(bl_cfg$censor_size %||% 3.2)[1L])
    if (!is.finite(censor_sz) || censor_sz <= 0) censor_sz <- 3.2
    gs_args <- list(
      fit = fit, data = rt_plot,
      risk.table = with_risk,
      risk.table.height = risk_h,
      risk.table.y.text = risk_y_text,
      risk.table.y.text.col = isTRUE(risk_y_col),
      risk.table.title = "Number at risk",
      tables.height = risk_h,
      conf.int = FALSE,
      censor = TRUE,
      censor.size = censor_sz,
      size = size_ln,
      surv.median.line = median_line,
      xlim = if (for_combined) NULL else km_xlim,
      break.time.by = if (for_combined) NULL else km_break,
      title = .kms02_sanitize_legend(title_raw),
      subtitle = if (!for_combined && nzchar(subtitle_raw)) .kms02_sanitize_legend(subtitle_raw) else NULL,
      # 合并图也跟 config xlab（如 Time (months)），禁止写死 Time (d)
      xlab = .kms02_sanitize_legend(xlab),
      ylab = .kms02_sanitize_legend(if (for_combined) "Prob (%)" else ylab),
      # 参考图：图例标题 = "{index} quartile"
      legend.title = .kms02_sanitize_legend(legend_title_raw),
      legend.labs = labs,
      legend = if (legend_in_table && with_risk) "none" else legend_pos,
      fun = fun_arg,
      pval = pv,
      pval.size = if (for_combined) 3.5 else 4.5,
      pval.coord = pval_xy,
      palette = palette,
      ggtheme = if (for_combined) {
        .kms02_tnr_theme(8, title_size = 10)
      } else gg_km,
      tables.theme = if (with_risk) {
        tbl_km + ggplot2::theme(
          plot.title = ggplot2::element_text(
            hjust = 0.5, face = "bold", family = ff, size = 11
          )
        )
      } else NULL
    )
    if (!is.null(km_ylim) && !for_combined) gs_args$ylim <- km_ylim
    p <- do.call(ggsurvplot, gs_args)
    # survminer 部分图层会落到 Helvetica/Courier；强制整图 Times New Roman
    .force_tnr <- function(g) {
      if (is.null(g) || !inherits(g, "ggplot")) return(g)
      g + ggplot2::theme(
        text = ggplot2::element_text(family = ff),
        plot.title = ggplot2::element_text(family = ff, hjust = 0.5),
        legend.text = ggplot2::element_text(family = ff),
        legend.title = ggplot2::element_text(family = ff),
        axis.text = ggplot2::element_text(family = ff),
        axis.title = ggplot2::element_text(family = ff),
        strip.text = ggplot2::element_text(family = ff),
        panel.grid = ggplot2::element_blank()
      )
    }
    if (!is.null(p$plot)) p$plot <- .force_tnr(p$plot)
    if (!is.null(p$table)) p$table <- .force_tnr(p$table)
    if (!is.null(p$cumevents)) p$cumevents <- .force_tnr(p$cumevents)
    if (!is.null(p$cumcensor)) p$cumcensor <- .force_tnr(p$cumcensor)
    if (!for_combined && !legend_in_table && inherits(p$plot, "ggplot")) {
      leg_ncol <- suppressWarnings(as.integer(bl_cfg$legend_ncol %||% length(labs))[1L])
      if (!is.finite(leg_ncol) || leg_ncol < 1L) leg_ncol <- length(labs)
      p$plot <- p$plot +
        ggplot2::theme(
          legend.position = "top",
          legend.justification = "center",
          legend.direction = "horizontal",
          legend.box = "horizontal",
          legend.title = ggplot2::element_text(family = ff, face = "plain", size = 11),
          legend.text = ggplot2::element_text(family = ff, size = 10),
          legend.box.margin = ggplot2::margin(0, 0, 2, 0),
          plot.margin = ggplot2::margin(6, 16, 2, 10),
          # 参考图：L 形坐标轴（保留底边轴线）
          axis.line = ggplot2::element_line(colour = "black", linewidth = 0.4),
          axis.ticks = ggplot2::element_line(colour = "black", linewidth = 0.35)
        ) +
        ggplot2::guides(
          color = ggplot2::guide_legend(
            title.position = "left",
            nrow = 1L, ncol = leg_ncol,
            override.aes = list(shape = NA, linetype = 1, linewidth = 1.1)
          )
        )
    }
    # 主文 KM：上下图共用同一 x 轴 limits/breaks，避免 risk table 错位
    if (!for_combined && length(km_xlim) >= 2L && all(is.finite(km_xlim))) {
      br <- km_break
      if (!is.finite(br) || br <= 0) br <- max(diff(km_xlim) / 4, 1)
      breaks <- seq(km_xlim[1L], km_xlim[2L], by = br)
      # 左侧多留一点，避免 risk table 在 t=0 的人数被竖轴线裁半
      sx <- ggplot2::scale_x_continuous(
        limits = km_xlim, breaks = breaks,
        expand = ggplot2::expansion(mult = c(0.04, 0.02))
      )
      # 主图与风险表左侧边距一致，保证 x 刻度对齐；风险表左侧更宽以容纳
      # 竖排 "{index} quartile" + 彩色 Q (N=, E=)
      left_m <- 12
      if (inherits(p$plot, "ggplot")) {
        p$plot <- p$plot + sx +
          ggplot2::theme(
            plot.margin = ggplot2::margin(4, 16, 4, left_m)
          )
      }
      if (inherits(p$table, "ggplot")) {
        # 参考图：左侧竖排标题 + 彩色行标签 + 竖轴线/短刻度；底轴 Follow-up time
        # 注意：不要覆盖 axis.text.y（survminer 用彩色 element，强改会 merge 失败并回退无风险表）
        p$table <- p$table + sx +
          ggplot2::labs(x = xlab, y = legend_title_raw) +
          ggplot2::coord_cartesian(clip = "off") +
          ggplot2::theme(
            plot.margin = ggplot2::margin(8, 16, 8, left_m),
            plot.title = ggplot2::element_text(
              hjust = 0.5, face = "bold", family = ff, size = 11,
              margin = ggplot2::margin(2, 0, 6, 0)
            ),
            axis.title.x = ggplot2::element_text(family = ff, size = 11),
            axis.title.y = ggplot2::element_text(
              family = ff, size = 11, angle = 90, vjust = 0.5
            ),
            axis.line.x = ggplot2::element_line(colour = "black", linewidth = 0.45),
            axis.line.y = ggplot2::element_line(colour = "black", linewidth = 0.45),
            axis.ticks.x = ggplot2::element_line(colour = "black", linewidth = 0.35),
            axis.ticks.y = ggplot2::element_line(colour = "black", linewidth = 0.35),
            axis.ticks.length = grid::unit(3.5, "pt"),
            panel.border = ggplot2::element_blank(),
            panel.grid = ggplot2::element_blank()
          )
        if (isTRUE(legend_in_table)) {
          p$table <- p$table +
            ggplot2::labs(title = display_name, caption = NULL) +
            ggplot2::theme(
              plot.title = ggplot2::element_text(
                hjust = 0, face = "plain", size = 10, family = ff,
                margin = ggplot2::margin(0, 0, 4, 0)
              )
            )
        }
      }
    }
    if (exists("is_pub_profile", mode = "function") &&
        is_pub_profile(config, "mimic_inc_prog_sle_aki") &&
        exists("pub_figure_profile_apply_ggplot", mode = "function")) {
      if (inherits(p$plot, "ggplot")) {
        p$plot <- pub_figure_profile_apply_ggplot(p$plot, config)
      }
      if (inherits(p$table, "ggplot")) {
        p$table <- pub_figure_profile_apply_ggplot(p$table, config)
      }
    }
    if (exists("plotcase_style_apply_plot", mode = "function")) {
      p <- tryCatch(plotcase_style_apply_plot(p, config), error = function(e) p)
    }
    p
  }

  list(
    build = build_plot,
    risk_table = risk_tbl,
    fallback = fallback
  )
}

.kms02_save_single_km <- function(build_fn, risk_tbl, fallback, out_path, w, h,
                                   family = "Times New Roman") {
  last_err <- NULL
  for (spec in list(
    list(risk = risk_tbl, pval = TRUE),
    if (fallback) list(risk = risk_tbl, pval = FALSE) else NULL,
    if (fallback) list(risk = FALSE, pval = TRUE) else NULL
  )) {
    if (is.null(spec)) next
    ok <- tryCatch({
      .kms02_write_pdf_atomic(
        build_fn(spec$risk, spec$pval), out_path, w, h, family = family
      )
      fi <- file.info(out_path)
      !is.na(fi$size) && fi$size >= 200L
    }, error = function(e) {
      last_err <<- conditionMessage(e)
      FALSE
    })
    if (isTRUE(ok)) {
      if (!isTRUE(spec$risk) && isTRUE(risk_tbl)) {
        cli::cli_alert_warning(
          "KM risk table 写出失败已回退无风险表（{last_err %||% 'unknown'}）；请检查字体/theme。"
        )
      }
      return(invisible(out_path))
    }
  }
  ok_gg <- tryCatch({
    p <- NULL
    for (spec in list(
      list(risk = risk_tbl, pval = TRUE),
      list(risk = risk_tbl, pval = FALSE),
      list(risk = FALSE, pval = FALSE)
    )) {
      p <- tryCatch(build_fn(spec$risk, spec$pval), error = function(e) NULL)
      if (!is.null(p)) break
    }
    if (is.null(p)) stop("ggsurvplot 构建失败")
    comb <- tryCatch(
      survminer::arrange_ggsurvplot(p, print = FALSE),
      error = function(e) if (!is.null(p$plot)) p$plot else NULL
    )
    if (is.null(comb)) stop("arrange_ggsurvplot 失败")
    if (file.exists(out_path)) unlink(out_path, force = TRUE)
    ggplot2::ggsave(
      out_path, plot = comb, width = w, height = h,
      device = grDevices::cairo_pdf, family = family
    )
    fi <- file.info(out_path)
    !is.na(fi$size) && fi$size >= 200L
  }, error = function(e) {
    last_err <<- conditionMessage(e)
    FALSE
  })
  if (isTRUE(ok_gg)) return(invisible(out_path))
  stop("km_strata PDF 保存失败: ", last_err %||% "unknown", call. = FALSE)
}

block_km_strata <- function(ctx, ...) {
  suppressPackageStartupMessages({
    library(cli)
    library(dplyr)
  })

  cfg    <- ctx$config
  bl_cfg <- cfg$km_strata %||% list()
  km_cfg <- cfg$km %||% list()

  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data) || !is.data.frame(data)) {
    if (.kms02_should_pause(bl_cfg, "pause_on_no_figures", TRUE)) {
      .kms02_pause(ctx, "无分析数据。", "请先运行 imputation / data_clean。", NULL)
    }
    stop("km_strata: 无分析数据。")
  }
  # 若分层变量含 Subphenotype，从 df_final 合并
  df_lca <- ctx$results$df_final
  if (!is.null(df_lca) && is.data.frame(df_lca) && "Subphenotype" %in% names(df_lca)) {
    extra <- setdiff(names(df_lca), names(data))
    if (length(extra) > 0L) {
      rn_data <- rownames(data); rn_lca <- rownames(df_lca)
      if (!is.null(rn_data) && !is.null(rn_lca) && length(intersect(rn_data, rn_lca)) > 0L) {
        data <- merge(data, df_lca[, extra, drop = FALSE], by = "row.names", all.x = TRUE)
        rownames(data) <- data$Row.names; data$Row.names <- NULL
      } else if (nrow(df_lca) == nrow(data)) {
        data <- cbind(data, df_lca[, extra, drop = FALSE])
      }
    }
  }

  surv_cfg    <- cfg$survival %||% list()
  time_var    <- bl_cfg$time_var  %||% surv_cfg$time_var %||%
    stop("km_strata$time_var 未配置（且 survival$time_var 亦缺失）。")
  event_var   <- bl_cfg$event_var %||% surv_cfg$event_var %||%
    stop("km_strata$event_var 未配置（且 survival$event_var 亦缺失）。")
  event_val   <- bl_cfg$event_value %||% surv_cfg$event_value %||% 1
  time_div    <- as.numeric(bl_cfg$time_divisor %||% surv_cfg$time_divisor %||% 1)
  id_col      <- bl_cfg$id_column %||% cfg$data$id_column %||% NULL

  strata_defs <- bl_cfg$strata_defs %||% list()
  if (!is.list(strata_defs)) strata_defs <- list()

  strata_vars <- .kms02_resolve_strata_vars(bl_cfg, ctx)
  plot_vars <- strata_vars
  if (!length(plot_vars)) {
    stop("km_strata: strata_vars 为空（检查 strata_vars / strata_vars_by_branch 与 ctx$results$cox_branch）。")
  }
  branch <- as.character(ctx$results$cox_branch %||% "")[1L]
  if (nzchar(branch)) {
    cli::cli_alert_info("km_strata: cox_branch={branch} → 出图变量: {paste(plot_vars, collapse = ', ')}")
  }

  if (!all(c(time_var, event_var) %in% names(data))) {
    stop("km_strata: time_var / event_var 不在数据中。")
  }

  dat <- data.frame(data, stringsAsFactors = FALSE, check.names = FALSE)
  dat[[event_var]] <- as.numeric(.kms02_coerce_event_01(dat[[event_var]], cfg, event_var))
  if (!any(dat[[event_var]] == 1L, na.rm = TRUE)) {
    stop("km_strata: 事件列转换后无 event=1，请检查 analysis_group / reference_group。")
  }

  index_var <- .kms02_index_var_from_ctx(ctx, cfg, plot_vars[1L])

  def_cols <- intersect(names(strata_defs), plot_vars)
  for (out_col in def_cols) {
    # 已有 cox 写入的 Q1–Q4 / T1–T3 列时不要用 cut_quantile 覆盖（否则与 Table 2 N 不一致）
    if (out_col %in% names(dat) && is.factor(dat[[out_col]])) {
      lv <- as.character(levels(dat[[out_col]]))
      if (length(lv) >= 2L && all(lv %in% c("Q1", "Q2", "Q3", "Q4", "T1", "T2", "T3"))) {
        next
      }
    }
    fac <- .kms02_apply_strata_def(dat, out_col, strata_defs[[out_col]])
    if (!is.null(fac)) {
      levels(fac) <- .kms02_sanitize_legend(levels(fac))
      dat[[out_col]] <- fac
    }
  }

  derived_cols <- unique(c(
    if (!is.null(id_col) && id_col %in% names(dat)) id_col else character(0),
    plot_vars,
    time_var, event_var
  ))
  derived_cols <- intersect(derived_cols, names(dat))
  ctx$data$km_strata_derived <- dat[, derived_cols, drop = FALSE]
  ctx$results$km_strata_vars <- plot_vars

  # 对齐发表参考图：钢蓝 / 褐红 / 青绿 / 棕（四分位默认）
  palette <- bl_cfg$palette %||% km_cfg$palette %||%
    c("#54789C", "#903840", "#3AA6A0", "#8B5A2B", "#6B5B95")
  font_family <- bl_cfg$font_family %||% cfg$plot$font_family %||% "Times New Roman"
  if (exists("resolve_plot_font_family", mode = "function") &&
      isTRUE(capabilities("cairo"))) {
    # cairo 直接用系统 Times New Roman；不回退到 Helvetica/sans
    font_family <- as.character(font_family)[1L]
  } else if (exists("plot_font_from_config", mode = "function")) {
    font_family <- plot_font_from_config(cfg)
  }
  fig_dir <- ctx$output_dir_figures %||% file.path(ctx$output_dir, "Figures")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  plot_w <- bl_cfg$plot_width  %||% 10
  plot_h <- bl_cfg$plot_height %||% 8.5

  ev_col <- ".__km_event__"
  plot_col <- ".__km_plot_group__"
  time_expr <- if (time_div != 1) {
    paste0(time_var, "/", time_div)
  } else {
    time_var
  }

  n_ok <- 0L
  plot_list <- list()
  logrank_by_strata <- list()

  for (strata_col in plot_vars) {
    fac <- .kms02_prepare_strata_column(dat, strata_col, strata_defs, ctx, index_var)
    if (is.null(fac)) next

    rt_plot <- dat
    rt_plot[[plot_col]] <- fac
    rt_plot[[ev_col]] <- dat[[event_var]]
    if (any(is.na(rt_plot[[plot_col]]))) {
      rt_plot <- rt_plot[!is.na(rt_plot[[plot_col]]), , drop = FALSE]
    }
    if (nrow(rt_plot) < 2L || dplyr::n_distinct(rt_plot[[plot_col]]) < 2L) {
      cli::cli_alert_warning("{strata_col}: 有效分层不足，跳过")
      next
    }

    display_name <- gsub("_", " ", strata_col, fixed = TRUE)
    formula <- stats::as.formula(paste0(
      "Surv(", time_expr, ", ", ev_col, ") ~ ", plot_col
    ))

    pv_num <- .kms02_logrank_p_numeric(formula, rt_plot)
    logrank_by_strata[[strata_col]] <- pv_num
    alpha <- suppressWarnings(as.numeric(bl_cfg$logrank_alpha %||% 0.05)[1L])
    if (!is.finite(alpha)) alpha <- 0.05
    omit_ns_combined <- isTRUE(bl_cfg$combined_omit_nonsignificant %||% FALSE)
    is_sig <- is.finite(pv_num) && pv_num < alpha
    if (omit_ns_combined && !is_sig) {
      cli::cli_alert_info(
        "{strata_col}: Log-rank P={round(pv_num, 3)} ≥ {alpha}，不入合并 KM"
      )
    }

    pinfo <- .kms02_plot_one_strata(
      rt_plot, plot_col, display_name, formula, bl_cfg, palette, font_family, km_cfg,
      time_col = time_var, time_div = time_div,
      for_combined = FALSE, config = cfg
    )
    out_file <- .kms02_resolve_single_km_path(ctx, fig_dir, strata_col, bl_cfg, cfg)
    tryCatch({
      .kms02_save_single_km(
        pinfo$build, pinfo$risk_table, pinfo$fallback,
        out_file, plot_w, plot_h, family = font_family
      )
      n_ok <- n_ok + 1L
      cli::cli_alert_success("KM 已保存: {.file {basename(out_file)}}")
      if (exists("pub_mirror_saved", mode = "function")) {
        pub_mirror_saved(ctx, out_file)
      }
    }, error = function(e) {
      cli::cli_alert_warning("{strata_col} KM 保存失败: {e$message}")
    })

    if (isTRUE(bl_cfg$export_combined %||% TRUE) && (!omit_ns_combined || is_sig)) {
      pinfo_c <- .kms02_plot_one_strata(
        rt_plot, plot_col, display_name, formula, bl_cfg, palette, font_family, km_cfg,
        time_col = time_var, time_div = time_div,
        for_combined = TRUE, config = cfg
      )
      # 与单图一致：允许合并图带风险表（需 risk_table + risk_table_on_combined）
      plot_list[[strata_col]] <- pinfo_c$build(isTRUE(pinfo_c$risk_table), TRUE)
    }
  }

  if (isTRUE(bl_cfg$export_combined %||% TRUE) && length(plot_list) > 0L) {
    comb_kind <- as.character(bl_cfg$combined_figure_kind %||% "main_figure")[1L]
    if (!nzchar(comb_kind)) comb_kind <- "main_figure"
    comb_name <- bl_cfg$combined_filename %||%
      pub_figure_file(ctx, comb_kind, "Combined KM Plots")
    comb_path <- file.path(fig_dir, comb_name)
    n_panel <- length(plot_list)
    ## 未显式配置时：按面板数自动布局（4 张 → 2×2，避免默认 3×n 大空白）
    ncol_cfg <- bl_cfg$combined_ncol
    nrow_cfg <- bl_cfg$combined_nrow
    if (is.null(ncol_cfg) || !is.finite(as.numeric(ncol_cfg)[1L])) {
      ncol <- if (n_panel <= 1L) 1L else if (n_panel == 2L) 2L else if (n_panel <= 4L) 2L else if (n_panel <= 6L) 3L else 3L
    } else {
      ncol <- as.integer(ncol_cfg)[1L]
    }
    if (is.null(nrow_cfg) || !is.finite(as.numeric(nrow_cfg)[1L])) {
      nrow <- as.integer(ceiling(n_panel / max(1L, ncol)))
    } else {
      nrow <- as.integer(nrow_cfg)[1L]
    }
    ## 4 张且用户仍写着旧默认 3×3 时，纠成 2×2（可用 combined_force_grid=TRUE 关闭）
    if (!isTRUE(bl_cfg$combined_force_grid %||% FALSE) &&
        n_panel == 4L && identical(as.integer(ncol), 3L) &&
        (is.null(nrow_cfg) || identical(as.integer(nrow), 3L))) {
      ncol <- 2L
      nrow <- 2L
    }
    comb_w <- bl_cfg$combined_width %||% if (ncol <= 2L) 12 else 18
    comb_h <- bl_cfg$combined_height %||% if (nrow <= 2L) 10 else 23
    tryCatch({
      res <- survminer::arrange_ggsurvplots(
        plot_list, print = FALSE, ncol = ncol, nrow = nrow
      )
      .kms02_write_pdf_atomic(
        res, comb_path,
        comb_w,
        comb_h
      )
      cli::cli_alert_success("合并 KM 已保存: {.file {basename(comb_path)}}")
      if (exists("pub_mirror_saved", mode = "function")) {
        pub_mirror_saved(ctx, comb_path)
      }
    }, error = function(e) {
      cli::cli_alert_warning("合并 KM 失败: {e$message}")
    })
  }

  if (n_ok == 0L && .kms02_should_pause(bl_cfg, "pause_on_no_figures", TRUE)) {
    .kms02_pause(
      ctx, "km_strata 无有效 KM 图产出。",
      "检查 strata_vars / strata_defs、time/event 列及分层水平数。", NULL
    )
  }

  ctx$results$km_strata <- list(
    n_plots = n_ok,
    strata_vars = plot_vars,
    derived_columns = setdiff(derived_cols, c(time_var, event_var, id_col)),
    logrank_by_strata = logrank_by_strata
  )
  cli::cli_alert_success(
    "km_strata 完成: {n_ok} 张单图；ctx$data$km_strata_derived 已写入（{ncol(ctx$data$km_strata_derived)} 列）。"
  )
  ctx
}

register_block(
  "km_strata", block_km_strata,
  "多水平分层 KM：strata_defs 派生分组 → 批量出图 → km_strata_derived"
)
