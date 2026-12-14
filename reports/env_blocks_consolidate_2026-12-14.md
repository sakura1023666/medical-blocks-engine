# Environment Blocks 对齐（2026-12-14）

## 问题
两侧曾同时存在拆分顶层目录（`37_environment_wqs` 等）与统一目录 `35_environment/{wqs,...}/`。  
引擎 `pipeline_runner` / catalog 口径是 **`35_environment/`**。

## 处理
- 以 `35_environment/` 为唯一实体；内容冲突取较新版本
- 删除顶层拆分目录（实体已归档到仓库根 `_archive/env_split_20261214_095937/`）
- `run/environment_exwas/run_environment_exwas_batch.R` 改为引用 `35_environment/...`
- 周同步脚本跳过这些拆分目录名，避免再拷回

## 现状
两侧 `Blocks/` 顶层仅保留：`35_environment`  
`pipeline` 28 条 `35_environment/*` 路径 miss=0
