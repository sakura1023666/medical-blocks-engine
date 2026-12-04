# 轨迹预后 fcimb 投稿前修订复用地图（2026-12-04）

沉淀自 COPD×WPR（天涯）投稿前必改：Fig5/6 轴标、Methods↔S2 检验写实、eICU D02 对账、Fig1 观测层降格。

## 方法进 Blocks（勿再写课题 hotfix）

| 能力 | 归属 |
|------|------|
| PAMM Fig5/6 轴标默认 `HR for 28-day mortality` + 重导 API | `Blocks/26_trajectory/30block_trajectory_pamm.R` → `.tpamm_draw_fcimb_panels` / `trajectory_pamm_redraw_fcimb_panels` |
| Weibull 动态 vs 静态：bootstrap / paired permutation（默认 B=2000；非 DeLong） | `Blocks/26_trajectory/16block_trajectory_weibull_compare.R`（图注写实 B）；流水线入口同名 |
| Tables S7–S11 调整 Cox Rubin m=5 | `Blocks/26_trajectory/32block_trajectory_fcimb_rubin_tables.R` → `trajectory_fcimb_rebuild_rubin_tables` / `register_block("trajectory_fcimb_rubin_tables")` |
| Methods 文案（终点 / B / Fig1 展示 / Rubin） | `R/trajectory_fcimb_delivery_finalize.R` → `trajectory_fcimb_methods_lines(..., boot_n, perm_n)` |
| eICU 5992→4388 对账说明 | 课题 `reports/eicu_4388_d02_reconciliation_*.md`；组装脚本 `run/trajectory_prognosis/prepare_copd_trajectory_data.R` |

## 薄 CLI（run/ 只转调，不放业务）

```bash
Rscript run/trajectory_prognosis/redraw_trajectory_pamm_fcimb_panels.R \
  --proj <课题根> --index WPR

Rscript run/trajectory_prognosis/rebuild_trajectory_fcimb_rubin_tables.R \
  --proj <课题根> --index WPR
```

兼容别名（仅转调，勿再扩写）：

- `redraw_wpr_fig56_ylab_28d.R`
- `rebuild_wpr_s7s11_rubin.R`

## config 要点

```r
trajectory_pamm = list(
  hr_ylab = "HR for 28-day mortality",
  plot_landmarks = c(2, 5, 12)
)
trajectory_weibull_compare = list(
  boot_n = 2000L,
  perm_n = 2000L
)
# 可选：批跑末尾显式开
trajectory_fcimb_rubin_tables = list(
  enable = FALSE,  # 或 TRUE；也可只用 CLI
  cut_days = 14L
)
```

## 禁止

- 在 `run/trajectory_prognosis/_tmp_*.bat` 或课题 `scripts/` 再堆轴标/Rubin 一次性脚本
- Fig5/6 y 轴写 `in-hospital`；Methods 写 DeLong 而代码是 permutation
- 把业务逻辑只留在 `rebuild_wpr_*` / `redraw_wpr_fig56_*` 而不进 Block
