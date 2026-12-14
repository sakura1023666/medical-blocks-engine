# 实施 AKI SOSM+WPR 原文复刻计划 Task 5（分层五模型资产 + eICU 冻结外验）。工作区 mnte0

- composer_id: `b415d381-2f7c-4533-9b2d-2c9618bf6c83`
- time: 2026-09-17 20:43
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/b415d381-2f7c-4533-9b2d-2c9618bf6c83/b415d381-2f7c-4533-9b2d-2c9618bf6c83.jsonl`

---

## 用户

实施 AKI SOSM+WPR 原文复刻计划 Task 5（分层五模型资产 + eICU 冻结外验）。工作区 /mnt/e/01block/01Block-new-Final（非 git，不提交）。先读需求 /mnt/e/01block/01Block-new-Final/.superpowers/sdd/task-5-brief.md 与规格 /mnt/e/01block/01Block-new-Final/docs/superpowers/specs/2026-09-17-aki-sosm-wpr-original-paper-replication-design.md（Figure 8/Table S11 定义）。

## 已完成的前置（复用，勿重写、勿修改这些文件）
- Task2 R/ml_stratified_ctx.R：ml_stratum_spec_sofa(cutoff=10)→strata[[1]]$label="SOFA <=10"、[[2]]="SOFA >=11"、name=sofa_le10/sofa_ge11；ml_clone_ctx_for_stratum(parent_ctx,stratum,output_root) 深拷贝+患者ID同步过滤+保留原train/internal split+清stale；ml_stratum_audit。
- Task3 R/prognosis_reference_assoc.R：.reference_event01(x,cfg)、reference_trusted_development(data,checkpoint_path)。
- Task1：pipeline_outcome_as_01 已支持 prognosis；结局显示 Survivor/Non-survivor。

## 引擎既有可复用入口（先读确认签名再用）
- R/ml_dual_dev_ext.R：ml_dual_dev_ext_load_eval(path)→list(tag,env,predtrain,predtest,final)；ml_dual_dev_ext_bake_newdata(train,newdata,feats,scale_type)；ml_dual_dev_ext_predict_new(fit,newdata,ana,ref)；ml_dual_dev_ext_eval_metrics(w,models,dataset,thresh)；ml_dual_dev_ext_youden_from_train；ml_dual_dev_ext_logloss。
- Blocks/24_ml_dual/08block_ml_eval_external.R：现有外验块，但它①全局单套模型②硬编码 pri_slot=dual_db_slot_path_name(config,"nhanes")（发病槽名）。分层复刻不能用它，需新模块，但可复用其度量逻辑。
- 五模型训练块：Blocks/22_ml_models/08block_ml_logistic.R、01block_ml_dt.R、02block_ml_rf.R、03block_ml_xgboost.R、09block_ml_lightgbm.R；路由 Blocks/24_ml_dual/03block_ml_models_bundle.R，config$ml_models$methods=c("logistic","dt","rf","xgboost","lightgbm")。产出 Models/evalresult_<tag>.RData（final_/predtrain_/predtest_/eval_ 对象）。
- Boruta：Blocks/19_feature_selection/02block_feature_selection_boruta.R，结果 ctx$results$feature_selection_final。

## 本任务核心要求（TDD，先写失败测试再实现）
新建 R/ml_frozen_model_bundle.R + 三个测试文件（tests/test_ml_frozen_model_bundle.R、test_ml_external_stratum_inheritance.R、test_ml_factor_schema_external.R）。实现接口：
1. ml_fit_stratum_bundle(ctx, stratum_key, methods) —— 在给定 SOFA 层的 train 子集上跑 Boruta+五模型，保留原 train/internal 划分（不重新 split）。每层独立特征集。
2. ml_save_frozen_bundle(bundle, path) / ml_load_frozen_bundle(path) —— 落盘 manifest 必须含：stratum 定义与 SOFA 切点、原始特征顺序、训练因子水平、recipe/baked 列顺序、每个 fitted 模型、结局 ref/event 标签、Youden 训练阈值、R 版本+关键包版本、文件内容校验和（用 saveRDS+tools::md5sum，对齐 Task3 provenance 思路，跨会话可验证）。
3. ml_predict_external_bundle(bundle, newdata) —— eICU 对应层只加载同名主库资产预测；缺特征硬失败（列出缺失列）；未见因子水平进入显式审计表（记录 level→NA 计数），不得静默改数值。
4. 分层资产目录：model_assets/{overall,sofa_le10,sofa_ge11}/{feature_manifest.rds, model_<tag>.rds, manifest.json}。禁止递归扫描全部 evalresult 猜层别。

## 测试断言（fixture 小数据，set.seed，Survivor/Non-survivor factor 结局）
- 每层五模型对象、特征顺序、recipe、因子水平、阈值、版本均落盘且 load 后一致。
- saveRDS→load 往返预测逐元素一致（predict 概率 all.equal）。
- eICU sofa_le10 只能载入 sofa_le10 资产；跨层请求报错。
- 缺特征硬失败；未知因子水平产生审计行而非静默。
- 篡改 manifest 校验和 → load 拒绝。

## 真实数据冒烟（可选，控制规模）
真实分层五模型+2层Boruta 很慢。以 fixture TDD 为验收主线；真实冒烟允许只做「单方法(logistic)+单层(sofa_le10)」从真实 MIMIC_IV checkpoint train 训练→序列化→eICU 对应层加载预测→往返一致，证明链路通即可，完整训练留 Task 8。真实 checkpoint 只读：checkpoints/by_index/SOSM+WPR/{MIMIC_IV,eICU}/*.rds（ctx$data$train/imputed，ctx$config$project$database 标库身份）。禁止写回原目录。

## 约束
- 不修改 Task1-4 文件、不修改 Blocks/22/24 现有块（可 source 复用其函数）。
- 结局显示 Survivor/Non-survivor；禁止 90 天；小数位 3/3/2/4。
- 详细报告写 /mnt/e/01block/01Block-new-Final/.superpowers/sdd/task-5-report.md（RED/GREEN、接口、真实冒烟、自审、风险）。
- 最终回复只给：状态、修改摘要、测试摘要、真实冒烟摘要、concerns。

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: Read]

## 助手

[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Glob]

## 助手

[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]
[tool_call: Read]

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

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: AwaitShell]

## 助手

[tool_call: Read]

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

[tool_call: Shell]
[tool_call: Shell]

## 助手

[tool_call: Grep]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]
[tool_call: Grep]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]

## 助手

[tool_call: TodoWrite]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

TDD 先写失败测试。
[tool_call: Write]

## 助手

[tool_call: Write]

## 助手

[tool_call: Write]

## 助手

[tool_call: Shell]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

RED 已确认（模块不存在）。现在实现 `R/ml_frozen_model_bundle.R`。
[tool_call: Write]

## 助手

[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

现在更新测试 fixture（RF 需要 ≥10 特征列），并修正 standalone 检查。
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

xgboost 往返预测报 blank externalptr。先最小化定位：
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

`saveRDS(version=2)` 是 xgboost externalptr 丢失的元凶，默认 version=3 正常。验证：
[tool_call: Shell]

## 助手

recipes/xgboost 对象在 `saveRDS(version=2)` 下损坏。改用默认序列化版本：
[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

第 1 个测试 GREEN。跑另两个：
[tool_call: Shell]

## 助手

测试断言本身写错了（fit 成功返回 bundle 而非 "ran"）。修正：
[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

审计未触发，直接调试 unseen 检测路径：
[tool_call: Shell]

## 助手

找到根因：`coerce_col` 内对 `audit_rows` 的赋值只改了局部副本。修复：
[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

Task 1–3 回归全绿。现在做真实数据冒烟（logistic + sofa_le10，MIMIC→eICU）：
[tool_call: Write]

## 助手

[tool_call: Shell]

## 助手

冒烟通过。检查工作区无残留、确认资产结构，然后核对回归测试。
[tool_call: Shell]

## 助手

全部通过。写详细报告：
[tool_call: TodoWrite]
[tool_call: Write]

## 助手

[tool_call: TodoWrite]
[tool_call: UpdateCurrentStep]

## 助手

## 状态
DONE。TDD 验收主线（fixture 三测试）全绿 + 真实数据冒烟 SMOKE_OK；报告见 `.superpowers/sdd/task-5-report.md`（覆盖了旧课题同名报告，已在文首注明）。未提交 git。

## 修改摘要
- 新增 `R/ml_frozen_model_bundle.R`：
  - `ml_fit_stratum_bundle(ctx, stratum_key, methods)` — overall/sofa_le10/sofa_ge11 层内经 Task2 克隆（保留原 train/internal split、ID 同步过滤、清 stale），每层独立 Boruta 特征集（source 复用引擎块），五模型 source 复用 Blocks/22 块；非 MIMIC 库身份拒绝训练；任一模型失败整体硬失败；RF 网格需 ≥10 列时在本层候选域内补齐。
  - `ml_save_frozen_bundle` / `ml_load_frozen_bundle` — `model_assets/<key>/{feature_manifest.rds, model_<tag>.rds, manifest.json}`；manifest 含 stratum 定义与 SOFA 切点、特征顺序、训练因子水平、recipe/baked 列序、Youden 训练阈值（事件轴+ref 轴）、Survivor/Non-survivor 标签、R/包版本、逐文件 `saveRDS+tools::md5sum` 校验和；load 先全量复验（篡改 manifest 或 payload 均拒绝）。
  - `ml_predict_external_bundle` — 纯预测路径（provenance 记 `no_refit/no_boruta=TRUE`）；`stratum` 与资产层名不符 → 跨层硬失败；缺特征列出全部缺失列硬失败；未见因子水平强制回训练水平并产审计行 `column/level/n_rows/action="level->NA"`；训练数值列遇非数值文本硬失败（不静默改数值）。
  - 辅助：`ml_resolve_stratum_asset`（按层名精确定位，禁递归扫 evalresult）、扫描护栏函数、`ml_frozen_external_metrics`（复用 dev_ext 七指标+冻结阈值口径）、`ml_frozen_bind_performance`（Table S11 train/internal/external 长表）。
- 新增 `tests/test_ml_frozen_model_bundle.R`、`test_ml_external_stratum_inheritance.R`、`test_ml_factor_schema_external.R`；`.superpowers/sdd/smoke_task5_real.R`（只读 checkpoint）。未改 Task1–4 与 Blocks/22/24 任何文件。

## 测试摘要
RED（模块不存在即报错）→ GREEN：三测试全 OK。过程中测试抓到 3 个真 bug 并修复：saveRDS version=2 损坏 xgboost/recipes externalptr（往返 `blank externalptr`）→ 用默认 RDS 版本；小层 Youden 阈值 ±Inf → `.ml_finite_youden` 回 0.5；审计表闭包漏 `<<-` 导致「静默丢审计」→ 修复。断言覆盖五模型/顺序/recipe/因子水平/阈值/版本落盘一致、往返概率 `all.equal`（单读 model_rds 复算 1e-12）、跨层拒绝、缺特征、未知水平审计、篡改校验和双向拒绝。Task1–3 回归（stratified_ctx / reference_assoc / outcome_display / landmark_ph）全绿。

## 真实冒烟摘要
只读 MIMIC `step17_ml_models_bundle.rds` + eICU `step16_ml_eval_external.rds`，logistic×sofa_le10（约 340s）：层 train n=11308，Boruta 入选 23 特征；eICU 对应层 n=9337 冻结预测，审计 0 行，内存/落盘/重读三路预测逐元素一致；跨层请求报错；Table S11 长表 35 行，AUC train/internal/external = 0.809/0.806/0.774。原 checkpoint 未写回，全部产物在 `staging/task5/`。

## Concerns
1. Boruta 选中了 `SOFA` 本身（层内可估无泄漏，但原文 Figure 8 若不欲分层变量入模，Task 8 全量前应加入排除名单）。
2. 资产 payload 必须 RDS v3（v2 损坏 externalptr）；跨大版本 R 环境读取需以 manifest 中版本记录审计。
3. 本库未装 bonsai（lightgbm 引擎）已补装；部署机（5006/34）同步时需确认。
4. Youden 阈值以事件轴为出表口径，ref 轴仅对账用，Task 8 勿混用。

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed).

## 助手

该后台任务是我早期发起的 checkpoint 位置搜索，其结果当时已直接读取并用于后续工作（真实 checkpoint 实际位于 `/mnt/g/DockerHome/5003/.../SOSM+WPR`，工作区内仅有 task4 派生副本），无需任何跟进操作。Task 5 交付状态不变：三测试全绿、真实冒烟 SMOKE_OK、报告已落盘 `.superpowers/sdd/task-5-report.md`。
