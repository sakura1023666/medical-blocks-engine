###############################################################################
# config_cum_kmeans_cmm_metsir_fi_batch.template.R
# 发病地基 + 两波累积 / k-means 后缀
# 文献: Liu 2026 Cardiovasc Diabetol, METS-IR x FI x incident CMM, CHARLS
# 不改旧 config_cum_egdr_kmeans_ckm_* 
###############################################################################

.block_repo_root <- {
  env <- Sys.getenv("BLOCK_REPO_ROOT", "")
  if (nzchar(env) && dir.exists(env)) env
  else if (dir.exists("E:/01block/01Block-new-Final")) "E:/01block/01Block-new-Final"
  else if (dir.exists("/mnt/e/01block/01Block-new-Final")) "/mnt/e/01block/01Block-new-Final"
  else "E:/01block/01Block-new-Final"
}
.block_result_root <- {
  env <- Sys.getenv("BLOCK_RESULT_ROOT", "")
  if (nzchar(env) && dir.exists(env)) env
  else if (dir.exists("G:/02block_result")) "G:/02block_result"
  else if (dir.exists("/mnt/g/02block_result")) "/mnt/g/02block_result"
  else "G:/02block_result"
}

.batch_project_root <- file.path(.block_result_root, "71_CMM", "cum_egdr_kmeans_v2")
.data_dir <- file.path(.batch_project_root, "data")

.test_units <- c("METS_IR", "FI", "METS_IR_FI")

config <- list(
  project = list(
    name = "CMM_METSIR_FI_Kmeans_CHARLS",
    disease = "CMM",
    disease_code = "71",
    study_type = "incidence",
    literature_pmid = "s12933-026-03467-8",
    database = "CHARLS",
    root = .block_repo_root,
    output_dir = .batch_project_root,
    use_step_prefixed_block_dirs = TRUE,
    block_steps_prefix = "step",
    mirror_pub_outputs_to_root = TRUE,
    analysis_group = "Incident CMM",
    reference_group = "No incident CMM"
  ),
  data = list(
    rawdata_path = file.path(.data_dir, "\u559d\u6c64_\u57fa\u7ebf\u961f\u5217_\u6309\u6587\u732e_9285.csv"),
    rawdata_obj = NULL,
    id_column = "ID",
    outcome_column = "event_base",
    strip_id_columns_after_imputation = character(0)
  ),
  incidence = list(outcome_var = "event_base", index_var = "METS_IR_FI"),
  logistic = list(index_var = "METS_IR_FI"),
  survival = list(index_var = "METS_IR_FI"),

  # 年龄切点依据: reports/disease_age_cutoff_cmm_charls.md; 文献 Table 4 用 60
  subgroup = list(
    enable = TRUE,
    var_source = "required",
    required_subgroup_vars = c("Age", "Gender", "Drink", "Smoke", "Hypertension",
                               "Liver_disease", "Kidney_disease", "Dyslipidemia",
                               "Glucose_lowering", "Antihypertensive", "Lipid_lowering"),
    age_cutoff = 60L,
    continuous_index_mode = "per_sd",
    forest_n_source = "full_stratum",
    level_order = list(Age_Group = c("< 60", "\u2265 60"))
  ),

  cmm_metsir_fi = list(
    enable = TRUE,
    pool_csv = file.path(.data_dir, "\u559d\u6c64_\u7eb5\u5411\u4e3b\u4ef6_\u5168\u6c60_17708.csv"),
    baseline_csv = file.path(.data_dir, "\u559d\u6c64_\u57fa\u7ebf\u961f\u5217_\u6309\u6587\u732e_9285.csv"),
    landmark_csv = file.path(.data_dir, "\u559d\u6c64_landmark\u961f\u5217_\u6309\u6587\u732e_5835.csv"),
    drop_missing_age = TRUE,
    min_age = 18L,
    force_k = 3L,
    seed = 2026L,
    nstart = 25L,
    paper_model2_glucose_lowering = TRUE,
    success_require_exposure_sig = FALSE
  ),

  analysis_exclusion = list(
    enable = TRUE,
    disease_vars = c(
      "glu_w1", "glu_w3", "hba1c_w1", "hba1c_w3",
      "cmm1_dm", "cmm1_heart", "cmm1_stroke",
      "cmm_status_w1", "cmm_status_w2", "cmm_status_w3", "cmm_status_w4", "cmm_status_w5",
      "rx_glucose_w1"
    ),
    protect_vars = c(
      "Age", "Gender", "Marital", "Residence", "Education", "Smoke", "Drink",
      "Hypertension", "Liver_disease", "Kidney_disease", "Dyslipidemia",
      "Antihypertensive", "Lipid_lowering", "Glucose_lowering",
      "METS_IR_w1", "METS_IR_w3", "FI_w1", "FI_w3",
      "METS_IR_FI_w1", "METS_IR_FI_w3",
      "cum_METS_IR", "cum_FI", "cum_METS_IR_FI",
      "event_base", "time_base", "event_land", "time_land", "BMI"
    ),
    # METS-IR 公式使用血糖，属暴露定义而非把血糖当协变量；禁止因此整指标跳过
    exclude_exposure_if_uses_disease_var = FALSE
  ),

  imputation = list(
    method = "cart",
    m = 5L,
    max_iter = 5L,
    seed = 2026L,
    complete_action = 1L,
    rubin_pool = TRUE
  ),

  pub_digits = list(est = 3L, p = 3L, desc = 2L, pct = 1L, cutoff = 3L,
                    int_big_mark = TRUE, desc_trim = TRUE, p_style = "fixed"),
  pub_figures = list(export_png = FALSE, export_tiff = FALSE),
  # 本套路自带文献全套表图收口。禁止通用单库发病图序把 Fig2-5 当箱线/中介清掉。
  pub = list(
    self_pub_finalize = TRUE,
    curate_incidence_figures = FALSE,
    write_index_summary_results = FALSE,
    write_summary_results = FALSE,
    write_midterm = FALSE,
    auto_qc = TRUE
  ),

  study_batch = list(
    output_base = .batch_project_root,
    units = .test_units,
    unit_mode = "index",
    parallel_workers = "auto",
    skip_existing = FALSE,
    fail_policy = "continue",
    prune_failed_on_finish = TRUE,
    worker_script = "run/study/run_study_batch_worker.R",
    shared_ck_alias = "cmm_charls_ingest",
    finalize_blocks = c("cmm_project_finalize")
  ),

  feishu = list(
    enable = TRUE,
    app_token = Sys.getenv("FEISHU_WORKPLAN_APP_TOKEN", "RBjfb2iwmamW14s4WhKcS7kwnie")
  ),
  # 锁定文献三暴露完全复现，不是候选指标查新筛选；查重会删掉论文自身的 FI / METS-IR。
  pubmed_novelty = list(enable = FALSE),
  plot = list(font_family = "Times New Roman")
)

pipeline_shared <- list(
  name = "cmm_metsir_fi_shared",
  blocks = c("cmm_charls_ingest"),
  checkpoint = list(
    enable = TRUE,
    dir = file.path(.batch_project_root, "checkpoints", "_shared", "main")
  )
)

pipeline_unit <- list(
  name = "cmm_metsir_fi_unit",
  blocks = c(
    "cmm_kmeans_assign",
    "cmm_cox_assoc",
    "cmm_roc_nri_dca",
    "cmm_index_finalize"
  ),
  checkpoint = list(enable = TRUE)
)

config$pipeline_unit <- pipeline_unit
pipeline <- pipeline_shared
