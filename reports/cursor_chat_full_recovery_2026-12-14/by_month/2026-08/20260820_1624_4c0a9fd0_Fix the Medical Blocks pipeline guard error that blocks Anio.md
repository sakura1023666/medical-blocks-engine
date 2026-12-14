# Fix the Medical Blocks pipeline guard error that blocks Anio

- composer_id: `4c0a9fd0-04df-4916-90db-894cd410f4aa`
- time: 2026-08-20 16:24
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/4c0a9fd0-04df-4916-90db-894cd410f4aa/4c0a9fd0-04df-4916-90db-894cd410f4aa.jsonl`

---

## 用户

Fix the Medical Blocks pipeline guard error that blocks AnionGap re-run:

```
Error: 非法 pipeline 扩展: 发现相对基线的多余 block，但缺少 extensions.json。请用 add_block.sh 挂接，勿手改。
```

Context:
- Main repo: /mnt/e/01block/01Block-new-Final
- Study config: /mnt/g/02block_result/21_ovarian cancer/small sample prediction_39780007/config_blood.R
- New block already exists: Blocks/24_ml_dual/07block_ml_assoc_covariate_resolve.R
- Already registered in R/pipeline_runner.R as ml_assoc_covariate_resolve
- Already inserted into configs/ml_dual_shared_overrides.R ml_dual_primary_ml_tail_blocks() AND configs/study_interface/ml_dual_batch_pipelines.R BETWEEN ml_feature_selection_bundle and ml_assoc_bundle

Tasks:
1. Find how pipeline extension guard works (grep 非法 pipeline|extensions.json|add_block.sh)
2. Determine correct fix for a NEW core block that should apply to ALL future ML dual batch projects (prefer updating baseline_pipelines.json / official pipeline defs, not a one-off study extensions.json — unless that's the only allowed path)
3. If add_block.sh exists, use it properly for ml_assoc_covariate_resolve
4. After fix, verify with a dry check if possible, then start AnionGap re-run:

```
export WSLENV=MEDICAL_BLOCKS_ROOT/w
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
unset MEDICAL_BLOCKS_SKIP_WIN_R
STUDY="/mnt/g/02block_result/21_ovarian cancer/small sample prediction_39780007"
LOG="$STUDY/logs/rerun_aniongap_assoc_rule.log"
"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  "E:/01block/01Block-new-Final/run/ml/run_ml_dual_batch.R" \
  --config "G:/02block_result/21_ovarian cancer/small sample prediction_39780007/config_blood.R" \
  --workers 1 --db nhanes --only-index AnionGap --no-skip \
  > "$LOG" 2>&1 &
```

Wait ~90s and confirm log progresses past the guard and ideally mentions assoc covariate rule.

Return: what you changed, whether re-run is progressing, log path, key log lines.

## 助手

先定位 pipeline 扩展守卫的实现与 `add_block.sh` 用法，再按官方挂接方式修基线。
[tool_call: UpdateCurrentStep]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

基线 JSON 未含新 block；正在核对完整错误文案与应同步的 pipeline 定义。
[tool_call: Shell]

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

正在用 R 做 dry-check，确认守卫能通过。
[tool_call: Shell]

## 助手

守卫已通过。正在启动 AnionGap 重跑并等待约 90 秒确认日志。
[tool_call: UpdateCurrentStep]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

批处理已显示 success；正在核对 `AnionGap.log` 是否真正跑过 assoc 协变量铁律。
[tool_call: Shell]

## 助手

[tool_call: UpdateCurrentStep]

## 助手

## 改动

**正确路径：更新官方基线，而不是 `add_block.sh`。**

`add_block.sh` 只写研究目录的 `extensions.json`（单课题挂接）。新 core block 应对齐 `attrition_flowchart` 先例：写入 `configs/study_interface/baseline_pipelines.json`。

已更新 `ml` 下两条主 pipeline：

- `pipeline_regular_primary_ml_batch`：顺序改为  
  `… → ml_vif_train_test → ml_feature_selection_bundle → ml_assoc_covariate_resolve → ml_assoc_bundle → …`  
  （原先把 `ml_assoc_bundle` 放在特征选择之前，且缺 resolve）
- `pipeline_nhanes_batch`：在 FS 与 models 之间插入  
  `ml_assoc_covariate_resolve` + `ml_assoc_bundle`

未改研究区 `extensions.json`；`add_block.sh` 不适用本次场景。

## 验证

- Linux R dry-check：`GUARD_OK`
- AnionGap 重跑：**已跑完**（`status=success`，失败 0）

## 日志

| 文件 | 路径 |
|------|------|
| 批处理 | `/mnt/g/02block_result/21_ovarian cancer/small sample prediction_39780007/logs/rerun_aniongap_assoc_rule.log` |
| Worker | 同目录 `AnionGap.log` |

关键行（`AnionGap.log`）：

```
Blocks (22): … → ml_feature_selection_bundle → ml_assoc_covariate_resolve → ml_assoc_bundle → …
── Block: ml_assoc_covariate_resolve ──
✔ assoc 协变量铁律: Model1=force(Age); Model2=Model1 + UV-sig not in ML (1): GCS
ℹ 单因素显著但已进 ML、故不进 Model2: AnionGap, APSIII, RR
── Block: ml_assoc_bundle ──
ℹ Model1: Age
ℹ Model2: Age, GCS
✔ [1/1] AnionGap 完成 (status=success)
```

无「非法 pipeline 扩展 / extensions.json」报错；守卫已过，铁律块已执行。

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

[tool_call: UpdateCurrentStep]

## 助手

AnionGap 重跑已成功结束。

基线已对齐后守卫通过；worker 日志确认执行了 `ml_assoc_covariate_resolve`：`Model1=Age`，`Model2=Age + GCS`。批处理与 worker 日志分别在研究目录的 `logs/rerun_aniongap_assoc_rule.log` 与 `logs/AnionGap.log`。
