# 指标 → Disease 时序清洗
# 规则：仅保留「测量波次上界 < 发病孕周」的暴露；对照视为未发病（可用全部波次）
#
# 波次窗口（中国产科常用；无逐次采血孕周时用标签窗口代理）：
#   Pre   : 孕前（始终早于孕期发病）
#   Early : ≤13+6 周 → 上界 13.86（用 14 作为严格“早于”阈值：onset > 13）
#   Mid   : 14–27+6  → 上界 27.86（onset > 27）
#   Late  : ≥28     → 上界按 40 保守（onset > 40）；多数病例 Late 不可用

.pe_wave_windows <- function() {
  list(
    Pre   = list(label = "Pre",   lower = -Inf, upper = 0,  need_onset_gt = 0),
    Early = list(label = "Early", lower = 0,    upper = 13.86, need_onset_gt = 13),
    Mid   = list(label = "Mid",   lower = 14,   upper = 27.86, need_onset_gt = 27),
    Late  = list(label = "Late",  lower = 28,   upper = 40,    need_onset_gt = 40)
  )
}

.pe_clean_onset_week <- function(onset, is_case) {
  w <- suppressWarnings(as.numeric(onset))
  # 无效：非有限、负值、明显录入错误（99 等）
  bad <- !is.finite(w) | w < 0 | w > 45
  w[bad] <- NA_real_
  # 对照（Non-PE）：一律视为未发病，孕期各波次均可作暴露
  w[!is_case] <- Inf
  # 病例 onset<=0：未知发病周
  w[is_case & (is.na(w) | w <= 0)] <- NA_real_
  w
}

.pe_is_pe_case <- function(disease) {
  d <- as.character(disease)
  # 注意：勿用裸 grepl("preeclampsia")，会误匹配 "Non-preeclampsia"
  d %in% c(
    "Preeclampsia",
    "Severe Preeclampsia",
    "Chronic hypertension with preeclampsia"
  ) | (
    grepl("preeclampsia", d, ignore.case = TRUE) &
      !grepl("non[- ]?preeclampsia", d, ignore.case = TRUE)
  )
}

.pe_wave_allowed <- function(onset_clean, wave = c("Pre", "Early", "Mid", "Late")) {
  wave <- match.arg(wave)
  win <- .pe_wave_windows()[[wave]]
  thr <- win$need_onset_gt
  # Pre：孕前测量恒早于孕期发病；未知发病周的病例仍可用 Pre
  if (identical(wave, "Pre")) {
    return(rep(TRUE, length(onset_clean)))
  }
  # 对照 Inf：全部波次可用；病例需 onset > 波次上界；未知发病周：孕期波次不可用
  (is.infinite(onset_clean)) | (is.finite(onset_clean) & onset_clean > thr)
}

.pe_marker_stems_anthro <- function() c("Weight", "BMI")
.pe_marker_stems_blood <- function() {
  c(
    "Total_Cholesterol", "Triglycerides", "HDL_Cholesterol",
    "LDL_Cholesterol", "FFA_Cholesterol",
    "Uric_Acid", "Creatinine", "Urea", "Urine_Protein"
  )
}

.pe_apply_temporal_mask <- function(data,
                                    onset_col = "Gestational_Week_Onset",
                                    disease_col = "Disease",
                                    anthro_times = c("Pre", "Early", "Mid", "Late"),
                                    blood_times = c("Early", "Mid", "Late")) {
  stopifnot(is.data.frame(data))
  if (!onset_col %in% names(data)) {
    stop("缺少发病孕周列: ", onset_col, call. = FALSE)
  }
  if (!disease_col %in% names(data)) {
    stop("缺少 Disease 列: ", disease_col, call. = FALSE)
  }
  out <- data
  is_case <- .pe_is_pe_case(out[[disease_col]])
  onset <- .pe_clean_onset_week(out[[onset_col]], is_case)
  out$Gestational_Week_Onset_clean <- onset
  out$PE_case_for_temporal <- as.integer(is_case)

  allow <- list(
    Pre = .pe_wave_allowed(onset, "Pre"),
    Early = .pe_wave_allowed(onset, "Early"),
    Mid = .pe_wave_allowed(onset, "Mid"),
    Late = .pe_wave_allowed(onset, "Late")
  )
  out$wave_ok_Pre <- allow$Pre
  out$wave_ok_Early <- allow$Early
  out$wave_ok_Mid <- allow$Mid
  out$wave_ok_Late <- allow$Late

  # 掩码：不允许的波次 → NA
  for (stem in .pe_marker_stems_anthro()) {
    for (tm in anthro_times) {
      cn <- paste0(tm, "_", stem)
      # Pre_BMI / Pre_Weight 命名
      if (identical(tm, "Pre")) cn <- paste0("Pre_", stem)
      if (!cn %in% names(out)) next
      ok <- allow[[tm]]
      out[[cn]][!ok] <- NA
    }
  }
  for (stem in .pe_marker_stems_blood()) {
    for (tm in blood_times) {
      cn <- paste0(tm, "_", stem)
      if (!cn %in% names(out)) next
      ok <- allow[[tm]]
      out[[cn]][!ok] <- NA
    }
  }
  out
}

.pe_temporal_availability_table <- function(data_masked,
                                           anthro_times = c("Pre", "Early", "Mid", "Late"),
                                           blood_times = c("Early", "Mid", "Late")) {
  is_case <- as.logical(data_masked$PE_case_for_temporal == 1)
  onset <- data_masked$Gestational_Week_Onset_clean
  rows <- list()
  .add <- function(marker, wave, x) {
    rows[[length(rows) + 1L]] <<- data.frame(
      marker = marker,
      wave = wave,
      n_total_nonmiss = sum(is.finite(suppressWarnings(as.numeric(x)))),
      n_case_nonmiss = sum(is_case & is.finite(suppressWarnings(as.numeric(x)))),
      n_ctrl_nonmiss = sum(!is_case & is.finite(suppressWarnings(as.numeric(x)))),
      n_wave_allowed_case = sum(is_case & data_masked[[paste0("wave_ok_", wave)]]),
      n_wave_allowed_ctrl = sum(!is_case & data_masked[[paste0("wave_ok_", wave)]]),
      stringsAsFactors = FALSE
    )
  }
  for (stem in .pe_marker_stems_anthro()) {
    for (tm in anthro_times) {
      cn <- if (identical(tm, "Pre")) paste0("Pre_", stem) else paste0(tm, "_", stem)
      if (!cn %in% names(data_masked)) next
      .add(cn, tm, data_masked[[cn]])
    }
  }
  for (stem in .pe_marker_stems_blood()) {
    for (tm in blood_times) {
      cn <- paste0(tm, "_", stem)
      if (!cn %in% names(data_masked)) next
      .add(cn, tm, data_masked[[cn]])
    }
  }
  do.call(rbind, rows)
}

.pe_onset_stratum_n <- function(data) {
  is_case <- .pe_is_pe_case(data$Disease)
  onset <- .pe_clean_onset_week(data$Gestational_Week_Onset, is_case)
  # 分层：对照 / 病例发病周
  stratum <- rep(NA_character_, nrow(data))
  stratum[!is_case] <- "Control (Non-PE)"
  stratum[is_case & is.finite(onset) & onset <= 13] <- "Case onset <=13w (early)"
  stratum[is_case & is.finite(onset) & onset > 13 & onset <= 27] <- "Case onset 14-27w (mid)"
  stratum[is_case & is.finite(onset) & onset > 27 & onset <= 40] <- "Case onset 28-40w (late)"
  stratum[is_case & is.finite(onset) & onset > 40] <- "Case onset >40w"
  stratum[is_case & !is.finite(onset)] <- "Case onset unknown"
  tab <- as.data.frame(table(stratum, useNA = "ifany"), stringsAsFactors = FALSE)
  names(tab) <- c("stratum", "n")
  tab$pct <- round(100 * tab$n / sum(tab$n), 1)
  # 各层允许波次
  tab$allowed_waves <- vapply(as.character(tab$stratum), function(s) {
    if (grepl("Control", s)) return("Pre, Early, Mid, Late")
    if (grepl("<=13", s)) return("Pre only")
    if (grepl("14-27", s)) return("Pre, Early")
    if (grepl("28-40", s)) return("Pre, Early, Mid")
    if (grepl(">40", s)) return("Pre, Early, Mid, Late")
    if (grepl("unknown", s)) return("Pre only (gestational waves masked)")
    "—"
  }, character(1))
  tab
}
