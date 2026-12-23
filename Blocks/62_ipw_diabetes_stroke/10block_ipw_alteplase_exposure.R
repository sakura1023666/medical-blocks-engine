###############################################################################
#  ipw_alteplase_exposure — 阿替普酶暴露（处方∪输液）+ 派生 28 天生存结局
#
#  register_block: "ipw_alteplase_exposure"
#  典型位置: imputation → ipw_alteplase_exposure → analysis_exclusion → …
#  （替换卒中链中的 ipw_diabetes_exposure）
#
#  require_data = ctx$data$imputed %||% ctx$data$cleaned
#  ipw_alteplase = list(
#    exposure_var = "Alteplase",
#    # prefer_precomputed:
#    #   TRUE / "rx"     → 只用宽表 Alteplase（常=仅处方）
#    #   "union" / FALSE → 主暴露 = 处方∪输液（优先 Alteplase_union，否则 rx|iv）
#    prefer_precomputed = "union",
#    rx_flag_var = "Alteplase_rx",
#    iv_flag_var = "Alteplase_iv",
#    drop_incomplete_survival = TRUE,  # 进 UV/IPTW 前剔除 time/event NA
#    followup_days = 28L,
#    time_source = "hosp_survival_day",
#    event_source = "death_within_hosp_28days",
#    time_var = "surv_time_28d",
#    event_var = "surv_event_28d",
#    pause_enable = TRUE
#  )
#
#  读: imputed/cleaned；写: Alteplase + surv_*；挂 survival / iptw_balance 暴露字段
#  MAIN 默认 = prescription OR infusion；仅处方敏感性另开 prefer_precomputed=TRUE
###############################################################################

.ipw_alt_as01_flag <- function(x) {
  if (is.null(x)) return(rep(NA_integer_, 0L))
  if (is.logical(x)) return(as.integer(x))
  if (is.numeric(x) || is.integer(x)) {
    # eICU 等库 surv_event 可能是 0.999999… 而非恰 1（浮点噪声）
    xn <- suppressWarnings(as.numeric(x))
    out <- rep(NA_integer_, length(xn))
    ok <- is.finite(xn)
    out[ok] <- as.integer(xn[ok] >= 0.5)
    return(out)
  }
  xc <- trimws(as.character(x))
  pos <- c("1", "Yes", "yes", "Y", "TRUE", "True", "true")
  as.integer(xc %in% pos)
}

.ipw_alt_derive_28d <- function(data, bl, cfg) {
  tsrc <- as.character(bl$time_source %||% "hosp_survival_day")[1L]
  esrc <- as.character(bl$event_source %||% "death_within_hosp_28days")[1L]
  tvar <- as.character(bl$time_var %||% "surv_time_28d")[1L]
  yvar <- as.character(bl$event_var %||% "surv_event_28d")[1L]
  days <- as.integer(bl$followup_days %||% 28L)[1L]
  if (!is.finite(days) || days <= 0L) days <- 28L

  # 换随访窗（如 28→21）必须按日重算：time=min(源时间,days)；
  # event=死亡且源时间≤days（禁把 22–28 天死亡算进 21 天终点）
  force <- isTRUE(bl$force_rederive_survival)
  need_time <- force || !(tvar %in% names(data)) || all(is.na(data[[tvar]]))
  need_event <- force || !(yvar %in% names(data)) || all(is.na(data[[yvar]]))

  if (need_time || need_event) {
    # 时间源回退：hosp_survival_day 在 MIMIC 可大量 NA，而 surv_time_28d 已齐
    .pick_time_src <- function(data, preferred) {
      cands <- unique(c(
        as.character(preferred)[1L],
        "surv_time_28d", "hosp_survival_day", "hosp_day"
      ))
      cands <- cands[nzchar(cands)]
      best <- NA_character_
      best_na <- Inf
      for (cand in cands) {
        if (!cand %in% names(data)) next
        tt0 <- suppressWarnings(as.numeric(data[[cand]]))
        na_rate <- mean(is.na(tt0))
        if (is.finite(na_rate) && na_rate < best_na) {
          best <- cand
          best_na <- na_rate
        }
        if (is.finite(na_rate) && na_rate <= 0.05) return(cand)
      }
      if (!is.na(best)) return(best)
      preferred
    }
    tsrc_use <- .pick_time_src(data, tsrc)
    if (!identical(tsrc_use, tsrc)) {
      cli::cli_alert_warning(
        "ipw_alteplase_exposure: time_source {tsrc} sparse/missing → using {tsrc_use}"
      )
      tsrc <- tsrc_use
    }
    if (!tsrc %in% names(data)) {
      stop(
        "PAUSE_FOR_USER_DECISION: ipw_alteplase_exposure missing survival time source ",
        tsrc, " for ", tvar, "/", yvar,
        call. = FALSE
      )
    }
    tt <- suppressWarnings(as.numeric(data[[tsrc]]))
    if (need_time) {
      data[[tvar]] <- ifelse(is.na(tt), NA_real_, pmin(tt, as.numeric(days)))
    }
    if (need_event) {
      # 若时间源已是 28d 截尾列，优先用同源 surv_event_28d 再按 ≤days 截断；
      # 否则 is_hosp_dead / event_source + tt≤days
      dead <- NULL
      if (identical(tsrc, "surv_time_28d") && "surv_event_28d" %in% names(data)) {
        dead <- .ipw_alt_as01_flag(data[["surv_event_28d"]])
      } else if ("is_hosp_dead" %in% names(data)) {
        dead <- .ipw_alt_as01_flag(data[["is_hosp_dead"]])
      } else if (esrc %in% names(data)) {
        if (exists("pipeline_outcome_as_01", mode = "function")) {
          dead <- as.integer(pipeline_outcome_as_01(data[[esrc]], cfg = cfg))
        } else {
          dead <- .ipw_alt_as01_flag(data[[esrc]])
        }
      } else {
        stop(
          "PAUSE_FOR_USER_DECISION: ipw_alteplase_exposure missing death flag ",
          esrc, " / is_hosp_dead / surv_event_28d",
          call. = FALSE
        )
      }
      data[[yvar]] <- as.integer(
        !is.na(dead) & dead == 1L & !is.na(tt) & tt <= as.numeric(days)
      )
      # 时间缺失则事件也缺失（与 incomplete drop 一致）
      data[[yvar]][is.na(tt)] <- NA_integer_
      cli::cli_alert_info(
        "ipw_alteplase_exposure: derived {yvar}/{tvar} at {days}-day from {tsrc} (events={sum(data[[yvar]] == 1L, na.rm = TRUE)}; incomplete_time={sum(is.na(tt))})"
      )
    }
  } else {
    # 已有 precomputed：规范为 numeric / 0-1 integer（不改随访窗）
    data[[tvar]] <- suppressWarnings(as.numeric(data[[tvar]]))
    if (exists("pipeline_outcome_as_01", mode = "function")) {
      data[[yvar]] <- as.integer(pipeline_outcome_as_01(data[[yvar]], cfg = cfg))
    } else {
      data[[yvar]] <- .ipw_alt_as01_flag(data[[yvar]])
    }
  }

  list(data = data, time_var = tvar, event_var = yvar, followup_days = days)
}

.ipw_alt_prefer_mode <- function(bl) {
  raw <- bl$prefer_precomputed %||% "union"
  if (is.logical(raw)) {
    return(if (isTRUE(raw)) "rx" else "union")
  }
  s <- tolower(trimws(as.character(raw)[1L]))
  if (!nzchar(s) || s %in% c("false", "0", "no", "union", "rx_or_iv", "or")) {
    return("union")
  }
  if (s %in% c("true", "1", "yes", "rx", "rx_only", "precomputed")) {
    return("rx")
  }
  stop(
    "PAUSE_FOR_USER_DECISION: ipw_alteplase$prefer_precomputed must be TRUE/'rx' or FALSE/'union'; got: ",
    as.character(raw)[1L],
    call. = FALSE
  )
}

block_ipw_alteplase_exposure <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$ipw_alteplase %||% list()
  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data) || !is.data.frame(data)) {
    stop("PAUSE_FOR_USER_DECISION: ipw_alteplase_exposure needs imputed/cleaned data", call. = FALSE)
  }

  evar <- as.character(bl$exposure_var %||% "Alteplase")[1L]
  mode <- .ipw_alt_prefer_mode(bl)
  exposure_source <- mode

  if (identical(mode, "rx") && evar %in% names(data)) {
    raw <- data[[evar]]
    raw_num <- suppressWarnings(as.numeric(raw))
    allowed_chr <- c("0", "1", "Yes", "No", "yes", "no", "Y", "N", "TRUE", "FALSE", "True", "False")
    illegal <- which(
      !is.na(raw) &
        !(raw_num %in% c(0, 1)) &
        !(trimws(as.character(raw)) %in% allowed_chr)
    )
    if (length(illegal) > 0L) {
      stop(
        "PAUSE_FOR_USER_DECISION: Alteplase must be in {0,1} (prefer_precomputed=rx); ",
        "n_illegal=", length(illegal),
        call. = FALSE
      )
    }
    flag <- .ipw_alt_as01_flag(raw)
    data[[evar]] <- flag
    cli::cli_alert_info(
      "ipw_alteplase_exposure: prefer_precomputed=rx — validated {evar} (n1={sum(flag == 1L, na.rm = TRUE)})"
    )
  } else {
    # MAIN = prescription OR infusion
    union_col <- as.character(bl$union_flag_var %||% "Alteplase_union")[1L]
    if (nzchar(union_col) && union_col %in% names(data)) {
      data[[evar]] <- .ipw_alt_as01_flag(data[[union_col]])
      exposure_source <- paste0("union_col:", union_col)
      cli::cli_alert_info(
        "ipw_alteplase_exposure: {evar} <- {union_col} (n1={sum(data[[evar]] == 1L, na.rm = TRUE)})"
      )
    } else {
      rxv <- as.character(bl$rx_flag_var %||% "Alteplase_rx")[1L]
      ivv <- as.character(bl$iv_flag_var %||% "Alteplase_iv")[1L]
      if (!nzchar(rxv) || !rxv %in% names(data)) {
        stop(
          "PAUSE_FOR_USER_DECISION: Alteplase_union missing and rx_flag_var unavailable: ",
          rxv, call. = FALSE
        )
      }
      rx <- .ipw_alt_as01_flag(data[[rxv]])
      iv <- if (nzchar(ivv) && ivv %in% names(data)) {
        .ipw_alt_as01_flag(data[[ivv]])
      } else {
        rep(0L, nrow(data))
      }
      data[[evar]] <- as.integer((!is.na(rx) & rx == 1L) | (!is.na(iv) & iv == 1L))
      exposure_source <- paste0("rx|iv:", rxv, "|", ivv)
      cli::cli_alert_info(
        "ipw_alteplase_exposure: built {evar} = rx({rxv}) OR iv({ivv}) (n1={sum(data[[evar]] == 1L, na.rm = TRUE)})"
      )
    }
  }

  der <- .ipw_alt_derive_28d(data, bl, cfg)
  data <- der$data
  tvar <- der$time_var
  yvar <- der$event_var

  n_before_drop <- nrow(data)
  n_missing_time <- if (tvar %in% names(data)) sum(is.na(data[[tvar]])) else 0L
  n_missing_event <- if (yvar %in% names(data)) sum(is.na(data[[yvar]])) else 0L
  n_dropped_incomplete <- 0L
  drop_incomplete <- !isFALSE(bl$drop_incomplete_survival %||% TRUE)
  if (isTRUE(drop_incomplete)) {
    keep <- rep(TRUE, nrow(data))
    if (tvar %in% names(data)) keep <- keep & !is.na(data[[tvar]])
    if (yvar %in% names(data)) keep <- keep & !is.na(data[[yvar]])
    if (evar %in% names(data)) keep <- keep & !is.na(data[[evar]])
    n_dropped_incomplete <- as.integer(sum(!keep))
    if (n_dropped_incomplete > 0L) {
      data <- data[keep, , drop = FALSE]
      cli::cli_alert_info(
        "ipw_alteplase_exposure: dropped incomplete survival (n={n_dropped_incomplete}); analytic n={nrow(data)}"
      )
      # 同步其它数据层，避免下游按 cleaned 行数回写炸管线
      idc <- as.character(cfg$data$id_column %||% "ID")[1L]
      keep_ids <- if (nzchar(idc) && idc %in% names(data)) as.character(data[[idc]]) else NULL
      .subset_layer <- function(df) {
        if (is.null(df) || !is.data.frame(df)) return(df)
        if (!is.null(keep_ids) && idc %in% names(df)) {
          return(df[as.character(df[[idc]]) %in% keep_ids, , drop = FALSE])
        }
        if (length(keep) == nrow(df)) return(df[keep, , drop = FALSE])
        df
      }
      if (!is.null(ctx$data$cleaned)) ctx$data$cleaned <- .subset_layer(ctx$data$cleaned)
      if (!is.null(ctx$data$mapped)) ctx$data$mapped <- .subset_layer(ctx$data$mapped)
      if (!is.null(ctx$data$raw)) ctx$data$raw <- .subset_layer(ctx$data$raw)
      if (!is.null(ctx$results$mice_row_ids) && !is.null(keep_ids)) {
        ctx$results$mice_row_ids <- as.character(ctx$results$mice_row_ids)
        ctx$results$mice_row_ids <- ctx$results$mice_row_ids[ctx$results$mice_row_ids %in% keep_ids]
      }
    }
  }

  if (!is.null(ctx$data$imputed)) ctx$data$imputed <- data else ctx$data$cleaned <- data
  ctx$config$survival$time_var  <- tvar
  ctx$config$survival$event_var <- yvar
  # 注意：不要把 survival$index_var 改成暴露列（同 diabetes 块）
  ctx$config$data$outcome_column <- yvar
  ctx$config$iptw_balance$exposure_var <- evar
  ctx$config$iptw_balance$index_var <- evar

  ae <- ctx$config$analysis_exclusion %||% list()
  if (!nzchar(as.character(ae$index_var %||% "")[1L])) {
    unit_guess <- as.character(
      (ctx$config$study_batch %||% list())$active_unit %||%
        (ctx$config$incidence %||% list())$index_var %||% ""
    )[1L]
    if (nzchar(unit_guess)) {
      ctx$config$analysis_exclusion$index_var <- unit_guess
    }
  }

  snap <- list(
    n = nrow(data),
    n_before_survival_drop = n_before_drop,
    n_dropped_incomplete_survival = n_dropped_incomplete,
    n_missing_time = as.integer(n_missing_time),
    n_missing_event = as.integer(n_missing_event),
    n_exposed = sum(data[[evar]] == 1L, na.rm = TRUE),
    n_event = sum(data[[yvar]] == 1L, na.rm = TRUE),
    prefer_mode = mode,
    prefer_precomputed = identical(mode, "rx"),
    exposure_source = exposure_source,
    exposure_var = evar,
    time_var = tvar,
    event_var = yvar
  )
  ctx$results$ipw_alteplase_exposure <- snap
  # flowchart / 旧块仍读 ipw_diabetes_exposure：同步快照以免 Fig1 丢剔除数
  ctx$results$ipw_diabetes_exposure <- c(
    snap,
    list(n_diabetes = snap$n_exposed)
  )
  ctx
}

register_block("ipw_alteplase_exposure", block_ipw_alteplase_exposure,
               "Validate/build Alteplase (rx OR infusion) and 28d survival outcome")
