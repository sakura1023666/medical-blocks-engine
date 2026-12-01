# Archive: sleep dialog one-offs (2026-12-01)

一次性修复 / 重跑脚本，**勿再当正式入口**。

可复用方法已迁入：

| 方法 | 落点 |
|------|------|
| 睡眠五分类 `<5/5-6/6-7/7-<9/≥9` | `Blocks/02_data_clean/06block_sleep_group5.R` |
| 行政截尾 Cox | `Blocks/36_sensitivity/03block_sensitivity_admin_horizon_cox.R` |
| 剔除早期死亡 Cox | `Blocks/36_sensitivity/04block_sensitivity_exclude_early_death_cox.R` |
| 极端类别 vs 参照子集 Cox | `Blocks/10_cox/17block_cox_extreme_category_contrast.R` |
| Schoenfeld / cox.zph | `Blocks/10_cox/18block_cox_ph_schoenfeld.R` |
| CHARLS 随访年月 | `R/charls_followup.R` |
| Rubin Cox | `R/pv2_mi_cox.R` |

正式课题入口见上级 `README.md`。
