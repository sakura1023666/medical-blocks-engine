# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q5
task_type: literature_decision_tree_reasoning
question: 该分析依赖哪些参数假设？是否满足？复杂抽样/加权设计是否正确使用？缺失如何处理？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Statistical analysis | 主模型为 Cox 比例风险 | N1 |
| E2 | Limitations | 首次检出作为事件日期，限制了潜在风险与比例风险假设的评估 | N2,N3 |
| E3 | Methods, CMM outcome | 发病时间取首次记录访谈时点，属区间删失 | N4 |
| E4 | Methods, K-means | 候选 1–10 类，肘部目视保留 3 类，exploratory | N5 |
| E5 | Methods, Statistical analysis | 连续变量用图形与 Shapiro–Wilk 判断描述统计 | N6 |
| E6 | Methods, Statistical analysis; Supp Table 2 | VIF 检查共线性 | N7 |
| E7 | Methods, Study design | 队列来自多阶段概率抽样 | N8 |
| E8 | Methods, Statistical analysis | 原文未报告抽样权重、PSU 或分层的 survey 估计 | N9 |
| E9 | Methods; Table 6 | 协变量缺失用链式方程插补 5 套，Rubin 合并作为敏感性 | N10,N11 |
| E10 | STROBE checklist | 插补模型细节不完整；主分析缺失如何进入队列未完全写清 | N12 |
| E11 | Methods, Study design | 暴露缺失者被排除出对应分析队列 | N13 |
| E12 | Methods, ROC | 判别分析用同样本阈值，不是训练/验证划分 | N14 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q5: 假设、加权与缺失？"]
  N1["主模型依赖 Cox 比例风险"]
  N2["原文未报告 PH 检验表"]
  N3["限制自认: 首次检出限制 PH 评估"]
  N4["事件时间为区间删失的首次检出"]
  N5["聚类: 肘部目视定类, 无轮廓系数"]
  N6["描述统计依赖分布判断"]
  N7["共线性假设: VIF 可接受"]
  N8["设计: 多阶段概率抽样"]
  N9["分析未报告抽样权重/PSU/分层"]
  N10["缺失: 协变量 MICE 5 套"]
  N11["Rubin 合并作为敏感性而非主推断"]
  N12["插补预测矩阵细节不完整"]
  N13["暴露缺失者排除出队列"]
  N14["ROC 同样本阈值, 无训练验证划分"]
  N15["假设不满足时的备选模型原文未给出"]

  N0 -->|leads_to| N1
  N1 -->|limitation| N2
  N2 -->|supported_by| N3
  N1 -->|limitation| N4
  N0 -->|leads_to| N5
  N0 -->|leads_to| N6
  N0 -->|leads_to| N7
  N0 -->|leads_to| N8
  N8 -->|limitation| N9
  N0 -->|leads_to| N10
  N10 -->|leads_to| N11
  N10 -->|limitation| N12
  N0 -->|leads_to| N13
  N0 -->|leads_to| N14
  N2 -->|leads_to| N15
  N5 -->|leads_to| N15
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 假设、加权与缺失 | Q5 | 根节点 | high | |
| N1 | method | 主模型依赖比例风险 | Methods | Cox HR | high | |
| N2 | limitation | 原文未报告比例风险检验 | Methods; Limitations | 无 Schoenfeld 表 | medium | 证据不足 |
| N3 | limitation | 首次检出限制 PH 评估 | Limitations | 原文自认 | high | |
| N4 | limitation | 事件时间为区间删失 | Methods; Limitations | 首次访谈记录 | high | |
| N5 | method | 聚类类数由肘部目视决定 | Methods, K-means | exploratory | high | |
| N6 | method | 描述统计依赖分布判断 | Methods | Shapiro–Wilk | high | |
| N7 | method | VIF 用于共线性 | Methods; Supp Table 2 | 低范围 | high | |
| N8 | evidence | 设计为多阶段概率抽样 | Methods | 抽样框架 | high | |
| N9 | limitation | 原文未报告权重、PSU、分层估计 | Methods, Statistical analysis | 未提 survey | medium | 证据不足 |
| N10 | method | 协变量缺失做 5 套插补 | Methods; Table 6 | MICE | high | |
| N11 | method | Rubin 合并放在敏感性 | Table 6 | 主文仍是完整或可用样本模型 | high | |
| N12 | limitation | 插补细节不完整 | STROBE | 原文自认 partly reported | high | |
| N13 | method | 暴露缺失者排除 | Methods, Study design | 队列构建 | high | |
| N14 | limitation | ROC 无训练验证划分 | Methods, ROC | 同样本阈值 | high | |
| N15 | uncertainty | 假设不通过时无备选模型 | Methods | 原文未给出 PH 失败后的替代 | high | 证据不足 |

## 4. Provisional Answer

主推断依赖 Cox 比例风险，但事件时间取首次检出访谈，原文承认这限制了比例风险评估，且未报告检验表。聚类类数来自肘部目视。设计是多阶段抽样，但分析未报告权重、PSU 或分层。协变量缺失用 5 套插补并 Rubin 合并，作为敏感性；暴露缺失者在建队时排除。插补预测矩阵未写全。ROC 用同样本阈值，没有训练验证划分。假设失败后的备选模型原文未给出。

## 5. Uncertainty List

- U1: 主分析是否完全病例，Methods 未把完整病例规则写成一句独立定义。
- U2: 未加权估计对全国外推的影响未被讨论。
- U3: PH 是否在数据中成立，原文未给出检验结果。

## 6. Follow-up Questions

1. 若 Schoenfeld 检验拒绝比例风险，联合指标方向是否仍稳定？
2. 若加入抽样权重，HR 与 CI 会如何变化？
3. 插补模型是否纳入结局与随访时间？
