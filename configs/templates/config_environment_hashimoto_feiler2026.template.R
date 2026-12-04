###############################################################################
#  config_environment_hashimoto_feiler2026.R
#  桥本 DN × 环境暴露（Feiler Environ Res 2026 方法迁移）
#  地基：发病 + 环境算法后缀；协变量 UV→VIF→DAG；强制 Age+Gender
#  入口：run/environment/run_environment_hashimoto_feiler2026_batch.R
###############################################################################

.batch_project_root <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
.batch_raw_dir      <- file.path(.batch_project_root, "data", "RawData")
.batch_ck_root      <- file.path(.batch_project_root, "checkpoints")
.batch_out_root     <- file.path(.batch_project_root, "by_unit", "Hashimoto_Env_Feiler2026")

config <- list(

  data = list(
    raw_dir          = .batch_raw_dir,
    rawdata_path     = file.path(.batch_project_root, "data", "D03_EnvResult_Hashimoto_Env.RData"),
    rawdata_obj      = "EnvResult",
    outcome_path     = NULL,
    outcome_column   = "DN",
    id_column        = "SEQN",
    strip_id_columns_after_imputation = c("SEQN")
  ),

  project = list(
    name                         = "Hashimoto_Environment_Feiler2026",
    disease                      = "Hashimoto",
    disease_cn                   = "桥本甲状腺炎",
    database                     = "NHANES",
    database_type                = "NHANES",
    study_type                   = "incidence",
    classification_mode          = "binary",
    analysis_group               = "Hashimoto",
    reference_group              = "No Hashimoto",
    output_dir                   = .batch_out_root,
    use_step_prefixed_block_dirs = TRUE,
    block_steps_prefix           = "step",
    mirror_pub_outputs_to_root   = TRUE,
    root                         = NULL
  ),

  hashimoto_env_assemble = list(
    enable              = TRUE,
    raw_dir             = .batch_raw_dir,
    baseline_pattern    = "^D01_baseline_NHANES.*\\.RData$",
    baseline_obj        = "baseline",
    exposure_sav        = "enviroment-factors.sav",
    exposure_code_rdata = "Envrioment_code.RData",
    exposure_code_obj   = "Envrioment_code",
    outcome_csv_pattern = "\u6865\u672c|\u7532\u72b6\u817a|Hashimoto|DN",
    id_column           = "SEQN",
    baseline_id_column  = "ID",
    outcome_column      = "DN",
    analysis_group      = "Hashimoto",
    reference_group     = "No Hashimoto",
    weight_primary      = "WTSA2YR",
    weight_fallback     = "WTSVOC2Y",
    creat_col           = "UrineCreatinine",
    creat_alias         = "URXUCR",
    adjust_urine_creat  = TRUE,
    # 列缺失>40%整列剔；按人删默认关（若开须写 toxin_row_missing_vars）
    toxin_col_missing_threshold = 0.40,
    toxin_row_missing_threshold = NULL,
    toxin_row_missing_vars = NULL,
    save_merged         = TRUE,
    merged_obj          = "EnvResult",
    merged_filename     = "D03_EnvResult_Hashimoto_Env.RData"
  ),

  environment_parent_sum = list(
    enable         = TRUE,
    code_from_ctx  = TRUE,
    family_col     = "Family",
    label_col      = "Labels",
    min_members    = 2L,
    prefix         = "Sum_",
    scale          = "raw",
    run_logistic   = TRUE,
    table_filename = "Table_Parent_Sum_OR_Exploratory.xlsx",
    fig_filename   = "Figure_2_Parent_Sum_Forest_Exploratory.pdf"
  ),

  dag_minimal_adjust = list(
    enable         = TRUE,
    force_keep     = c("Age", "Gender"),
    gender_aliases = c("Gender", "Sex"),
    input_from     = "vif_screen_pass",
    forbid_vars    = c(
      "UrineCreatinine", "Urine_Creatinine", "URXUCR",
      "Thyroid_stimulating_hormone",
      "Thyroxine_free", "Thyroxine_free_T4", "Thyroxine_total_T3",
      "Thyroxine_total_T4", "Triiodothyronine_T3_free",
      "LBXATG", "LBXTPO", "DN", "Group"
    ),
    export_table   = TRUE,
    draw_schematic = TRUE,
    table_filename = "Table_DAG_Minimal_Adjustment_Set.xlsx",
    fig_filename   = "Figure_S3_DAG_Adjustment.pdf"
  ),

  analysis_exclusion = list(
    enable = TRUE,
    # 多毒物 ExWAS：无单一复合 index_var；只硬排除疾病/甲状腺泄漏列
    allow_no_index = TRUE,
    disease_vars = c(
      "DN", "Group", "LBXATG", "LBXTPO",
      "Thyroid_stimulating_hormone",
      "Thyroxine_free", "Thyroxine_free_T4",
      "Thyroxine_total_T3", "Thyroxine_total_T4",
      "Triiodothyronine_T3_free"
    ),
    exclude_exposure_if_uses_disease_var = TRUE,
    protect_vars = character(0)
  ),

  incidence = list(
    outcome_var        = "DN",
    index_var          = NULL,
    index_exclude_vars = NULL
  ),

  environment = list(
    voc_col_pattern   = "^(URX|LBX)",
    voc_exclude_fixed = c("URXUCR", "URXUMA", "URXU_SG", "URXHEM", "URXPHE")
  ),

  prediction = list(
    index_vars                          = NULL,
    keep_index_vars_in_regression_table = FALSE
  ),

  logistic = list(index_var = NULL),

  nhanes = list(
    survey_weight    = "new_Weight",
    survey_cluster   = "SDMVPSU",
    survey_strata    = "SDMVSTRA",
    auto_new_weight  = FALSE,
    # cutoff_index_var 由 assemble 写入首个 URX*；禁止用 LBXATG/LBXTPO
    cutoff_index_var = NULL,
    exclude_cols     = c(
      "ID", "SEQN", "WTINT2YR", "WTMEC2YR", "WTMEC4YR", "WTSAF2YR", "WTSAF4YR",
      "WTSVOC2Y", "WTSC2YR", "WTSA2YR", "WTSB2YR", "WTSOG2YR", "WTDRD1", "WTDR2D",
      "SDMVPSU", "SDMVSTRA", "Source_File", "cycle", "new_Weight",
      "LBXATG", "LBXTPO", "UrineCreatinine", "URXUCR"
    )
  ),

  plot = list(font_family = "Times New Roman"),

  pub_digits = list(
    est = 3L, p = 3L, desc = 3L, cutoff = 3L,
    int_big_mark = TRUE, desc_trim = TRUE, p_style = "fixed"
  ),

  data_clean = list(
    # 临床列 30%；环境毒物留给 process_environment LOD/缺失筛（多数 VOC 周期不全）
    missing_threshold     = 0.3,
    env_missing_threshold = 0.3,
    age_filter            = NULL,
    drop_columns          = NULL
  ),

  column_mapping = list(
    enable        = TRUE,
    database_type = "NHANES"
  ),

  imputation = list(
    missing_col_threshold = 0.2,
    method                = "cart",
    m                     = 5L,
    max_iter              = 5L,
    seed                  = 1234L,
    complete_action       = 1L,
    rubin_pool            = TRUE,
    export_missing_fig    = TRUE,
    export_table_s1       = TRUE
  ),

  baseline_nhanes = list(
    sig_cutoff                   = 0.05,
    pause_enable                 = FALSE,
    pause_on_weighted_table_fail = FALSE,
    pause_on_min_sig_vars        = FALSE,
    pause_min_sig_vars           = 3L
  ),

  univariate_nhanes = list(
    sig_cutoff            = 0.05,
    screening_cutoff      = 0.1,
    excluded_predictors   = NULL,
    pause_enable          = FALSE,
    pause_on_min_sig_vars = FALSE,
    pause_min_sig_vars    = 3L
  ),

  multicollinearity = list(
    vif_threshold_strict    = 4,
    vif_threshold_loose     = 10,
    vif_threshold_hard_drop = 50,
    min_vars_threshold      = 0,
    exclude_vars            = c("ID", "SEQN"),
    export_full_vif_table   = TRUE,
    anthropometric_vif_resolution = list(
      enable = TRUE,
      vars = c("BMI", "Weight", "Height", "Waist_circumference"),
      protect_vars = character(0),
      prefer_drop_one_order = c("Weight", "Height", "Waist_circumference"),
      apply_in_screen_only = FALSE
    ),
    screen = list(
      table_title = "Weighted Multicollinearity Analysis (VIF, univariate p<0.1 screen, NHANES)",
      csv_name    = "VIF_check_screen_weighted.csv"
    )
  ),

  environment_process = list(
    id_column                     = "SEQN",
    missing_percentage_cutoff     = 0.3,
    below_limit_percentage_cutoff = 0.8,
    seed                          = 123L,
    mice_m                        = 5L,
    mice_method                   = "pmm",
    export_stats                  = TRUE
  ),
  process_environment_data = list(),

  environment_voc_clinical_gate = list(
    enable                              = TRUE,
    voc_gate_mode                       = "univariate_vif",
    voc_univariate_source               = "voc_survey",
    voc_univariate_p_cutoff             = 0.05,
    # TRUE = 单因素显著且 OR<=1（保护向）不入门禁/混合物；可配 voc_univariate_adjust_vars
    voc_univariate_exclude_or_below_one = TRUE,
    voc_univariate_adjust_vars          = c("Age", "Gender"),
    # TRUE = 另要求 lean Model2 P<cutoff 且 OR>1（入模全显著）；IQR 后再终裁
    voc_require_model2_sig              = TRUE,
    voc_model2_sig_p_cutoff             = 0.05,
    voc_model2_sig_or_gt_one            = TRUE,
    voc_model2_sig_log2                 = TRUE, # 与 Fig1 per-doubling 同口径
    refresh_design                      = TRUE,
    require_pass_for_lasso              = TRUE,
    propagate_to_select_vocs            = TRUE,
    voc_vif_enable                      = TRUE,
    voc_vif_threshold                   = 4,
    voc_vif_min_keep                    = 2L,
    voc_cor_enable                      = TRUE,
    voc_cor_threshold                   = 0.70,
    voc_cor_method                      = "spearman",
    voc_cor_mode                        = "iterative",
    voc_cor_min_keep                    = 2L,
    require_table1                      = FALSE,
    require_univariate                  = TRUE,
    min_pass_vocs                       = 2L
  ),

  # Feiler §2.1: after clinical_gate, IQR only on gate-passed exposures
  remove_outliers = list(
    enable      = TRUE,
    mode        = "feiler",
    cols_source = "clinical_gate",
    target_cols = NULL,
    low_prob    = 0.25,
    high_prob   = 0.75,
    iqr_factor  = 3.0
  ),

  environment_characteristics = list(
    stats_source        = "ctx",
    stats_id_col        = "SEQN",
    table_title         = "Table S1. Characteristics of Environmental Contaminants"
  ),

  voc_correlation = list(
    method       = "spearman",
    cor_method   = "spearman",
    sig_cutoff   = 0.05,
    fig_filename = "Figure_S2_VOC_Correlation.pdf"
  ),

  # Feiler 迁移：协变量 UV→VIF→DAG；暴露由本块四分位 GLM 筛，不跑 lasso_environment_voc
  glm_environment_quartile = list(
    model1_factors        = NULL,
    model2_factors        = NULL,
    use_final_covariates  = TRUE,
    per_voc_covariates    = FALSE,
    match_lasso_vocs      = FALSE,
    require_lasso_passed  = FALSE,
    min_select_vocs       = 4L,
    screening_p_threshold = 0.05,
    table_filename        = "Table_S4_GLM_Environment_Selection.xlsx"
  ),

  bkmr_fit = list(
    min_select_vocs = 4L,
    auto_iter       = FALSE,
    min_iter_candidate = 100L,
    max_iter_candidate = 10000L,
    iter_candidate_step = 500L,
    nchains         = 1L,
    # 对齐 Feiler §2.8：10,000 iterations + varsel→PIP
    iter            = 10000L,
    covariates      = NULL,
    family     = "binomial",
    varsel     = TRUE
  ),
  bkmr_analysis = list(
    pip_threshold = 0.5,
    qs_overall = seq(0.25, 0.75, by = 0.05),
    qs_diff = c(0.25, 0.75),
    q_fixed = c(0.25, 0.5, 0.75)
  ),

  rcs_nhanes = list(
    index_var       = NULL,
    model1_factors  = NULL,
    model2_factors  = NULL,
    max_model1_vars = 4L,
    knot_quantiles  = c(0.1, 0.5, 0.9),
    histper         = 25L
  ),

  # 对齐 Feiler §2.7：deciles (q=10) + 1000 bootstrap
  qgcomp_environment = list(q = 10L, B = 1000L, covariates = NULL),

  subgroup_environment_or = list(
    stratify_col = "Gender",
    strata_levels = c("Male", "Female")
  ),

  attrition = list(
    outcome_breakdown = TRUE,
    config_steps_only = TRUE,
    steps = list(
      list(label = "Linked baseline and outcome (DN available)"),
      list(label = "Complete DN outcome"),
      list(label = "Linked environment exposure table"),
      list(label = "Positive survey weight (WTSA2YR)"),
      list(label = "Positive urine creatinine (UrineCreatinine)"),
      list(label = "Toxin row-missing <= 33%"),
      list(label = "Analytic cohort")
    )
  ),

  feishu = list(
    enable                = TRUE,
    app_id                = Sys.getenv("FEISHU_APP_ID", ""),
    app_secret            = Sys.getenv("FEISHU_APP_SECRET", ""),
    app_token             = Sys.getenv("FEISHU_BITABLE_APP_TOKEN", "RBjfb2iwmamW14s4WhKcS7kwnie"),
    table_id              = Sys.getenv("FEISHU_BITABLE_TABLE_ID", ""),
    literature_default    = "Feiler 2026 Environ Res — phthalates x vaccine Abs → Hashimoto DN env methods",
    project_id            = "environment_v2_42248383_hashimoto",
    owner_default         = Sys.getenv("FEISHU_OWNER", ""),
    push_on_worker_finish = TRUE,
    push_on_batch_summary = TRUE,
    disease_label         = "Hashimoto_Env",
    protocol_label        = "environment_v2_42248383",
    table_success_id      = Sys.getenv("FEISHU_BITABLE_TABLE_SUCCESS_ID", ""),
    table_failure_id      = Sys.getenv("FEISHU_BITABLE_TABLE_FAILURE_ID", "")
  ),

  environment_batch = list(
    voc_vars          = NULL,
    parallel_workers  = NULL,
    skip_existing     = TRUE,
    output_base       = .batch_out_root,
    shared_ck_base    = file.path(.batch_ck_root, "_shared", "main"),
    ram_per_worker_gb = 2.5,
    cpu_headroom      = 2L,
    ram_headroom_gb   = 4.0,
    # 共享层已含 BKMR；RCS 可选并行（默认仍跑）
    run_rcs_workers   = TRUE,
    subgroup_strata = list(
      list(stratify_col = "Gender", strata_levels = c("Male", "Female"),
           table_filename = "Table_S_Subgroup_Gender.xlsx"),
      list(stratify_col = "Race",
           strata_levels = c("Mexican American", "Non-Hispanic Black",
                             "Non-Hispanic White", "Other Hispanic", "Other Race"),
           table_filename = "Table_S_Subgroup_Race.xlsx")
    )
  ),

  methods = list(
    kind = "environment_feiler_hashimoto",
    survey_weight_formula = "new_Weight = WTSA2YR / C; C = number of 2-year cycles in analytic sample (2011-2012 urine env subsample A)",
    creatinine_adjust = "urine URX* / UrineCreatinine * 100 before LOD/log; serum LBX* not creatinine-adjusted",
    covariate_path = "univariate (p<0.1) -> VIF screen -> DAG minimal set with forced Age+Gender"
  )
)

pipeline_shared <- list(
  name   = "hashimoto_env_shared",
  blocks = c(
    "hashimoto_env_assemble",
    "data_clean",
    "column_mapping",
    "analysis_exclusion",
    "imputation",
    "obj",
    "baseline_nhanes",
    "univariate_nhanes",
    "multicollinearity_nhanes_screen",
    "dag_minimal_adjust",
    "process_environment_data",
    "environment_parent_sum",
    "environment_voc_clinical_gate",
    "remove_outliers",
    "glm_environment_quartile",
    "bkmr_fit",
    "bkmr_analysis",
    "environment_characteristics",
    "voc_correlation"
  ),
  render_tables_after = c(
    "imputation",
    "baseline_nhanes",
    "univariate_nhanes",
    "multicollinearity_nhanes_screen",
    "dag_minimal_adjust",
    "environment_parent_sum",
    "environment_voc_clinical_gate",
    "glm_environment_quartile",
    "bkmr_analysis",
    "environment_characteristics"
  ),
  render_figures_after = c(
    "imputation",
    "dag_minimal_adjust",
    "voc_correlation",
    "bkmr_analysis"
  ),
  dual_db = list(enable = FALSE),
  checkpoint = list(enable = TRUE, dir = file.path(.batch_ck_root, "_shared", "main"))
)

pipeline_voc_batch <- list(
  name   = "hashimoto_env_voc_rcs",
  blocks = c("rcs_nhanes"),
  render_figures_after = c("rcs_nhanes"),
  dual_db = list(enable = FALSE),
  checkpoint = list(enable = TRUE, dir = NULL)
)

pipeline_tail <- list(
  name   = "hashimoto_env_tail",
  blocks = c("qgcomp_environment", "subgroup_environment_or", "attrition_flowchart"),
  render_tables_after = c("qgcomp_environment", "subgroup_environment_or"),
  render_figures_after = c("attrition_flowchart"),
  dual_db = list(enable = FALSE),
  checkpoint = list(enable = TRUE, dir = file.path(.batch_ck_root, "_shared", "main"))
)

pipeline <- list(
  name   = "hashimoto_environment_feiler2026_full",
  blocks = c(pipeline_shared$blocks, "rcs_nhanes", pipeline_tail$blocks),
  render_tables_after = unique(c(
    pipeline_shared$render_tables_after, pipeline_tail$render_tables_after
  )),
  render_figures_after = unique(c(
    pipeline_shared$render_figures_after, "rcs_nhanes",
    pipeline_tail$render_figures_after
  )),
  dual_db = list(enable = FALSE),
  checkpoint = list(enable = TRUE, dir = file.path(.batch_ck_root, "full_run"))
)
