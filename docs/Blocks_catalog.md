# Blocks 选型目录（写 config 用）

> 生成/同步：`python3 scripts/update_blocks_catalog.py`  ·  日期：2026-12-23  ·  register_block 数：644

分工：`docs/block操作手册.md` = 怎么跑研究；本文件 = **选哪个 block / 改哪些 config 键**；`docs/block_catalog/` = 程序员 search_blocks 只读导出（另一套）。

<!-- MANUAL:HOW_TO_USE -->
## 0. 怎么用这份文档

1. 先看 **§1 研究类型 → 默认套路**，选定 template。
2. 再看 **§5 变体对照**，避免选错 `*_nhanes` / `*_incidence` / `*_prognosis`。
3. 打开对应 template，改【必改】键；**默认不要改** `pipeline$blocks`。
4. 需要核对键名/前置条件时，用 **§8 Block 卡片** 定位，再回读 `Blocks/...` 文件头。
5. 程序员隔离跑批流程见 `docs/block操作手册.md`；本文件只做 **block / config 选型字典**。

约定：
- pipeline 里的名字 = **`register_block` 名**，不是 `.R` 文件名。
- AUTO 段由 `python3 scripts/update_blocks_catalog.py` 重生成；`<!-- MANUAL:... -->` 段可手改并会被保留。
<!-- /MANUAL:HOW_TO_USE -->

<!-- MANUAL:ROUTINES -->
## 1. 研究类型 → 默认套路

| 场景 | 推荐 template | study_type / 备注 | 心智模型 |
|---|---|---|---|
| 交叉滞后（三库/多库发病） | `configs/templates/config_cross_lagged_frailty_batch.template.R` | `46_cross_lagged` | 出版清单固定：Fig1–4 / S1–S5 / S11；表 T1/T2/S1/S3–S8；**必跑**敏感性 S9–S17.1（`phases/PUBLICATION_SLOTS.md`） |
| 双库预后 / 生存 | `configs/templates/config_survival_dual_batch.template.R` | `prognosis` | Cox / KM / 亚组。原流水线保留 |
| 预后 2.0（睡眠×血脂异常×死亡） | `configs/templates/config_prognosis_v2_sleep_dyslipid.template.R` | `prognosis_v2` | 不替换上一行。三库、睡眠范围、2 年窗口、`79_*` |
| 单库 NHANES 发病 | `configs/templates/config_incidence_nhanes_batch.template.R` | `incidence` + 权重 | survey design |
| 竞争风险（卒中等） | `configs/templates/config_competing_risk_stroke_batch.template.R` | competing | `47_competing_risk` |
| IPW 糖尿病-卒中 | `configs/templates/config_ipw_diabetes_stroke_batch.template.R` | IPW | `69_ipw_*` |
| CRM NHANES + MR | `configs/templates/config_crm_nhanes_mr_batch.template.R` | NHANES pub | `64_crm_nhanes_pub` |
| 两阶段 Transformer | `configs/templates/config_two_stage_transformer_stroke.template.R` | TST | `65_two_stage_transformer_stroke` |
| ML 双库 | `configs/templates/config_ml_dual_batch.template.R` | ml | `25_ml_models` 等；发病双库可设 `split_mode=dev_internal_ext`（大库 7:3 + 小库整库外验，单库/预后仍 `per_db_internal`） |
| 环境暴露 / VOC | `configs/templates/config_environment_dkd_batch.template.R` | environment | `35–46` + environment full |
| 轨迹预后 | `configs/templates/config_trajectory_prognosis_batch.template.R` | trajectory | `53_trajectory_*` |

专题设计说明（非选型字典）：`docs/superpowers/specs/`。
<!-- /MANUAL:ROUTINES -->

<!-- MANUAL:GLOBAL_KEYS -->
## 2. 全局 config 地图（跨 block 共用）

| 节 | 常见键 | 谁在用（典型） |
|---|---|---|
| `project` | `study_type`, `classification_mode`, `disease*`, `analysis_group`, `reference_group`, `output_dir`, `use_step_prefixed_block_dirs` | 几乎所有 block |
| `data` | `rawdata_path`, `rawdata_obj`, `id_column`, `outcome_*` | 洗数 / 插补 / 基线 |
| `incidence` | `outcome_var`, `index_var`, `index_*` | 发病 logistic / 单多因素 |
| `survival` | `time_var`, `event_var`, `index_var` | Cox / KM / 预后亚组 |
| `nhanes` | `survey_weight`, `survey_cluster`, `survey_strata`, `exclude_cols` | `*_nhanes*` / weighted |
| `dual_db` | `primary` / `secondary` 路径与映射 | `02_dual_db/*` |
| `ml_batch` / `incidence_batch` | `split_mode`：双 regular 库默认 `dev_internal_ext`（人多库训练/内验、人少库整库外验、冻结主库模型）；含 NHANES 时默认 `per_db_internal` | `24_train_validation` / `27_ml_dual/ml_eval_external` |
| `index` | `enable`, `only`, `skip`, `digits` | `03_index` |
| `column_mapping` | `enable`, `database_type` | `04_column_mappings` |
| `imputation` | `method`, `m`, thresholds | `06_imputation` |
| `data_clean` | `missing_threshold`, `drop_columns` | `05_data_clean` |
| `plot` | `font_family` | 出图块 |
| `covariate_policy` | `force_age`（默认 TRUE）、`force_sex`（默认 FALSE）、`force_include` | VIF / Model1–2 / Gate B |

单块专有键见 §8 卡片的 `config$<block_id>`。
<!-- /MANUAL:GLOBAL_KEYS -->

<!-- MANUAL:PITFALLS -->
## 3. 常见坑（手维）

- `baseline_binary`：分层列必须恰好 2 水平，否则 pause/stop。
- 选 `*_nhanes_weighted` 前确认 `nhanes$survey_*` 列名与 `exclude_cols`。
- 双库：引擎内部槽位仍常称 nhanes(主)/mimic(副)；子目录名跟 `dual_db$*$name`。
- 竞争风险 / IPW / TST：优先整包 template，不要从零拼 `55/69/70/71`。
- 研究区勿手改母版 `pipeline$blocks` 绕过 `add_block`（见操作手册）。
- KM 与 Table 2 必须共用 `pipeline_quartile_factor`（左闭右开）；禁止 `cut(right=TRUE)` 或 28 天 landmark 当总事件。
- Cox/logistic 表 P 值用 `pub_format_p_cell`（p<0.001 写 `<0.001`）；禁止把 `9e-04` 标成 `P<0.0001`。分组列名是 `N (%)` 不是 `Case (%)`。
- 中介 LM Table S8 的 Model1/Model2 必须取 Cox 协变量（`pipeline_mediation_lm_adjustors`），禁止写死下标 `1,15:18`。
- `Ventilation`（ever）与 `Ventilation_Hour`（小时）不得映射成同一列；双库统一用 ever（No/Yes），小时不得进共有列 / Table 1 / Model2。
- `--no-skip` 必须重算 Gate A（删 `gate_a_columns.rds`）并重建共享层；旧缓存若把 `Ventilation_Hour` 当共有列，会把 eICU 的 `Ventilation` 整列滤掉。`--no-skip` 成功后应覆盖已有 `【success】<ix>`，不能因「目标已存在」留下裸名 `by_index/<ix>`。`--sensitivity-only --no-skip` 必须重跑已成功 SA。
- 轻量敏感性默认只有 Yes/No + 年龄（继承插补队列）。`SA_complete_case` 仅当 `sensitivity_suite$complete_case` 显式 TRUE：插补前 `mapped`/`cleaned` listwise（暴露 + 时间/结局 + 锁定 Model1/2）。默认 FALSE，勿默认打开。
- Figure 1 流程图必须走 `pipeline_pdf_device`（cairo_pdf 嵌 Times New Roman）；禁止对 `pdf()` 传 `"Times New Roman"`（Linux 报 unknown family）。
- 发病/预后双库附表：同一角色两库可共用 S 号（`Table S1-eICU` + `Table S1-MIMIC`）。**机器学习双库不合并**时，汇总目录主表与附表全局唯一顺延，禁止两个 Table 1 / 两个 Table S1（`incidence_batch_curate_ml_pub_tables`）；外验 DeLong / NRI 表库标签跟次库（`-CHARLS`），禁止外验内容挂 `-NHANES`；顺延后表内脚注旧表号一并改写。中期 PDF 外验关联只嵌 logistic 表，无该表则省略该节；封面数据集名读 `dual_db` 主/次库展示名，禁止 CHARLS 课题落到默认 KNHANES；WWI/RFM/BRI/Conicity/ePWV 中期公式写指标库原式，不写 Methods 指针句；`项目信息.md` 在 config 写了 `case_literature_pmid` 时保留案例文献节，重出中期不得删失（`ml_dual_write_midterm_report`）。禁止 `compact` 把根目录压成 S1…S22 却打乱角色。森林图禁止整表 `clip=on`，轴端须留白，否则 0.2 的「0」会被裁掉。
- Table S1（插补前后）默认**不**放 `fustatus` / `event_var` / `outcome_column`：S1 在 `prognosis_outcome_landmark` 之前，与主文 28 天 Table 1 存活人数会对不上。勿为「表更全」再写回结局状态行。
- 发病 ML 双库 `split_mode=dev_internal_ext`：课题 config 后半段禁止再写回 `per_db_internal`。次库 `external_all` 时插补不得把 train/test rbind 翻倍。UV/VIF/LASSO 只在主库训练集；Table 2 logistic 仍两库全集。单库套路不走此口径。
- `simple_ROC` 默认 `mode=multivariable`；预后模板默认 `covariate_source=vif_final`（完整 VIF 临床集，不跟 Table 2 Gate C 剪枝短名单）；发病等可用 `locked`（与 Table2/Gate B 一致）。`locked` 在双库 `dual_db_cox_unified_locked` 后优先 `Model2Factors`。锁定/VIF 为空须硬停。ML 管线若把 ROC 放在 VIF 前，模板须显式 `mode=univariate`。预后结局用 `survival$event_var`。
- `plot_cutoff`（Figure S1）默认 `annotate_cutoff=maxstat`：图上标 surv_cutpoint 真实最优点；上游 RCS/配置切点另存，不钉虚线。
- 实验室关联 Table S8：`BAR ~ scale(lab)`，列名须为 `β per 1-SD`；禁止未标准化的原始量纲（PH 等会出现 |β|≈十几）。分位基线 Table S10 须剔除暴露公式组分（BAR→BUN/Albumin）。分段 Cox 表脚注须说明：段内 HR=段内 median high vs low，LLR 可与各段 P 值不一致。
- 双库汇总 `by_index/<ix>/Figures`（含 `【success】*`）**只保留拼图**（`Figure N. …` / `Figure SN. …`）；分库底稿只留在 `<db>/Figures`。`dual_db$combine_figures$remove_singles` 默认 TRUE，拼图后会硬清扫 `-eICU`/`-MIMIC` 单图。禁止把课题一次性 `tmp_*`/`rerun_*.R` 留在引擎根目录当“正式脚本”。
- 汇总 `Figures/`（及交叉滞后 `summary_result/figure`）顶层只保留 `pdf/` `png/` `tiff/` `image_information/`；多库先拼图再导出；TIFF=LZW。
- 小样本问卷 ML：条目 clip / IPAQ 天数 / 锁定划分 / Boruta∩Treebag / Python CV / 宽表+2×4 / 主模型 SHAP / 连续 OR 森林 NE / RCS log10(OR) / LPA 全类曲线走方法块（见 `ml_small_sample_psychometrics_pub_reuse`）；禁止课题编号脚本与 `/tmp` hotfix 当正式入口。DeLong 走 `ml_small_sample_supp` → `pROC::roc.test(method="delong")`，禁止 bootstrap 冒充。SHAP 必须解释主模型；RCS 默认 log10(OR)+4 knots；森林刻度 0.5/1/2/4。
- `image_information/*.md` 全项目统一：`## 图面说明`（详细；纳排图须逐步人数）+ `## 分析上下文`；**禁止**「标识」「技术」两段；入口 `R/pub_figure_export.R`，旧结果补刷 `run/pub/refresh_image_information.R`。
- 强制协变量默认**只 Age**（`covariate_policy$force_age=TRUE`，`force_sex=FALSE`）。Gender 须 UV/MV/VIF 自然入选，或课题显式 `force_sex=TRUE`。
- `exclude_from_models` 默认**不**含 BMI/Weight/Height；人体测量去留交给 VIF / anthropometric 共线性协调。若课题仍要硬踢，再在 `logistic_covariates$exclude_from_models` 显式写出。
- 敏感性勿手写固定场景名单。Yes/No 从两库 Table 1 动态生成（Yes n>50）+ 可配 `age_cutoff`；忽略旧 `scenarios`。轻量只重跑 Table 1/2，目录 `【success】`/`【failed】`，表 S12/S13。
<!-- /MANUAL:PITFALLS -->

<!-- BEGIN AUTO:dir_index -->
## 4. 目录速览（AUTO）

| 目录 | 块数 | register_block（节选） |
|---|---:|---|
| `00_attrition` | 2 | `attrition_flowchart`, `ckm_attrition_flowchart` |
| `01_cumulative_exposure` | 1 | `cum_exposure_build` |
| `02_dual_db` | 5 | `dual_db_column_harmonize`, `dual_db_covariate_harmonize`, `dual_db_logistic_branch_harmonize`, `dual_db_logistic_main_table_realign`, `dual_db_logistic_scheme_harmonize` |
| `03_index` | 1 | `index` |
| `04_column_mappings` | 1 | `column_mapping` |
| `05_data_clean` | 10 | `binary_outcome_cutoff`, `ckm_stroke_data_ingest`, `cmm_charls_ingest`, `data_clean`, `derived_grouping`, `environment_parent_sum`, `hashimoto_env_assemble`, `ipaq_activity_days`, …(+2) |
| `06_imputation` | 5 | `analysis_exclusion`, `imputation`, `prognosis_outcome_landmark`, `skew_log1p`, `trim_index_extreme` |
| `07_baseline` | 11 | `baseline_binary`, `baseline_multiclass`, `baseline_nhanes`, `baseline_node_means`, `baseline_quartile_table1`, `baseline_trajectory_table1`, `baseline_two_arm_means`, `baseline_two_group_means`, …(+3) |
| `08_boxplot` | 2 | `boxplot`, `boxplot_train_validation` |
| `09_univariate` | 4 | `univariate_incidence_binary`, `univariate_incidence_multiclass`, `univariate_nhanes`, `univariate_prognosis` |
| `10_multivariate` | 9 | `multivariate_covariate_resolve`, `multivariate_incidence_binary`, `multivariate_incidence_harmonized`, `multivariate_incidence_multiclass`, `multivariate_linear_continuous`, `multivariate_nhanes`, `multivariate_nhanes_harmonized`, `multivariate_prognosis`, …(+1) |
| `11_vif` | 5 | `multicollinearity`, `multicollinearity_final`, `multicollinearity_nhanes_final`, `multicollinearity_nhanes_screen`, `multicollinearity_screen` |
| `12_correlation` | 2 | `correlation`, `correlation_biomarker_grid` |
| `13_cox` | 22 | `cmm_cox_assoc`, `cmm_cox_kmeans_bundle`, `cox_allcause_sensitivity`, `cox_binary`, `cox_extreme_category_contrast`, `cox_frailty_baseline`, `cox_interaction`, `cox_mixed_effects`, …(+14) |
| `14_logistic` | 31 | `logistic_binary_clogit`, `logistic_binary_glm`, `logistic_binary_glm_rcs`, `logistic_binary_iptw_weighted`, `logistic_binary_nhanes_weighted`, `logistic_binary_nhanes_weighted_rcs`, `logistic_cum_index_bundle`, `logistic_environment_glm`, …(+23) |
| `15_obj` | 1 | `obj` |
| `16_roc` | 5 | `ROC`, `clinical_threshold_dca`, `cmm_roc_nri_dca`, `horizon_roc_youden`, `simple_ROC` |
| `17_cutoff` | 1 | `cutoff` |
| `18_rcs` | 11 | `rcs_after_analysis_filter`, `rcs_ckm_strata_panels`, `rcs_incidence`, `rcs_iptw_weighted`, `rcs_ml_feature_panel`, `rcs_nhanes`, `rcs_ns_continuous`, `rcs_ns_exposure`, …(+3) |
| `19_segmented_cox` | 4 | `segmented_cox_binary`, `segmented_cox_quartile`, `segmented_cox_quintile`, `segmented_cox_tertile` |
| `20_shap` | 4 | `shap`, `shap_dl_mlp`, `shap_glm`, `shap_primary_kernel` |
| `21_subgroup` | 17 | `subgroup_continuous_or_forest`, `subgroup_cox_basic`, `subgroup_cox_binary_strata`, `subgroup_cox_extended`, `subgroup_cox_strata`, `subgroup_environment_or`, `subgroup_incidence`, `subgroup_incidence_continuous`, …(+9) |
| `22_feature_selection` | 12 | `feature_selection_bagged_trees`, `feature_selection_bayesian`, `feature_selection_boruta`, `feature_selection_boruta_treebag_consensus`, `feature_selection_consensus`, `feature_selection_entropy_stepwise`, `feature_selection_lasso`, `feature_selection_lasso_cox`, …(+4) |
| `23_mediation` | 20 | `bayesian_mediation_horizon`, `mediation_bootstrap_ci`, `mediation_chain_bootstrap`, `mediation_chain_cox`, `mediation_cox_chain`, `mediation_ers_environment`, `mediation_incidence`, `mediation_linear_bootstrap`, …(+12) |
| `24_train_validation` | 2 | `train_validation`, `train_validation_locked_split` |
| `25_ml_models` | 37 | `cart_decision_path`, `ml_adaboost`, `ml_aggregate`, `ml_catboost`, `ml_cm_feature_spaces`, `ml_cm_nested_cv`, `ml_cm_score_compare`, `ml_coxboost`, …(+29) |
| `26_ml_performance` | 3 | `ml_small_sample_pub`, `performance_ml`, `performance_ml_combined_2x4` |
| `27_ml_dual` | 11 | `ml_assoc_bundle`, `ml_assoc_covariate_resolve`, `ml_eval_external`, `ml_feature_selection_bundle`, `ml_id_deduplicate`, `ml_inherit_primary_features`, `ml_logistic_multi_index_bundle`, `ml_models_bundle`, …(+3) |
| `28_ml_supplementary` | 1 | `ml_small_sample_supp` |
| `29_shiny` | 2 | `shiny_dynnom`, `shiny_ml_app` |
| `30_trajectory` | 33 | `cftraj_lcmm_episodic`, `cftraj_lcmm_fit`, `competing_lmm_trajectory`, `competing_trajectory_cluster`, `multimorbidity_kml3d_trajectory`, `tj_data_ingest`, `tj_gbmtm_fit`, `trajectory_baseline_by_class`, …(+25) |
| `31_KM` | 6 | `km_binary`, `km_by_treatment`, `km_chemo_treatment_strata`, `km_continuous_router`, `km_frailty_strata`, `km_strata` |
| `32_plot` | 3 | `forest_or_subgroup`, `plot_cutoff`, `plot_histogram` |
| `33_chord_diagram` | 1 | `chord_diagram` |
| `34_lca` | 1 | `lca` |
| `35_subtype_viz` | 1 | `subtype_viz` |
| `36_stepp` | 2 | `stepp_prognosis`, `stepp_treatment_strata` |
| `37_composite_risk` | 2 | `composite_risk_cox`, `composite_risk_cox_lp` |
| `38_IPTW` | 6 | `iptw_association`, `iptw_balance`, `ipw_overlap_weights`, `ipw_subgroup_km_pub`, `ipw_surv_calibration_roc`, `ipw_weighted_km_pub` |
| `40_sensitivity` | 8 | `age_adjustment_sensitivity`, `sensitivity_admin_horizon_cox`, `sensitivity_association_scenarios`, `sensitivity_cox_mice_bundle`, `sensitivity_exclude_early_death_cox`, `sensitivity_multi_scenario_cox`, `sensitivity_scenarios`, `tj_sensitivity` |
| `41_dynamic_causal` | 6 | `dynamic_causal_analysis_filter`, `dynamic_causal_cox_baseline`, `dynamic_causal_cox_total`, `dynamic_causal_index_compute`, `dynamic_causal_meta_merge`, `dynamic_causal_rcs_change` |
| `42_multimorbidity` | 13 | `multimorbidity_baseline_category`, `multimorbidity_cognition_zscore`, `multimorbidity_define_exposures`, `multimorbidity_empirical_transition`, `multimorbidity_gee_cognition`, `multimorbidity_gee_interaction`, `multimorbidity_gee_stratified`, `multimorbidity_gee_trajectory`, …(+5) |
| `43_multimodal` | 3 | `multimodal_dl_shap`, `multimodal_early_fusion`, `multimodal_omics_preprocess` |
| `44_complex_network` | 17 | `clhls_bridge`, `clhls_centrality`, `clhls_network`, `clhls_network_pub`, `clhls_sex`, `clhls_sex_nct`, `clhls_stability`, `clhls_symptom_ingest`, …(+9) |
| `45_bayesian_comorbidity` | 7 | `bayesian_bodn`, `bayesian_body_clock`, `bayesian_bsc_aging`, `bayesian_bsc_clocks`, `bayesian_health_octo_suite`, `bayesian_outcome_validate`, `bayesian_roc_calibration` |
| `46_cross_lagged` | 21 | `cross_lagged_biomarker_cor`, `cross_lagged_change_logistic`, `cross_lagged_corr_table`, `cross_lagged_country_year_bar`, `cross_lagged_cox_frailty`, `cross_lagged_fi_compute`, `cross_lagged_fig1_group`, `cross_lagged_forest_or`, …(+13) |
| `47_competing_risk` | 17 | `competing_baseline_quartile`, `competing_baseline_trajectory`, `competing_cif_plot`, `competing_cox_sensitivity`, `competing_finegray`, `competing_flowchart`, `competing_index_exposure`, `competing_mixed_cox`, …(+9) |
| `48_ai_clinical_eval` | 9 | `ai_cases_prepare`, `ai_guideline_audit`, `ai_lab_interpret`, `ai_llm_evaluate`, `ai_llm_multimodel`, `ai_multiround_sim`, `ai_order_robustness`, `ai_reader_comparison`, …(+1) |
| `49_crm` | 14 | `crm_cox_mortality`, `crm_gout_strata`, `crm_mr_figures`, `crm_multivariate_prognosis`, `crm_nhanes_baseline_weighted`, `crm_nhanes_cox_pub`, `crm_nhanes_derive`, `crm_nhanes_km_pub`, …(+6) |
| `50_mr` | 8 | `easymr_gwas_search`, `easymr_ieu`, `easymr_twosample`, `mr_egger_presso`, `mr_pleiotropy`, `mr_sensitivity`, `mr_snp_screen`, `mr_twosample` |
| `51_medication_regimen` | 7 | `medication_chemo_strata`, `medication_composite_risk`, `medication_descriptive`, `medication_km_treatment`, `medication_literature_targets`, `medication_stepp_strata`, `medication_trial_comparisons` |
| `52_markov` | 8 | `markov_apoe_le_difference`, `markov_apoe_lifestyle`, `markov_life_expectancy`, `markov_life_table_figure`, `markov_msm_bootstrap`, `markov_msm_fit`, `markov_sensitivity_glmm`, `markov_state_prep` |
| `53_cits` | 8 | `cdc_wonder_fetch`, `cits_aggregate_monthly`, `cits_model_fit`, `cits_model_full`, `cits_plot`, `cits_publication_tables`, `cits_sensitivity`, `cits_sensitivity_extended` |
| `54_network_temperature` | 9 | `network_temp_centrality`, `network_temp_cohort_summary`, `network_temp_compute`, `network_temp_ggm_fit`, `network_temp_literature_validate`, `network_temp_mixed_model`, `network_temp_outcome_assoc`, `network_temp_prepare_long`, …(+1) |
| `55_sem` | 12 | `sem_cfa_cronbach`, `sem_cfa_discriminant`, `sem_chain_mediation`, `sem_cox_baseline`, `sem_cox_chain_mediation`, `sem_data_prep`, `sem_descriptive`, `sem_literature_validate`, …(+4) |
| `56_ai_medical_qa` | 8 | `ai_qa_cot_eval`, `ai_qa_dataset_summary`, `ai_qa_model_ranking`, `ai_qa_prepare`, `ai_qa_prompt_compare`, `ai_qa_prompt_templates`, `ai_qa_statistics`, `ai_qa_table4_validate` |
| `57_causal_forest` | 7 | `cftraj_causal_forest`, `cftraj_circs_compute`, `cftraj_multinomial`, `cftraj_sensitivity`, `cftraj_subgroup_viz`, `cftraj_trajectory_validate`, `cftraj_wide_to_long` |
| `58_prepost_lmm` | 8 | `prepost_data_prep`, `prepost_descriptive`, `prepost_domain_slopes`, `prepost_literature_validate`, `prepost_lmm_fit`, `prepost_sensitivity`, `prepost_subgroup_age`, `prepost_visualize` |
| `59_target_trial` | 9 | `tte_bootstrap_ci`, `tte_data_prep`, `tte_descriptive`, `tte_literature_validate`, `tte_pooled_logistic`, `tte_risk_difference`, `tte_sensitivity`, `tte_stratified`, …(+1) |
| `60_transformer` | 10 | `trf_calibration`, `trf_causal_discovery`, `trf_data_prep`, `trf_early_detection`, `trf_external_val`, `trf_feature_reduce`, `trf_literature_validate`, `trf_multicenter_val`, …(+2) |
| `61_dual_change_score` | 8 | `dcs_bivariate_dcsm`, `dcs_data_prep`, `dcs_depression_to_memory`, `dcs_descriptive`, `dcs_literature_validate`, `dcs_memory_to_depression`, `dcs_sensitivity`, `dcs_verbal_fluency` |
| `62_ipw_diabetes_stroke` | 6 | `ipw_alteplase_exposure`, `ipw_diabetes_exposure`, `ipw_diabetes_flowchart`, `ipw_jin_composite_risk`, `ipw_literature_targets`, `ipw_pub_export` |
| `63_periop_waveform` | 2 | `hypoxemia_case_hemodynamics`, `hypoxemia_duration_hist` |
| `64_crm_nhanes_pub` | 4 | `crm_mr_literature`, `crm_nhanes_flowchart`, `crm_nhanes_pub_align`, `crm_nhanes_pub_deliverables` |
| `65_two_stage_transformer_stroke` | 12 | `tst_calibration_dca`, `tst_cohort`, `tst_external`, `tst_landmark`, `tst_literature_validate`, `tst_pub_export`, `tst_repo_a1`, `tst_shap`, …(+4) |
| `66_two_stage_cohort` | 3 | `ip_cohort_sle_aki`, `ip_stage2_cohort_28d`, `threshold_logistic` |
| `67_ml_nafld_cm` | 6 | `ml_nafld_external_bridge`, `ml_nafld_feature_spaces`, `ml_nafld_nested_cv`, `ml_nafld_omics_display`, `ml_nafld_pub_finalize`, `ml_nafld_score_compare` |
| `68_glide_sol` | 10 | `glide_appendix_tables`, `glide_domain_inputs`, `glide_fetch_stations`, `glide_figures_all`, `glide_meteo_forcing`, `glide_pub_finalize`, `glide_solweig_run`, `glide_station_extract`, …(+2) |
| `69_pa_lmm` | 17 | `pamob_assemble_charls`, `pamob_assemble_nhanes`, `pamob_cognition_long`, `pamob_concept_fig1`, `pamob_contextual_inventory`, `pamob_contrast_preset`, `pamob_feasibility`, `pamob_flowchart`, …(+9) |
| `70_dxa_qct` | 3 | `diagnostic_vs_fracture`, `dxa_qct_agreement`, `modality_discordance_profile` |
| `71_gallstone_nomogram` | 13 | `gallstone_assoc_or_panels`, `gallstone_data_ingest`, `gallstone_dca_cic`, `gallstone_flowchart`, `gallstone_lasso_onese`, `gallstone_mv_nomogram`, `gallstone_pub_finalize`, `gallstone_rcs_panels`, …(+5) |
| `72_database_pooling` | 9 | `dbpool_batch_finalize`, `dbpool_cohort_ingest`, `dbpool_labels`, `dbpool_metrics`, `dbpool_preprocess`, `dbpool_pub_figures`, `dbpool_pub_tables`, `dbpool_split`, …(+1) |
| `73_sleep_dyslipid` | 2 | `sleep_duration_range`, `sleep_dyslipid_cohort` |
| `75_latent_profile` | 3 | `latent_profile_domain_profiles`, `latent_profile_standardized_profiles`, `latent_profile_tidylpa` |
| `76_dag` | 1 | `dag_minimal_adjust` |
| `77_pub_export` | 5 | `ckm_pub_finalize`, `cmm_index_finalize`, `cmm_project_finalize`, `tj_lit_export`, `tj_pub_export` |
| `78_kmeans` | 3 | `cmm_kmeans_assign`, `kmeans_elbow_bivar`, `kmeans_trajectory_panels` |
| `bkmr` | 2 | `bkmr_analysis`, `bkmr_fit` |
| `descriptive` | 2 | `environment_characteristics`, `voc_correlation` |
| `glm` | 3 | `ers_elastic_net`, `ers_subgroup_forest`, `glm_environment_quartile` |
| `mediation` | 1 | `exwas_mediation_sensitivity` |
| `omics` | 5 | `env_gsea`, `env_ml_gene_screen`, `env_mr_docking`, `env_network_toxicology`, `env_scrna_summary` |
| `prep` | 11 | `environment_lod_screen`, `environment_subgroup_search`, `environment_voc_clinical_gate`, `environment_voc_corrplot`, `environment_voc_extreme_trim`, `environment_voc_log_transform`, `exwas_gastric_assemble`, `prepare_environment_dkd_data`, …(+3) |
| `pub` | 1 | `exwas_delivery_finalize` |
| `qgcomp` | 1 | `qgcomp_environment` |
| `single` | 2 | `environment_single_exposure_transform`, `exwas_unweighted` |
| `target` | 1 | `environment_target_enrichment` |
| `wqs` | 2 | `wqs_environment`, `wqs_exwas_fixed` |

<!-- END AUTO:dir_index -->

<!-- BEGIN AUTO:variants -->
## 5. 变体对照（AUTO）

按家族对照选型（pipeline 写 **register_block 名**，不是文件名）。

### `baseline_*`（8）

| register_block |
|---|
| `baseline_binary` |
| `baseline_multiclass` |
| `baseline_nhanes` |
| `baseline_node_means` |
| `baseline_quartile_table1` |
| `baseline_trajectory_table1` |
| `baseline_two_arm_means` |
| `baseline_two_group_means` |

### `competing_*`（18）

| register_block |
|---|
| `competing_baseline_quartile` |
| `competing_baseline_trajectory` |
| `competing_cif_plot` |
| `competing_cox_sensitivity` |
| `competing_finegray` |
| `competing_flowchart` |
| `competing_index_exposure` |
| `competing_lmm_trajectory` |
| `competing_mixed_cox` |
| `competing_models_123` |
| `competing_models_123_death` |
| `competing_ph_calibration` |
| `competing_pub_export` |
| `competing_rcs` |
| `competing_stratified` |
| `competing_supp_tables` |
| `competing_trajectory_cluster` |
| `competing_tyg_compute` |

### `cox_*`（18）

| register_block |
|---|
| `cox_allcause_sensitivity` |
| `cox_binary` |
| `cox_extreme_category_contrast` |
| `cox_frailty_baseline` |
| `cox_interaction` |
| `cox_mixed_effects` |
| `cox_ml_continuous_batch` |
| `cox_multi_horizon` |
| `cox_multi_predictor_loop` |
| `cox_ph_schoenfeld` |
| `cox_quartile` |
| `cox_quintile` |
| `cox_sextile` |
| `cox_simple_continuous` |
| `cox_subphenotype` |
| `cox_tertile` |
| `cox_tertile_baseline_wrapper` |
| `cox_tertile_continuous` |

### `crm_*`（18）

| register_block |
|---|
| `crm_cox_mortality` |
| `crm_gout_strata` |
| `crm_mr_figures` |
| `crm_mr_literature` |
| `crm_multivariate_prognosis` |
| `crm_nhanes_baseline_weighted` |
| `crm_nhanes_cox_pub` |
| `crm_nhanes_derive` |
| `crm_nhanes_flowchart` |
| `crm_nhanes_km_pub` |
| `crm_nhanes_ordinal_pub` |
| `crm_nhanes_pub_align` |
| `crm_nhanes_pub_deliverables` |
| `crm_nhanes_rcs_pub` |
| `crm_nhanes_subgroup_supp` |
| `crm_nhanes_weighted` |
| `crm_ordinal_logistic` |
| `crm_rcs_sua` |

### `environment_*`（10）

| register_block |
|---|
| `environment_characteristics` |
| `environment_lod_screen` |
| `environment_parent_sum` |
| `environment_single_exposure_transform` |
| `environment_subgroup_search` |
| `environment_target_enrichment` |
| `environment_voc_clinical_gate` |
| `environment_voc_corrplot` |
| `environment_voc_extreme_trim` |
| `environment_voc_log_transform` |

### `ipw_*`（10）

| register_block |
|---|
| `ipw_alteplase_exposure` |
| `ipw_diabetes_exposure` |
| `ipw_diabetes_flowchart` |
| `ipw_jin_composite_risk` |
| `ipw_literature_targets` |
| `ipw_overlap_weights` |
| `ipw_pub_export` |
| `ipw_subgroup_km_pub` |
| `ipw_surv_calibration_roc` |
| `ipw_weighted_km_pub` |

### `logistic_*`（30）

| register_block |
|---|
| `logistic_binary_clogit` |
| `logistic_binary_glm` |
| `logistic_binary_glm_rcs` |
| `logistic_binary_iptw_weighted` |
| `logistic_binary_nhanes_weighted` |
| `logistic_binary_nhanes_weighted_rcs` |
| `logistic_cum_index_bundle` |
| `logistic_environment_glm` |
| `logistic_nomogram` |
| `logistic_ordinal_polr` |
| `logistic_quartile_clogit` |
| `logistic_quartile_glm` |
| `logistic_quartile_glm_rcs` |
| `logistic_quartile_iptw_weighted` |
| `logistic_quartile_nhanes_weighted` |
| `logistic_quartile_nhanes_weighted_rcs` |
| `logistic_quintile_clogit` |
| `logistic_quintile_glm` |
| `logistic_quintile_glm_rcs` |
| `logistic_rcs_cutoff_nhanes_weighted` |
| `logistic_sextile_clogit` |
| `logistic_sextile_glm` |
| `logistic_subphenotype` |
| `logistic_tertile_clogit` |
| `logistic_tertile_glm` |
| `logistic_tertile_glm_rcs` |
| `logistic_tertile_iptw_weighted` |
| `logistic_tertile_nhanes_weighted` |
| `logistic_tertile_nhanes_weighted_rcs` |
| `logistic_univariable_or` |

### `mediation_*`（11）

| register_block |
|---|
| `mediation_bootstrap_ci` |
| `mediation_chain_bootstrap` |
| `mediation_chain_cox` |
| `mediation_cox_chain` |
| `mediation_ers_environment` |
| `mediation_incidence` |
| `mediation_linear_bootstrap` |
| `mediation_longitudinal` |
| `mediation_nhanes_weighted` |
| `mediation_prognosis` |
| `mediation_subgroup_router` |

### `ml_*`（54）

| register_block |
|---|
| `ml_adaboost` |
| `ml_aggregate` |
| `ml_assoc_bundle` |
| `ml_assoc_covariate_resolve` |
| `ml_catboost` |
| `ml_cm_feature_spaces` |
| `ml_cm_nested_cv` |
| `ml_cm_score_compare` |
| `ml_coxboost` |
| `ml_dt` |
| `ml_enet` |
| `ml_enet_cox` |
| `ml_eval_external` |
| `ml_feature_selection_bundle` |
| `ml_gbdt` |
| `ml_gbmsurv` |
| `ml_id_deduplicate` |
| `ml_inherit_primary_features` |
| `ml_knn` |
| `ml_lightgbm` |
| `ml_logistic` |
| `ml_logistic_multi_index_bundle` |
| `ml_mboost_cox` |
| `ml_mlp` |
| `ml_models_bundle` |
| `ml_nafld_external_bridge` |
| `ml_nafld_feature_spaces` |
| `ml_nafld_nested_cv` |
| `ml_nafld_omics_display` |
| `ml_nafld_pub_finalize` |
| `ml_nafld_score_compare` |
| `ml_naive_bayes` |
| `ml_realmlp` |
| `ml_realtabpfn_2_5` |
| `ml_rf` |
| `ml_ridge_cox` |
| `ml_rsf` |
| `ml_rsvm` |
| `ml_small_sample_pub` |
| `ml_small_sample_python_cv` |
| `ml_small_sample_supp` |
| `ml_stratified_reference_profile` |
| `ml_survivalsvm` |
| `ml_tablcl_v2` |
| `ml_tabpfn` |
| `ml_tabpfnv2` |
| `ml_tcf_balance_scale` |
| `ml_tcf_sklearn_external` |
| `ml_tcf_sklearn_rscv` |
| `ml_topsis_fusion` |
| `ml_variable_heatmap` |
| `ml_vif_train_test` |
| `ml_xgboost` |
| `ml_xgbsurv` |

### `multivariate_*`（9）

| register_block |
|---|
| `multivariate_covariate_resolve` |
| `multivariate_incidence_binary` |
| `multivariate_incidence_harmonized` |
| `multivariate_incidence_multiclass` |
| `multivariate_linear_continuous` |
| `multivariate_nhanes` |
| `multivariate_nhanes_harmonized` |
| `multivariate_prognosis` |
| `multivariate_prognosis_harmonized` |

### `rcs_*`（11）

| register_block |
|---|
| `rcs_after_analysis_filter` |
| `rcs_ckm_strata_panels` |
| `rcs_incidence` |
| `rcs_iptw_weighted` |
| `rcs_ml_feature_panel` |
| `rcs_nhanes` |
| `rcs_ns_continuous` |
| `rcs_ns_exposure` |
| `rcs_prognosis` |
| `rcs_prognosis_by_group` |
| `rcs_sofa_horizon` |

### `subgroup_*`（14）

| register_block |
|---|
| `subgroup_continuous_or_forest` |
| `subgroup_cox_basic` |
| `subgroup_cox_binary_strata` |
| `subgroup_cox_extended` |
| `subgroup_cox_strata` |
| `subgroup_environment_or` |
| `subgroup_incidence` |
| `subgroup_incidence_continuous` |
| `subgroup_incidence_diff_by_db` |
| `subgroup_iptw_weighted` |
| `subgroup_lm_age_interaction` |
| `subgroup_nhanes_weighted` |
| `subgroup_prognosis` |
| `subgroup_treatment_forest` |

### `trajectory_*`（26）

| register_block |
|---|
| `trajectory_baseline_by_class` |
| `trajectory_calc_28d_index` |
| `trajectory_chisq` |
| `trajectory_creatinine_pct` |
| `trajectory_dynpred` |
| `trajectory_dynpred_individual` |
| `trajectory_fcimb_rubin_tables` |
| `trajectory_gbmt` |
| `trajectory_jlcm` |
| `trajectory_jlcm_discovery_validate` |
| `trajectory_km_class` |
| `trajectory_lcmm_external_validate` |
| `trajectory_lcmm_fit` |
| `trajectory_lcmm_mpcmp_plot` |
| `trajectory_outcome_adjusted` |
| `trajectory_outcome_models` |
| `trajectory_pamm` |
| `trajectory_piecewise_cox` |
| `trajectory_plot_gbmt` |
| `trajectory_plot_gbmt_priori` |
| `trajectory_plot_gbmt_priori_mean_ci` |
| `trajectory_plot_jlcm` |
| `trajectory_prepare_wide_rdata` |
| `trajectory_subgroup_class` |
| `trajectory_weibull_compare` |
| `trajectory_wide_to_long` |

### `tst_*`（12）

| register_block |
|---|
| `tst_calibration_dca` |
| `tst_cohort` |
| `tst_external` |
| `tst_landmark` |
| `tst_literature_validate` |
| `tst_pub_export` |
| `tst_repo_a1` |
| `tst_shap` |
| `tst_split` |
| `tst_summary_results` |
| `tst_timeseries` |
| `tst_train_eval` |

### `univariate_*`（4）

| register_block |
|---|
| `univariate_incidence_binary` |
| `univariate_incidence_multiclass` |
| `univariate_nhanes` |
| `univariate_prognosis` |

<!-- END AUTO:variants -->

<!-- BEGIN AUTO:templates -->
## 6. Template 索引（AUTO）

写新 config：**先复制最近 template**，再改【必改】键。

| template | 说明 | 【必改】摘要 |
|---|---|---|
| `configs/templates/config_ai_clinical_cdm_batch.template.R` | config_ai_clinical_cdm_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_ai_medical_qa_cot_batch.template.R` | config_ai_medical_qa_cot_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_association_nhanes.template.R` | config_association_nhanes.template.R — NHANES 加权【横断面关联】通用模板 | 见文件头 |
| `configs/templates/config_bayesian_comorbidity_batch.template.R` | config_bayesian_comorbidity_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_burden_gbd.template.R` | config_burden_gbd.template.R — GBD 二次数据【全球负担描述】通用模板 | 见文件头 |
| `configs/templates/config_cdc_wonder_dobbs_batch.template.R` | config_cdc_wonder_dobbs_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_cftraj_charls_batch.template.R` | config_cftraj_charls_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_clhls_symptom_network.template.R` | config_clhls_symptom_network.template.R — 复制后改【必改】路径 | 见文件头 |
| `configs/templates/config_clhls_symptom_network_batch.template.R` | config_clhls_symptom_network_batch.template.R — 性别 / NCT / 稳定性并行 | 见文件头 |
| `configs/templates/config_competing_risk_chf_batch.template.R` | config_competing_risk_chf_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_competing_risk_stroke_batch.template.R` | config_competing_risk_stroke_batch.template | 见文件头 |
| `configs/templates/config_competing_risk_stroke_isolation.template.R` | config_competing_risk_stroke_batch.template.R — 竞争风险（MIMIC · by_unit） | 见文件头 |
| `configs/templates/config_complex_network_clhls_batch.template.R` | config_complex_network_clhls_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_crm_nhanes_mr.template.R` | config_crm_nhanes_mr.template.R — NHANES 单库 CRM × 孟德尔随机化（Han 2025 JAHA） | 见文件头 |
| `configs/templates/config_crm_nhanes_mr_batch.template.R` | config_crm_nhanes_mr_batch.template.R — NHANES 单库 CRM × 孟德尔随机化（Batch） | 见文件头 |
| `configs/templates/config_cross_lagged_frailty_batch.template.R` | config_cross_lagged_frailty_batch.template.R — 交叉滞后 三库+Pooled | 见文件头 |
| `configs/templates/config_cum_egdr_kmeans_ckm_batch.template.R` | config_cum_egdr_kmeans_ckm_batch.template.R | 见文件头 |
| `configs/templates/config_cum_kmeans_cmm_metsir_fi_batch.template.R` | config_cum_kmeans_cmm_metsir_fi_batch.template.R | 见文件头 |
| `configs/templates/config_database_pooling_batch.template.R` | config_database_pooling_batch.template | 见文件头 |
| `configs/templates/config_dual_change_score_elsa_batch.template.R` | config_dual_change_score_elsa_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_dual_incidence_mr_crm_batch.template.R` | config_dual_incidence_mr_crm_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_dynamic_causal_dual_batch.template.R` | config_dynamic_causal_dual_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_easymr_gwas_search.template.R` | config_easymr_gwas_search.template.R | 见文件头 |
| `configs/templates/config_easymr_ieu.template.R` | config_easymr_ieu.template.R | 见文件头 |
| `configs/templates/config_easymr_twosample.template.R` | config_easymr_twosample.template.R | 见文件头 |
| `configs/templates/config_enoxaparin_osteoporosis_incidence.template.R` | config_enoxaparin_osteoporosis_incidence.template.R | 见文件头 |
| `configs/templates/config_environment_cd_osteo_nhanes.template.R` | config_environment_cd_osteo_nhanes.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_environment_dkd_batch.template.R` | config_environment_dkd_batch.template.R — DKD × 环境 VOC（NHANES 批量模板） | 见文件头 |
| `configs/templates/config_environment_dkd_nhanes.template.R` | config_environment_dkd_nhanes.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_environment_exwas_batch.template.R` | config_environment_exwas_batch.template.R | 见文件头 |
| `configs/templates/config_environment_hashimoto_feiler2026.template.R` | config_environment_hashimoto_feiler2026.template | 见文件头 |
| `configs/templates/config_gallstone_nomogram_batch.template.R` | config_gallstone_nomogram_batch.template.R | 见文件头 |
| `configs/templates/config_glide_sol_seoul.template.R` | Template — copy to configs/config_glide_sol_seoul.R and set gee$project | 见文件头 |
| `configs/templates/config_hf_dual_clustering.template.R` | config_hf_dual_clustering.template | 见文件头 |
| `configs/templates/config_incidence_dual.template.R` | config_incidence_dual.template | 见文件头 |
| `configs/templates/config_incidence_dual_batch.template.R` | config_incidence_dual_batch.template.R — 双库发病批量多指标配置模板 | # .batch_project_root ← 与本文件所在目录完全一致 # data$rawdata_path / rawdata_obj / id_column（两库各一组） # project$disease_code / disease / analysis_group / reference_group # dual_db$primary / secondary（路径、对象名、ID 列、列映射类型） # nhanes$survey_weight / survey_c |
| `configs/templates/config_incidence_iptw.template.R` | config_incidence_iptw.template | 见文件头 |
| `configs/templates/config_incidence_nhanes.template.R` | config_incidence_nhanes.template | 见文件头 |
| `configs/templates/config_incidence_nhanes_batch.template.R` | config_incidence_nhanes_batch.template.R — NHANES 单库发病批量模板 | 见文件头 |
| `configs/templates/config_incidence_prepost_charls_batch.template.R` | config_incidence_prepost_charls_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_incidence_single.template.R` | config_incidence_single.template.R — 单库发病 Logistic 流水线配置模板 | 见文件头 |
| `configs/templates/config_ipw_diabetes_stroke_batch.template.R` | config_ipw_diabetes_stroke_batch.template.R — 用药IPW（Jin · MIMIC · unit=main） | 见文件头 |
| `configs/templates/config_ipw_pe_alteplase_dual_batch.template.R` | config_ipw_pe_alteplase_dual_batch.template.R — PE × 阿替普酶 IPW（Jin · 双库路径1） | 见文件头 |
| `configs/templates/config_markov_cognitive_clhls_batch.template.R` | config_markov_cognitive_clhls_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_medication_regimen_text_soft_batch.template.R` | config_medication_regimen_text_soft_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_ml_dual_batch.template.R` | config_ml_dual_batch.template.R — ML 双库批量配置模板 | 见文件头 |
| `configs/templates/config_ml_dual_batch_isolation.template.R` | config_ml_dual_batch_isolation.template.R — ML 双库发病（隔离模式） | 见文件头 |
| `configs/templates/config_ml_single_batch.template.R` | config_ml_single_batch.template.R — 单库发病/预测 ML 批量模板 | 见文件头 |
| `configs/templates/config_ml_small_sample.template.R` | config_ml_small_sample.template.R — 小样本 ML 配置模板（单库 / 单指标 or 全变量） | 见文件头 |
| `configs/templates/config_ml_tcf_sepsis_aki_batch.template.R` | config_ml_tcf_sepsis_aki_batch.template | 见文件头 |
| `configs/templates/config_multimodal_tbi_batch.template.R` | config_multimodal_tbi_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_multimorbidity_additive.template.R` | config_multimorbidity_additive.template.R — 多病叠加单队列模板（Wang 2025） | 见文件头 |
| `configs/templates/config_multimorbidity_additive_batch.template.R` | config_multimorbidity_additive_batch.template.R — 多队列批跑壳 | 见文件头 |
| `configs/templates/config_multimorbidity_frailty_depression.template.R` | config_multimorbidity_frailty_depression.template.R — hrs 示例：Frailty×抑郁→肌少症 | 见文件头 |
| `configs/templates/config_network_temperature_adolescent_batch.template.R` | config_network_temperature_adolescent_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_pa_mobility_cognitive.template.R` | config_pa_mobility_cognitive.template | 见文件头 |
| `configs/templates/config_pa_mobility_cognitive_batch.template.R` | config_pa_mobility_cognitive_batch.template | 见文件头 |
| `configs/templates/config_prognosis_v2_sleep_dyslipid.template.R` | config_prognosis_v2_sleep_dyslipid.template.R | 见文件头 |
| `configs/templates/config_prognosis_v2_stroke_anlr.template.R` | config_prognosis_v2_stroke_anlr.template.R | 见文件头 |
| `configs/templates/config_sem_chain_mediation_charls_batch.template.R` | config_sem_chain_mediation_charls_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_sepsis_jin_prognosis_index_sofa_dual_batch.template.R` | config_sepsis_jin_prognosis_index_sofa_dual_batch.template.R | 见文件头 |
| `configs/templates/config_sle_aki_inc_prog_batch.template.R` | config_sle_aki_inc_prog_batch.template.R | 见文件头 |
| `configs/templates/config_ssd_lpa_network_mediation.template.R` | config_ssd_lpa_network_mediation.template.R | 见文件头 |
| `configs/templates/config_survival_dual_batch.template.R` | config_survival_dual_batch.template.R — 双库预后批量多指标配置模板（引擎 defaults） | 见文件头 |
| `configs/templates/config_survival_iptw_pooled.template.R` | config_survival_iptw_pooled.template.R — 多队列 pooled IPTW-Cox 生存分析（通用模板） | 见文件头 |
| `configs/templates/config_survival_sae.template.R` | config_survival_sae.template | 见文件头 |
| `configs/templates/config_target_trial_rasi_aki_batch.template.R` | config_target_trial_rasi_aki_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_trajectory_incidence_aki_batch.template.R` | config_trajectory_incidence_aki_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_trajectory_incidence_joint.template.R` | config_trajectory_incidence_joint.template.R | 见文件头 |
| `configs/templates/config_trajectory_prognosis_batch.template.R` | config_trajectory_prognosis_batch.template.R — 轨迹预后 JLCM 双库批量模板 | 见文件头 |
| `configs/templates/config_trajectory_prognosis_copd_jlcm_batch.template.R` | config_trajectory_prognosis_copd_jlcm_batch.template | 见文件头 |
| `configs/templates/config_trajectory_prognosis_plt.template.R` | config_trajectory_prognosis_plt.template.R — 轨迹预后 PLT 单库模板 | 见文件头 |
| `configs/templates/config_trajectory_prognosis_plt_batch.template.R` | config_trajectory_prognosis_plt_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_transformer_aki_single_batch.template.R` | config_transformer_aki_single_batch.template.R — 配置模板（复制到研究产出目录后按【必改】修改） | 见文件头 |
| `configs/templates/config_two_stage_transformer_stroke.template.R` | config_two_stage_transformer_stroke.template.R — 缺血性脑卒中两阶段 Transformer（单跑） | 见文件头 |
| `configs/templates/config_two_stage_transformer_stroke_isolation.template.R` | config_two_stage_transformer_stroke_isolation.template.R | 见文件头 |
| `configs/templates/config_two_stage_transformer_stroke_task_parallel.template.R` | config_two_stage_transformer_stroke_task_parallel.template.R | 见文件头 |

<!-- END AUTO:templates -->

<!-- BEGIN AUTO:pipelines -->
## 7. 已验证 pipeline 片段（AUTO）

以下从母版 template 抽取 `blocks = c(...)`（只读参考；研究区默认勿手改 pipeline，用 `add_block`）。

### `configs/templates/config_incidence_dual_batch.template.R`

- `pipeline_shared_nhanes$blocks`: `c("data_clean", "column_mapping", "dual_db_column_harmonize", "index")`
- `pipeline_shared_regular$blocks`: `c("data_clean", "column_mapping", "dual_db_column_harmonize", "index")`
- `pipeline_nhanes_batch$blocks`: `c( "data_clean", "column_mapping", "dual_db_column_harmonize", "index", "analysis_exclusion", # 发病套路不修剪指标极端值（不挂 trim_index_extreme） "imputation", "cutoff", "obj", "baseline_nhanes", "boxplot", "univariate_nhanes", "multicollinearity_nhanes_screen", "multivariate_nhanes", "multivariate_covariate_resolve", "multicollinearity_nhanes_final", "dual_db_covariate_harmonize", "multivariate_nhanes_harmonized", "simple_ROC", "logistic_quartile_nhanes_weighted", "logistic_tertile_nhanes_weighted", "logisti ...)`
- `pipeline_regular_batch$blocks`: `c( "data_clean", "column_mapping", "dual_db_column_harmonize", "index", "analysis_exclusion", # 发病套路不修剪指标极端值（不挂 trim_index_extreme） "imputation", "baseline_binary", "boxplot", "univariate_incidence_binary", "multicollinearity_screen", "multivariate_incidence_binary", "multivariate_covariate_resolve", "multicollinearity_final", "dual_db_covariate_harmonize", "multivariate_incidence_harmonized", "simple_ROC", "logistic_quartile_glm", "logistic_tertile_glm", "logistic_binary_glm", "dual_db_logistic ...)`

### `configs/templates/config_survival_dual_batch.template.R`


### `configs/templates/config_competing_risk_stroke_batch.template.R`

- `pipeline_shared$blocks`: `c( "data_clean", "column_mapping", "dual_db_column_harmonize", "index", "trajectory_calc_28d_index" )`
- `pipeline_unit$blocks`: `c( "imputation", "competing_index_exposure", "analysis_exclusion", # 预后竞争风险：不修剪指标极端值（不挂 trim_index_extreme） "competing_trajectory_cluster", "competing_flowchart", "competing_baseline_quartile", "competing_lmm_trajectory", "competing_baseline_trajectory", "univariate_prognosis", "feature_selection_lasso", "feature_selection_random_forest", "competing_finegray", "competing_mixed_cox", "competing_models_123", "competing_models_123_death", "competing_stratified", "competing_rcs", "competing_cif_plot ...)`

### `configs/templates/config_ml_dual_batch.template.R`


### `configs/templates/config_ipw_diabetes_stroke_batch.template.R`

- `pipeline_shared$blocks`: `c("data_clean", "column_mapping")`
- `pipeline_unit$blocks`: `c( "imputation", "ipw_diabetes_exposure", "analysis_exclusion", "univariate_prognosis", "multicollinearity_screen", "ipw_jin_composite_risk", "iptw_balance", "iptw_association", "ipw_diabetes_flowchart", "ipw_weighted_km_pub", "subgroup_iptw_weighted", "subgroup_treatment_forest", "ipw_subgroup_km_pub", "stepp_prognosis", "cox_binary", "ipw_overlap_weights", "ipw_surv_calibration_roc", "ipw_literature_targets", "ipw_pub_export" )`

### `configs/templates/config_crm_nhanes_mr_batch.template.R`

- `pipeline_shared$blocks`: `c( "data_clean", "column_mapping", "dual_db_column_harmonize", "crm_nhanes_derive" )`

### `configs/templates/config_two_stage_transformer_stroke.template.R`

- `pipeline$blocks`: `c( "data_clean", "column_mapping", "tst_cohort", "tst_split", "imputation", "tst_timeseries", "baseline_binary", "tst_landmark", "tst_repo_a1", "tst_train_eval", "tst_calibration_dca", "tst_shap", "tst_external", "tst_literature_validate", "tst_pub_export", "tst_summary_results" )`

<!-- END AUTO:pipelines -->

<!-- BEGIN AUTO:block_cards -->
## 8. Block 卡片（AUTO）

共 **644** 个 `register_block`。 细节以各文件头部注释为准；本表只做选型索引。

### `00_attrition/`

#### `attrition_flowchart`
- 路径: `Blocks/00_attrition/01block_attrition_flowchart.R`
- 用途: ##############################################################################
- 典型位置: 任意 pipeline 最后一个 block（baseline_pipelines / 研究 batch 末尾）
- config 节: `config$attrition`
- 回读: `Blocks/00_attrition/01block_attrition_flowchart.R` 文件头注释

#### `ckm_attrition_flowchart`
- 路径: `Blocks/00_attrition/02block_ckm_attrition_flowchart.R`
- 用途: ##############################################################################
- config 节: `config$cum_egdr_kmeans`
- 回读: `Blocks/00_attrition/02block_ckm_attrition_flowchart.R` 文件头注释


### `01_cumulative_exposure/`

#### `cum_exposure_build`
- 路径: `Blocks/01_cumulative_exposure/01block_cum_exposure_build.R`
- 用途: ##############################################################################
- 回读: `Blocks/01_cumulative_exposure/01block_cum_exposure_build.R` 文件头注释


### `02_dual_db/`

#### `dual_db_column_harmonize`
- 路径: `Blocks/02_dual_db/01block_dual_db_column_harmonize.R`
- 用途: ##############################################################################
- 回读: `Blocks/02_dual_db/01block_dual_db_column_harmonize.R` 文件头注释

#### `dual_db_covariate_harmonize`
- 路径: `Blocks/02_dual_db/02block_dual_db_covariate_harmonize.R`
- 用途: ##############################################################################
- 回读: `Blocks/02_dual_db/02block_dual_db_covariate_harmonize.R` 文件头注释

#### `dual_db_logistic_branch_harmonize`
- 路径: `Blocks/02_dual_db/03block_dual_db_logistic_branch_harmonize.R`
- 用途: ##############################################################################
- 回读: `Blocks/02_dual_db/03block_dual_db_logistic_branch_harmonize.R` 文件头注释

#### `dual_db_logistic_main_table_realign`
- 路径: `Blocks/02_dual_db/05block_dual_db_logistic_main_table_realign.R`
- 用途: ##############################################################################
- 回读: `Blocks/02_dual_db/05block_dual_db_logistic_main_table_realign.R` 文件头注释

#### `dual_db_logistic_scheme_harmonize`
- 路径: `Blocks/02_dual_db/04block_dual_db_logistic_scheme_harmonize.R`
- 用途: ##############################################################################
- 回读: `Blocks/02_dual_db/04block_dual_db_logistic_scheme_harmonize.R` 文件头注释


### `03_index/`

#### `index`
- 路径: `Blocks/03_index/01block_index.R`
- 用途: ##############################################################################
- 典型位置: column_mapping → imputation → index（插补后计算指标，缺失列自动跳过）
- 前置: `require_data = ctx$data$imputed %||% ctx$data$mapped %||% ctx$data$cleaned`
- 写出: ctx$data$cleaned、ctx$data$imputed 中新增指标列； ctx$results$computed_indices（已计算指标名 + 统计摘要） 文件: Tables/Table Index Summary.csv 依赖: dplyr（case_when 条件公式）
- config 节: `config$index`
- 回读: `Blocks/03_index/01block_index.R` 文件头注释


### `04_column_mappings/`

#### `column_mapping`
- 路径: `Blocks/04_column_mappings/01block_column_mapping.R`
- 用途: ##############################################################################
- 典型位置: data_clean 之前或之后（常紧接 data_clean 前，enable=TRUE 时）
- 前置: `require_data = ctx$data$raw（来自 data_clean 加载）或已有 cleaned / imputed`
- config 节: `config$column_mapping`
- 回读: `Blocks/04_column_mappings/01block_column_mapping.R` 文件头注释


### `05_data_clean/`

#### `binary_outcome_cutoff`
- 路径: `Blocks/05_data_clean/07block_binary_outcome_cutoff.R`
- 用途: ##############################################################################
- 典型位置: psychometrics_scale_score / data_clean 之后、imputation 之前
- 前置: `require_data = ctx$data$cleaned %||% ctx$data$raw`
- 回读: `Blocks/05_data_clean/07block_binary_outcome_cutoff.R` 文件头注释

#### `ckm_stroke_data_ingest`
- 路径: `Blocks/05_data_clean/09block_ckm_stroke_data_ingest.R`
- 用途: ##############################################################################
- 回读: `Blocks/05_data_clean/09block_ckm_stroke_data_ingest.R` 文件头注释

#### `cmm_charls_ingest`
- 路径: `Blocks/05_data_clean/10block_cmm_charls_ingest.R`
- 用途: ##############################################################################
- config 节: `config$cmm_metsir_fi`
- 回读: `Blocks/05_data_clean/10block_cmm_charls_ingest.R` 文件头注释

#### `data_clean`
- 路径: `Blocks/05_data_clean/01block_data_clean.R`
- 用途: ##############################################################################
- 典型位置: 第一步或 column_mapping 之后；产出 cleaned 供 imputation
- 前置: `require_config = config$data$rawdata_path（.RData/.rds/.csv 等）或上游 ctx$data$mapped`
- config 节: `config$computed_indices`, `config$data`, `config$data_clean`, `config$project`
- 回读: `Blocks/05_data_clean/01block_data_clean.R` 文件头注释

#### `derived_grouping`
- 路径: `Blocks/05_data_clean/02block_derived_grouping.R`
- 用途: ##############################################################################
- 典型位置: UV → VIF → Cox（tertile）之后；多时点 Cox / nomogram 之前
- config 节: `config$derived_grouping`, `config$jin_index_sofa`
- 回读: `Blocks/05_data_clean/02block_derived_grouping.R` 文件头注释

#### `environment_parent_sum`
- 路径: `Blocks/05_data_clean/05block_environment_parent_sum.R`
- 用途: ##############################################################################
- 典型位置: hashimoto_env_assemble（或已有 voc + Family 编码）之后、
- config 节: `config$environment_parent_sum`
- 回读: `Blocks/05_data_clean/05block_environment_parent_sum.R` 文件头注释

#### `hashimoto_env_assemble`
- 路径: `Blocks/05_data_clean/04block_hashimoto_env_assemble.R`
- 用途: ##############################################################################
- 典型位置: 第一步（在 data_clean 之前）；对齐 Feiler 2026 方法迁移课题
- 前置: `require_config = config$hashimoto_env_assemble$raw_dir（或 data$raw_dir）`
- config 节: `config$hashimoto_env_assemble`
- 回读: `Blocks/05_data_clean/04block_hashimoto_env_assemble.R` 文件头注释

#### `ipaq_activity_days`
- 路径: `Blocks/05_data_clean/08block_ipaq_activity_days.R`
- 用途: ##############################################################################
- 典型位置: data_clean / 问卷导入之后、中介之前
- config 节: `config$ipaq_activity_days`
- 回读: `Blocks/05_data_clean/08block_ipaq_activity_days.R` 文件头注释

#### `psychometrics_scale_score`
- 路径: `Blocks/05_data_clean/03block_psychometrics_scale_score.R`
- 用途: ##############################################################################
- 典型位置: data_clean 之后、imputation / LPA / 中介之前
- config 节: `config$psychometrics_scale_score`
- 回读: `Blocks/05_data_clean/03block_psychometrics_scale_score.R` 文件头注释

#### `sleep_group5`
- 路径: `Blocks/05_data_clean/06block_sleep_group5.R`
- 用途: ##############################################################################
- 典型位置: 纳排后、Cox / KM / 亚组之前
- config 节: `config$sleep_group5`
- 回读: `Blocks/05_data_clean/06block_sleep_group5.R` 文件头注释


### `06_imputation/`

#### `analysis_exclusion`
- 路径: `Blocks/06_imputation/03block_analysis_exclusion.R`
- 用途: ##############################################################################
- 典型位置: competing_index_exposure 之后、trim_index_extreme / 表导出之前
- config 节: `config$analysis_exclusion`
- 回读: `Blocks/06_imputation/03block_analysis_exclusion.R` 文件头注释

#### `imputation`
- 路径: `Blocks/06_imputation/01block_imputation.R`
- 用途: ##############################################################################
- 典型位置: data_clean（± column_mapping）之后；下游均读 ctx$data$imputed
- 前置: `require_data = ctx$data$mapped %||% ctx$data$cleaned`
- config 节: `config$analysis_var_policy`, `config$imputation`
- 回读: `Blocks/06_imputation/01block_imputation.R` 文件头注释

#### `prognosis_outcome_landmark`
- 路径: `Blocks/06_imputation/04block_prognosis_outcome_landmark.R`
- 用途: ##############################################################################
- 典型位置: imputation 之后、baseline_binary 之前
- config 节: `config$prognosis_outcome`, `config$survival`
- 回读: `Blocks/06_imputation/04block_prognosis_outcome_landmark.R` 文件头注释

#### `skew_log1p`
- 路径: `Blocks/06_imputation/05block_skew_log1p.R`
- 用途: ##############################################################################
- config 节: `config$skew_log1p`
- 回读: `Blocks/06_imputation/05block_skew_log1p.R` 文件头注释

#### `trim_index_extreme`
- 路径: `Blocks/06_imputation/02block_trim_index_extreme.R`
- 用途: ##############################################################################
- config 节: `config$incidence`, `config$incidence_batch`
- 回读: `Blocks/06_imputation/02block_trim_index_extreme.R` 文件头注释


### `07_baseline/`

#### `baseline_binary`
- 路径: `Blocks/07_baseline/01block_baseline_binary.R`
- 用途: ##############################################################################
- 典型位置: imputation 后；strata 列须恰好 2 水平（low/high 或 Case/Control）
- 前置: `require_data = ctx$data$imputed %||% ctx$data$cleaned`; `require_strata_levels = 2L, # 分层列水平数必须恰好为 2，否则 pause / stop`
- config 节: `config$analysis_var_policy`, `config$baseline_binary`
- 回读: `Blocks/07_baseline/01block_baseline_binary.R` 文件头注释

#### `baseline_multiclass`
- 路径: `Blocks/07_baseline/02block_baseline_multiclass.R`
- 用途: ##############################################################################
- 典型位置: imputation 后；strata 水平数 >= 3（ANOVA / Kruskal-Wallis）
- 前置: `require_data = ctx$data$imputed %||% ctx$data$cleaned`; `require_strata_levels_min = 3L, # 分层列水平数 >= 3，否则 pause / stop`
- config 节: `config$analysis_var_policy`, `config$baseline_multiclass`
- 回读: `Blocks/07_baseline/02block_baseline_multiclass.R` 文件头注释

#### `baseline_nhanes`
- 路径: `Blocks/07_baseline/03block_baseline_nhanes.R`
- 用途: ##############################################################################
- 典型位置: obj 之后；读 ctx$results$nhanes_design（加权 Table 1 + 正态性 Table S）
- 前置: `require_data = ctx$results$nhanes_design # 须先 run_block(obj)`
- config 节: `config$analysis_var_policy`, `config$baseline_nhanes`, `config$nhanes`
- 回读: `Blocks/07_baseline/03block_baseline_nhanes.R` 文件头注释

#### `baseline_node_means`
- 路径: `Blocks/07_baseline/08block_baseline_node_means.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/08block_baseline_node_means.R` 文件头注释

#### `baseline_quartile_table1`
- 路径: `Blocks/07_baseline/09block_baseline_quartile_table1.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/09block_baseline_quartile_table1.R` 文件头注释

#### `baseline_trajectory_table1`
- 路径: `Blocks/07_baseline/10block_baseline_trajectory_table1.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/10block_baseline_trajectory_table1.R` 文件头注释

#### `baseline_two_arm_means`
- 路径: `Blocks/07_baseline/07block_baseline_two_arm_means.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/07block_baseline_two_arm_means.R` 文件头注释

#### `baseline_two_group_means`
- 路径: `Blocks/07_baseline/06block_baseline_two_group_means.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/06block_baseline_two_group_means.R` 文件头注释

#### `pamob_baseline_charls`
- 路径: `Blocks/07_baseline/04block_pamob_baseline_charls.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/04block_pamob_baseline_charls.R` 文件头注释

#### `pamob_baseline_nhanes`
- 路径: `Blocks/07_baseline/05block_pamob_baseline_nhanes.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/05block_pamob_baseline_nhanes.R` 文件头注释

#### `table1_by_class_ckm`
- 路径: `Blocks/07_baseline/11block_table1_by_class_ckm.R`
- 用途: ##############################################################################
- 回读: `Blocks/07_baseline/11block_table1_by_class_ckm.R` 文件头注释


### `08_boxplot/`

#### `boxplot`
- 路径: `Blocks/08_boxplot/01block_boxplot.R`
- 用途: ##############################################################################
- 典型位置: baseline 之后（可用 sig_vars 或 survival/logistic 指定指标）
- config 节: `config$boxplot`
- 回读: `Blocks/08_boxplot/01block_boxplot.R` 文件头注释

#### `boxplot_train_validation`
- 路径: `Blocks/08_boxplot/02block_boxplot_train_validation.R`
- 用途: ##############################################################################
- 典型位置: train_validation + imputation 之后
- 回读: `Blocks/08_boxplot/02block_boxplot_train_validation.R` 文件头注释


### `09_univariate/`

#### `univariate_incidence_binary`
- 路径: `Blocks/09_univariate/02block_univariate_incidence_binary.R`
- 用途: ##############################################################################
- 典型位置: incidence + 非 NHANES；二分类结局；下游 multivariate_incidence_binary
- 前置: `require_data = ctx$data$imputed %||% ctx$data$cleaned`; `require_study = incidence；classification_mode 为 binary`
- config 节: `config$univariate_incidence_binary`
- 回读: `Blocks/09_univariate/02block_univariate_incidence_binary.R` 文件头注释

#### `univariate_incidence_multiclass`
- 路径: `Blocks/09_univariate/03block_univariate_incidence_multiclass.R`
- 用途: ##############################################################################
- 典型位置: imputation 后；study_type=incidence；classification_mode=multiclass
- 前置: `require_data = ctx$data$imputed %||% ctx$data$cleaned`; `require_study = incidence；结局水平数 >= 3；非 NHANES`
- config 节: `config$univariate_incidence_multiclass`
- 回读: `Blocks/09_univariate/03block_univariate_incidence_multiclass.R` 文件头注释

#### `univariate_nhanes`
- 路径: `Blocks/09_univariate/04block_univariate_nhanes.R`
- 用途: ##############################################################################
- 前置: `require_data = ctx$results$nhanes_design # 须先 run_block(obj)`
- config 节: `config$nhanes`, `config$univariate_nhanes`
- 回读: `Blocks/09_univariate/04block_univariate_nhanes.R` 文件头注释

#### `univariate_prognosis`
- 路径: `Blocks/09_univariate/01block_univariate_prognosis.R`
- 用途: ##############################################################################
- 典型位置: imputation 后；study_type=prognosis；供 multivariate_prognosis 读 univar_coef
- 前置: `require_data = ctx$data$imputed %||% ctx$data$cleaned`; `require_study = project$study_type == "prognosis"`
- config 节: `config$univariate_prognosis`
- 回读: `Blocks/09_univariate/01block_univariate_prognosis.R` 文件头注释


### `10_multivariate/`

#### `multivariate_covariate_resolve`
- 路径: `Blocks/10_multivariate/05block_multivariate_covariate_resolve.R`
- 用途: ##############################################################################
- 典型位置: multivariate_* 之后、multicollinearity_*_final 之前
- 回读: `Blocks/10_multivariate/05block_multivariate_covariate_resolve.R` 文件头注释

#### `multivariate_incidence_binary`
- 路径: `Blocks/10_multivariate/02block_multivariate_incidence_binary.R`
- 用途: ##############################################################################
- 典型位置: ... multicollinearity_final → [dual_db_covariate_harmonize] →
- config 节: `config$multivariate_incidence_bina