# `82_trajectory_incidence_joint` — 仅兼容 redirect（非方法源）

2026-12-15 起：正式源已按**方法**拆到各方法夹。本目录 8 个 `.R` 只做 `source()` 转发，**勿在此编辑业务逻辑**。

## 正式路径

| register_block | 正式文件 |
|----------------|----------|
| `tj_data_ingest` | `Blocks/26_trajectory/34block_trajectory_joint_ingest.R` |
| `tj_gbmtm_fit` | `Blocks/26_trajectory/33block_trajectory_gbmtm_fit.R` |
| `tj_cox_rubin` | `Blocks/10_cox/19block_cox_trajectory_class_rubin.R` |
| `tj_subgroup` | `Blocks/18_subgroup/16block_subgroup_trajectory_class.R` |
| `tj_sensitivity` | `Blocks/36_sensitivity/05block_sensitivity_trajectory_class.R` |
| `tj_finegray_rubin` | `Blocks/55_competing_risk/21block_competing_trajectory_class_fg.R` |
| `tj_pub_export` | `Blocks/85_pub_export/01block_tj_pub_export.R` |
| `tj_lit_export` | `Blocks/85_pub_export/02block_tj_lit_export.R` |

## 套路（不是 Block 文件夹）

- 决策树：`Decisiontree/decision_tree_trajectory_incidence_joint.md`
- 模板：`configs/templates/config_trajectory_incidence_joint.template.R`
- 入口：`run/trajectory_incidence/run_trajectory_incidence_joint.R`
- 映射：`R/pipeline_runner.R` → `pipeline_block_sources`（已指正式路径）

铁律见 `.cursor/rules/block_by_method_not_routine.mdc`。
