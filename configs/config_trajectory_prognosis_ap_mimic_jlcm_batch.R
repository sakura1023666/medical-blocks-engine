###############################################################################
#  急性胰腺炎(AP) MIMIC 单库轨迹预后
#  对齐 COPD Prognosis_Trajectory_v2_42558177 / fcimb summary_results 套路
#  （JLCM + PAMM + delivery_finalize；本课题仅 MIMIC，无 eICU 外验）
#
#  数据来源复用: 41_AP/Prognosis_Trajectory_38882552/data/mimic
#  产出根（不覆盖旧 WPR）: 41_AP/Prognosis_Trajectory_v2_38882552
#  全覆盖率保留指标，排除 WPR；两路并行
#
#  准备（若 data/ 未链接）:
#    见 run/trajectory_prognosis/run_trajectory_prognosis_ap_jlcm_batch.R 头注释
#  跑:
#    Rscript run/trajectory_prognosis/run_trajectory_prognosis_ap_jlcm_batch.R --shared-only
#    Rscript run/trajectory_prognosis/run_trajectory_prognosis_ap_jlcm_batch.R --workers 2
###############################################################################

source("configs/indices/composite_index_vars.R")

.block_result_root <- {
  env <- Sys.getenv("BLOCK_RESULT_ROOT", "")
  is_win <- identical(.Platform$OS.type, "windows")
  env_ok <- nzchar(env) && dir.exists(env) &&
    !(is_win && grepl("^/mnt/", env))
  if (env_ok) env
  else if (is_win) "G:/02block_result"
  else if (dir.exists("/mnt/g/02block_result")) "/mnt/g/02block_result"
  else if (dir.exists("G:/02block_result")) "G:/02block_result"
  else "G:/02block_result"
}

.src_project_root <- file.path(.block_result_root, "41_AP/Prognosis_Trajectory_38882552")
.batch_project_root <- file.path(.block_result_root, "41_AP/Prognosis_Trajectory_v2_38882552")
.batch_data_root <- file.path(.batch_project_root, "data")
.ap_mimic_dir <- file.path(.batch_data_root, "mimic")
.ap_baseline <- file.path(.ap_mimic_dir, "D01_AP_MIMIC_surv28.csv")
.ap_labs <- file.path(.ap_mimic_dir, "mimic-\u5b9e\u9a8c\u5ba4\u6307\u6807-all-1~30\u5929.csv")
.ap_coverage <- file.path(.batch_project_root, "Data/trajectory_index_coverage.csv")
if (!file.exists(.ap_coverage)) {
  .ap_coverage <- file.path(.src_project_root, "Data/trajectory_index_coverage.csv")
}

if (!file.exists(.ap_baseline)) {
  stop("缺少 AP MIMIC 基线表: ", .ap_baseline,
       "\n请先链接/复制 38882552/data/mimic 到本课题 data/", call. = FALSE)
}
if (!file.exists(.ap_labs)) {
  stop("缺少 AP MIMIC 实验室日表: ", .ap_labs, call. = FALSE)
}
if (!file.exists(.ap_coverage)) {
  stop("缺少指标覆盖率审计表: ", .ap_coverage, call. = FALSE)
}

.ap_coverage_dt <- utils::read.csv(
  .ap_coverage, stringsAsFactors = FALSE, check.names = FALSE
)
.ap_index_vars <- unique(as.character(
  .ap_coverage_dt$index[.ap_coverage_dt$retained %in% TRUE]
))
.ap_index_vars <- setdiff(.ap_index_vars, "WPR")
if (!length(.ap_index_vars)) stop("覆盖率审计剔除 WPR 后无剩余指标", call. = FALSE)

.disease_exclusion_vars <- c(
  "Lipase", "Amylase", "Pancreatitis", "Acute_Pancreatitis",
  "BISAP", "Ranson", "APACHEII", "Pancreatic_Necrosis", "Pseudocyst"
)

.leak_admin_vars <- c(
  "stay_id", "hadm_id", "survival_time_28d", "survival_28d",
  "is_dead", "is_hosp_dead", "is_icu_dead",
  "death_within_hosp_28days", "death_within_icu_28days",
  "hosp_survival_day", "icu_survival_day", "dead_time",
  "hosp_day", "icu_day", "admit_time", "icu_intime",
  "disch_time", "icu_outtime", "discharge_location",
  "hospitaldischargestatus", "hospitaldischargestatus_28d", "Mortality_28d",
  "discharge_status", "discharge_status_28d",
  "icu_los", "hospital_los", "los_icu", "los_hospital",
  "admission_age_group", "readmission", "readmit",
  "WPR"
)

.vital_sign_vars <- c(
  "SBP", "DBP", "MAP", "HR", "RR", "SpO2", "Temperature", "Weight", "Height", "BMI",
  "NBPS", "NBPD", "NBPM", "ABPS", "ABPD", "ABPM"
)

# 年龄切点依据：AP 队列常用 ≥65（PMID 36205509；BMC Gastroenterol 2023）
config <- list(
  project = list(
    name = "Prognosis_Trajectory_v2_38882552",
    disease = "Acute pancreatitis",
    disease_code = "41",
    analysis_group = "Non-survivor",
    reference_group = "Survivor",
    classification_mode = "binary",
    study_type = "prognosis",
    database = "MIMIC",
    root = normalizePath(getwd(), winslash = "/", mustWork = FALSE),
    output_dir = .batch_project_root,
    mirror_pub_outputs_to_root = TRUE
  ),

  data = list(
    rawdata_path = .ap_baseline,
    rawdata_obj = NULL,
    id_column = "subject_id",
    outcome_column = "survival_28d"
  ),

  survival = list(
    time_var = "survival_time_28d",
    event_var = "survival_28d",
    index_var = NULL
  ),

  data_clean = list(missing_threshold = 1.0, subsample_n = NULL),
  column_mapping = list(enable = FALSE),

  analysis_exclusion = list(
    disease_vars = .disease_exclusion_vars,
    component_scope = "current_transitive",
    allow_no_index = TRUE,
    exclude_other_composite_indices = TRUE,
    exclude_exposure_if_uses_disease_var = TRUE,
    protect_vars = c("Age", "Gender", "Sex")
  ),

  imputation = list(
    missing_col_threshold = 0.95,
    method = "cart", m = 5L, max_iter = 5L, seed = 38882552L,
    complete_action = 1L,
    rubin_pool = TRUE, export_missing_fig = TRUE, export_table_s1 = TRUE,
    exclude_from_mice_cols = character(0),
    table_s1_exclude_vars = .disease_exclusion_vars
  ),

  baseline_binary = list(
    sig_cutoff = 0.05, pause_enable = FALSE, early_stop_if_index_ns = FALSE,
    force_continuous_vars = .vital_sign_vars,
    median_iqr_vars = .vital_sign_vars,
    exclude_vars = unique(c(.leak_admin_vars, .disease_exclusion_vars)),
    always_include_vars = c("survival_time_28d", "survival_28d")
  ),

  univariate_prognosis = list(
    sig_cutoff = 0.1, pause_enable = FALSE,
    excluded_predictors = unique(c(.leak_admin_vars, .disease_exclusion_vars))
  ),
  multivariate_prognosis = list(
    sig_cutoff = 0.05, pause_enable = FALSE, pause_on_min_sig_vars = FALSE, input_from = "tb1"
  ),
  multivariate_covariate_resolve = list(
    enable = TRUE, never_stop = TRUE,
    fallback_from = c("tb_screen", "tb1", "vif_screen_pass", "univar_features")
  ),
  multicollinearity = list(
    vif_threshold_strict = 4, vif_threshold_loose = 10, min_vars_threshold = 0,
    pause_on_empty_final = FALSE,
    exclude_vars = unique(c(
      "subject_id", "survival_time_28d", "survival_28d",
      .leak_admin_vars, .disease_exclusion_vars
    )),
    screen = list(csv_name = "VIF_check_screen.csv"),
    final = list(csv_name = "VIF_check_final.csv")
  ),

  # 单库：发现集 = MIMIC；不跑外验
  discovery_validate = list(
    enable = TRUE,
    discovery_db = "mimic",
    validation_db = NULL
  ),

  trajectory_jlcm = list(
    index_vars = .ap_index_vars,
    class_range = 2:6,
    rawdata_path_template = file.path(.ap_mimic_dir, "12_{Index}.RData"),
    output_dir_template = .ap_mimic_dir,
    rawdata_obj = "index_df",
    id_column = "subject_id",
    non_na_col = "non_na_count",
    time_col_start = 2L, time_col_end = 29L, time_col_sep = "_",
    outlier_quantiles = c(0.01, 0.99),
    value_transform = "none",
    survival_time_var = "survival_time_28d",
    survival_event_var = "survival_28d",
    max_followup = 28,
    # 本库无 CHARLSON；由 UV→VIF 自动选 ≤4 个连续协变量
    covariate_vars = NULL,
    covariate_vars_from_vif = TRUE,
    dual_db_harmonize_survival_covariates = FALSE,
    survival_covariate_max = 4L,
    survival_covariate_continuous_only = TRUE,
    spline_df = 2L,
    hazard = "Weibull", hazardtype = "Specific",
    gridsearch_rep = 20L, gridsearch_maxiter = 10L,
    adaptive_class_cap = TRUE,
    adaptive_class_cap_n_threshold = 1000L,
    adaptive_class_cap_ng_low = 4L, adaptive_class_cap_ng_high = 6L,
    prefer_final_ng = NULL, assign_class_ng = NULL,
    auto_select_class_ng = TRUE,
    min_class_proportion_pct = 5, min_entropy_for_selection = 0.3,
    stop_on_ng1_fail = TRUE, stop_on_ng2_fail = FALSE, stop_on_no_output = TRUE,
    pause_enable = FALSE
  ),

  trajectory_lcmm_external_validate = list(
    discovery_db = "mimic",
    prefer_ng = NULL,
    require_predictClass = TRUE
  ),

  trajectory_plot_jlcm = list(
    index_vars = .ap_index_vars, use_optimal_class_ng = TRUE, cycle = 28L,
    pause_enable = FALSE, skip_class_swap = TRUE
  ),
  trajectory_km_class = list(index_vars = .ap_index_vars, skip_class_swap = TRUE),
  trajectory_dynpred = list(
    index_vars = .ap_index_vars, cycle = 28L,
    pred_scale = "mortality",
    skip_class_swap = TRUE,
    jlcm = list(prefer_ng = NULL, assessment_times = c(3, 5, 7, 12), ndraws = 200L)
  ),
  trajectory_dynpred_individual = list(index_vars = .ap_index_vars, jlcm_ng = NULL),
  trajectory_piecewise_cox = list(index_vars = .ap_index_vars, max_followup = 28L),
  trajectory_weibull_compare = list(
    index_vars = .ap_index_vars, landmarks = 1:14, jlcm_ng = NULL,
    min_unique_time_for_dynpred = 1L,
    pad_early_landmark_history = FALSE, # 用户 2026-12-21：不补虚拟早期病史
    min_unique_time_pad_to = 3L
  ),
  trajectory_subgroup_class = list(
    index_vars = .ap_index_vars, age_var = "Age", age_cutoff = 65L,
    auto_scan_categorical = FALSE,
    subgroup_vars = c(
      "Gender", "Race", "Language", "Marital_Status",
      "Hypertension", "T2DM", "Heart_Failure", "Myocardial_Infarction",
      "Malignant_Tumor", "CKD", "Acute_Renal_Failure", "Liver_cirrhosis",
      "Hepatitis", "Tuberculosis", "Pneumonia", "Stroke", "Hyperlipidemia", "COPD"
    )
  ),
  trajectory_baseline_by_class = list(index_vars = .ap_index_vars, vars_from = "table1"),
  trajectory_chisq = list(
    index_vars = .ap_index_vars, use_optimal_class_ng = TRUE,
    outcome_vars = c("survival_28d"), p_threshold = 1.0,
    pause_on_no_results = FALSE,
    pause_on_all_ns = FALSE
  ),

  trajectory_pamm = list(
    index_vars = .ap_index_vars,
    discovery_db = "mimic",
    threshold_probs = c(0.05, 0.95),
    threshold_fallback_probs = c(0.10, 0.90),
    min_abnormal_person_days = 50L,
    max_followup = 28L,
    lock_thresholds_from_discovery = TRUE,
    validation_apply_locked = FALSE,
    export_figures = TRUE,
    plot_landmarks = c(3, 5, 12) # 不补虚拟早期病史；Day 2 不可估
  ),

  trajectory_pub = list(
    enable = TRUE,
    fig1_consort = TRUE,
    combine_figures = FALSE, # 单库不拼图
    skip_class_swap = TRUE,
    shared_piecewise_cut = list(enable = FALSE),
    export_formats = TRUE,
    fix_tables = TRUE,
    delivery_finalize = TRUE,
    midterm_client = "\u827e", # 艾（用户 2026-12-21）
    midterm_no_date = TRUE,
    pub_digits = list(
      est = 2L, p = 3L, desc = 2L, cutoff = 3L,
      int_big_mark = TRUE, desc_trim = TRUE, p_style = "nejm"
    ),
    # 默认成功门控（用户 2026-12）：Fig2 分段前后均显著 + Fig5 s(expo) 显著
    success_gate = list(
      enable = TRUE,
      fig2_both_segments_sig = TRUE,
      fig5_sexp_sig = TRUE,
      alpha = 0.05,
      discovery_db = "mimic"
    )
  ),

  pub_digits = list(
    est = 2L, p = 3L, desc = 2L, cutoff = 3L,
    int_big_mark = TRUE, desc_trim = TRUE, p_style = "nejm"
  ),
  pub = list(
    auto_qc = TRUE,
    write_index_summary_results = TRUE
  ),

  subgroup = list(
    age_cutoff = 65L,
    level_order = list(Age_Group = c("< 65", "\u2265 65"))
  ),

  feishu = list(
    enable = FALSE,
    disease_label = "41_AP_Trajectory_JLCM_PAMM",
    protocol_label = "trajectory_prognosis_ap_mimic_jlcm",
    push_on_worker_finish = FALSE,
    push_on_batch_summary = FALSE
  ),

  attrition = list(
    outcome_breakdown = TRUE,
    steps = list(
      list(label = "AP ICU extract", n_source = "raw"),
      list(label = "After survival merge", n_source = "cleaned"),
      list(label = "Included", n_source = "analytic")
    )
  )
)

config$imputation$exclude_from_mice_cols <- unique(c(
  as.character(config$imputation$exclude_from_mice_cols %||% character(0)),
  .composite_index_vars
))
config$imputation$table_s1_exclude_vars <- unique(c(
  as.character(config$imputation$table_s1_exclude_vars %||% character(0)),
  .composite_index_vars,
  .disease_exclusion_vars
))

# dual_db：引擎约定 mimic 走 secondary；单库只填 secondary
config$dual_db <- list(
  enable = TRUE,
  mirror_aggregate = TRUE,
  combine_figures = list(enable = FALSE),
  primary = list(
    name = "MIMIC", db_type = "mimic",
    rawdata_path = .ap_baseline,
    rawdata_obj = NULL, id_column = "subject_id",
    lab_id_column = "subject_id",
    output_subdir = .ap_mimic_dir,
    lab_sources = list(path = .ap_labs)
  ),
  secondary = list(
    name = "MIMIC", db_type = "mimic",
    rawdata_path = .ap_baseline,
    rawdata_obj = NULL, id_column = "subject_id",
    lab_id_column = "subject_id",
    output_subdir = .ap_mimic_dir,
    lab_sources = list(path = .ap_labs)
  )
)

config$trajectory_calc_28d_index <- list(
  index_vars = .ap_index_vars,
  days = 1:28,
  min_non_na_days = 2L,
  min_n_after_index = 49L,
  restrict_to_baseline_ids = TRUE
)

config$trajectory_batch <- list(
  output_base = .batch_project_root,
  shared_ck_base = file.path(.batch_project_root, "checkpoints", "_shared"),
  index_ck_base = file.path(.batch_project_root, "checkpoints", "by_index"),
  db_seq = "mimic",
  index_vars = .ap_index_vars,
  index_group = NULL,
  parallel_workers = 2L,
  worker_script = "run/trajectory_prognosis/run_trajectory_prognosis_copd_jlcm_batch_worker.R",
  min_n_after_index = 49L,
  exclude_published = c("WPR"),
  exclude_principle_fail = character(0),
  discovery_first = TRUE
)

pipeline_shared <- list(
  name = "trajectory_prognosis_shared",
  blocks = c("data_clean", "column_mapping", "index", "analysis_exclusion", "trajectory_calc_28d_index"),
  checkpoint = list(enable = TRUE)
)

pipeline_unit_prefix <- list(
  name = "trajectory_prognosis_unit_prefix",
  blocks = c(
    "imputation", "analysis_exclusion", "baseline_binary",
    "univariate_prognosis", "multicollinearity_screen",
    "multivariate_prognosis", "multivariate_covariate_resolve", "multicollinearity_final"
  ),
  render_tables_after = c(
    "imputation", "analysis_exclusion", "baseline_binary",
    "univariate_prognosis", "multicollinearity_screen",
    "multivariate_prognosis", "multivariate_covariate_resolve", "multicollinearity_final"
  ),
  checkpoint = list(enable = TRUE)
)

pipeline_unit_suffix_discovery <- list(
  name = "trajectory_prognosis_unit_suffix_discovery",
  blocks = c(
    "trajectory_jlcm", "trajectory_baseline_by_class", "trajectory_plot_jlcm",
    "trajectory_km_class", "trajectory_dynpred", "trajectory_dynpred_individual",
    "trajectory_piecewise_cox", "trajectory_weibull_compare",
    "trajectory_subgroup_class", "trajectory_chisq",
    "attrition_flowchart",
    "trajectory_pamm"
  ),
  checkpoint = list(enable = TRUE)
)

# 单库无外验；保留字段供 worker 回退
pipeline_unit_suffix_validation <- pipeline_unit_suffix_discovery
pipeline_unit_suffix <- pipeline_unit_suffix_discovery
pipeline_unit <- list(
  name = "trajectory_prognosis_unit",
  blocks = c(pipeline_unit_prefix$blocks, pipeline_unit_suffix$blocks),
  render_tables_after = pipeline_unit_prefix$render_tables_after,
  checkpoint = list(enable = TRUE)
)

config$trajectory_batch$pipeline_unit_prefix <- pipeline_unit_prefix
config$trajectory_batch$pipeline_unit_suffix <- pipeline_unit_suffix
config$trajectory_batch$pipeline_unit_suffix_discovery <- pipeline_unit_suffix_discovery
config$trajectory_batch$pipeline_unit_suffix_validation <- pipeline_unit_suffix_validation

pipeline <- pipeline_shared

rm(
  .disease_exclusion_vars, .leak_admin_vars, .vital_sign_vars,
  .ap_coverage_dt
)
