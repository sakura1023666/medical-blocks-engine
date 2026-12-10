###############################################################################
#  ml_feature_selection_bundle — 多模型特征选择 + 共识 + 韦恩 + 导出主库 RDS
#
#  register_block: "ml_feature_selection_bundle"
#  前置: train_validation + multicollinearity_screen 后 Model2Factors
#  流程: 先 LASSO；若 5–12 个且含暴露 → 仅用 LASSO；否则跑其余算法至目标区间
###############################################################################

.mlfsb_ensure_blocks <- function(ctx) {
  root <- ctx$config$project$root %||% getwd()
  if (!exists("pipeline_source_block", mode = "function")) return(invisible(NULL))
  needed <- c(
    "feature_selection_lasso", "feature_selection_lasso_cox",
    "feature_selection_boruta",
    "feature_selection_bayesian", "feature_selection_random_forest",
    "feature_selection_bagged_trees", "feature_selection_lvq",
    "feature_selection_consensus", "feature_selection_venn"
  )
  sourced <- character(0)
  for (b in needed) {
    if (b %in% names(pipeline_block_sources(root))) {
      sourced <- pipeline_source_block(root, b, sourced)
    }
  }
  invisible(sourced)
}

.mlfsb_exposure_vars <- function(ctx) {
  cfg <- ctx$config
  exp <- character(0)
  if (exists("pipeline_index_exposure_var", mode = "function")) {
    exp <- as.character(pipeline_index_exposure_var(cfg))
  }
  exp <- unique(exp[nzchar(exp)])
  if (!length(exp)) {
    exp <- as.character((cfg$prediction %||% list())$index_vars %||% character(0))
    exp <- unique(exp[nzchar(exp)])
  }
  exp
}

## 按单因素 P 升序排列（无 P 的排后）
.mlfsb_order_by_univar_p <- function(vars, ctx) {
  vars <- unique(as.character(vars[nzchar(vars)]))
  if (!length(vars)) return(character(0))
  pmap <- ctx$results$univar_pvalues
  if (is.null(pmap) || !length(pmap)) {
    uc <- ctx$results$univar_coef
    if (is.data.frame(uc) && all(c("Variable", "P") %in% names(uc))) {
      pmap <- stats::setNames(as.numeric(uc$P), as.character(uc$Variable))
    }
  }
  if (is.null(pmap) || !length(pmap)) return(vars)
  pv <- suppressWarnings(as.numeric(pmap[vars]))
  vars[order(pv, na.last = TRUE)]
}

## Cox crude / 单因素 screening 池：仅 P < screening_cutoff 可进 ML
.mlfsb_require_crude_sig <- function(ctx) {
  fs <- ctx$config$feature_selection %||% list()
  uv <- ctx$config$univariate_prognosis %||% list()
  isTRUE(fs$require_crude_sig %||% uv$require_crude_sig_for_ml %||% TRUE)
}

.mlfsb_uv_screen_pool <- function(ctx) {
  pool <- unique(as.character(
    ctx$results$tb_screen_univar_features %||%
      ctx$results$tb1_univar_features %||%
      ctx$results$tb_screen %||%
      character(0)
  ))
  pool <- pool[nzchar(pool)]
  if (length(pool)) return(pool)
  ## 回退：从 univar_coef 按 screening_cutoff 重算（严格 P < cutoff）
  uc <- ctx$results$univar_coef
  if (!is.data.frame(uc) || !all(c("Variable", "P") %in% names(uc))) {
    return(character(0))
  }
  cut <- as.numeric(
    (ctx$config$univariate_prognosis %||% list())$screening_cutoff %||% 0.05
  )[1L]
  if (!is.finite(cut)) cut <- 0.05
  hit <- is.finite(as.numeric(uc$P)) & as.numeric(uc$P) < cut
  raw <- as.character(uc$Variable[hit])
  data_cols <- names(
    ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned %||% list()
  )
  if (!length(data_cols)) return(unique(raw[nzchar(raw)]))
  if (exists(".uvp01_extract_base_varname", mode = "function")) {
    return(.uvp01_extract_base_varname(raw, data_cols))
  }
  unique(raw[nzchar(raw)])
}

.mlfsb_intersect_crude_sig <- function(vars, ctx, label = "features") {
  vars <- unique(as.character(vars %||% character(0)))
  vars <- vars[nzchar(vars)]
  if (!length(vars) || !.mlfsb_require_crude_sig(ctx)) return(vars)
  pool <- .mlfsb_uv_screen_pool(ctx)
  if (!length(pool)) {
    cli::cli_alert_warning(
      "ml_feature_selection_bundle: require_crude_sig=TRUE 但无 UV screen 池，跳过 crude 相交（{label}）。"
    )
    return(vars)
  }
  ## 暴露指标允许保留（发病/有 index 时）；全变量预后通常无暴露
  keep_extra <- character(0)
  fs <- ctx$config$feature_selection %||% list()
  if (isTRUE(fs$allow_exposure_without_crude_sig %||% FALSE)) {
    keep_extra <- intersect(.mlfsb_exposure_vars(ctx), vars)
  }
  kept <- unique(c(intersect(vars, pool), keep_extra))
  dropped <- setdiff(vars, kept)
  if (length(dropped)) {
    cli::cli_alert_warning(
      "ml_feature_selection_bundle: 剔除 Cox crude/单因素不显著（P≥screening_cutoff）{label}: {paste(dropped, collapse = ', ')}"
    )
  }
  kept
}

.mlfsb_apply_crude_sig_to_ctx <- function(ctx) {
  if (!.mlfsb_require_crude_sig(ctx)) return(ctx)
  for (slot in c(
    "feature_selection_final", "feature_selection_venn_center", "ml_feature_names",
    "feature_selection_lasso_cox", "vif_screen_pass"
  )) {
    if (!is.null(ctx$results[[slot]])) {
      ctx$results[[slot]] <- .mlfsb_intersect_crude_sig(
        ctx$results[[slot]], ctx, label = slot
      )
    }
  }
  by_m <- ctx$results$feature_selection_by_model %||% list()
  if (length(by_m)) {
    ctx$results$feature_selection_by_model <- lapply(by_m, function(x) {
      .mlfsb_intersect_crude_sig(x, ctx, label = "by_model")
    })
  }
  ## Model2 / univar_features 可含强制 Age 作关联调整；ML 候选勿被 Age 污染
  ## 这里不改 Model2Factors（Table2 调整集），只保证 ML 终末槽位干净
  ctx
}

## KM Log-rank 门控：不显著不得进 ML（与合并 KM 同一 α；连续默认四分位）
.mlfsb_require_km_logrank_sig <- function(ctx) {
  fs <- ctx$config$feature_selection %||% list()
  km <- ctx$config$km_strata %||% list()
  isTRUE(fs$require_km_logrank_sig %||% km$require_km_logrank_sig_for_ml %||% FALSE)
}

.mlfsb_km_logrank_alpha <- function(ctx) {
  fs <- ctx$config$feature_selection %||% list()
  km <- ctx$config$km_strata %||% list()
  a <- suppressWarnings(as.numeric(
    fs$km_logrank_alpha %||% km$logrank_alpha %||% 0.05
  )[1L])
  if (!is.finite(a)) 0.05 else a
}

.mlfsb_km_event01 <- function(x, cfg, event_var) {
  if (exists(".kms02_coerce_event_01", mode = "function")) {
    return(as.numeric(.kms02_coerce_event_01(x, cfg, event_var)))
  }
  if (is.numeric(x) || is.logical(x)) {
    return(as.numeric(x %in% c(1, TRUE)))
  }
  xv <- trimws(as.character(x))
  as.numeric(tolower(xv) %in% c("1", "dead", "death", "expired", "yes", "event"))
}

.mlfsb_km_group_for_var <- function(dat, var, ctx) {
  fs <- ctx$config$feature_selection %||% list()
  method <- as.character(
    fs$km_logrank_method %||%
      (ctx$config$km_continuous %||% list())$method %||%
      "quartile"
  )[1L]
  force_fac <- unique(as.character(ctx$config$force_factor_vars %||% character(0)))
  x <- dat[[var]]
  as_factorish <- var %in% force_fac || is.factor(x) || is.character(x) || is.logical(x)
  if (!as_factorish && is.numeric(x)) {
    br <- NULL
    if (exists("pipeline_quantile_breaks", mode = "function")) {
      br <- tryCatch(
        pipeline_quantile_breaks(x, method = method),
        error = function(e) NULL
      )
    }
    if (is.null(br) || !length(br)) {
      probs <- switch(
        method,
        quartile = c(0, 0.25, 0.5, 0.75, 1),
        tertile = c(0, 1 / 3, 2 / 3, 1),
        c(0, 0.5, 1)
      )
      br <- as.numeric(stats::quantile(x, probs = probs, na.rm = TRUE, type = 7))
    }
    br <- unique(as.numeric(br))
    br <- br[is.finite(br)]
    if (length(br) < 3L) return(NULL)
    labs <- paste0("Q", seq_len(length(br) - 1L))
    g <- tryCatch(
      cut(x, breaks = br, include.lowest = TRUE, right = FALSE, labels = labs),
      error = function(e) NULL
    )
    if (is.null(g)) return(NULL)
    return(factor(as.character(g), levels = labs))
  }
  factor(as.character(x))
}

.mlfsb_km_logrank_p_one <- function(dat, var, time_var, event_var, ctx) {
  if (!var %in% names(dat)) return(NA_real_)
  g <- .mlfsb_km_group_for_var(dat, var, ctx)
  if (is.null(g)) return(NA_real_)
  ev <- .mlfsb_km_event01(dat[[event_var]], ctx$config, event_var)
  d <- data.frame(
    .t = as.numeric(dat[[time_var]]),
    .e = as.numeric(ev),
    .g = g,
    stringsAsFactors = FALSE
  )
  d <- d[is.finite(d$.t) & !is.na(d$.e) & !is.na(d$.g), , drop = FALSE]
  d$.g <- droplevels(d$.g)
  if (nrow(d) < 4L || nlevels(d$.g) < 2L) return(NA_real_)
  if (exists(".kms02_logrank_p_numeric", mode = "function")) {
    return(.kms02_logrank_p_numeric(stats::as.formula("Surv(.t, .e) ~ .g"), d))
  }
  sd <- tryCatch(
    survival::survdiff(survival::Surv(.t, .e) ~ .g, data = d),
    error = function(e) NULL
  )
  if (is.null(sd)) return(NA_real_)
  df <- length(sd$n) - 1L
  if (!is.finite(sd$chisq) || df < 1L) return(NA_real_)
  stats::pchisq(sd$chisq, df = df, lower.tail = FALSE)
}

.mlfsb_km_logrank_pool <- function(ctx, vars = NULL) {
  alpha <- .mlfsb_km_logrank_alpha(ctx)
  dat <- ctx$data$imputed %||% ctx$data$train %||% ctx$data$cleaned
  if (is.null(dat) || !is.data.frame(dat)) return(character(0))
  surv <- ctx$config$survival %||% list()
  time_var <- as.character(
    (ctx$config$feature_selection %||% list())$km_logrank_time_var %||%
      (ctx$config$km_strata %||% list())$time_var %||%
      surv$time_var %||% "OS_Months"
  )[1L]
  event_var <- as.character(
    (ctx$config$feature_selection %||% list())$km_logrank_event_var %||%
      (ctx$config$km_strata %||% list())$event_var %||%
      surv$event_var %||% "Death"
  )[1L]
  if (!all(c(time_var, event_var) %in% names(dat))) return(character(0))
  ## 尽量加载 KM 共用 Log-rank 实现，保证与 Fig3 同口径
  if (!exists(".kms02_logrank_p_numeric", mode = "function")) {
    root <- ctx$config$project$root %||%
      Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd())
    fp <- file.path(root, "Blocks/27_KM/02block_km_strata.R")
    if (file.exists(fp)) {
      try(source(fp, local = FALSE), silent = TRUE)
    }
  }
  cand <- unique(as.character(vars %||% character(0)))
  cand <- cand[nzchar(cand) & cand %in% names(dat)]
  if (!length(cand)) {
    cand <- setdiff(
      names(dat),
      c(time_var, event_var, as.character(ctx$config$data$id_column %||% character(0)))
    )
  }
  pmap <- list()
  keep <- character(0)
  for (v in cand) {
    pv <- .mlfsb_km_logrank_p_one(dat, v, time_var, event_var, ctx)
    pmap[[v]] <- pv
    if (is.finite(pv) && pv < alpha) keep <- c(keep, v)
  }
  ctx$results$km_logrank_by_feature <- pmap
  ctx$results$km_logrank_alpha <- alpha
  list(ctx = ctx, keep = unique(keep), pmap = pmap, alpha = alpha)
}

.mlfsb_intersect_km_logrank_sig <- function(vars, ctx, label = "features") {
  vars <- unique(as.character(vars %||% character(0)))
  vars <- vars[nzchar(vars)]
  if (!length(vars) || !.mlfsb_require_km_logrank_sig(ctx)) return(vars)
  built <- .mlfsb_km_logrank_pool(ctx, vars = vars)
  ## 池函数会写 results；调用方需接回 ctx —— 这里只返回 kept，pmap 已写入
  ## 注意：本函数不返回 ctx；apply_* 负责接 pool
  kept <- intersect(vars, built$keep)
  dropped <- setdiff(vars, kept)
  if (length(dropped)) {
    detail <- vapply(dropped, function(v) {
      pv <- built$pmap[[v]]
      if (!is.finite(pv)) paste0(v, "(NA)") else sprintf("%s(P=%.3g)", v, pv)
    }, character(1))
    cli::cli_alert_warning(
      "ml_feature_selection_bundle: 剔除 KM Log-rank 不显著（P≥{built$alpha}）{label}: {paste(detail, collapse = ', ')}"
    )
  }
  kept
}

.mlfsb_apply_km_logrank_sig_to_ctx <- function(ctx) {
  if (!.mlfsb_require_km_logrank_sig(ctx)) return(ctx)
  ## 先对当前终末特征算一遍，写入 km_logrank_by_feature
  slots <- c(
    "feature_selection_final", "feature_selection_venn_center", "ml_feature_names",
    "feature_selection_lasso_cox"
  )
  union_vars <- unique(unlist(lapply(slots, function(s) {
    as.character(ctx$results[[s]] %||% character(0))
  }), use.names = FALSE))
  built <- .mlfsb_km_logrank_pool(ctx, vars = union_vars)
  ctx <- built$ctx
  pool <- built$keep
  for (slot in slots) {
    if (is.null(ctx$results[[slot]])) next
    old <- unique(as.character(ctx$results[[slot]]))
    kept <- intersect(old, pool)
    dropped <- setdiff(old, kept)
    if (length(dropped)) {
      detail <- vapply(dropped, function(v) {
        pv <- built$pmap[[v]]
        if (!is.finite(pv)) paste0(v, "(NA)") else sprintf("%s(P=%.3g)", v, pv)
      }, character(1))
      cli::cli_alert_warning(
        "ml_feature_selection_bundle: 剔除 KM Log-rank 不显著（P≥{built$alpha}）{slot}: {paste(detail, collapse = ', ')}"
      )
    }
    ctx$results[[slot]] <- kept
  }
  by_m <- ctx$results$feature_selection_by_model %||% list()
  if (length(by_m)) {
    ctx$results$feature_selection_by_model <- lapply(by_m, function(x) {
      intersect(unique(as.character(x %||% character(0))), pool)
    })
  }
  ctx$results$km_logrank_dropped_from_ml <- setdiff(union_vars, pool)
  ctx
}

## 最终特征 < min 时放宽：暴露 → Age → 单因素(按P) → VIF/Model2 → 并集补足
## 预后 LASSO-Cox：默认关闭（应靠放宽 λ）；仅 pad_if_below_min=TRUE 时启用
.mlfsb_ensure_min_features <- function(ctx, fn_min = 3L) {
  fs <- ctx$config$feature_selection %||% list()
  if (isFALSE(fs$pad_if_below_min %||% TRUE)) {
    final0 <- as.character(
      ctx$results$feature_selection_final %||%
        ctx$results$ml_feature_names %||%
        character(0)
    )
    final0 <- unique(final0[nzchar(final0)])
    if (length(final0) < as.integer(fn_min)[1L]) {
      cli::cli_alert_info(
        "ml_feature_selection_bundle: pad_if_below_min=FALSE，不事后补足（当前 {length(final0)} < {fn_min}；应靠 LASSO λ 放宽）。"
      )
    }
    return(ctx)
  }
  fn_min <- as.integer(fn_min)[1L]
  if (is.na(fn_min) || fn_min < 1L) fn_min <- 3L
  final <- as.character(
    ctx$results$feature_selection_final %||%
      ctx$results$ml_feature_names %||%
      character(0)
  )
  final <- unique(final[nzchar(final)])
  if (length(final) >= fn_min) return(ctx)

  data_cols <- names(
    ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned %||% list()
  )
  exposure <- intersect(.mlfsb_exposure_vars(ctx), data_cols)
  age <- intersect(c("Age", "age"), data_cols)
  uv <- .mlfsb_order_by_univar_p(
    as.character(ctx$results$univar_features %||% character(0)), ctx
  )
  uv <- intersect(uv, data_cols)
  vif <- as.character(ctx$results$vif_screen_pass %||% character(0))
  vif <- intersect(vif[nzchar(vif)], data_cols)
  m2 <- as.character(ctx$results$Model2Factors %||% character(0))
  m2 <- intersect(m2[nzchar(m2)], data_cols)
  ## 全模型入选并集（最宽）
  by_m <- ctx$results$feature_selection_by_model %||% list()
  union_m <- unique(unlist(lapply(by_m, function(x) as.character(x)), use.names = FALSE))
  union_m <- intersect(union_m[nzchar(union_m)], data_cols)

  ## Age 仅当已在 crude/UV screen 池内才可补；禁止用 NS Age 凑数
  if (.mlfsb_require_crude_sig(ctx)) {
    uv_pool <- .mlfsb_uv_screen_pool(ctx)
    age <- intersect(age, uv_pool)
    uv <- intersect(uv, uv_pool)
    vif <- intersect(vif, uv_pool)
    m2 <- intersect(m2, uv_pool)
    union_m <- intersect(union_m, uv_pool)
  }
  pool_ordered <- unique(c(exposure, age, final, uv, union_m, vif, m2))
  need <- fn_min - length(final)
  add <- setdiff(pool_ordered, final)
  if (length(add) < need) {
    cli::cli_alert_warning(
      "ml_feature_selection_bundle: 放宽后仍仅能补到 {length(final) + length(add)} / {fn_min}（候选池不足）。"
    )
  }
  padded <- unique(c(final, head(add, max(need, 0L))))
  ctx$results$feature_selection_final <- padded
  ctx$results$feature_selection_venn_center <- padded
  ctx$results$ml_feature_names <- padded
  ctx$results$feature_selection_min_padded <- TRUE
  ctx$results$feature_selection_min_padded_from <- length(final)
  cli::cli_alert_warning(
    "ml_feature_selection_bundle: 最终特征 {length(final)} < {fn_min}，已放宽条件补足至 {length(padded)}: {paste(padded, collapse = ', ')}"
  )
  ctx
}

.mlfsb_lasso_sufficient <- function(ctx, fs) {
  lasso_feats <- as.character(ctx$results$feature_selection_by_model$lasso %||% character(0))
  lasso_feats <- unique(lasso_feats[nzchar(lasso_feats)])
  n <- length(lasso_feats)
  fn_min <- as.integer(fs$target_n_features_min %||% 5L)[1L]
  fn_max <- as.integer(fs$target_n_features_max %||% 12L)[1L]
  if (!is.finite(fn_min) || !is.finite(fn_max) || fn_min > fn_max) {
    fn_min <- 5L; fn_max <- 12L
  }
  if (n < fn_min || n > fn_max) return(FALSE)
  require_exp <- isTRUE((ctx$config$feature_selection_venn %||% list())$require_exposure_in_features %||% FALSE)
  if (!require_exp) return(TRUE)
  exposure <- .mlfsb_exposure_vars(ctx)
  if (!length(exposure)) return(TRUE)
  any(exposure %in% lasso_feats)
}

## 引擎铁律：暴露未进 LASSO（非零系数）→ 整指标 failed（不可靠 force_composite 事后塞入）
.mlfsb_fail_if_exposure_not_in_lasso_enabled <- function(ctx) {
  fs <- ctx$config$feature_selection %||% list()
  fsv <- ctx$config$feature_selection_venn %||% list()
  if (!is.null(fs$fail_if_exposure_not_in_lasso)) {
    return(isTRUE(fs$fail_if_exposure_not_in_lasso))
  }
  ## 默认跟随 require_exposure_in_features（ML 共享 overrides 为 TRUE）
  isTRUE(fsv$require_exposure_in_features %||% fs$require_exposure_in_features %||% FALSE)
}

.mlfsb_assert_exposure_in_lasso <- function(ctx, lasso_feats, method_lab = "LASSO") {
  if (!.mlfsb_fail_if_exposure_not_in_lasso_enabled(ctx)) {
    return(invisible(TRUE))
  }
  exposure <- .mlfsb_exposure_vars(ctx)
  data_cols <- names(
    ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned %||% list()
  )
  exposure <- intersect(as.character(exposure), data_cols)
  if (!length(exposure)) return(invisible(TRUE))
  lasso_feats <- unique(as.character(lasso_feats %||% character(0)))
  lasso_feats <- lasso_feats[nzchar(lasso_feats)]
  missing <- setdiff(exposure, lasso_feats)
  if (!length(missing)) return(invisible(TRUE))
  stop(
    "LASSO_EXPOSURE_NOT_SELECTED: 暴露指标 ",
    paste(missing, collapse = ", "),
    " 未进入 ", method_lab, " 筛选（非零系数），本指标判为 failed。",
    call. = FALSE
  )
}

.mlfsb_run_methods <- function(ctx) {
  .mlfsb_ensure_blocks(ctx)
  fs <- ctx$config$feature_selection %||% list()
  if (isFALSE(fs$enable %||% TRUE)) {
    m2 <- ctx$results$Model2Factors %||% ctx$results$univar_features %||% character(0)
    ctx$results$feature_selection_final <- as.character(m2)
    return(ctx)
  }

  lasso_first <- isTRUE(fs$lasso_first %||% TRUE)
  methods <- fs$methods
  if (isTRUE(fs$auto_methods %||% TRUE) && (is.null(methods) || !length(methods))) {
    methods <- c("lasso", "boruta", "random_forest", "bayesian", "bagged_trees", "lvq")
  }
  methods <- tolower(as.character(methods))
  methods <- gsub("-", "_", methods, fixed = TRUE)
  methods[methods %in% c("lasocox", "cox_lasso", "lassocox")] <- "lasso_cox"
  method_map <- list(
    lasso = "feature_selection_lasso",
    lasso_cox = "feature_selection_lasso_cox",
    boruta = "feature_selection_boruta",
    bayesian = "feature_selection_bayesian",
    random_forest = "feature_selection_random_forest",
    bagged_trees = "feature_selection_bagged_trees",
    lvq = "feature_selection_lvq"
  )

  run_one <- function(m) {
    blk <- method_map[[m]]
    if (is.null(blk)) return(ctx)
    root <- ctx$config$project$root %||% getwd()
    if (exists("pipeline_source_block", mode = "function") &&
        blk %in% names(pipeline_block_sources(root))) {
      pipeline_source_block(root, blk)
    }
    if (exists(blk, envir = .block_registry)) {
      ctx <<- run_block(ctx, blk)
    }
    ctx
  }

  ## 预后专用：仅 LASSO-Cox，不跑多模型共识
  only_lasso_cox <- length(setdiff(methods, "lasso_cox")) == 0L && "lasso_cox" %in% methods
  if (only_lasso_cox || ("lasso_cox" %in% methods && length(setdiff(methods, c("lasso_cox", "lasso"))) == 0L && !"lasso" %in% methods)) {
    ctx <- run_one("lasso_cox")
    cox_feats <- as.character(
      ctx$results$feature_selection_by_model$lasso_cox %||%
        ctx$results$feature_selection_final %||% character(0)
    )
    cox_feats <- unique(cox_feats[nzchar(cox_feats)])
    .mlfsb_assert_exposure_in_lasso(ctx, cox_feats, method_lab = "LASSO-Cox")
    if (length(cox_feats)) {
      ctx$results$feature_selection_final <- cox_feats
      ctx$results$feature_selection_venn_center <- cox_feats
      ctx$results$ml_feature_names <- cox_feats
      ctx$results$feature_selection_lasso_only <- TRUE
      ctx$results$feature_selection_methods_selected <- "lasso_cox"
      ctx$results$feature_selection_by_model <- modifyList(
        ctx$results$feature_selection_by_model %||% list(),
        list(lasso_cox = cox_feats, lasso = cox_feats)
      )
      cli::cli_alert_success(
        "ml_feature_selection_bundle: 仅 LASSO-Cox，采用 {length(cox_feats)} 个特征。"
      )
      if (isTRUE(fs$draw_venn %||% TRUE)) {
        ctx$results$feature_selection_venn_input <- list(
          by_model = list(lasso_cox = cox_feats),
          by_model_all = list(lasso_cox = cox_feats),
          final = cox_feats,
          selected_methods = "lasso_cox",
          selection_source = "single_method",
          comp_in_final = character(0),
          U = cox_feats,
          overlap_eligible = TRUE,
          method_names = "lasso_cox",
          overlap_methods = "lasso_cox",
          list_in = list(lasso_cox = cox_feats),
          list_in_full = list(lasso_cox = cox_feats)
        )
        ctx <- tryCatch(
          run_block(ctx, "feature_selection_venn"),
          error = function(e) {
            cli::cli_alert_warning("feature_selection_venn 跳过: {conditionMessage(e)}")
            ctx
          }
        )
      }
      return(ctx)
    }
    cli::cli_alert_warning(
      "ml_feature_selection_bundle: LASSO-Cox 未选出特征，将回退其它方法（若有）。"
    )
    methods <- setdiff(methods, "lasso_cox")
  }

  only_lasso <- length(setdiff(methods, "lasso")) == 0L && "lasso" %in% methods
  if ("lasso" %in% methods) {
    ctx <- run_one("lasso")
    lasso_feats <- as.character(ctx$results$feature_selection_by_model$lasso %||% character(0))
    lasso_feats <- unique(lasso_feats[nzchar(lasso_feats)])
    ## 暴露必须被 LASSO 选中；未选中立即 failed（禁止再跑其它 FS / force 塞入）
    .mlfsb_assert_exposure_in_lasso(ctx, lasso_feats, method_lab = "LASSO")
    use_lasso_only <- length(lasso_feats) > 0L && (
      only_lasso || (lasso_first && .mlfsb_lasso_sufficient(ctx, fs))
    )
    if (use_lasso_only) {
      ctx$results$feature_selection_final <- lasso_feats
      ctx$results$feature_selection_venn_center <- lasso_feats
      ctx$results$ml_feature_names <- lasso_feats
      ctx$results$feature_selection_lasso_only <- TRUE
      ctx$results$feature_selection_methods_selected <- "lasso"
      ctx$results$feature_selection_by_model <- modifyList(
        ctx$results$feature_selection_by_model %||% list(),
        list(lasso = lasso_feats)
      )
      fn_min <- as.integer(fs$target_n_features_min %||% 5L)[1L]
      fn_max <- as.integer(fs$target_n_features_max %||% 12L)[1L]
      if (only_lasso) {
        cli::cli_alert_success(
          "ml_feature_selection_bundle: 仅 LASSO，采用 {length(lasso_feats)} 个特征（目标参考 {fn_min}-{fn_max}）。"
        )
      } else {
        cli::cli_alert_success(
          "ml_feature_selection_bundle: LASSO 已选出 {length(lasso_feats)} 个特征（目标 {fn_min}-{fn_max} 且含暴露），跳过后续算法。"
        )
      }
      ## 单方法：仍跑 venn 块，把 LASSO 两图上下拼成 Figure S1（不是韦恩）
      if (isTRUE(fs$draw_venn %||% TRUE)) {
        ## 早退未跑 consensus，需手写最小 venn_input，否则块会缺输入直接跳过
        ctx$results$feature_selection_venn_input <- list(
          by_model = list(lasso = lasso_feats),
          by_model_all = list(lasso = lasso_feats),
          final = lasso_feats,
          selected_methods = "lasso",
          selection_source = "single_method",
          comp_in_final = character(0),
          U = lasso_feats,
          overlap_eligible = TRUE,
          method_names = "lasso",
          overlap_methods = "lasso",
          list_in = list(lasso = lasso_feats),
          list_in_full = list(lasso = lasso_feats)
        )
        ctx <- tryCatch(
          run_block(ctx, "feature_selection_venn"),
          error = function(e) {
            cli::cli_alert_warning("feature_selection_venn 跳过: {conditionMessage(e)}")
            ctx
          }
        )
      }
      return(ctx)
    }
    if (lasso_first) {
      cli::cli_alert_info(
        "ml_feature_selection_bundle: LASSO 未达目标区间或未含暴露，继续运行其余特征选择算法。"
      )
    }
    methods <- setdiff(methods, "lasso")
  }

  for (m in methods) ctx <- run_one(m)

  ctx <- tryCatch(
    run_block(ctx, "feature_selection_consensus"),
    error = function(e) {
      lasso_fb <- as.character(ctx$results$feature_selection_by_model$lasso %||% character(0))
      lasso_fb <- unique(lasso_fb[nzchar(lasso_fb)])
      fn_min <- as.integer(fs$target_n_features_min %||% 3L)[1L]
      fn_max <- as.integer(fs$target_n_features_max %||% 12L)[1L]
      ## 即使不足 min 也先落地，交给后续 .mlfsb_ensure_min_features 放宽补足
      if (length(lasso_fb)) {
        data_cols <- names(
          ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned %||% list()
        )
        exp_fb <- intersect(.mlfsb_exposure_vars(ctx), data_cols)
        if (length(exp_fb)) lasso_fb <- unique(c(lasso_fb, exp_fb))
        cli::cli_alert_warning(
          "feature_selection_consensus 失败，暂用 LASSO 特征 ({length(lasso_fb)} 个，目标 {fn_min}-{fn_max})，稍后放宽补足: {conditionMessage(e)}"
        )
        if (length(exp_fb)) {
          cli::cli_alert_info(
            "LASSO 回退已强制并入暴露指标: {paste(exp_fb, collapse = ', ')}"
          )
        }
        ctx$results$feature_selection_final <- lasso_fb
        ctx$results$feature_selection_venn_center <- lasso_fb
        ctx$results$ml_feature_names <- lasso_fb
        ctx
      } else {
        ## 无 LASSO 结果：用并集/Model2 占位，仍交 ensure_min 补足
        by_m <- ctx$results$feature_selection_by_model %||% list()
        union_fb <- unique(unlist(lapply(by_m, function(x) as.character(x)), use.names = FALSE))
        union_fb <- unique(c(
          union_fb[nzchar(union_fb)],
          as.character(ctx$results$Model2Factors %||% character(0))
        ))
        union_fb <- union_fb[nzchar(union_fb)]
        if (length(union_fb)) {
          data_cols <- names(
            ctx$data$train %||% ctx$data$imputed %||% ctx$data$cleaned %||% list()
          )
          exp_fb <- intersect(.mlfsb_exposure_vars(ctx), data_cols)
          if (length(exp_fb)) union_fb <- unique(c(union_fb, exp_fb))
          cli::cli_alert_warning(
            "feature_selection_consensus 失败且无 LASSO，暂用模型并集/Model2 ({length(union_fb)} 个): {conditionMessage(e)}"
          )
          ctx$results$feature_selection_final <- union_fb
          ctx$results$feature_selection_venn_center <- union_fb
          ctx$results$ml_feature_names <- union_fb
          ctx
        } else {
          stop(conditionMessage(e), call. = FALSE)
        }
      }
    }
  )
  if (isTRUE(fs$draw_venn %||% TRUE)) {
    ctx <- tryCatch(
      run_block(ctx, "feature_selection_venn"),
      error = function(e) {
        cli::cli_alert_warning("feature_selection_venn 跳过: {conditionMessage(e)}")
        ctx
      }
    )
  }
  ctx
}

## 剔除调查权重 / 结局别名 / 系统列，禁止进最终 ML 特征
.mlfsb_strip_forbidden_features <- function(vars, ctx) {
  vars <- unique(as.character(vars %||% character(0)))
  vars <- vars[nzchar(vars)]
  if (!length(vars)) return(character(0))
  cfg <- ctx$config %||% list()
  outcome <- as.character(
    (cfg$data %||% list())$outcome_column %||%
      (cfg$incidence %||% list())$outcome_var %||%
      character(0)
  )
  drop <- unique(c(
    if (exists("pipeline_meta_exclude_cols", mode = "function")) pipeline_meta_exclude_cols() else character(0),
    if (exists("pipeline_get_sys_cols", mode = "function")) pipeline_get_sys_cols(cfg) else character(0),
    outcome,
    "Group", "Disease", "Disease_Group", "fustatus", "futime"
  ))
  drop <- drop[nzchar(drop)]
  kept <- setdiff(vars, drop)
  dropped <- setdiff(vars, kept)
  if (length(dropped)) {
    cli::cli_alert_warning(
      "ml_feature_selection_bundle: 已剔除权重/结局/系统列: {paste(dropped, collapse = ', ')}"
    )
  }
  kept
}

.mlfsb_apply_strip_to_ctx <- function(ctx) {
  for (slot in c(
    "feature_selection_final", "feature_selection_venn_center", "ml_feature_names"
  )) {
    ctx$results[[slot]] <- .mlfsb_strip_forbidden_features(ctx$results[[slot]], ctx)
  }
  by_m <- ctx$results$feature_selection_by_model %||% list()
  if (length(by_m)) {
    ctx$results$feature_selection_by_model <- lapply(by_m, function(x) {
      .mlfsb_strip_forbidden_features(x, ctx)
    })
  }
  # VIF / Model2 候选池同步清权重（供后续 LASSO）
  for (slot in c("vif_screen_pass", "Model2Factors", "univar_features", "tb1", "tb_screen")) {
    if (!is.null(ctx$results[[slot]])) {
      ctx$results[[slot]] <- .mlfsb_strip_forbidden_features(ctx$results[[slot]], ctx)
    }
  }
  ctx
}

block_ml_feature_selection_bundle <- function(ctx, ...) {
  bl <- ctx$config$ml_feature_selection_bundle %||% list()
  if (isFALSE(bl$enable %||% TRUE)) {
    cli::cli_alert_info("ml_feature_selection_bundle$enable=FALSE，跳过。")
    return(ctx)
  }
  root <- ctx$config$project$root %||% getwd()
  if (!exists("inject_feature_selection_compound_indices", mode = "function")) {
    source(file.path(root, "R/ml_dual_pipeline_helpers.R"), local = FALSE)
  }
  fs_cfg <- ctx$config$feature_selection %||% list()
  fn_min <- as.integer(fs_cfg$target_n_features_min %||% 3L)[1L]
  if (is.na(fn_min) || fn_min < 1L) fn_min <- 3L

  ## 课题可显式锁定最终特征（小样本少特征），跳过 LASSO/共识
  force_final <- unique(as.character(
    fs_cfg$force_final %||% bl$force_final %||% character(0)
  ))
  force_final <- force_final[nzchar(force_final)]
  if (length(force_final)) {
    data_cols <- names(ctx$data$imputed %||% ctx$data$train %||% ctx$data$cleaned %||% list())
    ## 别名：UricAcid ↔ Uric_Acid
    alias <- c(UricAcid = "Uric_Acid", Uric_Acid = "Uric_Acid", UA_Cr = "UA_CR")
    mapped <- vapply(force_final, function(v) {
      if (v %in% data_cols) return(v)
      if (!is.null(alias[[v]]) && alias[[v]] %in% data_cols) return(alias[[v]])
      if (identical(v, "Uric_Acid") && "UricAcid" %in% data_cols) return("UricAcid")
      v
    }, character(1L))
    keep <- unique(mapped[mapped %in% data_cols])
    if (!length(keep)) {
      stop("feature_selection$force_final 均不在数据中: ", paste(force_final, collapse = ", "), call. = FALSE)
    }
    ctx$results$feature_selection_final <- keep
    ctx$results$feature_selection_venn_center <- keep
    ctx$results$ml_feature_names <- keep
    ctx$results$feature_selection_by_model <- list(forced = keep)
    ctx$results$feature_selection_forced <- TRUE
    cli::cli_alert_success(
      "ml_feature_selection_bundle: 使用 force_final 锁定 {length(keep)} 个特征: {paste(keep, collapse = ', ')}"
    )
    if (isTRUE(bl$export_for_secondary %||% TRUE)) {
      if (!exists("pipeline_export_primary_ml_features", mode = "function")) {
        source(file.path(root, "R/ml_dual_pipeline_helpers.R"), local = FALSE)
      }
      if (identical(ctx$config$dual_db$current_db %||% "nhanes", "nhanes") ||
          identical(ctx$config$multi_db$role %||% "primary", "primary")) {
        pipeline_export_primary_ml_features(ctx, root, ctx$config)
      }
    }
    return(ctx)
  }

  ## Cox 表可能把 Model2Factors 缩成 Age+GCS；ML 候选池必须从 VIF 恢复
  vif_pass <- as.character(ctx$results$vif_screen_pass %||% character(0))
  vif_pass <- vif_pass[nzchar(vif_pass)]
  if (length(vif_pass) >= 3L) {
    m2_now <- as.character(ctx$results$Model2Factors %||% character(0))
    if (length(m2_now) < 3L || !all(vif_pass %in% m2_now)) {
      age <- intersect(c("Age", "age"), names(ctx$data$imputed %||% ctx$data$train %||% list()))
      ## 禁止把 crude 不显著的 Age 塞进 ML 候选恢复池
      if (.mlfsb_require_crude_sig(ctx)) {
        age <- intersect(age, .mlfsb_uv_screen_pool(ctx))
      }
      exp_var <- character(0)
      if (exists("pipeline_index_exposure_var", mode = "function")) {
        exp_var <- as.character(pipeline_index_exposure_var(ctx$config) %||% character(0))
      }
      restored <- unique(c(age, vif_pass, exp_var, m2_now))
      restored <- restored[nzchar(restored)]
      if (.mlfsb_require_crude_sig(ctx)) {
        restored <- .mlfsb_intersect_crude_sig(restored, ctx, label = "Model2_restored")
      }
      ctx$results$Model2Factors <- restored
      ctx$results$ml_model2_restored_from_vif <- TRUE
      cli::cli_alert_info(
        "ml_feature_selection_bundle: 从 VIF 恢复 ML 候选池 ({length(restored)}): {paste(restored, collapse = ', ')}"
      )
    }
  }
  ## 候选池仍 < min：用单因素按 P 补足，避免 LASSO「候选不足」硬停
  m2_now <- as.character(ctx$results$Model2Factors %||% character(0))
  m2_now <- m2_now[nzchar(m2_now)]
  if (length(m2_now) < fn_min) {
    data_cols <- names(ctx$data$imputed %||% ctx$data$train %||% list())
    uv_ord <- .mlfsb_order_by_univar_p(
      as.character(ctx$results$univar_features %||% character(0)), ctx
    )
    uv_ord <- intersect(uv_ord, data_cols)
    age <- intersect(c("Age", "age"), data_cols)
    if (.mlfsb_require_crude_sig(ctx)) {
      uv_pool <- .mlfsb_uv_screen_pool(ctx)
      age <- intersect(age, uv_pool)
      uv_ord <- intersect(uv_ord, uv_pool)
      vif_pass <- intersect(vif_pass, uv_pool)
    }
    exp_var <- intersect(.mlfsb_exposure_vars(ctx), data_cols)
    expanded <- unique(c(exp_var, age, m2_now, uv_ord, vif_pass))
    expanded <- intersect(expanded[nzchar(expanded)], data_cols)
    if (length(expanded) > length(m2_now)) {
      ctx$results$Model2Factors <- expanded
      cli::cli_alert_warning(
        "ml_feature_selection_bundle: 候选池 {length(m2_now)} < {fn_min}，已放宽并入单因素/暴露至 {length(expanded)} 个。"
      )
    }
  }
  db_tag <- ctx$config$project$database %||% "NHANES"
  ## 进 FS 前先清权重/结局列，避免 LASSO/LVQ 选中 WTSOG2YR
  ctx <- .mlfsb_apply_strip_to_ctx(ctx)
  ## VIF 候选先与 crude 显著池相交，防止强制 Age 等泄漏进 LASSO
  if (!is.null(ctx$results$vif_screen_pass)) {
    ctx$results$vif_screen_pass <- .mlfsb_intersect_crude_sig(
      ctx$results$vif_screen_pass, ctx, label = "vif_screen_pass"
    )
  }
  ctx <- inject_feature_selection_compound_indices(ctx, db_tag)
  ctx <- .mlfsb_run_methods(ctx)
  ## ICU 严重度评分成分重叠：APSIII/SAPSII/OASIS/SOFA/GCS 最多保留 1 个
  root <- ctx$config$project$root %||% getwd()
  overlap_helper <- file.path(root, "R/ml_severity_score_overlap.R")
  if (file.exists(overlap_helper)) source(overlap_helper, local = FALSE)
  if (exists("ml_apply_severity_score_dedupe_to_ctx", mode = "function")) {
    ctx <- ml_apply_severity_score_dedupe_to_ctx(ctx)
  }
  ## 最终特征必须 ≥ min：不足则按暴露/Age/单因素P/并集放宽补足
  ctx <- .mlfsb_ensure_min_features(ctx, fn_min = fn_min)
  ctx <- .mlfsb_apply_strip_to_ctx(ctx)
  ## 终末硬门控：Cox crude/单因素不显著不得进 ML
  ctx <- .mlfsb_apply_crude_sig_to_ctx(ctx)
  ## 终末硬门控：KM Log-rank 不显著不得进 ML（连续四分位 / 分类原水平）
  ctx <- .mlfsb_apply_km_logrank_sig_to_ctx(ctx)
  if (isTRUE(bl$export_for_secondary %||% TRUE)) {
    root <- ctx$config$project$root %||% getwd()
    if (!exists("pipeline_export_primary_ml_features", mode = "function")) {
      source(file.path(root, "R/ml_dual_pipeline_helpers.R"), local = FALSE)
    }
    if (identical(ctx$config$dual_db$current_db %||% "nhanes", "nhanes") ||
        identical(ctx$config$multi_db$role %||% "primary", "primary")) {
      pipeline_export_primary_ml_features(ctx, root, ctx$config)
    }
  }
  ctx
}

register_block(
  "ml_feature_selection_bundle",
  block_ml_feature_selection_bundle,
  "LASSO优先 → 其余算法/共识/韦恩 + 导出主库特征 RDS"
)
