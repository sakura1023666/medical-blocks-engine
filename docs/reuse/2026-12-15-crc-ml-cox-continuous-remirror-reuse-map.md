# 复用地图：ML 连续 Cox 表 remirror / 脚注安全（CRC 2026-12-15）

## 来源课题

`/mnt/g/02block_result/31_crc/ml_40395549`（60 月主分析 + 36 月敏感性）

## 已进引擎（新课题直接用）

| 能力 | 入口 |
|---|---|
| 导出后权威路径戳 + meta.rds + 分位块断言 | `Blocks/13_cox/08block_cox_ml_continuous_batch.R` |
| 多候选按终选特征选型（禁裸 mtime） | `R/ml_cox_continuous_pub.R` → `ml_find_cox_continuous_table` / `ml_remirror_cox_continuous_table` |
| 脚注安全替换 / 分位块断言 / 脚注-only HTML scrub | `R/pub_xlsx_surgical.R` → `pub_xlsx_replace_footnotes` / `pub_xlsx_assert_cox_quartile_sections` / `pub_xlsx_scrub_footnote_html_entities` |
| 防再犯规则 | `.cursor/rules/ml_cox_continuous_table_remirror_gate.mdc` |

## remirror 薄封装示例

```r
source(file.path(engine, "R/pub_xlsx_surgical.R"))
source(file.path(engine, "R/ml_cox_continuous_pub.R"))
ml_remirror_cox_continuous_table(
  from_root = file.path(study, "rerun_horizon36"),
  to_path = file.path(out, "Tables",
    "Table S11. Cox regression for ML continuous features (36-month sensitivity).xlsx"),
  expected_features = c("CA199", "LMR", "LYM", "Tumor_Size_cm"),
  forbid_features = c("Age", "NLR"),
  title = "Table S11. Cox regression for ML continuous features (36-month sensitivity)"
)
```

## 禁止

- 课题 `scripts/repair_p0_*.R` 当长期方案
- `/tmp` 堆脚注 scrub / 全表 HTML 替换
- `Table [2346]. Cox…` + mtime 选型

## 归档

课题一次性脚本移至 `…/ml_40395549/_archive_oneoff/2026-12-15_cox_table_p0/`（见该目录 README）。
