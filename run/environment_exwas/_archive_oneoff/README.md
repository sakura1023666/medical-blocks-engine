# 归档：泛癌 ExWAS 一次性重导脚本（2026-12）

正式入口已迁入：

| 能力 | Block / R |
|------|-----------|
| ERS 加权亚组森林 | `Blocks/39_environment/glm/03block_ers_subgroup_forest.R` |
| 中介敏感性 medsens | `Blocks/39_environment/mediation/01block_exwas_mediation_sensitivity.R` |
| 发表收口 | `Blocks/39_environment/pub/01block_exwas_delivery_finalize.R` |
| 教育二分 / Fig4 标注 / 分母桥接 | `R/environment_exwas_pub.R` |
| 薄 CLI | `run/environment_exwas/redraw_ers_subgroup_forest.R` 等 |

禁止把本目录脚本当长期入口。
