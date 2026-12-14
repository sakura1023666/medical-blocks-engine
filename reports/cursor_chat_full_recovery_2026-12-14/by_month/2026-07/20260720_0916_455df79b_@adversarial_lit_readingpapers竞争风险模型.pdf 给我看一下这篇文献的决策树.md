# @adversarial_lit_readingpapers竞争风险模型.pdf 给我看一下这篇文献的决策树

- composer_id: `455df79b-050c-4947-b245-cb932a536162`
- time: 2026-07-20 09:16
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/455df79b-050c-4947-b245-cb932a536162/455df79b-050c-4947-b245-cb932a536162.jsonl`

---

## 用户

@adversarial_lit_reading/papers/竞争风险模型.pdf 给我看一下这篇文献的决策树

## 助手

先按对抗式文献阅读流程处理：我会查这篇论文是否已有决策树产出，并核对相关材料。
[tool_call: Read]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Grep]

## 助手

这篇对应 `paper_018`；我先核对已有决策树与 chunk，再把结果展示给你。
[tool_call: Read]
[tool_call: Read]
[tool_call: Glob]
[tool_call: Read]
[tool_call: Read]

## 助手

这篇（Lai 2025 *Cardiovasc Diabetol*，`paper_018`）已有流水线决策树；对抗式文献阅读的证据绑定树尚未跑过。

来源：[`Decisiontree/decision_tree_competing_risk_chf.md`](Decisiontree/decision_tree_competing_risk_chf.md)（配置 B22）

```mermaid
flowchart TD
  Q["研究问题\nTyG 轨迹与 WHF/死亡竞争风险？"]
  D1["data_clean"]
  T1["competing_tyg_compute"]
  L1["competing_lmm_trajectory"]
  V1["competing_lasso_screen"]
  RF["competing_rf_screen\n随机森林筛选"]
  F1["competing_finegray"]
  MX["competing_mixed_cox\n混合效应 Cox"]
  M123["competing_models_123\nModel 1/2/3 分层协变量"]
  ST["competing_stratified\n分层分析"]
  R1["competing_rcs"]
  C1["competing_cif_plot"]
  CS["competing_cox_sensitivity\n标准 Cox 敏感性"]
  PH["competing_ph_calibration\nPH + 校准"]
  Q --> D1 --> T1 --> L1 --> V1 --> RF --> F1 --> MX --> M123 --> ST --> R1 --> C1 --> CS --> PH
```

**Block 映射**

| Step | Block | 说明 |
|------|-------|------|
| 01 | `competing_tyg_compute` | TyG 计算 |
| 02 | `competing_lmm_trajectory` | 纵向 LMM 轨迹 |
| 03 | `competing_finegray` | Fine-Gray 竞争风险 |
| 04 | `competing_lasso_screen` | LASSO 变量筛选 |
| 05 | `competing_rcs` | 限制性立方样条 |
| 06 | `competing_cif_plot` | 累计发生率 CIF |
| 07 | `competing_mixed_cox` | 混合效应 Cox |
| 08 | `competing_rf_screen` | 随机森林筛选 |
| 09 | `competing_models_123` | Model 1/2/3 |
| 10 | `competing_stratified` | 分层分析 |
| 11 | `competing_cox_sensitivity` | 标准 Cox 敏感性 |
| 12 | `competing_ph_calibration` | PH 检验与校准 |

文献核心链路：基线 TyG 四分位 + LMM 轨迹 → 竞争风险 Cox / 混合效应 Cox → CIF；结局为 WHF，死亡为竞争事件。

若要跑对抗式证据绑定决策树（AI-A 建树 → GLM 攻击 → 修正 → Judge JSONL），可以说一下问题编号（如 Q1）。

## 用户

我的tab系列的算法有用到api吗，应该去哪里查看

## 助手

先在仓库里搜 tab 系列算法与 API 调用痕迹，再告诉你该看哪些位置。
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Grep]

## 助手

更像是 TabPFN/TabNet 这类 tabular 模型；正在精确搜它们的实现与 API 依赖。
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Glob]

## 助手

[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

**有条件会用到 API。** Tab 系列（TabPFN / TabPFNv2 / RealTabPFN-2.5 / TablCL_v2）默认是 `excel` 导入，不调 API；只有 `reticulate` 模式才会碰 Prior Labs 鉴权。

### 结论

| 模式 | 是否用 API | 说明 |
|------|------------|------|
| `mode = "excel"`（默认） | 否 | 只读外部算好的 xlsx |
| `mode = "reticulate"`（TabPFN 三兄弟） | 是（Prior Labs token） | 本地跑 `tabpfn` Python 包，用 JWT 鉴权/拉权重 |
| `mode = "reticulate"`（TablCL_v2） | 基本否 | 本地 TabICL，代码里未见 `TABPFN_*` |

Token 环境变量：`TABPFN_TOKEN` 或 `TABPFN_API_KEY`。

### 去哪看

1. **R 入口（模式 + token）**  
   - `Blocks/22_ml_models/13block_ml_tabpfn.R`  
   - `Blocks/22_ml_models/14block_ml_tabpfnv2.R`  
   - `Blocks/22_ml_models/15block_ml_realtabpfn_2_5.R`  
   - `Blocks/22_ml_models/16block_ml_tablcl_v2.R`  
   搜 `mode`、`TABPFN_TOKEN`、`reticulate`。

2. **Python 实际推理**  
   - `python/block_tabpfn_ml_export.py`（token bootstrap、`export_tabpfn_excel`）  
   - `python/requirements-tabpfn.txt`

3. **你当前 study 实际开了哪种**  
   看对应 config 里 `ml_models` / `ml_tabpfn*` 的 `mode`，以及 `tabpfn_reticulate`（示例：`configs/psoriasis/config11.R` 约 1000 行）。

4. **流水线注册**  
   `R/pipeline_runner.R` 里的 `ml_tabpfn` / `ml_tabpfnv2` / `ml_realtabpfn_2_5`。

快速自检：当前 config 若是 `mode = "excel"`，跑 pipeline 时不需要配 API；只有改成 `reticulate` 才需要设 `TABPFN_TOKEN`。

## 用户

zhe'xie'wen'zhang·

## 助手

你这条像是拼音「这些文章」。先按文献列表理解，把仓库里已登记的论文列出来：
[tool_call: Read]
[tool_call: Glob]

## 助手

你打的应该是「这些文章」。仓库里对抗式阅读登记的文献在 `adversarial_lit_reading/papers/index.md`，共 20 篇（paper_001–020）：

| ID | 简称 |
|----|------|
| 001–005 | TyG-卒中 MR、基因网络、CMI-死亡、心搏骤停亚型、CMI-抑郁 |
| 006–007 | CDC Wonder、mmc7 |
| 008–011 | 交叉滞后、人工智能、共病贝叶斯、动态因果 |
| 012–016 | 单个环境毒物、双库发病 MR、复杂网络、多模态、多病叠加 |
| 017–020 | 无监督聚类、**竞争风险模型**、轨迹发病、轨迹预后 |

你上次看过的是 **paper_018 竞争风险模型**。

想对「这些文章」做什么？例如：列 PDF、看某篇决策树、还是对某篇跑对抗阅读？说一下 paper_id 或题目即可。
