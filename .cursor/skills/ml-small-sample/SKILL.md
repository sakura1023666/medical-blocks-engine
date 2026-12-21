---
name: ml-small-sample
description: >-
  Small-sample ML pipeline (prognosis/incidence × single-index/all-vars): Table 4/5
  bootstrap CI, Youden threshold, Figure 4 2×4, Python model train. Use when starting
  a small-n ML study, writing config_ml_small_sample, consolidating all_vars_ml scripts,
  or asking 小样本 ML / 全指标 / 单指标 / Table 4 bootstrap / Figure 4 复用.
---

# 小样本 ML 复用套路

## 代码在哪（主仓，不在 G 盘研究目录）

| 模块 | 路径 | 作用 |
|------|------|------|
| 指标 + Bootstrap | `R/ml_small_sample_metrics.R` | Youden、ml_bootstrap_metrics、ml_load_all_probs |
| Table 4/5 | `R/ml_small_sample_table45.R` | `ml_write_table45()` |
| 后处理入口 | `run/ml_small_sample/rebuild_pub_from_probs.R` | 读 config → 宽表 + 2×4 + 补充表 |
| Python 训练 | `python/ml_small_sample_train.py` | 5×10 CV + val → ml_python_results.csv |
| 训练 Block | `Blocks/22_ml_models/29block_ml_small_sample_python_cv.R` | pipeline 入口 `ml_small_sample_python_cv` |
| Figure 4 | `python/ml_figure_combined_2x4.py` | ROC/校准/指标CI/DCA；传 `--models` |
| 宽表 + 2×4 | `Blocks/23_ml_performance/03block_ml_small_sample_pub.R` | `ml_small_sample_pub` |
| 补充表 / 真 DeLong | `Blocks/24_ml_supplementary/02block_ml_small_sample_supp.R` | `pROC::roc.test(method="delong")` |
| 主模型 SHAP | `Blocks/17_shap/03block_shap_primary_kernel.R` | SHAP 必须 = primary_model |
| 锁定划分 | `Blocks/21_train_validation/02block_train_validation_locked_split.R` | 复现已发表 train/val ID |
| 问卷计分 | `Blocks/02_data_clean/03block_psychometrics_scale_score.R` | clip / 均值 / 合成暴露 |
| 切点结局 | `Blocks/02_data_clean/07block_binary_outcome_cutoff.R` | 连续量表 → 0/1 |
| IPAQ 天数 | `Blocks/02_data_clean/08block_ipaq_activity_days.R` | 文本选项 → 活动天数 |
| CFA + Cronbach | `Blocks/62_sem/09block_sem_cfa_cronbach.R` | 多因子拟合比较 |
| 连续线性关联 | `Blocks/07_multivariate/06block_multivariate_linear_continuous.R` | 连续 Y 回归表 |
| 连续结局中介 | `Blocks/20_mediation/21block_mediation_linear_bootstrap.R` | ACME NS 不画路径图 |
| Boruta ∩ Treebag | `Blocks/19_feature_selection/12block_feature_selection_boruta_treebag_consensus.R` | 仅训练集 |
| 关联敏感性 | `Blocks/36_sensitivity/06block_sensitivity_association_scenarios.R` | 预声明场景 |
| 亚组森林 | `Blocks/18_subgroup/17block_subgroup_continuous_or_forest.R` | 连续 OR；NE；刻度 0.5/1/2/4 |
| RCS 面板 | `Blocks/15_rcs/08block_rcs_ml_feature_panel.R` | 默认 log10(OR)、4 knots |
| LPA 剖面 | `Blocks/83_latent_profile/03block_latent_profile_standardized_profiles.R` | 曲线数必须 = K |
| Python 指标 | `python/ml_small_sample_metrics.py` | 与 R 侧逻辑对齐 |
| Config 模板 | `configs/templates/config_ml_small_sample.template.R` | **写 config 时改这里两个键** |
| 发表收口 | `R/ml_small_sample_pub_finalize.R` + `run/ml_small_sample/finalize_summary_delivery.R` | Times / 禁 `_` / digits / Data+项目信息 / 白名单 prune |

## 发表收口（每次定稿强制，全项目同口径）

```bash
Rscript run/ml_small_sample/finalize_summary_delivery.R \
  --summary ".../summary_results" \
  --project ".../课题根" \
  --client <客户名> \
  --midterm-no-date
```

收口后 Agent 必须：`run_pub_qc_after_project` + nature-statistics + nature-figure（清零 P0）→ Aiya-NB004 中期 → 再 `finalize_delivery_root.R --prune-only`。

`summary_results/` **只留**：`Figures/` `Tables/` `Methods_statistical_analysis.md` `Methods_software_versions.txt` `*中期*.pdf` `项目信息.md` `Data/`（含 34 原始/用到的分析输入）。`content.json` / `_report_dump` / `项目信息-中期.md` / `reports/` 进同级 `*_delivery_workspace/`。

小数位走 `config$pub_digits`（默认 OR/HR 3 位、AUC 等 3 位、P=NEJM 可变位、人数千分位）；展示禁下划线 + Times New Roman（`pub_delivery_scrub_display`）。

## config 必填模式（写 config 时说一声）

```r
ml_small_sample = list(
  outcome_kind = "prognosis",   # prognosis | incidence
  feature_mode = "all_vars",    # single_index | all_vars
  index_var = NULL,             # single_index 时填 "AnionGap" 等
  bootstrap_B = 1000L,
  ...
)
```

### 四种组合

| outcome_kind | feature_mode | 跑什么 |
|--------------|--------------|--------|
| prognosis | single_index | `run_ml_dual_batch.R` → `rebuild_pub_from_probs.R` |
| prognosis | all_vars | 方法块串接（VIF/特征/ML）→ `rebuild_pub_from_probs.R` |
| incidence | single_index | 同上，config 换发病 outcome |
| incidence | all_vars | 方法块串接 + 发病结局列 |

**Table 4/5 + Figure 4 四种组合共用同一套后处理**，不要在新课题里复制 bootstrap 代码。

## 研究目录应保留什么

- **只在 G 盘 / 产出目录**：`config.R`、问卷导入薄脚本、`Data/`、分析产物（`*.rds` / `ml_*.csv` / `split_ids.csv`）、`summary_results/`
- **不要复制** Table 4/5、SHAP、DeLong、CFA、中介、LPA、RCS、亚组森林方法体；统一走方法块与 `run/ml_small_sample/`

### all_vars_ml 薄封装示例

```r
# 课题 run.R 只转发引擎命令，不写方法体
Rscript run/ml_small_sample/rebuild_pub_from_probs.R --config config.R
```

训练：

```bash
python $MEDICAL_BLOCKS_ROOT/python/ml_small_sample_train.py \
  --matrix ml_matrix.csv --out ml_python_results.csv --models <config model_order>
```

## 与 ml_dual_batch 的关系

- **single_index**：特征来自引擎 `by_index/`；后处理用本 skill 的 Table 4/5（Youden + bootstrap），替代旧版 0.5 切点表。
- **all_vars**：走方法块（训练 `ml_small_sample_python_cv`，发表 `ml_small_sample_pub` / `ml_small_sample_supp` / `shap_primary_kernel`）。禁止研究目录再堆 step 脚本。
- 不要在新课题新建 `rebuild_*` / `16_drop_*` 副本。

## 检查清单（新课题）

- [ ] `config$ml_small_sample$outcome_kind` / `feature_mode` 已写明
- [ ] `MEDICAL_BLOCKS_ROOT` 指向主仓
- [ ] Table 4/5 脚注含 bootstrap B 与 Youden 说明
- [ ] 未在 G 盘复制 bootstrap / youden 函数体
- [ ] 发病课题：`analysis_exclusion$disease_vars` 已审列（见 review-raw-covariate-columns skill）
- [ ] **Cox/Logistic 协变量**：勿写死 `model1_factors`/`model2_factors`；交给 `ml_assoc_covariate_resolve`

## Cox / Logistic 协变量铁律（全项目默认，铁律 A）

| 模型 | 协变量 |
|------|--------|
| **Model 1** | 仅强制 **Age + Gender/Sex** |
| **Model 2** | Model 1 + 单因素 → VIF screen → 多因素 → VIF final 终末池（除 Age/Gender 外） |

禁止写死 `model1_factors` / `model2_factors`。细则见 `assoc_covariate_ml_iron_rule`。

实现：
- `R/ml_assoc_covariate_rule.R`
- block `ml_assoc_covariate_resolve`（FS 之后、assoc 之前）
- 流水线顺序：`uni → VIF screen → multivariate → VIF final → FS → resolve → Cox/Logistic → ML 训练`

config：
```r
config$assoc_covariate <- list(
  enable = TRUE,
  force_model1 = c("Age", "Gender"),
  force_gender_in_model1 = TRUE,
  demo_uv_to_model1 = FALSE,
  model2_from_vif_final = TRUE,
  allow_ml_features_in_model2 = TRUE,
  allow_m2_eq_m1 = TRUE
)
```

## 反例（禁止）

- 每个课题一份 `step09_fig4_ml.py` / `16_drop_*.py` / `05b_fig7_shap_windows.py` 全量复制
- DeLong 表脚注写 bootstrap P for ΔAUC
- 主模型 TabPFN 后 SHAP 仍解释 RF
- 在验证集上搜 F1 最优切点写进主表
- G 盘改代码、主仓不更新（下课题又分叉）
- **APSIII + SOFA + GCS（或 SAPSII/OASIS）同时进 ML**（成分重叠）
- **验证集单独做一套 VIF** 覆盖训练集筛选结果
- **DCA 纵轴画到负数**（应 `dca_y_min=0` 截断）
- **缺验证集插补前后表**（`export_table_s1_validation=TRUE`）
- **NRI P=NA 空白格不处理**（应填 — 并脚注说明分类完全一致）
- **Cox 精简 Model2（Age+GCS）写回全局 Model2Factors**，导致后续 LASSO 候选只剩 1–2 个 →「候选特征不足」。`ml_feature_selection_bundle` 会在进特征选择前从 `vif_screen_pass` 恢复 ML 池。
- **写死 `cox_tertile$model2_factors = c("Age","GCS")`**，绕过「UV 显著且未进 ML」铁律

## 评分重叠速查（进 ML 前）

| 评分 | 与谁重叠 | 默认保留优先 |
|------|----------|--------------|
| APSIII | SAPSII/OASIS/SOFA/GCS | **第 1** |
| SAPSII | 同上 | 第 2 |
| OASIS | 同上 | 第 3 |
| SOFA | 同上 | 第 4 |
| GCS | 以上全部的 CNS 成分 | 第 5（仅当无其他评分时） |

实现：`R/ml_severity_score_overlap.R` → `ml_feature_selection_bundle` 末尾自动去重。
config：`feature_selection$dedupe_overlapping_severity_scores = TRUE`。

## VIF

`multicollinearity$selection_on = "train"`（默认）。验证集不再重筛。

## Table S11 空值说明

CatBoost vs XGBoost 等出现 `NRI=0 [0,0]`、P 空白：**不是导出 bug**，是两模型在 hold-out 上 0.5 切点分类完全相同，无再分类。引擎现填 `—`，脚注说明即可。