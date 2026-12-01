#!/usr/bin/env Rscript
# =============================================================================
#  AHF 轨迹预后：合并最新基线 + 队列 30 天死亡 + 日级血钠/eGFR → 引擎宽表
#
#  输入: G:/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177/data/{mimic,eicu}
#  输出:
#    D02_AHF_*_surv30.RData
#    AHF_lab_daily_wide_d1-30.csv（lab{d}_labsodium / lab{d}_labegfr）
#    Data/_column_review.md
#
#  Rscript run/trajectory_prognosis/prepare_ahf_trajectory_data.R
#  交集队列: AHF_TRAJ_COHORT=intersect_ge3 Rscript ...
# =============================================================================

suppressPackageStartupMessages({
  library(data.table)
})

`%||%` <- function(a, b) if (!is.null(a) && length(a)) a else b

.root <- {
  env <- Sys.getenv("BLOCK_RESULT_ROOT", "")
  is_win <- identical(.Platform$OS.type, "windows")
  env_ok <- nzchar(env) && dir.exists(env) && !(is_win && grepl("^/mnt/", env))
  if (env_ok) env
  else if (is_win) "G:/02block_result"
  else if (dir.exists("/mnt/g/02block_result")) "/mnt/g/02block_result"
  else if (dir.exists("G:/02block_result")) "G:/02block_result"
  else "G:/02block_result"
}
# per_index（默认）= 各指标各自 ≥3 天；intersect_ge3 = 两边都 ≥3
.cohort_mode <- tolower(trimws(Sys.getenv("AHF_TRAJ_COHORT", "per_index")))
.study_name <- if (.cohort_mode %in% c("intersect_ge3", "intersect", "both_ge3")) {
  "Prognosis_Trajectory_v2_42558177_intersect_ge3"
} else {
  "Prognosis_Trajectory_v2_42558177"
}
.study_src <- file.path(.root, "67_AHF/Prognosis_Trajectory_v2_42558177")
.study <- file.path(.root, "67_AHF", .study_name)
.data <- file.path(.study, "data")
.intersect_ge3 <- identical(.study_name, "Prognosis_Trajectory_v2_42558177_intersect_ge3")
dir.create(file.path(.study, "Data"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(.data, "mimic"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(.data, "eicu"), recursive = TRUE, showWarnings = FALSE)
.review <- file.path(.study, "Data/_column_review.md")
.message <- function(...) cat(paste0(...), "\n")
.message("[cohort] mode=", .cohort_mode, " study=", .study)
# 产出根 extensions.json：交集新目录须从主分析拷贝，否则 pipeline 扩展守卫拒跑
.ext_src <- file.path(.study_src, "extensions.json")
.ext_dst <- file.path(.study, "extensions.json")
if (file.exists(.ext_src) && !file.exists(.ext_dst)) {
  ok <- file.copy(.ext_src, .ext_dst, overwrite = FALSE)
  .message("[extensions] copy -> ", .ext_dst, " ok=", ok)
}

# 合并后清洗：去 Age/age、Gender/gender 双列；踢 ID/时间戳/日级旁路列，防进 Cox/JLCM
.scrub_ahf_analysis_cols <- function(dt) {
  dt <- copy(as.data.table(dt))
  if ("Age" %in% names(dt) && "age" %in% names(dt)) {
    dt[is.na(Age) | !is.finite(as.numeric(Age)), Age := as.numeric(age)]
    dt[, age := NULL]
  } else if (!"Age" %in% names(dt) && "age" %in% names(dt)) {
    dt[, Age := as.numeric(age)]
    dt[, age := NULL]
  }
  if ("Gender" %in% names(dt) && "gender" %in% names(dt)) {
    dt[is.na(Gender) | as.character(Gender) == "", Gender := fifelse(
      toupper(as.character(gender)) %in% c("M", "MALE"), "Male",
      fifelse(toupper(as.character(gender)) %in% c("F", "FEMALE"), "Female", as.character(gender))
    )]
    dt[, gender := NULL]
  } else if (!"Gender" %in% names(dt) && "gender" %in% names(dt)) {
    dt[, Gender := fifelse(
      toupper(as.character(gender)) %in% c("M", "MALE"), "Male",
      fifelse(toupper(as.character(gender)) %in% c("F", "FEMALE"), "Female", as.character(gender))
    )]
    dt[, gender := NULL]
  }
  drop_cols <- c(
    "age", "gender", "age_raw",
    "stay_id", "hadm_id", "subject_id_person", "ID", "ID_bl",
    "patientunitstayid", "patienthealthsystemstayid", "uniquepid",
    "admittime", "dischtime", "intime", "outtime",
    "icu_intime", "icu_outtime", "anchor_time", "admit_time", "disch_time",
    "sodium_d1", "egfr_d1",
    "icu_seq_of_subject_all", "unitvisitnumber",
    "is_first_eligible_stay_of_subject", "is_first_eligible_stay_of_hosp",
    "dx_codes_hit", "dx_icd9_hit", "src",
    "unittype", "unitstaytype", "apacheadmissiondx",
    "hospitaladmitoffset_min", "unitdischargeoffset_min",
    "hospitaldischargestatus", "unitdischargestatus",
    # 疾病标签留 AHF=1；基线 Heart_Failure/CHF 不进分析列（analysis_exclusion 再兜底）
    "Heart_Failure", "CHF", "Acute_Heart_Failure"
  )
  drop_hit <- intersect(drop_cols, names(dt))
  # MIMIC：subject_id 已是 stay 级键，可删原 stay_id；保留 subject_id
  if (length(drop_hit)) dt[, (drop_hit) := NULL]
  # 结局强制 0/1 整数（防因子/字符触发 Surv mstate）；对齐 COPD survival_28d
  if ("survival_28d" %in% names(dt)) {
    dt[, survival_28d := as.integer(survival_28d == 1L | survival_28d == "1" |
                                    survival_28d == "Non-survivor")]
  }
  if ("survival_time_28d" %in% names(dt)) {
    dt[, survival_time_28d := as.numeric(survival_time_28d)]
  }
  # 旁路 30d / 原始 28d 标记不进分析列
  drop_out <- intersect(
    c("survival_30d", "survival_time_30d", "died_30d_hosp",
      "death_within_hosp_28days", "death_within_icu_28days"),
    names(dt)
  )
  if (length(drop_out)) dt[, (drop_out) := NULL]
  dt
}

.load_baseline <- function(path) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  objs <- ls(e)
  hit <- intersect(objs, c("baseline", "b", "data_imp", "dt"))
  if (!length(hit)) hit <- objs[1L]
  as.data.table(get(hit[[1L]], envir = e))
}

.as_posix <- function(x) {
  if (inherits(x, "POSIXt")) return(x)
  out <- suppressWarnings(as.POSIXct(x, tz = "UTC"))
  if (all(is.na(out)) && is.character(x)) {
    out <- suppressWarnings(as.POSIXct(x, format = "%Y-%m-%d %H:%M:%S", tz = "UTC"))
  }
  out
}

# 本课题轨迹窗固定 1–28 天（与引擎 trajectory_28d / COPD 对齐；原始宽表可有 d29–d30，此处截断）
.wide_to_lab_csv <- function(wide, id_col, out_csv, days = 1:28) {
  wide <- copy(as.data.table(wide))
  wide[[id_col]] <- as.character(wide[[id_col]])
  setnames(wide, id_col, "subject_id", skip_absent = TRUE)
  labs <- data.table(subject_id = wide$subject_id)
  for (d in days) {
    na_col <- paste0("sodium_d", d)
    eg_col <- paste0("egfr_d", d)
    labs[[paste0("lab", d, "_labsodium")]] <- if (na_col %in% names(wide)) as.numeric(wide[[na_col]]) else NA_real_
    labs[[paste0("lab", d, "_labegfr")]] <- if (eg_col %in% names(wide)) as.numeric(wide[[eg_col]]) else NA_real_
  }
  fwrite(labs, out_csv)
  .message("[labs] n=", nrow(labs), " cols=", ncol(labs), " -> ", out_csv)
  invisible(labs)
}

.ensure_src_data <- function(db) {
  # 交集套从主分析 data/ 拷原始输入（不覆盖已 scrub 的 D02）
  src <- file.path(.study_src, "data", db)
  dst <- file.path(.data, db)
  if (!.intersect_ge3) return(invisible(NULL))
  need <- if (identical(db, "mimic")) {
    c("D01_baseline_MIMIC_ICU_1023.RData",
      "MIMIC急性心力衰竭_队列_11621.csv",
      "MIMIC每日30天_钠_eGFR_宽表_11621.csv",
      "MIMIC_ICU_survival_1023.csv")
  } else {
    c("D01_baseline_EICU_firstAll_ext_20261024.RData",
      "eICU急性心力衰竭_队列_2685.csv",
      "eICU每日30天_钠_eGFR_宽表_2685.csv",
      "eICU_ICU_survival_20261024.csv")
  }
  for (f in need) {
    sp <- file.path(src, f); dp <- file.path(dst, f)
    if (!file.exists(dp) && file.exists(sp)) {
      ok <- file.copy(sp, dp, overwrite = FALSE)
      .message("[copy] ", f, " -> ", db, " ok=", ok)
    }
  }
  invisible(NULL)
}

.prepare_mimic <- function() {
  mim <- file.path(.data, "mimic")
  .ensure_src_data("mimic")
  b <- .load_baseline(file.path(mim, "D01_baseline_MIMIC_ICU_1023.RData"))
  b[, subject_id_person := as.character(ID)]

  cohort <- fread(file.path(mim, "MIMIC急性心力衰竭_队列_11621.csv"))
  cohort[, stay_id := as.character(stay_id)]
  cohort[, subject_id_person := as.character(subject_id)]

  wide <- fread(file.path(mim, "MIMIC每日30天_钠_eGFR_宽表_11621.csv"))
  wide[, stay_id := as.character(stay_id)]

  surv <- fread(file.path(mim, "MIMIC_ICU_survival_1023.csv"))
  surv[, stay_id := as.character(stay_id)]
  surv_keep <- intersect(
    c("stay_id", "hosp_survival_day", "death_within_hosp_28days", "hosp_day", "is_hosp_dead"),
    names(surv)
  )
  s <- unique(surv[, ..surv_keep], by = "stay_id")

  dt <- merge(cohort, b, by = "subject_id_person", all.x = FALSE, suffixes = c("", "_bl"))
  dt <- merge(dt, s, by = "stay_id", all.x = TRUE)
  dt <- merge(
    dt,
    wide[, .(stay_id, day_of_death, obs_days_na, obs_days_egfr, sodium_d1, egfr_d1)],
    by = "stay_id", all.x = TRUE
  )
  if (.intersect_ge3) {
    n0 <- nrow(dt)
    dt <- dt[as.integer(obs_days_na) >= 3L & as.integer(obs_days_egfr) >= 3L]
    .message("[MIMIC intersect_ge3] ", n0, " -> ", nrow(dt))
  }

  # 引擎 ID = stay 级（一人可多 stay；基线按真人 subject 合并）
  dt[, subject_id := as.character(stay_id)]

  # 对齐 COPD：death_within_hosp_28days → survival_28d + survival_time_28d
  n_na_ev <- sum(is.na(dt$death_within_hosp_28days))
  if (n_na_ev > 0) {
    .message("[MIMIC] drop NA death_within_hosp_28days: ", n_na_ev)
    dt <- dt[!is.na(death_within_hosp_28days)]
  }
  dt[, survival_28d := as.integer(death_within_hosp_28days == 1L)]
  t_surv <- as.numeric(dt$hosp_survival_day)
  dt[, survival_time_28d := {
    t <- t_surv
    fifelse(survival_28d == 1L & is.finite(t), pmax(0.01, pmin(28, t)), 28)
  }]
  dt[is.na(survival_time_28d), survival_time_28d := 28]

  # day-1 暴露进基线（供 index identity）；旁路 d1 列在 scrub 中删除
  dt[, Sodium := as.numeric(sodium_d1)]
  dt[, eGFR := as.numeric(egfr_d1)]
  dt[, AHF := 1L]
  dt <- .scrub_ahf_analysis_cols(dt)

  lab_path <- file.path(mim, "AHF_lab_daily_wide_d1-30.csv")
  .wide_to_lab_csv(wide[stay_id %in% dt$subject_id], "stay_id", lab_path)

  out <- file.path(mim, "D02_AHF_MIMIC_surv28.RData")
  data_imp <- as.data.frame(dt)
  save(data_imp, file = out)
  .message("[MIMIC] n=", nrow(data_imp), " events=", sum(data_imp$survival_28d == 1L, na.rm = TRUE),
           " -> ", out)
  invisible(list(n = nrow(data_imp), events = sum(data_imp$survival_28d == 1L, na.rm = TRUE), path = out))
}

.prepare_eicu <- function() {
  eicu <- file.path(.data, "eicu")
  .ensure_src_data("eicu")
  b <- .load_baseline(file.path(eicu, "D01_baseline_EICU_firstAll_ext_20261024.RData"))
  b[, subject_id := as.character(ID)]

  cohort <- fread(file.path(eicu, "eICU急性心力衰竭_队列_2685.csv"))
  cohort[, subject_id := as.character(patientunitstayid)]

  wide <- fread(file.path(eicu, "eICU每日30天_钠_eGFR_宽表_2685.csv"))
  # eICU 宽表可能无 patientunitstayid 列名；优先 stay 键
  if (!"patientunitstayid" %in% names(wide)) {
    id_candidates <- c("patientunitstayid", "subject_id", "stay_id", "ID")
    hit <- id_candidates[id_candidates %in% names(wide)][1]
    if (is.na(hit)) stop("eICU 宽表缺少 ID 列", call. = FALSE)
    setnames(wide, hit, "patientunitstayid")
  }
  wide[, subject_id := as.character(patientunitstayid)]

  surv <- fread(file.path(eicu, "eICU_ICU_survival_20261024.csv"))
  surv[, subject_id := as.character(patientunitstayid)]
  surv_keep <- intersect(
    c("subject_id", "hosp_survival_day", "death_within_hosp_28days", "hosp_day", "is_hosp_dead"),
    names(surv)
  )
  s <- unique(surv[, ..surv_keep], by = "subject_id")

  dt <- merge(cohort, b, by = "subject_id", all.x = FALSE, suffixes = c("", "_bl"))
  dt <- merge(dt, s, by = "subject_id", all.x = TRUE)
  dt <- merge(
    dt,
    wide[, .(subject_id, day_of_death, obs_days_na, obs_days_egfr, sodium_d1, egfr_d1)],
    by = "subject_id", all.x = TRUE
  )
  if (.intersect_ge3) {
    n0 <- nrow(dt)
    dt <- dt[as.integer(obs_days_na) >= 3L & as.integer(obs_days_egfr) >= 3L]
    .message("[eICU intersect_ge3] ", n0, " -> ", nrow(dt))
  }

  # 对齐 COPD：death_within_hosp_28days → survival_28d
  n_na_ev <- sum(is.na(dt$death_within_hosp_28days))
  if (n_na_ev > 0) {
    .message("[eICU] drop NA death_within_hosp_28days: ", n_na_ev)
    dt <- dt[!is.na(death_within_hosp_28days)]
  }
  dt[, survival_28d := as.integer(death_within_hosp_28days == 1L)]
  t_surv <- as.numeric(dt$hosp_survival_day)
  dt[, survival_time_28d := {
    t <- t_surv
    fifelse(survival_28d == 1L & is.finite(t), pmax(0.01, pmin(28, t)), 28)
  }]
  dt[is.na(survival_time_28d), survival_time_28d := 28]
  dt[, Sodium := as.numeric(sodium_d1)]
  dt[, eGFR := as.numeric(egfr_d1)]
  dt[, AHF := 1L]
  dt <- .scrub_ahf_analysis_cols(dt)

  lab_path <- file.path(eicu, "AHF_lab_daily_wide_d1-30.csv")
  .wide_to_lab_csv(wide[subject_id %in% dt$subject_id], "subject_id", lab_path)

  out <- file.path(eicu, "D02_AHF_EICU_surv28.RData")
  data_imp <- as.data.frame(dt)
  save(data_imp, file = out)
  .message("[eICU] n=", nrow(data_imp), " events=", sum(data_imp$survival_28d == 1L, na.rm = TRUE),
           " -> ", out)
  invisible(list(n = nrow(data_imp), events = sum(data_imp$survival_28d == 1L, na.rm = TRUE), path = out))
}

.main <- function() {
  m <- .prepare_mimic()
  e <- .prepare_eicu()
  lines <- c(
    "# AHF Trajectory column review",
    "",
    paste0("- Generated: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
    paste0("- Cohort mode: ", .cohort_mode, " (", .study_name, ")"),
    paste0("- MIMIC analytic N=", m$n, " events=", m$events, " (28d hospital death, COPD-aligned)"),
    paste0("- eICU analytic N=", e$n, " events=", e$events),
    if (.intersect_ge3) "- Filter: obs_days_na≥3 AND obs_days_egfr≥3" else "- Filter: per-index ≥3 via trajectory_calc_28d_index",
    "",
    "## disease_vars (hard exclusion)",
    "",
    "- `AHF`（队列疾病标签）",
    "- `Heart_Failure` / `CHF`（prepare scrub + analysis_exclusion）",
    "- 诊断泄漏列：`dx_codes_hit` / `dx_icd9_hit`",
    "",
    "## exposures",
    "",
    "- `Sodium` / `eGFR`：住院日级中位数轨迹（**1–28 天窗**；建模 ≥3 观察日；原始宽表 d29–d30 不入模）",
    "- eGFR = CKD-EPI 2021 无种族式（取数端已算）",
    "",
    "## outcome",
    "",
    "- `death_within_hosp_28days` → `survival_28d` + `survival_time_28d`（院内 28 天死亡；对齐 COPD）",
    "",
    "## ID",
    "",
    "- MIMIC：`subject_id` = stay_id（基线按真人 subject 合并）",
    "- eICU：`subject_id` = patientunitstayid",
    "",
    "## notes",
    "",
    "- 套路对齐 COPD Prognosis_Trajectory_v2_42558177（JLCM + eICU predictClass + PAMM）",
    "- 仅跑 Sodium、eGFR 两指标；Age/age 双列与 stay_id 等已 scrub"
  )
  writeLines(lines, .review)
  .message("列审阅: ", .review)
  invisible(NULL)
}

.main()
