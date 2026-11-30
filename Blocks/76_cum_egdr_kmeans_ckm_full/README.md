# Blocks/76 — cum-eGDR × k-means × CKM（两波轨迹聚类）

CHARLS / ELSA / HRS 类「两波暴露 → k-means 轨迹类 → 累积指数关联结局」流水线。  
**方法块只放本目录**；`run/cum_egdr_kmeans_ckm/blocks_shell/` 为同内容符号链接。

## 何时用

- 索引文献是两波生命体征/代谢指数 + k-means 亚型 + 结局
- 需要 elbow、Class 语义锚定、Table1 by class、Class/连续/分位 Model1–3、RCS、亚组森林、Age 敏感性

## 模板 / 批跑

- 模板：`configs/templates/config_cum_egdr_kmeans_ckm_batch.template.R`
- 批跑：`run/cum_egdr_kmeans_ckm/run_cum_egdr_kmeans_ckm_batch.R`
- 发表定稿：`run/cum_egdr_kmeans_ckm/rebuild_publication*.R`

## Helpers（跨课题，勿堆课题 scripts）

| 文件 | 职责 |
|------|------|
| `R/literature_ckm_cum_egdr.R` | 读数、列对齐（含 HRS `TC`→`Total_Cholesterol`）、kmeans、OR/HR、model sets |
| `R/cum_egdr_kmeans_pub.R` | 发表表图、自适应 mean(SD)、Age SA 导出、HRS 波次 Methods 句 |

## Block 一览

| 文件 | register_block | 作用 |
|------|----------------|------|
| `00block_ckm_attrition_flowchart.R` | `ckm_attrition_flowchart` | 纳排 flowchart |
| `01block_ckm_stroke_data_ingest.R` | `ckm_stroke_data_ingest` | 读 wide + 列对齐 |
| `02block_cum_exposure_build.R` | `cum_exposure_build` | 累积暴露 / 分位 |
| `03block_kmeans_elbow_bivar.R` | `kmeans_elbow_bivar` | 二维 kmeans + elbow + Class 锚定 |
| `03b_block_model1_scheme_cascade.R` | `model1_scheme_cascade` | Model1 NS → 换分位/换 k |
| `04block_kmeans_trajectory_panels.R` | `kmeans_trajectory_panels` | Fig2 草稿 |
| `04b_block_table1_by_class_ckm.R` | `table1_by_class_ckm` | Table1 by class |
| `05block_logistic_cum_index_bundle.R` | `logistic_cum_index_bundle` | Table2 工作底稿 |
| `06block_rcs_ckm_strata_panels.R` | `rcs_ckm_strata_panels` | RCS 草稿 |
| `07block_sensitivity_cox_mice_bundle.R` | `sensitivity_cox_mice_bundle` | Cox/MICE 敏感性底稿 |
| `08block_table3_class_subgroup_forests.R` | `table3_class_subgroup_forests` | 亚组草稿 |
| `10block_ckm_age_adjustment_sensitivity.R` | `age_adjustment_sensitivity` | Age→S5/S6（默认关） |
| `09block_ckm_pub_finalize.R` | `ckm_pub_finalize` | 指标级 `summary_results` 收口 |

`pipeline_runner.R` 已注册上述 block 名。

## HRS 癌症波次（数据准备，非本目录 Block）

宽表脚本：`run/cum_egdr_kmeans_ckm/prepare_hrs_cancer_cum_kmeans_wide.R`  
Methods 句：`ckm_stroke_hrs_cancer_wave_methods_lines()` — **禁止**「仅三波」。
