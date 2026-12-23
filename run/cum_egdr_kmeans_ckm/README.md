# run/cum_egdr_kmeans_ckm

累积暴露 × k-means 发表流水线入口。  
**可复用方法按方法目录存放（经 `R/ckm_block_helpers.R`）+ `R/`**；本目录只留批跑、宽表准备与发表重导。

## 正式入口（只用这些）

| 脚本 | 用途 |
|------|------|
| `run_cum_egdr_kmeans_ckm_batch.R` | Shared + workers 批跑各方法目录 block |
| `prepare_hrs_cancer_cum_kmeans_wide.R` | HRS 癌症宽表（两波暴露 + 8 波癌症角色） |
| `prepare_elsa_*.R` / `prepare_hrs_wwi_validation_wide.R` | 其它库宽表准备 |
| `rebuild_publication.R` | CHARLS/CKM 发表重导 |
| `rebuild_publication_elsa_osteoporosis.R` | ELSA 骨质疏松多指标发表 |
| `rebuild_publication_elsa_masld.R` | ELSA MASLD 发表 |
| `rebuild_publication_hrs_cancer.R` | HRS 癌症发表重导 |
| `rebuild_sa_age_hrs_cancer.R` | Age 敏感性 CLI（薄封装 → `Blocks/40_sensitivity/08block_ckm_age_adjustment_sensitivity.R`） |
| `redraw_elsa_fig3_s123_all_success.R` | 只重画 Fig3/S1–S3 |

```bash
Rscript run/cum_egdr_kmeans_ckm/run_cum_egdr_kmeans_ckm_batch.R \
  --config "<project>/configs/config_*.R" --workers auto

Rscript run/cum_egdr_kmeans_ckm/rebuild_publication_hrs_cancer.R
Rscript run/cum_egdr_kmeans_ckm/rebuild_sa_age_hrs_cancer.R --project <hrs_cancer_project>
```

## 引擎复用点

| 能力 | 入口 |
|------|------|
| Block 统一加载 | `R/ckm_block_helpers.R` → `.ckm76_source_helpers` |
| Fig1 CHARLS / ELSA MASLD | `Blocks/00_attrition/02block_ckm_attrition_flowchart.R` + `ckm_stroke_elsa_masld_fig1_attrition` / `ckm_stroke_fig1_flowchart` |
| RCS 非线性图注 | `ckm_stroke_rcs_nonlinear_narrative`（定稿 rebuild，非草稿 06  alone） |
| 森林发表字形 + 全层/NE | `08block` → `ckm_stroke_forest_free_stats` |
| Smoke Never/Current | `ckm_stroke_prepare_forest_groups` + Table1（04b） |
| 层内剔常数协变量 | `ckm_stroke_drop_constant_covars` |
| Data/analysis_scripts | `ckm_stroke_package_delivery_analysis_scripts` |
| 列对齐 + HRS `TC`/`WC` 别名 | `ckm_stroke_harmonize_columns` |
| Table1 自适应 mean(SD)（禁 0.00） | `ckm_stroke_mean_sd` / `04b` |
| HbA1c_HDL_C 连续尺度 | `ckm_stroke_cont_unit_delta` → **0.1** |
| 图面衬线字体 | `ckm_stroke_plot_font_family`（TNR/DejaVu 优先） |
| Age→S5/S6 | `age_adjustment_sensitivity` + `ckm_stroke_export_age_adjustment_sensitivity` |
| HRS 波次 Methods 句 | `ckm_stroke_hrs_cancer_wave_methods_lines` |
| 交付收口 | `ckm_stroke_finalize_summary_delivery` |
| ELSA 追加 BRI/RFM/LAP 双波 | `ckm_elsa_append_dualwave_bri_rfm_lap` ← `prepare_elsa_add_bri_rfm_lap.R` |
| RFM Scheme B（无 Gender） | config `force_adjust_by_index$RFM` + Methods `Primary estimand and sex` |
| ELSA 骨质疏松 config | `configs/cum_egdr_kmeans/config_cum_kmeans_elsa_osteoporosis_batch.R` |

铁律：`.cursor/rules/cum_egdr_kmeans_pub_reuse.mdc` · HRS P1：`cum_kmeans_hrs_pub_p1_gate.mdc`

**本目录只留 prepare / rebuild / batch**；方法进对应方法目录 + `R/`。讲解稿 docx 放课题 `reports/`，勿进 `summary_results/` 根。

## 禁止 `_archive/` / `/tmp` 方法稿

旧 one-off 已删除（勿复活）。新逻辑只进对应方法目录或 `R/`；本目录只留 prepare / rebuild / batch。

## 交付白名单

`summary_results/` 只留：`Figures/`、`Tables/`、`Methods_statistical_analysis.md`、`Methods_software_versions.txt`、`*中期*.pdf`（+ 课题约定的 `Data/` / `项目信息.md`）。
