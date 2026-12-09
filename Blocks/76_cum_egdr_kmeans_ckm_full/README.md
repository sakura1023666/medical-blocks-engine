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

## Helper 入口（强制）

| 文件 | 职责 |
|------|------|
| **`00common_ckm_helpers.R`** | **本目录唯一 source 入口**（`.ckm76_source_helpers`） |
| `R/literature_ckm_cum_egdr.R` | 读数、列对齐、kmeans、OR/HR、model sets |
| `R/cum_egdr_kmeans_pub.R` | 发表表图、Fig1、RCS narrative、forest glyphs、unit_delta、Methods/中期、`ckm_stroke_package_delivery_analysis_scripts` |

禁止各 `0*block_*.R` 再直接 `source(R/literature_…)` / `source(R/cum_egdr_…)` 分叉。  
禁止在课题 `scripts/`、`/tmp`、`run/.../_archive/` 堆方法逻辑。

## Block 一览

| 文件 | register_block | 作用 |
|------|----------------|------|
| `00common_ckm_helpers.R` | （非 block） | 统一加载 lit+pub helper |
| `00block_ckm_attrition_flowchart.R` | `ckm_attrition_flowchart` | Fig1：`charls_ckm` / **`elsa_masld`** |
| `01block_ckm_stroke_data_ingest.R` | `ckm_stroke_data_ingest` | 读 wide + 列对齐 |
| `02block_cum_exposure_build.R` | `cum_exposure_build` | 累积暴露 / 分位 |
| `03block_kmeans_elbow_bivar.R` | `kmeans_elbow_bivar` | 二维 kmeans + elbow + Class 锚定 |
| `03b_block_model1_scheme_cascade.R` | `model1_scheme_cascade` | Model1 NS → 换分位/换 k |
| `04block_kmeans_trajectory_panels.R` | `kmeans_trajectory_panels` | Fig2 草稿 |
| `04b_block_table1_by_class_ckm.R` | `table1_by_class_ckm` | Table1 by class |
| `05block_logistic_cum_index_bundle.R` | `logistic_cum_index_bundle` | Table2 工作底稿 |
| `06block_rcs_ckm_strata_panels.R` | `rcs_ckm_strata_panels` | RCS 草稿（定稿走 pub RCS + nonlinear narrative） |
| `07block_sensitivity_cox_mice_bundle.R` | `sensitivity_cox_mice_bundle` | Cox/MICE 敏感性底稿 |
| `08block_table3_class_subgroup_forests.R` | `table3_class_subgroup_forests` | 亚组草稿（定稿 forest glyphs） |
| `10block_ckm_age_adjustment_sensitivity.R` | `age_adjustment_sensitivity` | Age→S5/S6（默认关） |
| `09block_ckm_pub_finalize.R` | `ckm_pub_finalize` | 指标级 `summary_results` 收口 |

`pipeline_runner.R` 已注册上述 block 名。

## 方法归属（对话沉淀 · 勿乱放）

| 能力 | 正确位置 | 禁止 |
|------|----------|------|
| ELSA MASLD Fig1 人数链 | `00block` + `ckm_stroke_elsa_masld_fig1_attrition` | 硬编码 11050；rebuild 私写纳排 |
| RCS 非线性图注句 | `ckm_stroke_rcs_nonlinear_narrative`（06 定稿调用） | 写死「都不显著」 |
| 森林 kg/m² ≥ en-dash | `ckm_stroke_forest_free_stats` 内 glyphs（08 定稿） | ASCII `kg/m2` / `>=` |
| `%` 一位小数 scrub | `python/pub_xlsx_scrub_display.py` + finalize | 课题 gsub |
| 分析脚本进 Data/ | `ckm_stroke_package_delivery_analysis_scripts` | 只拷 workspace |
| 宽表准备 | `run/.../prepare_elsa_masld_*.R`（**非 Block**） | 塞进 Blocks/76 |
| 中期逐字讲解 docx | 课题 `reports/` | `summary_results/` 根（白名单外） |

## 本对话沉淀的发表口径（勿回退）

- HbA1c_HDL_C：`unit_delta=0.1`；公式 `HbA1c (%) / HDL (mg/dL)`；脚注中性 reference（禁 higher-worse）
- 图面字体：`ckm_stroke_plot_font_family()`（Times New Roman / DejaVu Serif 优先于 Liberation）
- Education 空水平 → `Unknown`
- ELSA MASLD：Wave2=2004 底数；Age 门控 Wave2；Table1 Age=Wave4；Cox futime=4y
- 交付白名单：Figures / Tables / Methods_* / 中期 / Data / 项目信息

## HRS 癌症波次（数据准备，非本目录 Block）

宽表脚本：`run/cum_egdr_kmeans_ckm/prepare_hrs_cancer_cum_kmeans_wide.R`  
Methods 句：`ckm_stroke_hrs_cancer_wave_methods_lines()` — **禁止**「仅三波」。
