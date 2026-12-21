###############################################################################
#  pipeline_runner.R — 通用 Block 流水线引擎
#  block 名 → 源文件映射在此维护；config 只放参数，不放 run_block 代码
#
#  run_pipeline(..., run_opts):
#    from  — 从某步之后续跑（block 名或 step03_imputation）
#    to    — 只跑到某步（含该步）
#    only  — 只跑列出的 block（保持 pipeline$blocks 顺序）
###############################################################################

pipeline_engine_root <- function(root) {
  root <- normalizePath(as.character(root)[1L], winslash = "/", mustWork = FALSE)
  if (file.exists(file.path(root, "Blocks", "00_index", "01block_index.R"))) return(root)
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (nzchar(eng)) {
    eng <- normalizePath(eng, winslash = "/", mustWork = FALSE)
    if (file.exists(file.path(eng, "Blocks", "00_index", "01block_index.R"))) return(eng)
  }
  root
}

pipeline_block_sources <- function(root) {
  root <- pipeline_engine_root(root)
  b <- function(...) file.path(root, "Blocks", ...)
  list(
    data_clean                    = b("02_data_clean/01block_data_clean.R"),
    derived_grouping              = b("02_data_clean/02block_derived_grouping.R"),
    psychometrics_scale_score     = b("02_data_clean/03block_psychometrics_scale_score.R"),
    sleep_group5                  = b("02_data_clean/06block_sleep_group5.R"),
    binary_outcome_cutoff         = b("02_data_clean/07block_binary_outcome_cutoff.R"),
    ipaq_activity_days            = b("02_data_clean/08block_ipaq_activity_days.R"),
    hashimoto_env_assemble        = b("02_data_clean/04block_hashimoto_env_assemble.R"),
    environment_parent_sum        = b("02_data_clean/05block_environment_parent_sum.R"),
    dag_minimal_adjust            = b("84_dag/01block_dag_minimal_adjust.R"),
    attrition_flowchart           = b("00_attrition/01block_attrition_flowchart.R"),
    column_mapping                = b("01_column_mappings/01block_column_mapping.R"),
    dual_db_column_harmonize      = b("00_dual_db/01block_dual_db_column_harmonize.R"),
    dual_db_covariate_harmonize   = b("00_dual_db/02block_dual_db_covariate_harmonize.R"),
    dual_db_logistic_branch_harmonize = b("00_dual_db/03block_dual_db_logistic_branch_harmonize.R"),
    dual_db_logistic_scheme_harmonize = b("00_dual_db/04block_dual_db_logistic_scheme_harmonize.R"),
    dual_db_logistic_main_table_realign = b("00_dual_db/05block_dual_db_logistic_main_table_realign.R"),
    imputation                    = b("03_imputation/01block_imputation.R"),
    prognosis_outcome_landmark    = b("03_imputation/04block_prognosis_outcome_landmark.R"),
    skew_log1p                    = b("03_imputation/05block_skew_log1p.R"),
    environment_voc_log_transform = b("35_environment/prep/00block_environment_voc_log_transform.R"),
    trim_index_extreme            = b("03_imputation/02block_trim_index_extreme.R"),
    analysis_exclusion            = b("03_imputation/03block_analysis_exclusion.R"),
    index                         = b("00_index/01block_index.R"),
    baseline_binary               = b("04_baseline/01block_baseline_binary.R"),
    baseline_multiclass           = b("04_baseline/02block_baseline_multiclass.R"),
    baseline_nhanes               = b("04_baseline/03block_baseline_nhanes.R"),
    boxplot                       = b("05_boxplot/01block_boxplot.R"),
    univariate_prognosis          = b("06_univariate/01block_univariate_prognosis.R"),
    univariate_incidence_binary   = b("06_univariate/02block_univariate_incidence_binary.R"),
    univariate_nhanes             = b("06_univariate/04block_univariate_nhanes.R"),
    multivariate_prognosis        = b("07_multivariate/01block_multivariate_prognosis.R"),
    multivariate_prognosis_harmonized = b("07_multivariate/01block_multivariate_prognosis.R"),
    multivariate_incidence_binary = b("07_multivariate/02block_multivariate_incidence_binary.R"),
    multivariate_incidence_harmonized = b("07_multivariate/02block_multivariate_incidence_binary.R"),
    multivariate_nhanes           = b("07_multivariate/04block_multivariate_nhanes.R"),
    multivariate_nhanes_harmonized = b("07_multivariate/04block_multivariate_nhanes.R"),
    multivariate_covariate_resolve = b("07_multivariate/05block_multivariate_covariate_resolve.R"),
    multivariate_linear_continuous = b("07_multivariate/06block_multivariate_linear_continuous.R"),
    multicollinearity             = b("08_vif/01block_multicollinearity.R"),
    multicollinearity_screen      = b("08_vif/01block_multicollinearity.R"),
    multicollinearity_final       = b("08_vif/01block_multicollinearity.R"),
    multicollinearity_nhanes_screen = b("08_vif/02block_multicollinearity_nhanes_weighted.R"),
    multicollinearity_nhanes_final  = b("08_vif/02block_multicollinearity_nhanes_weighted.R"),
    correlation                   = b("09_correlation/01block_correlation.R"),
    dxa_qct_agreement             = b("75_dxa_qct/01block_dxa_qct_agreement.R"),
    diagnostic_vs_fracture        = b("75_dxa_qct/02block_diagnostic_vs_fracture.R"),
    modality_discordance_profile  = b("75_dxa_qct/03block_modality_discordance_profile.R"),
    ## cum_egdr_kmeans：正式源在 Blocks/76；blocks_shell 为同内容符号链接
    ckm_attrition_flowchart       = b("76_cum_egdr_kmeans_ckm_full/00block_ckm_attrition_flowchart.R"),
    ckm_stroke_data_ingest        = b("76_cum_egdr_kmeans_ckm_full/01block_ckm_stroke_data_ingest.R"),
    cum_exposure_build            = b("76_cum_egdr_kmeans_ckm_full/02block_cum_exposure_build.R"),
    kmeans_elbow_bivar            = b("76_cum_egdr_kmeans_ckm_full/03block_kmeans_elbow_bivar.R"),
    model1_scheme_cascade         = b("76_cum_egdr_kmeans_ckm_full/03b_block_model1_scheme_cascade.R"),
    kmeans_trajectory_panels      = b("76_cum_egdr_kmeans_ckm_full/04block_kmeans_trajectory_panels.R"),
    table1_by_class_ckm           = b("76_cum_egdr_kmeans_ckm_full/04b_block_table1_by_class_ckm.R"),
    logistic_cum_index_bundle     = b("76_cum_egdr_kmeans_ckm_full/05block_logistic_cum_index_bundle.R"),
    rcs_ckm_strata_panels         = b("76_cum_egdr_kmeans_ckm_full/06block_rcs_ckm_strata_panels.R"),
    sensitivity_cox_mice_bundle   = b("76_cum_egdr_kmeans_ckm_full/07block_sensitivity_cox_mice_bundle.R"),
    table3_class_subgroup_forests = b("76_cum_egdr_kmeans_ckm_full/08block_table3_class_subgroup_forests.R"),
    age_adjustment_sensitivity    = b("76_cum_egdr_kmeans_ckm_full/10block_ckm_age_adjustment_sensitivity.R"),
    ckm_pub_finalize              = b("76_cum_egdr_kmeans_ckm_full/09block_ckm_pub_finalize.R"),
    ## 联合轨迹发病（GBMTM joint trajectories）：正式源在 Blocks/82
    tj_data_ingest              = b("26_trajectory/34block_trajectory_joint_ingest.R"),
    tj_gbmtm_fit                = b("26_trajectory/33block_trajectory_gbmtm_fit.R"),
    tj_cox_rubin                = b("10_cox/19block_cox_trajectory_class_rubin.R"),
    tj_subgroup                 = b("18_subgroup/16block_subgroup_trajectory_class.R"),
    tj_sensitivity              = b("36_sensitivity/05block_sensitivity_trajectory_class.R"),
    tj_pub_export               = b("85_pub_export/01block_tj_pub_export.R"),
    tj_finegray_rubin           = b("55_competing_risk/21block_competing_trajectory_class_fg.R"),
    tj_lit_export               = b("85_pub_export/02block_tj_lit_export.R"),
    gallstone_flowchart           = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "00block_gallstone_flowchart.R"),
    gallstone_data_ingest         = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "01block_gallstone_data_ingest.R"),
    gallstone_uv_covariate_screen = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "01a_block_gallstone_uv_covariate_screen.R"),
    gallstone_assoc_or_panels     = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "02block_gallstone_assoc_or_panels.R"),
    gallstone_rcs_panels          = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "03block_gallstone_rcs_panels.R"),
    gallstone_table1              = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "04block_gallstone_table1.R"),
    gallstone_train_split         = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "05block_gallstone_train_split.R"),
    gallstone_lasso_onese         = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "06block_gallstone_lasso_onese.R"),
    gallstone_mv_nomogram         = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "07block_gallstone_mv_nomogram.R"),
    gallstone_roc_cal_boot        = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "08block_gallstone_roc_cal_boot.R"),
    gallstone_dca_cic             = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "09block_gallstone_dca_cic.R"),
    gallstone_subgroup_sex        = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "10block_gallstone_subgroup_sex.R"),
    gallstone_pub_finalize        = file.path(root, "run", "gallstone_nomogram", "blocks_shell", "11block_gallstone_pub_finalize.R"),
    lca                           = b("30_lca/01block_lca.R"),
    latent_profile_tidylpa        = b("83_latent_profile/01block_latent_profile_tidylpa.R"),
    latent_profile_domain_profiles = b("83_latent_profile/02block_latent_profile_domain_profiles.R"),
    latent_profile_standardized_profiles = b("83_latent_profile/03block_latent_profile_standardized_profiles.R"),
    subtype_viz                   = b("31_subtype_viz/01block_subtype_viz.R"),
    chord_diagram                 = b("29_chord_diagram/01block_chord_diagram.R"),
    cox_binary                    = b("10_cox/01block_cox_binary.R"),
    cox_subphenotype              = b("10_cox/07block_cox_subphenotype_multimodel.R"),
    cox_tertile                   = b("10_cox/02block_cox_tertile.R"),
    cox_quartile                  = b("10_cox/03block_cox_quartile.R"),
    cox_quintile                  = b("10_cox/04block_cox_quintile.R"),
    cox_sextile                   = b("10_cox/05block_cox_sextile.R"),
    cox_interaction               = b("10_cox/06block_cox_interaction.R"),
    cox_ml_continuous_batch       = b("10_cox/08block_cox_ml_continuous_batch.R"),
    cox_multi_horizon             = b("10_cox/09block_cox_multi_horizon.R"),
    logistic_binary_glm           = b("11_logistic/04block_logistic_binary_glm.R"),
    logistic_nomogram             = b("11_logistic/20block_logistic_nomogram.R"),
    logistic_subphenotype         = b("11_logistic/12block_logistic_subphenotype_multimodel.R"),
    logistic_binary_clogit        = b("11_logistic/07block_logistic_binary_clogit.R"),
    logistic_quartile_glm         = b("11_logistic/01block_logistic_quartile_glm.R"),
    logistic_quartile_glm_rcs     = b("11_logistic/01block_logistic_quartile_glm.R"),
    logistic_quintile_glm         = b("11_logistic/02block_logistic_quintile_glm.R"),
    logistic_quintile_glm_rcs     = b("11_logistic/02block_logistic_quintile_glm.R"),
    logistic_tertile_glm          = b("11_logistic/05block_logistic_tertile_glm.R"),
    logistic_tertile_glm_rcs      = b("11_logistic/05block_logistic_tertile_glm.R"),
    logistic_binary_glm_rcs       = b("11_logistic/04block_logistic_binary_glm.R"),
    logistic_quartile_nhanes_weighted     = b("11_logistic/13block_logistic_quartile_nhanes_weighted.R"),
    logistic_quartile_nhanes_weighted_rcs = b("11_logistic/13block_logistic_quartile_nhanes_weighted.R"),
    logistic_tertile_nhanes_weighted      = b("11_logistic/14block_logistic_tertile_nhanes_weighted.R"),
    logistic_tertile_nhanes_weighted_rcs  = b("11_logistic/14block_logistic_tertile_nhanes_weighted.R"),
    logistic_binary_nhanes_weighted       = b("11_logistic/15block_logistic_binary_nhanes_weighted.R"),
    logistic_binary_nhanes_weighted_rcs = b("11_logistic/15block_logistic_binary_nhanes_weighted.R"),
    logistic_rcs_cutoff_nhanes_weighted = b("11_logistic/16block_logistic_rcs_cutoff_nhanes_weighted.R"),
    logistic_nhanes_weighted_common     = b("11_logistic/00logistic_nhanes_weighted_common.R"),
    logistic_iptw_weighted_common       = b("11_logistic/00logistic_iptw_weighted_common.R"),
    km_binary                     = b("27_KM/01block_km_binary.R"),
    km_strata                     = b("27_KM/02block_km_strata.R"),
    km_continuous_router          = b("27_KM/03block_km_continuous_router.R"),
    plot_cutoff                   = b("28_plot/01block_plot_cutoff.R"),
    plot_histogram                = b("28_plot/02block_histogram.R"),
    unsupervised_clustering_table = b("18_subgroup/06block_subgroup_unsupervised_clustering.R"),
    obj                           = b("12_obj/01block_obj.R"),
    cutoff                        = b("14_cutoff/01block_cutoff.R"),
    rcs_prognosis                 = b("15_rcs/01block_rcs_prognosis.R"),
    rcs_incidence                 = b("15_rcs/02block_rcs_incidence.R"),
    rcs_nhanes                    = b("15_rcs/03block_rcs_nhanes.R"),
    rcs_prognosis_by_group        = b("15_rcs/04block_rcs_prognosis_by_group.R"),
    rcs_sofa_horizon              = b("15_rcs/06block_rcs_sofa_horizon.R"),
    rcs_ml_feature_panel          = b("15_rcs/08block_rcs_ml_feature_panel.R"),
    stepp_prognosis               = b("32_stepp/01block_stepp_prognosis.R"),
    # 实体目录 16_weightcox（历史名 16_segmented_cox；Blocks 下保留同名软链兼容）
    segmented_cox_binary          = b("16_weightcox/01block_segmented_cox_binary.R"),
    segmented_cox_tertile         = b("16_weightcox/02block_segmented_cox_tertile.R"),
    segmented_cox_quartile        = b("16_weightcox/03block_segmented_cox_quartile.R"),
    train_validation              = b("21_train_validation/01block_train_validation.R"),
    train_validation_locked_split = b("21_train_validation/02block_train_validation_locked_split.R"),
    ml_eval_common                = b("22_ml_models/00block_ml_eval_common.R"),
    ml_dt                         = b("22_ml_models/01block_ml_dt.R"),
    ml_rf                         = b("22_ml_models/02block_ml_rf.R"),
    ml_xgboost                    = b("22_ml_models/03block_ml_xgboost.R"),
    ml_enet                       = b("22_ml_models/04block_ml_enet.R"),
    ml_rsvm                       = b("22_ml_models/05block_ml_rsvm.R"),
    ml_mlp                        = b("22_ml_models/06block_ml_mlp.R"),
    ml_realmlp                    = b("22_ml_models/07block_ml_realmlp.R"),
    ml_logistic                   = b("22_ml_models/08block_ml_logistic.R"),
    ml_lightgbm                   = b("22_ml_models/09block_ml_lightgbm.R"),
    ml_knn                        = b("22_ml_models/10block_ml_knn.R"),
    ml_adaboost                   = b("22_ml_models/11block_ml_adaboost.R"),
    ml_catboost                   = b("22_ml_models/12block_ml_catboost.R"),
    ml_tabpfn                     = b("22_ml_models/13block_ml_tabpfn.R"),
    ml_tabpfnv2                   = b("22_ml_models/14block_ml_tabpfnv2.R"),
    ml_realtabpfn_2_5             = b("22_ml_models/15block_ml_realtabpfn_2_5.R"),
    ml_tablcl_v2                  = b("22_ml_models/16block_ml_tablcl_v2.R"),
    ml_small_sample_python_cv     = b("22_ml_models/29block_ml_small_sample_python_cv.R"),
    ml_rsf                        = b("22_ml_models/18block_ml_rsf.R"),
    ml_xgbsurv                    = b("22_ml_models/19block_ml_xgbsurv.R"),
    ml_coxboost                   = b("22_ml_models/20block_ml_surv_extra_models.R"),
    ml_gbmsurv                    = b("22_ml_models/20block_ml_surv_extra_models.R"),
    ml_ridge_cox                  = b("22_ml_models/20block_ml_surv_extra_models.R"),
    ml_enet_cox                   = b("22_ml_models/20block_ml_surv_extra_models.R"),
    ml_survivalsvm                = b("22_ml_models/20block_ml_surv_extra_models.R"),
    ml_mboost_cox                 = b("22_ml_models/20block_ml_surv_extra_models.R"),
    ml_aggregate                  = b("22_ml_models/17block_ml_aggregate.R"),
    cart_decision_path            = b("22_ml_models/21block_cart_decision_path.R"),
    ml_naive_bayes                = b("22_ml_models/22block_ml_naive_bayes.R"),
    ml_gbdt                       = b("22_ml_models/23block_ml_gbdt.R"),
    ml_topsis_fusion              = b("22_ml_models/24block_ml_topsis_fusion.R"),
    ml_tcf_balance_scale          = b("22_ml_models/25block_ml_tcf_balance_scale.R"),
    ml_tcf_sklearn_rscv           = b("22_ml_models/26block_ml_tcf_sklearn_rscv.R"),
    ml_tcf_sklearn_external       = b("22_ml_models/27block_ml_tcf_sklearn_external.R"),
    feature_selection_entropy_stepwise = b("19_feature_selection/11block_feature_selection_entropy_stepwise.R"),
    performance_ml                = b("23_ml_performance/01block_performance_ml.R"),
    performance_ml_combined_2x4   = b("23_ml_performance/02block_performance_ml_combined_2x4.R"),
    ml_small_sample_pub           = b("23_ml_performance/03block_ml_small_sample_pub.R"),
    supplementary_ml              = b("24_ml_supplementary/01block_supplementary_ml.R"),
    ml_small_sample_supp          = b("24_ml_supplementary/02block_ml_small_sample_supp.R"),
    shiny_dynnom                  = b("25_shiny/01block_shiny_dynnom.R"),
    shiny_ml_app                  = b("25_shiny/02block_shiny_ml_app.R"),
    feature_selection_lasso       = b("19_feature_selection/01block_feature_selection_lasso.R"),
    feature_selection_boruta      = b("19_feature_selection/02block_feature_selection_boruta.R"),
    feature_selection_bayesian    = b("19_feature_selection/03block_feature_selection_bayesian.R"),
    feature_selection_random_forest = b("19_feature_selection/04block_feature_selection_random_forest.R"),
    feature_selection_bagged_trees  = b("19_feature_selection/05block_feature_selection_bagged_trees.R"),
    feature_selection_lvq         = b("19_feature_selection/06block_feature_selection_lvq.R"),
    feature_selection_consensus   = b("19_feature_selection/07block_feature_selection_consensus.R"),
    feature_selection_venn        = b("19_feature_selection/08block_feature_selection_venn.R"),
    feature_selection_lasso_cox   = b("19_feature_selection/10block_feature_selection_lasso_cox.R"),
    feature_selection_boruta_treebag_consensus = b("19_feature_selection/12block_feature_selection_boruta_treebag_consensus.R"),
    ml_feature_selection_bundle   = b("24_ml_dual/02block_ml_feature_selection_bundle.R"),
    ml_models_bundle              = b("24_ml_dual/03block_ml_models_bundle.R"),
    ml_id_deduplicate             = b("24_ml_dual/00block_ml_id_deduplicate.R"),
    ml_inherit_primary_features   = b("24_ml_dual/01block_ml_inherit_primary_features.R"),
    ml_logistic_multi_index_bundle = b("24_ml_dual/04block_ml_logistic_multi_index_bundle.R"),
    ml_assoc_bundle               = b("24_ml_dual/05block_ml_assoc_bundle.R"),
    ml_vif_train_test             = b("24_ml_dual/06block_ml_vif_train_test.R"),
    ml_assoc_covariate_resolve    = b("24_ml_dual/07block_ml_assoc_covariate_resolve.R"),
    ml_eval_external              = b("24_ml_dual/08block_ml_eval_external.R"),
    ml_nafld_feature_spaces       = b("22_ml_models/01block_ml_nafld_feature_spaces.R"),
    ml_nafld_nested_cv            = b("22_ml_models/02block_ml_nafld_nested_cv.R"),
    ml_nafld_score_compare        = b("22_ml_models/03block_ml_nafld_score_compare.R"),
    ml_nafld_pub_finalize         = file.path(root, "run", "ml", "blocks_shell", "04block_ml_nafld_pub_finalize.R"),
    ml_nafld_external_bridge      = file.path(root, "run", "ml", "blocks_shell", "06block_ml_nafld_external_bridge.R"),
    ml_nafld_omics_display        = file.path(root, "run", "ml", "blocks_shell", "08block_ml_nafld_omics_display.R"),
    glide_fetch_stations          = b("74_glide_sol/01block_glide_fetch_stations.R"),
    glide_domain_inputs           = b("74_glide_sol/02block_glide_domain_inputs.R"),
    glide_wind_coeff              = b("74_glide_sol/03block_glide_wind_coeff.R"),
    glide_meteo_forcing           = b("74_glide_sol/04block_glide_meteo_forcing.R"),
    glide_solweig_run             = b("74_glide_sol/05block_glide_solweig_run.R"),
    glide_station_extract         = b("74_glide_sol/06block_glide_station_extract.R"),
    glide_validate_metrics        = b("74_glide_sol/07block_glide_validate_metrics.R"),
    glide_figures_all             = b("74_glide_sol/08block_glide_figures_all.R"),
    glide_appendix_tables         = b("74_glide_sol/09block_glide_appendix_tables.R"),
    glide_pub_finalize            = b("74_glide_sol/10block_glide_pub_finalize.R"),
    ROC                           = b("13_roc/01block_ROC.R"),
    simple_ROC                    = b("13_roc/02block_simple_ROC.R"),
    clinical_threshold_dca        = b("13_roc/03block_clinical_threshold_dca.R"),
    shap                          = b("17_shap/01block_shap.R"),
    shap_glm                      = b("17_shap/02block_shap_glm.R"),
    shap_primary_kernel           = b("17_shap/03block_shap_primary_kernel.R"),
    subgroup_prognosis            = b("18_subgroup/01block_subgroup_prognosis.R"),
    subgroup_incidence            = b("18_subgroup/02block_subgroup_incidence.R"),
    subgroup_nhanes_weighted      = b("18_subgroup/03block_subgroup_nhanes_weighted.R"),
    subgroup_prognosis_continuous = b("18_subgroup/04block_subgroup_prognosis_continuous.R"),
    subgroup_incidence_continuous = b("18_subgroup/05block_subgroup_incidence_continuous.R"),
    subgroup_continuous_or_forest = b("18_subgroup/17block_subgroup_continuous_or_forest.R"),
    mediation_prognosis           = b("20_mediation/01block_mediation_prognosis.R"),
    mediation_incidence           = b("20_mediation/02block_mediation_incidence.R"),
    mediation_nhanes_weighted     = b("20_mediation/03block_mediation_nhanes_weighted.R"),
    mediation_ers_environment     = b("20_mediation/04block_mediation_ers_environment.R"),
    mediation_subgroup_router     = b("20_mediation/05block_mediation_subgroup_router.R"),
    modmed_data_prep              = b("20_mediation/07block_modmed_data_prep.R"),
    modmed_spearman               = b("20_mediation/08block_modmed_spearman.R"),
    modmed_mediation_batch        = b("20_mediation/09block_modmed_mediation_batch.R"),
    modmed_moderation             = b("20_mediation/10block_modmed_moderation.R"),
    modmed_moderated_mediation    = b("20_mediation/11block_modmed_moderated_mediation.R"),
    modmed_simple_slopes          = b("20_mediation/12block_modmed_simple_slopes.R"),
    mediation_multi_db_cox        = b("20_mediation/13block_mediation_multi_db_cox.R"),
    parallel_competing_mediation  = b("20_mediation/14block_parallel_competing_mediation.R"),
    parallel_path_sem             = b("20_mediation/20block_parallel_path_sem.R"),
    mediation_linear_bootstrap    = b("20_mediation/21block_mediation_linear_bootstrap.R"),
    sensitivity_scenarios         = b("36_sensitivity/01block_sensitivity_scenarios.R"),
    sensitivity_association_scenarios = b("36_sensitivity/06block_sensitivity_association_scenarios.R"),
    process_environment_data      = b("35_environment/prep/01block_process_environment_data.R"),
    prepare_environment_dkd_data  = b("35_environment/prep/00block_prepare_environment_dkd_data.R"),
    environment_lod_screen          = b("35_environment/prep/07block_environment_lod_screen.R"),
    environment_voc_clinical_gate   = b("35_environment/prep/02block_environment_voc_clinical_gate.R"),
    environment_voc_corrplot        = b("35_environment/prep/08block_environment_voc_corrplot.R"),
    environment_subgroup_search     = b("35_environment/prep/05block_environment_subgroup_search.R"),
    environment_voc_extreme_trim    = b("35_environment/prep/06block_environment_voc_extreme_trim.R"),
    remove_outliers               = b("35_environment/prep/02block_remove_outliers.R"),
    table1_summary                = b("35_environment/prep/03block_table1_summary.R"),
    glm_environment_quartile      = b("35_environment/glm/01block_glm_environment_quartile.R"),
    wqs_environment               = b("35_environment/wqs/01block_wqs_environment.R"),
    bkmr_fit                      = b("35_environment/bkmr/01block_bkmr_fit.R"),
    bkmr_analysis                 = b("35_environment/bkmr/02block_bkmr_analysis.R"),
    qgcomp_environment            = b("35_environment/qgcomp/01block_qgcomp_environment.R"),
    environment_target_enrichment = b("35_environment/target/01block_environment_target_enrichment.R"),
    voc_correlation               = b("35_environment/descriptive/01block_voc_correlation.R"),
    environment_characteristics   = b("35_environment/descriptive/02block_environment_characteristics.R"),
    lasso_environment_voc         = b("19_feature_selection/09block_lasso_environment_voc.R"),
    subgroup_environment_or       = b("18_subgroup/09block_subgroup_environment_or.R"),
    environment_single_exposure_transform = b("35_environment/single/01block_environment_single_exposure_transform.R"),
    exwas_unweighted              = b("35_environment/single/02block_exwas_unweighted.R"),
    ers_elastic_net               = b("35_environment/glm/02block_ers_elastic_net.R"),
    wqs_exwas_fixed               = b("35_environment/wqs/02block_wqs_exwas_fixed.R"),
    exwas_gastric_assemble        = b("35_environment/prep/09block_exwas_gastric_assemble.R"),
    dynamic_causal_index_compute  = b("43_dynamic_causal/01block_dynamic_causal_index_compute.R"),
    dynamic_causal_cox_total      = b("43_dynamic_causal/02block_dynamic_causal_cox_total.R"),
    multimorbidity_baseline_category = b("44_multimorbidity/01block_multimorbidity_baseline_category.R"),
    multimorbidity_define_exposures = b("44_multimorbidity/05block_multimorbidity_define_exposures.R"),
    multimorbidity_cognition_zscore = b("44_multimorbidity/06block_multimorbidity_cognition_zscore.R"),
    multimorbidity_gee_cognition  = b("44_multimorbidity/02block_multimorbidity_gee_cognition.R"),
    multimorbidity_gee_trajectory = b("44_multimorbidity/07block_multimorbidity_gee_trajectory.R"),
    multimorbidity_sankey_transition = b("44_multimorbidity/08block_multimorbidity_sankey_transition.R"),
    multimorbidity_empirical_transition = b("44_multimorbidity/09block_multimorbidity_empirical_transition.R"),
    multimorbidity_graphical_abstract = b("44_multimorbidity/10block_multimorbidity_graphical_abstract.R"),
    multimodal_early_fusion       = b("45_multimodal/01block_multimodal_early_fusion.R"),
    env_network_toxicology        = b("35_environment/omics/01block_env_omics_suite.R"),
    env_ml_gene_screen            = b("35_environment/omics/01block_env_omics_suite.R"),
    env_scrna_summary             = b("35_environment/omics/01block_env_omics_suite.R"),
    env_gsea                      = b("35_environment/omics/01block_env_omics_suite.R"),
    env_mr_docking                = b("35_environment/omics/01block_env_omics_suite.R"),
    dynamic_causal_analysis_filter = b("43_dynamic_causal/01block_dynamic_causal_analysis_filter.R"),
    dynamic_causal_cox_baseline   = b("43_dynamic_causal/02block_dynamic_causal_cox_baseline.R"),
    dynamic_causal_meta_merge     = b("43_dynamic_causal/03block_dynamic_causal_meta_merge.R"),
    dynamic_causal_rcs_change       = b("43_dynamic_causal/04block_dynamic_causal_rcs_change.R"),
    multimorbidity_kml3d_trajectory = b("26_trajectory/27block_trajectory_kml3d.R"),
    multimorbidity_gee_stratified = b("44_multimorbidity/02block_multimorbidity_gee_stratified.R"),
    multimorbidity_gee_interaction = b("44_multimorbidity/03block_multimorbidity_gee_interaction.R"),
    multimorbidity_sensitivity_suite = b("44_multimorbidity/04block_multimorbidity_sensitivity_suite.R"),
    multimodal_omics_preprocess   = b("45_multimodal/01block_multimodal_omics_preprocess.R"),
    multimodal_dl_shap            = b("45_multimodal/02block_multimodal_dl_shap.R"),
    complex_network_ggm             = b("50_complex_network/01block_complex_network_ggm.R"),
    complex_network_descriptive     = b("50_complex_network/02block_complex_network_descriptive.R"),
    complex_network_bootnet         = b("50_complex_network/03block_complex_network_bootnet.R"),
    complex_network_covariate_residual = b("50_complex_network/04block_complex_network_covariate_residual.R"),
    complex_network_publication_tables = b("50_complex_network/05block_complex_network_publication_tables.R"),
    complex_network_profile_batch   = b("50_complex_network/06block_complex_network_profile_batch.R"),
    complex_network_lca_panels      = b("50_complex_network/10block_complex_network_lca_panels.R"),
    complex_network_centrality_panels = b("50_complex_network/11block_complex_network_centrality_panels.R"),
    sem_multigroup_path             = b("62_sem_chain_mediation_full/11block_sem_multigroup_path.R"),
    bayesian_bodn                   = b("51_bayesian_comorbidity/01block_bayesian_bodn.R"),
    bayesian_body_clock             = b("51_bayesian_comorbidity/02block_bayesian_body_clock.R"),
    bayesian_bsc_aging              = b("51_bayesian_comorbidity/03block_bayesian_bsc_aging.R"),
    bayesian_outcome_validate       = b("51_bayesian_comorbidity/04block_bayesian_outcome_validate.R"),
    bayesian_bsc_clocks             = b("51_bayesian_comorbidity/05block_bayesian_bsc_clocks.R"),
    bayesian_health_octo_suite      = b("51_bayesian_comorbidity/06block_bayesian_health_octo_suite.R"),
    bayesian_roc_calibration        = b("51_bayesian_comorbidity/07block_bayesian_roc_calibration.R"),
    trajectory_creatinine_pct       = b("26_trajectory/07block_trajectory_creatinine_pct.R"),
    trajectory_wide_to_long         = b("26_trajectory/08block_trajectory_wide_to_long.R"),
    trajectory_lcmm_fit             = b("26_trajectory/09block_trajectory_lcmm_fit.R"),
    trajectory_outcome_models       = b("26_trajectory/10block_trajectory_outcome_models.R"),
    trajectory_prepare_wide_rdata   = b("26_trajectory/11block_trajectory_prepare_wide_rdata.R"),
    trajectory_lcmm_mpcmp_plot      = b("26_trajectory/12block_trajectory_lcmm_mpcmp_plot.R"),
    trajectory_lcmm_external_validate = b("26_trajectory/13block_trajectory_lcmm_external_validate.R"),
    trajectory_outcome_adjusted     = b("26_trajectory/14block_trajectory_outcome_adjusted.R"),
    trajectory_piecewise_cox        = b("26_trajectory/15block_trajectory_piecewise_cox.R"),
    trajectory_weibull_compare      = b("26_trajectory/16block_trajectory_weibull_compare.R"),
    trajectory_jlcm_discovery_validate = b("26_trajectory/17block_trajectory_jlcm_discovery_validate.R"),
    trajectory_km_class             = b("26_trajectory/18block_trajectory_km_class.R"),
    trajectory_dynpred_individual   = b("26_trajectory/19block_trajectory_dynpred_individual.R"),
    trajectory_subgroup_class       = b("26_trajectory/20block_trajectory_subgroup_class.R"),
    trajectory_baseline_by_class    = b("26_trajectory/21block_trajectory_baseline_by_class.R"),
    trajectory_calc_28d_index       = b("26_trajectory/22block_trajectory_calc_28d_index.R"),
    trajectory_pamm                 = b("26_trajectory/30block_trajectory_pamm.R"),
    trajectory_fcimb_rubin_tables   = b("26_trajectory/32block_trajectory_fcimb_rubin_tables.R"),
    trajectory_gbmt                 = b("26_trajectory/01block_trajectory_gbmt.R"),
    trajectory_jlcm                 = b("26_trajectory/02block_trajectory_jlcm.R"),
    trajectory_plot_gbmt            = b("26_trajectory/03block_trajectory_plot_gbmt.R"),
    trajectory_plot_jlcm            = b("26_trajectory/04block_trajectory_plot_jlcm.R"),
    trajectory_chisq                = b("26_trajectory/05block_trajectory_chisq.R"),
    trajectory_dynpred               = b("26_trajectory/06block_trajectory_dynpred.R"),
    cross_lagged_fi_compute         = b("54_cross_lagged/01block_cross_lagged_fi_compute.R"),
    cross_lagged_cox_frailty        = b("54_cross_lagged/02block_cross_lagged_cox_frailty.R"),
    cross_lagged_mediation          = b("54_cross_lagged/03block_cross_lagged_mediation.R"),
    cross_lagged_panel_network      = b("54_cross_lagged/04block_cross_lagged_panel_network.R"),
    cross_lagged_subgroup           = b("54_cross_lagged/05block_cross_lagged_subgroup.R"),
    cross_lagged_km                 = b("54_cross_lagged/06block_cross_lagged_km.R"),
    cross_lagged_mediation_bootstrap = b("54_cross_lagged/07block_cross_lagged_mediation_bootstrap.R"),
    cross_lagged_frailty_transition = b("54_cross_lagged/08block_cross_lagged_frailty_transition.R"),
    cross_lagged_subgroup_extended  = b("54_cross_lagged/09block_cross_lagged_subgroup_extended.R"),
    cross_lagged_sensitivity        = b("54_cross_lagged/10block_cross_lagged_sensitivity.R"),
    cross_lagged_biomarker_cor      = b("54_cross_lagged/11block_cross_lagged_biomarker_cor.R"),
    cross_lagged_meta_merge         = b("54_cross_lagged/12block_cross_lagged_meta_merge.R"),
    cross_lagged_pooled_bind        = b("54_cross_lagged/13block_cross_lagged_pooled_bind.R"),
    cross_lagged_long_prepare       = b("54_cross_lagged/14block_cross_lagged_long_prepare.R"),
    cross_lagged_corr_table         = b("54_cross_lagged/15block_cross_lagged_corr_table.R"),
    cross_lagged_forest_or          = b("54_cross_lagged/16block_cross_lagged_forest_or.R"),
    cross_lagged_network            = b("54_cross_lagged/17block_cross_lagged_network.R"),
    cross_lagged_country_year_bar   = b("54_cross_lagged/18block_cross_lagged_country_year_bar.R"),
    cross_lagged_fig1_group         = b("54_cross_lagged/19block_cross_lagged_fig1_group.R"),
    cross_lagged_change_logistic    = b("54_cross_lagged/20block_cross_lagged_change_logistic.R"),
    cross_lagged_network_bootstrap  = b("54_cross_lagged/22block_cross_lagged_network_bootstrap.R"),
    mediation_longitudinal          = b("20_mediation/06block_mediation_longitudinal.R"),
    competing_tyg_compute           = b("55_competing_risk/01block_competing_tyg_compute.R"),
    competing_lmm_trajectory        = b("26_trajectory/28block_trajectory_lmm.R"),
    competing_finegray              = b("55_competing_risk/03block_competing_finegray.R"),
    competing_rcs                   = b("55_competing_risk/05block_competing_rcs.R"),
    competing_cif_plot              = b("55_competing_risk/06block_competing_cif_plot.R"),
    competing_mixed_cox             = b("55_competing_risk/07block_competing_mixed_cox.R"),
    competing_models_123            = b("55_competing_risk/09block_competing_models_123.R"),
    competing_stratified            = b("55_competing_risk/10block_competing_stratified.R"),
    competing_cox_sensitivity       = b("55_competing_risk/11block_competing_cox_sensitivity.R"),
    competing_ph_calibration        = b("55_competing_risk/12block_competing_ph_calibration.R"),
    competing_index_exposure        = b("55_competing_risk/13block_competing_index_exposure.R"),
    competing_baseline_quartile     = b("55_competing_risk/14block_competing_baseline_quartile.R"),
    competing_baseline_trajectory   = b("55_competing_risk/15block_competing_baseline_trajectory.R"),
    competing_models_123_death      = b("55_competing_risk/16block_competing_models_123_death.R"),
    competing_flowchart             = file.path(root, "run", "competing_risk", "blocks_shell", "17block_competing_flowchart.R"),
    competing_pub_export            = file.path(root, "run", "competing_risk", "blocks_shell", "18block_competing_pub_export.R"),
    competing_supp_tables           = file.path(root, "run", "competing_risk", "blocks_shell", "19block_competing_supp_tables.R"),
    competing_trajectory_cluster    = b("26_trajectory/29block_trajectory_cluster.R"),
    ai_cases_prepare                = b("56_ai_clinical_eval/01block_ai_cases_prepare.R"),
    ai_llm_evaluate                 = b("56_ai_clinical_eval/02block_ai_llm_evaluate.R"),
    ai_guideline_audit              = b("56_ai_clinical_eval/03block_ai_guideline_audit.R"),
    ai_reader_comparison            = b("56_ai_clinical_eval/04block_ai_reader_comparison.R"),
    ai_multiround_sim               = b("56_ai_clinical_eval/05block_ai_multiround_sim.R"),
    ai_llm_multimodel               = b("56_ai_clinical_eval/06block_ai_llm_multimodel.R"),
    ai_reader_study                 = b("56_ai_clinical_eval/07block_ai_reader_study.R"),
    ai_lab_interpret                = b("56_ai_clinical_eval/08block_ai_lab_interpret.R"),
    ai_order_robustness             = b("56_ai_clinical_eval/09block_ai_order_robustness.R"),
    crm_ordinal_logistic            = b("57_crm/01block_crm_ordinal_logistic.R"),
    crm_cox_mortality               = b("57_crm/02block_crm_cox_mortality.R"),
    crm_rcs_sua                     = b("57_crm/03block_crm_rcs_sua.R"),
    mr_twosample                    = b("57_mr/04block_mr_twosample.R"),
    mr_sensitivity                  = b("57_mr/05block_mr_sensitivity.R"),
    mr_snp_screen                   = b("57_mr/06block_mr_snp_screen.R"),
    mr_egger_presso                 = b("57_mr/07block_mr_egger_presso.R"),
    mr_pleiotropy                   = b("57_mr/08block_mr_pleiotropy.R"),
    crm_nhanes_weighted             = b("57_crm/09block_crm_nhanes_weighted.R"),
    crm_gout_strata                 = b("57_crm/10block_crm_gout_strata.R"),
    crm_nhanes_derive             = b("57_crm/01block_crm_nhanes_derive.R"),
    crm_nhanes_flowchart          = file.path(root, "run", "crm_nhanes_mr", "blocks_shell", "02block_crm_nhanes_flowchart.R"),
    crm_nhanes_baseline_weighted  = b("57_crm/03block_crm_nhanes_baseline_weighted.R"),
    crm_nhanes_km_pub             = b("57_crm/04block_crm_nhanes_km_pub.R"),
    crm_nhanes_ordinal_pub        = b("57_crm/05block_crm_nhanes_ordinal_pub.R"),
    crm_nhanes_cox_pub            = b("57_crm/06block_crm_nhanes_cox_pub.R"),
    crm_nhanes_rcs_pub            = b("57_crm/07block_crm_nhanes_rcs_pub.R"),
    crm_nhanes_pub_align          = file.path(root, "run", "crm_nhanes_mr", "blocks_shell", "08block_crm_nhanes_pub_align.R"),
    crm_mr_figures                = b("57_crm/09block_crm_mr_figures.R"),
    crm_nhanes_subgroup_supp      = b("57_crm/10block_crm_nhanes_subgroup_supp.R"),
    crm_mr_literature             = file.path(root, "run", "crm_nhanes_mr", "blocks_shell", "11block_crm_mr_literature.R"),
    crm_nhanes_pub_deliverables   = file.path(root, "run", "crm_nhanes_mr", "blocks_shell", "12block_crm_nhanes_pub_deliverables.R"),
    crm_multivariate_prognosis    = b("57_crm/13block_crm_multivariate_prognosis.R"),
    medication_composite_risk       = b("58_medication_regimen/01block_medication_composite_risk.R"),
    medication_descriptive          = b("58_medication_regimen/02block_medication_descriptive.R"),
    medication_km_treatment         = b("58_medication_regimen/03block_medication_km_treatment.R"),
    medication_chemo_strata         = b("58_medication_regimen/04block_medication_chemo_strata.R"),
    medication_trial_comparisons    = b("58_medication_regimen/05block_medication_trial_comparisons.R"),
    medication_stepp_strata         = b("58_medication_regimen/06block_medication_stepp_strata.R"),
    medication_literature_targets   = file.path(root, "run", "medication_regimen", "blocks_shell", "07block_medication_literature_targets.R"),
    markov_state_prep               = b("59_markov/01block_markov_state_prep.R"),
    markov_msm_fit                  = b("59_markov/02block_markov_msm_fit.R"),
    markov_life_expectancy          = b("59_markov/03block_markov_life_expectancy.R"),
    markov_apoe_lifestyle           = b("59_markov/04block_markov_apoe_lifestyle.R"),
    markov_msm_bootstrap            = b("59_markov/05block_markov_msm_bootstrap.R"),
    markov_life_table_figure        = b("59_markov/06block_markov_life_table_figure.R"),
    markov_apoe_le_difference       = b("59_markov/07block_markov_apoe_le_difference.R"),
    markov_sensitivity_glmm         = b("59_markov/08block_markov_sensitivity_glmm.R"),
    cdc_wonder_fetch                = b("60_cits/05block_cdc_wonder_fetch.R"),
    cits_aggregate_monthly          = b("60_cits/01block_cits_aggregate_monthly.R"),
    cits_model_fit                  = b("60_cits/02block_cits_model_fit.R"),
    cits_sensitivity                = b("60_cits/03block_cits_sensitivity.R"),
    cits_plot                       = b("60_cits/04block_cits_plot.R"),
    cits_model_full                 = b("60_cits/06block_cits_model_full.R"),
    cits_sensitivity_extended       = b("60_cits/07block_cits_sensitivity_extended.R"),
    cits_publication_tables         = file.path(root, "run", "cdc_wonder", "blocks_shell", "08block_cits_publication_tables.R"),
    network_temp_prepare_long       = b("61_network_temperature/01block_network_temp_prepare_long.R"),
    network_temp_compute            = b("61_network_temperature/02block_network_temp_compute.R"),
    network_temp_trajectory         = b("61_network_temperature/03block_network_temp_trajectory.R"),
    network_temp_outcome_assoc      = b("61_network_temperature/04block_network_temp_outcome_assoc.R"),
    network_temp_ggm_fit            = b("61_network_temperature/05block_network_temp_ggm_fit.R"),
    network_temp_mixed_model        = b("61_network_temperature/06block_network_temp_mixed_model.R"),
    network_temp_centrality         = b("61_network_temperature/07block_network_temp_centrality.R"),
    network_temp_cohort_summary     = b("61_network_temperature/08block_network_temp_cohort_summary.R"),
    network_temp_literature_validate = file.path(root, "run", "network_temperature", "blocks_shell", "09block_network_temp_literature_validate.R"),
    sem_data_prep                   = b("62_sem/01block_sem_data_prep.R"),
    sem_descriptive                 = b("62_sem/02block_sem_descriptive.R"),
    sem_cox_baseline                = b("62_sem/03block_sem_cox_baseline.R"),
    sem_path_lavaan                 = b("62_sem/04block_sem_path_lavaan.R"),
    sem_chain_mediation             = b("62_sem/05block_sem_chain_mediation.R"),
    sem_stratified                  = b("62_sem/06block_sem_stratified.R"),
    sem_sensitivity                 = b("62_sem/07block_sem_sensitivity.R"),
    sem_cox_chain_mediation         = b("62_sem/08block_sem_cox_chain_mediation.R"),
    sem_cfa_cronbach                = b("62_sem/09block_sem_cfa_cronbach.R"),
    sem_literature_validate         = file.path(root, "run", "sem_chain_mediation", "blocks_shell", "09block_sem_literature_validate.R"),
    sem_cfa_discriminant            = b("62_sem_chain_mediation_full/10block_sem_cfa_discriminant.R"),
    ai_qa_prepare                   = b("63_ai_medical_qa/01block_ai_qa_prepare.R"),
    ai_qa_cot_eval                  = b("63_ai_medical_qa/02block_ai_qa_cot_eval.R"),
    ai_qa_prompt_compare            = b("63_ai_medical_qa/03block_ai_qa_prompt_compare.R"),
    ai_qa_statistics                = b("63_ai_medical_qa/04block_ai_qa_statistics.R"),
    ai_qa_dataset_summary           = b("63_ai_medical_qa/05block_ai_qa_dataset_summary.R"),
    ai_qa_model_ranking             = b("63_ai_medical_qa/06block_ai_qa_model_ranking.R"),
    ai_qa_prompt_templates          = b("63_ai_medical_qa/07block_ai_qa_prompt_templates.R"),
    ai_qa_table4_validate           = b("63_ai_medical_qa/08block_ai_qa_table4_validate.R"),
    cftraj_circs_compute            = b("64_causal_forest/01block_cftraj_circs_compute.R"),
    cftraj_wide_to_long             = b("64_causal_forest/02block_cftraj_wide_to_long.R"),
    cftraj_lcmm_fit                 = b("26_trajectory/25block_cftraj_lcmm_fit.R"),
    cftraj_multinomial              = b("64_causal_forest/04block_cftraj_multinomial.R"),
    cftraj_causal_forest            = b("64_causal_forest/05block_cftraj_causal_forest.R"),
    cftraj_subgroup_viz             = b("64_causal_forest/06block_cftraj_subgroup_viz.R"),
    cftraj_sensitivity              = b("64_causal_forest/07block_cftraj_sensitivity.R"),
    cftraj_lcmm_episodic            = b("26_trajectory/26block_cftraj_lcmm_episodic.R"),
    cftraj_trajectory_validate      = file.path(root, "run", "causal_forest_trajectory", "blocks_shell", "09block_cftraj_trajectory_validate.R"),
    prepost_data_prep               = b("65_prepost_lmm/01block_prepost_data_prep.R"),
    prepost_descriptive             = b("65_prepost_lmm/02block_prepost_descriptive.R"),
    prepost_lmm_fit                 = b("65_prepost_lmm/03block_prepost_lmm_fit.R"),
    prepost_domain_slopes           = b("65_prepost_lmm/04block_prepost_domain_slopes.R"),
    prepost_subgroup_age            = b("65_prepost_lmm/05block_prepost_subgroup_age.R"),
    prepost_sensitivity             = b("65_prepost_lmm/06block_prepost_sensitivity.R"),
    prepost_visualize               = b("65_prepost_lmm/07block_prepost_visualize.R"),
    prepost_literature_validate     = file.path(root, "run", "incidence_prepost", "blocks_shell", "08block_prepost_literature_validate.R"),
    tte_data_prep                   = b("66_target_trial/01block_tte_data_prep.R"),
    tte_descriptive                 = b("66_target_trial/02block_tte_descriptive.R"),
    tte_weighting                   = b("66_target_trial/03block_tte_weighting.R"),
    tte_pooled_logistic             = b("66_target_trial/04block_tte_pooled_logistic.R"),
    tte_risk_difference             = b("66_target_trial/05block_tte_risk_difference.R"),
    tte_bootstrap_ci                = b("66_target_trial/09block_tte_bootstrap_ci.R"),
    tte_stratified                  = b("66_target_trial/06block_tte_stratified.R"),
    tte_sensitivity                 = b("66_target_trial/07block_tte_sensitivity.R"),
    tte_literature_validate         = file.path(root, "run", "target_trial", "blocks_shell", "08block_tte_literature_validate.R"),
    trf_data_prep                   = b("67_transformer/01block_trf_data_prep.R"),
    trf_feature_reduce              = b("67_transformer/02block_trf_feature_reduce.R"),
    trf_causal_discovery            = b("67_transformer/09block_trf_causal_discovery.R"),
    trf_train_eval                  = b("67_transformer/03block_trf_train_eval.R"),
    trf_calibration                 = b("67_transformer/04block_trf_calibration.R"),
    trf_early_detection             = b("67_transformer/05block_trf_early_detection.R"),
    trf_multicenter_val             = b("67_transformer/10block_trf_multicenter_val.R"),
    trf_external_val                = b("67_transformer/06block_trf_external_val.R"),
    trf_sensitivity                 = b("67_transformer/07block_trf_sensitivity.R"),
    trf_literature_validate         = file.path(root, "run", "transformer_shortseq", "blocks_shell", "08block_trf_literature_validate.R"),
    dcs_data_prep                   = b("68_dual_change_score/01block_dcs_data_prep.R"),
    dcs_descriptive                 = b("68_dual_change_score/02block_dcs_descriptive.R"),
    dcs_bivariate_dcsm              = b("68_dual_change_score/03block_dcs_bivariate_dcsm.R"),
    dcs_depression_to_memory        = b("68_dual_change_score/04block_dcs_depression_to_memory.R"),
    dcs_memory_to_depression        = b("68_dual_change_score/05block_dcs_memory_to_depression.R"),
    dcs_verbal_fluency              = b("68_dual_change_score/06block_dcs_verbal_fluency.R"),
    dcs_sensitivity                 = b("68_dual_change_score/07block_dcs_sensitivity.R"),
    dcs_literature_validate         = file.path(root, "run", "dual_change_score", "blocks_shell", "08block_dcs_literature_validate.R"),
    iptw_balance                  = b("34_IPTW/01block_iptw_balance.R"),
    iptw_association              = b("34_IPTW/02block_iptw_association.R"),
    subgroup_iptw_weighted        = b("18_subgroup/08block_subgroup_iptw_weighted.R"),
    subgroup_treatment_forest     = b("18_subgroup/07block_subgroup_treatment_forest.R"),
    ipw_diabetes_exposure         = file.path(root, "run", "ipw_diabetes_stroke", "blocks_shell", "01block_ipw_diabetes_exposure.R"),
    ipw_alteplase_exposure        = b("69_ipw_diabetes_stroke_full/10block_ipw_alteplase_exposure.R"),
    ipw_diabetes_flowchart        = b("69_ipw_diabetes_stroke_full/02block_ipw_flowchart.R"),
    ipw_weighted_km_pub           = b("34_IPTW/03block_ipw_weighted_km_pub.R"),
    ipw_overlap_weights           = b("34_IPTW/04block_ipw_overlap_weights.R"),
    ipw_subgroup_km_pub           = b("34_IPTW/05block_ipw_subgroup_km_pub.R"),
    ipw_literature_targets        = file.path(root, "run", "ipw_diabetes_stroke", "blocks_shell", "06block_ipw_literature_targets.R"),
    ipw_pub_export                = file.path(root, "run", "ipw_diabetes_stroke", "blocks_shell", "07block_ipw_pub_export.R"),
    ipw_surv_calibration_roc      = b("34_IPTW/08block_ipw_surv_calibration_roc.R"),
    ipw_jin_composite_risk        = b("69_ipw_diabetes_stroke_full/09block_ipw_jin_composite_risk.R"),
    tst_cohort                    = b("71_two_stage_transformer_stroke/01block_tst_cohort.R"),
    tst_timeseries                = b("71_two_stage_transformer_stroke/02block_tst_timeseries.R"),
    tst_landmark                  = b("71_two_stage_transformer_stroke/03block_tst_landmark.R"),
    tst_split                     = b("71_two_stage_transformer_stroke/04block_tst_split.R"),
    tst_repo_a1                   = b("71_two_stage_transformer_stroke/05block_tst_repo_a1.R"),
    tst_train_eval                = b("71_two_stage_transformer_stroke/06block_tst_train_eval.R"),
    tst_calibration_dca           = b("71_two_stage_transformer_stroke/07block_tst_calibration_dca.R"),
    tst_shap                      = b("71_two_stage_transformer_stroke/08block_tst_shap.R"),
    tst_external                  = b("71_two_stage_transformer_stroke/09block_tst_external.R"),
    tst_literature_validate       = b("71_two_stage_transformer_stroke/10block_tst_literature_validate.R"),
    tst_pub_export                = b("71_two_stage_transformer_stroke/11block_tst_pub_export.R"),
    tst_summary_results           = b("71_two_stage_transformer_stroke/12block_tst_summary_results.R"),
    ip_cohort_sle_aki             = b("72_two_stage_cohort/01block_ip_cohort_sle_aki.R"),
    ip_stage2_cohort_28d          = b("72_two_stage_cohort/02block_ip_stage2_cohort_28d.R"),
    threshold_logistic            = b("72_two_stage_cohort/03block_threshold_logistic.R"),
    pamob_feasibility             = file.path(root, "run", "pa_mobility_cognitive", "blocks_shell", "01block_pamob_feasibility.R"),
    pamob_assemble_charls         = file.path(root, "run", "pa_mobility_cognitive", "blocks_shell", "02block_pamob_assemble_charls.R"),
    pamob_cognition_long          = b("74_pa_lmm/03block_pamob_cognition_long.R"),
    pamob_baseline_charls         = b("74_pa_lmm/04block_pamob_baseline_charls.R"),
    pamob_lmm_global              = b("74_pa_lmm/05block_pamob_lmm_global.R"),
    pamob_lmm_episodic            = b("74_pa_lmm/06block_pamob_lmm_episodic.R"),
    pamob_contrast_preset         = b("74_pa_lmm/07block_pamob_contrast_preset.R"),
    pamob_traj_plot               = b("74_pa_lmm/08block_pamob_traj_plot.R"),
    pamob_sensitivity_charls      = b("74_pa_lmm/09block_pamob_sensitivity_charls.R"),
    pamob_flowchart               = file.path(root, "run", "pa_mobility_cognitive", "blocks_shell", "10block_pamob_flowchart.R"),
    pamob_concept_fig1            = file.path(root, "run", "pa_mobility_cognitive", "blocks_shell", "11block_pamob_concept_fig1.R"),
    pamob_assemble_nhanes         = file.path(root, "run", "pa_mobility_cognitive", "blocks_shell", "12block_pamob_assemble_nhanes.R"),
    pamob_baseline_nhanes         = b("74_pa_lmm/13block_pamob_baseline_nhanes.R"),
    pamob_svy_dsst                = b("74_pa_lmm/14block_pamob_svy_dsst.R"),
    pamob_svy_nfl                 = b("74_pa_lmm/15block_pamob_svy_nfl.R"),
    pamob_panel_fig4              = b("74_pa_lmm/16block_pamob_panel_fig4.R"),
    pamob_sensitivity_nhanes      = b("74_pa_lmm/17block_pamob_sensitivity_nhanes.R"),
    pamob_pub_export              = file.path(root, "run", "pa_mobility_cognitive", "blocks_shell", "18block_pamob_pub_export.R"),
    sleep_dyslipid_cohort         = b("79_sleep_dyslipid/01block_sleep_dyslipid_cohort.R"),
    sleep_duration_range          = b("79_sleep_dyslipid/02block_sleep_duration_range.R"),
    survival_fixed_horizon        = b("79_sleep_dyslipid/03block_survival_fixed_horizon.R"),
    horizon_roc_youden            = b("79_sleep_dyslipid/04block_horizon_roc_youden.R"),
    bayesian_mediation_horizon    = b("79_sleep_dyslipid/05block_bayesian_mediation_horizon.R"),
    clhls_symptom_ingest          = file.path(root, "run", "clhls_symptom_network", "blocks_shell", "01block_clhls_symptom_ingest.R"),
    clhls_network                 = b("50_complex_network/02block_clhls_network.R"),
    clhls_centrality              = b("50_complex_network/03block_clhls_centrality.R"),
    clhls_weighted                = b("50_complex_network/04block_clhls_weighted.R"),
    clhls_bridge                  = b("50_complex_network/05block_clhls_bridge.R"),
    clhls_sex                     = b("50_complex_network/06block_clhls_sex.R"),
    clhls_sex_nct                 = b("50_complex_network/07block_clhls_sex_nct.R"),
    clhls_stability               = b("50_complex_network/08block_clhls_stability.R"),
    clhls_network_pub             = b("50_complex_network/09block_clhls_network_pub.R"),
    ## --- merged from peer repo (OLD→NEW); additive only ---
    baseline_node_means     = b("04_baseline/08block_baseline_node_means.R"),
    baseline_quartile_table1     = b("04_baseline/09block_baseline_quartile_table1.R"),
    baseline_trajectory_table1   = b("04_baseline/10block_baseline_trajectory_table1.R"),
    baseline_two_arm_means                 = b("04_baseline/07block_baseline_two_arm_means.R"),
    baseline_two_group_means             = b("04_baseline/06block_baseline_two_group_means.R"),
    boxplot_train_validation      = b("05_boxplot/02block_boxplot_train_validation.R"),
    composite_risk_cox_lp       = b("33_composite_risk/02block_composite_risk_cox_lp.R"),
    correlation_biomarker_grid      = b("09_correlation/02block_correlation_biomarker_grid.R"),
    cox_allcause_sensitivity       = b("10_cox/14block_cox_allcause_sensitivity.R"),
    cox_frailty_baseline            = b("10_cox/11block_cox_frailty_baseline.R"),
    cox_mixed_effects             = b("10_cox/15block_cox_mixed_effects.R"),
    cox_multi_predictor_loop                = b("10_cox/16block_cox_multi_predictor_loop.R"),
    cox_simple_continuous           = b("10_cox/09block_cox_simple_continuous.R"),
    cox_tertile_baseline_wrapper  = b("10_cox/13block_cox_baseline_tertile_wrapper.R"),
    cox_tertile_continuous        = b("10_cox/12block_cox_tertile_continuous.R"),
    forest_or_subgroup              = b("28_plot/03block_forest_or_subgroup.R"),
    hypoxemia_case_hemodynamics   = b("69_periop_waveform/02block_hypoxemia_case_hemodynamics.R"),
    hypoxemia_duration_hist       = b("69_periop_waveform/01block_hypoxemia_duration_hist.R"),
    km_by_treatment         = b("27_KM/05block_km_by_treatment.R"),
    km_chemo_treatment_strata         = b("27_KM/06block_km_chemo_treatment_strata.R"),
    km_frailty_strata               = b("27_KM/04block_km_frailty_strata.R"),
    logistic_ordinal_polr           = b("11_logistic/20block_logistic_ordinal_polr.R"),
    logistic_univariable_or      = b("11_logistic/21block_logistic_univariable_or.R"),
    mediation_bootstrap_ci          = b("20_mediation/17block_mediation_bootstrap_ci.R"),
    mediation_chain_bootstrap             = b("20_mediation/18block_mediation_chain_bootstrap.R"),
    mediation_chain_cox             = b("20_mediation/16block_mediation_chain_cox.R"),
    mediation_cox_chain         = b("20_mediation/19block_mediation_cox_chain.R"),
    ml_cm_feature_spaces       = b("22_ml_models/01block_ml_nafld_feature_spaces.R"),
    ml_cm_nested_cv            = b("22_ml_models/02block_ml_nafld_nested_cv.R"),
    ml_cm_score_compare        = b("22_ml_models/03block_ml_nafld_score_compare.R"),
    ml_variable_heatmap           = b("22_ml_models/28block_ml_variable_heatmap.R"),
    multimorbidity_ingest_panel = file.path(root, "run", "multimorbidity", "blocks_shell", "00block_multimorbidity_ingest_panel.R"),
    multimorbidity_table1_fig1 = b("44_multimorbidity/11block_multimorbidity_table1_fig1.R"),
    multivariate_incidence_multiclass = b("07_multivariate/03block_multivariate_incidence_multiclass.R"),
    pe_encode_group3_outcomes     = file.path(root, "run", "61_preeclampsia", "blocks_shell", "00block_pe_encode_group3_outcomes.R"),
    pe_plan_supplement            = file.path(root, "run", "61_preeclampsia", "blocks_shell", "01block_pe_plan_supplement.R"),
    rcs_after_analysis_filter       = b("15_rcs/06block_rcs_after_analysis_filter.R"),
    rcs_ns_continuous               = b("15_rcs/05block_rcs_ns_continuous.R"),
    rcs_ns_exposure                   = b("15_rcs/07block_rcs_ns_exposure.R"),
    sensitivity_multi_scenario_cox        = b("36_sensitivity/02block_sensitivity_multi_scenario_cox.R"),
    shap_dl_mlp            = b("17_shap/02block_shap_dl_mlp.R"),
    shap_primary_kernel    = b("17_shap/03block_shap_primary_kernel.R"),
    stepp_treatment_strata         = b("32_stepp/02block_stepp_treatment_strata.R"),
    subgroup_cox_basic              = b("18_subgroup/10block_subgroup_cox_basic.R"),
    subgroup_cox_binary_strata                  = b("18_subgroup/13block_subgroup_cox_binary_strata.R"),
    subgroup_cox_extended           = b("18_subgroup/11block_subgroup_cox_extended.R"),
    subgroup_cox_strata            = b("18_subgroup/12block_subgroup_cox_strata.R"),
    subgroup_incidence_diff_by_db                  = b("18_subgroup/15block_subgroup_incidence_diff_by_db.R"),
    subgroup_lm_age_interaction            = b("18_subgroup/14block_subgroup_lm_age_interaction.R"),
    subgroup_continuous_or_forest = b("18_subgroup/17block_subgroup_continuous_or_forest.R"),
    ml_small_sample_python_cv     = b("22_ml_models/29block_ml_small_sample_python_cv.R"),
    ml_small_sample_supp          = b("24_ml_supplementary/02block_ml_small_sample_supp.R"),
    feature_selection_boruta_treebag_consensus = b("19_feature_selection/12block_feature_selection_boruta_treebag_consensus.R"),
    mediation_linear_bootstrap    = b("20_mediation/21block_mediation_linear_bootstrap.R"),
    multivariate_linear_continuous = b("07_multivariate/06block_multivariate_linear_continuous.R"),
    sem_cfa_cronbach              = b("62_sem/09block_sem_cfa_cronbach.R"),
    sensitivity_association_scenarios = b("36_sensitivity/06block_sensitivity_association_scenarios.R"),
    trajectory_plot_gbmt_priori     = b("26_trajectory/30block_trajectory_plot_gbmt_priori.R"),
    trajectory_plot_gbmt_priori_mean_ci = b("26_trajectory/31block_trajectory_plot_gbmt_priori_mean_ci.R"),
    univariate_incidence_multiclass = b("06_univariate/03block_univariate_incidence_multiclass.R"),
    render_tables                 = b("Tables_Blocks/block_render_tables.R")
  )
}

pipeline_checkpoint_id <- function(step_index, block_name) {
  sprintf("step%02d_%s", as.integer(step_index), block_name)
}

pipeline_checkpoint_dir <- function(root, pipeline) {
  ck_cfg <- pipeline$checkpoint %||% list()
  ck <- ck_cfg$dir %||% "checkpoints"
  if (!is_absolute_path(ck)) file.path(root, ck) else ck
}

pipeline_resolve_token_to_index <- function(token, blocks) {
  token <- trimws(as.character(token)[1L])
  if (!nzchar(token)) return(NA_integer_)
  blocks <- as.character(blocks)

  if (grepl("^step\\d{2}_", token, ignore.case = TRUE)) {
    for (i in seq_along(blocks)) {
      if (identical(pipeline_checkpoint_id(i, blocks[[i]]), token)) return(i)
    }
    stop("未在 pipeline$blocks 中找到检查点 ID: ", token, call. = FALSE)
  }

  if (grepl("^\\d+$", token)) {
    i <- as.integer(token)
    if (i >= 1L && i <= length(blocks)) return(i)
    stop("步骤序号超出范围: ", token, "（共 ", length(blocks), " 步）", call. = FALSE)
  }

  hit <- which(blocks == token)
  if (length(hit) == 1L) return(hit[[1L]])
  if (length(hit) > 1L) {
    stop("block 名 '", token, "' 在 pipeline 中出现多次，请用 stepNN_name 指定。", call. = FALSE)
  }

  stop(
    "无法解析步骤 '", token, "'。可用: block 名、步骤号(1-", length(blocks),
    ")、或 stepNN_blockname。", call. = FALSE
  )
}

pipeline_list_checkpoints <- function(root, pipeline) {
  ck_dir <- pipeline_checkpoint_dir(root, pipeline)
  if (!dir.exists(ck_dir)) {
    cli::cli_alert_info("检查点目录不存在: {.file {ck_dir}}")
    return(invisible(character(0)))
  }
  files <- sort(list.files(ck_dir, pattern = "\\.rds$", full.names = FALSE))
  if (!length(files)) {
    cli::cli_alert_info("检查点目录为空: {.file {ck_dir}}")
    return(invisible(character(0)))
  }
  cli::cli_h2("可用检查点 ({ck_dir})")
  for (f in files) {
    meta <- tryCatch(readRDS(file.path(ck_dir, f)), error = function(e) NULL)
    step_lab <- if (is.list(meta) && !is.null(meta$step)) meta$step else "?"
    ts <- if (is.list(meta) && !is.null(meta$saved_at)) meta$saved_at else ""
    cli::cli_li("{sub('\\\\.rds$', '', f)}{if (nzchar(ts)) paste0('  (', ts, ')') else ''}")
  }
  invisible(files)
}

pipeline_source_block <- function(root, block_name, sourced = character(0)) {
  src_map <- pipeline_block_sources(root)
  if (!block_name %in% names(src_map)) {
    stop("pipeline_source_block: unknown block '", block_name,
         "'. Add mapping in R/pipeline_runner.R.", call. = FALSE)
  }
  path <- src_map[[block_name]]
  if (!file.exists(path)) {
    stop("pipeline_source_block: file not found for '", block_name, "': ", path,
         call. = FALSE)
  }
  if (block_name %in% sourced) return(sourced)
  source(path, local = FALSE)
  c(sourced, block_name)
}

pipeline_save_checkpoint <- function(ctx, config, pipeline, step_index, block_name, checkpoint_dir) {
  if (!dir.exists(checkpoint_dir)) dir.create(checkpoint_dir, recursive = TRUE)
  ck_id <- pipeline_checkpoint_id(step_index, block_name)
  path <- file.path(checkpoint_dir, paste0(ck_id, ".rds"))
  payload <- list(
    ctx       = ctx,
    config    = config,
    pipeline  = pipeline,
    step      = ck_id,
    block     = block_name,
    step_index = as.integer(step_index),
    saved_at  = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    pub_counters = .pub_counters_snapshot()
  )
  saveRDS(payload, path)
  alias <- file.path(checkpoint_dir, paste0(block_name, ".rds"))
  tryCatch(file.copy(path, alias, overwrite = TRUE), error = function(e) NULL)
  cli::cli_alert_info("Checkpoint saved: {.file {basename(path)}}")
  invisible(path)
}

pipeline_load_checkpoint <- function(root, pipeline, from_token, blocks) {
  ck_dir <- pipeline_checkpoint_dir(root, pipeline)
  idx <- pipeline_resolve_token_to_index(from_token, blocks)
  ck_id <- pipeline_checkpoint_id(idx, blocks[[idx]])
  path <- file.path(ck_dir, paste0(ck_id, ".rds"))
  if (!file.exists(path)) {
    alias <- file.path(ck_dir, paste0(blocks[[idx]], ".rds"))
    if (file.exists(alias)) path <- alias else {
      stop(
        "检查点不存在: ", ck_id, ".rds\n",
        "请先开启 pipeline$checkpoint$enable 并完整跑到该步，或使用 --list-checkpoints 查看。",
        call. = FALSE
      )
    }
  }
  obj <- readRDS(path)
  if (is.null(obj$ctx)) stop("检查点文件无效（缺少 ctx）: ", path, call. = FALSE)
  if (!is.null(obj$pub_counters)) {
    .pub_counters_restore(obj$pub_counters)
  } else if (!is.null(obj$ctx$log$pub_counters)) {
    .pub_counters_restore(obj$ctx$log$pub_counters)
  }
  cli::cli_alert_success("已恢复检查点: {.field {obj$step %||% ck_id}}")
  list(ctx = obj$ctx, resume_after_index = idx)
}

pipeline_plan_run <- function(blocks, run_opts = list()) {
  blocks <- as.character(blocks)
  n <- length(blocks)
  if (!n) stop("pipeline$blocks 为空。", call. = FALSE)

  only <- run_opts$only %||% NULL
  if (!is.null(only) && length(only)) {
    only <- trimws(as.character(unlist(only)))
    only <- only[nzchar(only)]
    blocks <- blocks[blocks %in% only]
    if (!length(blocks)) stop("--only 与 pipeline$blocks 无交集。", call. = FALSE)
    idx_map <- match(blocks, as.character(run_opts$blocks_full %||% blocks))
  } else {
    idx_map <- seq_along(blocks)
  }

  start_i <- 1L
  end_i <- length(blocks)
  resume_from_full <- FALSE
  loaded <- NULL

  from_t <- run_opts$from %||% NULL
  to_t   <- run_opts$to %||% NULL

  if (!is.null(from_t) && nzchar(trimws(as.character(from_t)[1L]))) {
    resume_from_full <- TRUE
  }

  if (!is.null(to_t) && nzchar(trimws(as.character(to_t)[1L]))) {
    to_idx <- pipeline_resolve_token_to_index(to_t, run_opts$blocks_full %||% blocks)
    end_i <- which(idx_map == to_idx)
    if (!length(end_i)) {
      stop("--to '", to_t, "' 不在本次要执行的 block 列表中。", call. = FALSE)
    }
    end_i <- end_i[[1L]]
  }

  list(
    blocks = blocks,
    idx_map = idx_map,
    start_i = start_i,
    end_i = end_i,
    resume_from_full = resume_from_full,
    from_token = from_t,
    to_token = to_t
  )
}

pipeline_parse_cli <- function(args) {
  opts <- list(
    root = NULL,
    from = Sys.getenv("PIPELINE_RESUME_FROM", unset = ""),
    to = Sys.getenv("PIPELINE_STOP_AFTER", unset = ""),
    only = Sys.getenv("PIPELINE_ONLY", unset = ""),
    list_ck = FALSE
  )
  if (!nzchar(opts$from)) opts$from <- NULL
  if (!nzchar(opts$to)) opts$to <- NULL
  if (!nzchar(opts$only)) opts$only <- NULL

  i <- 1L
  while (i <= length(args)) {
    a <- args[[i]]
    if (a == "--from" && i < length(args)) {
      opts$from <- args[[i + 1L]]
      i <- i + 2L
    } else if (a == "--to" && i < length(args)) {
      opts$to <- args[[i + 1L]]
      i <- i + 2L
    } else if ((a == "--only" || a == "--blocks") && i < length(args)) {
      opts$only <- strsplit(args[[i + 1L]], ",", fixed = TRUE)[[1L]]
      opts$only <- trimws(opts$only)
      i <- i + 2L
    } else if (a %in% c("--list-checkpoints", "--list")) {
      opts$list_ck <- TRUE
      i <- i + 1L
    } else if (startsWith(a, "--")) {
      stop("未知参数: ", a, call. = FALSE)
    } else if (is.null(opts$root)) {
      opts$root <- a
      i <- i + 1L
    } else {
      stop("多余参数: ", a, call. = FALSE)
    }
  }
  opts
}

#' Figures 目录是否属于 dual-batch 分库槽位（run_pipeline 收口 export 应跳过）
pipeline_figures_is_dual_slot <- function(figs, config) {
  dual <- config$dual_db %||% list()
  cur <- dual$current_db
  if (!is.null(cur) && nzchar(as.character(cur)[1L])) return(TRUE)
  if (!isTRUE(dual$enable)) return(FALSE)

  figs_norm <- normalizePath(figs, winslash = "/", mustWork = FALSE)
  db_names <- character(0)
  for (key in c("primary", "secondary", "tertiary")) {
    nm <- (dual[[key]] %||% list())$name
    if (!is.null(nm) && nzchar(as.character(nm)[1L])) {
      db_names <- c(db_names, as.character(nm)[1L])
    }
  }
  dbs <- dual$databases
  if (!is.null(dbs) && length(dbs)) db_names <- c(db_names, as.character(dbs))
  if (exists("dual_db_sanitize_path_name", mode = "function")) {
    db_names <- unique(vapply(db_names, dual_db_sanitize_path_name, character(1L)))
  } else {
    db_names <- unique(trimws(as.character(db_names)))
  }
  db_names <- db_names[nzchar(db_names)]
  parent_dir <- basename(dirname(figs_norm))
  if (length(db_names) && parent_dir %in% db_names) return(TRUE)

  # by_index/<ix>/<slot>/Figures — 分库槽位，非指标根 aggregate Figures
  grepl("/by_index/[^/]+/[^/]+/Figures/?$", figs_norm)
}

run_pipeline <- function(root, config, pipeline, run_opts = list()) {
  ## 发病/预后：箱线图默认仅暴露（与 dual-batch cute_ran 口径一致）
  tryCatch({
    fin_src <- file.path(root, "R/incidence_single_pub_finalize.R")
    if (file.exists(fin_src)) source(fin_src, local = FALSE)
    if (exists("incidence_force_boxplot_exposure_only", mode = "function")) {
      config <- incidence_force_boxplot_exposure_only(config)
    }
  }, error = function(e) {
    if (requireNamespace("cli", quietly = TRUE)) {
      cli::cli_alert_warning("boxplot 暴露铁律跳过: {e$message}")
    }
  })
  study_root <- normalizePath(root, winslash = "/", mustWork = TRUE)
  engine_root <- pipeline_engine_root(study_root)
  root <- study_root
  if (exists("pipeline_normalize_project_outcome_labels", mode = "function")) {
    config <- pipeline_normalize_project_outcome_labels(config)
  }
  dual_harm_path <- file.path(engine_root, "R", "dual_db_harmonize.R")
  if (file.exists(dual_harm_path)) source(dual_harm_path, local = FALSE)
  for (gate_file in c(
    "cox_gate.R", "logistic_gate.R", "model3_required.R", "cox_ph_test.R",
    "quantile_scheme_cascade.R"
  )) {
    gate_path <- file.path(engine_root, "R", gate_file)
    if (file.exists(gate_path)) source(gate_path, local = FALSE)
  }
  attr_log <- file.path(engine_root, "R", "attrition_log.R")
  if (file.exists(attr_log)) source(attr_log, local = FALSE)
  logistic_common <- file.path(engine_root, "Blocks/11_logistic/00logistic_nhanes_weighted_common.R")
  if (file.exists(logistic_common)) source(logistic_common, local = FALSE)
  logistic_iptw_common <- file.path(engine_root, "Blocks/11_logistic/00logistic_iptw_weighted_common.R")
  if (file.exists(logistic_iptw_common)) source(logistic_iptw_common, local = FALSE)
  utils_path <- file.path(engine_root, "R/utils.R")
  if (file.exists(utils_path)) source(utils_path, local = FALSE)
  mi_rubin_path <- file.path(engine_root, "R/mi_rubin_pool.R")
  if (file.exists(mi_rubin_path)) source(mi_rubin_path, local = FALSE)
  if (exists("mi_rubin_normalize_config", mode = "function")) {
    config <- mi_rubin_normalize_config(config)
  }
  if (exists("pipeline_apply_pub_digits", mode = "function")) {
    pipeline_apply_pub_digits(config)
  }
  blocks_full <- as.character(pipeline$blocks)
  if (!length(blocks_full)) {
    stop("run_pipeline: pipeline$blocks is empty.", call. = FALSE)
  }

  if (isTRUE(run_opts$list_ck)) {
    return(pipeline_list_checkpoints(root, pipeline))
  }

  ck_cfg <- pipeline$checkpoint %||% list()
  checkpoint_enable <- isTRUE(ck_cfg$enable)
  checkpoint_dir <- pipeline_checkpoint_dir(root, pipeline)

  from_t <- run_opts$from %||% pipeline$start_from %||% NULL
  to_t   <- run_opts$to   %||% pipeline$stop_after %||% NULL
  only_t <- run_opts$only %||% pipeline$blocks_to_run %||% NULL

  run_opts$blocks_full <- blocks_full
  if (!is.null(only_t) && length(only_t)) {
    run_opts$only <- only_t
  }
  run_opts$from <- from_t
  run_opts$to <- to_t

  plan <- pipeline_plan_run(blocks_full, run_opts)
  blocks <- plan$blocks
  idx_map <- plan$idx_map

  render_tables_after  <- as.character(pipeline$render_tables_after  %||% character(0))
  render_figures_after <- as.character(pipeline$render_figures_after %||% character(0))

  cli::cli_h1("Pipeline: {pipeline$name %||% 'unnamed'}")
  if (checkpoint_enable) {
    cli::cli_alert_info("检查点: {.file {checkpoint_dir}}（关闭: pipeline$checkpoint$enable = FALSE）")
  }
  if (!is.null(from_t) && nzchar(as.character(from_t)[1L])) {
    cli::cli_alert_info("续跑: 从 {.field {from_t}} 之后继续")
  }
  if (!is.null(to_t) && nzchar(as.character(to_t)[1L])) {
    cli::cli_alert_info("范围: 执行到 {.field {to_t}}（含）")
  }
  if (!is.null(only_t) && length(only_t)) {
    cli::cli_alert_info("仅执行: {paste(blocks, collapse = ', ')}")
  } else {
    cli::cli_alert_info("Blocks ({length(blocks_full)}): {paste(blocks_full, collapse = ' → ')}")
  }
  cli::cli_alert_info("Output: {.file {config$project$output_dir %||% 'Output'}}")

  ctx <- NULL
  start_i <- 1L

  if (!is.null(run_opts$initial_ctx)) {
    ctx <- run_opts$initial_ctx
    ctx$config <- config
    ctx$root_output_dir <- config$project$output_dir %||% ctx$root_output_dir
    start_i <- 1L
    cli::cli_alert_info("已注入 initial_ctx（跳过 --from 检查点解析）")
  } else if (!is.null(from_t) && nzchar(as.character(from_t)[1L])) {
    if (!checkpoint_enable) {
      stop("使用 --from 续跑须开启 pipeline$checkpoint$enable = TRUE。", call. = FALSE)
    }
    loaded <- pipeline_load_checkpoint(root, pipeline, from_t, blocks_full)
    ctx <- loaded$ctx
    ctx$config <- config
    if (exists("environment_batch_sync_config_from_ctx", mode = "function")) {
      config <- environment_batch_sync_config_from_ctx(config, ctx)
      ctx$config <- config
    }
    # 同步输出根目录：确保各 block 写到 config$project$output_dir 而非 checkpoint 里的旧路径
    ctx$root_output_dir <- config$project$output_dir %||% ctx$root_output_dir
    resume_idx <- loaded$resume_after_index
    if (!is.null(only_t) && length(only_t)) {
      start_i <- which(idx_map > resume_idx)[1L]
    } else {
      start_i <- which(idx_map == resume_idx) + 1L
    }
    if (length(start_i) == 0L || is.na(start_i[[1L]]) || start_i[[1L]] > length(blocks)) {
      cli::cli_alert_warning("续跑起点已是本次计划的最后一步，无需执行。")
      return(invisible(ctx))
    }
    if (start_i < 1L) start_i <- 1L
  }

  if (is.null(ctx)) {
    ctx <- init_ctx(config)
  }

  end_i <- plan$end_i
  if (is.null(end_i) || end_i > length(blocks)) end_i <- length(blocks)

  ctx$pipeline_blocks <- blocks_full

  sourced <- character(0)

  for (i in seq_along(blocks)) {
    if (i < start_i) next
    if (i > end_i) break

    block_name <- blocks[[i]]
    full_idx <- idx_map[[i]]

    # 闸门跳过须在 source 之前：废弃块（如 segmented_cox_quartile）可能已无实体路径
    if (exists(".lnw00_should_skip_cascade_block", mode = "function") &&
        .lnw00_should_skip_cascade_block(block_name, ctx)) {
      cli::cli_alert_info(
        "logistic cascade 跳过 {.field {block_name}}（已选定 {ctx$results$nhanes_logistic_selected_scheme}）"
      )
      next
    }

    if (exists("pipeline_cox_gate_should_skip", mode = "function") &&
        pipeline_cox_gate_should_skip(block_name, ctx, pipeline)) {
      cli::cli_alert_info(
        "cox_gate 跳过 {.field {block_name}}（分支: {ctx$results$cox_branch %||% '?'}）"
      )
      next
    }

    if (exists("pipeline_logistic_gate_should_skip", mode = "function") &&
        pipeline_logistic_gate_should_skip(block_name, ctx, pipeline)) {
      cli::cli_alert_info(
        "logistic_gate 跳过 {.field {block_name}}（分支: {ctx$results$logistic_branch %||% '?'}）"
      )
      next
    }

    sourced <- pipeline_source_block(root, block_name, sourced)
    if ((block_name %in% c(
      "multicollinearity_nhanes_final",
      "logistic_quartile_nhanes_weighted", "logistic_quartile_nhanes_weighted_rcs",
      "logistic_tertile_nhanes_weighted", "logistic_tertile_nhanes_weighted_rcs",
      "logistic_binary_nhanes_weighted", "logistic_binary_nhanes_weighted_rcs",
      "rcs_nhanes", "mediation_nhanes_weighted"
    ) || grepl("^logistic_", block_name)) &&
        !"logistic_nhanes_weighted_common" %in% sourced) {
      sourced <- pipeline_source_block(root, "logistic_nhanes_weighted_common", sourced)
    }
    if ((block_name %in% c(
      "subgroup_iptw_weighted", "rcs_iptw_weighted",
      "logistic_binary_iptw_weighted", "logistic_tertile_iptw_weighted",
      "logistic_quartile_iptw_weighted"
    ) || grepl("_iptw_weighted$", block_name)) &&
        !"logistic_iptw_weighted_common" %in% sourced) {
      sourced <- pipeline_source_block(root, "logistic_iptw_weighted_common", sourced)
    }
    if ((block_name %in% c(
      "ml_dt", "ml_rf", "ml_xgboost", "ml_lightgbm", "ml_rsvm",
      "ml_naive_bayes", "ml_gbdt", "ml_topsis_fusion", "ml_models_bundle",
      "ml_tcf_sklearn_rscv", "ml_tcf_sklearn_external"
    ) || grepl("^ml_(dt|rf|xgboost|lightgbm|rsvm|naive_bayes|gbdt|topsis|tcf_sklearn)", block_name)) &&
        !"ml_eval_common" %in% sourced) {
      sourced <- pipeline_source_block(root, "ml_eval_common", sourced)
    }

    n_before <- if (exists("attrition_n_current", mode = "function")) attrition_n_current(ctx) else NA_integer_

    ctx <- tryCatch(
      run_block(ctx, block_name),
      error = function(e) {
        msg <- conditionMessage(e)
        if (grepl("^COX_SEARCH_DEGRADE:", msg)) {
          cli::cli_alert_warning(
            "协变量搜索降级: {sub('^COX_SEARCH_DEGRADE: ', '', msg)}；继续下一 block（cox_branch={ctx$results$cox_branch %||% '?'}）"
          )
          return(ctx)
        }
        if (grepl("^COX_(BOTH_MODELS_SIG|M2_NOSIG)_DEGRADE:", msg)) {
          cli::cli_alert_warning(
            "Cox 双模型显著性降级: {sub('^COX_(BOTH_MODELS_SIG|M2_NOSIG)_DEGRADE: ', '', msg)}；继续下一 block（cox_branch={ctx$results$cox_branch %||% '?'}）"
          )
          return(ctx)
        }
        stop(e)
      }
    )

    if (exists("attrition_auto_append_nrow", mode = "function") &&
        !identical(block_name, "attrition_flowchart")) {
      n_after <- attrition_n_current(ctx)
      ctx <- attrition_auto_append_nrow(ctx, block_name, n_before, n_after)
    }

    if (block_name %in% render_tables_after &&
        exists("render_queued_tables", mode = "function")) {
      ctx <- render_queued_tables(ctx)
    }
    if (block_name %in% render_figures_after &&
        exists("render_queued_figures", mode = "function")) {
      ctx <- render_queued_figures(ctx)
    }

    if (checkpoint_enable) {
      pipeline_save_checkpoint(ctx, config, pipeline, full_idx, block_name, checkpoint_dir)
    }
  }

  cli::cli_alert_success("Pipeline finished: {pipeline$name %||% 'unnamed'}")
  if (exists("sync_all_block_pub_outputs_to_root", mode = "function")) {
    ctx <- sync_all_block_pub_outputs_to_root(ctx)
    # 删表后发表编号自动顺延（文件名 + xlsx/tex 内标题）；可用 config$pub$renumber = FALSE 关闭
    pub_cfg <- (config$pub %||% list())
    if (isTRUE(pub_cfg$renumber %||% TRUE) &&
        exists("pub_renumber_pub_dir", mode = "function")) {
      out_root <- ctx$root_output_dir %||% config$project$output_dir
      if (!is.null(out_root) && dir.exists(out_root)) {
        for (sub in c("Tables", "Figures")) {
          tryCatch(
            pub_renumber_pub_dir(file.path(out_root, sub)),
            error = function(e) cli::cli_alert_warning("编号重排失败[{sub}]: {e$message}")
          )
        }
      }
    }
    if (exists("incidence_batch_mirror_index_aggregate_from_ctx", mode = "function")) {
      tryCatch(
        incidence_batch_mirror_index_aggregate_from_ctx(ctx, root, config),
        error = function(e) cli::cli_alert_warning("指标根汇总刷新跳过: {e$message}")
      )
    } else {
      ib_src <- file.path(root, "R", "incidence_dual_batch_runner.R")
      if (file.exists(ib_src)) {
        tryCatch({
          source(ib_src, local = FALSE)
          incidence_batch_mirror_index_aggregate_from_ctx(ctx, root, config)
        }, error = function(e) {
          cli::cli_alert_warning("指标根汇总刷新跳过: {e$message}")
        })
      }
    }
  }
  if (exists("export_pub_figures", mode = "function") ||
      file.exists(file.path(root, "R/pub_figure_export.R"))) {
    if (!exists("export_pub_figures", mode = "function")) {
      source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
    }
    out_root <- ctx$root_output_dir %||% config$project$output_dir
    figs <- file.path(out_root, "Figures")
    is_dual_slot <- pipeline_figures_is_dual_slot(figs, config)
    # 分库槽位：不在此导出四目录（由 finalize 对指标根 Figures 统一导出）
    # 指标根 / 单库：若四目录缺失或不完整则强制补齐（勿因空 pdf/ 目录而跳过）
    if (!isTRUE(is_dual_slot) && dir.exists(figs)) {
      need <- TRUE
      if (exists("pub_figure_formats_status", mode = "function")) {
        st <- tryCatch(pub_figure_formats_status(figs), error = function(e) NULL)
        need <- is.null(st) || !isTRUE(st$ok)
      } else {
        need <- !dir.exists(file.path(figs, "pdf")) ||
          !length(list.files(file.path(figs, "pdf"), pattern = "^Figure.*\\.pdf$", ignore.case = TRUE))
      }
      if (isTRUE(need)) {
        tryCatch({
          if (exists("pub_figure_ensure_formats", mode = "function")) {
            pub_figure_ensure_formats(figs, meta = list(
              exposure = config$project$exposure_var %||% config$project$index_var %||% "",
              outcome = config$data$outcome_column %||% "",
              databases = config$project$database %||% character(0),
              combined = FALSE
            ), config = config, purge = TRUE)
          } else {
            export_pub_figures(figs, meta = list(
              exposure = config$project$exposure_var %||% config$project$index_var %||% "",
              outcome = config$data$outcome_column %||% "",
              databases = config$project$database %||% character(0),
              combined = FALSE
            ), config = config)
          }
        }, error = function(e) cli::cli_alert_warning("发表图四目录导出跳过: {e$message}"))
      }
    }
  }
  # 单库平链（all-vars ML 等）：成功收尾写 code 包（与 dual-batch 指标铁律对齐）
  out_root <- ctx$root_output_dir %||% config$project$output_dir %||% study_root
  if (exists("index_code_bundle_finalize_single_pipeline", mode = "function") ||
      file.exists(file.path(engine_root, "R/index_code_bundle.R"))) {
    if (!exists("index_code_bundle_finalize_single_pipeline", mode = "function")) {
      tryCatch(
        source(file.path(engine_root, "R/index_code_bundle.R"), local = FALSE),
        error = function(e) NULL
      )
    }
    if (exists("index_code_bundle_finalize_single_pipeline", mode = "function")) {
      tryCatch(
        index_code_bundle_finalize_single_pipeline(
          study_root = out_root,
          config = config,
          pipeline = pipeline,
          engine_root = engine_root
        ),
        error = function(e) cli::cli_alert_warning("单库 code 包跳过: {e$message}")
      )
    }
  }
  ## 自带交付收口的套路（如轨迹发病 tj_pub_export：已写 Tables/Figures/Methods + prune 白名单）
  ## 必须跳过下面通用「单库发病 / ml_finalize」收口，否则其按 main_mediation scheme 误删图（pdf=0）。
  pipeline_self_pub <- any(grepl("tj_pub_export", as.character(pipeline$blocks %||% character(0)))) ||
    isTRUE((config$pub %||% list())$self_pub_finalize) ||
    isTRUE((config$joint_trajectory %||% list())$pub$self_finalize)
  ## 发表表去重 + 单库发病图序整理 + summary_results 白名单收口（每次跑完自动）
  tryCatch({
    dedup_src <- file.path(engine_root, "R/pub_dedup_identical_tables.R")
    if (file.exists(dedup_src)) source(dedup_src, local = FALSE)
    tab_root <- file.path(out_root, "Tables")
    if (dir.exists(tab_root) && exists("pub_dedup_identical_tables", mode = "function")) {
      pub_dedup_identical_tables(tab_root, dry_run = FALSE)
    }
  }, error = function(e) cli::cli_alert_warning("发表表去重跳过: {e$message}"))
  ## 单库发病：HHR 口径图序（S1 暴露箱线 / S2 ROC / S3 中介）+ summary_results
  tryCatch({
    fin_src <- file.path(engine_root, "R/incidence_single_pub_finalize.R")
    if (file.exists(fin_src)) source(fin_src, local = FALSE)
    if (exists("incidence_single_finalize_after_pipeline", mode = "function") &&
        !pipeline_self_pub) {
      incidence_single_finalize_after_pipeline(out_root, config = config)
    } else if (pipeline_self_pub) {
      cli::cli_alert_info("已跳过通用单库发病收口（本 pipeline 自带交付收口，如 tj_pub_export）")
    }
  }, error = function(e) cli::cli_alert_warning("单库发病发表收口跳过: {e$message}"))
  tryCatch({
    ml_sum_src <- file.path(engine_root, "R/ml_index_summary_results.R")
    if (file.exists(ml_sum_src)) source(ml_sum_src, local = FALSE)
    want_sum <- isTRUE((config$pub %||% list())$write_summary_results %||% FALSE) ||
      isTRUE((config$ml_batch %||% list())$write_index_summary_results %||% FALSE) ||
      isTRUE((config$pub %||% list())$write_index_summary_results %||% FALSE) ||
      ## 单库发病：默认写 summary_results（可用 write_index_summary_results=FALSE 关）
      (
        exists("incidence_single_summary_results_wanted", mode = "function") &&
          isTRUE(incidence_single_summary_results_wanted(config))
      ) ||
      ## 单库 ML 预后平链：默认写 summary_results
      (
        is.null((config$pub %||% list())$write_summary_results) &&
          identical(tolower(as.character(config$project$study_type %||% "")[1L]), "prognosis") &&
          any(grepl("^ml_|performance_ml|shap", as.character(pipeline$blocks %||% character(0))))
      )
    ## 若 incidence_single_finalize 已写过 summary_results，此处再写一次保持幂等/补齐 Methods
    if (isTRUE(want_sum) && !pipeline_self_pub &&
        exists("ml_finalize_index_summary_results", mode = "function")) {
      config2 <- config
      config2$`_pipeline_blocks` <- as.character(pipeline$blocks %||% character(0))
      if (!is.list(config2$pub)) config2$pub <- list()
      if (is.null(config2$pub$index_summary_results_dir) &&
          is.null(config2$pub$summary_dirname)) {
        config2$pub$index_summary_results_dir <- "summary_results"
        config2$pub$summary_dirname <- "summary_results"
      }
      ## 确保根 Figures 四目录存在后再 sync
      fig_flat <- file.path(out_root, "pdf")
      fig_std <- file.path(out_root, "Figures")
      if (!dir.exists(fig_std) && dir.exists(fig_flat)) {
        dir.create(file.path(fig_std, "pdf"), recursive = TRUE, showWarnings = FALSE)
        for (f in list.files(fig_flat, pattern = "\\.pdf$", full.names = TRUE)) {
          file.copy(f, file.path(fig_std, "pdf", basename(f)), overwrite = TRUE)
        }
      }
      if (exists("pub_figure_ensure_formats", mode = "function") &&
          dir.exists(fig_std)) {
        tryCatch(
          pub_figure_ensure_formats(fig_std, config = config2),
          error = function(e) NULL
        )
      }
      ml_finalize_index_summary_results(out_root, config = config2)
    }
  }, error = function(e) cli::cli_alert_warning("summary_results 收口跳过: {e$message}"))
  # Phase 6：发表质控骨架（Agent 须继续 nature-statistics / nature-figure）
  tryCatch({
    qc_src <- file.path(engine_root, "R/pub_qc_after_finalize.R")
    if (file.exists(qc_src)) source(qc_src, local = FALSE)
    if (exists("pub_qc_run_after_project", mode = "function")) {
      pub_qc_run_after_project(out_root, config = config)
    }
  }, error = function(e) cli::cli_alert_warning("pub-qc 跳过: {e$message}"))
  invisible(ctx)
}
