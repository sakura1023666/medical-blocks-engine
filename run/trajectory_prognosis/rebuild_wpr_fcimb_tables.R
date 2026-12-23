#!/usr/bin/env Rscript
# WPR summary Tables → fcimb 角色 + 引擎标准三线表（Times New Roman）
# Table 1 = 双库共有基线变量全集（Derivation | Validation）
#   Rscript run/trajectory_prognosis/rebuild_wpr_fcimb_tables.R

suppressPackageStartupMessages({ options(warn = 1) })
.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)
source("R/utils.R")
source("R/trajectory_paper_tables.R")
source("R/baseline_dictionary_labels.R")
source("R/pv2_table1_smd.R")
if (file.exists("R/trajectory_survival_utils.R")) source("R/trajectory_survival_utils.R")
if (file.exists("R/trajectory_fcimb_delivery_finalize.R")) source("R/trajectory_fcimb_delivery_finalize.R")
if (exists("pipeline_apply_pub_digits", mode = "function") &&
    exists("trajectory_fcimb_pub_digits_defaults", mode = "function")) {
  pipeline_apply_pub_digits(list(pub_digits = trajectory_fcimb_pub_digits_defaults()))
}
suppressPackageStartupMessages({
  library(dplyr)
  library(gtsummary)
  library(survival)
  library(data.table)
})

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

.args_rebuild <- commandArgs(trailingOnly = TRUE)
.get_arg <- function(flag, default = NULL) {
  i <- match(flag, .args_rebuild)
  if (is.na(i) || i >= length(.args_rebuild)) return(default)
  .args_rebuild[[i + 1L]]
}
.only_s1s2 <- "--only-s1s2" %in% .args_rebuild
.only_s5 <- "--only-s5" %in% .args_rebuild

ix <- .get_arg("--index", "WPR")
proj <- .get_arg("--proj", "/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177")
if (!dir.exists(proj) && grepl("^[Gg]:/", proj)) {
  alt <- sub("^[Gg]:", "/mnt/g", proj)
  if (dir.exists(alt)) proj <- alt
}
if (!dir.exists(proj)) proj <- "G:/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177"

# 双库强对齐调整集：CLI --covs 优先；AHF 默认锁定集；COPD/WPR 沿用原定稿
.covs_cli <- .get_arg("--covs", "")
.shared_covs <- if (nzchar(.covs_cli)) {
  trimws(unlist(strsplit(.covs_cli, "[,;[:space:]]+")))
} else if (grepl("67_AHF|AHF", proj, ignore.case = TRUE) || ix %in% c("Sodium", "eGFR")) {
  c("APSIII", "CHARLSON", "Weight", "HR")
} else {
  c("CHARLSON", "Age", "RDW", "NeutrophilCount")
}
.shared_covs_methods_note <- paste0(
  "Adjusted covariates were selected by univariate screening followed by VIF ",
  "multicollinearity screening, then finalized with dual-database availability ",
  "as a single shared set: ",
  paste(.shared_covs, collapse = ", "),
  "."
)


.ix_lab <- ix
.cont_scale <- if (identical(ix, "WPR") || identical(ix, "ABSI")) 100 else 1
.cont_lab <- if (.cont_scale == 100) "Per 0.01 increase" else "Per 1-unit increase"
ix_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
tab_out <- file.path(ix_root, "summary_results/Tables")
dir.create(tab_out, recursive = TRUE, showWarnings = FALSE)
.has_eicu <- dir.exists(file.path(ix_root, "eicu")) &&
  file.exists(file.path(proj, "checkpoints/by_index", ix, "eicu", "imputation.rds"))
if (!isTRUE(.has_eicu)) {
  cli::cli_alert_warning("mimic-only：跳过外验表；交付 S 号连续（S1–S6），主文 Figure PAMM=Fig4")
}
# 双库保留文献空号角色（S3/S4/S7/S9/S11）；单库压缩为连续 S1–S6
.sn <- if (isTRUE(.has_eicu)) {
  list(
    incl = "S1", metrics = "S3", post = "S4", hr = "S7", pamm = "S9", classmort = "S11",
    cohort = "derivation cohort",
    dual_note = "after dual-database covariate lock"
  )
} else {
  list(
    incl = "S1", metrics = "S2", post = "S3", hr = "S4", pamm = "S5", classmort = "S6",
    cohort = "study cohort",
    dual_note = "on the analysis cohort"
  )
}
.sn_title <- function(role, body) {
  sprintf("Table %s. %s", .sn[[role]], body)
}
.sn_path <- function(role, body) {
  file.path(tab_out, paste0(.sn_title(role, body), ".xlsx"))
}
# 单库 / AP：未显式 --covs 时读本指标 MIMIC Model2（勿覆盖 COPD WPR 定稿 CHARLSON 集）
.use_model2_covs <- !nzchar(.covs_cli) && (
  !isTRUE(.has_eicu) || grepl("41_AP|/AP/|ap_mimic", proj, ignore.case = TRUE)
)
if (isTRUE(.use_model2_covs)) {
  .m2_cands <- c(
    file.path(ix_root, "mimic/Tables/Summary", sprintf("FinalCovariates_Model2_%s_mimic.txt", ix)),
    file.path(ix_root, "mimic/step13_multicollinearity_final/Tables/Summary",
              sprintf("FinalCovariates_Model2_%s_mimic.txt", ix)),
    file.path(ix_root, "mimic/step13_multicollinearity_final/Model2Factors.txt")
  )
  .m2_hit <- .m2_cands[file.exists(.m2_cands)][1L]
  if (!is.na(.m2_hit) && nzchar(.m2_hit)) {
    .lines <- trimws(readLines(.m2_hit, warn = FALSE))
    .lines <- .lines[nzchar(.lines) & !grepl("^\\s*#", .lines)]
    if (length(.lines)) {
      .shared_covs <- .lines
      .shared_covs_methods_note <- paste0(
        "Adjusted covariates = MIMIC Model2 (UV→VIF→MV→VIF final): ",
        paste(.shared_covs, collapse = ", "), "."
      )
      cli::cli_alert_info("调整集 ← {basename(.m2_hit)}: {paste(.shared_covs, collapse=', ')}")
    }
  }
}

# 旧 xlsx 挪出交付（--only-s1s2 只归档 S1/S2，避免误伤其余表）
.ws <- file.path(ix_root, "summary_results_delivery_workspace")
dir.create(.ws, showWarnings = FALSE)
.arch <- file.path(.ws, paste0("tables_archive_", format(Sys.time(), "%Y%m%d_%H%M%S")))
dir.create(.arch, showWarnings = FALSE)
old <- list.files(tab_out, pattern = "\\.(xlsx|csv|md)$", full.names = TRUE)
old <- old[file.info(old)$isdir %in% FALSE]
if (isTRUE(.only_s1s2)) {
  old <- old[grepl("^Table S[12]\\.", basename(old))]
}
if (isTRUE(.only_s5)) {
  old <- old[grepl("^Table S5\\.", basename(old))]
}
if (length(old)) {
  file.rename(old, file.path(.arch, basename(old)))
  cli::cli_alert_info("归档 {length(old)} → {.file {basename(.arch)}}")
}
if (isTRUE(.only_s1s2)) {
  cli::cli_alert_info("--only-s1s2：跳过 Table1 / S3–S11 重建")
}
if (isTRUE(.only_s5)) {
  cli::cli_alert_info("--only-s5：仅重建 PAMM 暴露关联表")
}

# 文献 fcimb-16-1871653：HR / 95% CI 固定 2 位（如 2.85, 2.03-3.99）
.hr_digits <- 2L
if (exists("trajectory_fcimb_pub_digits_defaults", mode = "function")) {
  .hr_digits <- as.integer(trajectory_fcimb_pub_digits_defaults()$est %||% 2L)[1L]
}
.fmt_hr_num <- function(x, d) {
  if (!is.finite(x)) return("NE")
  if (x > 0 && x < 10^(-d)) return(paste0("<", sprintf(paste0("%.", d, "f"), 10^(-d))))
  sprintf(paste0("%.", d, "f"), x)
}
.fmt_hr <- function(hr, lo, hi, digits = .hr_digits) {
  if (!is.finite(hr)) return("NE")
  d <- as.integer(digits)[1L]
  # 文献默认 2 位；升到 3 位为止。更小的正数写成 <0.001，避免 0.00 / 0.0003
  while (d < 3L) {
    same2 <- is.finite(lo) && is.finite(hi) &&
      identical(round(hr, d), round(lo, d)) && identical(round(lo, d), round(hi, d))
    distinct <- is.finite(lo) && is.finite(hi) &&
      (abs(hr - lo) > 10^(-(d + 2L)) || abs(hi - lo) > 10^(-(d + 2L)))
    zero_hit <- any(vapply(c(hr, lo, hi), function(z) is.finite(z) && z > 0 && round(z, d) == 0, logical(1)))
    if (!(isTRUE(same2) && isTRUE(distinct)) && !isTRUE(zero_hit)) break
    d <- d + 1L
  }
  paste0(.fmt_hr_num(hr, d), " (", .fmt_hr_num(lo, d), ", ", .fmt_hr_num(hi, d), ")")
}
.event01 <- function(x) {
  if (is.numeric(x)) return(as.integer(x == 1))
  xc <- tolower(trimws(as.character(x)))
  as.integer(xc %in% c("1", "yes", "true", "non-survivor", "dead", "death", "expired"))
}
.load_imp <- function(db) {
  ck <- file.path(proj, "checkpoints/by_index", ix, db, "imputation.rds")
  d <- readRDS(ck)$ctx$data$imputed
  d$subject_id <- as.character(d$subject_id)
  d
}
.write_one <- function(df, path, title, footnotes = NULL, section_titles = NULL, level_row_idx = NULL) {
  sci_xlsx_single_header_booktabs(
    filepath = path,
    title = title,
    df_body = df,
    footnotes = footnotes,
    section_titles = section_titles,
    level_row_idx = level_row_idx
  )
  cli::cli_alert_success(basename(path))
}
.lab <- function(x) {
  out <- if (exists("pipeline_display_label", mode = "function"))
    pipeline_display_label(x)
  else gsub("_", " ", x, fixed = TRUE)
  # 临床缩写保持原样（含带单位的 SpO2, % / eGFR）；仅拆 NeutrophilCount 一类字典驼峰
  .keep_abbr <- c("eGFR", "SpO2", "PaO2", "FiO2", "PaCO2", "SaO2", "HbA1c")
  .stem <- sub("[, ].*$", "", out)
  if (!(.stem %in% .keep_abbr) && !grepl(" ", out, fixed = TRUE) && grepl("[a-z][A-Z]", out))
    out <- gsub("([a-z])([A-Z])", "\\1 \\2", out)
  out
}
if (length(.shared_covs)) {
  .cov_disp <- vapply(.shared_covs, .lab, character(1))
  .shared_covs_methods_note <- if (isTRUE(.use_model2_covs)) {
    paste0(
      "Adjusted covariates = MIMIC Model2 (UV\u2192VIF\u2192MV\u2192VIF final): ",
      paste(.cov_disp, collapse = ", "), "."
    )
  } else {
    paste0(
      "Adjusted covariates were selected by univariate screening followed by VIF ",
      "multicollinearity screening, then finalized with dual-database availability ",
      "as a single shared set: ",
      paste(.cov_disp, collapse = ", "),
      "."
    )
  }
}

# ═══════════════════════════════════════════════════════════════════════════
# Table 1：双库共有基线全集（三线表）
# ═══════════════════════════════════════════════════════════════════════════
if (!isTRUE(.only_s1s2) && !isTRUE(.only_s5)) {
cli::cli_h1(if (isTRUE(.has_eicu)) "Table 1 · dual shared baseline (SCI booktabs)" else "Table 1 · MIMIC derivation baseline")
.m <- .load_imp("mimic")
if (isTRUE(.has_eicu)) {
  .e <- .load_imp("eicu")
} else {
  .e <- .m
}
cat_m <- trimws(readLines(file.path(ix_root, "mimic/step08_baseline_binary/categorical_vars.txt"), warn = FALSE))
con_m <- trimws(readLines(file.path(ix_root, "mimic/step08_baseline_binary/continuous_vars.txt"), warn = FALSE))
if (isTRUE(.has_eicu)) {
  cat_e <- trimws(readLines(file.path(ix_root, "eicu/step08_baseline_binary/categorical_vars.txt"), warn = FALSE))
  con_e <- trimws(readLines(file.path(ix_root, "eicu/step08_baseline_binary/continuous_vars.txt"), warn = FALSE))
  cat_vars <- intersect(cat_m, cat_e)
  con_vars <- intersect(con_m, con_e)
} else {
  cat_vars <- cat_m
  con_vars <- con_m
}
# 结局时间 / 住院时长泄漏列不进基线；暴露单独贴表末（禁止他指标残留如 WPR）
.los_leak <- c(
  "hosp_day", "icu_los_day", "icu_day", "ICU_LOS", "Hospital_LOS",
  "ICU_Days", "Hospital_Days", "hospital_los", "icu_los",
  "hosp_survival_day", "icu_survival_day", "los_hospital", "los_icu",
  "duration_hospital", "duration_icu"
)
.other_idx_leak <- setdiff(
  c("WPR", "BAR", "CAR", "LAR", "NLR", "PLR", "SII", "SIRI", "PIV",
    "ABSI", "AIP", "TyG", "eGDR", "Sodium", "eGFR"),
  ix
)
drop_bl <- unique(c(
  "survival_28d", "survival_time_28d", "surv_event", "surv_time",
  ix, .other_idx_leak, .los_leak
))
cat_vars <- setdiff(cat_vars, drop_bl)
con_vars <- setdiff(con_vars, drop_bl)
# 暴露列：永远用本指标 ix（AHF dabiao 可能残留 COPD 的 WPR 列，禁止优先挂 WPR）
.has_wpr <- ix %in% names(.m) && ix %in% names(.e)
.wpr_col <- ix
if (!isTRUE(.has_wpr)) {
  cli::cli_alert_warning("暴露列 {ix} 双库不全；Table1 Exposure 将省略")
}
# 仅保留双库都真实存在的列
cat_vars <- cat_vars[cat_vars %in% names(.m) & cat_vars %in% names(.e)]
con_vars <- con_vars[con_vars %in% names(.m) & con_vars %in% names(.e)]
cli::cli_alert_info("共享分类 {length(cat_vars)} + 连续 {length(con_vars)}；Exposure={(.wpr_col)}")

.prep <- function(d, cohort) {
  d <- as.data.frame(d)
  d$.cohort <- cohort
  for (v in cat_vars) {
    if (!v %in% names(d)) next
    xv <- trimws(as.character(d[[v]]))
    xv[!nzchar(xv) | is.na(d[[v]])] <- "Unknown"
    d[[v]] <- factor(xv)
  }
  for (v in con_vars) {
    if (!v %in% names(d)) next
    d[[v]] <- suppressWarnings(as.numeric(d[[v]]))
  }
  if (.has_wpr && .wpr_col %in% names(d))
    d[[.wpr_col]] <- suppressWarnings(as.numeric(d[[.wpr_col]]))
  d$event28 <- .event01(d$survival_28d)
  d$Mortality_28d <- factor(
    ifelse(d$event28 == 1L, "Yes", "No"),
    levels = c("No", "Yes")
  )
  d
}
dm <- .prep(.m, "Derivation (MIMIC-IV)")
keep_cols <- unique(c(".cohort", cat_vars, con_vars, "Mortality_28d",
                      if (.has_wpr) .wpr_col else character(0)))
if (isTRUE(.has_eicu)) {
  de <- .prep(.e, "Validation (eICU)")
  both <- dplyr::bind_rows(
    dm[, intersect(keep_cols, names(dm)), drop = FALSE],
    de[, intersect(keep_cols, names(de)), drop = FALSE]
  )
  both$.cohort <- factor(both$.cohort, levels = c("Derivation (MIMIC-IV)", "Validation (eICU)"))
} else {
  both <- dm[, intersect(c(keep_cols, "subject_id"), names(dm)), drop = FALSE]
  both$.cohort <- factor("Study cohort (MIMIC-IV)", levels = "Study cohort (MIMIC-IV)")
}

# 小节：人口学 / 生命体征 / 实验室 / 评分 / 共病 / 干预 / 结局 / 暴露(末)
sec_def <- .default_table1_sections()
sec_use <- list(
  "Demographics" = intersect(sec_def[["Demographics"]], c(cat_vars, con_vars)),
  "Vital Signs" = intersect(sec_def[["Vital Signs"]], c(cat_vars, con_vars)),
  "Laboratory Tests" = intersect(sec_def[["Laboratory Tests"]], c(cat_vars, con_vars)),
  "Clinical Scores" = intersect(
    c(sec_def[["Clinical Scores"]], "PLR", "Ponderal"),
    c(cat_vars, con_vars)
  ),
  "Comorbidities" = intersect(sec_def[["Comorbidities"]], c(cat_vars, con_vars)),
  "Interventions and Hospital Course" = intersect(
    c(sec_def[["Interventions and Hospital Course"]], "CRRT"),
    c(cat_vars, con_vars)
  ),
  "Outcomes" = "Mortality_28d",
  "Exposure" = if (.has_wpr) .wpr_col else character(0)
)
# 去掉空小节
sec_use <- sec_use[vapply(sec_use, length, 1L) > 0L]
# 未归入小节的共享变量补到最合适位置之前：挂到 Laboratory / Demographics 之后的 Other
assigned <- unique(unlist(sec_use, use.names = FALSE))
rest <- setdiff(c(cat_vars, con_vars), assigned)
if (length(rest)) {
  cli::cli_alert_info("未归类变量补入 Other clinical variables: {paste(rest, collapse=', ')}")
  sec_use <- c(
    sec_use[names(sec_use) != "Outcomes" & names(sec_use) != "Exposure"],
    list("Other clinical variables" = rest),
    sec_use[intersect(c("Outcomes", "Exposure"), names(sec_use))]
  )
}
vars_all <- unique(unlist(sec_use, use.names = FALSE))
vars_all <- vars_all[vars_all %in% names(both)]
# 按小节顺序展开
vars_ord <- unique(unlist(sec_use, use.names = FALSE))
vars_ord <- vars_ord[vars_ord %in% vars_all]

# 展示名 + 数据字典单位（Pretty,unit；无空格）
.unit_ov <- baseline_dictionary_unit_label_map(.root, vars_ord)
label_list <- setNames(lapply(vars_ord, function(v) {
  if (identical(v, "Mortality_28d")) return("28-day in-hospital mortality")
  disp <- .lab(v)
  u_lab <- .unit_ov[[v]]
  if (!is.null(u_lab) && nzchar(u_lab) && grepl(",", u_lab, fixed = TRUE)) {
    u <- sub("^[^,]*,\\s*", "", u_lab)
    if (nzchar(u) && !grepl(paste0(", ", u, "$"), disp) && !grepl(paste0(",", u, "$"), disp))
      return(paste0(disp, ", ", u))
  }
  disp
}), vars_ord)

type_list <- list()
for (v in intersect(con_vars, vars_ord)) type_list[[v]] <- "continuous"
for (v in intersect(c(cat_vars, "Mortality_28d"), vars_ord)) type_list[[v]] <- "categorical"
if (.has_wpr && .wpr_col %in% vars_ord) type_list[[.wpr_col]] <- "continuous"

# 二分类共病/干预/结局：统一 Yes/No，两档都保留（不作 dichotomous Yes-only）
.dich_vars <- intersect(
  c(
    "Hypertension", "Diabetes", "T1DM", "T2DM", "Heart_Failure",
    "Myocardial_Infarction", "Stroke", "CKD", "Acute_Renal_Failure",
    "Malignant_Tumor", "Hyperlipidemia", "Liver_cirrhosis", "Hepatitis",
    "Pneumonia", "Ventilation", "CRRT", "Mortality_28d"
  ),
  vars_ord
)
for (v in .dich_vars) {
  type_list[[v]] <- "categorical"
  lv <- levels(factor(both[[v]]))
  pos <- intersect(c("Yes", "1", "TRUE", "True"), as.character(lv))
  if (length(pos) || any(as.character(both[[v]]) %in% c("Yes", "1", "TRUE", "True", "No", "0"))) {
    both[[v]] <- factor(
      ifelse(as.character(both[[v]]) %in% c("Yes", "1", "TRUE", "True"), "Yes", "No"),
      levels = c("No", "Yes")
    )
  }
}

if (isTRUE(.has_eicu)) {
  tbl1 <- both %>%
    dplyr::select(dplyr::all_of(c(".cohort", vars_ord))) %>%
    tbl_summary(
      by = .cohort,
      include = dplyr::all_of(vars_ord),
      label = label_list,
      type = type_list,
      statistic = list(
        all_continuous() ~ "{median} ({p25}, {p75})",
        all_categorical() ~ "{n} ({p}%)"
      ),
      digits = list(
        all_continuous() ~ 2,
        all_categorical() ~ c(0, 2)
      ),
      missing = "no"
    ) %>%
    add_p(
      test = list(
        all_continuous() ~ "wilcox.test",
        all_categorical() ~ "chisq.test"
      ),
      pvalue_fun = function(x) {
        if (exists("fmt_pval", mode = "function")) fmt_pval(x) else style_pvalue(x, digits = 3)
      }
    ) %>%
    modify_header(
      label ~ "**Characteristic**",
      stat_1 ~ "**Derivation (MIMIC-IV)**\nN = {n}",
      stat_2 ~ "**Validation (eICU)**\nN = {n}",
      p.value ~ "**P value**"
    )
} else {
  # 单库：对齐案例多列基线。无外验库时用 Overall | Class | P，而不是只留总队列一列。
  .asg_env <- new.env(parent = emptyenv())
  load(
    file.path(ix_root, "mimic/step14_trajectory_jlcm/Data", paste0("D01_jlcm_", ix, "_models.RData")),
    envir = .asg_env
  )
  .asg_m <- list(models = .asg_env$models_list_with_cov, model_data = .asg_env$model_data_final)
  .ng_t1_paths <- c(
    file.path(ix_root, "mimic/step14_trajectory_jlcm/Tables/Summary", paste0("optimal_ng_", ix, ".txt")),
    file.path(ix_root, "mimic/Tables/Summary", paste0("optimal_ng_", ix, ".txt"))
  )
  .ng_t1 <- suppressWarnings(as.integer(trimws(readLines(
    .ng_t1_paths[file.exists(.ng_t1_paths)][1L], warn = FALSE
  )[1L])))
  if (!is.finite(.ng_t1) || .ng_t1 < 2L) .ng_t1 <- 2L
  .m_t1 <- .asg_m$models[[paste0("m", .ng_t1)]]
  if (is.null(.m_t1)) stop("Table 1 找不到 primary JLCM m", .ng_t1, call. = FALSE)
  .pp_t1 <- as.data.frame(trajectory_unwrap_jointlcmm(.m_t1)$pprob)
  .id_t1 <- unique(.asg_m$model_data[, c("subject_id", "subject_id_num")])
  .id_t1$subject_id <- as.character(.id_t1$subject_id)
  .map_t1 <- merge(
    data.frame(subject_id_num = .pp_t1$subject_id_num, trajectory_class = .pp_t1$class),
    .id_t1, by = "subject_id_num"
  )
  .map_t1 <- .map_t1[!duplicated(.map_t1$subject_id), , drop = FALSE]
  both$subject_id <- as.character(both$subject_id)
  both <- merge(both, .map_t1[, c("subject_id", "trajectory_class")], by = "subject_id", all.x = TRUE)
  if (anyNA(both$trajectory_class))
    stop("Table 1: 部分分析集未能匹配轨迹类别", call. = FALSE)
  .cls_levels <- sort(unique(as.integer(both$trajectory_class)))
  both$trajectory_class <- factor(
    paste("Class", both$trajectory_class),
    levels = paste("Class", .cls_levels)
  )
  tbl1 <- both %>%
    dplyr::select(dplyr::all_of(c("trajectory_class", vars_ord))) %>%
    tbl_summary(
      by = trajectory_class,
      include = dplyr::all_of(vars_ord),
      label = label_list,
      type = type_list,
      statistic = list(
        all_continuous() ~ "{median} ({p25}, {p75})",
        all_categorical() ~ "{n} ({p}%)"
      ),
      digits = list(
        all_continuous() ~ 2,
        all_categorical() ~ c(0, 2)
      ),
      missing = "no"
    ) %>%
    add_overall(last = FALSE) %>%
    add_p(
      test = list(
        all_continuous() ~ "kruskal.test",
        all_categorical() ~ "chisq.test"
      ),
      pvalue_fun = function(x) {
        if (exists("fmt_pval", mode = "function")) fmt_pval(x) else style_pvalue(x, digits = 3)
      }
    ) %>%
    modify_header(
      label ~ "**Characteristic**",
      stat_0 ~ "**Overall**\nN = {N}",
      p.value ~ "**P value**"
    )
  .n_cls <- as.integer(table(both$trajectory_class))
  names(.n_cls) <- levels(both$trajectory_class)
  for (i in seq_along(.n_cls)) {
    stat_col <- paste0("stat_", i)
    tbl1 <- modify_header(
      tbl1,
      stats::as.formula(sprintf(
        "%s ~ \"**%s**\\nN = %s\"",
        stat_col, names(.n_cls)[[i]], format(.n_cls[[i]], big.mark = ",")
      ))
    )
  }
}

# 与 baseline_binary 同路径：as.data.frame(tbl) + section insert + guan-style
tbl_df <- as.data.frame(tbl1)
section_rows <- table1_section_insert_rows_from_gtsummary(tbl1, sec_use)
built <- table1_build_display_df(
  tbl_df,
  section_insert_rows = section_rows,
  gtsummary_tbl = tbl1,
  center_first_col_values = character(0)
)
.t1_title <- if (isTRUE(.has_eicu)) {
  "Table 1. Baseline characteristics of the derivation and validation cohorts"
} else {
  "Table 1. Baseline characteristics by trajectory class in the study cohort"
}
t1_path <- file.path(tab_out, paste0(.t1_title, ".xlsx"))
write_table1_xlsx_guan_style(
  tbl_df = tbl_df,
  filepath = t1_path,
  title = .t1_title,
  footnotes = c(
    if (isTRUE(.has_eicu)) table1_baseline_xlsx_footnotes(weighted = FALSE) else
      "Continuous variables are presented as median (interquartile range). Categorical variables are presented as count (percentage).",
    if (isTRUE(.has_eicu))
      "Aligned with fcimb-16-1871653 main-text Table 1 (Derivation = MIMIC-IV; Validation = eICU)."
    else
      "Single-database Table 1: Overall and trajectory classes; P value compares classes (Kruskal-Wallis or chi-squared). No external validation cohort.",
    sprintf(
      "Variables = baseline pool (categorical n=%s; continuous n=%s).",
      length(cat_vars), length(con_vars)
    ),
    "Section headers follow rows present in this table (Demographics, Vital Signs, Laboratory Tests, Comorbidities, Outcomes, Exposure).",
    "Continuous labels append units from the baseline dictionary (e.g. Age, years; Hematocrit, %).",
    "Dichotomous covariates show both No and Yes levels as n (%).",
    sprintf("Last section = Exposure (%s).", .lab(.wpr_col))
  ),
  prebuilt = built
)
cli::cli_alert_success(basename(t1_path))
cli::cli_alert_info(
  "小节: {paste(names(sec_use), collapse=' | ')}; level rows={length(built$level_row_idx)}"
)
} # end !only_s1s2 Table 1
if (!isTRUE(.only_s5)) {
# ═══════════════════════════════════════════════════════════════════════════
# S1 / S2：Included vs Excluded + SMD（列角色对齐 data sheet；行序对齐 Table 1）
# ═══════════════════════════════════════════════════════════════════════════
cli::cli_h1("Table S1/S2 Included vs Excluded")

.med_iqr_br <- function(x) {
  x <- as.numeric(x); x <- x[is.finite(x)]
  if (!length(x)) return("")
  # Table 1 / gtsummary 连续分位走 type=2；S1 必须同型，否则 Included IQR 与 Table 1 Overall 对不上
  q <- stats::quantile(x, c(0.25, 0.5, 0.75), names = FALSE, na.rm = TRUE, type = 2)
  .fmt_desc <- function(z) {
    if (exists("trajectory_fcimb_fmt_desc", mode = "function"))
      return(as.character(trajectory_fcimb_fmt_desc(z, digits = 2L)))
    if (requireNamespace("cards", quietly = TRUE))
      return(formatC(cards::round5(z, digits = 2L), format = "f", digits = 2L))
    formatC(z, format = "f", digits = 2L)
  }
  sprintf("%s [%s, %s]", .fmt_desc(q[2]), .fmt_desc(q[1]), .fmt_desc(q[3]))
}
.n_pct2 <- function(k, n) {
  if (!is.finite(n) || n <= 0) return("")
  # 与 Table 1 同口径：百分比 2 位小数（对齐 fcimb Table 1，如 10.54%）
  sprintf("%s (%.2f%%)", format(as.integer(k), big.mark = ",", scientific = FALSE), 100 * k / n)
}
.yes01 <- function(x) {
  if (is.logical(x)) return(as.integer(x))
  if (is.numeric(x) || is.integer(x)) return(as.integer(as.numeric(x) == 1))
  xc <- tolower(trimws(as.character(x)))
  as.integer(xc %in% c("1", "yes", "true"))
}
.gender_t1 <- function(x) {
  xc <- tolower(trimws(as.character(x)))
  out <- rep(NA_character_, length(xc))
  out[xc %in% c("f", "female")] <- "Female"
  out[xc %in% c("m", "male")] <- "Male"
  factor(out, levels = c("Female", "Male"))
}
.race_t1 <- function(x) {
  xc <- trimws(as.character(x))
  low <- tolower(xc)
  out <- rep(NA_character_, length(xc))
  out[low %in% c("asian")] <- "Asian"
  out[low %in% c("black", "black/african american", "african american")] <- "Black"
  out[low %in% c("hispanic", "hispanic/latino", "latino")] <- "Hispanic"
  out[low %in% c("other")] <- "Other"
  out[low %in% c("white", "caucasian")] <- "White"
  factor(out, levels = c("Asian", "Black", "Hispanic", "Other", "White"))
}
.resolve_col <- function(d, candidates) {
  hit <- candidates[candidates %in% names(d)]
  if (length(hit)) hit[[1L]] else NA_character_
}
.lab_with_unit <- function(v) {
  disp <- .lab(v)
  u_lab <- baseline_dictionary_unit_label_map(.root, v)[[v]]
  if (!is.null(u_lab) && nzchar(u_lab) && grepl(",", u_lab, fixed = TRUE)) {
    u <- sub("^[^,]*,\\s*", "", u_lab)
    if (nzchar(u) && !grepl(paste0(", ", u, "$"), disp) && !grepl(paste0(",", u, "$"), disp))
      return(paste0(disp, ", ", u))
  }
  disp
}
.build_incl_excl_smd <- function(db) {
  ck <- file.path(proj, "checkpoints/by_index", ix, db, "imputation.rds")
  if (!file.exists(ck))
    ck <- file.path(proj, "checkpoints/by_index", paste0("\u3010success\u3011", ix), db, "imputation.rds")
  imp <- readRDS(ck)
  raw <- as.data.frame(imp$ctx$data$raw, stringsAsFactors = FALSE)
  inc <- as.data.frame(imp$ctx$data$imputed, stringsAsFactors = FALSE)
  raw$subject_id <- as.character(raw$subject_id)
  inc$subject_id <- as.character(inc$subject_id)
  # eICU 插补表可能丢掉未入模的基线列（SIRS / T1DM / Liver cirrhosis / Hepatitis）。
  # Included 人数仍以插补分析集为准；缺列从 raw 按 subject_id 回填，禁止 Included 格留空。
  .miss_inc <- setdiff(names(raw), names(inc))
  if (length(.miss_inc)) {
    .idx_inc <- match(inc$subject_id, raw$subject_id)
    for (.v in .miss_inc) {
      inc[[.v]] <- raw[[.v]][.idx_inc]
    }
  }
  # 暴露列：优先 imputed，回填 raw（列名用 ix，兼容旧 WPR）
  .expo_src <- .resolve_col(inc, c(ix, "WPR"))
  if (!is.na(.expo_src)) {
    raw[[ix]] <- NA_real_
    raw[[ix]][match(inc$subject_id, raw$subject_id)] <- suppressWarnings(as.numeric(inc[[.expo_src]]))
  }
  if (!ix %in% names(raw) || all(is.na(raw[[ix]]))) {
    w0 <- .resolve_col(raw, c(ix, "WPR"))
    if (!is.na(w0)) raw[[ix]] <- suppressWarnings(as.numeric(raw[[w0]]))
  }
  # 列别名对齐 Table 1
  alias <- list(
    NeutrophilCount = c("NeutrophilCount", "Neutrophil_Count"),
    Lymphocytes = c("Lymphocytes", "Lymphocyte_Count"),
    CalciumTotal = c("CalciumTotal", "Calcium_Total"),
    AnionGap = c("AnionGap", "Anion_Gap"),
    PlateletCount = c("PlateletCount", "Platelet_Count"),
    BUN = c("BUN", "UreaNitrogen", "Urea_Nitrogen"),
    Heart_Failure = c("Heart_Failure", "CHF"),
    Malignant_Tumor = c("Malignant_Tumor", "Cancer"),
    Liver_cirrhosis = c("Liver_cirrhosis", "Liver_Cirrhosis"),
    Myocardial_Infarction = c("Myocardial_Infarction", "MI"),
    Acute_Renal_Failure = c("Acute_Renal_Failure", "AKI")
  )
  for (nm in names(alias)) {
    if (!nm %in% names(raw)) {
      src <- .resolve_col(raw, alias[[nm]])
      if (!is.na(src)) raw[[nm]] <- raw[[src]]
    }
  }
  # 仅 imputed 有的衍生列（PLR/Ponderal 等）回填到 Included 行
  for (v in unique(c("PLR", "Ponderal", "BUN", ix, "WPR"))) {
    if (!v %in% names(inc)) next
    if (!v %in% names(raw)) raw[[v]] <- NA_real_
    idx <- match(inc$subject_id, raw$subject_id)
    ok <- !is.na(idx)
    raw[[v]][idx[ok]] <- suppressWarnings(as.numeric(inc[[v]][ok]))
  }

  # P1-2：Included 必须以 Table 1 同源（imputed complete #1）为权威；
  # Excluded 仍用 raw（从未进分析集、无插补行）。禁止 Included 再算 raw 造成 Neut 8.34/8.41 等漂移。
  for (nm in names(alias)) {
    if (!nm %in% names(inc)) {
      src <- .resolve_col(inc, alias[[nm]])
      if (!is.na(src)) inc[[nm]] <- inc[[src]]
    }
  }
  raw$.group <- factor(
    ifelse(raw$subject_id %in% inc$subject_id, "Included", "Excluded"),
    levels = c("Excluded", "Included")
  )
  .prep_demo <- function(d) {
    for (v in intersect(c("Marital_Status", "Language", "Gender", "Race"), names(d))) {
      xv <- trimws(as.character(d[[v]]))
      xv[!nzchar(xv) | is.na(d[[v]])] <- "Unknown"
      d[[v]] <- xv
    }
    if ("Gender" %in% names(d)) d$Gender_f <- .gender_t1(d$Gender)
    if ("Race" %in% names(d)) d$Race_f <- .race_t1(d$Race)
    if ("SIRS" %in% names(d)) {
      d$SIRS_f <- factor(as.character(d$SIRS), levels = as.character(0:4))
    }
    .dich <- c(
      "Hypertension", "Diabetes", "T1DM", "T2DM", "Heart_Failure",
      "Myocardial_Infarction", "Stroke", "CKD", "Acute_Renal_Failure",
      "Malignant_Tumor", "Hyperlipidemia", "Liver_cirrhosis", "Hepatitis",
      "Pneumonia", "CRRT", "Ventilation"
    )
    for (v in .dich) {
      if (v %in% names(d)) {
        d[[v]] <- factor(
          ifelse(.yes01(d[[v]]) == 1L, "Yes", "No"),
          levels = c("No", "Yes")
        )
      }
    }
    # 结局可能是 0/1 或 Survivor/Non-survivor 标签；须用 .event01 而非 .yes01
    ev_col <- intersect(c("survival_28d", "fustatus", "event28", "Mortality_28d"), names(d))
    ev <- if (length(ev_col)) d[[ev_col[[1L]]]] else rep(NA, nrow(d))
    d$Mortality_28d <- factor(
      ifelse(.event01(ev) == 1L, "Yes", "No"),
      levels = c("No", "Yes")
    )
    d
  }
  raw <- .prep_demo(raw)
  inc <- .prep_demo(inc)

  n_ex <- sum(raw$.group == "Excluded")
  n_in <- nrow(inc)
  g_ex <- raw[raw$.group == "Excluded", , drop = FALSE]
  g_in <- inc

  rows <- list()
  level_idx <- integer(0)
  section_names <- character(0)
  add <- function(item, ex = "", inc = "", smd = "", level = FALSE) {
    rows[[length(rows) + 1L]] <<- c(item, ex, inc, smd)
    if (isTRUE(level)) level_idx <<- c(level_idx, length(rows))
  }
  add_sec <- function(lab) {
    section_names <<- c(section_names, lab)
    add(lab, "", "", "")
  }
  add_cont <- function(var, lab = NULL) {
    if (!var %in% names(raw)) return(invisible(NULL))
    if (is.null(lab)) lab <- .lab_with_unit(var)
    smd <- pv2_smd_continuous(g_ex[[var]], g_in[[var]])
    add(lab, .med_iqr_br(g_ex[[var]]), .med_iqr_br(g_in[[var]]), pv2_fmt_smd(abs(smd)))
  }
  add_cat <- function(var, lab, levels, smd_on = levels[[1L]], data_var = var) {
    if (!data_var %in% names(raw)) return(invisible(NULL))
    add(lab, "", "", "")
    for (lv in levels) {
      k0 <- sum(as.character(g_ex[[data_var]]) == lv, na.rm = TRUE)
      n0 <- sum(!is.na(g_ex[[data_var]]))
      k1 <- sum(as.character(g_in[[data_var]]) == lv, na.rm = TRUE)
      n1 <- sum(!is.na(g_in[[data_var]]))
      smd <- if (identical(lv, smd_on)) {
        pv2_fmt_smd(abs(pv2_smd_binary(g_ex[[data_var]], g_in[[data_var]], lv)))
      } else ""
      add(lv, .n_pct2(k0, n0), .n_pct2(k1, n1), smd, level = TRUE)
    }
  }
  add_ny <- function(var, lab = NULL) {
    if (!var %in% names(raw)) return(invisible(NULL))
    if (is.null(lab)) lab <- .lab(var)
    add_cat(var, lab, c("No", "Yes"), smd_on = "Yes")
  }

  # —— 行序：AHF Sodium 锁定 S1/S2 变量集；其它指标仍跟本库 baseline 名单 ——
  .cat_s <- trimws(readLines(file.path(ix_root, db, "step08_baseline_binary/categorical_vars.txt"), warn = FALSE))
  .con_s <- trimws(readLines(file.path(ix_root, db, "step08_baseline_binary/continuous_vars.txt"), warn = FALSE))
  .drop_s <- unique(c(
    "survival_28d", "survival_time_28d", "surv_event", "surv_time", ix,
    "hosp_day", "icu_los_day", "hosp_los_day", "icu_day", "ICU_LOS", "Hospital_LOS"
  ))
  .present <- function(v) v %in% names(raw) | v %in% names(inc)
  if (identical(ix, "Sodium")) {
    # eICU categorical_vars 会漏 SIRS / T1DM / 肝硬化 / 肝炎；Included 列已从 raw 回填。
    # 锁定交付行集：BMI、血红蛋白、SIRS、PLR、Ponderal，以及实验室段 Sodium。
    # 禁止把 hosp_los_day、Marital、Language、全库实验室全集扩进 S1/S2。
    .ahf_con <- c(
      "Age", "Weight", "Height", "BMI",
      "HR", "PP", "RR", "SpO2", "Temperature", "NBPS", "NBPD", "NBPM",
      "RBC", "Hemoglobin", "Hematocrit", "NeutrophilCount", "Lymphocytes", "RDW",
      "BUN", "Creatinine", "Sodium", "Potassium", "Chloride", "CalciumTotal",
      "AnionGap", "Glucose", "APSIII", "OASIS", "SOFA", "CHARLSON", "PLR", "Ponderal"
    )
    .ahf_cat <- c(
      "Gender", "Race", "SIRS",
      "Hypertension", "Diabetes", "T1DM", "T2DM", "Myocardial_Infarction", "Stroke",
      "CKD", "Acute_Renal_Failure", "Malignant_Tumor", "Hyperlipidemia",
      "Liver_cirrhosis", "Hepatitis", "Pneumonia", "CRRT", "Ventilation"
    )
    .con_s <- .ahf_con[vapply(.ahf_con, .present, logical(1))]
    .cat_s <- .ahf_cat[vapply(.ahf_cat, .present, logical(1))]
  } else {
    .cat_s <- setdiff(.cat_s[vapply(.cat_s, .present, logical(1))], .drop_s)
    .con_s <- setdiff(.con_s[vapply(.con_s, .present, logical(1))], .drop_s)
  }
  .sec_def <- .default_table1_sections()
  .sec_s <- list(
    "Demographics" = intersect(.sec_def[["Demographics"]], c(.cat_s, .con_s)),
    "Vital Signs" = intersect(.sec_def[["Vital Signs"]], c(.cat_s, .con_s)),
    "Laboratory Tests" = intersect(.sec_def[["Laboratory Tests"]], c(.cat_s, .con_s)),
    "Clinical Scores" = intersect(c(.sec_def[["Clinical Scores"]], "PLR", "Ponderal"), c(.cat_s, .con_s)),
    "Comorbidities" = intersect(.sec_def[["Comorbidities"]], c(.cat_s, .con_s)),
    "Interventions and Hospital Course" = intersect(
      .sec_def[["Interventions and Hospital Course"]], c(.cat_s, .con_s)
    )
  )
  .assigned_s <- unique(unlist(.sec_s, use.names = FALSE))
  .rest_s <- setdiff(c(.cat_s, .con_s), .assigned_s)
  if (length(.rest_s) && !identical(ix, "Sodium")) {
    .sec_s[["Other clinical variables"]] <- .rest_s
  }
  .sec_s <- .sec_s[vapply(.sec_s, length, 1L) > 0L]
  .is_dich <- function(var) {
    vals <- unique(tolower(trimws(as.character(c(g_ex[[var]], g_in[[var]])))))
    vals <- vals[!is.na(vals) & nzchar(vals)]
    length(vals) > 0L && all(vals %in% c("yes", "no", "0", "1", "true", "false"))
  }
  for (sec in names(.sec_s)) {
    add_sec(sec)
    for (v in .sec_s[[sec]]) {
      if (identical(v, "Gender")) {
        add_cat("Gender", "Gender", c("Female", "Male"), smd_on = "Female", data_var = "Gender_f")
      } else if (identical(v, "Race")) {
        add_cat("Race", "Race", c("Asian", "Black", "Hispanic", "Other", "White"),
                smd_on = "White", data_var = "Race_f")
      } else if (identical(v, "SIRS") && "SIRS_f" %in% names(raw)) {
        add_cat("SIRS", .lab_with_unit("SIRS"), as.character(0:4), smd_on = "0", data_var = "SIRS_f")
      } else if (v %in% .con_s) {
        add_cont(v)
      } else if (.is_dich(v)) {
        add_ny(v)
      } else {
        lv <- unique(c(as.character(g_ex[[v]]), as.character(g_in[[v]])))
        lv <- lv[!is.na(lv) & nzchar(lv)]
        lv <- sort(lv)
        lv <- c(setdiff(lv, "Unknown"), intersect(lv, "Unknown"))
        if (length(lv)) add_cat(v, .lab(v), lv, smd_on = lv[[1L]])
      }
    }
  }
  add_sec("Outcomes")
  add_ny("Mortality_28d", "28-day in-hospital mortality")
  add_sec("Exposure")
  add_cont(ix, ix)

  body <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(body) <- c(
    "Items",
    sprintf("Excluded (n=%s)", format(n_ex, big.mark = ",", scientific = FALSE)),
    sprintf("Included (n=%s)", format(n_in, big.mark = ",", scientific = FALSE)),
    "SMD"
  )
  list(
    body = body,
    level_row_idx = level_idx,
    section_titles = section_names,
    n_ex = n_ex,
    n_in = n_in
  )
}

.s1 <- .build_incl_excl_smd("mimic")
.write_one(
  .s1$body,
  .sn_path("incl", paste0("Included vs excluded baseline comparison in the ", .sn$cohort)),
  .sn_title("incl", paste0("Included vs excluded baseline comparison in the ", .sn$cohort)),
  footnotes = c(
    sprintf("Columns follow included-vs-excluded layout (Excluded | Included | SMD); delivery id Table %s.", .sn$incl),
    "Section headers follow the baseline layout. Table 1 uses the dual-database intersection; this table keeps the locked included-versus-excluded variable set, including SIRS and the listed comorbidities.",
    sprintf(
      "MIMIC-IV %s: Excluded n=%s (raw pre-filter); Included n=%s = Table 1 analytic set (MICE complete dataset #1).",
      .sn$cohort, .s1$n_ex, .s1$n_in
    ),
    "Included column is the single authoritative baseline snapshot shared with Table 1; Excluded remains unimputed raw.",
    "Continuous summaries use the same type-2 quartile rule and round-half-up 2-decimal display as Table 1 (gtsummary median and IQR).",
    sprintf("If the Excluded %s cell is blank, the index was computed only on the included analysis cohort.", ix),
    "Continuous: median [IQR]. Categorical: n (%). SMD = absolute standardized mean difference (on the first listed level for multi-level variables; Yes for dichotomous)."
  ),
  section_titles = .s1$section_titles,
  level_row_idx = .s1$level_row_idx
)

if (isTRUE(.has_eicu)) {
  .s2 <- .build_incl_excl_smd("eicu")
  .write_one(
    .s2$body,
    file.path(tab_out, "Table S2. Included vs excluded baseline comparison in the validation cohort.xlsx"),
    "Table S2. Included vs excluded baseline comparison in the validation cohort",
    footnotes = c(
      "Columns follow fcimb data sheet Table S2 (Excluded | Included | SMD).",
      "Section headers follow the baseline layout. Table 1 uses the dual-database intersection; this table keeps the locked included-versus-excluded variable set, including SIRS and the listed comorbidities.",
      sprintf(
        "Validation (eICU): Excluded n=%s (raw pre-filter); Included n=%s = Table 1 analytic set (MICE complete dataset #1).",
        .s2$n_ex, .s2$n_in
      ),
      "Included column is the single authoritative baseline snapshot shared with Table 1; Excluded remains unimputed raw.",
      "Continuous: median [IQR]. Categorical: n (%). SMD = absolute standardized mean difference (on the first listed level for multi-level variables; Yes for dichotomous)."
    ),
    section_titles = .s2$section_titles,
    level_row_idx = .s2$level_row_idx
  )
} else {
  cli::cli_alert_info("mimic-only：跳过 Table S2（validation included vs excluded）")
}

if (isTRUE(.only_s1s2)) {
  cli::cli_alert_success("S1/S2 已按 Table1 同源（imputed complete #1）重建")
  print(list.files(tab_out, pattern = "^Table S[12]\\."))
  quit(save = "no", status = 0L)
}

# ═══════════════════════════════════════════════════════════════════════════
# S3–S6：对齐 data sheet 单行表头
#   S3/S4 = 发现集 JLCM ng=1..5
#   S5/S6 = 外验：发现集参数 predictClass（非独立重拟合；LL/BIC 记 —）
# ═══════════════════════════════════════════════════════════════════════════
cli::cli_h1("Table S3–S6 (data-sheet layout)")

.jlcm_models_load <- function(path) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  list(models = e$models_list_with_cov, model_data = e$model_data_final)
}
.fmt_ll <- function(x) {
  x <- suppressWarnings(as.numeric(x)[1L])
  if (!is.finite(x)) return("\u2014")
  if (abs(x - round(x)) < 1e-6) as.character(as.integer(round(x))) else sprintf("%.1f", x)
}
.fmt_bic <- function(x) {
  x <- suppressWarnings(as.numeric(x)[1L])
  if (!is.finite(x)) return("\u2014")
  sprintf("%.1f", x)
}
.jlcm_sheet_s3 <- function(models_list, max_ng = 5L) {
  body <- trajectory_build_table2_from_models(models_list, max_classes = max_ng)
  body <- body[as.integer(body[["No. of classes"]]) <= max_ng, , drop = FALSE]
  out <- data.frame(
    `No. of classes` = body[["No. of classes"]],
    `Log likelihood` = vapply(body[["Log likelihood"]], function(z) {
      # body 已是字符串；保持
      as.character(z)
    }, character(1)),
    BIC = body[["BIC"]],
    Entropy = body[["Entropy"]],
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  # 文献单元格更接近裸数字：重取模型写 LL/BIC
  for (k in seq_len(max_ng)) out[[paste0("Class ", k)]] <- ""
  for (i in seq_len(nrow(out))) {
    ng <- as.integer(out[["No. of classes"]][i])
    m <- trajectory_unwrap_jointlcmm(models_list[[paste0("m", ng)]])
    out[["Log likelihood"]][i] <- .fmt_ll(m$loglik)
    out[["BIC"]][i] <- .fmt_bic(m$BIC)
    out[["Entropy"]][i] <- sprintf("%.3f", trajectory_jlcm_entropy(m))
    props <- trajectory_jlcm_class_props_pct(m, max_classes = max_ng)
    for (k in seq_len(max_ng)) {
      pk <- props[k]
      out[[paste0("Class ", k)]][i] <- if (nzchar(pk)) pk else ""
    }
  }
  out
}
.jlcm_sheet_s4 <- function(models_list, max_ng = 5L) {
  rows <- list()
  for (ng in seq_len(max_ng)) {
    nm <- paste0("m", ng)
    if (!nm %in% names(models_list)) next
    m <- trajectory_unwrap_jointlcmm(models_list[[nm]])
    pp <- as.data.frame(m$pprob)
    py <- grep("^probYT", names(pp), value = TRUE)
    if (!length(py)) py <- grep("^prob", names(pp), value = TRUE)
    probs <- as.matrix(pp[, py, drop = FALSE])
    cls <- as.integer(pp$class)
    row <- data.frame(`No. of classes` = ng, check.names = FALSE, stringsAsFactors = FALSE)
    for (k in seq_len(max_ng)) {
      if (k > ng) {
        row[[paste0("Class ", k)]] <- ""
      } else {
        idx <- which(cls == k)
        row[[paste0("Class ", k)]] <- if (!length(idx) || k > ncol(probs)) ""
        else sprintf("%.3f", mean(probs[idx, k], na.rm = TRUE))
      }
    }
    rows[[length(rows) + 1L]] <- row
  }
  dplyr::bind_rows(rows)
}

# —— S3 / S4 发现集 ——
.mim <- .jlcm_models_load(
  file.path(ix_root, "mimic/step14_trajectory_jlcm/Data", paste0("D01_jlcm_", ix, "_models.RData"))
)
.opt_ng_paths <- c(
  file.path(ix_root, "mimic/step14_trajectory_jlcm/Tables/Summary", paste0("optimal_ng_", ix, ".txt")),
  file.path(ix_root, "mimic/Tables/Summary", paste0("optimal_ng_", ix, ".txt"))
)
.opt_ng <- suppressWarnings(as.integer(trimws(readLines(
  .opt_ng_paths[file.exists(.opt_ng_paths)][1L], warn = FALSE
)[1L])))
if (!is.finite(.opt_ng) || .opt_ng < 2L) .opt_ng <- 4L
.ng_fit <- max(suppressWarnings(as.integer(gsub("^m", "", names(.mim$models)))), na.rm = TRUE)
if (!is.finite(.ng_fit) || .ng_fit < 2L) .ng_fit <- max(5L, .opt_ng)
s3 <- .jlcm_sheet_s3(.mim$models, .ng_fit)
.write_one(
  s3,
  .sn_path("metrics", paste0("Model fit metrics for determining the optimal number of classes in the ", .sn$cohort)),
  .sn_title("metrics", paste0("Model fit metrics for determining the optimal number of classes in the ", .sn$cohort)),
  footnotes = c(
    sprintf(
      "Layout: No. of classes | Log likelihood | BIC | Entropy | Class proportions (delivery id Table %s).",
      .sn$metrics
    ),
    if (identical(ix, "eGFR") && identical(as.integer(.opt_ng), 2L)) {
      paste0(
        "Class columns = proportion of people (%). Primary solution: ng = 2, locked to match the Sodium class count for dual-index and joint analyses. ",
        "Engine auto ranking used entropy >= 0.3 and smallest class >= 5%, then lowest BIC. ",
        "Under that auto rule, ng = 2 (BIC 9,082.5; entropy 0.808; smallest class 18.27%) and ng = 3 (BIC 8,822.8; entropy 0.767; smallest class 10.50%) both qualified, and ng = 3 had the lower BIC. ",
        "The dual-index lock kept ng = 2. ng = 4 entropy 0.804 but smallest class 1.53% < 5%. Higher-ng grids remain disclosed."
      )
    } else if (identical(ix, "Sodium") && identical(as.integer(.opt_ng), 2L)) {
      paste0(
        "Class columns = proportion of people (%). Primary solution: ng = 2. ",
        "Among solutions with ng >= 2, every candidate had a smallest class below 5% (ng = 2 smallest class 1.47%). ",
        "The lock therefore used the lowest BIC among converged solutions with ng >= 2: ng = 2 (BIC 257,826.0; entropy 0.921). ",
        "Solutions with smallest class <5% remain disclosed."
      )
    } else {
      sprintf(
        "Class columns = proportion of people (%%). Primary solution: ng = %s (selected by BIC among high-entropy solutions %s; min-class <5%% disclosed).",
        .opt_ng, .sn$dual_note
      )
    }
  )
)

s4 <- .jlcm_sheet_s4(.mim$models, .ng_fit)
.write_one(
  s4,
  .sn_path("post", paste0("Mean posterior probabilities for candidate latent class solutions in the ", .sn$cohort)),
  .sn_title("post", paste0("Mean posterior probabilities for candidate latent class solutions in the ", .sn$cohort)),
  footnotes = c(
    sprintf("Mean posterior probability by assigned class (delivery id Table %s).", .sn$post),
    paste0("Cells = mean posterior probability of the assigned class among individuals allocated to that class. Primary ng=", .opt_ng, " (same rule as Table ", .sn$metrics, ").")
  )
)

# —— S5 / S6 外验：对各 ng 发现模型 predictClass ——
if (!isTRUE(.has_eicu)) {
  cli::cli_alert_info("mimic-only：跳过 Table S5/S6（validation JLCM transfer）")
} else {
cli::cli_alert_info("S5/S6: predictClass on eICU for ng=1..5")
suppressPackageStartupMessages({
  library(lcmm)
  library(splines)
  library(survival)
})
.ext_ck <- file.path(proj, "checkpoints/by_index", ix, "eicu", "trajectory_lcmm_external_validate.rds")
if (!file.exists(.ext_ck))
  stop("缺少 eICU external_validate checkpoint: ", .ext_ck)
.ext <- readRDS(.ext_ck)
.idx_wide <- {
  p12 <- file.path(proj, "data/eicu", paste0("12_", ix, ".RData"))
  if (!file.exists(p12)) p12 <- file.path(proj, "Data/eicu", paste0("12_", ix, ".RData"))
  ee <- new.env(parent = emptyenv()); load(p12, envir = ee); ee$index_df
}
.tlcev_wide_to_long <- function(index_df, id_col, Index, time_end = 28L) {
  day_cols <- paste0(Index, "_", seq_len(time_end))
  day_cols <- day_cols[day_cols %in% names(index_df)]
  if (!length(day_cols)) stop("宽表无日列 ", Index, "_*")
  wide <- as.data.frame(index_df[, c(id_col, day_cols), drop = FALSE], stringsAsFactors = FALSE)
  long <- data.table::melt(
    data.table::as.data.table(wide),
    id.vars = id_col,
    measure.vars = day_cols,
    variable.name = "day_lab",
    value.name = "Value"
  )
  long <- as.data.frame(long)
  long$time_day <- as.integer(sub(paste0("^", Index, "_"), "", as.character(long$day_lab)))
  long <- long[is.finite(as.numeric(long$Value)), , drop = FALSE]
  long
}
.id_col <- "subject_id"
.base_imp <- .ext$ctx$data$imputed %||% .ext$ctx$data$cleaned
.s5_rows <- list(); .s6_rows <- list()
for (ng in 1:5) {
  # ng=1：单类无需 predictClass
  if (identical(as.integer(ng), 1L)) {
    n_val <- length(unique(as.character(.idx_wide[[.id_col]])))
    row5 <- data.frame(
      `No. of classes` = 1L,
      Entropy = "1.000", `Class 1` = "100.00", `Class 2` = "", `Class 3` = "",
      `Class 4` = "", `Class 5` = "",
      check.names = FALSE, stringsAsFactors = FALSE
    )
    row6 <- data.frame(
      `No. of classes` = 1L, `Class 1` = "1.000", `Class 2` = "", `Class 3` = "",
      `Class 4` = "", `Class 5` = "",
      check.names = FALSE, stringsAsFactors = FALSE
    )
    .s5_rows[[length(.s5_rows) + 1L]] <- row5
    .s6_rows[[length(.s6_rows) + 1L]] <- row6
    cli::cli_alert_success("ng=1: n={n_val}, entropy=1 (single class)")
    next
  }
  m <- trajectory_unwrap_jointlcmm(.mim$models[[paste0("m", ng)]])
  nm <- m$Names
  y_col <- as.character(nm$Yname %||% "scr_std")[1L]
  subj_col <- as.character(nm$ID %||% "subject_id_num")[1L]
  x_need <- as.character(nm$Xnames2 %||% character(0))
  t_surv <- as.character(nm$Tnames %||% c("surv_time", "surv_event"))
  long <- .tlcev_wide_to_long(.idx_wide, .id_col, ix, 28L)
  id_chr <- as.character(long[[.id_col]])
  id_levels <- unique(id_chr)
  newdata <- data.frame(
    time_day = as.numeric(long$time_day),
    stringsAsFactors = FALSE
  )
  newdata[[y_col]] <- as.numeric(long$Value)
  newdata[[subj_col]] <- as.integer(match(id_chr, id_levels))
  newdata[[.id_col]] <- id_chr
  cov_need <- unique(c(setdiff(x_need, "time_day"), t_surv))
  if (!is.null(.base_imp) && .id_col %in% names(.base_imp)) {
    keep <- intersect(c(.id_col, cov_need), names(.base_imp))
    b1 <- unique(.base_imp[, keep, drop = FALSE])
    if (!"surv_time" %in% names(b1) && "survival_time_28d" %in% names(.base_imp)) {
      b1$surv_time <- pmin(as.numeric(.base_imp$survival_time_28d[match(b1[[.id_col]], .base_imp[[.id_col]])]), 28)
    }
    if (!"surv_event" %in% names(b1) && "survival_28d" %in% names(.base_imp)) {
      b1$surv_event <- as.integer(as.character(.base_imp$survival_28d[match(b1[[.id_col]], .base_imp[[.id_col]])]) %in% c("1", "Yes"))
    }
    newdata <- merge(newdata, b1, by = .id_col, all.x = TRUE)
  }
  mdata <- .mim$model_data
  for (cv in setdiff(x_need, "time_day")) {
    if (!cv %in% names(newdata) || all(!is.finite(as.numeric(newdata[[cv]])))) {
      if (cv %in% names(mdata) && is.numeric(mdata[[cv]]))
        newdata[[cv]] <- stats::median(as.numeric(mdata[[cv]]), na.rm = TRUE)
    } else {
      v <- as.numeric(newdata[[cv]])
      if (any(!is.finite(v)) && cv %in% names(mdata) && is.numeric(mdata[[cv]])) {
        v[!is.finite(v)] <- stats::median(as.numeric(mdata[[cv]]), na.rm = TRUE)
        newdata[[cv]] <- v
      }
    }
  }
  newdata[[subj_col]] <- as.integer(newdata[[subj_col]])
  .pc_call <- list(model = m, newdata = newdata, subject = subj_col, var.time = "time_day")
  .pc_args <- names(formals(lcmm::predictClass))
  .pc_call <- .pc_call[names(.pc_call) %in% c("model", "newdata", intersect(c("subject", "var.time"), .pc_args))]
  pred <- tryCatch(do.call(lcmm::predictClass, .pc_call), error = function(err) {
    cli::cli_alert_danger("predictClass ng={ng} 失败: {conditionMessage(err)}")
    NULL
  })
  if (is.null(pred)) {
    row5 <- data.frame(`No. of classes` = ng, Entropy = "\u2014",
                       check.names = FALSE, stringsAsFactors = FALSE)
    row6 <- data.frame(`No. of classes` = ng, check.names = FALSE, stringsAsFactors = FALSE)
    for (k in 1:5) {
      row5[[paste0("Class ", k)]] <- ""
      row6[[paste0("Class ", k)]] <- ""
    }
    .s5_rows[[length(.s5_rows) + 1L]] <- row5
    .s6_rows[[length(.s6_rows) + 1L]] <- row6
    next
  }
  pred <- as.data.frame(pred)
  if (!is.null(pred[["subject_id_num"]])) {
    pred[[.id_col]] <- id_levels[as.integer(pred[["subject_id_num"]])]
  }
  pred <- pred[!duplicated(pred[[.id_col]]), , drop = FALSE]
  cls <- as.integer(pred[["class"]] %||% pred[["class.pred"]])
  py <- grep("^probYT", names(pred), value = TRUE)
  if (!length(py)) py <- grep("^prob", names(pred), value = TRUE)
  P <- as.matrix(pred[, py, drop = FALSE])
  # Entropy（外验后验）
  ent <- if (ng <= 1L) 1 else {
    Pp <- pmax(P, .Machine$double.eps)
    round(1 - (-sum(Pp * log(Pp), na.rm = TRUE) / (nrow(Pp) * log(ng))), 6)
  }
  tab <- table(factor(cls, levels = seq_len(ng)))
  props <- as.numeric(100 * prop.table(tab))
  row5 <- data.frame(
    `No. of classes` = ng,
    Entropy = sprintf("%.3f", ent),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
  row6 <- data.frame(`No. of classes` = ng, check.names = FALSE, stringsAsFactors = FALSE)
  for (k in 1:5) {
    row5[[paste0("Class ", k)]] <- if (k <= ng) sprintf("%.2f", props[k]) else ""
    if (k > ng || !ncol(P) || k > ncol(P)) {
      row6[[paste0("Class ", k)]] <- ""
    } else {
      idx <- which(cls == k)
      row6[[paste0("Class ", k)]] <- if (!length(idx)) "" else sprintf("%.3f", mean(P[idx, k], na.rm = TRUE))
    }
  }
  .s5_rows[[length(.s5_rows) + 1L]] <- row5
  .s6_rows[[length(.s6_rows) + 1L]] <- row6
  cli::cli_alert_success("ng={ng}: n={nrow(pred)}, entropy={ent}")
}
s5 <- dplyr::bind_rows(.s5_rows)
s6 <- dplyr::bind_rows(.s6_rows)
# 清旧文件名
old_s5 <- list.files(tab_out, pattern = "^Table S5\\.", full.names = TRUE)
old_s6 <- list.files(tab_out, pattern = "^Table S6\\.", full.names = TRUE)
unlink(c(old_s5, old_s6))
.write_one(
  s5,
  file.path(tab_out, "Table S5. Model fit metrics for determining the optimal number of classes in the validation cohort.xlsx"),
  "Table S5. Model fit metrics for determining the optimal number of classes in the validation cohort",
  footnotes = c(
    "Entropy and Class 1–5 = transferred posterior entropy and class percentages (%) on the validation cohort."
  )
)
.write_one(
  s6,
  file.path(tab_out, "Table S6. Mean posterior probabilities for candidate latent class solutions in the validation cohort.xlsx"),
  "Table S6. Mean posterior probabilities for candidate latent class solutions in the validation cohort",
  footnotes = c(
    "Layout aligned with fcimb data sheet Table S6.",
    "Cells = mean predictClass posterior probability of the assigned class (discovery parameters applied to eICU).",
    "Not from an independently re-fitted validation JLCM."
  )
)
} # end .has_eicu S5/S6

# ═══════════════════════════════════════════════════════════════════════════
# S7 / S8 时依 HR
# ═══════════════════════════════════════════════════════════════════════════
cli::cli_h1("Table S7/S8")
.pw_csv <- function(db) {
  cands <- c(
    file.path(ix_root, db, "Tables/Table_Piecewise_Cox_By_Class.csv"),
    file.path(ix_root, db, "Tables/_archive/Table_Piecewise_Cox_By_Class.csv"),
    file.path(ix_root, db, "step20_trajectory_piecewise_cox/Tables/Table_Piecewise_Cox_By_Class.csv")
  )
  hit <- cands[file.exists(cands)]
  if (!length(hit)) stop("缺少 Piecewise Cox By Class CSV: ", db)
  hit[[1L]]
}
hr_m <- utils::read.csv(.pw_csv("mimic"), stringsAsFactors = FALSE, check.names = FALSE)
cut_v <- as.integer(hr_m$cut[1])
ref_v <- as.integer(hr_m$ref_class[1])
lab_early <- sprintf("(0,%s]", cut_v)
lab_late <- sprintf("(%s,28]", cut_v)
s7 <- data.frame(
  `Trajectory class` = hr_m$class_label,
  check.names = FALSE, stringsAsFactors = FALSE
)
.reformat_hr_cell <- function(x) {
  x <- as.character(x)
  vapply(x, function(one) {
    if (!nzchar(one) || grepl("Reference|^1$|^1\\.0+$|^NE", one)) return("1 (Reference)")
    nums <- suppressWarnings(as.numeric(unlist(regmatches(
      one, gregexpr("-?[0-9]+\\.?[0-9]*", one)
    ))))
    if (length(nums) >= 3L && all(is.finite(nums[1:3]))) .fmt_hr(nums[1], nums[2], nums[3]) else one
  }, character(1), USE.NAMES = FALSE)
}
s7[[lab_early]] <- .reformat_hr_cell(hr_m[[lab_early]])
s7[[lab_late]] <- .reformat_hr_cell(hr_m[[lab_late]])
.ref7 <- data.frame(
  `Trajectory class` = paste0("Class ", ref_v, " (Reference)"),
  check.names = FALSE, stringsAsFactors = FALSE
)
.ref7[[lab_early]] <- "1 (Reference)"
.ref7[[lab_late]] <- "1 (Reference)"
s7 <- rbind(.ref7, s7)
# 双行表头：Groups | HR (95% CI) spanning
.h1 <- c("Trajectory class", "HR (95% CI)", "HR (95% CI)")
.h2 <- c("", lab_early, lab_late)
.sci_xlsx_double_header_booktabs(
  filepath = .sn_path("hr", paste0("Time-dependent HR for trajectory classes in the ", .sn$cohort)),
  title = .sn_title("hr", paste0("Time-dependent HR for trajectory classes in the ", .sn$cohort)),
  df_body = s7,
  h1 = .h1, h2 = .h2,
  footnotes = c(
    sprintf("Unadjusted piecewise Cox; cut locked at %s days; reference = Class %s; outcome = admission-anchored 28-day in-hospital mortality.", cut_v, ref_v),
    "Class contrasts in this table are unadjusted. Adjusted class-mortality Cox uses the locked covariate set.",
    sprintf("Study cohort n = %s.", format(nrow(.m), big.mark = ","))
  )
)
cli::cli_alert_success(paste0("Table ", .sn$hr))

# S8 rebuild eICU（assignment CSV 为唯一外验类别来源；禁止未定义 asg）
if (!isTRUE(.has_eicu)) {
  cli::cli_alert_info("mimic-only：跳过 Table S8（validation time-dependent HR）")
} else {
.asg_cands <- c(
  file.path(ix_root, "eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM", paste0("Table_LCMM_Assignment_External_", ix, ".csv")),
  file.path(ix_root, "eicu/step15_trajectory_lcmm_external_validate/Tables/LCMM", paste0("Table_LCMM_Assignment_External_", ix, ".csv")),
  file.path(ix_root, "eicu/step14_trajectory_lcmm_external_validate/Tables/LCMM", paste0("Table_LCMM_Assignment_External_", ix, ".csv"))
)
.asg_cands <- .asg_cands[file.exists(.asg_cands)]
.asg_path <- if (!length(.asg_cands)) {
  NA_character_
} else if (is.finite(.opt_ng)) {
  .sc <- vapply(.asg_cands, function(f) {
    a <- tryCatch(utils::read.csv(f, stringsAsFactors = FALSE), error = function(e) NULL)
    if (is.null(a) || !"trajectory_class" %in% names(a)) return(-Inf)
    mx <- suppressWarnings(max(as.integer(a$trajectory_class), na.rm = TRUE))
    base <- as.numeric(file.mtime(f))
    if (is.finite(mx) && identical(as.integer(mx), as.integer(.opt_ng))) base + 1e12 else base
  }, numeric(1))
  .asg_cands[[which.max(.sc)]]
} else {
  .asg_cands[[1L]]
}
if (is.na(.asg_path) || !nzchar(.asg_path))
  stop("S8: 缺少 eICU LCMM assignment CSV", call. = FALSE)
asg <- utils::read.csv(.asg_path, stringsAsFactors = FALSE)
asg$subject_id <- as.character(asg$subject_id)
asg <- asg[is.finite(asg$trajectory_class), , drop = FALSE]
.e2 <- merge(.e, asg[, c("subject_id", "trajectory_class")], by = "subject_id")
.e2$event <- .event01(.e2$survival_28d)
.e2$time <- if ("survival_time_28d" %in% names(.e2))
  pmin(as.numeric(.e2$survival_time_28d), 28) else 28
.e2 <- .e2[is.finite(.e2$time) & .e2$time > 0 & !is.na(.e2$trajectory_class), ]
.e2$class <- factor(.e2$trajectory_class)
.e2$class <- stats::relevel(.e2$class, ref = as.character(ref_v))
d1 <- .e2
d1$event1 <- as.integer(d1$event == 1L & d1$time <= cut_v)
d1$time1 <- pmin(d1$time, cut_v)
d2 <- .e2[.e2$time > cut_v, ]
d2$event2 <- d2$event
d2$time2 <- d2$time - cut_v
fit1 <- coxph(Surv(time1, event1) ~ class, data = d1)
fit2 <- coxph(Surv(time2, event2) ~ class, data = d2)
.cell <- function(fit, cl) {
  co <- summary(fit)$conf.int
  rn <- grep(paste0("class", cl, "$"), rownames(co))
  if (!length(rn)) return("NE")
  .fmt_hr(co[rn, 1], co[rn, 3], co[rn, 4])
}
lev <- setdiff(levels(.e2$class), as.character(ref_v))
s8 <- do.call(rbind, lapply(lev, function(cl) {
  data.frame(
    `Trajectory class` = paste0("Class ", cl, " (ref = Class ", ref_v, ")"),
    a = .cell(fit1, cl),
    b = .cell(fit2, cl),
    check.names = FALSE, stringsAsFactors = FALSE
  )
}))
names(s8) <- c("Trajectory class", lab_early, lab_late)
.ref8 <- data.frame(
  `Trajectory class` = paste0("Class ", ref_v, " (Reference)"),
  check.names = FALSE, stringsAsFactors = FALSE
)
.ref8[[lab_early]] <- "1 (Reference)"
.ref8[[lab_late]] <- "1 (Reference)"
s8 <- rbind(.ref8, s8)
.sci_xlsx_double_header_booktabs(
  filepath = file.path(tab_out, "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx"),
  title = "Table S8. Time-dependent HR for trajectory classes in the validation cohort",
  df_body = s8,
  h1 = .h1, h2 = .h2,
  footnotes = c(
    "Aligned with data sheet Table S8.",
    sprintf("Unadjusted piecewise Cox; cutpoint locked to derivation (%s d); reference = Class %s.", cut_v, ref_v),
    sprintf("n = %s; events = %s.", format(nrow(.e2), big.mark = ","), sum(.e2$event == 1L))
  )
)
cli::cli_alert_success("Table S8")
} # end .has_eicu S8

} # end !only_s5 before PAMM

# ═══════════════════════════════════════════════════════════════════════════
# S9 / S10 PAMM — 对齐 data sheet：Continuous + Threshold + Proportion + Cumulative
# ═══════════════════════════════════════════════════════════════════════════
cli::cli_h1("Table S9/S10")
.pamm_long_from_wide <- function(index_df, id_col, index_name, time_end = 28L) {
  day_cols <- paste0(index_name, "_", seq.int(1L, time_end))
  day_cols <- day_cols[day_cols %in% names(index_df)]
  if (!length(day_cols)) stop("S9/S10: wide 表缺 ", index_name, "_day 列", call. = FALSE)
  rows <- lapply(day_cols, function(dc) {
    day <- as.integer(sub(paste0("^", index_name, "_"), "", dc))
    data.frame(
      id = as.character(index_df[[id_col]]),
      time_day = day,
      expo = suppressWarnings(as.numeric(index_df[[dc]])),
      stringsAsFactors = FALSE
    )
  })
  long <- do.call(rbind, rows)
  long <- long[is.finite(long$expo), , drop = FALSE]
  names(long)[1L] <- id_col
  long
}
.pamm_unstable <- function(hr, lo, hi) {
  # 尺度崩坏 / 分离 → 不可报
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return(TRUE)
  if (hr < 0.01 || hr > 100 || (hi / pmax(lo, 1e-12)) > 1e4 || hi > 1e4) return(TRUE)
  FALSE
}
.pamm_fmt_bound <- function(x, digits = .hr_digits) {
  if (!is.finite(x)) return("NE")
  if (x > 0 && x < 10^(-digits)) return(paste0("<", sprintf(paste0("%.", digits, "f"), 10^(-digits))))
  sprintf(paste0("%.", digits, "f"), x)
}
.pamm_hr_cell <- function(hr, lo, hi) {
  # 尺度崩坏 / 分离 → NE（文献表只留 HR，不另开 P 列）
  if (isTRUE(.pamm_unstable(hr, lo, hi))) return("NE")
  .fmt_hr(hr, lo, hi)
}
.pamm_fit_cox <- function(dd, x, covs) {
  dd$x <- as.numeric(x)
  if (!all(is.finite(dd$x))) {
    return(list(HR = NA_real_, lo = NA_real_, hi = NA_real_))
  }
  fml <- if (length(covs)) {
    stats::as.formula(paste("survival::Surv(time, event) ~ x +", paste(covs, collapse = " + ")))
  } else {
    survival::Surv(time, event) ~ x
  }
  m <- tryCatch(survival::coxph(fml, data = dd), error = function(e) NULL)
  if (is.null(m)) return(list(HR = NA_real_, lo = NA_real_, hi = NA_real_))
  sm <- summary(m)$coefficients
  ci <- tryCatch(exp(stats::confint(m)["x", ]), error = function(e) c(NA_real_, NA_real_))
  list(
    HR = unname(exp(sm["x", "coef"])),
    lo = unname(ci[1L]),
    hi = unname(ci[2L])
  )
}
.pamm_fit_coxphf <- function(dd, x, covs) {
  # coxphf 的 ci.lower/ci.upper 已是 HR 尺度，禁止再 exp
  if (!requireNamespace("coxphf", quietly = TRUE)) {
    return(list(HR = NA_real_, lo = NA_real_, hi = NA_real_))
  }
  dd$x <- as.numeric(x)
  if (!all(is.finite(dd$x))) {
    return(list(HR = NA_real_, lo = NA_real_, hi = NA_real_))
  }
  fml <- if (length(covs)) {
    stats::as.formula(paste("survival::Surv(time, event) ~ x +", paste(covs, collapse = " + ")))
  } else {
    survival::Surv(time, event) ~ x
  }
  m <- tryCatch(
    coxphf::coxphf(fml, data = dd, pl = TRUE),
    error = function(e) NULL
  )
  if (is.null(m)) return(list(HR = NA_real_, lo = NA_real_, hi = NA_real_))
  i <- match("x", names(m$coefficients))
  if (is.na(i)) return(list(HR = NA_real_, lo = NA_real_, hi = NA_real_))
  list(
    HR = unname(exp(m$coefficients[i])),
    lo = unname(m$ci.lower[i]),
    hi = unname(m$ci.upper[i])
  )
}
.pamm_build <- function(db, thr_path, title, dest, role) {
  thr <- readRDS(thr_path)
  lo <- as.numeric(thr$lo)
  hi <- as.numeric(thr$hi)
  wide_path <- file.path(proj, "data", db, paste0("12_", ix, ".RData"))
  if (!file.exists(wide_path)) wide_path <- file.path(proj, "Data", db, paste0("12_", ix, ".RData"))
  if (!file.exists(wide_path)) stop("缺宽表: ", wide_path, call. = FALSE)
  e <- new.env(parent = emptyenv())
  load(wide_path, envir = e)
  index_df <- e$index_df
  if (is.null(index_df)) stop(paste0("12_", ix, ".RData 无 index_df"), call. = FALSE)
  long <- .pamm_long_from_wide(index_df, "subject_id", ix, 28L)
  agg <- stats::aggregate(
    expo ~ subject_id, data = long,
    FUN = function(z) {
      c(
        mean_expo = mean(z),
        ever_lo = as.integer(any(z <= lo)),
        ever_hi = as.integer(any(z >= hi)),
        prop_lo = mean(z <= lo),
        prop_hi = mean(z >= hi),
        cum_lo = sum(pmax(0, lo - z)),
        cum_hi = sum(pmax(0, z - hi))
      )
    }
  )
  idv <- as.character(agg[[1L]])
  mat <- as.matrix(agg[[2L]])
  bur <- data.frame(
    subject_id = idv,
    mean_expo = as.numeric(mat[, "mean_expo"]),
    ever_lo = as.numeric(mat[, "ever_lo"]),
    ever_hi = as.numeric(mat[, "ever_hi"]),
    prop_lo = as.numeric(mat[, "prop_lo"]),
    prop_hi = as.numeric(mat[, "prop_hi"]),
    cum_lo = as.numeric(mat[, "cum_lo"]),
    cum_hi = as.numeric(mat[, "cum_hi"]),
    stringsAsFactors = FALSE
  )
  base <- .load_imp(db)
  dd <- merge(base, bur, by = "subject_id", all.x = FALSE)
  dd$time <- pmin(as.numeric(dd$survival_time_28d), 28)
  dd$event <- .event01(dd$survival_28d)
  dd <- dd[is.finite(dd$time) & dd$time > 0, , drop = FALSE]
  # 双库强对齐：固定共享协变量（缺任一库则硬失败）
  covs <- .shared_covs
  miss_cov <- setdiff(covs, names(dd))
  if (length(miss_cov))
    stop("S9/S10: ", db, " 缺共享协变量: ", paste(miss_cov, collapse = ", "), call. = FALSE)
  .coerce_num_cov <- function(x) {
    if (is.numeric(x)) return(as.numeric(x))
    xs <- trimws(as.character(x))
    out <- suppressWarnings(as.numeric(xs))
    if (sum(is.finite(out)) >= 10L) return(out)
    # Yes/No / 0/1 / TRUE/FALSE
    out2 <- dplyr::case_when(
      xs %in% c("1", "Yes", "YES", "True", "TRUE", "T") ~ 1,
      xs %in% c("0", "No", "NO", "False", "FALSE", "F") ~ 0,
      TRUE ~ NA_real_
    )
    if (sum(is.finite(out2)) >= 10L) return(out2)
    # 多水平因子 → 按水平序号
    if (length(unique(xs[!is.na(xs) & nzchar(xs)])) >= 2L) {
      return(as.numeric(factor(xs)))
    }
    out
  }
  keep_covs <- character(0)
  for (cv in covs) {
    dd[[cv]] <- .coerce_num_cov(dd[[cv]])
    if (is.numeric(dd[[cv]]) && sum(is.finite(dd[[cv]])) >= 10L &&
        length(unique(dd[[cv]][is.finite(dd[[cv]])])) >= 2L) {
      keep_covs <- c(keep_covs, cv)
    } else {
      cli::cli_alert_warning("S9/S10: 跳过不可数值化协变量 {cv}")
    }
  }
  covs <- keep_covs
  lo_lab <- signif(lo, 3)
  hi_lab <- signif(hi, 3)
  specs <- list(
    list("Continuous effect", ix, .cont_lab, dd$mean_expo * .cont_scale),
    list("Threshold effect", paste0("Low ", ix),
         sprintf("%s \u2264 %s", ix, lo_lab), dd$ever_lo),
    list("Threshold effect", paste0("High ", ix),
         sprintf("%s \u2265 %s", ix, hi_lab), dd$ever_hi),
    list("Exposure proportion", paste0("Low-", ix, " proportion"),
         sprintf("Per 5%% increase in time spent with %s \u2264 %s", ix, lo_lab),
         dd$prop_lo * 20),
    list("Exposure proportion", paste0("High-", ix, " proportion"),
         sprintf("Per 5%% increase in time spent with %s \u2265 %s", ix, hi_lab),
         dd$prop_hi * 20),
    list("Cumulative burden", paste0("Low-", ix, " burden"),
         sprintf("Cumulative exposure \u2264 %s", lo_lab), dd$cum_lo),
    list("Cumulative burden", paste0("High-", ix, " burden"),
         sprintf("Cumulative exposure \u2265 %s", hi_lab), dd$cum_hi)
  )
  n_lo <- sum(dd$ever_lo == 1, na.rm = TRUE)
  d_lo <- sum(dd$event[dd$ever_lo == 1] == 1L, na.rm = TRUE)
  .firth_used <- FALSE
  out <- do.call(rbind, lapply(specs, function(sp) {
    fit <- .pamm_fit_cox(dd, sp[[4]], covs)
    cell <- .pamm_hr_cell(fit$HR, fit$lo, fit$hi)
    if (identical(cell, "NE")) {
      ff <- .pamm_fit_coxphf(dd, sp[[4]], covs)
      fcell <- .pamm_hr_cell(ff$HR, ff$lo, ff$hi)
      if (!identical(fcell, "NE")) {
        cell <- paste0(fcell, "\u2021")
        .firth_used <<- TRUE
      }
    }
    data.frame(
      Item = sp[[1]],
      `Exposure metric` = sp[[2]],
      Definition = sp[[3]],
      `HR (95% CI)` = cell,
      check.names = FALSE, stringsAsFactors = FALSE
    )
  }))
  .write_one(
    out, dest, title,
    footnotes = c(
      sprintf("PAMM exposure-burden associations (delivery id Table %s; %s cohort).", .sn$pamm, role),
      sprintf(
        "P5/P95 thresholds locked on the analysis cohort (%s \u2264 %s / \u2265 %s).", ix,
        lo_lab, hi_lab
      ),
      paste0(
        .shared_covs_methods_note,
        sprintf(" Same set as Tables %s–%s.", .sn$pamm, .sn$classmort)
      ),
      paste0(
        "Continuous = person-mean ", ix, " (",
        if (.cont_scale == 100) "per 0.01" else "per 1 unit",
        "); threshold = ever beyond cut; proportion = per 5% of observed days; cumulative = sum of absolute deviations beyond cut."
      ),
      if (any(grepl("^NE", as.character(out[["HR (95% CI)"]])))) paste0("NE = not estimable (quasi-complete separation or unstable scale for sparse low-", ix, " burden).") else NULL,
      if (isTRUE(.firth_used)) {
        sprintf(
          paste0(
            "\u2021 Firth penalized Cox: %s patients ever had %s at or below the P5 threshold and %s of them died, ",
            "so standard Cox showed quasi-complete separation. Firth estimates are reported only when the penalized HR and CI remain on a reportable scale."
          ),
          format(n_lo, big.mark = ","), ix, format(d_lo, big.mark = ",")
        )
      } else {
        NULL
      },
      sprintf("n = %s.", format(nrow(dd), big.mark = ","))
    )
  )
}
.thr_mimic <- file.path(ix_root, "mimic/step25_trajectory_pamm/Tables/PAMM", paste0("PAMM_thresholds_", ix, ".rds"))
.pamm_build(
  "mimic", .thr_mimic,
  .sn_title("pamm", paste0("Associations between ", ix, " exposure metrics and 28-day in-hospital mortality in the ", .sn$cohort)),
  .sn_path("pamm", paste0("Associations between ", ix, " exposure metrics and 28-day in-hospital mortality in the ", .sn$cohort)),
  if (isTRUE(.has_eicu)) "derivation" else "study"
)
if (isTRUE(.has_eicu)) {
  .thr_e <- file.path(ix_root, "eicu/step25_trajectory_pamm/Tables/PAMM", paste0("PAMM_thresholds_", ix, ".rds"))
  if (!file.exists(.thr_e))
    .thr_e <- file.path(ix_root, "mimic/step25_trajectory_pamm/Tables/PAMM", paste0("PAMM_thresholds_", ix, "_locked.rds"))
  if (!file.exists(.thr_e))
    .thr_e <- file.path(ix_root, "mimic/Tables/PAMM", paste0("PAMM_thresholds_", ix, "_locked.rds"))
  if (!file.exists(.thr_e)) .thr_e <- .thr_mimic
  .pamm_build(
    "eicu", .thr_e,
    paste0("Table S10. Associations between ", ix, " exposure metrics and 28-day in-hospital mortality in the validation cohort"),
    file.path(tab_out, paste0("Table S10. Associations between ", ix, " exposure metrics and 28-day in-hospital mortality in the validation cohort.xlsx")),
    "validation"
  )
}

if (!isTRUE(.only_s5)) {
# =============================================================================
# S11 / single-db S6: cause-specific Cox (28-day in-hospital mortality; Fine-Gray not delivered)
# =============================================================================
cli::cli_h1("Table class-mortality")
.m_s11 <- .mim$models[[paste0("m", .opt_ng)]]
if (is.null(.m_s11))
  stop("class-mortality missing primary JLCM m", .opt_ng, call. = FALSE)
pp_s11 <- as.data.frame(trajectory_unwrap_jointlcmm(.m_s11)$pprob)
md <- .mim$model_data
id_map <- unique(md[, c("subject_id", "subject_id_num")])
id_map$subject_id <- as.character(id_map$subject_id)
map_m <- merge(
  data.frame(subject_id_num = pp_s11$subject_id_num, trajectory_class = pp_s11$class),
  id_map, by = "subject_id_num"
)
.s11 <- merge(map_m[, c("subject_id", "trajectory_class")], .m, by = "subject_id")
.s11$t_surv <- pmin(as.numeric(.s11$survival_time_28d), 28)
.s11$event28 <- .event01(.s11$survival_28d)
.s11$ftime <- ifelse(is.finite(.s11$t_surv) & .s11$t_surv > 0, .s11$t_surv, 28)
.s11$fstatus <- as.integer(.s11$event28 == 1L)
.s11 <- .s11[is.finite(.s11$ftime) & .s11$ftime > 0 & !is.na(.s11$trajectory_class), ]
.s11$class <- factor(.s11$trajectory_class)
.s11$class <- stats::relevel(.s11$class, ref = as.character(ref_v))
miss_cov <- setdiff(.shared_covs, names(.s11))
if (length(miss_cov))
  stop("class-mortality missing shared covariates: ", paste(miss_cov, collapse = ", "), call. = FALSE)
.coerce_num_cov_s11 <- function(x) {
  if (is.numeric(x)) return(as.numeric(x))
  xs <- trimws(as.character(x))
  out <- suppressWarnings(as.numeric(xs))
  if (sum(is.finite(out)) >= 10L) return(out)
  out2 <- dplyr::case_when(
    xs %in% c("1", "Yes", "YES", "True", "TRUE", "T") ~ 1,
    xs %in% c("0", "No", "NO", "False", "FALSE", "F") ~ 0,
    TRUE ~ NA_real_
  )
  if (sum(is.finite(out2)) >= 10L) return(out2)
  if (length(unique(xs[!is.na(xs) & nzchar(xs)])) >= 2L) return(as.numeric(factor(xs)))
  out
}
.s11_covs <- character(0)
for (cv in .shared_covs) {
  .s11[[cv]] <- .coerce_num_cov_s11(.s11[[cv]])
  if (is.numeric(.s11[[cv]]) && sum(is.finite(.s11[[cv]])) >= 10L &&
      length(unique(.s11[[cv]][is.finite(.s11[[cv]])])) >= 2L) {
    .s11_covs <- c(.s11_covs, cv)
  } else {
    cli::cli_alert_warning("class-mortality: skip non-numeric covariate {cv}")
  }
}
if (!length(.s11_covs)) stop("class-mortality: no usable numeric covariates", call. = FALSE)
.s11_fit_covs <- .s11_covs
.s11$event_cs <- as.integer(.s11$fstatus == 1L)
.fml_cs <- stats::as.formula(
  paste("survival::Surv(ftime, event_cs) ~ class +", paste(.s11_fit_covs, collapse = " + "))
)
fit_cs <- survival::coxph(.fml_cs, data = .s11)
co_cs <- summary(fit_cs)$conf.int
lev <- as.character(sort(as.integer(setdiff(levels(.s11$class), as.character(ref_v)))))
s11 <- do.call(rbind, lapply(lev, function(cl) {
  rn_cs <- grep(paste0("^class", cl, "$"), rownames(co_cs))
  data.frame(
    Item = paste("Class", cl),
    `HR (95% CI)` = if (length(rn_cs))
      .fmt_hr(co_cs[rn_cs, 1], co_cs[rn_cs, 3], co_cs[rn_cs, 4]) else "NE",
    check.names = FALSE, stringsAsFactors = FALSE
  )
}))
.s11_title <- .sn_title(
  "classmort",
  paste0("Association between ", ix, " trajectory classes and 28-day in-hospital mortality")
)
.s11_path <- file.path(tab_out, paste0(.s11_title, ".xlsx"))
.h1_s11 <- c("Item", "Cause-specific hazard models")
.h2_s11 <- c("", "HR (95% CI)")
if (ncol(s11) >= 3) s11 <- s11[, 1:2, drop = FALSE]
.sci_xlsx_double_header_booktabs(
  filepath = .s11_path,
  title = .s11_title,
  df_body = s11,
  h1 = .h1_s11, h2 = .h2_s11,
  footnotes = c(
    "HR indicates cause-specific hazard ratio. Fine-Gray competing-risk models were not reported: the primary event is admission-anchored 28-day in-hospital mortality, which includes deaths after hospital discharge within 28 days; treating alive discharge as a competing event would be invalid.",
    sprintf(
      "Primary outcome = 28-day in-hospital mortality from ICU admission. Reference = Class %s. Cause-specific Cox only.",
      ref_v
    ),
    paste0(.shared_covs_methods_note, sprintf(" Same set as Table %s.", .sn$pamm)),
    sprintf(
      "n = %s; 28-day in-hospital mortality events = %s; analysis set as in Table 1 / assignment.",
      format(nrow(.s11), big.mark = ","),
      format(sum(.s11$fstatus == 1L), big.mark = ",")
    )
  )
)
cli::cli_alert_success(paste0("Table ", .sn$classmort))

if (!isTRUE(.has_eicu)) {
  .old <- list.files(tab_out, pattern = "\\.xlsx$", full.names = TRUE)
  .keep_now <- c(
    basename(t1_path),
    basename(.sn_path("incl", paste0("Included vs excluded baseline comparison in the ", .sn$cohort))),
    basename(.sn_path("metrics", paste0("Model fit metrics for determining the optimal number of classes in the ", .sn$cohort))),
    basename(.sn_path("post", paste0("Mean posterior probabilities for candidate latent class solutions in the ", .sn$cohort))),
    basename(.sn_path("hr", paste0("Time-dependent HR for trajectory classes in the ", .sn$cohort))),
    basename(.sn_path("pamm", paste0("Associations between ", ix, " exposure metrics and 28-day in-hospital mortality in the ", .sn$cohort))),
    basename(.s11_path)
  )
  .drop <- .old[!(basename(.old) %in% .keep_now)]
  if (length(.drop)) {
    unlink(.drop)
    cli::cli_alert_info("mimic-only: removed stale table files {length(.drop)}")
  }
}

} # end !only_s5 class-mortality and cleanup

cli::cli_alert_success("All tables rebuilt as booktabs Times New Roman")
print(list.files(tab_out, pattern = "\\.xlsx$"))
