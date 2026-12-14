# Investigate whether Fig6 Training set AUCACC≈1.000 is a calc

- composer_id: `460fbc48-488c-4884-b659-f00b300a57bf`
- time: 2026-11-02 10:45
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/460fbc48-488c-4884-b659-f00b300a57bf/460fbc48-488c-4884-b659-f00b300a57bf.jsonl`

---

## 用户

Investigate whether Fig6 Training set AUC/ACC≈1.000 is a **calculation bug** or true train overfitting for SA-AKI TCF.

## Project
`/mnt/g/02block_result/42_AKI_spesis/multi-algorithm fusion_40295871`
Success: `by_index/【success】ALLVARS`
Script: `scripts/rebuild_wang2025_tcf_figures.py`
MIMIC TCF dir: `MIMIC/step11_ml_tcf_sklearn_rscv/Models/TCF_sklearn/`

## What to check (write /tmp/audit_fig6_train_auc.py and run it)

1. **Load artifacts**
   - train.csv, valid.csv from `_csv/`
   - features.csv, topsis_alpha.csv, minmax_scaler.joblib
   - model_*.joblib for 7 bases + how TCF is fused in script (`_score_tcf_frame` / `_resolve_tcf_train_proba`)
   - Cached `proba_train/TCF.csv` if exists; also `proba_valid/TCF.csv`

2. **Reproduce scores three ways**
   A. Cached train TCF proba vs train y → AUC, ACC@0.5, confusion, proba min/max/mean, n unique proba, histogram of proba by y
   B. Re-predict train with scaler + each base model + α fusion (same as script) → compare to cache max|diff|
   C. valid TCF cached → confirm AUC≈0.747 matches metrics_valid.csv (sanity that scoring path works)

3. **Leak / wrong-label checks**
   - Are train rows identical to valid? overlap of IDs if id column exists
   - Is train y accidentally equal to (proba>=0.5) almost always?
   - Correlation of each base model's train predict_proba with y; any base with train AUC=1?
   - Was SMOTE applied only to train for fitting but are we scoring the **SMOTE-augmented** matrix instead of original train.csv?
   - Does train.csv already contain predictions / outcome leaked into features?
   - Check if `y_tr` used in Fig6 is wrong column or aligned to wrong proba length

4. **Pipeline training code** (engine or Blocks under success or repo `/mnt/e/01block/01Block-new-Final`) for how TCF models were fit: fit on train only? evaluate train?
   Search for ml_tcf_sklearn, SMOTE, topsis in project configs/scripts.

5. **Verdict**
   - If bug: exact root cause + fix recommendation (code change)
   - If not bug: evidence that train memorization is real (e.g. tree depth, train AUC per base ≈1, valid drops to 0.75)

Print a clear evidence table. Do NOT rebuild figures unless you find a clear bug and fix it — if bug found, fix `_resolve_tcf_train_proba` / scoring and rebuild Fig6; if not bug, do not change numbers.

Return: verdict BUG vs REAL_OVERFIT, key numbers, and whether Fig6 should stay as is.

## 助手

先核对 Fig6 训练集约 1.000 是算错还是真过拟合：读重建脚本、TCF 产物，并写审计脚本跑三项复现。
[tool_call: UpdateCurrentStep]
[tool_call: GetDynamicTools]
[tool_call: Shell]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

训练脚本里 SMOTE 只用于拟合，指标只在 valid 上算。接着写审计脚本核对三条打分路径与泄漏检查。
[tool_call: UpdateCurrentStep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]

## 助手

[tool_call: Write]

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: CallDynamicTool]
[tool_call: Shell]

## 助手

模型是 Windows 下 pickle 的，当前环境 numpy 对不上。我换解释器或绕开加载问题再跑审计。
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: StrReplace]
[tool_call: Shell]

## 助手

部分模型用 numpy 2.x 打包，改用训练时的 Windows Anaconda 跑审计。
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: StrReplace]
[tool_call: Shell]

## 助手

结论已明确：真过拟合。再核对训练管线配置，并同步最终审计脚本。
[tool_call: Grep]
[tool_call: Read]
[tool_call: Shell]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Shell]
[tool_call: UpdateCurrentStep]

## 助手

## 裁决：**REAL_OVERFIT**（不是计算 bug）

**Fig6 应保持原样**，未改 `_resolve_tcf_train_proba`、未重画。

审计脚本：`/tmp/audit_fig6_train_auc.py`（用 Windows Anaconda 跑；joblib 为 numpy 2.x 打包，WSL 系统 Python 加载会失败）。

---

### 证据表

| 检查 | 结果 |
|---|---|
| **A** 缓存 `proba_train/TCF.csv` vs train y | AUC **0.9999998**，ACC@0.5 **0.9996**（TN=3059, FP=1, FN=1, TP=1733） |
| **B** scaler+7 基模+α 重算 vs 缓存 | max‖diff‖ **2.0e-14**（完全一致） |
| **C** valid 缓存 TCF | AUC **0.747191** ≡ `metrics_valid.csv`（差 0） |
| train∩valid 完全相同行 | **0** |
| 特征含 y / 预测列？ | **否**（30 特征；y 仅结局列） |
| 是否打在 SMOTE 增广矩阵上？ | **否**（proba n=**4794**=train.csv；SMOTE 后 n=**6120** 只用于拟合） |
| Fig6 `y_tr` 与 proba 长度 | **对齐**（4794） |

### 基模 train → valid（过拟合指纹）

| 模型 | Train AUC | Valid AUC | 关键超参 |
|---|---|---|---|
| RF | **1.000** | 0.725 | max_depth=90, min_samples_leaf=1 |
| GBDT | **1.000** | 0.719 | max_depth=14 |
| XGB | **1.000** | 0.725 | max_depth=40 |
| LGBM | 0.996 | 0.732 | max_depth=30, num_leaves=100 |
| SVM | 0.990 | 0.670 | — |
| DT | 0.857 | 0.635 | max_depth=200（实际树深 15） |
| NB | 0.703 | 0.689 | — |
| **TCF** | **≈1.000** | **0.747** | α 融合 |

Train 上 TCF 概率按 y 几乎完全分离（y=0 均值 0.17；y=1 均值 0.80；错分仅 2 人）。

### 训练管线结论

`python/ml_tcf/train_tcf_bundle.py`：MinMax fit on train → **SMOTE 仅用于拟合** → 基模 RSCV → 只在 **valid** 上写 metrics/proba。Fig6 对 **原始 train.csv** 回推概率，路径正确；≈1.000 是深树记忆训练集的真实现象（与文献公开代码深 `max_depth` 网格一致）。

**不要当 bug 修数**；若正文要解释，可写 Training 近完美分离、Internal≈0.75，属预期过拟合展示，而非泄漏。

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

Fig6 训练集约 1.000 的结论是 **真实过拟合，不是算错**。

缓存与用 scaler+七基模+α 重算几乎完全一致；valid TCF AUC=0.747 与 `metrics_valid.csv` 对齐；无 train/valid 串行、也没有把 SMOTE 增广矩阵当训练集打分。RF/GBDT/XGB 训练 AUC 都到 1，valid 掉到约 0.72——深树记忆训练集。**Fig6 不用改、不用重画。**
