# Landmarking（地标分析）— marker → 新发 PE
#
# 每个 landmark t：
#   风险集：随访时间 > t，且到 t 尚未发生 PE
#           （Non-PE 且 delivery > t；或 PE/CH+PE 且 onset > t）
#   排除：onset ≤ t；PE 发病周未知；delivery ≤ t（未撑到 t）
#   结局：在风险集内，onset > t 的 PE/CH+PE = 1，Non-PE = 0
#   暴露：仅用波次上界 < t 的测量；组内统一汇总规则
#
# 无精确采血孕周时：波次上界代理 Pre=0, Early=13.86, Mid=27.86, Late=40
# 依赖同目录 pe_temporal_exposure_clean.R（由 runner 先 source）

`%||%` <- function(a, b) if (!is.null(a)) a else b

.pe_wave_upper <- function() {
  c(Pre = 0, Early = 13.86, Mid = 27.86, Late = 40)
}

.pe_landmark_defs <- function(delta = 0) {
  # delta：潜伏期缓冲（周）；要求波次上界 <= t - delta
  list(
    list(
      id = "LM14",
      t = 14,
      label = "早孕期评估 (t=14)",
      waves = c("Pre"),
      delta = delta,
      clinical_note = "仅 Pre；预测 t 之后新发 PE"
    ),
    list(
      id = "LM28",
      t = 28,
      label = "中孕期评估 (t=28)",
      waves = c("Pre", "Early"),
      delta = delta,
      clinical_note = "Pre+Early；预测 t 之后新发 PE"
    )
  )
}

.pe_followup_week <- function(data, delivery_col = "Gestational_Week_Delivery") {
  if (!delivery_col %in% names(data)) {
    return(rep(NA_real_, nrow(data)))
  }
  w <- suppressWarnings(as.numeric(data[[delivery_col]]))
  bad <- !is.finite(w) | w < 0 | w > 45
  w[bad] <- NA_real_
  w
}

#' 构建单个 landmark 的风险集与结局
.pe_landmark_risk_set <- function(data,
                                  t,
                                  disease_col = "Disease",
                                  onset_col = "Gestational_Week_Onset",
                                  delivery_col = "Gestational_Week_Delivery") {
  n <- nrow(data)
  is_pe <- .pe_is_pe_case(data[[disease_col]])
  onset <- .pe_clean_onset_week(data[[onset_col]], is_pe)
  # Non-PE 已是 Inf；PE 未知为 NA
  fu <- .pe_followup_week(data, delivery_col)

  # 到 t 是否仍在观察：随访结束周 > t
  still_observed <- is.finite(fu) & (fu > t)

  # 到 t 是否尚未发病
  # Non-PE: onset=Inf → 未发病
  # PE onset > t：尚未在 t 发病
  # PE onset ≤ t：已发病 → 不进风险集
  # PE onset NA：未知 → 不进风险集
  not_yet_pe <- (!is_pe & is.infinite(onset)) |
    (is_pe & is.finite(onset) & onset > t)

  in_risk_set <- still_observed & not_yet_pe

  # 结局：风险集内新发 PE（onset > t 的病例）
  y_new_pe <- ifelse(
    !in_risk_set,
    NA_integer_,
    as.integer(is_pe & is.finite(onset) & onset > t)
  )

  reason_out <- rep(NA_character_, n)
  reason_out[!is.finite(fu)] <- "delivery_missing_or_invalid"
  reason_out[is.finite(fu) & fu <= t] <- "censored_before_landmark (delivery<=t)"
  reason_out[is_pe & !is.finite(onset)] <- "PE_onset_unknown"
  reason_out[is_pe & is.finite(onset) & onset <= t] <- "PE_onset_le_t (exclude from risk set)"

  data.frame(
    in_risk_set = in_risk_set,
    still_observed_at_t = still_observed,
    not_yet_pe_at_t = not_yet_pe,
    y_new_pe_after_t = y_new_pe,
    onset_clean = onset,
    followup_week = fu,
    is_pe_ever = is_pe,
    exclude_reason = ifelse(in_risk_set, NA_character_, reason_out),
    stringsAsFactors = FALSE
  )
}

.pe_col_for_wave_stem <- function(wave, stem) {
  if (identical(wave, "Pre")) paste0("Pre_", stem) else paste0(wave, "_", stem)
}

.pe_stems_all <- function() {
  c(.pe_marker_stems_anthro(), .pe_marker_stems_blood())
}

#' 统一暴露汇总：last = 靠近 t 的最近一波（波次顺序 Pre < Early < Mid < Late）
#' separate = 窗口内各波次原列保留（风险集外已不适用，仅拷贝）
.pe_landmark_exposures <- function(data,
                                   waves,
                                   agg = c("last", "separate"),
                                   prefix = "LM_") {
  agg <- match.arg(agg)
  wave_order <- c("Pre", "Early", "Mid", "Late")
  waves <- wave_order[wave_order %in% waves]
  stems <- .pe_stems_all()
  out <- list()
  meta <- list()

  if (identical(agg, "separate")) {
    for (stem in stems) {
      for (w in waves) {
        cn <- .pe_col_for_wave_stem(w, stem)
        if (!cn %in% names(data)) next
        out[[cn]] <- suppressWarnings(as.numeric(data[[cn]]))
        meta[[cn]] <- paste0("separate:", w)
      }
    }
  } else {
    # last：从晚到早取第一个非缺失
    waves_rev <- rev(waves)
    for (stem in stems) {
      mat <- lapply(waves_rev, function(w) {
        cn <- .pe_col_for_wave_stem(w, stem)
        if (!cn %in% names(data)) return(rep(NA_real_, nrow(data)))
        suppressWarnings(as.numeric(data[[cn]]))
      })
      mat <- do.call(cbind, mat)
      # 每行取第一个非 NA（已按从晚到早排列）
      val <- apply(mat, 1L, function(r) {
        ok <- which(is.finite(r))
        if (!length(ok)) NA_real_ else r[[ok[[1L]]]]
      })
      src <- apply(mat, 1L, function(r) {
        ok <- which(is.finite(r))
        if (!length(ok)) NA_character_ else waves_rev[[ok[[1L]]]]
      })
      nm <- paste0(prefix, stem)
      out[[nm]] <- val
      out[[paste0(nm, "_source_wave")]] <- src
      meta[[nm]] <- paste0("last_before_t; candidates=", paste(waves, collapse = "+"))
    }
  }
  list(data = as.data.frame(out, stringsAsFactors = FALSE), meta = meta)
}

#' 组装一个 landmark 分析框（仅风险集行）
.pe_build_landmark_frame <- function(data,
                                     landmark,
                                     agg = c("last", "separate"),
                                     keep_ids = NULL) {
  agg <- match.arg(agg)
  t <- landmark$t
  waves <- landmark$waves
  # 缓冲：波次上界须 <= t - delta
  delta <- landmark$delta %||% 0
  up <- .pe_wave_upper()
  waves <- waves[up[waves] <= (t - delta)]

  rs <- .pe_landmark_risk_set(data, t = t)
  expo <- .pe_landmark_exposures(data, waves = waves, agg = agg)

  base_cols <- intersect(
    c(
      "Disease", "Gestational_Week_Onset", "Gestational_Week_Delivery",
      "Age", "GDM", "GDM01", "Is_Twin", "Parity", "Assisted_Reproduction",
      "Preterm_delivery", "Preterm34", "Delivery_Mode"
    ),
    names(data)
  )
  frame_all <- cbind(
    data[base_cols],
    rs,
    expo$data
  )
  frame_all$landmark_id <- landmark$id
  frame_all$landmark_t <- t
  frame_all$landmark_waves <- paste(waves, collapse = "+")
  frame_all$exposure_agg <- agg

  frame_rs <- frame_all[frame_all$in_risk_set, , drop = FALSE]
  rownames(frame_rs) <- NULL

  attrition <- as.data.frame(table(
    reason = ifelse(rs$in_risk_set, "in_risk_set", rs$exclude_reason),
    useNA = "ifany"
  ), stringsAsFactors = FALSE)
  names(attrition) <- c("reason", "n")
  attrition$pct <- round(100 * attrition$n / nrow(data), 1)

  list(
    landmark = landmark,
    waves_used = waves,
    frame_all = frame_all,
    frame_risk_set = frame_rs,
    attrition = attrition,
    n_risk_set = nrow(frame_rs),
    n_event = sum(frame_rs$y_new_pe_after_t == 1L, na.rm = TRUE),
    n_nonevent = sum(frame_rs$y_new_pe_after_t == 0L, na.rm = TRUE),
    exposure_meta = expo$meta
  )
}

.pe_landmark_summary_row <- function(built) {
  fa <- built$frame_all
  .n_reason <- function(pat) {
    sum(grepl(pat, fa$exclude_reason %||% character(nrow(fa)), perl = TRUE), na.rm = TRUE)
  }
  # 阶段0保留、因 onset 0/99（或其它无效）在本 landmark 剔除
  onset_raw <- suppressWarnings(as.numeric(fa$Gestational_Week_Onset))
  pe_unk <- grepl("PE_onset_unknown", fa$exclude_reason %||% character(nrow(fa)))
  n_ex_onset0 <- sum(pe_unk & is.finite(onset_raw) & onset_raw == 0, na.rm = TRUE)
  n_ex_onset99 <- sum(pe_unk & is.finite(onset_raw) & onset_raw == 99, na.rm = TRUE)

  # last 回退到 Pre 的人数（风险集内、按主要暴露）
  rs <- built$frame_risk_set
  src_cols <- grep("_source_wave$", names(rs), value = TRUE)
  n_fallback_pre <- NA_integer_
  if (length(src_cols)) {
    # 用 BMI 源波次代表；若无 BMI 则取第一个
    sc <- if ("LM_BMI_source_wave" %in% src_cols) "LM_BMI_source_wave" else src_cols[[1L]]
    n_fallback_pre <- sum(rs[[sc]] == "Pre", na.rm = TRUE)
  }

  data.frame(
    landmark_id = built$landmark$id,
    t = built$landmark$t,
    label = built$landmark$label,
    waves = paste(built$waves_used, collapse = "+"),
    exposure_agg = built$frame_risk_set$exposure_agg[1] %||% NA_character_,
    n_total = nrow(fa),
    n_risk_set = built$n_risk_set,
    n_event_new_pe = built$n_event,
    n_nonevent = built$n_nonevent,
    event_rate_pct = round(100 * built$n_event / max(built$n_risk_set, 1L), 1),
    n_exclude_onset_le_t = .n_reason("PE_onset_le_t"),
    n_exclude_onset_unknown = .n_reason("PE_onset_unknown"),
    n_exclude_onset0_in_unknown = n_ex_onset0,
    n_exclude_onset99_in_unknown = n_ex_onset99,
    n_exclude_delivery_le_t = .n_reason("censored_before_landmark"),
    n_LM_BMI_source_Pre_fallback = n_fallback_pre,
    stringsAsFactors = FALSE
  )
}
