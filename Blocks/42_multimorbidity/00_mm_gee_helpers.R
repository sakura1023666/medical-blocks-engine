###############################################################################
#  multimorbidity GEE helpers — 对齐手写 GEE.R 口径
#  - 基线协变量 (_bl)
#  - wave 作因子
#  - 完整病例按最全模型锁定
#  - 二分类结局字符 → 0/1；binomial 导出 OR
###############################################################################

.mm_gee_to_outcome01 <- function(x) {
  if (is.logical(x)) return(as.numeric(x))
  if (is.factor(x)) x <- as.character(x)
  if (is.character(x) || is.factor(x)) {
    xl <- tolower(trimws(as.character(x)))
    out <- ifelse(
      grepl("non-sarcopenia|normal|^no$|^0$|^2$|false|否|无", xl), 0,
      ifelse(grepl("sarcopenia|^yes$|^1$|true|是|有", xl), 1, NA_real_)
    )
    num <- suppressWarnings(as.numeric(xl))
    out <- ifelse(is.na(out) & !is.na(num), ifelse(num == 1, 1, ifelse(num %in% c(0, 2), 0, NA_real_)), out)
    return(as.numeric(out))
  }
  x <- suppressWarnings(as.numeric(x))
  ifelse(x %in% 1, 1, ifelse(x %in% c(0, 2), 0, NA_real_))
}

.mm_gee_smart_type <- function(x) {
  if (is.numeric(x) || is.integer(x)) return(as.numeric(x))
  if (is.logical(x)) return(factor(x, levels = c(FALSE, TRUE)))
  x_chr <- trimws(as.character(x))
  x_chr[x_chr == ""] <- NA_character_
  x01 <- .mm_gee_to_outcome01(x_chr)
  if (length(x01) > 0 && mean(is.na(x_chr) | !is.na(x01), na.rm = TRUE) > 0.95) {
    return(factor(x01, levels = c(0, 1)))
  }
  x_num <- suppressWarnings(as.numeric(x_chr))
  if (length(x_num) > 0 && mean(is.na(x_chr) | !is.na(x_num), na.rm = TRUE) > 0.95) {
    return(x_num)
  }
  factor(x_chr)
}

#' Prepare analysis frame like hand GEE.R
.mm_gee_prepare_analysis_data <- function(data, mm, bl, out_col, time_col, id_col,
                                          cov_names = character(0)) {
  wave_col <- as.character(mm$wave_col %||% time_col)[1L]
  base_w <- mm$baseline_wave
  if (!id_col %in% names(data)) stop("GEE: 缺 id 列 ", id_col, call. = FALSE)
  if (!out_col %in% names(data)) stop("GEE: 缺结局列 ", out_col, call. = FALSE)
  if (!time_col %in% names(data)) {
    if (wave_col %in% names(data)) data[[time_col]] <- data[[wave_col]]
    else stop("GEE: 缺时间列 ", time_col, call. = FALSE)
  }

  .plain_atomic <- function(x) {
    if (inherits(x, c("haven_labelled", "haven_labelled_spss"))) {
      if (requireNamespace("haven", quietly = TRUE)) x <- haven::zap_labels(x)
      else {
        attr(x, "labels") <- NULL
        class(x) <- setdiff(class(x), c("haven_labelled", "haven_labelled_spss"))
      }
    }
    x
  }
  data[[id_col]] <- as.character(.plain_atomic(data[[id_col]]))
  data[[time_col]] <- as.integer(suppressWarnings(as.numeric(.plain_atomic(data[[time_col]]))))
  if (wave_col %in% names(data)) {
    data[[wave_col]] <- as.integer(suppressWarnings(as.numeric(.plain_atomic(data[[wave_col]]))))
  }

  # 二分类结局规范化；连续结局保持数值
  fam <- as.character(bl$family %||% "gaussian")[1L]
  if (identical(fam, "binomial")) {
    data[[out_col]] <- .mm_gee_to_outcome01(data[[out_col]])
  } else {
    data[[out_col]] <- suppressWarnings(as.numeric(data[[out_col]]))
  }

  # 基线结局
  bl_out_name <- paste0(out_col, "_bl")
  if (!is.null(base_w) && wave_col %in% names(data)) {
    bl_out <- data[data[[wave_col]] == as.integer(base_w)[1L], c(id_col, out_col), drop = FALSE]
    bl_out <- bl_out[!duplicated(bl_out[[id_col]]), , drop = FALSE]
    names(bl_out) <- c(id_col, bl_out_name)
    if (bl_out_name %in% names(data)) data[[bl_out_name]] <- NULL
    data <- merge(data, bl_out, by = id_col, all.x = TRUE, sort = FALSE)
  }

  req_bl <- bl$require_baseline_outcome
  if (is.null(req_bl)) req_bl <- identical(fam, "binomial")
  if (isTRUE(req_bl) && bl_out_name %in% names(data)) {
    data <- data[!is.na(data[[bl_out_name]]), , drop = FALSE]
  }

  # 波次保留：
  # - 未设 followup/outcome 波时：沿用 mm$waves（基线 GEE 等与历史一致，可含 baseline）
  # - 轨迹 GEE 显式传入 followup_waves 时：先保留 baseline+followup 以便取 *_bl，再缩到 followup
  waves_all <- mm$waves
  follow_w <- bl$followup_waves %||% mm$followup_waves %||% bl$outcome_waves %||% mm$outcome_waves
  if (!is.null(follow_w) && length(follow_w)) follow_w <- as.integer(follow_w) else follow_w <- NULL
  keep_w <- if (!is.null(follow_w) && length(follow_w)) {
    unique(c(if (!is.null(base_w)) as.integer(base_w)[1L] else integer(0), follow_w))
  } else if (!is.null(waves_all) && length(waves_all)) {
    as.integer(waves_all)
  } else {
    integer(0)
  }
  keep_w <- keep_w[is.finite(keep_w)]
  if (length(keep_w) && time_col %in% names(data)) {
    data <- data[data[[time_col]] %in% keep_w, , drop = FALSE]
  }

  # 基线协变量 → *_bl（须在过滤到 followup 之前完成）
  cov_use <- unique(as.character(cov_names))
  cov_use <- cov_use[nzchar(cov_use)]
  from_bl <- bl$covariates_from_baseline
  if (is.null(from_bl)) from_bl <- TRUE
  if (isTRUE(from_bl) && length(cov_use) && !is.null(base_w) && wave_col %in% names(data)) {
    have <- cov_use[cov_use %in% names(data)]
    # Age_group 可临时衍生再取基线
    if ("Age_group" %in% cov_use && !"Age_group" %in% names(data) && "Age" %in% names(data)) {
      data$Age_group <- ifelse(suppressWarnings(as.numeric(data$Age)) >= 65, "Age>=65", "Age<65")
      have <- unique(c(have, "Age_group"))
    }
    if (length(have)) {
      bl_cov <- data[data[[wave_col]] == as.integer(base_w)[1L], c(id_col, have), drop = FALSE]
      bl_cov <- bl_cov[!duplicated(bl_cov[[id_col]]), , drop = FALSE]
      for (nm in have) {
        names(bl_cov)[names(bl_cov) == nm] <- paste0(nm, "_bl")
      }
      drop_now <- intersect(have, names(data))
      if (length(drop_now)) data <- data[, setdiff(names(data), drop_now), drop = FALSE]
      # 去掉已存在的 _bl 避免重复
      exist_bl <- intersect(paste0(have, "_bl"), names(data))
      if (length(exist_bl)) data <- data[, setdiff(names(data), exist_bl), drop = FALSE]
      data <- merge(data, bl_cov, by = id_col, all.x = TRUE, sort = FALSE)
      cov_use <- paste0(have, "_bl")
    }
  } else if ("Age_group" %in% cov_use && !"Age_group" %in% names(data) && "Age" %in% names(data)) {
    data$Age_group <- ifelse(suppressWarnings(as.numeric(data$Age)) >= 65, "Age>=65", "Age<65")
  }

  # 仅当显式设置 followup/outcome 波时，分析行排除 baseline（轨迹 GEE）
  analysis_waves <- if (!is.null(follow_w) && length(follow_w)) follow_w else keep_w
  if (!is.null(follow_w) && length(follow_w) && time_col %in% names(data)) {
    data <- data[data[[time_col]] %in% as.integer(follow_w), , drop = FALSE]
  }

  # 时间因子（默认 TRUE，对齐 GEE.R）
  time_as_factor <- bl$time_as_factor
  if (is.null(time_as_factor)) time_as_factor <- TRUE
  if (isTRUE(time_as_factor)) {
    wv <- if (length(analysis_waves)) as.integer(analysis_waves) else sort(unique(stats::na.omit(data[[time_col]])))
    tf <- paste0(time_col, "_f")
    data[[tf]] <- factor(data[[time_col]], levels = wv, labels = paste0("Wave ", wv))
    time_col <- tf
  }

  list(
    data = data, time_col = time_col, cov_names = cov_use, id_col = id_col,
    out_bl = bl_out_name, analysis_waves = as.integer(analysis_waves)
  )
}

.mm_gee_map_cov_names <- function(covs, from_baseline = TRUE) {
  covs <- as.character(covs)
  covs <- covs[nzchar(covs)]
  if (!length(covs)) return(character(0))
  if (!isTRUE(from_baseline)) return(covs)
  ifelse(grepl("_bl$", covs), covs, paste0(covs, "_bl"))
}

.mm_gee_fit_models <- function(data, outcome, exposure, time_col, id_col, cov_lists,
                               family, lock_on = "Model3", export_or = NULL,
                               ref_level = NULL) {
  fam <- if (identical(family, "binomial")) stats::binomial(link = "logit") else stats::gaussian()
  if (is.null(export_or)) export_or <- identical(family, "binomial")

  if (!is.null(lock_on) && nzchar(as.character(lock_on)[1L]) &&
      as.character(lock_on)[1L] %in% names(cov_lists)) {
    lock_covs <- unique(c(exposure, time_col, cov_lists[[as.character(lock_on)[1L]]]))
    lock_covs <- lock_covs[lock_covs %in% names(data)]
    lock_cols <- unique(c(outcome, id_col, lock_covs))
    # 另要求暴露非 NA
    ok <- stats::complete.cases(data[, lock_cols, drop = FALSE])
    if (exposure %in% names(data)) ok <- ok & !is.na(data[[exposure]])
    data <- data[ok, , drop = FALSE]
  }

  rows <- list()
  for (nm in names(cov_lists)) {
    covs <- unique(c(exposure, time_col, cov_lists[[nm]]))
    covs <- covs[covs %in% names(data)]
    use_cols <- unique(c(outcome, id_col, covs))
    dsub <- data[, use_cols, drop = FALSE]
    for (cc in setdiff(covs, c(exposure, time_col))) {
      dsub[[cc]] <- .mm_gee_smart_type(dsub[[cc]])
      if (is.factor(dsub[[cc]])) {
        lev <- unique(stats::na.omit(dsub[[cc]]))
        if (length(lev) < 2L) {
          dsub[[cc]] <- NULL
          covs <- setdiff(covs, cc)
        }
      }
    }
    # 保留既有水平顺序；切勿 factor(as.character()) 以免参考组被字母序打乱
    if (is.factor(dsub[[exposure]])) {
      dsub[[exposure]] <- droplevels(dsub[[exposure]])
    } else {
      dsub[[exposure]] <- factor(as.character(dsub[[exposure]]))
    }
    if (!is.null(ref_level) && nzchar(as.character(ref_level)[1L]) &&
        as.character(ref_level)[1L] %in% levels(dsub[[exposure]])) {
      dsub[[exposure]] <- stats::relevel(dsub[[exposure]], ref = as.character(ref_level)[1L])
    }
    if (time_col %in% names(dsub) && is.factor(dsub[[time_col]])) {
      dsub[[time_col]] <- droplevels(dsub[[time_col]])
    }
    ok <- stats::complete.cases(dsub)
    dsub <- dsub[ok, , drop = FALSE]
    if (nrow(dsub) < 30L) {
      cli::cli_alert_warning("GEE {nm}: 完整病例过少 n={nrow(dsub)}")
      next
    }
    dsub <- dsub[order(dsub[[id_col]], dsub[[time_col]]), , drop = FALSE]
    dsub$.gee_id <- as.integer(factor(as.character(dsub[[id_col]])))
    form <- stats::as.formula(paste(outcome, "~", paste(covs, collapse = " + ")))
    fit <- tryCatch(
      geepack::geeglm(
        form, data = dsub, id = dsub$.gee_id,
        family = fam, corstr = "exchangeable"
      ),
      error = function(e) {
        cli::cli_alert_warning("GEE {nm} 失败: {conditionMessage(e)}")
        NULL
      }
    )
    if (is.null(fit)) next
    sm <- summary(fit)$coefficients
    se <- sm[, "Std.err"]
    tab <- data.frame(
      model = nm,
      term = rownames(sm),
      beta = sm[, "Estimate"],
      se = se,
      lo95 = sm[, "Estimate"] - 1.96 * se,
      hi95 = sm[, "Estimate"] + 1.96 * se,
      p = sm[, "Pr(>|W|)"],
      n = nrow(dsub),
      n_id = length(unique(dsub[[id_col]])),
      stringsAsFactors = FALSE
    )
    if (isTRUE(export_or)) {
      tab$OR <- exp(tab$beta)
      tab$OR_lo <- exp(tab$lo95)
      tab$OR_hi <- exp(tab$hi95)
    }
    rows[[nm]] <- tab
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

.mm_gee_source_helpers <- function() {
  # no-op marker so callers can check exists
  TRUE
}
