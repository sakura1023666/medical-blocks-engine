###############################################################################
# literature_trajectory_joint.R — 双指标联合轨迹发病（GBMTM joint trajectory）
#
# 对标文献：Liu et al. Cardiovasc Diabetol 2026;25:207（ELSA TyG×肥胖联合轨迹）
# 统计内核：R/gbmtm_core.R（Nagin 多轨迹混合模型，EM 全信息，任意缺失波次局部独立）
#
# 设计口径（与 bespoke ELSA 脚本一致，已回写引擎）：
#   1) 轨迹定类在「master 宽表（含真缺失）」上拟合一次，每人得 class 标签；
#      EM 局部独立自动处理缺失波次，暴露本身不插补。
#   2) 协变量推断走引擎 MICE（config$imputation, m>=5）+ Rubin（mi_coxph）。
#      class 列作为操作层固定列，mi_complete_aligned 的 extra 机制每套自动带回。
#   3) 序贯 Cox Model1-4（文献四段式），结局可多组件；分位级联不适用
#      （暴露是 latent class 而非 Q1-Q4），用 class 哑变量，参照组 = 最低风险 T1。
#
# 入口函数：
#   tj_expand_index_waves()     单指标各波列 → 标准 <IDX>_w<k> 命名
#   tj_to_long()                宽表多指标多波 → (id, t, ind, y)
#   tj_rubin_vec()              标准 Rubin（向量 β / 对角 U），退化 Wald 处理
#   tj_class_dummies()          class 标签 → 参考 T1 的因子
#   tj_model_covariates()       从 config$joint_trajectory$model_sets 取协变量集
###############################################################################

#' 把宽表中各波指标列展开为 gbmtm 长表 (id, t, ind, y)
#' @param df 宽表数据框
#' @param inds 指标列表：list(name="tyg", cols=c("tyg_w2","tyg_w4","tyg_w6"), t=c(2,4,6))
#'             或简写：cols 已是 <name>_w<k>，自动按 t 排序
#' @param id_col ID 列名
tj_to_long <- function(df, inds, id_col = "id") {
  rows <- list()
  for (spec in inds) {
    nm <- spec$name
    cols <- spec$cols
    tt <- spec$t
    if (is.null(tt)) {
      tt <- vapply(cols, function(cn) {
        mm <- regmatches(cn, regexpr("w?[0-9]+$", cn))
        as.numeric(gsub("[^0-9]", "", mm))
      }, numeric(1))
    }
    ord <- order(tt)
    cols <- cols[ord]; tt <- tt[ord]
    for (j in seq_along(cols)) {
      if (!cols[j] %in% names(df)) {
        stop(sprintf("tj_to_long: 列 '%s' 不在数据中（指标 %s）", cols[j], nm), call. = FALSE)
      }
      rows[[length(rows) + 1L]] <- data.frame(
        id = as.character(df[[id_col]]),
        t = as.numeric(tt[j]),
        ind = nm,
        y = as.numeric(df[[cols[j]]]),
        stringsAsFactors = FALSE
      )
    }
  }
  d <- do.call(rbind, rows)
  d[!is.na(d$y), , drop = FALSE]
}

#' 标准 Rubin 合并：B = m×p 系数矩阵，U = m×p 各套方差（对角元）
#' 类间方差为 0（协变量全完整）→ 退化为 Wald 正态；返回 data.frame(est,se,lo,hi,p)
tj_rubin_vec <- function(B, U) {
  B <- as.matrix(B); U <- as.matrix(U)
  m <- nrow(B)
  if (m < 1L) return(NULL)
  if (m == 1L) {
    est <- as.numeric(B[1, , drop = TRUE]); se <- sqrt(as.numeric(U[1, , drop = TRUE]))
    out <- data.frame(est = est, se = se, lo = est - 1.96 * se, hi = est + 1.96 * se,
                      p = 2 * stats::pt(abs(est / pmax(se, 1e-300)), df = Inf, lower.tail = FALSE))
    rownames(out) <- colnames(B)
    return(out)
  }
  Qbar <- colMeans(B); Ubar <- colMeans(U); Bv <- apply(B, 2, stats::var)
  Bv[!is.finite(Bv)] <- 0
  T <- Ubar + (1 + 1 / m) * Bv
  dfold <- ifelse(Bv > 0, (m - 1) * (1 + Ubar / ((1 + 1 / m) * pmax(Bv, 1e-300))^2), 1e6)
  r <- (1 + 1 / m) * pmax(Bv, 1e-300) / T
  dfstar <- (dfold * r) / (r + (dfold + 3) / (dfold + 1))
  dfstar[!is.finite(dfstar) | r < 1e-10] <- Inf   # 无类间方差 → Wald 正态
  se <- sqrt(T)
  p <- 2 * stats::pt(abs(Qbar / pmax(se, 1e-300)), df = pmax(dfstar, 1), lower.tail = FALSE)
  out <- data.frame(est = Qbar, se = se, lo = Qbar - 1.96 * se, hi = Qbar + 1.96 * se, p = p)
  rownames(out) <- colnames(B)
  out
}

#' 区间删失随访窗（cloglog 敏感性用）：由"末次无事件访视列"重建 (L, R]
#' @param df  宽表（含访视月列，相对基线，0=基线）
#' @param visit_cols 访视时间列名向量（如 c("tvisit_w3","tvisit_w5")）
#' @param event 0/1 主事件向量；time 事件/删失时间（月）
#' @return data.frame L, R（type="interval2" 语义：event 行 R 有限，删失行 R=Inf）
tj_interval_windows <- function(df, visit_cols, event, time) {
  event <- as.integer(event); event[is.na(event)] <- 0L
  time  <- as.numeric(time)
  vs <- as.matrix(df[, visit_cols, drop = FALSE])
  vs <- apply(vs, 2, as.numeric)
  L <- numeric(length(event)); R <- numeric(length(event))
  for (i in seq_along(event)) {
    wv <- c(0, vs[i, !is.na(vs[i, ])])
    wv <- sort(unique(wv[wv >= 0]))
    ti <- time[i]
    if (event[i] == 1L && !is.na(ti) && ti > 0) {
      j <- which(wv >= ti)
      if (!length(j)) { L[i] <- ti; R[i] <- ti }        # 末次访视后事件：退化为点
      else {
        jj <- j[1]
        L[i] <- if (jj > 1) wv[jj - 1] else 0
        R[i] <- wv[jj]
        if (R[i] <= L[i]) { L[i] <- ti; R[i] <- ti }    # 与基线同窗：点事件
      }
    } else {
      # 删失（含无事件死亡/存活到底）：L=观测时间，R=Inf
      L[i] <- if (!is.na(ti) && ti > 0) ti else max(0, wv[length(wv)])
      R[i] <- Inf
    }
  }
  data.frame(L = L, R = R)
}

#' cloglog（Weibull PH 参数化）区间删失回归：survreg interval2 + dist=weibull
#' HR = exp(-coef/scale)（与 Cox PH 同向可比）。fit_hr 循环每套插补调用本函数。
tj_cloglog_fit <- function(d, fml_str) {
  f <- stats::as.formula(fml_str)
  fit <- tryCatch(suppressWarnings(survival::survreg(f, data = d, dist = "weibull")),
                  error = function(e) NULL)
  if (is.null(fit) || !length(fit$coef)) return(NULL)
  sc <- as.numeric(fit$scale)
  allcf <- stats::coef(fit)
  # survreg 系数名可能为 (Intercept)/Intercept + log(scale)；vcov 偶尔无 dimnames
  keep <- setdiff(names(allcf), c("(Intercept)", "Intercept", "log(scale)"))
  if (!length(keep)) return(NULL)
  Vfull <- stats::vcov(fit)
  if (is.null(dimnames(Vfull)) || !all(keep %in% rownames(Vfull)))
    dimnames(Vfull) <- list(names(allcf), names(allcf))
  V <- Vfull[keep, keep, drop = FALSE]
  cf <- allcf[keep]
  if (any(!is.finite(V))) return(NULL)
  list(est = -cf / sc, var = as.matrix(V) / sc^2)   # log-HR 尺度近似（delta，忽略 scale 方差）
}

#' class 整数标签 → 因子，参照组为升序风险最低类（T1）
#' @param lbl 字符标签向量（gbmtm_label 的 label 列，形如 T1/T2/...）
tj_class_factor <- function(lbl) {
  levs <- sort(unique(lbl))
  ref <- levs[1]
  factor(lbl, levels = levs)
}

#' 取文献四段式协变量集（config$joint_trajectory$model_sets）
#' 默认对齐 Liu 2026：M1 人口学 / M2 +生活方式 / M3 +共病 / M4 +药物+肺功能
tj_model_covariates <- function(bl) {
  ms <- bl$model_sets
  if (is.list(ms) && length(ms)) return(ms)
  list(
    model1 = bl$model1 %||% c("age", "sex", "race_white", "edu"),
    model2 = bl$model2 %||% c("age", "sex", "race_white", "edu", "smoke", "drink"),
    model3 = bl$model3 %||% c("age", "sex", "race_white", "edu", "smoke", "drink",
                              "hbp_d", "dm_d", "chol_d"),
    model4 = bl$model4 %||% c("age", "sex", "race_white", "edu", "smoke", "drink",
                              "hbp_d", "dm_d", "chol_d", "bpmed", "dmmed")
  )
}

#' 指标列名解析：把 config 指定的原始成分列按波展开，调用 00_index 公式重算指标
#' @param df 宽表
#' @param index_name 复合指标名（在 .idx_definitions 内）
#' @param waves 波次号向量
#' @param wave_suffix 默认 "_w"
#' @param root 引擎根（source 00_index 用）
#' @return 新增各波指标列 <index_name>_w<k> 的 data.frame；缺成分则返回 NULL
tj_calc_index_waves <- function(df, index_name, waves, wave_suffix = "_w", root = getwd()) {
  idx_path <- file.path(root, "Blocks/00_index/01block_index.R")
  if (file.exists(idx_path)) source(idx_path, local = FALSE)
  if (!exists("pipeline_index_definition_map", mode = "function")) {
    cli::cli_alert_warning("tj_calc_index_waves: 00_index 公式表不可用，按现有列名回退")
    return(df)
  }
  dmap <- pipeline_index_definition_map()
  expr <- dmap[[index_name]]
  if (is.null(expr)) {
    cli::cli_alert_danger("tj_calc_index_waves: '{index_name}' 不在复合指标定义表")
    return(NULL)
  }
  comp <- all.vars(stats::as.formula(paste0("~", expr)))
  for (w in waves) {
    suffixed <- paste0(comp, wave_suffix, w)
    miss <- setdiff(suffixed, names(df))
    if (length(miss)) {
      cli::cli_alert_danger("指标 {index_name} 波 {w} 缺成分列: {paste(miss, collapse=', ')}")
      next
    }
    env <- .tj_comp_env(df, comp, suffixed)
    val <- tryCatch(eval(parse(text = expr), envir = env),
                    error = function(e) NULL)
    if (is.null(val) || length(val) != nrow(df)) {
      cli::cli_alert_danger("指标 {index_name} 波 {w} 公式求值失败")
      next
    }
    df[[paste0(index_name, wave_suffix, w)]] <- as.numeric(val)
  }
  df
}

# 把公式裸成分名 comp 映射到本波已加后缀的成分列 suffixed（同序），返回求值环境
.tj_comp_env <- function(df, comp, suffixed) {
  stopifnot(length(comp) == length(suffixed))
  e <- new.env(parent = globalenv())
  for (i in seq_along(comp)) assign(comp[i], as.numeric(df[[suffixed[i]]]), envir = e)
  e
}

###############################################################################
# ---- 发表层 helper（Block 06 用）：Times 字体 / KM / 森林 / 轨迹面板 / 表 ----
###############################################################################

tj_pub_font <- function(config = NULL) {
  pref <- "Times New Roman"
  if (is.list(config)) {
    p1 <- config$pub_figures$font %||% config$pub$font %||% NULL
    if (!is.null(p1) && is.character(p1) && nzchar(p1)) pref <- p1
  } else if (is.character(config) && nzchar(config)) pref <- config
  if (exists("resolve_plot_font_family", mode = "function")) {
    fam <- tryCatch(resolve_plot_font_family(pref), error = function(e) NULL)
    if (is.character(fam) && nzchar(fam)) return(fam[1L])
  }
  "serif"
}

tj_theme <- function(fam = "serif", base = 11) {
  ggplot2::theme_classic(base_size = base, base_family = fam) +
    ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", family = fam),
                   legend.text = ggplot2::element_text(family = fam),
                   legend.title = ggplot2::element_blank())
}

#' 轨迹类别 × 结局 KM 曲线（survminer ggsurvplot 兼容旧版参数 + log-rank P）
tj_km_pdf <- function(df, gv, ev, tm, out_pdf, title, fam, time_unit_lab = "Follow-up (months)",
                      breaks = NULL, time_scale = c("raw", "wave"), n_waves = 3L) {
  time_scale <- match.arg(time_scale)
  suppressMessages(library(survival))
  d <- df[!is.na(df[[gv]]), , drop = FALSE]
  d$.ev <- as.integer(ev[match(rownames(d), rownames(df))])
  d$.tm <- as.numeric(tm[match(rownames(d), rownames(df))])
  d <- d[!is.na(d$.tm) & d$.tm > 0, , drop = FALSE]
  d[[gv]] <- factor(d[[gv]])
  if (nlevels(d[[gv]]) < 2) return(invisible(FALSE))
  # 波次横轴：将随访时间线性映射到 Examination wave 1..n_waves（保留事件先后次序）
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
  # 预构造 formula 对象并用 bquote 内联进调用（勿直接 survfit(km_fml)）：
  # survfit 会在 sfit$call 保存未求值表达式；若 call 里只是变量名（symbol），
  # ggsurvplot 内部对 call$formula 再取 [[2]] 会报
  # "object of type 'symbol' is not subsettable"，被 tryCatch 吞掉后
  # 跌回无风险表回退分支（旧 KM 图 P0：缺 Number at risk + 图上 NA）。
  km_fml <- stats::as.formula(paste0("survival::Surv(.tm, .ev) ~ ", gv))
  sfit <- eval(bquote(survival::survfit(.(km_fml), data = d)))
  lr <- survival::survdiff(km_fml, data = d)
  pval <- stats::pchisq(lr$chisq, df = length(lr$n) - 1, lower.tail = FALSE)
  .fmt_lr_p <- function(p) {
    if (!is.finite(p)) return("NA")
    if (p < 0.001) "< 0.001" else sprintf("= %.3f", p)
  }
  # 三类及以上：图注同时报 overall + 最低 vs 最高（T1 vs Tk）两两 log-rank
  sub_lr <- sprintf("Overall log-rank P %s", .fmt_lr_p(pval))
  lv_g <- levels(d[[gv]])
  if (length(lv_g) >= 3L) {
    lo_hi <- c(lv_g[1L], lv_g[length(lv_g)])
    d_pw <- d[as.character(d[[gv]]) %in% lo_hi, , drop = FALSE]
    d_pw[[gv]] <- factor(as.character(d_pw[[gv]]), levels = lo_hi)
    lr_pw <- tryCatch(survival::survdiff(km_fml, data = d_pw), error = function(e) NULL)
    if (!is.null(lr_pw)) {
      p_pw <- stats::pchisq(lr_pw$chisq, df = 1L, lower.tail = FALSE)
      sub_lr <- paste0(sub_lr, sprintf("; %s vs %s P %s", lo_hi[1], lo_hi[2], .fmt_lr_p(p_pw)))
    }
  }
  cols <- scales::hue_pal()(nlevels(d[[gv]]))
  # 展示名：图例与风险表行名去掉 "grp_NLR=" 编程前缀（禁下划线、禁列名上图）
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
  # 发病终点：KM 的 S(t) = 尚未发生结局的概率，禁写 Survival（易被读成死亡幸存）
  ylab_km <- "Event-free probability"
  if (requireNamespace("survminer", quietly = TRUE)) {
    gs_args <- list(
      fit = sfit, data = d, risk.table = TRUE, palette = cols,
      xlab = time_unit_lab, ylab = ylab_km,
      legend.title = "", ggtheme = tj_theme(fam),
      risk.table.height = 0.28, fontsize = 3.6)
    if (!is.null(breaks) && length(breaks)) {
      gs_args$break.time.by <- if (length(breaks) >= 2L) diff(range(breaks)) / (length(breaks) - 1L) else 1
      gs_args$xlim <- range(breaks)
      gs_args$risk.table.xlab <- time_unit_lab
    }
    p <- tryCatch(do.call(survminer::ggsurvplot, gs_args),
      error = function(e) {message("tj_km_pdf survminer ERR: ", conditionMessage(e)); NULL})
    if (!is.null(p)) {
      if (exists("pipeline_pdf_device", mode = "function")) {
        pipeline_pdf_device(out_pdf, 6.4, 5.0, family = fam)
      } else {
        grDevices::cairo_pdf(out_pdf, width = 6.4, height = 5.0, family = fam)
      }
      on.exit(grDevices::dev.off(), add = TRUE)
      p$plot <- p$plot + ggplot2::labs(
        title = title,
        subtitle = sub_lr,
        x = time_unit_lab,
        y = ylab_km)
      if (!is.null(breaks) && length(breaks)) {
        p$plot <- p$plot + ggplot2::scale_x_continuous(breaks = breaks, limits = range(breaks))
      }
      print(p, newpage = FALSE)
      return(invisible(TRUE))
    }
  }
  # survminer 不可用/失败 → 纯 ggplot 阶梯曲线（无 risk table）
  snames <- as.character(sfit$strata)
  g_lab <- sub("^[^=]*=", "", snames)
  curve <- data.frame(
    t = as.numeric(sfit$time), s = as.numeric(sfit$surv),
    lo = as.numeric(sfit$lower), hi = as.numeric(sfit$upper),
    class = rep(g_lab, as.integer(sfit$strata)))
  curve <- curve[is.finite(curve$s), ]
  curve$class <- factor(curve$class, levels = levels(d[[gv]]))
  gg <- ggplot2::ggplot(curve, ggplot2::aes(x = t, y = s, color = class)) +
    ggplot2::geom_step(direction = "vh", linewidth = 0.9) +
    ggplot2::scale_color_manual(values = cols, name = "Trajectory class") +
    ggplot2::coord_cartesian(ylim = c(0, 1)) +
    ggplot2::labs(title = title,
      subtitle = sub_lr,
      x = time_unit_lab, y = ylab_km) +
    tj_theme(fam) + ggplot2::theme(legend.position = "top")
  if (!is.null(breaks) && length(breaks)) {
    gg <- gg + ggplot2::scale_x_continuous(breaks = breaks, limits = range(breaks))
  }
  ggplot2::ggsave(out_pdf, gg, width = 6.2, height = 4.6, device = grDevices::cairo_pdf)
  invisible(TRUE)
}

#' HR 森林图（多 class × 多 model 行；log 刻度）
#' 行数多时自动同页分列（单页长边 ≤ ~10.5 in，满足 pub_figure_three_formats 几何门控）
tj_forest_pdf <- function(rows_df, out_pdf, title, fam, ref_lab = "Reference (T1)",
                          xlim = NULL) {
  rows_df <- rows_df[!is.na(rows_df$HR), , drop = FALSE]
  if (!nrow(rows_df)) return(invisible(FALSE))
  # 调用方已按展示序排好行（factor 反转后首行在顶部）；记录自顶向下顺序
  top_order <- as.character(rows_df$lab)
  if (is.factor(rows_df$lab)) top_order <- levels(rev(rows_df$lab))
  lim <- xlim %||% c(max(0.05, min(rows_df$lo) * 0.8), max(rows_df$hi) * 1.25)
  one_panel <- function(sub, ord_levels, with_axes = TRUE) {
    # ggplot y 因子首水平在底部 → 自顶向下显示顺序 = rev(ord_levels)
    sub$lab <- factor(as.character(sub$lab), levels = rev(ord_levels))
    gg <- ggplot2::ggplot(sub, ggplot2::aes(x = HR, y = lab)) +
      ggplot2::geom_vline(xintercept = 1, linetype = 2, color = "grey40") +
      ggplot2::geom_errorbarh(ggplot2::aes(xmin = lo, xmax = hi), height = 0.18,
                              color = "#2C5F8A") +
      ggplot2::geom_point(size = 2.6, color = "#C0392B") +
      ggplot2::scale_x_log10(limits = lim) +
      ggplot2::annotation_logticks(sides = "b", short = ggplot2::unit(0.8, "mm"),
                                   mid = ggplot2::unit(1.2, "mm")) +
      ggplot2::labs(x = if (with_axes) "Hazard ratio (95% CI, log scale)" else NULL,
                    y = NULL) +
      tj_theme(fam) +
      ggplot2::theme(axis.text.x = ggplot2::element_text(family = fam),
                     axis.ticks = ggplot2::element_line(),
                     panel.background = ggplot2::element_rect(fill = "white", color = NA),
                     plot.background = ggplot2::element_rect(fill = "white", color = NA))
    gg
  }
  n <- nrow(rows_df)
  row_h <- 0.3
  max_h <- 10.4  # 单页高上限（max_edge_in 默认 11 内留边）
  per_panel <- max(6L, floor((max_h - 1.9) / row_h))
  ncols <- if (n <= per_panel) 1L else ceiling(n / per_panel)
  if (ncols == 1L) {
    ggplot2::ggsave(out_pdf,
                    one_panel(rows_df, top_order) + ggplot2::labs(title = title),
                    width = 6.6, height = max(2.2, row_h * n + 1.4),
                    device = grDevices::cairo_pdf)
  } else {
    grp <- rep(seq_len(ncols), each = per_panel, length.out = n)
    pans <- lapply(split(seq_len(n), grp),
                   function(ii) one_panel(rows_df[ii, , drop = FALSE], top_order[ii], with_axes = TRUE))
    # patchwork 先 attach 再用 +（避免 plot_annotation 泄 sans → Layer A4 P0）；
    # 整图标题放入第一面板 plot.title
    pans[[1]] <- pans[[1]] + ggplot2::labs(title = title)
    suppressMessages(requireNamespace("patchwork", quietly = TRUE))
    if (!("package:patchwork" %in% search())) attachNamespace("patchwork")
    comb <- Reduce(function(a, b) a + b, pans) +
      patchwork::plot_layout(ncol = min(2L, ncols))
    W <- min(10.4, 5.2 * min(2L, ncols))
    H <- row_h * per_panel * ceiling(ncols / 2) + 2.4
    ggplot2::ggsave(out_pdf, comb, width = W, height = H,
                    device = grDevices::cairo_pdf)
  }
  invisible(TRUE)
}

#' GBMTM 类别均值曲线面板（z 分数 × 波次；每指标一面板）
tj_traj_panel <- function(fitobj, ind, out_pdf, fam, panel_title) {
  lab <- fitobj$label_tab
  cm <- fitobj$fit$class_map
  d <- fitobj$long
  d$class <- as.integer(cm[match(d$id, names(cm))])
  agg <- stats::aggregate(list(z = d$z), list(ind = d$ind, t = d$t, class = d$class), mean)
  agg <- agg[agg$ind == ind, , drop = FALSE]
  if (!nrow(agg)) return(invisible(FALSE))
  agg$cls <- factor(paste0("T", agg$class), levels = sort(unique(paste0("T", agg$class))))
  gg <- ggplot2::ggplot(agg, ggplot2::aes(x = t, y = z, group = cls, color = cls)) +
    ggplot2::geom_line(linewidth = 1) + ggplot2::geom_point(size = 2.4) +
    ggplot2::scale_x_continuous(breaks = sort(unique(agg$t)), name = "Examination wave") +
    ggplot2::scale_y_continuous(name = "Standardized value (z)") +
    ggplot2::labs(title = panel_title,
                  subtitle = "Class-specific mean trajectories on the z-score scale") +
    ggplot2::scale_color_brewer(palette = "Dark2", name = "Trajectory class") +
    tj_theme(fam) +
    ggplot2::theme(legend.position = "top")
  ggplot2::ggsave(out_pdf, gg, width = 4.3, height = 3.6, device = grDevices::cairo_pdf)
  invisible(TRUE)
}

#' 基线按轨迹类别 Table1（连续 mean(SD)/中位 IQR + 分类 n(%) + P）
#' 文献 Table 1 口径：按发病/未发病分层 + Overall + P + SMD
#' （连续：median [IQR]；二分类/多分类：n (%)；排除纵向波次列由调用方保证）
tj_table1_by_outcome <- function(df, event, cont_vars, cat_vars,
                                 case_lab = "Event", ctrl_lab = "Non-event",
                                 var_labels = NULL, tail_cont = NULL) {
  ev <- as.integer(event)
  if (length(ev) != nrow(df)) stop("tj_table1_by_outcome: event length mismatch")
  ok <- !is.na(ev)
  df <- df[ok, , drop = FALSE]; ev <- ev[ok]
  n0 <- sum(ev == 0L); n1 <- sum(ev == 1L); nA <- length(ev)
  .vlab <- function(v) {
    if (!is.null(var_labels) && v %in% names(var_labels)) return(var_labels[[v]])
    if (exists("pipeline_display_label", mode = "function"))
      return(tryCatch(pipeline_display_label(v), error = function(e) gsub("[_.]", " ", v)))
    gsub("[_.]", " ", v)
  }
  .fmt_cont <- function(x) {
    x <- suppressWarnings(as.numeric(x)); x <- x[is.finite(x)]
    if (!length(x)) return("")
    qs <- stats::quantile(x, c(0.25, 0.5, 0.75), na.rm = TRUE, names = FALSE)
    sprintf("%.2f [%.2f, %.2f]", qs[2], qs[1], qs[3])
  }
  .fmt_cat_level <- function(x, lev) {
    n <- sum(as.character(x) == lev, na.rm = TRUE)
    d <- sum(!is.na(x))
    if (!d) return("")
    sprintf("%d (%.1f)", n, 100 * n / d)
  }
  .smd_cont <- function(x0, x1) {
    x0 <- suppressWarnings(as.numeric(x0)); x1 <- suppressWarnings(as.numeric(x1))
    x0 <- x0[is.finite(x0)]; x1 <- x1[is.finite(x1)]
    if (length(x0) < 2L || length(x1) < 2L) return(NA_real_)
    m0 <- mean(x0); m1 <- mean(x1)
    s0 <- stats::sd(x0); s1 <- stats::sd(x1)
    sp <- sqrt((s0^2 + s1^2) / 2)
    if (!is.finite(sp) || sp == 0) return(NA_real_)
    (m1 - m0) / sp
  }
  .smd_bin <- function(x0, x1, lev) {
    p0 <- mean(as.character(x0) == lev, na.rm = TRUE)
    p1 <- mean(as.character(x1) == lev, na.rm = TRUE)
    if (!is.finite(p0) || !is.finite(p1)) return(NA_real_)
    den <- sqrt((p0 * (1 - p0) + p1 * (1 - p1)) / 2)
    if (!is.finite(den) || den == 0) return(NA_real_)
    (p1 - p0) / den
  }
  .p_cont <- function(x, g) {
    suppressWarnings(tryCatch(stats::wilcox.test(x ~ g)$p.value, error = function(e) NA_real_))
  }
  .p_cat <- function(x, g) tj_joint_cat_pvalue(x, g)
  .fmt_p <- function(p) {
    if (!is.finite(p)) return("-")
    if (p < 0.001) "<0.001" else sprintf("%.3f", p)
  }
  .fmt_smd <- function(s) if (!is.finite(s)) "-" else sprintf("%.3f", abs(s))
  rows <- list()
  gfac <- factor(ev, levels = c(0L, 1L))
  .add_cont_outcome <- function(v) {
    if (!v %in% names(df)) return(invisible())
    x <- suppressWarnings(as.numeric(df[[v]]))
    if (all(is.na(x))) return(invisible())
    rows[[length(rows) + 1L]] <<- data.frame(
      Variable = .vlab(v), Category = "",
      Overall = .fmt_cont(x),
      Ctrl = .fmt_cont(x[ev == 0L]),
      Case = .fmt_cont(x[ev == 1L]),
      P = .fmt_p(.p_cont(x, gfac)),
      SMD = .fmt_smd(.smd_cont(x[ev == 0L], x[ev == 1L])),
      stringsAsFactors = FALSE, check.names = FALSE)
  }
  for (v in setdiff(cont_vars, tail_cont %||% character(0))) .add_cont_outcome(v)
  for (v in cat_vars) {
    if (!v %in% names(df)) next
    x <- df[[v]]
    if (all(is.na(x))) next
    # 二值 0/1 优先按 Yes 行展示；否则逐水平
    ux <- unique(as.character(stats::na.omit(x)))
    is01 <- all(ux %in% c("0", "1", "TRUE", "FALSE", "Yes", "No", "yes", "no"))
    p_v <- .fmt_p(.p_cat(x, gfac))
    if (is01) {
      # 二值按 No / Yes 两行（与主文 Table 1 同构）；P/SMD 只写在首行
      lev_no <- if (any(ux %in% c("0", "FALSE", "No", "no"))) {
        intersect(c("0", "FALSE", "No", "no"), ux)[1]
      } else ux[1]
      lev_yes <- if (any(ux %in% c("1", "TRUE", "Yes", "yes"))) {
        intersect(c("1", "TRUE", "Yes", "yes"), ux)[1]
      } else setdiff(ux, lev_no)[1]
      for (j in seq_along(c(lev_no, lev_yes))) {
        lev <- c(lev_no, lev_yes)[j]
        cat_disp <- if (as.character(lev) %in% c("1", "TRUE", "true", "Yes", "yes")) "Yes" else
          if (as.character(lev) %in% c("0", "FALSE", "false", "No", "no")) "No" else as.character(lev)
        rows[[length(rows) + 1L]] <- data.frame(
          Variable = if (j == 1L) .vlab(v) else "", Category = cat_disp,
          Overall = .fmt_cat_level(x, lev),
          Ctrl = .fmt_cat_level(x[ev == 0L], lev),
          Case = .fmt_cat_level(x[ev == 1L], lev),
          P = if (j == 1L) p_v else "",
          SMD = if (j == 1L) .fmt_smd(.smd_bin(x[ev == 0L], x[ev == 1L], lev_yes)) else "",
          stringsAsFactors = FALSE, check.names = FALSE)
      }
    } else {
      levs <- sort(unique(as.character(stats::na.omit(x))))
      for (j in seq_along(levs)) {
        lev <- levs[j]
        rows[[length(rows) + 1L]] <- data.frame(
          Variable = if (j == 1L) .vlab(v) else "", Category = lev,
          Overall = .fmt_cat_level(x, lev),
          Ctrl = .fmt_cat_level(x[ev == 0L], lev),
          Case = .fmt_cat_level(x[ev == 1L], lev),
          P = if (j == 1L) p_v else "",
          SMD = if (j == 1L) .fmt_smd(.smd_bin(x[ev == 0L], x[ev == 1L], lev)) else "",
          stringsAsFactors = FALSE, check.names = FALSE)
      }
    }
  }
  for (v in intersect(as.character(tail_cont %||% character(0)), cont_vars))
    .add_cont_outcome(v)
  out <- do.call(rbind, rows)
  names(out) <- c("Variable", "Category",
                  sprintf("Overall (n = %s)", format(nA, big.mark = ",")),
                  sprintf("%s (n = %s)", ctrl_lab, format(n0, big.mark = ",")),
                  sprintf("%s (n = %s)", case_lab, format(n1, big.mark = ",")),
                  "P value", "SMD")
  out
}

#' 从宽表自动挑 Table1 变量：去掉纵向波次、ID/结局/轨迹类列
tj_table1_auto_vars <- function(df, waves = 1:3, wave_inds = character(0),
                                extra_exclude = character(0)) {
  nm <- names(df)
  wave_pat <- paste0("_(", paste(as.integer(waves), collapse = "|"), ")$")
  is_wave <- grepl(wave_pat, nm) & (
    !length(wave_inds) | grepl(paste0("^(", paste(wave_inds, collapse = "|"), ")_"), nm))
  # 无 inds 名单时：凡 *_1/_2/_3 都当波次
  if (!length(wave_inds)) is_wave <- grepl(wave_pat, nm)
  drop <- unique(c(
    nm[is_wave],
    extra_exclude,
    grep("^(id|ID|\\.tj_row_id|pe_event|pe_time|grp_)", nm, value = TRUE),
    intersect(c("Diagnosis", "Group", "fustatus", "futime"), nm)
  ))
  keep <- setdiff(nm, drop)
  # 拆连续 / 分类
  cont <- character(0); cat <- character(0)
  for (v in keep) {
    x <- df[[v]]
    if (is.numeric(x) || is.integer(x)) {
      ux <- unique(stats::na.omit(x))
      if (length(ux) <= 5L && all(ux %in% c(0, 1))) cat <- c(cat, v) else cont <- c(cont, v)
    } else if (is.factor(x) || is.character(x) || is.logical(x)) {
      cat <- c(cat, v)
    }
  }
  list(cont = cont, cat = cat, dropped = drop)
}

#' 分类变量 P：期望频数均 ≥5 用卡方，否则 Fisher 精确检验。
#' 精确检验失败时才用固定种子 Monte Carlo（B=10000），保证同数据可复现。
tj_joint_cat_pvalue <- function(x, g) {
  suppressWarnings(tryCatch({
    tb <- table(factor(x), factor(g))
    if (any(dim(tb) < 2L)) return(NA_real_)
    chi <- suppressWarnings(stats::chisq.test(tb))
    use_fisher <- any(!is.finite(chi$expected)) || any(chi$expected < 5)
    if (!use_fisher) return(unname(chi$p.value))
    exact <- tryCatch(stats::fisher.test(tb)$p.value, error = function(e) NA_real_)
    if (is.finite(exact)) return(unname(exact))
    set.seed(42L)
    unname(stats::fisher.test(tb, simulate.p.value = TRUE, B = 10000)$p.value)
  }, error = function(e) NA_real_))
}

tj_table1_by_class <- function(df, gv, cont_vars, cat_vars, class_order = NULL,
                               var_labels = NULL, event = NULL,
                               case_lab = "Event", tail_cont = NULL) {
  lv <- class_order %||% sort(unique(as.character(stats::na.omit(df[[gv]]))))
  keep <- !is.na(df[[gv]])
  df <- df[keep, , drop = FALSE]
  df[[gv]] <- factor(as.character(df[[gv]]), levels = lv)
  n_all <- nrow(df)
  n_lv <- vapply(lv, function(z) sum(df[[gv]] == z), integer(1))
  .vlab <- function(v) {
    if (!is.null(var_labels) && v %in% names(var_labels)) return(var_labels[[v]])
    if (exists("pipeline_display_label", mode = "function"))
      return(tryCatch(pipeline_display_label(v), error = function(e) gsub("[_.]", " ", v)))
    gsub("[_.]", " ", v)
  }
  .fmt_cont <- function(x) {
    x <- suppressWarnings(as.numeric(x)); x <- x[is.finite(x)]
    if (!length(x)) return("")
    qs <- stats::quantile(x, c(0.25, 0.5, 0.75), na.rm = TRUE, names = FALSE)
    sprintf("%.2f [%.2f, %.2f]", qs[2], qs[1], qs[3])
  }
  .fmt_cat_level <- function(x, lev) {
    n <- sum(as.character(x) == as.character(lev), na.rm = TRUE)
    d <- sum(!is.na(x))
    if (!d) return("")
    sprintf("%d (%.1f)", n, 100 * n / d)
  }
  .smd_cont_pair <- function(a, b) {
    a <- suppressWarnings(as.numeric(a)); b <- suppressWarnings(as.numeric(b))
    a <- a[is.finite(a)]; b <- b[is.finite(b)]
    if (length(a) < 2L || length(b) < 2L) return(NA_real_)
    sp <- sqrt((stats::sd(a)^2 + stats::sd(b)^2) / 2)
    if (!is.finite(sp) || sp == 0) return(NA_real_)
    (mean(b) - mean(a)) / sp
  }
  .smd_bin_pair <- function(a, b, lev) {
    p0 <- mean(as.character(a) == as.character(lev), na.rm = TRUE)
    p1 <- mean(as.character(b) == as.character(lev), na.rm = TRUE)
    if (!is.finite(p0) || !is.finite(p1)) return(NA_real_)
    den <- sqrt((p0 * (1 - p0) + p1 * (1 - p1)) / 2)
    if (!is.finite(den) || den == 0) return(NA_real_)
    (p1 - p0) / den
  }
  .max_smd_cont <- function(v) {
    sm <- numeric(0)
    for (i in seq_along(lv)) for (j in seq_along(lv)) if (j > i) {
      sm <- c(sm, abs(.smd_cont_pair(df[[v]][df[[gv]] == lv[i]],
                                    df[[v]][df[[gv]] == lv[j]])))
    }
    if (!length(sm) || all(!is.finite(sm))) NA_real_ else max(sm, na.rm = TRUE)
  }
  .max_smd_bin <- function(x, lev) {
    sm <- numeric(0)
    for (i in seq_along(lv)) for (j in seq_along(lv)) if (j > i) {
      sm <- c(sm, abs(.smd_bin_pair(x[df[[gv]] == lv[i]], x[df[[gv]] == lv[j]], lev)))
    }
    if (!length(sm) || all(!is.finite(sm))) NA_real_ else max(sm, na.rm = TRUE)
  }
  .fmt_p <- function(p) {
    if (!is.finite(p)) return("-")
    if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
    if (p < 0.001) "<0.001" else sprintf("%.3f", p)
  }
  .fmt_smd <- function(s) if (!is.finite(s)) "-" else sprintf("%.3f", s)
  .p_cont <- function(x) {
    suppressWarnings(tryCatch(stats::kruskal.test(x ~ df[[gv]])$p.value,
                              error = function(e) NA_real_))
  }
  .p_cat <- function(x) tj_joint_cat_pvalue(x, df[[gv]])
  rows <- list()
  add_row <- function(...) {
    rows[[length(rows) + 1L]] <<- data.frame(..., stringsAsFactors = FALSE, check.names = FALSE)
  }
  empty_cls <- function() stats::setNames(rep("", length(lv)), lv)
  .add_cont_class <- function(v) {
    if (!v %in% names(df)) return(invisible())
    x <- suppressWarnings(as.numeric(df[[v]]))
    if (all(is.na(x))) return(invisible())
    cls_vals <- empty_cls()
    for (z in lv) cls_vals[[z]] <- .fmt_cont(x[df[[gv]] == z])
    rec <- list(Variable = .vlab(v), Category = "",
                Overall = .fmt_cont(x))
    for (z in lv) rec[[z]] <- cls_vals[[z]]
    rec$P <- .fmt_p(.p_cont(x))
    rec$SMD <- .fmt_smd(.max_smd_cont(v))
    add_row(rec)
  }
  for (v in setdiff(cont_vars, tail_cont %||% character(0))) .add_cont_class(v)
  for (v in cat_vars) {
    if (!v %in% names(df)) next
    x <- df[[v]]
    if (all(is.na(x))) next
    ux <- unique(as.character(stats::na.omit(x)))
    is01 <- all(ux %in% c("0", "1", "TRUE", "FALSE", "Yes", "No", "yes", "no"))
    p_v <- .fmt_p(.p_cat(x))
    if (is01) {
      lev_no <- if (any(ux %in% c("0", "FALSE", "No", "no")))
        intersect(c("0", "FALSE", "No", "no"), ux)[1] else ux[1]
      lev_yes <- if (any(ux %in% c("1", "TRUE", "Yes", "yes")))
        intersect(c("1", "TRUE", "Yes", "yes"), ux)[1] else setdiff(ux, lev_no)[1]
      levs <- c(lev_no, lev_yes)
      for (j in seq_along(levs)) {
        lev <- levs[j]
        cat_disp <- if (as.character(lev) %in% c("1", "TRUE", "true", "Yes", "yes")) "Yes" else "No"
        rec <- list(Variable = if (j == 1L) .vlab(v) else "", Category = cat_disp,
                    Overall = .fmt_cat_level(x, lev))
        for (z in lv) rec[[z]] <- .fmt_cat_level(x[df[[gv]] == z], lev)
        rec$P <- if (j == 1L) p_v else ""
        rec$SMD <- if (j == 1L) .fmt_smd(.max_smd_bin(x, lev_yes)) else ""
        add_row(rec)
      }
    } else {
      levs <- sort(unique(as.character(stats::na.omit(x))))
      for (j in seq_along(levs)) {
        lev <- levs[j]
        rec <- list(Variable = if (j == 1L) .vlab(v) else "", Category = lev,
                    Overall = .fmt_cat_level(x, lev))
        for (z in lv) rec[[z]] <- .fmt_cat_level(x[df[[gv]] == z], lev)
        rec$P <- if (j == 1L) p_v else ""
        rec$SMD <- if (j == 1L) .fmt_smd(.max_smd_bin(x, lev)) else ""
        add_row(rec)
      }
    }
  }
  for (v in intersect(as.character(tail_cont %||% character(0)), cont_vars))
    .add_cont_class(v)
  if (!is.null(event) && length(event) == length(keep)) {
    ev <- as.integer(event[keep])
    p_v <- .fmt_p(.p_cat(ev))
    for (j in 1:2) {
      lev <- j - 1L
      rec <- list(Variable = if (j == 1L) paste0("Incident ", case_lab) else "",
                  Category = if (lev == 0L) "No" else "Yes",
                  Overall = .fmt_cat_level(ev, lev))
      for (z in lv) rec[[z]] <- .fmt_cat_level(ev[df[[gv]] == z], lev)
      rec$P <- if (j == 1L) p_v else ""
      rec$SMD <- if (j == 1L) .fmt_smd(.max_smd_bin(ev, 1L)) else ""
      add_row(rec)
    }
  }
  out <- do.call(rbind, lapply(rows, function(r) as.data.frame(r, stringsAsFactors = FALSE)))
  names(out)[names(out) == "Overall"] <- sprintf("Overall (n = %s)", format(n_all, big.mark = ","))
  for (z in lv) {
    names(out)[names(out) == z] <- sprintf("%s (n = %s)", z, format(n_lv[[z]], big.mark = ","))
  }
  names(out)[names(out) == "P"] <- "P value"
  out
}

#' 软件版本 txt（联合轨迹发病口径；含 R + mice/survival/gbmtm 内核说明）
tj_write_software_versions <- function(out_dir, extra = character(0)) {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  pkgs <- c("mice", "survival", "survminer", "ggplot2", "scales", "openxlsx")
  lines <- c("Statistical software and package versions",
             sprintf("R version: %s", paste(R.version$major, R.version$minor, sep = ".")),
             sprintf("Platform: %s", R.version$platform),
             "", "GBMTM: native engine implementation (R/gbmtm_core.R, EM full-information)")
  for (p in pkgs) lines <- c(lines, sprintf("%s: %s", p,
    tryCatch(as.character(utils::packageVersion(p)), error = function(e) "not installed")))
  if (length(extra)) lines <- c(lines, "", extra)
  writeLines(lines, file.path(out_dir, "Methods_software_versions.txt"))
}
