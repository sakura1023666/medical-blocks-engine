# ExWAS 发表块复用地图（2026-12-17）

泛癌 NHANES 毒物课题收口后，可复用逻辑迁入 `Blocks/39_environment/` + `R/environment_exwas_pub.R`。  
`run/environment_exwas/_archive_oneoff/` 仅保留旧一次性脚本，**禁止当正式入口**。

## 正式入口

| 能力 | 路径 |
|------|------|
| ERS 加权亚组森林 | `Blocks/39_environment/glm/03block_ers_subgroup_forest.R`（`ers_subgroup_forest`） |
| 中介敏感性 medsens | `Blocks/39_environment/mediation/01block_exwas_mediation_sensitivity.R` |
| 发表收口 | `Blocks/39_environment/pub/01block_exwas_delivery_finalize.R` |
| 教育二分 / α 标注 / 分母桥接 / 拼图 | `R/environment_exwas_pub.R` |
| 小数位 / 展示名 | `R/exwas_pub_digits.R` |
| Methods 模板 | `R/pub_exwas_methods.R` |
| 铁律 | `.cursor/rules/environment_exwas_delivery_gate.mdc` |
| 薄 CLI（亚组） | `run/environment_exwas/redraw_ers_subgroup_forest.R` |
| 批跑 / 筛查 | `run/environment_exwas/run_environment_exwas_*.R` |

## pipeline 挂载

`R/pipeline_runner.R` 已登记：`ers_subgroup_forest`、`exwas_mediation_sensitivity`、`exwas_delivery_finalize`。

建议顺序：`… → ers_elastic_net → ers_subgroup_forest → exwas_mediation_sensitivity → exwas_delivery_finalize`。

## 本对话已固化的反例（勿再犯）

1. Methods 混用 71,461 / 把人缺失写成全 63 列 >1/3  
2. `grepl("Higher")` 教育亚组只剩一档  
3. Fig4B `α̂` 豆腐框；标注出界  
4. 在 `run/*/rebuild_pancancer_*.R` 堆长期 hotfix  
5. 交付面写 Dong / 迁移复现  
