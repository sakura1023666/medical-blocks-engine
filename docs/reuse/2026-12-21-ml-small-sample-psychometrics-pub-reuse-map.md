# 小样本问卷 ML 发表复用地图（2026-12-21）

问卷分量表 + 连续合成暴露 + TabPFN 系小样本分类。方法源码只在方法夹，不按课题建目录。

## 方法 → Block

| 步骤 | register_block | 路径 |
|---|---|---|
| 条目 clip / 均值 / 合成 | `psychometrics_scale_score` | `Blocks/02_data_clean/03block_psychometrics_scale_score.R` |
| IPAQ 文本天数 | `ipaq_activity_days` | `Blocks/02_data_clean/08block_ipaq_activity_days.R` |
| 量表切点二分类结局 | `binary_outcome_cutoff` | `Blocks/02_data_clean/07block_binary_outcome_cutoff.R` |
| CFA + Cronbach | `sem_cfa_cronbach` | `Blocks/62_sem/09block_sem_cfa_cronbach.R` |
| 连续结局线性关联 | `multivariate_linear_continuous` | `Blocks/07_multivariate/06block_multivariate_linear_continuous.R` |
| 连续结局中介 | `mediation_linear_bootstrap` | `Blocks/20_mediation/21block_mediation_linear_bootstrap.R` |
| 关联层敏感性 | `sensitivity_association_scenarios` | `Blocks/36_sensitivity/06block_sensitivity_association_scenarios.R` |
| 锁定划分 | `train_validation_locked_split` | `Blocks/21_train_validation/02block_train_validation_locked_split.R` |
| Boruta ∩ Treebag | `feature_selection_boruta_treebag_consensus` | `Blocks/19_feature_selection/12block_feature_selection_boruta_treebag_consensus.R` |
| Python CV 训练 | `ml_small_sample_python_cv` | `Blocks/22_ml_models/29block_ml_small_sample_python_cv.R` |
| 宽表 + 2×4 图 | `ml_small_sample_pub` | `Blocks/23_ml_performance/03block_ml_small_sample_pub.R` |
| 2×4 图单独 | `performance_ml_combined_2x4` | `Blocks/23_ml_performance/02block_performance_ml_combined_2x4.R` |
| Log-Loss / DeLong / NRI | `ml_small_sample_supp` | `Blocks/24_ml_supplementary/02block_ml_small_sample_supp.R` |
| 主模型 SHAP | `shap_primary_kernel` | `Blocks/17_shap/03block_shap_primary_kernel.R` |
| 连续 OR 亚组森林 | `subgroup_continuous_or_forest` | `Blocks/18_subgroup/17block_subgroup_continuous_or_forest.R` |
| 多特征 RCS 面板 | `rcs_ml_feature_panel` | `Blocks/15_rcs/08block_rcs_ml_feature_panel.R` |
| LPA 拟合 | `latent_profile_tidylpa` | `Blocks/83_latent_profile/01block_latent_profile_tidylpa.R` |
| LPA 标准化剖面 | `latent_profile_standardized_profiles` | `Blocks/83_latent_profile/03block_latent_profile_standardized_profiles.R` |

Python / R 实现（由上表调用，勿复制到课题目录）：

- `python/ml_small_sample_train.py`
- `python/ml_figure_combined_2x4.py`
- `Blocks/17_shap/00shap_pub_font.py` + `scripts/shap_kernel_model_panels.py` + `scripts/shap_stitch_abcd.py`
- `Blocks/23_ml_performance/scripts/ml_small_sample_rebuild_tables.py`
- `Blocks/24_ml_supplementary/scripts/ml_small_sample_rebuild_supp.py`
- `R/ml_small_sample_delong.R`（`pROC::roc.test(method="delong")`）
- `R/ml_small_sample_modelset.R`

发表后处理：`run/ml_small_sample/rebuild_pub_from_probs.R`、`redraw_shap_primary.R`、`finalize_summary_delivery.R`

## 建议 pipeline 片段

```r
c(
  "psychometrics_scale_score",
  "ipaq_activity_days",
  "binary_outcome_cutoff",
  "sem_cfa_cronbach",
  "imputation",
  "train_validation_locked_split",
  "feature_selection_boruta_treebag_consensus",
  "ml_small_sample_python_cv",
  "ml_small_sample_pub",
  "ml_small_sample_supp",
  "shap_primary_kernel",
  "rcs_ml_feature_panel",
  "subgroup_continuous_or_forest",
  "multivariate_linear_continuous",
  "mediation_linear_bootstrap",
  "sensitivity_association_scenarios",
  "latent_profile_tidylpa",
  "latent_profile_standardized_profiles"
)
```

## 课题侧只留

- `config.R`（量表键、切点、特征、锁定 split 路径、`model_order` / `primary_model`）
- 问卷导入薄脚本（列映射）
- `Data/` 原始表与 `analysis_ready.csv`、`split_ids.csv`
- 结果 `Tables/` `Figures/` `summary_results/`

禁止再留课题名训练 / SHAP / DeLong / 重画脚本。规则：`.cursor/rules/ml_small_sample_psychometrics_pub_reuse.mdc`
