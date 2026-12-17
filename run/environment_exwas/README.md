# environment_exwas 运行入口

## 正式保留

- `run_environment_exwas_*.R` — 批跑 / 筛查 / 下游
- `finalize_pancancer_delivery.R` — 发表收口 CLI（逻辑见 Block `exwas_delivery_finalize`）
- `redraw_ers_subgroup_forest.R` — 薄 CLI → `ers_subgroup_forest`
- `redraw_exwas_mediation_sensitivity.R` — 指向 Block `exwas_mediation_sensitivity`

## 方法块（改逻辑只改这里）

见 `docs/reuse/2026-12-17-environment-exwas-pub-blocks-reuse-map.md`。

## 归档

`_archive_oneoff/`：旧 `rebuild_pancancer_*` / `redraw_pancancer_*` / `fix_*` / `align_*` / `batch2_*`。  
**禁止**当长期入口；需要能力请挂对应 Block。
