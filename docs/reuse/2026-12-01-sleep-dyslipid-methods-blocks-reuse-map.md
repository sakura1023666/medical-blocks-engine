# 2026-12-01 睡眠×血脂异常：方法进 Blocks 复用图

## 原则

- **算法 / 方法** → `Blocks/`（按方法族编号目录，`NNblock_*.R`）
- **纯工具函数** → `R/`（如 `charls_followup.R`、`pv2_mi_cox.R`）
- **课题路径 / 出表文件名 / 总装** → `run/prognosis_v2/` 薄封装
- **`_fix_*` / `_rerun_*`** → `_archive_oneoff_*/`，禁止再堆

## 本对话落点

| 能力 | Block / R | 课题薄封装 |
|------|-----------|------------|
| 睡眠五分类 | `Blocks/02_data_clean/06block_sleep_group5.R` | `pv2_paths.R` 别名 `pv2_sleep_group5` |
| 行政截尾敏感性 | `Blocks/36_sensitivity/03block_sensitivity_admin_horizon_cox.R` | `pv2_table_s3_s5_mainval.R` → S3 |
| 剔除早期死亡 | `Blocks/36_sensitivity/04block_sensitivity_exclude_early_death_cox.R` | 同上 → S5 |
| 极端短睡子集 | `Blocks/10_cox/17block_cox_extreme_category_contrast.R` | `pv2_mainval_extension.R` → S9 |
| PH Schoenfeld | `Blocks/10_cox/18block_cox_ph_schoenfeld.R` | `finalize_sleep_mainval_delivery.R` → S15 |
| CHARLS 随访 | `R/charls_followup.R` | `run/.../charls_followup.R` 转 source |
| Rubin Cox | `R/pv2_mi_cox.R` | `run/.../pv2_mi_cox.R` 转 source |
| 专题流水线 | `Blocks/79_sleep_dyslipid_prognosis_full/` | `blocks_shell/` 符号链接 |

## 专题块（已有）

- `79_sleep_dyslipid_prognosis_full`：纳排 / 三分组辅分析 / 固定窗口 / ROC / 贝叶斯中介
- `79_sleep_dyslipid`：指向 full 的符号链接入口

## 归档

`run/prognosis_v2/_archive_oneoff_20261201_sleep_dialog/`
