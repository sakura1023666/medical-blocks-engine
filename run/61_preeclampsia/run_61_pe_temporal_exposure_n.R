#!/usr/bin/env Rscript
# 按 Gestational_Week_Onset 清洗波次暴露，输出各层可用 n + 掩码后数据集
#
#   Rscript run/61_preeclampsia/run_61_pe_temporal_exposure_n.R

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) return(normalizePath(dirname(sub("^--file=", "", f[1L])), winslash = "/"))
  normalizePath(getwd(), winslash = "/")
}

script_path <- .init_script_dir()
root <- if (basename(script_path) == "61_preeclampsia" && basename(dirname(script_path)) == "run") {
  normalizePath(file.path(script_path, "..", ".."), winslash = "/")
} else {
  normalizePath(Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd()), winslash = "/")
}
setwd(root)

source(file.path(script_path, "pe_temporal_exposure_clean.R"))

.aftermi <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline/_shared/step03_imputation/D01_AfterMI_Data.RData"
.crude  <- "/mnt/g/02block_result/61_Preeclampsia/data/RDATA/D01_Crude_Baseline.RData"
.out_dir <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline/_shared/supplement_plan/temporal_exposure"
dir.create(.out_dir, recursive = TRUE, showWarnings = FALSE)

cli::cli_h1("时序暴露清洗 + 可用 n")

load(.aftermi)
stopifnot(exists("object"), is.data.frame(object))
data_mi <- object

# --- 发病周清洗摘要（AfterMI）---
is_case <- .pe_is_pe_case(data_mi$Disease)
onset_raw <- suppressWarnings(as.numeric(data_mi$Gestational_Week_Onset))
onset_clean <- .pe_clean_onset_week(onset_raw, is_case)

qc <- data.frame(
  item = c(
    "N total",
    "N PE/CH+PE case",
    "N Non-PE control",
    "Case onset raw==0",
    "Case onset raw==99 or >45",
    "Case onset unknown after clean",
    "Case onset finite after clean",
    "Control treated as Inf (all waves OK)"
  ),
  n = c(
    nrow(data_mi),
    sum(is_case),
    sum(!is_case),
    sum(is_case & is.finite(onset_raw) & onset_raw == 0),
    sum(is_case & is.finite(onset_raw) & (onset_raw == 99 | onset_raw > 45)),
    sum(is_case & !is.finite(onset_clean)),
    sum(is_case & is.finite(onset_clean)),
    sum(!is_case & is.infinite(onset_clean))
  ),
  stringsAsFactors = FALSE
)
write.csv(qc, file.path(.out_dir, "onset_qc_summary.csv"), row.names = FALSE)

stratum_n <- .pe_onset_stratum_n(data_mi)
write.csv(stratum_n, file.path(.out_dir, "onset_stratum_n_allowed_waves.csv"), row.names = FALSE)
cli::cli_alert_info("发病分层:\n{paste(capture.output(print(stratum_n, row.names = FALSE)), collapse = '\n')}")

# --- 掩码 AfterMI ---
data_mi_masked <- .pe_apply_temporal_mask(data_mi)
avail_mi <- .pe_temporal_availability_table(data_mi_masked)
avail_mi$source <- "AfterMI_after_mask"
write.csv(avail_mi, file.path(.out_dir, "marker_wave_n_AfterMI_masked.csv"), row.names = FALSE)

# 波次允许人数（不依赖指标是否缺失）
wave_n <- data.frame(
  wave = c("Pre", "Early", "Mid", "Late"),
  n_allowed_case = c(
    sum(data_mi_masked$PE_case_for_temporal == 1 & data_mi_masked$wave_ok_Pre),
    sum(data_mi_masked$PE_case_for_temporal == 1 & data_mi_masked$wave_ok_Early),
    sum(data_mi_masked$PE_case_for_temporal == 1 & data_mi_masked$wave_ok_Mid),
    sum(data_mi_masked$PE_case_for_temporal == 1 & data_mi_masked$wave_ok_Late)
  ),
  n_allowed_ctrl = c(
    sum(data_mi_masked$PE_case_for_temporal == 0 & data_mi_masked$wave_ok_Pre),
    sum(data_mi_masked$PE_case_for_temporal == 0 & data_mi_masked$wave_ok_Early),
    sum(data_mi_masked$PE_case_for_temporal == 0 & data_mi_masked$wave_ok_Mid),
    sum(data_mi_masked$PE_case_for_temporal == 0 & data_mi_masked$wave_ok_Late)
  ),
  rule = c(
    "always (pre-pregnancy)",
    "onset > 13 or control",
    "onset > 27 or control",
    "onset > 40 or control"
  ),
  stringsAsFactors = FALSE
)
wave_n$n_allowed_total <- wave_n$n_allowed_case + wave_n$n_allowed_ctrl
write.csv(wave_n, file.path(.out_dir, "wave_allowed_n.csv"), row.names = FALSE)
cli::cli_alert_info("波次允许 n:\n{paste(capture.output(print(wave_n, row.names = FALSE)), collapse = '\n')}")

# --- Crude：观测非缺失 × 时序允许（真实可用观测）---
if (file.exists(.crude)) {
  load(.crude)
  stopifnot(exists("baseline"), is.data.frame(baseline))
  # Crude Disease 为细分类；对齐到 AfterMI 行序若可能，否则直接用 baseline
  crude <- baseline
  # 若 AfterMI 已是 3 类，用粗分类映射 case
  crude_masked <- .pe_apply_temporal_mask(crude)
  avail_crude <- .pe_temporal_availability_table(crude_masked)
  avail_crude$source <- "Crude_observed_and_allowed"
  write.csv(avail_crude, file.path(.out_dir, "marker_wave_n_Crude_observed_allowed.csv"), row.names = FALSE)

  # 对比：掩码前 crude 非缺失（无视时序）
  rows <- list()
  stems_a <- .pe_marker_stems_anthro()
  stems_b <- .pe_marker_stems_blood()
  for (stem in stems_a) {
    for (tm in c("Pre", "Early", "Mid", "Late")) {
      cn <- if (identical(tm, "Pre")) paste0("Pre_", stem) else paste0(tm, "_", stem)
      if (!cn %in% names(crude)) next
      x <- suppressWarnings(as.numeric(crude[[cn]]))
      ok <- crude_masked[[paste0("wave_ok_", tm)]]
      is_c <- crude_masked$PE_case_for_temporal == 1
      rows[[length(rows) + 1L]] <- data.frame(
        marker = cn, wave = tm,
        n_obs_any = sum(is.finite(x)),
        n_obs_and_allowed = sum(is.finite(x) & ok),
        n_obs_case_allowed = sum(is.finite(x) & ok & is_c),
        n_obs_ctrl_allowed = sum(is.finite(x) & ok & !is_c),
        n_obs_masked_out = sum(is.finite(x) & !ok),
        stringsAsFactors = FALSE
      )
    }
  }
  for (stem in stems_b) {
    for (tm in c("Early", "Mid", "Late")) {
      cn <- paste0(tm, "_", stem)
      if (!cn %in% names(crude)) next
      x <- suppressWarnings(as.numeric(crude[[cn]]))
      ok <- crude_masked[[paste0("wave_ok_", tm)]]
      is_c <- crude_masked$PE_case_for_temporal == 1
      rows[[length(rows) + 1L]] <- data.frame(
        marker = cn, wave = tm,
        n_obs_any = sum(is.finite(x)),
        n_obs_and_allowed = sum(is.finite(x) & ok),
        n_obs_case_allowed = sum(is.finite(x) & ok & is_c),
        n_obs_ctrl_allowed = sum(is.finite(x) & ok & !is_c),
        n_obs_masked_out = sum(is.finite(x) & !ok),
        stringsAsFactors = FALSE
      )
    }
  }
  crude_cmp <- do.call(rbind, rows)
  write.csv(crude_cmp, file.path(.out_dir, "marker_wave_n_Crude_before_vs_after_rule.csv"), row.names = FALSE)
}

# --- 保存掩码后 AfterMI（供后续 logit）---
object <- data_mi_masked
save(object, file = file.path(.out_dir, "D01_AfterMI_Data_temporal_masked.RData"))

# --- 方法说明 ---
methods <- paste(
  c(
    "# 指标 → Disease 时序清洗规则",
    "",
    "## 目的",
    "血脂 / BMI / 体重等作为暴露预测 Disease 时，仅保留发病前的测量波次，避免病例发病后的数值进入模型。",
    "",
    "## 发病孕周清洗（Gestational_Week_Onset）",
    "- 对照（Non-preeclampsia）：onset≤0 或缺失 → 视为未发病（Inf），全部波次可用。",
    "- 病例（Preeclampsia / Chronic hypertension with preeclampsia）：",
    "  - onset≤0、>45 或 99 → 未知发病周；仅保留 Pre，孕期 Early/Mid/Late 置 NA。",
    "  - 其余有限值保留为清洁发病周。",
    "",
    "## 波次窗口（无逐次采血孕周时的标签代理）",
    "| 波次 | 临床窗口 | 允许条件 |",
    "|------|----------|----------|",
    "| Pre | 孕前 | 始终允许 |",
    "| Early | ≤13+6 周 | onset > 13 或对照 |",
    "| Mid | 14–27+6 周 | onset > 27 或对照 |",
    "| Late | ≥28 周（上界按 40） | onset > 40 或对照 |",
    "",
    "## 掩码操作",
    "不允许的波次：对应 `Pre_/Early_/Mid_/Late_` 的 Weight、BMI、血脂与尿酸/肌酐/尿素/尿蛋白列置为 NA。",
    "AfterMI 插补后数据同样按规则掩码；分析时用 `D01_AfterMI_Data_temporal_masked.RData`。",
    "",
    "## 输出文件",
    "- `onset_qc_summary.csv` — 发病周 QC",
    "- `onset_stratum_n_allowed_waves.csv` — 分层人数与允许波次",
    "- `wave_allowed_n.csv` — 各波次允许的病例/对照 n",
    "- `marker_wave_n_AfterMI_masked.csv` — 掩码后 AfterMI 各指标非缺失 n",
    "- `marker_wave_n_Crude_observed_allowed.csv` / `marker_wave_n_Crude_before_vs_after_rule.csv` — Crude 观测可用 n",
    "- `D01_AfterMI_Data_temporal_masked.RData` — 掩码后分析集",
    "",
    paste0("生成时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  ),
  collapse = "\n"
)
writeLines(methods, file.path(.out_dir, "METHODS_temporal_exposure.md"))

cli::cli_alert_success("已写入: {(.out_dir)}")
