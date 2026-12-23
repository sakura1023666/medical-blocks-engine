# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q4
task_type: literature_decision_tree_reasoning
question: 变量/协变量筛选与建模逻辑是什么？该逻辑是否在分析前预先确定？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Covariates | 基线协变量名单列出人口学、生活方式与共病/用药 | N1,N2 |
| E2 | Methods, Statistical analysis | Model 1 为年龄、性别、婚姻；Model 2 在此基础上加其余基线协变量 | N3,N4 |
| E3 | Methods, Statistical analysis | 对三个基线暴露模型分别评估 VIF | N8 |
| E4 | Results; Supp Table 2 | 基线模型 VIF 报告为低水平范围 | N8,N9 |
| E5 | Methods, Statistical analysis; Fig. 4 | 仅联合指标做 RCS-Cox，结点分位预设 | N6,N7 |
| E6 | Methods; Table 4 | 亚组用乘积交互项；分层变量从其余调整集中剔除 | N5 |
| E7 | Methods, Covariates | 原文未报告 DAG、单因素 P 筛选或 LASSO/逐步回归 | N10 |
| E8 | Limitations | 临床调整可能过度调整或引入 collider 偏倚 | N11 |
| E9 | Methods, Frailty index | 衰弱指数剔除与结局重叠及高血压条目，属暴露构建而非协变量筛选 | N12 |
| E10 | STROBE checklist | 缺失处理部分报告，插补模型细节不完整 | N13 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q4: 协变量与建模逻辑？"]
  N1["入模依据: 预先列出的基线协变量名单"]
  N2["含人口学、生活方式、共病与用药"]
  N3["Model 1: 年龄+性别+婚姻"]
  N4["Model 2: Model1 + 其余基线协变量"]
  N5["交互: 亚组乘积项; 分层变量剔出调整集"]
  N6["非线性: 仅联合指标 RCS-Cox"]
  N7["单指标主模型仍为 per-SD 与三分位"]
  N8["共线性: 基线三模型分别报 VIF"]
  N9["VIF 处于低水平, 未报告剔除协变量"]
  N10["未报告 DAG / 单因素筛选 / 自动选择"]
  N11["限制: 临床调整可能过度调整或 collider"]
  N12["暴露构建剔除重叠条目, 不等于协变量筛选"]
  N13["缺失协变量走插补敏感性, 主分析样本规则另写"]

  N0 -->|leads_to| N1
  N1 -->|supported_by| N2
  N1 -->|leads_to| N3
  N3 -->|leads_to| N4
  N4 -->|leads_to| N5
  N4 -->|leads_to| N6
  N6 -->|leads_to| N7
  N4 -->|leads_to| N8
  N8 -->|supported_by| N9
  N1 -->|limitation| N10
  N4 -->|limitation| N11
  N0 -->|leads_to| N12
  N0 -->|leads_to| N13
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 协变量与建模逻辑 | Q4 | 根节点 | high | |
| N1 | method | 入模依据是预先列出的基线协变量名单 | Methods, Covariates | 名单明确 | high | |
| N2 | evidence | 名单含人口学、生活方式、共病与用药 | Methods | 分组描述 | high | |
| N3 | method | Model 1 调整人口学三项 | Methods | 调整集写明 | high | |
| N4 | method | Model 2 加入其余基线协变量 | Methods | 全调整模型 | high | |
| N5 | method | 亚组用乘积交互，分层变量不重复调整 | Methods | 交互检验 | high | |
| N6 | method | 仅联合指标做 RCS | Methods; Fig. 4 | 形态补充 | high | |
| N7 | method | 单指标主模型仍为连续与三分位 | Table 2 | 未对单指标做 RCS | high | |
| N8 | method | 基线三模型分别评估 VIF | Methods | 共线性筛查 | high | |
| N9 | evidence | VIF 低，未报告因此剔除变量 | Results; Supp Table 2 | 范围报告 | high | |
| N10 | limitation | 原文未报告 DAG、单因素 P 或自动选择 | Methods | 入模路径未写因果图 | medium | 证据不足 |
| N11 | limitation | 临床调整可能过度调整或 collider | Limitations | 原文自认 | high | |
| N12 | claim | 暴露构建剔除不等于协变量筛选 | Methods, FI | 去重叠 | high | |
| N13 | method | 缺失协变量进入插补敏感性 | Methods; Table 6 | 主分析规则另述 | high | |

## 4. Provisional Answer

协变量名单在方法节预先列出，Model 1 与 Model 2 分层调整，未见单因素 P 筛选或自动变量选择。非线性只对联合指标做 RCS；亚组用交互项。共线性用 VIF 检查且未因此删变量。原文没有给出 DAG。作者承认共病与用药调整可能过度调整或引入 collider 偏倚。分析前是否完成全部预设，原文未提供独立统计分析计划，只能依据 Methods 的固定名单判断。

## 5. Uncertainty List

- U1: 协变量是否在看结果前锁定，原文未提供预注册计划。
- U2: 单指标为何不做 RCS，原文未说明。
- U3: landmark 模型是否沿用同一套基线协变量定义，Methods 写的是 baseline covariates。

## 6. Follow-up Questions

1. 若把共病和用药从 Model 2 拿掉，联合指标 HR 是否明显变化？
2. 单指标若补做 RCS，是否同样非线性？
3. 分层变量剔除后，交互 P 是否仍可与主模型调整集对齐？
