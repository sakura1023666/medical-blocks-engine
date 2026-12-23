###############################################################################
#  remove_outliers — 基于 Q10/Q90 + 1.5×IQR 的异常值行移除
#
#  register_block: "remove_outliers"
#  典型流水线: imputation / process_environment_data → remove_outliers → 分析 block
#
#  算法（针对每个指定列）：
#    1. 计算第 low_prob 和第 high_prob 百分位数（默认 Q10 / Q90）
#    2. 异常上下界 = 分位数 ± iqr_factor × IQR（默认 1.5×IQR）
#    3. 目标列超出 [下界, 上界] 的行整行移除
#    4. 目标列本身为 NA 的行**保留**（不视为异常值）
#    5. 其他列已有的 NA 不受影响（原 Remove_outliers.R v1 用 na.omit 会意外删除这些行）
#
#  # ── 版本对比说明 ──────────────────────────────────────────────────────────
#  Remove_outliers.R (v1) 的两处 bug（已在此 block 修复）：
#    Bug 1: df[,Num] 使用位置/字符串索引，数值索引时可能误操作；
#           修复: 统一使用 df[[col]] 安全取列
#    Bug 2: 将异常值设为 NA 后用 na.omit(df) 删行，会把其他列本来有 NA 的行也一并删除；
#           修复: 直接计算有效行索引（valid_rows），只移除目标列越界的行
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data[[data_slot]]（优先 imputed，回退 cleaned）
#
#  # ── 配置 config$remove_outliers ──────────────────────────────────────────
#  remove_outliers = list(
#    cols       = NULL,       # 要处理的列名向量；NULL = 自动选取所有数值列
#    data_slot  = "imputed",  # 处理哪个数据槽："imputed" 或 "cleaned"
#    low_prob   = 0.1,        # 下分位概率（默认 Q10）
#    high_prob  = 0.9,        # 上分位概率（默认 Q90）
#    iqr_factor = 1.5         # IQR 倍数
#  ),
#
#  # ── 读写 ctx / 产出 ───────────────────────────────────────────────────────
#  写: ctx$data[[data_slot]] — 移除异常值行后的数据（原槽就地替换）
###############################################################################

# ── 独立工具函数（可在 Block 流水线外直接调用）──────────────────────────────
#
#  用法示例:
#    df_clean <- remove_outliers_col(df, "BMI")
#    df_clean <- remove_outliers_col(df, "BMI", low_prob = 0.05, high_prob = 0.95)
#
remove_outliers_col <- function(df, col, low_prob = 0.1, high_prob = 0.9,
                                iqr_factor = 1.5, na.rm = TRUE) {
  if (!col %in% names(df)) {
    warning("remove_outliers_col: column '", col, "' not found in data frame.")
    return(df)
  }

  x   <- df[[col]]
  qnt <- quantile(x, probs = c(low_prob, high_prob), na.rm = na.rm)
  H   <- iqr_factor * IQR(x, na.rm = na.rm)
  lo  <- qnt[1L] - H
  hi  <- qnt[2L] + H

  # 保留 NA 行（NA 不是异常值）；移除目标列值超出 (lo, hi) 的行
  valid_rows <- is.na(x) | (x > lo & x < hi)
  df[valid_rows, , drop = FALSE]
}

# ── Block 主函数 ──────────────────────────────────────────────────────────────
block_remove_outliers <- function(ctx, ...) {
  cfg    <- ctx$config
  ol_cfg <- cfg$remove_outliers %||% list()

  if (!isTRUE(ol_cfg$enable %||% TRUE)) {
    cli::cli_alert_info("remove_outliers: enable=FALSE，跳过。")
    return(ctx)
  }

  data_slot <- as.character(ol_cfg$data_slot %||% "imputed")
  df        <- ctx$data[[data_slot]]

  # 若首选槽为空则回退另一槽
  if (is.null(df) || !is.data.frame(df)) {
    fallback  <- if (data_slot == "imputed") "cleaned" else "imputed"
    df        <- ctx$data[[fallback]]
    if (!is.null(df) && is.data.frame(df)) {
      cli::cli_alert_info(
        "remove_outliers: '{data_slot}' \u4e3a\u7a7a\uff0c\u56de\u9000\u4f7f\u7528 '{fallback}'\u3002"
      )
      data_slot <- fallback
    }
  }
  if (is.null(df) || !is.data.frame(df)) {
    stop("remove_outliers: \u672a\u627e\u5230\u6570\u636e\uff0c\u8bf7\u5148\u8fd0\u884c\u4e0a\u6e38\u6570\u636e\u51c6\u5907 block\u3002")
  }

  # 必须用 [["cols"]]：`$cols` 会部分匹配到 `cols_source`（Feiler 配置踩坑）
  cols <- ol_cfg[["cols"]]
  if (is.null(cols)) cols <- ol_cfg[["target_cols"]]
  if (is.null(cols)) cols <- character(0)
  cols <- as.character(cols)
  cols <- cols[nzchar(cols)]
  cols_source <- tolower(as.character(ol_cfg[["cols_source"]] %||% "")[1L])
  # Feiler 对齐：cols_source 优先于空的 cols/target_cols
  if (!length(cols) && cols_source %in% c(
    "clinical_gate", "select_vocs_clinical_gate", "gate", "analysis", "select_vocs"
  )) {
    if (identical(cols_source, "select_vocs")) {
      cols <- as.character(ctx$results$select_vocs %||% character(0))
    } else {
      cols <- as.character(
        ctx$results$select_vocs_clinical_gate %||%
          ctx$results$select_vocs %||%
          character(0)
      )
    }
    cols <- cols[nzchar(cols)]
    cli::cli_alert_info(
      "remove_outliers: cols_source={cols_source}，用分析暴露 {length(cols)} 列: {paste(cols, collapse = ', ')}"
    )
    # 门禁通过集为空时禁止回退到「全部 URX」做并集 IQR（会把分析集剔成 0）
    if (!length(cols) && cols_source %in% c(
      "clinical_gate", "select_vocs_clinical_gate", "gate", "analysis", "select_vocs"
    )) {
      cli::cli_alert_warning(
        "remove_outliers: cols_source={cols_source} 但 select_vocs 为空，跳过 IQR（保留当前分析帧）。"
      )
      ctx$results$remove_outliers_skipped_empty_gate <- TRUE
      return(ctx)
    }
  }
  if (!length(cols)) {
    env_cfg <- cfg$environment %||% list()
    pat <- as.character(env_cfg$voc_col_pattern %||% "^URX")[1L]
    cols <- names(df)[grepl(pat, names(df), ignore.case = TRUE)]
    if (exists("environment_voc_exclude_fixed", mode = "function")) {
      cols <- setdiff(cols, environment_voc_exclude_fixed(cfg))
    }
    wt_cols <- c(
      cfg$nhanes$survey_weight %||% character(0),
      cfg$nhanes$survey_cluster %||% character(0),
      cfg$nhanes$survey_strata %||% character(0),
      cfg$data$id_column %||% character(0),
      "SEQN", "ID", "WTMEC2YR", "WTINT2YR", "SDMVPSU", "SDMVSTRA"
    )
    cols <- setdiff(cols, as.character(wt_cols))
  }
  cols <- intersect(as.character(cols), names(df))

  if (length(cols) == 0L) {
    cli::cli_alert_warning("remove_outliers: \u65e0\u53ef\u5904\u7406\u7684\u6570\u503c\u5217\uff0c\u8df3\u8fc7\u3002")
    return(ctx)
  }

  low_prob   <- as.numeric(ol_cfg$low_prob   %||% 0.1)
  high_prob  <- as.numeric(ol_cfg$high_prob  %||% 0.9)
  iqr_factor <- as.numeric(ol_cfg$iqr_factor %||% 1.5)
  # Feiler Environ Res 2026 §2.1: Q1/Q3 ± 3×IQR，在同一批样本上对 any variable 取并集后一次性剔人
  mode <- tolower(as.character(ol_cfg$mode %||% "sequential")[1L])

  n_before <- nrow(df)
  df_pre_iqr <- df
  select_pre_iqr <- unique(as.character(
    ctx$results$select_vocs_clinical_gate %||% ctx$results$select_vocs %||% character(0)
  ))

  if (mode %in% c("one_pass", "feiler", "union")) {
    keep <- rep(TRUE, nrow(df))
    per_col <- integer(0)
    names(per_col) <- character(0)
    for (col in cols) {
      x <- df[[col]]
      if (!is.numeric(x) && !is.integer(x)) next
      qnt <- stats::quantile(x, probs = c(low_prob, high_prob), na.rm = TRUE, names = FALSE)
      H <- iqr_factor * stats::IQR(x, na.rm = TRUE)
      lo <- qnt[1L] - H
      hi <- qnt[2L] + H
      # NA 保留；越界记 outlier
      bad <- is.finite(x) & (x <= lo | x >= hi)
      n_bad <- sum(bad, na.rm = TRUE)
      if (n_bad > 0L) {
        per_col[[col]] <- as.integer(n_bad)
        cli::cli_alert_info("  [{col}] 标记 {n_bad} 行越界 (Q{low_prob*100}-Q{high_prob*100} ± {iqr_factor}×IQR, one-pass)")
      }
      keep <- keep & !bad
    }
    df <- df[keep, , drop = FALSE]
    ctx$results$remove_outliers_mode <- mode
    ctx$results$remove_outliers_per_col <- per_col
  } else {
    for (col in cols) {
      n_before_col <- nrow(df)
      df           <- remove_outliers_col(df, col, low_prob, high_prob, iqr_factor)
      n_removed    <- n_before_col - nrow(df)
      if (n_removed > 0L) {
        cli::cli_alert_info("  [{col}] \u79fb\u9664 {n_removed} \u884c\u5f02\u5e38\u503c")
      }
    }
    ctx$results$remove_outliers_mode <- "sequential"
  }

  n_total_removed <- n_before - nrow(df)
  ctx$data[[data_slot]] <- df
  ctx$results$remove_outliers_n_before <- as.integer(n_before)
  ctx$results$remove_outliers_n_after <- as.integer(nrow(df))
  ctx$results$remove_outliers_n_removed <- as.integer(n_total_removed)

  cli::cli_alert_success(
    "remove_outliers ({mode}): \u5904\u7406 {length(cols)} \u5217\uff0c\u5171\u79fb\u9664 {n_total_removed} \u884c \u2192 \u5269\u4f59 {nrow(df)} \u884c"
  )

  # IQR 后终裁：混合物/Fig1 只留 Model2 显著危险向（与 Fig1 同分析集）
  gate_bl <- cfg$environment_voc_clinical_gate %||% list()
  if (isTRUE(ol_cfg$require_model2_sig %||% gate_bl$voc_require_model2_sig %||% FALSE)) {
    if (!exists("environment_voc_filter_model2_sig", mode = "function")) {
      helper <- file.path(cfg$project$root %||% getwd(), "R", "environment_voc_recovery_utils.R")
      if (file.exists(helper)) source(helper, local = FALSE)
    }
    if (exists("environment_voc_filter_model2_sig", mode = "function")) {
      pool <- unique(as.character(
        ctx$results$select_vocs_clinical_gate %||%
          ctx$results$select_vocs %||%
          cols
      ))
      pool <- intersect(pool[nzchar(pool)], names(df))
      # 设计须跟 IQR 后表对齐
      ctx$results$nhanes_design <- NULL
      m2f <- environment_voc_filter_model2_sig(ctx, pool, gate_bl, stage = "post_iqr")
      ctx$results$voc_model2_sig_post_iqr <- m2f$table
      kept <- m2f$keep
      min_keep <- as.integer(
        ol_cfg$model2_sig_min_keep %||%
          gate_bl$min_pass_vocs %||%
          3L
      )[1L]
      # IQR 后显著数不够跑混合物：回滚 IQR，沿用门禁通过集（仍均为 Model2 显著）
      if (length(kept) < min_keep && length(select_pre_iqr) >= min_keep) {
        cli::cli_alert_warning(
          "remove_outliers: IQR 后 Model2 显著仅 {length(kept)} < {min_keep}，回滚 IQR 行剔除，保留门禁 {length(select_pre_iqr)} 个显著 VOC 供 BKMR/Fig1"
        )
        df <- df_pre_iqr
        ctx$data[[data_slot]] <- df
        ctx$results$nhanes_design <- NULL
        ctx$results$remove_outliers_n_after <- as.integer(nrow(df))
        ctx$results$remove_outliers_n_removed <- 0L
        ctx$results$remove_outliers_iqr_rolled_back <- TRUE
        kept <- intersect(select_pre_iqr, names(df))
        # 再确认回滚后仍显著
        m2b <- environment_voc_filter_model2_sig(ctx, kept, gate_bl, stage = "post_iqr_rollback")
        ctx$results$voc_model2_sig_post_iqr_rollback <- m2b$table
        if (length(m2b$keep) >= min_keep) kept <- m2b$keep
      }
      if (length(kept)) {
        ctx$results$select_vocs_clinical_gate <- kept
        ctx$results$select_vocs <- kept
        ctx$results$select_vocs_glm <- kept
        ctx$results$select_vocs_final <- kept
        cli::cli_alert_success(
          "remove_outliers: Model2 显著终裁后入模 {length(kept)} 个: {paste(kept, collapse = ', ')}"
        )
      } else {
        cli::cli_alert_warning(
          "remove_outliers: Model2 显著终裁后无 VOC 保留（原池 {length(pool)}）。"
        )
        ctx$results$select_vocs_clinical_gate <- character(0)
        ctx$results$select_vocs <- character(0)
      }
    }
  }

  ctx
}

register_block(
  "remove_outliers",
  block_remove_outliers,
  "\u57fa\u4e8e Q10/Q90 + 1.5\u00d7IQR \u79fb\u9664\u5f02\u5e38\u503c\u884c\uff08\u4fdd\u7559\u5176\u4ed6\u5217\u539f\u6709 NA\uff09"
)
