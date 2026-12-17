###############################################################################
#  performance_ml — ML 模型综合表现（平行线图、多模型 ROC、校准、DCA、
#        CV 箱线图、训练/验证集性能宽表、可选总览拼图、可选 bootstrap CI 表）
#
#  register_block: "performance_ml"
#  典型流水线: train_validation → ml_models → performance_ml（勿与父块重复 source）
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_results = ctx$results$ml_eval_all, ctx$results$ml_models
#  require_data = ctx$data$train / test（ROC/校准/DCA）；Models/evalresult_<tag>.RData
#  发病: ROC/校准/DCA 真值为 Group；预后: survival$event_var，train/test 须与 imputed 对齐
#  bootstrap_ci_table: 另需 ctx$results$ml_predictions_all（含 .time/.event/dataset）
#
#  # ── 配置 config$performance_ml ───────────────────────────────────────────
#  performance_ml = list(
#    enable = TRUE,
#    parallel_lines = TRUE, summary_tables = TRUE, cv_boxplot = TRUE,
#    roc_calibration_dca = TRUE, combined_panel = TRUE,
#    # 可选发表表（默认关）：Train+Val TD-AUC / C-Index / Brier + 95%CI
#    bootstrap_ci_table = FALSE, bootstrap_B = 1000L, bootstrap_seed = 42L,
#    ...
#  ),
#
#  # ── 产出 ─────────────────────────────────────────────────────────────────
#  平行线图、CV 箱线图、训练/验证宽表（AUC/Acc/Sens/Spec/F1/Kappa/MCC）、
#  多模型 ROC/校准/DCA PDF；combined_panel 时 2×4 总览
#  bootstrap_ci_table=TRUE → 补充表「Bootstrap performance (train and validation)」
#  源: Blocks/23_ml_performance/01block_performance_ml.R
#  helper: R/ml_bootstrap_pub_tables.R
###############################################################################

# 本 block 全部图形统一 Times New Roman（新罗马）
.PM_FONT_FAMILY <- "Times New Roman"

.pm_font_family <- function(pm = NULL, cfg = NULL) {
  if (!is.null(cfg) && exists("plot_font_from_config", mode = "function")) {
    return(plot_font_from_config(cfg))
  }
  pref <- (cfg$plot %||% list())$font_family %||% .PM_FONT_FAMILY
  if (exists("resolve_plot_font_family", mode = "function")) {
    return(resolve_plot_font_family(pref))
  }
  pref
}

.pm_display_from_tag <- function(tag) {
  m <- c(
    dt = "DT", rf = "RF", xgboost = "XGBoost", enet = "ENet", rsvm = "RSVM",
    mlp = "MLP", logistic = "Logistic", lightgbm = "LightGBM", knn = "KNN",
    tabpfn = "TabPFN", adaboost = "AdaBoost", catboost = "CatBoost",
    tablcl_v2 = "TablCL_v2",
    rsf = "Random survival forest",
    xgbsurv = "XGBoost-Cox",
    coxboost = "CoxBoost",
    gbmsurv = "GBM-Cox",
    ridge_cox = "Ridge-Cox",
    enet_cox = "ElasticNet-Cox",
    survivalsvm = "SurvivalSVM",
    mboost_cox = "mboost-Cox"
  )
  tg <- tolower(as.character(tag)[1L])
  v <- unname(m[tg])
  if (is.na(v)) toupper(tg) else v
}

.pm_match_rows <- function(d_tv, part) {
  # train/test 常在特征选择或缺失补救后附加预测专用列，而这些列不一定回写
  # imputed。只要保留了拆分前的唯一行名，应优先用它恢复事件真值，不能因
  # 列集合不完全相同而误判为无法对齐。
  #
  # 踩坑（NPC OS ML, 2026-10）：train_validation 后 rownames 常被 reset 成
  # "1".."n"。若仍用行名去 match imputed 的 "1".."N"，会把验证/训练真值
  # 对到错误患者 → ROC 图 AUC≈0.42，与 Table 宽表（按预测表 Group）严重不符。
  rn_all <- rownames(d_tv)
  rn_part <- rownames(part)
  .pm_rn_is_sequential <- function(rn, n) {
    !is.null(rn) && length(rn) == n && identical(as.character(rn), as.character(seq_len(n)))
  }
  use_rn <- !is.null(rn_all) && !is.null(rn_part) &&
    !anyDuplicated(rn_all) && !anyDuplicated(rn_part) &&
    all(rn_part %in% rn_all) &&
    !.pm_rn_is_sequential(rn_part, nrow(part))
  if (use_rn) {
    return(match(rn_part, rn_all))
  }
  cols <- names(part)
  if (!length(cols)) return(integer(0))
  # 预测专用列可能只在 train/test：对齐时只用两侧共有列
  cols <- intersect(cols, names(d_tv))
  if (!length(cols)) {
    stop("block_performance_ml: train/test 列无法与 imputed 对齐。", call. = FALSE)
  }
  # 去掉几乎必定被重置的行名噪声列；保留结局/时间以降低碰撞
  pc <- function(df, cn) {
    do.call(paste, c(lapply(cn, function(v) as.character(df[[v]])), list(sep = "\1")))
  }
  match(pc(part, cols), pc(d_tv, cols), nomatch = NA_integer_)
}

.pm_build_d_tv <- function(data, outcome_col, ref_group, ana_group) {
  d0 <- data
  if (!outcome_col %in% names(d0)) {
    stop("block_performance_ml: 结局列 ", outcome_col, " 不在 imputed 数据中。", call. = FALSE)
  }
  y_chr <- trimws(as.character(d0[[outcome_col]]))
  d0$Group <- factor(
    dplyr::case_when(
      y_chr == trimws(ana_group) ~ ana_group,
      y_chr == trimws(ref_group) ~ ref_group,
      TRUE ~ NA_character_
    ),
    levels = c(ref_group, ana_group)
  )
  d0[!is.na(d0$Group), , drop = FALSE]
}

.pm_resolve_models_dir_for_tag <- function(ctx, tag) {
  resolve_ml_models_dir_for_tag(ctx, tag)
}

.pm_load_evalresult <- function(models_dir, tag) {
  path <- file.path(models_dir, paste0("evalresult_", tag, ".RData"))
  if (!file.exists(path)) return(NULL)
  env <- new.env(parent = emptyenv())
  tryCatch(
    load(path, envir = env),
    error = function(e) NULL
  )
  pt <- paste0("predtrain_", tag)
  pv <- paste0("predtest_", tag)
  e5 <- paste0("eval_best_cv5_", tag)
  e5s <- paste0("eval_best_cv5_", tag, "_spec")
  e5n <- paste0("eval_best_cv5_", tag, "_sens")
  if (!all(c(pt, pv) %in% names(env))) return(NULL)
  list(
    predtrain = get(pt, envir = env),
    predtest  = get(pv, envir = env),
    cv5_auc   = if (exists(e5, envir = env, inherits = FALSE)) get(e5, envir = env) else NULL,
    cv5_spec  = if (exists(e5s, envir = env, inherits = FALSE)) get(e5s, envir = env) else NULL,
    cv5_sens  = if (exists(e5n, envir = env, inherits = FALSE)) get(e5n, envir = env) else NULL
  )
}

## 结局标签含空格 / >= 时，tidymodels 概率列常是 ".pred_<原标签>"，
## 而 ctx$results$ml_pred_ana_col 多为 ".pred_" + make.names(标签)（如 .pred_CKM.Stage....1）。
## 对不上时 mats 为空再写 D → 「replacement has N rows, data has 0」。
.pm_resolve_pred_col <- function(df, group_label, preferred = NULL) {
  nms <- names(df)
  g <- as.character(group_label)[1L]
  if (!is.null(preferred) && nzchar(preferred) && preferred %in% nms) return(preferred)
  cands <- unique(c(
    preferred,
    paste0(".pred_", g),
    paste0(".pred_", make.names(g))
  ))
  cands <- cands[nzchar(as.character(cands %||% ""))]
  hit <- intersect(cands, nms)
  if (length(hit)) return(hit[[1L]])
  pred_cols <- nms[grepl("^\\.pred_", nms)]
  if (length(pred_cols)) {
    target <- make.names(g)
    stripped <- sub("^\\.pred_", "", pred_cols)
    j <- match(target, make.names(stripped))
    if (!is.na(j)) return(pred_cols[[j]])
  }
  NULL
}

.pm_default_colors <- function(n) {
  base <- c(
    "#223D6C", "#D20A13", "#088247", "#FFD121", "#6E568C", "#58CDD9",
    "#7A142C", "#91612D", "#377EB8", "#4DAF4A", "#984EA3", "#FF7F00"
  )
  if (n <= length(base)) base[seq_len(n)] else grDevices::colorRampPalette(base)(n)
}

.pm_plot_base_size <- function(pm, cfg) {
  x <- pm$plot_base_size %||% cfg$plot$base_size %||% 9
  sz <- suppressWarnings(as.numeric(x)[1L])
  if (!is.finite(sz) || sz <= 0) 9 else sz
}

# 各子图统一字号；图例默认放在绘图区内右下角，避免 PDF/拼图裁切
.pm_theme_ml <- function(font_family, base_size,
                         legend_position = c(0.72, 0.20),
                         legend_justification = c(1, 0)) {
  ggplot2::theme(
    text = ggplot2::element_text(size = base_size, family = font_family),
    axis.text = ggplot2::element_text(size = base_size * 0.95, family = font_family),
    axis.title = ggplot2::element_text(size = base_size, family = font_family),
    plot.title = ggplot2::element_text(
      size = base_size * 1.05, hjust = 0.5, family = font_family
    ),
    legend.text = ggplot2::element_text(size = base_size * 0.88, family = font_family),
    legend.title = ggplot2::element_text(size = base_size * 0.95, family = font_family),
    legend.position = legend_position,
    legend.justification = legend_justification,
    legend.background = ggplot2::element_blank(),
    legend.box.background = ggplot2::element_blank(),
    legend.key.size = ggplot2::unit(0.35, "lines"),
    plot.margin = ggplot2::margin(6, 12, 6, 6, "pt"),
    panel.grid.major = ggplot2::element_blank(),
    panel.grid.minor = ggplot2::element_blank(),
    panel.background = ggplot2::element_blank()
  )
}

.pm_coord_clip_off <- function(p) {
  if (!inherits(p, "gg")) return(p)
  p + ggplot2::coord_cartesian(clip = "off")
}

.pm_parallel_metric_plot <- function(eval_df, display_order, colors, title, font_family, split_key,
                                    base_size = 9, y_limits = NULL) {
  sk <- tolower(split_key)
  eval_df <- eval_df[tolower(as.character(eval_df$dataset)) == sk, , drop = FALSE]
  eval_df <- eval_df[as.character(eval_df$model) %in% display_order, , drop = FALSE]
  eval_df$model <- factor(as.character(eval_df$model), levels = display_order)
  eval_df <- eval_df[is.finite(eval_df$.estimate) & !is.na(eval_df$model), , drop = FALSE]
  # 横轴用可读名；图例统一 Model（忌 Model/model/Models 混用）
  metric_lab <- c(
    roc_auc = "ROC AUC", auc = "ROC AUC", c_index = "C-index",
    kap = "Kappa", sens = "Sensitivity", spec = "Specificity",
    accuracy = "Accuracy", f_meas = "F1", mcc = "MCC",
    brier = "Brier", brier_score = "Brier",
    j_index = "Youden J", bal_accuracy = "Balanced accuracy",
    detection_prevalence = "Detection prevalence",
    ppv = "PPV", npv = "NPV", precision = "Precision", recall = "Recall",
    pr_auc = "PR AUC", log_loss = "Log-loss"
  )
  eval_df$.metric_lab <- unname(metric_lab[tolower(as.character(eval_df$.metric))])
  miss <- is.na(eval_df$.metric_lab) | !nzchar(eval_df$.metric_lab)
  ## 禁下划线：未知指标也 scrub 成展示名，禁止把 j_index 等原样上轴
  raw_miss <- as.character(eval_df$.metric[miss])
  eval_df$.metric_lab[miss] <- if (exists("pipeline_display_label", mode = "function")) {
    vapply(raw_miss, function(x) as.character(pipeline_display_label(x))[1L], character(1L))
  } else {
    gsub("_", " ", raw_miss, fixed = TRUE)
  }
  p <- ggplot2::ggplot(
    eval_df,
    ggplot2::aes(x = .data$.metric_lab, y = .data$.estimate, color = .data$model)
  ) +
    ggplot2::geom_point() +
    ggplot2::geom_line(ggplot2::aes(group = .data$model)) +
    ggplot2::scale_color_manual(
      name = "Model",
      values = stats::setNames(colors[seq_along(display_order)], display_order)
    ) +
    ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
    .pm_theme_ml(font_family, base_size, legend_position = c(0.88, 0.05), legend_justification = c(1, 0)) +
    ggplot2::theme(
      axis.text.x = ggplot2::element_text(angle = 30, hjust = 1, family = font_family),
      legend.direction = "vertical",
      legend.box = "vertical"
    ) +
    ggplot2::scale_x_discrete(name = "Model metric") +
    ggplot2::labs(title = title, x = NULL, y = "Estimate", color = "Model")
  if (!is.null(y_limits) && length(y_limits) == 2L &&
      all(is.finite(as.numeric(y_limits)))) {
    p + ggplot2::coord_cartesian(ylim = as.numeric(y_limits), clip = "off")
  } else {
    .pm_coord_clip_off(p)
  }
}

.pm_norm_win_path <- function(p) {
  p <- gsub("\\\\", "/", as.character(p %||% ""))
  if (grepl("^[A-Za-z]:", p)) {
    drive <- tolower(substr(p, 1L, 1L))
    p <- sub("^[A-Za-z]:", paste0("/mnt/", drive), p)
  }
  normalizePath(p, winslash = "/", mustWork = FALSE)
}

.pm_eval_split_events <- function(ctx, dataset_key, ana_group, ref_group) {
  key <- tolower(as.character(dataset_key)[1L])
  tags <- names(ctx$results$ml_models %||% list())
  if (!length(tags)) return(list(events = NA_integer_, total = NA_integer_))
  ana <- trimws(as.character(ana_group)[1L])
  for (tg in tags) {
    models_dir <- .pm_resolve_models_dir_for_tag(ctx, tg)
    L <- .pm_load_evalresult(models_dir, tg)
    if (is.null(L)) {
      roots <- unique(c(
        ctx$output_dir,
        ctx$root_output_dir,
        dirname(models_dir %||% "."),
        file.path(ctx$root_output_dir %||% ".", "MIMIC_IV")
      ))
      roots <- unique(vapply(roots, .pm_norm_win_path, character(1L)))
      hits <- unlist(lapply(roots, function(r) {
        if (!dir.exists(r)) return(character(0))
        list.files(
          r, pattern = paste0("evalresult_", tg, "\\.RData$"),
          recursive = TRUE, full.names = TRUE
        )
      }))
      if (length(hits)) {
        L <- .pm_load_evalresult(dirname(hits[[1L]]), tg)
      }
    }
    if (is.null(L)) next
    pr <- if (identical(key, "train")) L$predtrain else L$predtest
    if (is.null(pr) || !nrow(pr)) next
    tot <- as.integer(nrow(pr))
    ## 1) Group == analysis_group（发病 Case / 预后 Death|PFS 等）
    if ("Group" %in% names(pr) && nzchar(ana)) {
      grp <- trimws(as.character(pr$Group))
      ev <- sum(grp == ana, na.rm = TRUE)
      if (is.finite(ev) && ev > 0L) {
        return(list(events = as.integer(ev), total = tot))
      }
      ## Group 水平与 ana 不完全一致时：取非 reference 的水平
      ref <- trimws(as.character(ref_group)[1L])
      if (nzchar(ref)) {
        ev2 <- sum(grp != ref & !is.na(grp) & nzchar(grp), na.rm = TRUE)
        if (is.finite(ev2) && ev2 > 0L) {
          return(list(events = as.integer(ev2), total = tot))
        }
      }
    }
    ## 2) 预后 raw 预测表 .event（0/1）
    ev_col <- intersect(c(".event", "event", "Is_PFS", "fustatus"), names(pr))
    if (length(ev_col)) {
      y <- suppressWarnings(as.numeric(pr[[ev_col[[1L]]]]))
      if (any(is.finite(y))) {
        return(list(events = as.integer(sum(y == 1, na.rm = TRUE)), total = tot))
      }
    }
  }
  list(events = NA_integer_, total = NA_integer_)
}

.pm_eval_wide_table <- function(eval_all, dataset_key, digits = 3L, events_row = NULL) {
  key <- tolower(dataset_key)
  ev <- eval_all[tolower(as.character(eval_all$dataset)) == key,
                 c(".metric", ".estimate", "model"), drop = FALSE]
  ## 主文宽表：AUC + Youden 下 accuracy/sens/spec/F1 + Kappa/MCC
  keep_m <- c("roc_auc", "accuracy", "sens", "spec", "f_meas", "kap", "mcc")
  ev <- ev[ev$.metric %in% keep_m, , drop = FALSE]
  if (!nrow(ev)) return(NULL)
  out <- ev %>%
    dplyr::rename(metric = .metric, estimate = .estimate) %>%
    tidyr::pivot_wider(names_from = metric, values_from = estimate, values_fn = mean) %>%
    dplyr::select(
      dplyr::any_of(c("model", "roc_auc", "accuracy", "sens", "spec", "f_meas", "kap", "mcc"))
    )
  dig <- as.integer(digits)[1L]
  if (!is.finite(dig) || dig < 0L) dig <- 3L
  ## 走引擎 pub_format_prob_metric：固定三位；精确 0 → 0.000；
  ## (0,0.001) → <0.001；NaN → NE（退化 DT 不得把 Sens=0 写成 <0.001）
  fmt_est <- function(x) {
    if (exists("pub_format_prob_metric", mode = "function")) {
      return(pub_format_prob_metric(x, digits = dig, allow_exact_zero = TRUE))
    }
    x <- suppressWarnings(as.numeric(x))
    ifelse(is.finite(x), sprintf(paste0("%.", dig, "f"), x), "NE")
  }
  num_cols <- vapply(out, is.numeric, logical(1L))
  if (any(num_cols)) {
    for (cn in names(out)[num_cols]) {
      out[[cn]] <- fmt_est(out[[cn]])
    }
  }
  cn <- names(out)
  cn[cn == "roc_auc"] <- "AUC"
  cn[cn == "sens"] <- "Sensitivity"
  cn[cn == "spec"] <- "Specificity"
  cn[cn == "f_meas"] <- "F1"
  cn[cn == "kap"] <- "Kappa"
  cn[cn == "mcc"] <- "MCC"
  names(out) <- cn
  if ("model" %in% names(out)) {
    out$Model <- pipeline_display_no_underscore(out$model)
    out$model <- NULL
  }
  if ("Model" %in% names(out)) {
    out <- out[, c("Model", setdiff(names(out), "Model")), drop = FALSE]
  }
  if (!is.null(events_row) && is.list(events_row)) {
    ev_n <- events_row$events
    tot_n <- events_row$total
    if (length(ev_n) && length(tot_n) && is.finite(ev_n) && is.finite(tot_n)) {
      out_chr <- dplyr::mutate(out, dplyr::across(dplyr::everything(), as.character))
      ev_df <- out_chr[1L, , drop = FALSE]
      ev_df[1L, ] <- NA_character_
      ev_df[[1L]] <- "Events (Case/Total)"
      val_col <- if ("AUC" %in% names(ev_df)) "AUC" else names(ev_df)[2L]
      ev_df[[val_col]] <- sprintf("%d/%d", as.integer(ev_n), as.integer(tot_n))
      out <- dplyr::bind_rows(ev_df, out_chr)
    }
  }
  out
}

.pm_cv_boxplot_data <- function(ctx, tags) {
  rows <- list()
  for (tg in tags) {
    L <- .pm_load_evalresult(.pm_resolve_models_dir_for_tag(ctx, tg), tg)
    if (is.null(L)) next
    disp <- .pm_display_from_tag(tg)
    for (piece in list(L$cv5_auc, L$cv5_spec, L$cv5_sens)) {
      if (is.null(piece) || !nrow(piece)) next
      df <- as.data.frame(piece, stringsAsFactors = FALSE)
      if (".estimate" %in% names(df)) {
        names(df)[names(df) == ".estimate"] <- "value"
      } else if ("estimate" %in% names(df) && !"value" %in% names(df)) {
        names(df)[names(df) == "estimate"] <- "value"
      }
      if (".metric" %in% names(df)) names(df)[names(df) == ".metric"] <- "metric"
      if (!all(c("metric", "value") %in% names(df))) next
      df <- df[, intersect(names(df), c("metric", "value", "model")), drop = FALSE]
      df$model <- disp
      df$value <- suppressWarnings(as.numeric(df$value))
      df <- df[is.finite(df$value), , drop = FALSE]
      # 箱线图仅 ROC/Sens/Spec；生存 C-index 不进此图
      keep_m <- tolower(as.character(df$metric)) %in% c("roc_auc", "auc", "sens", "spec", "sensitivity", "specificity")
      df <- df[keep_m, , drop = FALSE]
      if (!nrow(df)) next
      rows[[length(rows) + 1L]] <- df
    }
  }
  if (!length(rows)) return(NULL)
  dplyr::bind_rows(rows)
}

.pm_cv_boxplot_gg <- function(combined_data, font_family) {
  new_data <- combined_data
  names(new_data)[names(new_data) == "metric"] <- "metric"
  new_data$metric <- tolower(as.character(new_data$metric))
  new_data$metric[new_data$metric == "roc_auc"] <- "ROC"
  new_data$metric[new_data$metric == "spec"] <- "Spec"
  new_data$metric[new_data$metric == "sens"] <- "Sens"
  ci_data <- new_data %>%
    dplyr::group_by(.data$metric, .data$model) %>%
    dplyr::summarise(
      is_constant = length(unique(.data$value)) == 1L,
      lower = ifelse(.data$is_constant, .data$value[1L], stats::t.test(.data$value)$conf.int[1L]),
      upper = ifelse(.data$is_constant, .data$value[1L], stats::t.test(.data$value)$conf.int[2L]),
      ci_value = paste0(
        "95%CI(", format(round(.data$lower, 3), nsmall = 3), "-",
        format(round(.data$upper, 3), nsmall = 3), ")"
      ),
      .groups = "drop"
    )
  mean_data <- stats::aggregate(value ~ model + metric, data = new_data, mean)
  names(mean_data) <- c("model", "metric", "mean_value")
  sd_data <- stats::aggregate(value ~ model + metric, data = new_data, stats::sd)
  names(sd_data) <- c("model", "metric", "sd_value")
  merged_data <- merge(mean_data, sd_data, by = c("model", "metric"))
  merged_data <- merge(merged_data, ci_data, by = c("model", "metric"))
  min_values <- new_data %>%
    dplyr::group_by(.data$model, .data$metric) %>%
    dplyr::summarise(min_value = min(.data$value), .groups = "drop")
  merged_data <- dplyr::left_join(merged_data, min_values, by = c("model", "metric"))
  roc_mean_data <- merged_data[merged_data$metric == "ROC", , drop = FALSE]
  if (!nrow(roc_mean_data)) return(NULL)
  roc_mean_data <- roc_mean_data[order(roc_mean_data$mean_value), , drop = FALSE]
  new_data$model <- factor(new_data$model, levels = roc_mean_data$model)
  merged_data$model <- factor(merged_data$model, levels = roc_mean_data$model)
  ggplot2::ggplot(new_data, ggplot2::aes(x = .data$value, y = .data$model, fill = .data$model)) +
    ggplot2::geom_boxplot() +
    ggplot2::geom_text(
      data = merged_data,
      ggplot2::aes(
        x = .data$mean_value, y = .data$model,
        label = paste0(
          round(.data$mean_value, 3), "\u00b1", round(.data$sd_value, 3), "\n", .data$ci_value
        )
      ),
      hjust = 2, size = 3, family = font_family, inherit.aes = FALSE
    ) +
    ggplot2::facet_wrap(~metric, scales = "free_x") +
    ggplot2::labs(title = "", x = "", y = "") +
    ggplot2::scale_fill_manual(values = rep("white", length(unique(as.character(merged_data$model))))) +
    ggplot2::theme_bw(base_family = font_family) +
    ggplot2::theme(
      axis.text = ggplot2::element_text(family = font_family),
      axis.text.y = ggplot2::element_text(angle = 0, hjust = 1, family = font_family),
      strip.text = ggplot2::element_text(family = font_family),
      legend.position = "none",
      panel.grid = ggplot2::element_blank(),
      text = ggplot2::element_text(family = font_family)
    )
}

.pm_truth_vector <- function(ctx, part_df, prognosis, outcome_ml, ev_var, ana_group, ref_group) {
  n <- nrow(part_df)
  if (!prognosis) {
    y <- as.integer(part_df$Group == ana_group)
    return(list(truth01 = y, ok = rep(TRUE, n)))
  }
  if (is.null(ev_var) || !nzchar(ev_var)) {
    stop("block_performance_ml（预后）: 请设置 config$survival$event_var。", call. = FALSE)
  }
  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data)) stop("block_performance_ml: 无 imputed 数据。", call. = FALSE)
  d_tv <- .pm_build_d_tv(data, outcome_ml, ref_group, ana_group)
  if (!ev_var %in% names(d_tv)) {
    stop("block_performance_ml: event 列 ", ev_var, " 不在数据中。", call. = FALSE)
  }
  idx <- .pm_match_rows(d_tv, part_df)
  if (anyNA(idx) || length(idx) != n) {
    ## TCF/SMOTE 扩增后训练集含合成行，无法回对齐 imputed；若预测表已有 Group 则回退
    if ("Group" %in% names(part_df)) {
      cli::cli_alert_warning(
        "block_performance_ml（预后）: 预测表与 imputed 行对齐失败（常见于 SMOTE）；回退用预测表 Group 作真值。"
      )
      y <- as.integer(
        trimws(as.character(part_df$Group)) == trimws(as.character(ana_group)[1L])
      )
      return(list(truth01 = y, ok = !is.na(y)))
    }
    stop(
      "block_performance_ml（预后）: 无法将预测表与 imputed 行对齐；请确认 train/test 与插补数据一致。",
      call. = FALSE
    )
  }
  # 关键：不可 as.numeric(factor)——会得到 1/2 水平码，校准 meanobs≈1.x，图上像贴在底部。
  # 优先用 .pm_build_d_tv 已映射的 Group（ref=对照, ana=事件）→ 严格 0/1。
  if ("Group" %in% names(d_tv)) {
    y <- as.integer(as.character(d_tv$Group[idx]) == trimws(as.character(ana_group)[1L]))
  } else {
    ev <- d_tv[[ev_var]][idx]
    if (is.factor(ev) || is.character(ev)) {
      y <- as.integer(trimws(as.character(ev)) == trimws(as.character(ana_group)[1L]))
    } else {
      y <- suppressWarnings(as.numeric(ev))
      uy <- sort(unique(y[is.finite(y)]))
      if (length(uy) == 2L && all(uy %in% c(1, 2))) {
        y <- as.integer(y == 2)
      } else {
        y <- as.integer(y)
      }
    }
  }
  list(truth01 = y, ok = is.finite(y))
}

.pm_multi_roc_plot <- function(test_df, display_order, colors, title, font_family, base_size = 9,
                               legend_auc = NULL, legend_ci = NULL) {
  ## legend_auc: named numeric (display name -> AUC point, table-homologous)
  ## legend_ci: data.frame(algorithm, Lower, Upper) optional bootstrap CI
  ## 禁止 ROCit::ciAUC 作图例（易出 AUC±0.1 伪 CI，与宽表/bootstrap 表脱钩）
  if (!requireNamespace("plotROC", quietly = TRUE)) {
    return(NULL)
  }
  cls <- test_df$D
  resci <- data.frame()
  ## 发表口径：AUC/CI 固定 3 位（禁 round(..., 4) 上图）
  .fmt3 <- function(x) formatC(as.numeric(x), format = "f", digits = 3L)
  .parse_boot_ci <- function(x) {
    ## "0.958 (0.938–0.975)" / "0.958 (0.938-0.975)"
    x <- as.character(x %||% "")
    m <- regmatches(x, regexec(
      "([0-9.]+)\\s*\\(\\s*([0-9.]+)\\s*[–\\-]\\s*([0-9.]+)\\s*\\)",
      x
    ))[[1L]]
    if (length(m) < 4L) return(c(NA_real_, NA_real_, NA_real_))
    suppressWarnings(as.numeric(m[2:4]))
  }
  for (j in seq_along(display_order)) {
    nm <- display_order[j]
    if (!nm %in% names(test_df)) next
    auc_v <- NA_real_
    lo <- NA_real_
    hi <- NA_real_
    ## 1) 点估计优先表同源 legend_auc
    if (!is.null(legend_auc) && nm %in% names(legend_auc)) {
      auc_v <- suppressWarnings(as.numeric(legend_auc[[nm]]))
    }
    ## 2) CI 优先 bootstrap legend_ci
    if (!is.null(legend_ci) && is.data.frame(legend_ci) && nrow(legend_ci)) {
      hit <- which(as.character(legend_ci$algorithm) == nm)
      if (!length(hit) && "Model" %in% names(legend_ci)) {
        hit <- which(as.character(legend_ci$Model) == nm)
      }
      if (length(hit)) {
        row <- legend_ci[hit[[1L]], , drop = FALSE]
        if ("Lower" %in% names(row) && "Upper" %in% names(row)) {
          lo <- suppressWarnings(as.numeric(row$Lower[[1L]]))
          hi <- suppressWarnings(as.numeric(row$Upper[[1L]]))
          if (("AUC" %in% names(row) || "ROC" %in% names(row)) && !is.finite(auc_v)) {
            auc_v <- suppressWarnings(as.numeric((row$AUC %||% row$ROC)[[1L]]))
          }
        } else {
          auc_col <- names(row)[grepl("AUC|roc_auc|Time\\.Dependent", names(row), ignore.case = TRUE)][1L]
          if (!is.na(auc_col) && nzchar(auc_col)) {
            parsed <- .parse_boot_ci(row[[auc_col]][[1L]])
            if (!is.finite(auc_v)) auc_v <- parsed[[1L]]
            lo <- parsed[[2L]]
            hi <- parsed[[3L]]
          }
        }
      }
    }
    ## 3) 点估计回退：pROC / ROCit 单次分割 AUC（不取 ciAUC）
    if (!is.finite(auc_v)) {
      if (requireNamespace("pROC", quietly = TRUE)) {
        auc_v <- tryCatch({
          as.numeric(pROC::auc(pROC::roc(
            response = cls, predictor = test_df[[nm]],
            quiet = TRUE, direction = "<"
          )))
        }, error = function(e) NA_real_)
      }
      if (!is.finite(auc_v) && requireNamespace("ROCit", quietly = TRUE)) {
        auc_v <- tryCatch({
          as.numeric(ROCit::rocit(score = test_df[[nm]], class = cls)$AUC)
        }, error = function(e) NA_real_)
      }
    }
    if (!is.finite(auc_v)) next
    ## 有 CI 则带 CI；否则仅点估计（禁止伪造 ±0.1）
    if (is.finite(lo) && is.finite(hi)) {
      lab <- paste0(nm, " AUC: ", .fmt3(auc_v), "(", .fmt3(lo), "-", .fmt3(hi), ")")
    } else {
      lab <- paste0(nm, " AUC: ", .fmt3(auc_v))
    }
    resci <- rbind(
      resci,
      data.frame(
        algorithm = nm,
        ROC = .fmt3(auc_v),
        Lower = if (is.finite(lo)) .fmt3(lo) else NA_character_,
        Upper = if (is.finite(hi)) .fmt3(hi) else NA_character_,
        AUC = lab,
        stringsAsFactors = FALSE
      )
    )
  }
  if (!nrow(resci)) return(NULL)
  resci <- resci[order(resci$algorithm), , drop = FALSE]
  dfd <- test_df[, c("D", resci$algorithm), drop = FALSE]
  longtest <- dplyr::bind_rows(lapply(resci$algorithm, function(nm) {
    data.frame(
      D = dfd$D,
      M = suppressWarnings(as.numeric(dfd[[nm]])),
      Model = nm,
      stringsAsFactors = FALSE
    )
  }))
  longtest <- longtest[is.finite(longtest$M), , drop = FALSE]
  if (!nrow(longtest)) return(NULL)
  longtest$D <- suppressWarnings(as.integer(as.character(longtest$D)))
  longtest$D[is.na(longtest$D)] <- 0L
  longtest$Model <- factor(
    longtest$Model,
    levels = resci$algorithm,
    labels = resci$AUC
  )
  model_levels <- levels(longtest$Model)
  p <- ggplot2::ggplot(longtest, ggplot2::aes(d = .data$D, m = .data$M, color = .data$Model)) +
    plotROC::geom_roc(n.cuts = 0) +
    ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
    ggplot2::geom_abline(intercept = 0, slope = 1, linetype = 2, color = "gray") +
    ggplot2::scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), expand = c(0, 0)) +
    ggplot2::scale_x_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.25), expand = c(0, 0)) +
    ggplot2::scale_color_manual(
      name = "Model",
      values = {
        cv <- colors[match(resci$algorithm, display_order)]
        na <- is.na(cv)
        if (any(na)) {
          repc <- .pm_default_colors(sum(na, na.rm = TRUE))
          cv[na] <- repc[seq_len(sum(na, na.rm = TRUE))]
        }
        stats::setNames(cv, model_levels)
      }
    ) +
    ggplot2::xlab("") + ggplot2::ylab("") +
    .pm_theme_ml(font_family, base_size, legend_position = c(0.72, 0.12), legend_justification = c(0.5, 0)) +
    ggplot2::guides(
      color = ggplot2::guide_legend(
        title = "Model",
        ncol = 1L, keyheight = grid::unit(0.28, "cm"),
        override.aes = list(linewidth = 0.7)
      )
    ) +
    ggplot2::theme(
      legend.text = ggplot2::element_text(size = max(5.5, base_size - 3), family = font_family),
      legend.key.height = grid::unit(0.28, "cm"),
      legend.spacing.y = grid::unit(0.02, "cm")
    ) +
    ggplot2::labs(title = title, color = "Model")
  .pm_coord_clip_off(p)
}

.pm_calibration_plot <- function(pred_wide, display_order, colors, title, font_family, base_size = 9,
                                 adaptive_xlim = FALSE) {
  if (!requireNamespace("PredictABEL", quietly = TRUE)) return(NULL)
  calall <- data.frame()
  pred_cols <- intersect(display_order, names(pred_wide))
  .to_percent <- function(x) {
    x <- suppressWarnings(as.numeric(x))
    x[!is.finite(x)] <- NA_real_
    # PredictABEL HL 与 predRisk 同量纲；ML 概率通常 0–1，坐标轴用 %
    xx <- x[is.finite(x)]
    if (length(xx) && max(xx) <= 1.5 && min(xx) >= -1e-8) x * 100 else x
  }
  # PredictABEL::plotCalibration 会用基绘图设备画图；重定向到 null 避免污染 PDF 队列
  null_pdf <- tempfile(fileext = ".pdf")
  grDevices::pdf(null_pdf)
  on.exit({
    try(grDevices::dev.off(), silent = TRUE)
    unlink(null_pdf)
  }, add = TRUE)
  for (nm in pred_cols) {
    cal <- tryCatch(
      PredictABEL::plotCalibration(
        data = as.data.frame(pred_wide),
        cOutcome = 1L,
        predRisk = as.numeric(pred_wide[[nm]])
      ),
      error = function(e) NULL
    )
    if (is.null(cal)) next
    caldf <- as.data.frame(cal$Table_HLtest, stringsAsFactors = FALSE)
    if (!all(c("meanpred", "meanobs") %in% names(caldf))) next
    caldf$meanpred <- .to_percent(caldf$meanpred)
    caldf$meanobs <- .to_percent(caldf$meanobs)
    caldf <- caldf[
      is.finite(caldf$meanpred) & is.finite(caldf$meanobs) &
        caldf$meanpred >= 0 & caldf$meanpred <= 100 &
        caldf$meanobs >= 0 & caldf$meanobs <= 100,
      ,
      drop = FALSE
    ]
    if (!nrow(caldf)) next
    caldf$pi <- rownames(caldf)
    caldf$model <- nm
    calall <- rbind(calall, caldf)
  }
  try(grDevices::dev.off(), silent = TRUE)
  if (!nrow(calall)) return(NULL)
  cli::cli_alert_info(
    paste0(
      "calibration points: models=", length(unique(calall$model)),
      ", meanpred=[", round(min(calall$meanpred), 1), ", ", round(max(calall$meanpred), 1), "]",
      ", meanobs=[", round(min(calall$meanobs), 1), ", ", round(max(calall$meanobs), 1), "]"
    )
  )
  ## 自适应坐标轴（opt-in）：低患病率结局下 0–100% 全幅会把有效点压在左下角。
  ## xmax = 数据上限向上取整到好刻度（≤5→1、≤10→2、≤25→5、否则 25）。
  ## 默认 FALSE 保持 0–100% 原行为（引擎多课题共享，默认零行为变化）。
  xmax <- 100
  brk <- 25
  if (isTRUE(adaptive_xlim)) {
    xm <- suppressWarnings(max(c(calall$meanpred, calall$meanobs), na.rm = TRUE))
    if (is.finite(xm) && xm > 0) {
      brk <- if (xm <= 5) 1 else if (xm <= 10) 2 else if (xm <= 25) 5 else 25
      xmax <- max(brk, as.integer(ceiling(xm / brk)) * brk)
      cli::cli_alert_info("calibration adaptive axis: 0-{xmax}%（刻度间隔 {brk}%，数据上限 {round(xm, 1)}%）")
    }
  }
  mods <- unique(as.character(calall$model))
  idxm <- match(mods, display_order)
  cal_cols <- rep(grDevices::gray(0.45), length(mods))
  okm <- !is.na(idxm) & idxm > 0L
  cal_cols[okm] <- colors[idxm[okm]]
  names(cal_cols) <- mods
  p <- ggplot2::ggplot(calall, ggplot2::aes(x = .data$meanpred, y = .data$meanobs, colour = .data$model)) +
    ggplot2::xlab("Predicted risk (%)") + ggplot2::ylab("Observed frequency (%)") +
    ggplot2::geom_abline(intercept = 0, slope = 1, linetype = 2, color = "gray") +
    ggplot2::scale_y_continuous(breaks = seq(0, xmax, by = brk)) +
    ggplot2::scale_x_continuous(breaks = seq(0, xmax, by = brk)) +
    ggplot2::scale_color_manual(name = "Model", values = cal_cols) +
    ggplot2::geom_point(size = 1.6) +
    ggplot2::geom_line(linewidth = 0.4) +
    ggplot2::coord_cartesian(xlim = c(0, xmax), ylim = c(0, xmax), expand = FALSE, clip = "off") +
    ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
    .pm_theme_ml(font_family, base_size, legend_position = c(0.9, 0.14), legend_justification = c(1, 0)) +
    ggplot2::labs(title = title)
  p
}

#' 从 time 列 / 列名推断校准-DCA 时间窗（写 config 前也应人工核对）
#'
#' 规则（优先）：
#' 1. 列名含 28d / 30d / 90d / 180d / 365d → 对应天数
#' 2. 列名含 month / 月 → 按月；否则默认天
#' 3. 数值：P95/max 贴近常见行政截尾（28/30/90/180/365）则取该截尾
#' 4. 否则取近似「常见随访点」：天→28/90/180/365；月→12/36/60
.pm_infer_surv_horizon <- function(time_vec, time_var = NULL, unit_hint = "auto") {
  tv <- as.character(time_var %||% "")[1L]
  tvl <- tolower(tv)
  unit <- tolower(trimws(as.character(unit_hint %||% "auto")[1L]))
  if (identical(unit, "auto")) {
    if (grepl("month|permth|_mo\\b|月", tvl)) {
      unit <- "month"
    } else {
      unit <- "day"
    }
  }

  ## 列名硬编码截尾
  m <- regmatches(tvl, regexpr("(?i)\\b(28|30|90|180|365)\\s*d\\b", tvl, perl = TRUE))
  if (length(m) && nzchar(m)) {
    h <- suppressWarnings(as.integer(gsub("[^0-9]", "", m))[1L])
    if (is.finite(h)) {
      return(list(horizon = h, unit = "day", source = paste0("colname:", tv)))
    }
  }
  if (grepl("28", tvl) && grepl("day|d\\b|futime|surv", tvl)) {
    ## survival_time_28d / surv_time_28d / competing_time_28d
    if (grepl("28d|28_d|_28", tvl)) {
      return(list(horizon = 28L, unit = "day", source = paste0("colname:", tv)))
    }
  }

  x <- suppressWarnings(as.numeric(time_vec))
  x <- x[is.finite(x) & x > 0]
  if (!length(x)) {
    return(list(
      horizon = if (identical(unit, "month")) 60L else 28L,
      unit = unit,
      source = "fallback_empty"
    ))
  }
  p95 <- as.numeric(stats::quantile(x, 0.95, names = FALSE, na.rm = TRUE))
  xmax <- max(x, na.rm = TRUE)

  .near <- function(target, tol) {
    abs(p95 - target) <= tol || abs(xmax - target) <= tol
  }

  if (identical(unit, "month")) {
    cands <- c(6, 12, 24, 36, 48, 60)
    hit <- cands[vapply(cands, function(t) .near(t, pmax(1, 0.08 * t)), logical(1))]
    if (length(hit)) {
      h <- hit[[which.min(abs(hit - p95))]]
      return(list(horizon = as.integer(h), unit = "month", source = "data_p95"))
    }
    h <- cands[[which.min(abs(cands - p95))]]
    return(list(horizon = as.integer(h), unit = "month", source = "data_nearest"))
  }

  ## day
  cands <- c(7, 14, 28, 30, 90, 180, 365)
  hit <- cands[vapply(cands, function(t) .near(t, pmax(1, 0.1 * t)), logical(1))]
  if (length(hit)) {
    h <- hit[[which.min(abs(hit - p95))]]
    return(list(horizon = as.integer(h), unit = "day", source = "data_p95"))
  }
  h <- cands[[which.min(abs(cands - p95))]]
  list(horizon = as.integer(h), unit = "day", source = "data_nearest")
}

.pm_horizon_axis_label <- function(horizon, unit, event_lab = "mortality") {
  h <- suppressWarnings(as.numeric(horizon)[1L])
  u <- tolower(as.character(unit %||% "day")[1L])
  ev <- tolower(trimws(as.character(event_lab %||% "mortality")[1L]))
  if (!nzchar(ev)) ev <- "mortality"
  # PFS / event-free：禁止再写 mortality（NPC Fig12 教训）
  if (ev %in% c("pfs", "progression", "progression-free", "progression_free",
                "event", "event-free", "event_free", "relapse")) {
    risk_word <- "event risk"
  } else if (ev %in% c("os", "death", "mortality", "overall survival", "overall_survival")) {
    risk_word <- "mortality risk"
  } else {
    risk_word <- paste(ev, "risk")
  }
  if (!is.finite(h)) return(paste("Predicted", risk_word))
  if (identical(u, "month")) {
    paste0("Predicted ", h, "-month ", risk_word)
  } else if (h >= 365 && abs(h - 365) < 5) {
    paste0("Predicted 1-year ", risk_word)
  } else {
    paste0("Predicted ", h, "-day ", risk_word)
  }
}

.pm_observed_axis_label <- function(event_lab = "mortality") {
  ev <- tolower(trimws(as.character(event_lab %||% "mortality")[1L]))
  if (ev %in% c("pfs", "progression", "progression-free", "progression_free",
                "event", "event-free", "event_free", "relapse")) {
    return("Observed event risk")
  }
  if (ev %in% c("os", "death", "mortality", "overall survival", "overall_survival")) {
    return("Observed mortality risk")
  }
  paste("Observed", ev, "risk")
}

.pm_resolve_event_lab <- function(ctx, pm = NULL) {
  pm <- pm %||% (ctx$config$performance_ml %||% list())
  cand <- c(
    pm$event_lab, pm$outcome_lab, pm$calibration_event_lab,
    ctx$config$survival$event_lab, ctx$config$survival$outcome_label,
    ctx$config$ml_batch$outcome_label, ctx$config$study$outcome_label,
    ctx$config$project$outcome
  )
  for (x in cand) {
    x <- trimws(as.character(x %||% "")[1L])
    if (nzchar(x)) return(x)
  }
  # 启发式：结局列 / 项目路径含 pfs
  ev_var <- ctx$config$survival$event_var %||% ctx$config$outcome_column %||% ""
  paths <- paste(
    as.character(ctx$config$output_dir %||% ""),
    as.character(ctx$config$project_root %||% ""),
    as.character(ev_var),
    collapse = " "
  )
  if (grepl("pfs|progression", paths, ignore.case = TRUE)) return("PFS")
  "mortality"
}

#' 预后文献风格：每模型一格校准曲线 + 合并 DCA 已由 .pm_dca_plot 负责
.pm_calibration_facet_plot <- function(pred_wide, display_order, colors, title, font_family,
                                       base_size = 9, xlab = "Predicted mortality risk",
                                       ylab = "Observed mortality risk") {
  if (!requireNamespace("PredictABEL", quietly = TRUE)) return(NULL)
  calall <- data.frame()
  pred_cols <- intersect(display_order, names(pred_wide))
  .to_unit <- function(x) {
    x <- suppressWarnings(as.numeric(x))
    x[!is.finite(x)] <- NA_real_
    xx <- x[is.finite(x)]
    if (length(xx) && max(xx) > 1.5) x / 100 else x
  }
  null_pdf <- tempfile(fileext = ".pdf")
  grDevices::pdf(null_pdf)
  on.exit({
    try(grDevices::dev.off(), silent = TRUE)
    unlink(null_pdf)
  }, add = TRUE)
  for (nm in pred_cols) {
    cal <- tryCatch(
      PredictABEL::plotCalibration(
        data = as.data.frame(pred_wide),
        cOutcome = 1L,
        predRisk = as.numeric(pred_wide[[nm]])
      ),
      error = function(e) NULL
    )
    if (is.null(cal)) next
    caldf <- as.data.frame(cal$Table_HLtest, stringsAsFactors = FALSE)
    if (!all(c("meanpred", "meanobs") %in% names(caldf))) next
    caldf$meanpred <- .to_unit(caldf$meanpred)
    caldf$meanobs <- .to_unit(caldf$meanobs)
    ## 粗 SE：按 HL 行 n 近似
    n_row <- suppressWarnings(as.numeric(caldf$n))
    if (!length(n_row) || all(!is.finite(n_row))) n_row <- rep(NA_real_, nrow(caldf))
    se <- ifelse(is.finite(n_row) & n_row > 0,
                 sqrt(pmax(caldf$meanobs * (1 - caldf$meanobs) / n_row, 0)),
                 NA_real_)
    caldf$ymin <- pmax(0, caldf$meanobs - 1.96 * se)
    caldf$ymax <- pmin(1, caldf$meanobs + 1.96 * se)
    caldf$model <- nm
    calall <- rbind(calall, caldf)
  }
  try(grDevices::dev.off(), silent = TRUE)
  if (!nrow(calall)) return(NULL)

  calall$model <- factor(calall$model, levels = intersect(display_order, unique(calall$model)))
  xmax <- max(c(calall$meanpred, calall$meanobs, 0.01), na.rm = TRUE)
  xmax <- min(1, max(0.2, ceiling(xmax * 10) / 10))

  ggplot2::ggplot(calall, ggplot2::aes(x = .data$meanpred, y = .data$meanobs)) +
    ggplot2::geom_abline(intercept = 0, slope = 1, linetype = 2, colour = "grey50") +
    ggplot2::geom_line(colour = "#2C7FB8", linewidth = 0.6) +
    ggplot2::geom_point(colour = "#2C7FB8", size = 1.6) +
    ggplot2::geom_errorbar(
      ggplot2::aes(ymin = .data$ymin, ymax = .data$ymax),
      width = 0.01, colour = "#2C7FB8", na.rm = TRUE, linewidth = 0.35
    ) +
    ggplot2::facet_wrap(~model, nrow = 2) +
    ggplot2::coord_cartesian(xlim = c(0, xmax), ylim = c(0, xmax), expand = FALSE) +
    ggplot2::labs(title = title, x = xlab, y = ylab) +
    ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
    ggplot2::theme(
      strip.text = ggplot2::element_text(face = "bold", family = font_family),
      panel.grid.minor = ggplot2::element_blank()
    )
}

# ── 概率校准：在训练集上拟合，返回对训练/验证集校准后的 pred_wide ─────────────
# method: "platt"（逻辑回归）或 "isotonic"（保序回归）
.pm_calibrate_wide <- function(wide_tr, wide_te, method = "platt") {
  pred_cols <- setdiff(names(wide_tr), "Outcome")
  if (!length(pred_cols)) return(list(tr = wide_tr, te = wide_te))
  cal_tr <- wide_tr
  cal_te <- wide_te %||% wide_tr[integer(0), ]
  for (nm in pred_cols) {
    raw_tr <- as.numeric(wide_tr[[nm]])
    raw_te <- if (!is.null(wide_te) && nm %in% names(wide_te)) as.numeric(wide_te[[nm]]) else NULL
    y_tr   <- as.integer(wide_tr$Outcome)
    ok_tr  <- is.finite(raw_tr) & is.finite(y_tr)
    if (sum(ok_tr) < 10L || length(unique(y_tr[ok_tr])) < 2L) next
    if (identical(method, "platt")) {
      # Platt scaling：用逻辑回归把 logit(raw) 重映射到概率
      df_fit <- data.frame(y = y_tr[ok_tr], x = raw_tr[ok_tr])
      fit <- tryCatch(
        stats::glm(y ~ x, data = df_fit, family = stats::binomial()),
        error = function(e) NULL)
      if (is.null(fit)) next
      cal_tr[[nm]] <- as.numeric(stats::predict(
        fit, newdata = data.frame(x = raw_tr), type = "response"))
      if (!is.null(raw_te) && length(raw_te))
        cal_te[[nm]] <- as.numeric(stats::predict(
          fit, newdata = data.frame(x = raw_te), type = "response"))
    } else {
      # Isotonic regression（保序回归）
      iso <- stats::isoreg(x = raw_tr[ok_tr], y = y_tr[ok_tr])
      stepfun <- stats::as.stepfun(iso)
      cal_tr[[nm]] <- pmin(pmax(stepfun(raw_tr), 0), 1)
      if (!is.null(raw_te) && length(raw_te))
        cal_te[[nm]] <- pmin(pmax(stepfun(raw_te), 0), 1)
    }
  }
  list(tr = cal_tr, te = cal_te)
}

# ── DCA 自动阈值 ────────────────────────────────────────────────────────────
# 低事件率：上限 = min(3×事件率, p95, 0.5)（发病课题常用）
# 高事件率（≥45%）：treat-all 在阈值接近患病率前几乎不降；若仍封顶 0.5，
#   曲线会挤在图顶、下半空白。此时把轴拉到患病率附近（不超过 p95 / 0.99）。
.pm_dca_auto_thresholds <- function(pred_wide, step = 0.01) {
  y    <- as.integer(pred_wide$Outcome)
  ev_rate <- mean(y, na.rm = TRUE)
  if (!is.finite(ev_rate)) ev_rate <- 0.3
  pred_cols <- setdiff(names(pred_wide), "Outcome")
  if (!length(pred_cols)) return(seq(0, 0.3, by = step))
  p95 <- as.numeric(stats::quantile(
    unlist(pred_wide[, pred_cols, drop = FALSE]),
    probs = 0.95, na.rm = TRUE
  ))
  if (!is.finite(p95) || p95 <= 0) p95 <- 0.5
  high_prev <- isTRUE(ev_rate >= 0.45)
  span <- if (high_prev) max(ev_rate + 0.10, 0.60) else max(3 * ev_rate, 0.05)
  cap <- if (high_prev) 0.99 else 0.5
  upper <- min(span, p95, cap)
  upper <- max(upper, step)
  upper <- ceiling(upper / step) * step
  seq(0, min(upper, 1), by = step)
}

.pm_dca_auto_xlim <- function(tmp, ymin, ymax, step = 0.01) {
  thr <- as.numeric(tmp$threshold)
  nb <- as.numeric(tmp$net_benefit)
  ok <- is.finite(thr) & is.finite(nb) & nb >= ymin & nb <= ymax
  if (!any(ok)) ok <- is.finite(thr) & is.finite(nb)
  if (!any(ok)) return(c(0, 0.3))
  x_hi <- max(thr[ok], na.rm = TRUE)
  pad <- max(step * 2, x_hi * 0.03)
  c(0, min(1, x_hi + pad))
}

.pm_dca_plot <- function(pred_wide, display_order, font_family, y_max, y_min = 0,
                          title = "", thresholds = NULL, base_size = 9,
                          x_max = NULL, auto_xlim = FALSE) {
  if (!requireNamespace("dcurves", quietly = TRUE)) return(NULL)
  pred_cols <- intersect(display_order, names(pred_wide))
  if (!length(pred_cols)) return(NULL)
  # 自动计算阈值区间
  thr <- thresholds %||% .pm_dca_auto_thresholds(pred_wide)
  ## 模型显示名含空格/连字符时必须反引号，否则 str2lang 失败
  rhs <- paste(sprintf("`%s`", pred_cols), collapse = " + ")
  fml <- stats::as.formula(paste0("Outcome ~ ", rhs))
  dca_df <- pred_wide
  dca_obj <- tryCatch(
    dcurves::dca(fml, data = dca_df, thresholds = thr) %>% dcurves::as_tibble(),
    error = function(e) NULL
  )
  if (is.null(dca_obj)) return(NULL)
  tmp <- dca_obj[
    !is.nan(dca_obj$net_benefit) & !is.infinite(dca_obj$net_benefit) & dca_obj$net_benefit > -Inf,
    ,
    drop = FALSE
  ]
  if (!nrow(tmp)) return(NULL)
  ulev <- unique(as.character(dca_obj$variable))
  # 发表口径：treat-all / treat-none（勿留 dcurves 原始 all/none）
  .dca_lab <- function(v) {
    v <- as.character(v)
    v[v %in% c("all", "All")] <- "Treat-all"
    v[v %in% c("none", "None")] <- "Treat-none"
    v
  }
  tmp$variable <- .dca_lab(tmp$variable)
  ulev <- .dca_lab(ulev)
  tmp$variable <- factor(tmp$variable, levels = unique(ulev), ordered = TRUE)
  comb_names <- c("Treat-all", "Treat-none", display_order)
  comb_cols <- c(
    `Treat-all` = "#999999", `Treat-none` = "#666666",
    stats::setNames(.pm_default_colors(length(display_order)), display_order)
  )
  # 自适应窄范围：默认允许轻微负值；若传入 y_min（如 0），强制以下限为准
  if (!is.null(y_max) && is.finite(y_max)) {
    ymin <- if (!is.null(y_min) && is.finite(y_min)) as.numeric(y_min) else -abs(y_max) * 0.1
    ymax <- y_max
  } else {
    nb <- as.numeric(tmp$net_benefit)
    nb <- nb[is.finite(nb)]
    if (!length(nb)) return(NULL)
    q_lo <- as.numeric(stats::quantile(nb, 0.02, na.rm = TRUE))
    q_hi <- as.numeric(stats::quantile(nb, 0.98, na.rm = TRUE))
    ymin <- min(-0.005, q_lo - abs(q_lo) * 0.05 - 0.002)
    ymax <- max(0.05, q_hi + abs(q_hi) * 0.08 + 0.002)
    if (ymax <= ymin) {
      ymin <- min(nb, na.rm = TRUE) - 0.01
      ymax <- max(nb, na.rm = TRUE) + 0.01
    }
  }
  # 默认 y_min=0：不展示负净获益（treat-all 下穿部分截断）
  if (!is.null(y_min) && is.finite(y_min)) {
    ymin <- as.numeric(y_min)
    if (ymax <= ymin) ymax <- ymin + 0.01
  }
  if (isTRUE(auto_xlim) || is.null(x_max) || !is.finite(x_max)) {
    xlim <- .pm_dca_auto_xlim(tmp, ymin, ymax, step = 0.01)
  } else {
    xlim <- c(0, as.numeric(x_max))
  }
  ## 截断负值后再画，避免 scale limits 仍画出越界线段
  if (is.finite(ymin)) {
    tmp$net_benefit <- pmax(as.numeric(tmp$net_benefit), ymin)
  }
  col_values <- unname(comb_cols[as.character(ulev)])
  col_values[is.na(col_values)] <- grDevices::gray(0.5)
  names(col_values) <- as.character(ulev)
  p <- ggplot2::ggplot(tmp, ggplot2::aes(x = .data$threshold, y = .data$net_benefit)) +
    ggplot2::geom_line(ggplot2::aes(color = .data$variable), linewidth = 1) +
    ggplot2::scale_color_manual(name = "Model", values = col_values) +
    ggplot2::scale_x_continuous(
      limits = xlim,
      expand = ggplot2::expansion(mult = c(0.01, 0.02)),
      labels = scales::label_percent(accuracy = 1),
      name = "Threshold probability"
    ) +
    ggplot2::coord_cartesian(ylim = c(ymin, ymax), clip = "on") +
    ggplot2::scale_y_continuous(expand = ggplot2::expansion(mult = c(0.02, 0.04)), name = "Net benefit") +
    ggplot2::theme_bw(base_size = base_size, base_family = font_family) +
    .pm_theme_ml(font_family, base_size, legend_position = c(0.88, 0.98), legend_justification = c(1, 1)) +
    ggplot2::labs(title = as.character(title %||% ""))
  p
}

# C11 顺序：A 训练 ROC，B 验证 ROC，C 训练校准，D 验证校准，E 训练平行线，F 验证平行线，G 训练 DCA，H 验证 DCA
# 2×4 拼图：A/B c(0.7,0.14)；C/D c(0.9,0.14)；E/F 右下；G/H 右上
.pm_legend_combined_inset <- function(p, ncol_guide = 1L, base_size = 9,
                                      legend_position = c(0.97, 0.14),
                                      legend_justification = c(1, 0),
                                      font_family = .PM_FONT_FAMILY) {
  if (!inherits(p, "gg")) return(p)
  ncol_guide <- as.integer(ncol_guide[1L]); if (!is.finite(ncol_guide) || ncol_guide < 1L) ncol_guide <- 1L
  leg_sz <- base_size * 0.78
  p2 <- p + ggplot2::theme(
    text                  = ggplot2::element_text(family = font_family),
    axis.text             = ggplot2::element_text(family = font_family),
    axis.title            = ggplot2::element_text(family = font_family),
    plot.title            = ggplot2::element_blank(),
    strip.text            = ggplot2::element_text(family = font_family),
    legend.position       = legend_position,
    legend.justification  = legend_justification,
    legend.direction      = "vertical",
    legend.box            = "vertical",
    legend.text           = ggplot2::element_text(size = leg_sz, family = font_family),
    legend.title          = ggplot2::element_text(size = leg_sz * 1.05, family = font_family),
    legend.key.size       = ggplot2::unit(0.28, "lines"),
    legend.key.height     = ggplot2::unit(0.30, "lines"),
    legend.key.width      = ggplot2::unit(0.55, "lines"),
    legend.background     = ggplot2::element_blank(),
    legend.box.background = ggplot2::element_blank(),
    legend.margin         = ggplot2::margin(1, 2, 1, 1),
    legend.spacing.y      = ggplot2::unit(0, "cm"),
    plot.margin           = ggplot2::margin(5.5, 10, 5.5, 5.5, "pt")
  ) +
    ggplot2::guides(color = ggplot2::guide_legend(ncol = ncol_guide, byrow = TRUE))
  .pm_coord_clip_off(p2)
}

.pm_panel_labeled <- function(p, letter, subtitle, font_family, label_size,
                              title_strip = 0.07) {
  if (inherits(p, "gg")) {
    p <- p + ggplot2::theme(
      plot.title = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(4, 8, 6, 6, "pt")
    )
  }
  sub_size <- label_size * 0.82
  header <- cowplot::ggdraw() +
    cowplot::draw_label(
      letter, x = 0.01, y = 0.5, hjust = 0, vjust = 0.5,
      size = label_size, fontface = "bold", fontfamily = font_family
    ) +
    cowplot::draw_label(
      subtitle, x = 0.5, y = 0.5, hjust = 0.5, vjust = 0.5,
      size = sub_size, fontface = "plain", fontfamily = font_family
    )
  cowplot::plot_grid(header, p, ncol = 1L, rel_heights = c(title_strip, 1))
}

## layout:
##   "full"     = 2×4 A–H：ROC | 校准 | 平行线 | DCA（默认）
##   "roc_dca"  = 2×2 A–D：ROC train/val + DCA train/val（校准改放补充单图）
.pm_combined_layout_spec <- function(layout = "full") {
  layout <- tolower(trimws(as.character(layout %||% "full")[1L]))
  if (layout %in% c("roc_dca", "roc-dca", "main_roc_dca", "2x2")) {
    list(
      id = "roc_dca",
      ord = c("roc_tr", "roc_va", "dca_tr", "dca_va"),
      default_titles = c("Training set", "Validation set", "Training set", "Validation set"),
      ncol = 2L,
      legend_layout = list(
        list(pos = c(0.7, 0.14), just = c(0.5, 0)),
        list(pos = c(0.7, 0.14), just = c(0.5, 0)),
        list(pos = c(0.88, 0.98), just = c(1, 1)),
        list(pos = c(0.88, 0.98), just = c(1, 1))
      ),
      default_filename = "ML performance ROC and DCA",
      default_width = 14,
      default_height = 10
    )
  } else {
    list(
      id = "full",
      ord = c("roc_tr", "roc_va", "cal_tr", "cal_va", "par_tr", "par_va", "dca_tr", "dca_va"),
      default_titles = c(
        "Training set", "Validation set",
        "Training set", "Validation set",
        "Training set — Model metrics", "Validation set — Model metrics",
        "Training set", "Validation set"
      ),
      ncol = 4L,
      legend_layout = list(
        list(pos = c(0.7, 0.14), just = c(0.5, 0)),
        list(pos = c(0.7, 0.14), just = c(0.5, 0)),
        list(pos = c(0.9, 0.14), just = c(1, 0)),
        list(pos = c(0.9, 0.14), just = c(1, 0)),
        list(pos = c(0.88, 0.05), just = c(1, 0)),
        list(pos = c(0.88, 0.05), just = c(1, 0)),
        list(pos = c(0.88, 0.98), just = c(1, 1)),
        list(pos = c(0.88, 0.98), just = c(1, 1))
      ),
      default_filename = "ML performance combined 2x4",
      default_width = 24,
      default_height = 12
    )
  }
}

.pm_build_combined_2x4 <- function(panels, font_family, panel_titles = NULL,
                                    label_size = 12, legend_guide_ncol = 1L,
                                    base_size = 9, layout = "full") {
  if (!requireNamespace("cowplot", quietly = TRUE)) return(NULL)
  spec <- .pm_combined_layout_spec(layout)
  ord <- spec$ord
  if (is.null(panel_titles) || length(panel_titles) != length(ord)) {
    panel_titles <- spec$default_titles
  }
  plots <- lapply(ord, function(nm) panels[[nm]])
  if (any(vapply(plots, is.null, logical(1L)))) return(NULL)
  ncol <- as.integer(spec$ncol)[1L]
  n <- length(plots)
  legend_layout <- spec$legend_layout
  plots <- lapply(seq_along(plots), function(i) {
    ly <- legend_layout[[i]]
    p <- plots[[i]]
    if (inherits(p, "gg")) {
      p <- p + ggplot2::theme(plot.title = ggplot2::element_blank())
    }
    .pm_legend_combined_inset(
      p,
      ncol_guide = legend_guide_ncol,
      base_size = base_size,
      legend_position = ly$pos,
      legend_justification = ly$just,
      font_family = font_family
    )
  })
  labeled <- lapply(seq_len(n), function(i) {
    ## full 布局中 E/F 平行线标题条略矮；roc_dca 无平行线
    title_strip <- if (identical(spec$id, "full") && i %in% c(5L, 6L)) 0.055 else 0.07
    .pm_panel_labeled(
      plots[[i]], letter = LETTERS[i], subtitle = panel_titles[i],
      font_family = font_family, label_size = label_size,
      title_strip = title_strip
    )
  })
  nrow_gr <- as.integer(ceiling(n / ncol))
  row_plots <- vector("list", nrow_gr)
  for (ri in seq_len(nrow_gr)) {
    si <- (ri - 1L) * ncol + 1L
    ei <- min(ri * ncol, n)
    row_plots[[ri]] <- cowplot::plot_grid(plotlist = labeled[si:ei], ncol = ncol, align = "hv")
  }
  rel_h <- if (nrow_gr <= 1L) 1 else c(1, 1.02)
  cowplot::plot_grid(plotlist = row_plots, ncol = 1L, rel_heights = rel_h)
}

block_performance_ml <- function(ctx, ...) {
  if (!requireNamespace("magrittr", quietly = TRUE)) {
    stop("block_performance_ml: 需要 magrittr 包（提供 %>%）。", call. = FALSE)
  }
  suppressPackageStartupMessages(library(magrittr))

  cfg <- ctx$config
  pm <- cfg$performance_ml %||% list()
  if (isFALSE(pm$enable %||% TRUE)) {
    cli::cli_alert_info("config$performance_ml$enable=FALSE，跳过 performance_ml。")
    return(ctx)
  }

  if (is.null(ctx$results$ml_eval_all) || !nrow(ctx$results$ml_eval_all)) {
    stop("block_performance_ml: 缺少 ctx$results$ml_eval_all，请先运行 ml_models。", call. = FALSE)
  }
  models <- ctx$results[["ml_models"]] %||% list()
  tags <- names(models)
  if (!length(tags)) {
    stop("block_performance_ml: ctx$results$ml_models 为空。", call. = FALSE)
  }

  study_type <- tolower(trimws(cfg$project$study_type %||% "incidence"))
  prognosis <- identical(study_type, "prognosis")
  ana_group <- cfg$project$analysis_group %||% cfg$project$disease %||% "Case"
  ref_group <- cfg$project$reference_group %||% "Control"
  outcome_ml <- cfg$data$outcome_column %||% "Disease"
  ev_var <- cfg$survival$event_var %||% NULL
  pred_ana <- ctx$results$ml_pred_ana_col %||% paste0(".pred_", ana_group)

  font_family <- .pm_font_family(pm, cfg)
  if (!identical(font_family, .PM_FONT_FAMILY)) {
    cli::cli_alert_info(
      "block_performance_ml: Times New Roman 不可用，ggplot/PDF 将使用 '{font_family}'（与 render_queued_figures 一致）。"
    )
  }
  plot_base <- .pm_plot_base_size(pm, cfg)
  disease_lbl <- pm$disease_label %||% cfg$project$disease %||% cfg$project$analysis_group %||% "Outcome"

  display_order <- pm$model_display_order %||% vapply(tags, .pm_display_from_tag, character(1L))
  display_order <- unique(as.character(display_order))
  n_mod <- length(display_order)
  colors <- pm$model_colors %||% .pm_default_colors(n_mod)
  if (length(colors) < n_mod) {
    colors <- .pm_default_colors(n_mod)
  }

  ## ── 加载各模型 predtrain / predtest ─────────────────────────────────────
  loaded <- list()
  for (tg in tags) {
    models_dir <- .pm_resolve_models_dir_for_tag(ctx, tg)
    L <- .pm_load_evalresult(models_dir, tg)
    if (is.null(L)) {
      extra_roots <- character(0)
      if (exists("dual_db_slot_path_name", mode = "function") && !is.null(ctx$config)) {
        extra_roots <- tryCatch(
          c(
            file.path(ctx$root_output_dir %||% ".", dual_db_slot_path_name(ctx$config, "nhanes")),
            file.path(ctx$root_output_dir %||% ".", dual_db_slot_path_name(ctx$config, "mimic"))
          ),
          error = function(e) character(0)
        )
      }
      roots <- unique(c(
        ctx$output_dir,
        ctx$root_output_dir,
        dirname(models_dir %||% "."),
        extra_roots
      ))
      roots <- unique(vapply(roots[!is.na(roots) & nzchar(as.character(roots))], .pm_norm_win_path, character(1L)))
      hits <- unlist(lapply(roots, function(r) {
        if (!nzchar(r) || !dir.exists(r)) return(character(0))
        list.files(
          r, pattern = paste0("evalresult_", tg, "\\.RData$"),
          recursive = TRUE, full.names = TRUE
        )
      }))
      # 优先 step*_ml_<tag>/Models，避开 Shiny 副本
      if (length(hits)) {
        prefer <- hits[grepl(paste0("ml_", tg, "/Models"), hits, ignore.case = TRUE)]
        if (length(prefer)) hits <- prefer
        L <- .pm_load_evalresult(dirname(hits[[1L]]), tg)
      }
    }
    if (!is.null(L)) loaded[[tg]] <- L
  }
  if (!length(loaded)) {
    stop("block_performance_ml: 未在 Models/ 下找到 evalresult_<tag>.RData。", call. = FALSE)
  }
  tags_ok <- names(loaded)
  display_order <- display_order[vapply(display_order, function(d) {
    any(vapply(tags_ok, function(tg) identical(.pm_display_from_tag(tg), d), logical(1L)))
  }, logical(1L))]
  if (!length(display_order)) {
    display_order <- vapply(tags_ok, .pm_display_from_tag, character(1L))
  }

  want_combined <- isTRUE(pm$combined_panel %||% FALSE)
  pm_panels <- list(
    roc_tr = NULL, roc_va = NULL, cal_tr = NULL, cal_va = NULL,
    par_tr = NULL, par_va = NULL, dca_tr = NULL, dca_va = NULL
  )

  ## ── 平行线图 + 宽表（C11/C13 指标表）────────────────────────────────────
  if (isTRUE(pm$parallel_lines %||% TRUE)) {
    g_tr <- .pm_parallel_metric_plot(
      ctx$results$ml_eval_all, display_order, colors,
      "Training set — Model metrics", font_family, "train",
      base_size = plot_base
    )
    g_va <- .pm_parallel_metric_plot(
      ctx$results$ml_eval_all, display_order, colors,
      "Validation set — Model metrics", font_family, "test",
      base_size = plot_base
    )
    ctx <- save_figure(ctx, "Figure S. ML performance parallel train.pdf", function() g_tr, width = 6, height = 6)
    ctx <- save_figure(ctx, "Figure S. ML performance parallel validation.pdf", function() g_va, width = 6, height = 6)
    if (want_combined) {
      pm_panels$par_tr <- g_tr
      pm_panels$par_va <- g_va
    }
  }

  if (isTRUE(pm$summary_tables %||% TRUE)) {
    tbl_dir <- ctx$output_dir_tables %||% file.path(ctx$output_dir, "Tables")
    if (!dir.exists(tbl_dir)) dir.create(tbl_dir, recursive = TRUE)
    wt_tr <- .pm_eval_wide_table(
      ctx$results$ml_eval_all, "train",
      digits = as.integer(pm$table_digits %||% 3L)[1L],
      events_row = if (isTRUE(pm$wide_table_events %||% TRUE)) {
        .pm_eval_split_events(ctx, "train", ana_group, ref_group)
      } else {
        NULL
      }
    )
    wt_va <- .pm_eval_wide_table(
      ctx$results$ml_eval_all, "test",
      digits = as.integer(pm$table_digits %||% 3L)[1L],
      events_row = if (isTRUE(pm$wide_table_events %||% TRUE)) {
        .pm_eval_split_events(ctx, "test", ana_group, ref_group)
      } else {
        NULL
      }
    )
    if (!is.null(wt_tr)) {
      tr_pub <- pub_pair(
        ctx, tbl_dir, "main_table",
        title_caption = paste0("ML model performance (training) — ", disease_lbl),
        file_caption = "ML performance wide training",
        ext = "xlsx"
      )
      export_sci_table(wt_tr, tr_pub$filepath, title = tr_pub$title)
    }
    if (!is.null(wt_va)) {
      va_pub <- pub_pair(
        ctx, tbl_dir, "main_table",
        title_caption = paste0("ML model performance (validation) — ", disease_lbl),
        file_caption = "ML performance wide validation",
        ext = "xlsx"
      )
      export_sci_table(wt_va, va_pub$filepath, title = va_pub$title)
    }
    ctx <- render_queued_tables(ctx)
  }

  ## ── CV 箱线图（C12）──────────────────────────────────────────────────────
  if (isTRUE(pm$cv_boxplot %||% TRUE)) {
    cvdf <- .pm_cv_boxplot_data(ctx, tags_ok)
    if (!is.null(cvdf) && nrow(cvdf)) {
      g_cv <- .pm_cv_boxplot_gg(cvdf, font_family)
      if (!is.null(g_cv)) {
        ctx <- save_figure(
          ctx,
          "Figure S.ML internal validation ROC Sens Spec boxplot.pdf",
          function() g_cv,
          width = pm$cv_boxplot_width %||% 12,
          height = pm$cv_boxplot_height %||% 12
        )
        ctx$results$ml_performance_cv_metrics <- cvdf
      }
    } else {
      cli::cli_alert_warning("block_performance_ml: 无 CV 折指标可画箱线图（eval_best_cv5_* 缺失）。")
    }
  }

  ## ── ROC / 校准 / DCA（需扩展包）──────────────────────────────────────────
  do_roc <- isTRUE(pm$roc_calibration_dca %||% TRUE)
  cal_method <- tolower(trimws(pm$calibration_method %||% "platt"))
  if (!cal_method %in% c("platt", "isotonic", "none")) cal_method <- "platt"
  if (do_roc) {
    need <- c("ROCit", "plotROC", "PredictABEL", "dcurves")
    miss <- need[!vapply(need, requireNamespace, logical(1L), quietly = TRUE)]
    if (length(miss)) {
      cli::cli_alert_warning(
        "block_performance_ml: 缺少包 {paste(miss, collapse = ', ')}，",
        "已自动跳过 ROC/校准/DCA（其余并行线图/宽表仍照常输出）。"
      )
      do_roc <- FALSE
    }
  }

  if (do_roc) {
    .one_split <- function(split_name, ref_part_df) {
      n_ref <- nrow(ref_part_df)
      mats <- list()
      for (tg in tags_ok) {
        pr <- if (identical(split_name, "train")) loaded[[tg]]$predtrain else loaded[[tg]]$predtest
        if (is.null(pr)) next
        col_use <- .pm_resolve_pred_col(pr, ana_group, preferred = pred_ana)
        if (is.null(col_use)) {
          cli::cli_alert_warning(
            "block_performance_ml: 模型 {tg} 无可用概率列（期望 {pred_ana} / .pred_{ana_group}），已跳过。"
          )
          next
        }
        if (nrow(pr) != n_ref) {
          cli::cli_alert_warning(
            "block_performance_ml: 模型 {tg} 预测行数 ({nrow(pr)}) 与 {split_name} ({n_ref}) 不一致（可能含 NA 行被丢弃），已跳过该模型的 ROC/DCA。"
          )
          next
        }
        mats[[.pm_display_from_tag(tg)]] <- as.numeric(pr[[col_use]])
      }
      tv <- .pm_truth_vector(ctx, ref_part_df, prognosis, outcome_ml, ev_var, ana_group, ref_group)
      truth01 <- tv$truth01
      ok <- tv$ok
      if (prognosis) {
        truth01 <- ifelse(ok, truth01, NA_real_)
      }
      D <- as.integer(if (prognosis) truth01 else as.integer(ref_part_df$Group == ana_group))
      if (!length(mats)) {
        cli::cli_alert_warning(
          "block_performance_ml: {split_name} 无任何模型概率列可对齐（pred_ana={pred_ana}），跳过多模型 ROC。"
        )
        return(list(test_df = NULL))
      }
      test_df <- as.data.frame(mats, check.names = FALSE)
      if (nrow(test_df) == 0L) {
        ## 防止空 mats/0 行 df 写入长度 n 的 D → replacement has n rows, data has 0
        cli::cli_alert_warning("block_performance_ml: {split_name} 概率矩阵为空，跳过多模型 ROC。")
        return(list(test_df = NULL))
      }
      test_df$D <- D
      ok2 <- is.finite(test_df$D) & apply(test_df[, names(mats), drop = FALSE], 1L, function(r) all(is.finite(r)))
      test_df <- test_df[ok2, , drop = FALSE]
      if (nrow(test_df) < 10L || length(unique(test_df$D)) < 2L) {
        cli::cli_alert_warning("block_performance_ml: {split_name} 有效样本不足，跳过多模型 ROC。")
        return(list(test_df = NULL))
      }
      list(test_df = test_df)
    }

    tr <- ctx$data$train
    te <- ctx$data$test
    if (is.null(tr) || is.null(te)) {
      stop("block_performance_ml: 需要 ctx$data$train / test。", call. = FALSE)
    }

    out_tr <- .one_split("train", tr)
    out_te <- .one_split("test", te)

    ## 图例与宽表同源：ml_eval_all roc_auc 点估计；CI 用已算 bootstrap（若有），否则仅点估计
    .pm_legend_auc_from_eval <- function(dataset_key) {
      ev <- ctx$results$ml_eval_all
      if (is.null(ev) || !nrow(ev)) return(NULL)
      sub <- ev[
        as.character(ev$dataset) == dataset_key &
          as.character(ev$.metric) %in% c("roc_auc", "auc"),
        ,
        drop = FALSE
      ]
      if (!nrow(sub)) return(NULL)
      stats::setNames(as.numeric(sub$.estimate), as.character(sub$model))
    }
    .pm_legend_ci_from_boot <- function(dataset_lab) {
      boot <- ctx$results$performance_ml_bootstrap_ci
      if (is.null(boot) || !is.data.frame(boot) || !nrow(boot)) return(NULL)
      ds_col <- names(boot)[grepl("^Dataset$|dataset", names(boot), ignore.case = TRUE)][1L]
      md_col <- names(boot)[grepl("^Model$|algorithm|model", names(boot), ignore.case = TRUE)][1L]
      auc_col <- names(boot)[grepl("Time\\.Dependent\\.AUC|roc_auc|AUC", names(boot), ignore.case = TRUE)][1L]
      if (any(is.na(c(ds_col, md_col, auc_col)))) return(NULL)
      sub <- boot[as.character(boot[[ds_col]]) == dataset_lab, , drop = FALSE]
      if (!nrow(sub)) return(NULL)
      data.frame(
        algorithm = as.character(sub[[md_col]]),
        AUC_cell = as.character(sub[[auc_col]]),
        stringsAsFactors = FALSE
      )
    }

    if (!is.null(out_tr$test_df)) {
      p_roc_tr <- .pm_multi_roc_plot(
        out_tr$test_df, display_order, colors, "Training set", font_family, base_size = plot_base,
        legend_auc = .pm_legend_auc_from_eval("train"),
        legend_ci = .pm_legend_ci_from_boot("Training set")
      )
      if (!is.null(p_roc_tr)) {
        ctx <- save_figure(ctx, "Figure S. ML performance ROC train.pdf", function() p_roc_tr, width = 6, height = 6)
        if (want_combined) pm_panels$roc_tr <- p_roc_tr
      }
    }
    if (!is.null(out_te$test_df)) {
      p_roc_va <- .pm_multi_roc_plot(
        out_te$test_df, display_order, colors, "Validation set", font_family, base_size = plot_base,
        legend_auc = .pm_legend_auc_from_eval("test"),
        legend_ci = .pm_legend_ci_from_boot("Validation set")
      )
      if (!is.null(p_roc_va)) {
        ctx <- save_figure(ctx, "Figure S. ML performance ROC validation.pdf", function() p_roc_va, width = 6, height = 6)
        if (want_combined) pm_panels$roc_va <- p_roc_va
      }
    }

    ## 校准 + DCA：宽表 pred + outcome
    .wide_calib_dca <- function(split_name, ref_part_df) {
      n0 <- nrow(ref_part_df)
      tv <- .pm_truth_vector(ctx, ref_part_df, prognosis, outcome_ml, ev_var, ana_group, ref_group)
      y01 <- if (prognosis) tv$truth01 else as.integer(ref_part_df$Group == ana_group)
      if (prognosis) y01[!tv$ok] <- NA_real_
      wide <- data.frame(Outcome = y01, check.names = FALSE)
      for (tg in tags_ok) {
        pr <- if (identical(split_name, "train")) loaded[[tg]]$predtrain else loaded[[tg]]$predtest
        if (is.null(pr) || nrow(pr) != n0) next
        col_use <- .pm_resolve_pred_col(pr, ana_group, preferred = pred_ana)
        if (is.null(col_use)) next
        wide[[.pm_display_from_tag(tg)]] <- as.numeric(pr[[col_use]])
      }
      if (ncol(wide) < 2L) return(NULL)
      wide <- wide[is.finite(wide$Outcome) & apply(wide[, -1, drop = FALSE], 1L, function(z) all(is.finite(z))), ]
      if (nrow(wide) < 15L) return(NULL)
      wide
    }

    w_tr <- .wide_calib_dca("train", tr)
    w_te <- .wide_calib_dca("test", te)

    ## 事件率 >50% 时，校准/DCA 按「少数类风险」展示（1-Outcome / 1-pred），
    ## 避免高患病率队列（如 CHARLS 肌少症≈95%）出现 NB≈1、校准挤在右上角的「看起来反了」图面。
    ## ROC（A/B）仍用原事件类，不受影响。
    .pm_flip_wide_minority_risk <- function(wide, split_lab = "") {
      if (is.null(wide) || !is.data.frame(wide) || !nrow(wide) || !"Outcome" %in% names(wide)) {
        return(wide)
      }
      prev <- mean(as.numeric(wide$Outcome), na.rm = TRUE)
      if (!is.finite(prev) || prev <= 0.5) return(wide)
      wide$Outcome <- 1 - as.numeric(wide$Outcome)
      for (nm in setdiff(names(wide), "Outcome")) {
        wide[[nm]] <- 1 - as.numeric(wide[[nm]])
      }
      cli::cli_alert_info(
        "block_performance_ml: {split_lab} 事件率={round(prev, 3)} > 0.5，校准/DCA 改为少数类风险（1-p）。"
      )
      wide
    }
    w_tr <- .pm_flip_wide_minority_risk(w_tr, "train")
    w_te <- .pm_flip_wide_minority_risk(w_te, "test")

    # ── 概率校准（Platt + Isotonic）：在训练集上拟合，分别应用到训练/验证集 ──
    if (!identical(cal_method, "none") && !is.null(w_tr)) {
      cli::cli_alert_info("概率校准（{cal_method}）：在训练集上拟合，应用于训练/验证集...")
      cal_res <- tryCatch(
        .pm_calibrate_wide(w_tr, w_te, method = cal_method),
        error = function(e) {
          cli::cli_alert_warning("概率校准失败（{e$message}），使用原始概率。")
          list(tr = w_tr, te = w_te)
        }
      )
      w_tr_cal <- cal_res$tr
      w_te_cal <- cal_res$te
      cli::cli_alert_success("概率校准完成（{cal_method}）。")
    } else {
      w_tr_cal <- w_tr
      w_te_cal <- w_te
    }

    # 自动计算 DCA 阈值（基于验证集或训练集的事件率）
    dca_thr <- tryCatch(
      .pm_dca_auto_thresholds(w_te_cal %||% w_tr_cal %||% w_tr),
      error = function(e) seq(0, 0.3, by = 0.01)
    )
    cli::cli_alert_info("DCA 阈值范围: 0 ~ {round(max(dca_thr)*100,1)}%（自动检测）")

    if (!is.null(w_tr)) {
      # 原始校准图（未校准）
      p_cal_tr <- .pm_calibration_plot(
        w_tr, display_order, colors, "Training set (Raw)", font_family, base_size = plot_base,
        adaptive_xlim = isTRUE(pm$calibration_adaptive_xlim %||% FALSE)
      )
      if (!is.null(p_cal_tr)) {
        ctx <- save_figure(ctx, "Figure S. ML performance calibration train.pdf", function() p_cal_tr, width = 6, height = 6)
      }
      # 校准后校准图（2×4 组合图 C 格用校准后，与 DCA 一致；none 时回退 Raw）
      p_cal_tr2 <- NULL
      if (!identical(cal_method, "none")) {
        p_cal_tr2 <- .pm_calibration_plot(
          w_tr_cal, display_order, colors,
          paste0("Training set (", tools::toTitleCase(cal_method), " calibrated)"),
          font_family, base_size = plot_base,
          adaptive_xlim = isTRUE(pm$calibration_adaptive_xlim %||% FALSE)
        )
        if (!is.null(p_cal_tr2))
          ctx <- save_figure(ctx, paste0("Figure S. ML performance calibration train calibrated.pdf"),
                             function() p_cal_tr2, width = 6, height = 6)
      }
      if (want_combined) pm_panels$cal_tr <- p_cal_tr2 %||% p_cal_tr
      # DCA 用校准后概率，自动阈值
      p_dca_tr <- .pm_dca_plot(
        w_tr_cal, display_order, font_family,
        if (isTRUE(pm$combined_dca_auto_ylim %||% TRUE) && want_combined) NULL else pm$dca_y_max,
        y_min = as.numeric(pm$dca_y_min %||% 0),
        title = "Training set", thresholds = dca_thr, base_size = plot_base,
        auto_xlim = isTRUE(pm$combined_dca_auto_xlim %||% pm$dca_auto_xlim %||% TRUE)
      )
      if (!is.null(p_dca_tr)) {
        ctx <- save_figure(ctx, "Figure S. ML performance DCA train.pdf", function() p_dca_tr, width = 6, height = 6)
        if (want_combined) {
          dca_thr_comb <- seq(0, 1, by = 0.01)
          pm_panels$dca_tr <- .pm_dca_plot(
            w_tr_cal, display_order, font_family,
            if (isTRUE(pm$combined_dca_auto_ylim %||% TRUE)) NULL else pm$dca_y_max,
            y_min = as.numeric(pm$dca_y_min %||% 0),
            title = "", thresholds = dca_thr_comb, base_size = plot_base,
            auto_xlim = FALSE, x_max = 1
          )
        }
      }
    }
    if (!is.null(w_te)) {
      # 原始校准图（未校准）
      p_cal_te <- .pm_calibration_plot(
        w_te, display_order, colors, "Validation set (Raw)", font_family, base_size = plot_base,
        adaptive_xlim = isTRUE(pm$calibration_adaptive_xlim %||% FALSE)
      )
      if (!is.null(p_cal_te)) {
        ctx <- save_figure(ctx, "Figure S. ML performance calibration validation.pdf", function() p_cal_te, width = 6, height = 6)
      }
      # 校准后校准图（2×4 组合图 D 格用校准后；none 时回退 Raw）
      p_cal_te2 <- NULL
      if (!identical(cal_method, "none")) {
        p_cal_te2 <- .pm_calibration_plot(
          w_te_cal, display_order, colors,
          paste0("Validation set (", tools::toTitleCase(cal_method), " calibrated)"),
          font_family, base_size = plot_base,
          adaptive_xlim = isTRUE(pm$calibration_adaptive_xlim %||% FALSE)
        )
        if (!is.null(p_cal_te2))
          ctx <- save_figure(ctx, paste0("Figure S. ML performance calibration validation calibrated.pdf"),
                             function() p_cal_te2, width = 6, height = 6)
      }
      if (want_combined) pm_panels$cal_va <- p_cal_te2 %||% p_cal_te
      # DCA 用校准后概率，自动阈值
      p_dca_te <- .pm_dca_plot(
        w_te_cal, display_order, font_family,
        if (isTRUE(pm$combined_dca_auto_ylim %||% TRUE) && want_combined) NULL else pm$dca_y_max,
        y_min = as.numeric(pm$dca_y_min %||% 0),
        title = "Validation set", thresholds = dca_thr, base_size = plot_base,
        auto_xlim = isTRUE(pm$combined_dca_auto_xlim %||% pm$dca_auto_xlim %||% TRUE)
      )
      if (!is.null(p_dca_te)) {
        ctx <- save_figure(ctx, "Figure S. ML performance DCA validation.pdf", function() p_dca_te, width = 6, height = 6)
        if (want_combined) {
          dca_thr_comb <- seq(0, 1, by = 0.01)
          pm_panels$dca_va <- .pm_dca_plot(
            w_te_cal, display_order, font_family,
            if (isTRUE(pm$combined_dca_auto_ylim %||% TRUE)) NULL else pm$dca_y_max,
            y_min = as.numeric(pm$dca_y_min %||% 0),
            title = "", thresholds = dca_thr_comb, base_size = plot_base,
            auto_xlim = FALSE, x_max = 1
          )
        }
      }
    }

    ## 预后文献图：A 分面校准 + B 合并 DCA（验证集优先）
    if (prognosis && isTRUE(pm$prognosis_facet_calibration %||% TRUE)) {
      time_var <- cfg$survival$time_var %||% NULL
      time_vec <- NULL
      for (slot in c("test", "train", "imputed", "cleaned")) {
        dd <- ctx$data[[slot]]
        if (is.data.frame(dd) && !is.null(time_var) && time_var %in% names(dd)) {
          time_vec <- dd[[time_var]]
          break
        }
      }
      hz_cfg <- pm$surv_horizon
      if (is.null(hz_cfg) || identical(hz_cfg, "auto") ||
          (is.numeric(hz_cfg) && !is.finite(hz_cfg[1L]))) {
        inf <- .pm_infer_surv_horizon(
          time_vec, time_var = time_var,
          unit_hint = pm$surv_horizon_unit %||% "auto"
        )
        horizon <- inf$horizon
        hz_unit <- inf$unit
        cli::cli_alert_info(
          "performance_ml: surv_horizon 自动推断为 {horizon} {hz_unit}（来源={inf$source}；写 config 时可显式覆盖）"
        )
      } else {
        horizon <- suppressWarnings(as.numeric(hz_cfg)[1L])
        hz_unit <- tolower(trimws(as.character(pm$surv_horizon_unit %||% "auto")[1L]))
        if (identical(hz_unit, "auto")) {
          hz_unit <- .pm_infer_surv_horizon(time_vec, time_var, "auto")$unit
        }
      }
      event_lab <- .pm_resolve_event_lab(ctx, pm)
      xlab <- .pm_horizon_axis_label(horizon, hz_unit, event_lab = event_lab)
      ylab <- .pm_observed_axis_label(event_lab)
      w_facet <- w_te_cal %||% w_te %||% w_tr_cal %||% w_tr
      if (!is.null(w_facet)) {
        p_facet <- .pm_calibration_facet_plot(
          w_facet, display_order, colors,
          title = "A",
          font_family = font_family,
          base_size = plot_base,
          xlab = xlab,
          ylab = ylab
        )
        if (!is.null(p_facet)) {
          n_mod <- max(1L, length(intersect(display_order, names(w_facet))))
          nrow_f <- if (n_mod <= 3L) 1L else 2L
          ctx <- save_figure(
            ctx, "Figure. Prognosis calibration faceted.pdf",
            function() p_facet,
            width = 10, height = if (nrow_f == 1L) 3.8 else 6.5
          )
        }
      }
    }
    if (prognosis && isTRUE(pm$prognosis_combined_dca %||% TRUE)) {
      w_dca <- w_te_cal %||% w_te %||% w_tr_cal %||% w_tr
      if (!is.null(w_dca)) {
        # 单图交付时勿印组合面板号「B」（NPC Fig9/13 教训）；拼图布局仍用 combined 里的标签
        dca_single_title <- pm$prognosis_dca_title %||% "Decision curve"
        p_dca_prog <- .pm_dca_plot(
          w_dca, display_order, font_family,
          y_max = if (isTRUE(pm$combined_dca_auto_ylim %||% TRUE)) NULL else pm$dca_y_max,
          y_min = as.numeric(pm$dca_y_min %||% -0.03),
          title = dca_single_title,
          thresholds = dca_thr,
          base_size = plot_base,
          auto_xlim = TRUE
        )
        if (!is.null(p_dca_prog)) {
          ctx <- save_figure(
            ctx, "Figure. Prognosis DCA combined.pdf",
            function() p_dca_prog,
            width = 7, height = 5.5
          )
        }
      }
    }
  }

  ## ── 主文拼图：默认 2×4；combined_layout="roc_dca" 时仅 ROC+DCA（2×2）─────
  if (want_combined) {
    layout_spec <- .pm_combined_layout_spec(pm$combined_layout %||% "full")
    cal_cap <- if (!identical(cal_method, "none")) {
      tools::toTitleCase(cal_method)
    } else {
      "Raw"
    }
    if (identical(layout_spec$id, "roc_dca")) {
      comb_panel_titles <- c(
        "Training set", "Validation set",
        "Training set", "Validation set"
      )
    } else {
      comb_panel_titles <- c(
        "Training set", "Validation set",
        if (identical(cal_method, "none")) {
          c("Training set (Raw)", "Validation set (Raw)")
        } else {
          c(paste0("Training set (", cal_cap, " calibrated)"),
            paste0("Validation set (", cal_cap, " calibrated)"))
        },
        "Training set — Model metrics", "Validation set — Model metrics",
        "Training set", "Validation set"
      )
    }
    comb <- .pm_build_combined_2x4(
      pm_panels, font_family,
      panel_titles = comb_panel_titles,
      label_size = as.numeric(pm$combined_label_size %||% 12)[1L],
      legend_guide_ncol = as.integer(pm$combined_legend_guide_ncol %||% 1L)[1L],
      base_size = plot_base,
      layout = layout_spec$id
    )
    if (!is.null(comb)) {
      comb_fn <- pm$combined_filename %||%
        pub_figure_file(ctx, "main_figure", layout_spec$default_filename)
      ctx <- save_figure(
        ctx,
        comb_fn,
        function() comb,
        width = as.numeric(pm$combined_width %||% layout_spec$default_width)[1L],
        height = as.numeric(pm$combined_height %||% layout_spec$default_height)[1L]
      )
      ctx$results$performance_ml_combined_grob <- TRUE
      ## roc_dca：校准单独拼成补充图（训练|验证），不进主文 Figure 4
      if (identical(layout_spec$id, "roc_dca") &&
          isTRUE(pm$calibration_as_supplement %||% TRUE) &&
          requireNamespace("cowplot", quietly = TRUE) &&
          !is.null(pm_panels$cal_tr) && !is.null(pm_panels$cal_va)) {
        cal_titles <- if (identical(cal_method, "none")) {
          c("Training set (Raw)", "Validation set (Raw)")
        } else {
          c(
            paste0("Training set (", cal_cap, " calibrated)"),
            paste0("Validation set (", cal_cap, " calibrated)")
          )
        }
        cal_plots <- list(pm_panels$cal_tr, pm_panels$cal_va)
        cal_labeled <- lapply(seq_along(cal_plots), function(i) {
          p <- cal_plots[[i]]
          if (inherits(p, "gg")) {
            p <- p + ggplot2::theme(plot.title = ggplot2::element_blank())
          }
          p <- .pm_legend_combined_inset(
            p, ncol_guide = as.integer(pm$combined_legend_guide_ncol %||% 1L)[1L],
            base_size = plot_base,
            legend_position = c(0.9, 0.14), legend_justification = c(1, 0),
            font_family = font_family
          )
          .pm_panel_labeled(
            p, letter = LETTERS[i], subtitle = cal_titles[i],
            font_family = font_family,
            label_size = as.numeric(pm$combined_label_size %||% 12)[1L],
            title_strip = 0.07
          )
        })
        cal_comb <- cowplot::plot_grid(plotlist = cal_labeled, ncol = 2L, align = "hv")
        cal_fn <- pm$calibration_supp_filename %||%
          pub_figure_file(ctx, "supp_figure", "ML performance calibration")
        ctx <- save_figure(
          ctx, cal_fn, function() cal_comb,
          width = as.numeric(pm$calibration_supp_width %||% 14)[1L],
          height = as.numeric(pm$calibration_supp_height %||% 5.5)[1L]
        )
      }
    } else {
      if (!requireNamespace("cowplot", quietly = TRUE)) {
        cli::cli_alert_warning("combined_panel=TRUE 需要安装 cowplot 包，已跳过拼图。")
      } else {
        cli::cli_alert_warning(
          "combined_panel=TRUE 但所需子图未齐（layout={layout_spec$id}），已跳过拼图。"
        )
      }
    }
  }

  ## ── 可选：Train+Val bootstrap 表现表（默认关）────────────────────────────
  if (isTRUE(pm$bootstrap_ci_table %||% FALSE)) {
    root <- cfg$project$root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd())
    boot_src <- file.path(root, "R/ml_bootstrap_pub_tables.R")
    if (!file.exists(boot_src)) {
      cli::cli_alert_warning(
        "bootstrap_ci_table=TRUE 但未找到 {boot_src}，跳过 bootstrap 表现表。"
      )
    } else {
      source(boot_src, local = FALSE)
      preds <- ctx$results$ml_predictions_all %||% list()
      if (!length(preds)) {
        cli::cli_alert_warning(
          "bootstrap_ci_table=TRUE 但 ctx$results$ml_predictions_all 为空，跳过。"
        )
      } else {
        disp_map <- stats::setNames(
          vapply(names(preds), .pm_display_from_tag, character(1L)),
          names(preds)
        )
        hz <- as.numeric(pm$surv_horizon %||% 48)[1L]
        if (!is.finite(hz) || hz <= 0) hz <- 48
        B <- as.integer(pm$bootstrap_B %||% 1000L)[1L]
        seed <- as.integer(pm$bootstrap_seed %||% 42L)[1L]
        cli::cli_alert_info(
          "performance_ml bootstrap CI 表：horizon={hz}, B={B}, models={length(preds)}…"
        )
        tab_raw <- tryCatch(
          mlboot_build_performance_table(
            preds, display_names = disp_map, horizon = hz, B = B, seed = seed,
            model_order = display_order
          ),
          error = function(e) {
            cli::cli_alert_warning("bootstrap 表现表失败: {conditionMessage(e)}")
            NULL
          }
        )
        sci <- mlboot_performance_sci_df(tab_raw)
        if (!is.null(sci) && nrow(sci)) {
          tbl_dir <- ctx$output_dir_tables %||% file.path(ctx$output_dir, "Tables")
          if (!dir.exists(tbl_dir)) dir.create(tbl_dir, recursive = TRUE)
          boot_pub <- pub_paths(
            ctx, tbl_dir, "supp_table",
            "Bootstrap performance metrics (training and validation sets)",
            "xlsx"
          )
          export_sci_table(sci, boot_pub$filepath, title = boot_pub$title)
          ctx <- save_result(
            ctx, "performance_ml_bootstrap_ci", tab_raw,
            "Table_performance_bootstrap_ci.csv"
          )
          ctx$results$performance_ml_bootstrap_ci_sci <- sci
          cli::cli_alert_success(
            "bootstrap 表现表已导出（{sum(tab_raw$Dataset == 'Validation set')} 个验证集模型行）。"
          )
        } else {
          cli::cli_alert_warning("bootstrap 表现表无有效行，未导出。")
        }
      }
    }
  }

  ctx <- render_queued_figures(ctx)
  ctx <- render_queued_tables(ctx)

  ctx$results$performance_ml_done <- TRUE
  cli::cli_alert_success("block_performance_ml 完成（study_type={study_type}）。")
  ctx
}

register_block(
  "performance_ml",
  block_performance_ml,
  "ML 综合表现：平行线图、多模型 ROC/校准/DCA、CV 箱线图、性能宽表、可选 bootstrap CI 表（发病/预后）"
)
