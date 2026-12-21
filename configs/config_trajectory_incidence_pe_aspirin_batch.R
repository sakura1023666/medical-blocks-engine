###############################################################################
# config_trajectory_incidence_pe_aspirin_batch.R
# 子痫前期 × 血常规炎症联合轨迹发病（304；阿司匹林高危 + 正常参照）
#
# 决策树: Decisiontree/decision_tree_trajectory_incidence_pe_aspirin.md
# 对标方法: Liu et al. Cardiovasc Diabetol 2026;25:207（换病/换暴露）
# 入口:
#   1) Rscript run/trajectory_incidence/prepare_pe_aspirin_master.R
#   2) Rscript run/trajectory_incidence/resolve_pe_aspirin_covariates.R   # UV→VIF 锁 M3/M4
#   3) Rscript run/trajectory_incidence/run_trajectory_incidence_pe_aspirin_batch.R --workers 2
#      → units = anchor_SII / anchor_NLR / anchor_PLR（各 2 套联合，文献全流程图表）
###############################################################################

# Windows R-4.5.1 必须用盘符路径。feishu .env 常写 /mnt/g，normalizePath 会落到 E:/mnt/g 假目录。
.is_win_r <- identical(.Platform$OS.type, "windows")
.win_drive_path <- function(p) {
  p <- if (is.null(p) || !length(p)) "" else as.character(p)[1L]
  if (!nzchar(p)) return(p)
  if (.is_win_r) {
    p <- sub("^/mnt/g/", "G:/", p)
    p <- sub("^/mnt/e/", "E:/", p)
    p <- sub("^/mnt/c/", "C:/", p)
  }
  p
}
.block_repo_root <- {
  env <- .win_drive_path(Sys.getenv("BLOCK_REPO_ROOT", ""))
  if (nzchar(env) && dir.exists(env)) env
  else if (.is_win_r || dir.exists("E:/01block/01Block-new-Final")) "E:/01block/01Block-new-Final"
  else if (dir.exists("/mnt/e/01block/01Block-new-Final")) "/mnt/e/01block/01Block-new-Final"
  else "E:/01block/01Block-new-Final"
}
.block_result_root <- {
  env <- .win_drive_path(Sys.getenv("BLOCK_RESULT_ROOT", ""))
  if (nzchar(env) && dir.exists(env)) env
  else if (.is_win_r || dir.exists("G:/02block_result")) "G:/02block_result"
  else if (dir.exists("/mnt/g/02block_result")) "/mnt/g/02block_result"
  else "G:/02block_result"
}

.project_root <- file.path(.block_result_root, "27_eclampsia", "Trajectory_incidence_42402573")
.raw_rds      <- file.path(.project_root, "data", "master_wide.rds")
.batch_root   <- file.path(.project_root, "Output", "Joint_Trajectory_PE_Batch")

# UV→VIF 锁定后的 model_sets（resolve 脚本写出；缺则用下方候选上限）
.resolved_ms <- file.path(.project_root, "Data", "model_sets_uv_vif.rds")
.model_sets_default <- list(
  # M1 不调整；M2 人口学；M3/M4 为 UV→VIF 通过后的分层上限（resolve 后收窄）
  model1 = character(0),
  model2 = c("Age", "Primiparity"),
  model3 = c("Age", "Primiparity",
             "Chronic_HTN", "Pregestational_DM", "CKD_history",
             "Autoimmune", "Multiple_gestation", "IVF"),
  model4 = c("Age", "Primiparity",
             "Chronic_HTN", "Pregestational_DM", "CKD_history",
             "Autoimmune", "Multiple_gestation", "IVF",
             "Aspirin", "Aspirin_adherence", "Obesity", "BMI", "MAP")
)
if (file.exists(.resolved_ms)) {
  .ms <- readRDS(.resolved_ms)
  if (is.list(.ms) && length(.ms)) {
    for (nm in names(.ms)) .model_sets_default[[nm]] <- .ms[[nm]]
  }
}

# 对标 Liu 2026：1 锚 + 2 伴随 → 2 套联合；三锚各跑一遍全流程（非 C(3,2) 穷举当三篇）
# 锚在前（图面板左/右顺序）；NLR_SII 与 SII_NLR 指标相同但锚角色/展示序不同
.config_anchor_bundles <- list(
  anchor_SII = list(
    SII_NLR = c("SII", "NLR"),
    SII_PLR = c("SII", "PLR")
  ),
  anchor_NLR = list(
    NLR_SII = c("NLR", "SII"),
    NLR_PLR = c("NLR", "PLR")
  ),
  anchor_PLR = list(
    PLR_SII = c("PLR", "SII"),
    PLR_NLR = c("PLR", "NLR")
  )
)
.config_index_pairs_all <- do.call(c, unname(.config_anchor_bundles))
.config_unit_anchor_map <- c(anchor_SII = "SII", anchor_NLR = "NLR", anchor_PLR = "PLR")

config <- list(
  project = list(
    name = "PE_Joint_Trajectory_Incidence_Aspirin",
    disease = "preeclampsia",
    disease_code = "27",
    study_type = "incidence",
    literature_pmid = "42402573",
    literature_method_ref = "Liu2026_CVD_GBMTM_joint_traj",
    database = "Prospective_PE_cohort",
    root = .block_repo_root,
    output_dir = .batch_root
  ),

  data = list(
    rawdata_path = .raw_rds,
    rawdata_obj  = "master",
    id_column    = "id"
  ),

  imputation = list(
    enable = TRUE,
    method = "mice",
    m = 5L,                  # 小样本；铁律 m>=5（原文 CVD 用 20，本课题降 5 并 Methods 写实）
    maxit = 20L,
    seed = 42L,
    fit_on = "all",
    rubin_pool = TRUE,
    complete_action = 1L
  ),

  joint_trajectory = list(
    id_column = "id",
    waves = c(1L, 2L, 3L),             # T1/T2/T3
    wave_suffix = "_w",
    recompute_indices = FALSE,         # master 已含 SII/NLR/PLR 三波
    age_filter = NULL,                 # 妊娠队列；不作 age>=50

    index_pairs_all = .config_index_pairs_all,
    # batch：每 unit=一锚包（2 套联合）；worker 经 unit_pair_map 注入
    index_pairs = .config_index_pairs_all,
    group_col_prefix = "grp_",

    k_range = 2:6,                     # 可发表：与原文同类 K 扫描；软门控仍砍退化类
    poly_degree = 2L,
    n_start = 100L,                    # 可发表强度：随机起始 100（非冒烟 10）
    seed = 42L,
    force_K = NULL,
    force_K_by_system = list(),
    avepp_min = 0.70,
    min_prop_floor = 0.05,

    prevalent_exclude = list(),        # 无基线现患 CVD 链

    # 妊娠无「前 2 年」口径；敏感性跳过 S1（见 sensitivity$items）
    exclude_first_years = NULL,
    outcome = list(
      primary = list(
        name = "pe",
        event_col = "pe_event",
        time_col = "pe_time_gw",
        visit_time_cols = c("tvisit_w1", "tvisit_w2", "tvisit_w3")
      ),
      secondaries = list()
    ),

    # Fine-Gray：竞争 = 分娩时仍未 PE（列名沿用 death_*，Methods 写实语义）
    competing_risk = list(
      enable = TRUE,
      cause = 1L, cencode = 0L, death_cause = 2L,
      death_event_col = "death_event",
      death_time_col  = "death_time_m",
      death_cause_icd_col = NULL,
      main_cause_regex = NULL,
      competing_is_all_cause = FALSE,
      note = "Competing event = delivery without PE (gestational-week scale); NOT non-CVD death."
    ),

    # 协变量：UV→VIF（见 resolve_pe_aspirin_covariates.R）；非原文 a priori
    covariate_select = list(
      method = "uv_vif",
      p_cutoff = 0.05,
      vif_cutoff = 5,
      pool = c("Aspirin", "Aspirin_adherence", "BMI", "Obesity",
               "Chronic_HTN", "Pregestational_DM", "CKD_history",
               "Autoimmune", "Multiple_gestation", "IVF", "MAP"),
      tier_m3 = c("Chronic_HTN", "Pregestational_DM", "CKD_history",
                  "Autoimmune", "Multiple_gestation", "IVF"),
      tier_m4 = c("Aspirin", "Aspirin_adherence", "Obesity", "BMI", "MAP")
    ),

    model_sets = .model_sets_default,

    subgroup = list(
      # 年龄切点依据：高龄初产/产科常用 35 岁
      vars = c("Age_Group", "Aspirin", "Chronic_HTN", "Pregestational_DM"),
      age_cutoff = 35L,
      model = "model4",
      min_events = 8L,                 # 小样本放宽；0 事件层 → NE
      p_interaction = TRUE,
      level_order = list(Age_Group = c("< 35", "\u2265 35")),
      layer_dropv = list(
        Age_Group = c("Age", "age"),
        Aspirin = "Aspirin",
        Chronic_HTN = "Chronic_HTN",
        Pregestational_DM = "Pregestational_DM"
      )
    ),

    sensitivity = list(
      model = "model4",
      visit_cols = NULL,
      interval_half_months = 2L,       # 孕周尺度近似窗（非年）
      # 无 S1（前2年）；无 S6 降糖降脂列则引擎跳过
      items = c("S0_main", "S3_exclude_DM", "S4_exclude_HBP",
                "S5_complete_case", "S7_PP_weighted",
                "S8_cloglog_interval",
                "S9a_linear_time", "S9b_cubic_time", "S10_cross_class"),
      # 列名映射到引擎敏感性别名（若块内认 dm_d/hbp_d）
      exclude_dm_col = "Pregestational_DM",
      exclude_hbp_col = "Chronic_HTN"
    ),

    discrimination = list(
      enable = TRUE,
      base_model = "model4",
      horizons_months = c(32L, 37L),   # 孕周尺度（字段名沿用引擎）
      n_boot = 200L, seed = 42L
    ),

    pub = list(
      delivery_root = NULL,
      # 连续协变量在前；wave-1 暴露指标由发表表放到最下方
      table1_cont = c("Age", "BMI", "MAP", "SBP", "DBP",
                      "SII_w1", "NLR_w1", "PLR_w1"),
      table1_cat = c("Primiparity", "Aspirin", "Obesity", "Chronic_HTN",
                     "Pregestational_DM", "CKD_history", "Autoimmune",
                     "Multiple_gestation", "IVF"),
      table1_labels = c(
        Age = "Age, years",
        Primiparity = "Primiparity",
        Aspirin = "Low-dose aspirin",
        Aspirin_adherence = "Aspirin adherence",
        BMI = "BMI, kg/m\u00b2",
        SII_w1 = "SII, wave 1",
        NLR_w1 = "NLR, wave 1",
        PLR_w1 = "PLR, wave 1",
        SBP = "SBP, mmHg",
        DBP = "DBP, mmHg",
        Obesity = "Obesity",
        Chronic_HTN = "Chronic hypertension",
        Pregestational_DM = "Pregestational diabetes",
        CKD_history = "Chronic kidney disease history",
        Autoimmune = "Autoimmune disease",
        Multiple_gestation = "Multiple gestation",
        IVF = "IVF",
        MAP = "MAP, mmHg",
        Group_ABC = "Enrollment group"
      ),
      fig3_lock_note = TRUE,
      # 结局时间 = 孕周；Fig4 横轴用原始孕周，不用检查波次拉伸
      km_time_scale = "raw",
      # 三锚包均为正式筛选；不再把某一对标成 Exploratory
      exploratory_index_note = FALSE,
      # 交付编号强制对齐 Liu 2026 Fig1–5 / Table1–3 / ST1–8（非引擎旧 Fig2=KM 编号）
      liu2026_align = TRUE
    )
  ),

  analysis_exclusion = list(
    disease_vars = c(
      "pe_event", "pe_time_gw", "Group_ABC", "History_PE", "Family_PE",
      "death_event", "death_time_m"
    ),
    exclude_exposure_if_uses_disease_var = FALSE,
    protect_vars = c("Age", "Primiparity", "Aspirin", "BMI", "Obesity", "MAP")
  ),

  study_batch = list(
    output_base = .batch_root,
    # 三锚包 × 各 2 套联合；每包一份 summary_results（对齐文献 Fig1–5 / Table1–3 / ST）
    units = c("anchor_SII", "anchor_NLR", "anchor_PLR"),
    unit_mode = "index_pair",
    unit_pair_map = .config_anchor_bundles,
    unit_anchor_map = as.list(.config_unit_anchor_map),
    parallel_workers = 2L,
    skip_existing = TRUE,
    worker_script = "run/study/run_study_batch_worker.R",
    shared_ck_alias = NULL,
    allow_missing_shared_ck = TRUE,   # 共享层无 blocks；unit 自读 master
    prune_failed_on_finish = FALSE,   # 先保留 failed 便于排错；成功后再开
    project_root = .block_repo_root
  ),

  feishu = list(
    # TableIdNotFound 时关闭，避免 worker 尾噪声；跑通后再开
    enable = FALSE,
    app_token = Sys.getenv("FEISHU_WORKPLAN_APP_TOKEN", "RBjfb2iwmamW14s4WhKcS7kwnie")
  ),

  # 小数位对齐对标联合轨迹文献：HR/CI 2 位；描述 2 位保留尾零；P 固定 3 位
  pub_digits = list(est = 2L, p = 3L, desc = 2L, cutoff = 3L,
                    int_big_mark = TRUE, desc_trim = FALSE, p_style = "fixed"),
  pub_figures = list(export_png = FALSE, export_tiff = FALSE, require_vector_pdf = TRUE,
                     max_edge_in = 17, dual_forest_max_edge_in = 22)
)

pipeline_shared <- list(
  name = "pe_traj_shared",
  # master 已由 prepare 脚本生成；共享层可空跑占位
  blocks = character(0),
  checkpoint = list(enable = TRUE,
                    dir = file.path(.batch_root, "checkpoints", "_shared", "main"))
)

pipeline_unit <- list(
  name = "pe_traj_unit",
  blocks = c(
    "tj_data_ingest", "tj_gbmtm_fit", "imputation", "tj_cox_rubin",
    "tj_finegray_rubin", "tj_subgroup", "tj_sensitivity",
    "tj_pub_export", "tj_lit_export"
  ),
  checkpoint = list(enable = TRUE)
)

pipeline <- list(
  name = "pe_traj_full",
  blocks = pipeline_unit$blocks,
  checkpoint = list(enable = TRUE, dir = file.path(.batch_root, "checkpoints", "main"))
)

config$imputation$exclude_from_mice_cols <- unique(c(
  paste0("grp_", names(config$joint_trajectory$index_pairs_all)),
  ".tj_row_id", "pe_event", "pe_time_gw",
  "death_event", "death_time_m",
  "History_PE", "Family_PE", "Group_ABC"
))
.fk <- config$imputation$force_keep_columns
if (is.null(.fk)) .fk <- character(0)
config$imputation$force_keep_columns <- unique(c(.fk, ".tj_row_id", "Age", "Primiparity"))

config$attrition <- list(
  outcome_breakdown = TRUE,
  config_steps_only = TRUE,
  fork_case_label = "Preeclampsia",
  fork_control_label = "No preeclampsia",
  steps = list(
    list(id = "q_start", label = "Enrolled pregnant participants", kind = "include"),
    list(id = "q_index", label = "Baseline inflammation indices computable", kind = "exclude"),
    list(id = "q_final", label = "Analytic cohort", kind = "include")
  )
)
