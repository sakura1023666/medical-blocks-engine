#!/usr/bin/env Rscript
# 阶段 0：为 Full_pipeline_new 生成分析基线
# - 删 Gestational_Week_Onset > 42（全队列）
# - 删 Age >= 50
# - Early/Mid/Late_BMI == 0 → NA
# 不改动原始 D01_Crude_Baseline.RData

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

`%||%` <- function(a, b) if (!is.null(a)) a else b

.pe_root <- "/mnt/g/02block_result/61_Preeclampsia"
.crude <- file.path(.pe_root, "data/RDATA/D01_Crude_Baseline.RData")
.out_dir <- file.path(.pe_root, "Output/Full_pipeline_new/_shared/step00_qc_baseline")
dir.create(.out_dir, recursive = TRUE, showWarnings = FALSE)

cli::cli_h1("阶段0 QC → D01_Analysis_Baseline")

load(.crude)
stopifnot(exists("baseline"), is.data.frame(baseline))
d0 <- baseline
n0 <- nrow(d0)

onset <- suppressWarnings(as.numeric(d0$Gestational_Week_Onset))
age <- suppressWarnings(as.numeric(d0$Age))

drop_onset <- is.finite(onset) & onset > 42
drop_age <- is.finite(age) & age >= 50
drop_any <- drop_onset | drop_age

pe_like <- d0$Disease %in% c(
  "Preeclampsia", "Severe Preeclampsia",
  "Chronic hypertension with preeclampsia"
)

attr_detail <- data.frame(
  Admission_Num = d0$Admission_Num[drop_any],
  Disease = as.character(d0$Disease[drop_any]),
  Gestational_Week_Onset = onset[drop_any],
  Age = age[drop_any],
  drop_onset_gt42 = drop_onset[drop_any],
  drop_age_ge50 = drop_age[drop_any],
  stringsAsFactors = FALSE
)
write.csv(attr_detail, file.path(.out_dir, "QC_attrition_excluded_rows.csv"), row.names = FALSE)

n_onset <- sum(drop_onset)
n_age <- sum(drop_age)
n_both <- sum(drop_onset & drop_age)
n_drop <- sum(drop_any)

d1 <- d0[!drop_any, , drop = FALSE]
rownames(d1) <- NULL

# BMI == 0 → NA（孕期波次）
bmi_cols <- c("Early_BMI", "Mid_BMI", "Late_BMI")
bmi_zero_n <- list()
for (cn in bmi_cols) {
  if (!cn %in% names(d1)) next
  x <- suppressWarnings(as.numeric(d1[[cn]]))
  z <- is.finite(x) & x == 0
  bmi_zero_n[[cn]] <- sum(z)
  x[z] <- NA_real_
  d1[[cn]] <- x
}

n1 <- nrow(d1)
attr_summary <- data.frame(
  step = c(
    "starting_crude_N",
    "exclude_onset_gt42",
    "exclude_age_ge50",
    "exclude_both_overlap",
    "exclude_any_unique",
    "analysis_baseline_N",
    "BMI0_to_NA_Early",
    "BMI0_to_NA_Mid",
    "BMI0_to_NA_Late",
    "PE_onset0_retained",
    "PE_onset99_retained"
  ),
  n = c(
    n0,
    n_onset,
    n_age,
    n_both,
    n_drop,
    n1,
    bmi_zero_n[["Early_BMI"]] %||% 0L,
    bmi_zero_n[["Mid_BMI"]] %||% 0L,
    bmi_zero_n[["Late_BMI"]] %||% 0L,
    sum(pe_like[!drop_any] & suppressWarnings(as.numeric(d1$Gestational_Week_Onset)) == 0, na.rm = TRUE),
    sum(pe_like[!drop_any] & suppressWarnings(as.numeric(d1$Gestational_Week_Onset)) == 99, na.rm = TRUE)
  ),
  stringsAsFactors = FALSE
)
# recompute retained with pe on d1
pe1 <- d1$Disease %in% c(
  "Preeclampsia", "Severe Preeclampsia",
  "Chronic hypertension with preeclampsia"
)
onset1 <- suppressWarnings(as.numeric(d1$Gestational_Week_Onset))
attr_summary$n[attr_summary$step == "PE_onset0_retained"] <- sum(pe1 & onset1 == 0, na.rm = TRUE)
attr_summary$n[attr_summary$step == "PE_onset99_retained"] <- sum(pe1 & onset1 == 99, na.rm = TRUE)

write.csv(attr_summary, file.path(.out_dir, "QC_attrition.csv"), row.names = FALSE)

# --- 异常值再扫（不删）---
.scan_num <- function(x) {
  x <- suppressWarnings(as.numeric(x))
  data.frame(
    n = length(x),
    n_finite = sum(is.finite(x)),
    n_na = sum(!is.finite(x)),
    n_zero = sum(is.finite(x) & x == 0),
    min = if (any(is.finite(x))) min(x, na.rm = TRUE) else NA_real_,
    max = if (any(is.finite(x))) max(x, na.rm = TRUE) else NA_real_,
    stringsAsFactors = FALSE
  )
}

scan_vars <- c(
  "Age", "Pre_BMI", "Pre_Weight", "Height_cm",
  "Gestational_Week_Onset", "Gestational_Week_Delivery",
  "Early_BMI", "Mid_BMI", "Late_BMI",
  "Early_Weight", "Mid_Weight", "Late_Weight",
  "Early_Triglycerides", "Mid_Triglycerides", "Late_Triglycerides",
  "Early_Total_Cholesterol", "Early_HDL_Cholesterol", "Early_LDL_Cholesterol"
)
scan_rows <- list()
for (v in scan_vars) {
  if (!v %in% names(d1)) next
  r <- .scan_num(d1[[v]])
  r$variable <- v
  scan_rows[[length(scan_rows) + 1L]] <- r
}
scan_df <- do.call(rbind, scan_rows)
write.csv(scan_df, file.path(.out_dir, "QC_numeric_scan.csv"), row.names = FALSE)

# Disease x onset flags among retained
onset_flags <- data.frame(
  Disease = as.character(d1$Disease),
  onset = onset1,
  stringsAsFactors = FALSE
)
onset_tab <- as.data.frame(table(
  Disease = onset_flags$Disease,
  flag = ifelse(
    !is.finite(onset_flags$onset), "NA",
    ifelse(onset_flags$onset == 0, "0",
           ifelse(onset_flags$onset == 99, "99",
                  ifelse(onset_flags$onset > 42, ">42", "ok")))
  )
), stringsAsFactors = FALSE)
write.csv(onset_tab, file.path(.out_dir, "QC_onset_by_disease_retained.csv"), row.names = FALSE)

# save analysis baseline
baseline <- d1
save(baseline, file = file.path(.out_dir, "D01_Analysis_Baseline.RData"))

# METHODS / anomaly report
lines <- c(
  "# QC anomaly report — Full_pipeline_new 阶段 0",
  "",
  paste0("生成时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
  paste0("输入: ", .crude),
  paste0("输出: ", file.path(.out_dir, "D01_Analysis_Baseline.RData")),
  "",
  "## 纳排",
  paste0("- 起始 N = ", n0),
  paste0("- 剔除 onset > 42: ", n_onset, "（与 Age≥50 重叠 ", n_both, "）"),
  paste0("- 剔除 Age ≥ 50: ", n_age),
  paste0("- 唯一剔除合计: ", n_drop),
  paste0("- **分析基线 N = ", n1, "**"),
  paste0("- Early/Mid/Late_BMI == 0 → NA: ",
         paste(vapply(bmi_cols, function(cn) paste0(cn, "=", bmi_zero_n[[cn]] %||% 0), character(1)), collapse = ", ")),
  "",
  "## 保留但不进 Landmark 风险集的 PE onset 异常",
  paste0("- PE 谱 onset == 0: ", sum(pe1 & onset1 == 0, na.rm = TRUE)),
  paste0("- PE 谱 onset == 99: ", sum(pe1 & onset1 == 99, na.rm = TRUE)),
  "",
  "## 清洗后硬验收",
  paste0("- 残留 onset > 42: ", sum(is.finite(onset1) & onset1 > 42)),
  paste0("- 残留 Age ≥ 50: ", sum(is.finite(suppressWarnings(as.numeric(d1$Age))) & suppressWarnings(as.numeric(d1$Age)) >= 50)),
  paste0("- 残留 Early/Mid/Late_BMI == 0: ",
         sum(vapply(bmi_cols, function(cn) {
           if (!cn %in% names(d1)) return(0L)
           x <- suppressWarnings(as.numeric(d1[[cn]]))
           sum(is.finite(x) & x == 0)
         }, integer(1)))),
  "",
  "## data_clean 衔接说明",
  "下游 config `data_clean` 为 missing_threshold=1.0、age_filter=NULL、drop_columns=NULL，",
  "不会按缺失率删列、不会按年龄再筛、不会把 BMI NA 回填为 0，也不会改写 onset 0/99。",
  "",
  "## 数值扫描摘要",
  paste(capture.output(print(scan_df, row.names = FALSE)), collapse = "\n")
)
writeLines(lines, file.path(.out_dir, "QC_anomaly_report.md"))

cli::cli_alert_success("分析基线 N={n1}（剔除 {n_drop}）→ {.path {(.out_dir)}}")
print(attr_summary)
