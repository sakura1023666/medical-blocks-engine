# run/cum_egdr_kmeans_ckm

累积暴露 × k-means 发表流水线入口。  
**可复用方法在引擎 `R/` + `Blocks/76/`**；本目录只留批跑、宽表准备与发表重导。

## 正式入口（只用这些）

| 脚本 | 用途 |
|------|------|
| `run_cum_egdr_kmeans_ckm_batch.R` | Shared + workers 批跑 `Blocks/76` |
| `prepare_hrs_cancer_cum_kmeans_wide.R` | HRS 癌症宽表（两波暴露 + 8 波癌症角色） |
| `prepare_elsa_*.R` / `prepare_hrs_wwi_validation_wide.R` | 其它库宽表准备 |
| `rebuild_publication.R` | CHARLS/CKM 发表重导 |
| `rebuild_publication_elsa_osteoporosis.R` | ELSA 骨质疏松多指标发表 |
| `rebuild_publication_elsa_masld.R` | ELSA MASLD 发表 |
| `rebuild_publication_hrs_cancer.R` | HRS 癌症发表重导 |
| `rebuild_sa_age_hrs_cancer.R` | Age 敏感性 CLI（薄封装 → `Blocks/76/10`） |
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
| 列对齐 + HRS `TC`/`WC` 别名 | `ckm_stroke_harmonize_columns` |
| Table1 自适应 mean(SD)（禁 0.00） | `ckm_stroke_mean_sd` / `04b` |
| Age→S5/S6 | `age_adjustment_sensitivity` + `ckm_stroke_export_age_adjustment_sensitivity` |
| HRS 波次 Methods 句 | `ckm_stroke_hrs_cancer_wave_methods_lines` |
| 交付收口 | `ckm_stroke_finalize_summary_delivery` |

铁律：`.cursor/rules/cum_egdr_kmeans_pub_reuse.mdc` · HRS P1：`cum_kmeans_hrs_pub_p1_gate.mdc`

## `_archive/`（勿复活）

含本对话一次性脚本：`rebuild_hrs_absi_table1_only.R`、`redraw_hrs_absi_fig_s23.R`、`prepare_hrs_cancer_cum_kmeans_wide_4wave.R` 等。见 `_archive/README.md`。

## 交付白名单

`summary_results/` 只留：`Figures/`、`Tables/`、`Methods_statistical_analysis.md`、`Methods_software_versions.txt`、`*中期*.pdf`（+ 课题约定的 `Data/` / `项目信息/` 若用户要求保留）。
