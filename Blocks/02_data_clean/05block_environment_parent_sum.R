###############################################################################
#  environment_parent_sum — 按化学族/功能族对入模暴露做加和衍生列
#                           （Feiler 类 post-hoc / exploratory 父系暴露）。
#
#  register_block: "environment_parent_sum"
#  典型流水线: hashimoto_env_assemble（或已有 voc + Family 编码）之后、
#              analysis_exclusion / process_environment 之前或之后均可；
#              回归可在 DAG 收口后由本块 run_logistic 触发。
#
#  # ── 配置 config$environment_parent_sum ───────────────────────────────────
#  environment_parent_sum = list(
#    enable            = TRUE,
#    code_from_ctx     = TRUE,          # 用 ctx$results$environment_exposure_code
#    family_col        = "Family",
#    label_col         = "Labels",
#    min_members       = 2L,            # 族内至少几个可用暴露才建加和
#    prefix            = "Sum_",
#    scale             = "raw",         # raw | zscore（逐列 z 后再加）
#    run_logistic      = FALSE,         # TRUE 时对每个 Sum_ 跑调整 logistic→DN
#    table_filename    = "Table_Parent_Sum_OR_Exploratory.xlsx",
#    fig_filename      = "Figure_2_Parent_Sum_Forest_Exploratory.pdf"
#  ),
#
#  # ── 读写 ─────────────────────────────────────────────────────────────────
#  读: ctx$data$raw/cleaned/imputed；voc_columns；exposure_code；Model2Factors
#  写: 数据框加 Sum_* 列；ctx$results$parent_sum_columns；可选 OR 表
###############################################################################

.eps05_sanitize <- function(x) {
  x <- gsub("[^A-Za-z0-9]+", "_", as.character(x))
  x <- gsub("^_|_$", "", x)
  x <- make.names(x)
  x
}

.eps05_get_data <- function(ctx) {
  ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$mapped %||% ctx$data$raw
}

.eps05_put_data <- function(ctx, data) {
  if (!is.null(ctx$data$imputed)) {
    ctx$data$imputed <- data
  } else if (!is.null(ctx$data$cleaned)) {
    ctx$data$cleaned <- data
  } else if (!is.null(ctx$data$mapped)) {
    ctx$data$mapped <- data
  } else {
    ctx$data$raw <- data
  }
  ctx
}

.eps05_fit_one_sum <- function(data, sum_col, outcome_col, covariates, weight_col = NULL) {
  vars <- unique(c(outcome_col, sum_col, covariates))
  dd <- data[, intersect(vars, names(data)), drop = FALSE]
  dd <- dd[stats::complete.cases(dd), , drop = FALSE]
  if (nrow(dd) < 30L) {
    return(data.frame(
      Exposure = sum_col, N = nrow(dd), OR = NA_real_, CI_low = NA_real_,
      CI_high = NA_real_, P = NA_real_, Note = "n<30", stringsAsFactors = FALSE
    ))
  }
  iq <- stats::IQR(dd[[sum_col]], na.rm = TRUE)
  if (!is.finite(iq) || iq <= 0) iq <- 1
  dd$.expo_iqr <- dd[[sum_col]] / iq
  rhs <- unique(c(".expo_iqr", intersect(covariates, names(dd))))
  fml <- stats::as.formula(paste(outcome_col, "~", paste(rhs, collapse = " + ")))
  fit <- tryCatch(stats::glm(fml, data = dd, family = binomial()), error = function(e) e)
  if (inherits(fit, "error")) {
    return(data.frame(
      Exposure = sum_col, N = nrow(dd), OR = NA_real_, CI_low = NA_real_,
      CI_high = NA_real_, P = NA_real_, Note = conditionMessage(fit),
      stringsAsFactors = FALSE
    ))
  }
  sm <- summary(fit)$coefficients
  if (!".expo_iqr" %in% rownames(sm)) {
    return(data.frame(
      Exposure = sum_col, N = nrow(dd), OR = NA_real_, CI_low = NA_real_,
      CI_high = NA_real_, P = NA_real_, Note = "coef_missing",
      stringsAsFactors = FALSE
    ))
  }
  est <- sm[".expo_iqr", "Estimate"]
  se  <- sm[".expo_iqr", "Std. Error"]
  p   <- sm[".expo_iqr", "Pr(>|z|)"]
  data.frame(
    Exposure = sum_col,
    N = nrow(dd),
    OR = exp(est),
    CI_low = exp(est - 1.96 * se),
    CI_high = exp(est + 1.96 * se),
    P = p,
    Note = "per_IQR; exploratory; unweighted glm",
    stringsAsFactors = FALSE
  )
}

block_environment_parent_sum <- function(ctx, ...) {
  cfg <- ctx$config
  bl  <- cfg$environment_parent_sum %||% list()
  if (!isTRUE(bl$enable %||% TRUE)) {
    cli::cli_alert_info("environment_parent_sum: enable=FALSE，跳过。")
    return(ctx)
  }

  data <- .eps05_get_data(ctx)
  if (is.null(data) || !nrow(data)) {
    stop("environment_parent_sum: 无可用数据", call. = FALSE)
  }

  code <- NULL
  if (isTRUE(bl$code_from_ctx %||% TRUE)) {
    code <- ctx$results$environment_exposure_code
  }
  if (is.null(code)) {
    stop("environment_parent_sum: 缺少 environment_exposure_code（先跑 assemble）",
         call. = FALSE)
  }
  fam_col <- as.character(bl$family_col %||% "Family")[1L]
  lab_col <- as.character(bl$label_col %||% "Labels")[1L]
  if (!all(c(fam_col, lab_col) %in% names(code))) {
    stop("编码表缺少 Family/Labels", call. = FALSE)
  }

  vocs <- as.character(ctx$results$voc_columns %||%
                         ctx$config$environment$voc_columns %||% character(0))
  vocs <- intersect(vocs, names(data))
  min_m <- as.integer(bl$min_members %||% 2L)[1L]
  prefix <- as.character(bl$prefix %||% "Sum_")[1L]
  scale  <- as.character(bl$scale %||% "raw")[1L]

  families <- unique(as.character(code[[fam_col]]))
  families <- families[nzchar(families) & !is.na(families)]
  created <- character(0)
  meta <- list()

  for (fam in families) {
    labs <- as.character(code[[lab_col]][code[[fam_col]] == fam])
    labs <- intersect(unique(labs), vocs)
    if (length(labs) < min_m) next
    mat <- as.data.frame(lapply(data[labs], function(x) {
      suppressWarnings(as.numeric(as.character(x)))
    }), check.names = FALSE)
    if (identical(scale, "zscore")) {
      mat[] <- lapply(mat, function(x) {
        s <- stats::sd(x, na.rm = TRUE)
        m <- mean(x, na.rm = TRUE)
        if (!is.finite(s) || s <= 0) return(x - m)
        (x - m) / s
      })
    }
    sum_col <- paste0(prefix, .eps05_sanitize(fam))
    # 至少 1 个非缺失成员才加和
    row_ok <- rowSums(is.finite(as.matrix(mat))) >= 1L
    s <- rowSums(as.matrix(mat), na.rm = TRUE)
    s[!row_ok] <- NA_real_
    data[[sum_col]] <- s
    created <- c(created, sum_col)
    meta[[sum_col]] <- list(family = fam, members = labs, n_members = length(labs))
  }

  if (!length(created)) {
    cli::cli_alert_warning("environment_parent_sum: 未生成任何加和列（检查族成员与 VOC 交集）")
  } else {
    cli::cli_alert_success("environment_parent_sum: 生成 {length(created)} 个加和列")
  }

  ctx <- .eps05_put_data(ctx, data)
  ctx$results$parent_sum_columns <- created
  ctx$results$parent_sum_meta <- meta

  # 暴露硬排除：加和列也不得进协变量
  ctx$config$incidence <- ctx$config$incidence %||% list()
  ctx$config$incidence$index_exclude_vars <- unique(c(
    as.character(ctx$config$incidence$index_exclude_vars %||% character(0)),
    created
  ))
  ctx$config$analysis_exclusion <- ctx$config$analysis_exclusion %||% list()
  # protect_vars 不需要；硬排除走 disease/exposure 列表时由下游 index_exclude 处理

  if (isTRUE(bl$run_logistic %||% FALSE) && length(created)) {
    outcome_col <- cfg$data$outcome_column %||% "DN"
    if (!outcome_col %in% names(data) && "Group" %in% names(data)) {
      # binary from Group
      analysis_grp <- cfg$project$analysis_group %||% "Hashimoto"
      data$.y_bin <- as.integer(as.character(data$Group) == analysis_grp)
      outcome_col <- ".y_bin"
    }
    covs <- unique(as.character(
      ctx$results$Model2Factors %||%
        ctx$results$final_features %||%
        c("Age", "Gender")
    ))
    covs <- intersect(covs, names(data))
    rows <- lapply(created, function(sc) {
      .eps05_fit_one_sum(data, sc, outcome_col, covs)
    })
    tab <- do.call(rbind, rows)
    ctx$results$parent_sum_or_table <- tab
    tab_dir <- ctx$output_dir_tables %||% file.path(ctx$output_dir %||% ".", "Tables")
    dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
    fn <- bl$table_filename %||% "Table_Parent_Sum_OR_Exploratory.xlsx"
    out_xlsx <- file.path(tab_dir, fn)
    if (exists("export_sci_table", mode = "function")) {
      tryCatch(
        export_sci_table(
          tab, ctx,
          filename = fn,
          title = "Exploratory parent-sum exposure associations with DN (per IQR)"
        ),
        error = function(e) {
          utils::write.csv(tab, sub("\\.xlsx$", ".csv", out_xlsx), row.names = FALSE)
        }
      )
    } else {
      utils::write.csv(tab, sub("\\.xlsx$", ".csv", out_xlsx), row.names = FALSE)
    }
    cli::cli_alert_success("parent-sum exploratory OR 已写出（Fig.2 角色）")
  }

  ctx
}

register_block(
  "environment_parent_sum",
  block_environment_parent_sum,
  "按 Family 对 VOC 加和衍生 Sum_*（exploratory）；可选调整 logistic→结局"
)
