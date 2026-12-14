# Blocks/76 — cum-eGDR × k-means × CKM（两波轨迹聚类）

CHARLS / ELSA / HRS 类「两波暴露 → k-means 轨迹类 → 累积指数关联结局」流水线。  
**方法块只放本目录**；`run/cum_egdr_kmeans_ckm/blocks_shell/` 为同内容符号链接。

## 何时用

- 索引文献是两波生命体征/代谢指数 + k-means 亚型 + 结局
- 需要 elbow、Class 语义锚定、Table1 by class、Class/连续/分位 Model1–3、RCS、亚组森林、Age 敏感性

## 模板 / 批跑

- 模板：`configs/templates/config_cum_egdr_kmeans_ckm_batch.template.R`
- 批跑：`run/cum_egdr_kmeans_ckm/run_cum_egdr_kmeans_ckm_batch.R`
- 发表定稿 CLI（**薄编排，禁止堆方法**）：`run/cum_egdr_kmeans_ckm/rebuild_publication*.R`

## Helper 入口（强制）

| 文件 | 职责 |
|------|------|
| **`00common_ckm_helpers.R`** | **本目录唯一 source 入口**（`.ckm76_source_helpers`） |
| `R/literature_ckm_cum_egdr.R` | 读数、列对齐、kmeans、OR/HR、`ckm_stroke_drop_constant_covars` |
| `R/cum_egdr_kmeans_pub.R` | 发表表图、Fig1、RCS、forest、Methods/中期、白名单 finalize |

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
| `04b_block_table1_by_class_ckm.R` | `table1_by_class_ckm` | Table1 by class（Smoke=Never/Current） |
| `05block_logistic_cum_index_bundle.R` | `logistic_cum_index_bundle` | Table2 工作底稿 |
| `06block_rcs_ckm_strata_panels.R` | `rcs_ckm_strata_panels` | RCS 草稿 |
| `07block_sensitivity_cox_mice_bundle.R` | `sensitivity_cox_mice_bundle` | Cox/MICE 敏感性底稿 |
| `08block_table3_class_subgroup_forests.R` | `table3_class_subgroup_forests` | Table3 + Fig S2/S3（发表 helper） |
| `09block_ckm_pub_finalize.R` | `ckm_pub_finalize` | 指标级 summary_results + finalize |
| `10block_ckm_age_adjustment_sensitivity.R` | `age_adjustment_sensitivity` | Age→S5/S6（默认关） |

`pipeline_runner.R` 已注册上述 block 名。

## 方法归属（对话沉淀 · 勿乱放）

| 能力 | 正确位置 | 禁止 |
|------|----------|------|
| ELSA MASLD Fig1 人数链 | `00block` + `ckm_stroke_elsa_masld_fig1_attrition` | 硬编码 11050；rebuild 私写纳排 |
| Smoke Never/Current | `ckm_stroke_prepare_forest_groups` + Table1 builder（pub） | Current→Ever；私写 `.yes_no_to_never_ever` |
| 层内剔常数协变量 | `ckm_stroke_drop_constant_covars`（literature） | 静默隐层假 NE |
| 森林全层 + NE + 图题=文件名 | `08block` → `ckm_stroke_forest_free_stats` | n&lt;30 私有隐层；cum-BRI 乱标题 |
| most-adjusted (Model 3) | Methods 文案（pub finalize） | 写 fully adjusted |
| Table3 vs FigS 交互 P 分流 | Table3 脚注（08 / rebuild 同文案） | 读者对读两类 P |
| RCS 非线性图注句 | `ckm_stroke_rcs_nonlinear_narrative` | 写死「都不显著」 |
| 交付白名单 + Methods/中期 | `09block` → `ckm_stroke_finalize_summary_delivery` | 交付根留 README/reports |
| 宽表准备 | `run/.../prepare_elsa_masld_*.R`（**非 Block**） | 塞进 Blocks/76 |

## 本对话沉淀的发表口径（勿回退）

- **P0 Smoke**：展示 = current smoking（Never/Current）；Drink 可 Never/Ever
- **P0 协变量**：预指定锁定 M2/M3 可作 Numbers_Master；禁 fully adjusted → most-adjusted (Model 3)；表注可保留 previous literature
- **P1 森林**：全水平展示；NE 有脚注；Education Below 等须可估（剔层内常数协变量）
- HbA1c_HDL_C：`unit_delta=0.1`；公式写实
- ELSA MASLD：Wave2=2004 底数；Age 门控 Wave2；Table1 Age=Wave4；Cox futime=4y
- 交付白名单：Figures / Tables / Methods_* / 中期 / Data / 项目信息

## HRS 癌症波次（数据准备，非本目录 Block）

宽表脚本：`run/cum_egdr_kmeans_ckm/prepare_hrs_cancer_cum_kmeans_wide.R`  
Methods 句：`ckm_stroke_hrs_cancer_wave_methods_lines()` — **禁止**「仅三波」。
