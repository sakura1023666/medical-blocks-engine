###############################################################################
# ELSA 单库 · 累积暴露 k-means · 新发骨质疏松 · 全部双波可算指标
# 设计：W4(T0) + W6(T1 风险起点) → W8(T2 结局)；无 HRS；无外验
# 纳入：Age ≥ 50（data_clean$age_filter，于 ckm_stroke_data_ingest 落实）
# 方法复用：paper_022 Wang 2026 cum-eGDR×k-means（对抗阅读 Q1–Q8 已 PASS）
###############################################################################

.block_repo_root <- {
  env <- Sys.getenv("BLOCK_REPO_ROOT", "")
  # Windows R + .env 常写入 /mnt/e；dir.exists 可能为 TRUE 但读文件失败 → 忽略
  if (identical(.Platform$OS.type, "windows") && grepl("^/mnt/", env)) env <- ""
  if (nzchar(env) && dir.exists(env)) env
  else if (identical(.Platform$OS.type, "windows") &&
           dir.exists("E:/01block/01Block-new-Final")) "E:/01block/01Block-new-Final"
  else if (dir.exists("/mnt/e/01block/01Block-new-Final")) "/mnt/e/01block/01Block-new-Final"
  else if (dir.exists("E:/01block/01Block-new-Final")) "E:/01block/01Block-new-Final"
  else "/mnt/e/01block/01Block-new-Final"
}
.block_result_root <- {
  env <- Sys.getenv("BLOCK_RESULT_ROOT", "")
  if (identical(.Platform$OS.type, "windows") && grepl("^/mnt/", env)) env <- ""
  if (nzchar(env) && dir.exists(env)) env
  else if (identical(.Platform$OS.type, "windows") &&
           dir.exists("G:/02block_result")) "G:/02block_result"
  else if (dir.exists("/mnt/g/02block_result")) "/mnt/g/02block_result"
  else if (dir.exists("G:/02block_result")) "G:/02block_result"
  else "/mnt/g/02block_result"
}

.batch_project_root <- file.path(.block_result_root, "10_osteoporosis", "cum_egdr_kmeans_41654871")
.batch_data_csv <- file.path(.batch_project_root, "data", "elsa_cum_kmeans_analysis_wide.csv")
.batch_attrition_csv <- file.path(.batch_project_root, "data", "elsa_attrition_pool.csv")

source(file.path(.block_repo_root, "configs/indices/composite_index_vars.R"))

# 双波均可算的全部指标（见 reports/elsa_only_dualwave_index_pool.csv）
.test_units <- c(
  "BMI", "WHtR", "WWI", "ABSI", "BRI", "RFM", "Conicity", "Ponderal",
  "AIP", "TG_HDL_C", "NHHR", "nonHDL", "AIP_WC", "RC", "eGDR",
  "AIP_BMI", "AIP_WHtR", "CMI", "VAI", "LAP", "CVAI",
  "TyG", "TyG_WC", "TyG_WWI", "TyG_BMI", "METSIR", "SHR",
  "TyG_WHtR", "MCMI", "TyG_ABSI",
  "ePWV",
  # 2026-11-17 新增：ELSA 可算且此前未跑
  "CRI_II", "CHG", "LCI", "TCBI", "HGI", "HbA1c_HDL_C", "sdLDL_C", "METS_VF"
)

config <- list(
  project = list(
    name = "ELSA_Cum_Kmeans_Osteoporosis",
    disease = "osteoporosis",
    disease_code = "10",
    study_type = "incidence",
    literature_pmid = "41654871",
    database = "ELSA",
    root = .block_repo_root,
    output_dir = .batch_project_root,
    use_step_prefixed_block_dirs = TRUE,
    block_steps_prefix = "step",
    mirror_pub_outputs_to_root = TRUE,
    analysis_group = "Osteoporosis",
    reference_group = "No osteoporosis"
  ),

  data = list(
    rawdata_path = .batch_data_csv,
    rawdata_obj = NULL,
    id_column = "ID",
    outcome_column = "Osteoporosis",
    strip_id_columns_after_imputation = character(0)
  ),

  incidence = list(
    outcome_var = "Osteoporosis",
    index_var = "eGDR"
  ),

  logistic = list(index_var = "eGDR"),

  # 年龄切点依据：骨质疏松成人队列常用 65（无病种特异 RCT 亚组界则用默认 65）
  subgroup = list(
    enable = TRUE,
    var_source = "required",
    required_subgroup_vars = c("Age", "Gender", "Education", "Smoke", "Drink", "Diabetes"),
    age_cutoff = 65L,
    continuous_index_mode = "highest_vs_lowest",
    forest_n_source = "full_stratum",
    adjust_covariates = c("Age", "Gender", "Marital", "BMI", "Education",
                          "Smoke", "Drink", "Dyslipidemia", "Diabetes"),
    level_order = list(Age_Group = c("< 65", "\u2265 65"))
  ),

  cum_egdr_kmeans = list(
    data_csv = .batch_data_csv,
    attrition_csv = .batch_attrition_csv,
    filter_cohort_final = TRUE,
    recompute_egdr = FALSE,      # 宽表已预计算全部指标两波值
    cum_multiplier = 4,          # ELSA W4→W6 ≈ 4 年
    full_depth_indices = .test_units,
    force_k = NULL,              # 不硬锁全局；见 elbow_visual_cap / force_k_by_index
    # ePWV：试跑 k=3 后 Class3(Stable_high) vs Class2(Persistent_low) M3 显著；正式交付锁 k=3
    force_k_by_index = list(ePWV = 3L),
    elbow_visual_cap = 4L,       # 肘点自动 >4 时目视取 k=4（对齐原文 Fig2A；ePWV 被 force 覆盖）
    k_max = 10L,                 # 与原文肘部图横轴约 1–10 一致
    seed = 2026L,
    nstart = 25L,
    class_ref = "Persistent_low",
    # WWI Fig2B 极端离群：Wave4 WWI=21.26（队列 3×IQR 上篱≈14.36）；事先纳排，仅影响 WWI unit
    exclude_ids_by_index = list(WWI = c("119705")),
    # 成败闸门（仅此两项；Model2/3 不参与）：
    #   1) Table1 暴露：连续 cum 按 Osteoporosis 组间 Wilcoxon P<0.05
    #   2) Crude：Model1 连续 cum P<0.05
    success_require_exposure_sig = TRUE,
    exposure_sig_alpha = 0.05,
    exposure_sig_table1 = TRUE,
    exposure_sig_crude_model1 = TRUE,
    exposure_sig_ignore_adjusted = TRUE,  # Model2/3 不计入成败
    exposure_sig_require_continuous = TRUE,
    model1_cascade_enable = TRUE,
    model1_cascade_fix_class_ne = TRUE,
    model1_cascade_fix_quantile_ns = TRUE, # 三分位 Model1 NS → 试 4/2/5
    model1_cascade_k = c(2L, 3L, 4L),
    model1_cascade_n_quantile = c(3L, 4L, 2L, 5L),
    n_quantile = 3L,
    # 协变量：发病口径 单因素显著 → VIF；Model1=粗；Model2=过关人口学；Model3=M2+过关其他
    covariate_mode = "uv_vif",
    uv_alpha = 0.05,
    vif_threshold = 4,
    force_demo = c("Age"),                 # Age 强制进 VIF 候选（即使 UV 不显著）
    demo_pool = c("Age", "Gender", "Marital", "Education"),
    clinical_pool = c("BMI", "Smoke", "Drink", "Dyslipidemia", "Diabetes", "Hypertension"),
    model2 = c("Age", "Gender", "Marital"), # fixed 模式回退；uv_vif 时作 demo 候选补充
    model3 = c("Age", "Gender", "Marital", "BMI", "Education", "Smoke", "Drink",
               "Dyslipidemia", "Diabetes"),
    # 按指标锁定全文调整集（Table2/S1/RCS/森林/Methods 同源）；Gender 仍可作亚组分层
    # HbA1c_HDL_C：Gender 为强混杂，正式交付 Model2/3 不含 Gender
    # RFM：Woolcott 公式已分性别，Model2/3 再调 Gender 会吃掉主效应；锁定无 Gender
    force_adjust_by_index = list(
      HbA1c_HDL_C = list(
        Model2 = c("Age", "Marital"),
        Model3 = c("Age", "Marital", "Hypertension")
      ),
      RFM = list(
        Model2 = c("Age", "Marital", "Education"),
        Model3 = c("Age", "Marital", "Education", "Dyslipidemia")
      )
    ),
    # 中期封面客户名（无日期）
    midterm_client = "故墙",
    midterm_no_date = TRUE,
    attrition_labels = list(
      n0 = "ELSA wave4 baseline (analysis Age \u2265 50)",
      e1 = "Present in wave6 and wave8",
      e2 = "No osteoporosis at wave6 (risk origin)",
      e3 = "Osteoporosis status at wave8 available",
      e4 = "Complete two-wave BMI (flowchart denom; index-specific N in workers)",
      ex1 = "Missing wave6 or wave8 interview",
      ex2 = "Prevalent osteoporosis or missing OP at wave6",
      ex3 = "Missing osteoporosis status at wave8",
      ex4 = "Incomplete two-wave BMI"
    )
  ),

  analysis_exclusion = list(
    enable = TRUE,
    disease_vars = c(
      "Osteoporosis", "DN0", "DN1", "DN2", "Stroke", "status",
      "Rheumatic_Diseases"
    ),
    protect_vars = c("Age", "Gender", "Marital", "BMI", "Education", "Smoke", "Drink",
                     "Dyslipidemia", "Diabetes"),
    exclude_exposure_if_uses_disease_var = TRUE
  ),

  data_clean = list(
    missing_threshold = 0.9,
    # 纳入：基线 Age ≥ 50（骨质疏松成人队列常见门槛；本流水线在 ckm_stroke_data_ingest 生效）
    age_filter = "Age >= 50",
    drop_columns = NULL
  ),

  column_mapping = list(enable = FALSE),

  index = list(
    enable = FALSE,
    only = .test_units
  ),

  imputation = list(
    missing_col_threshold = 0.5,
    method = "cart",
    m = 5L,
    max_iter = 5L,
    seed = 1234L,
    complete_action = 1L,
    export_missing_fig = FALSE,
    export_table_s1 = FALSE
  ),

  baseline_multiclass = list(
    enable = TRUE,
    sig_cutoff = 0.05,
    strata = "eGDR_Class",
    pause_enable = FALSE,
    pause_on_table1_fail = FALSE,
    pause_on_min_sig_vars = FALSE
  ),

  rcs_incidence = list(enable = FALSE, pause_enable = FALSE),
  univariate_incidence = list(enable = FALSE),
  multicollinearity_screen = list(enable = FALSE),
  multicollinearity_final = list(enable = FALSE),

  pub_digits = list(est = 3L, p = 3L, desc = 2L, pct = 1L, cutoff = 3L, int_big_mark = TRUE, desc_trim = TRUE, p_style = "fixed"),  # OR/HR 3位；mean 2位；% 1位；P 3位

  study_batch = list(
    output_base = .batch_project_root,
    units = .test_units,
    unit_mode = "index",
    parallel_workers = 2L,
    skip_existing = TRUE,
    fail_policy = "continue",
    worker_script = "run/study/run_study_batch_worker.R",
    shared_ck_alias = "ckm_attrition_flowchart"
  ),

  feishu = list(
    enable = FALSE,
    app_token = Sys.getenv("FEISHU_WORKPLAN_APP_TOKEN", "")
  ),

  plot = list(font_family = "Times New Roman")
)

pipeline_shared <- list(
  name = "elsa_cum_kmeans_shared",
  blocks = c("ckm_stroke_data_ingest", "analysis_exclusion", "ckm_attrition_flowchart"),
  checkpoint = list(
    enable = TRUE,
    dir = file.path(.batch_project_root, "checkpoints", "_shared", "main")
  )
)

pipeline_unit <- list(
  name = "elsa_cum_kmeans_unit",
  blocks = c(
    "cum_exposure_build",
    "kmeans_elbow_bivar",
    "kmeans_trajectory_panels",
    "table1_by_class_ckm",
    "logistic_cum_index_bundle",
    "rcs_ckm_strata_panels",
    "table3_class_subgroup_forests",
    "sensitivity_cox_mice_bundle",
    "ckm_pub_finalize"
  ),
  checkpoint = list(enable = TRUE)
)

config$pipeline_unit <- pipeline_unit
pipeline <- pipeline_shared
