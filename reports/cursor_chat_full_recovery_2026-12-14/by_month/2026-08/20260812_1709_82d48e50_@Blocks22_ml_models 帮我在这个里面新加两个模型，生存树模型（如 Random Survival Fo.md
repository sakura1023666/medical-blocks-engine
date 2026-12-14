# @Blocks22_ml_models 帮我在这个里面新加两个模型，生存树模型（如 Random Survival Fo

- composer_id: `82d48e50-d281-4f29-9469-2512ea448ae3`
- time: 2026-08-12 17:09
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/82d48e50-d281-4f29-9469-2512ea448ae3/82d48e50-d281-4f29-9469-2512ea448ae3.jsonl`

---

## 用户

@Blocks/22_ml_models 帮我在这个里面新加两个模型，生存树模型（如 Random Survival Forest, RSF）或集成梯度提升生存树（XGBSurv）。

## 助手

先查看 `Blocks/22_ml_models` 的现有结构与模型注册方式，再按同样模式加入 RSF 和 XGBSurv。

[REDACTED]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Glob]

## 助手

正在实现共享生存 ML 辅助函数，并添加 RSF 与 XGBSurv 两个 block。

[REDACTED]
[tool_call: Write]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Write]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

已在 `Blocks/22_ml_models` 中新增两个**预后专用**生存树模型 block，并完成流水线注册与目录同步。

## 新增 Block

| register_block | 文件 | 算法 |
|---|---|---|
| `ml_rsf` | `Blocks/22_ml_models/18block_ml_rsf.R` | Random Survival Forest（`randomForestSRC::rfsrc`） |
| `ml_xgbsurv` | `Blocks/22_ml_models/19block_ml_xgbsurv.R` | XGBoost 生存 Cox（`objective = "survival:cox"`，即 XGBSurv） |

共用辅助函数：`R/ml_survival_model_helpers.R`（数据准备、C-index 评估、结果保存）。

## 行为说明

- **仅 `study_type = "prognosis"` 时运行**；发病/预测流水线会自动跳过并提示
- 需要 `config$survival$time_var` 与 `config$survival$event_var`
- 前置：`train_validation` +（可选）`feature_selection`
- 主指标：**C-index**；同时输出 roc_auc / sens / spec 以兼容 `performance_ml` 与 `ml_aggregate`
- 超参网格 CV 调参，结果写入 `Models/evalresult_rsf.RData` / `evalresult_xgbsurv.RData`

## 配置示例

```r
ml_rsf = list(
  enable = TRUE,
  cv_folds = 5,
  rsf_ntree_grid = c(500, 1000),
  rsf_nodesize_grid = c(3, 15)
),

ml_xgbsurv = list(
  enable = TRUE,
  cv_folds = 5,
  xgb_max_depth_grid = c(2, 4),
  xgb_eta_grid = c(0.03, 0.1),
  xgb_nrounds = 300
),

# 在 ml_models$methods 中启用
ml_models = list(
  methods = c("rsf", "xgbsurv", "xgboost", "rf")  # 按需组合
)
```

## 依赖包

- RSF：`randomForestSRC`
- XGBSurv：`xgboost`（项目已有）
- 评估：`survival`；可选 `pROC`（Youden 阈值 / AUC）

## 同步更新

- `R/pipeline_runner.R` — block 源文件映射
- `Blocks/24_ml_dual/03block_ml_models_bundle.R` — 纳入 bundle
- `Blocks/22_ml_models/17block_ml_aggregate.R` — 最优模型优先按 C-index 选取
- `Blocks/23_ml_performance/01block_performance_ml.R` — 显示名 RSF / XGBSurv
- `docs/Blocks_catalog.md` — 已重生成（409 blocks）

**注意**：默认 `ml_dual_default_ml_methods()` 未包含 `rsf` / `xgbsurv`（避免发病流水线误跑）；预后 ML 研究请在 config 的 `ml_models$methods` 中显式加入 `"rsf"` 和/或 `"xgbsurv"`。

[REDACTED]
