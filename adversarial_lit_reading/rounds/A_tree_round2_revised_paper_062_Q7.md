# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q7
task_type: literature_decision_tree_reasoning
question: 局限有哪些？是否被合理讨论，是否影响主要结论的方向？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q7.md + B_attack_tree_paper_062_Q7.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q7.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q7.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Limitations | 残余混杂、反向因果、数据可得性选择 | N1,N2,N3 |
| E2 | Limitations | landmark 适用人群受限；不同基线状态被平均 | N4,N5 |
| E3 | Limitations | 过度调整或 collider；跨波确认与就医 | N6,N7 |
| E4 | Limitations | 区间删失；首次检出限制 PH 评估 | N8,N8b |
| E5 | Limitations | 竞争死亡不可评估；删失可能信息性 | N9 |
| E6 | Limitations | 两波累积粗糙；聚类 exploratory；ROC 泄露 | N10,N11,N12 |
| E7 | Limitations | 乘积非交互；多重探索比较 | N13 |
| E8 | Table 6 | 排除早期事件与加实验室协变量后，累积估计接近主分析 | N14a |
| E9 | Table 6; Discussion | 插补后累积联合指标点估计低于主分析 | N14b |
| E10 | Supp Table 4 | 摘要与表不一致、切点未报、失访原因未分离、偏倚未量化 | N17 |
| E11 | Conclusions; Discussion | 结论限定在本队列；独立验证列为未来工作 | N15,N18 |
| E12 | Conclusions | 结论保持关联表述 | N15 |

## 2. Revised Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q7: 局限与结论可信度？"]
  N1["残余混杂"]
  N2["反向因果"]
  N3["数据可得性选择偏倚"]
  N4["landmark 选择受限"]
  N5["不同基线状态被平均"]
  N6["过度调整或 collider"]
  N7["结局测量误差"]
  N8["区间删失"]
  N8b["首次检出限制 PH 评估"]
  N9["竞争死亡不可评估; 删失可能信息性"]
  N10["两波累积粗糙"]
  N11["聚类 exploratory 与稀疏事件"]
  N12["描述与 ROC 信息泄露; 作者要求时域/校准/外验"]
  N13["乘积非交互; 多重探索"]
  N14a["排除早期事件与加协变量后累积估计接近主分析"]
  N14b["插补后累积点估计明显低于主分析"]
  N15["结论保持关联表述, 并限定本队列"]
  N16["局限主要限制因果、预测与报告可信度"]
  N17["报告完整性不足: 摘要不一致、切点与失访未写清"]
  N18["外部效度: 独立验证列为未来工作"]

  N0 -->|leads_to| N1
  N0 -->|leads_to| N2
  N0 -->|leads_to| N3
  N0 -->|leads_to| N4
  N0 -->|leads_to| N5
  N0 -->|leads_to| N6
  N0 -->|leads_to| N7
  N0 -->|leads_to| N8
  N0 -->|leads_to| N8b
  N0 -->|leads_to| N9
  N0 -->|leads_to| N10
  N0 -->|leads_to| N11
  N0 -->|leads_to| N12
  N0 -->|leads_to| N13
  N0 -->|leads_to| N17
  N1 -->|leads_to| N14a
  N2 -->|leads_to| N14a
  N6 -->|related| N14a
  N1 -->|limitation| N14b
  N14a -->|partial_support| N15
  N14b -->|limitation| N15
  N15 -->|leads_to| N16
  N12 -->|limitation| N16
  N9 -->|limitation| N16
  N11 -->|limitation| N16
  N13 -->|limitation| N16
  N17 -->|limitation| N16
  N18 -->|limitation| N16
  N0 -->|leads_to| N18
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 局限与结论可信度 | Q7 | 根节点 | high | |
| N1 | limitation | 残余混杂 | Limitations | 观察性 | high | |
| N2 | limitation | 反向因果 | Limitations | 病程可先于测量 | high | |
| N3 | limitation | 数据可得性选择 | Limitations | 暴露完整者入队 | high | |
| N4 | limitation | landmark 适用人群受限 | Limitations | 配对且未发病 | high | |
| N5 | limitation | 不同基线状态被平均 | Limitations | 原文 average over | high | |
| N6 | limitation | 过度调整或 collider | Limitations | 共病与用药 | high | |
| N7 | limitation | 结局测量误差 | Limitations | 跨波确认 | high | |
| N8 | limitation | 区间删失 | Limitations | 访谈间隔 | high | |
| N8b | limitation | 首次检出限制 PH 评估 | Limitations | 原文自认 | high | |
| N9 | limitation | 竞争死亡不可评估 | Limitations | 删失可能信息性 | high | |
| N10 | limitation | 两波累积粗糙 | Limitations | Wave3 可能含病程 | high | |
| N11 | limitation | 聚类 exploratory | Limitations | 精度限制 | high | |
| N12 | limitation | ROC 泄露，作者给出修复门槛 | Limitations | 时域、校准、外验 | high | |
| N13 | limitation | 乘积非交互；多重探索 | Limitations | 解释受限 | high | |
| N14a | method | 部分敏感性下累积估计接近主分析 | Table 6 分析 6–7 | 不是插补 | high | |
| N14b | limitation | 插补后累积点估计低于主分析 | Table 6; Discussion | 效应量敏感 | high | |
| N15 | claim | 结论保持关联并限定本队列 | Conclusions | associated with | high | |
| N16 | claim | 局限限制因果、预测与报告可信度 | 综合 | 外推部分为推理 | medium | 逻辑跳跃 |
| N17 | limitation | 报告完整性不足 | Supp Table 4 | 多项 partly/not reported | high | |
| N18 | limitation | 独立验证列为未来工作 | Discussion | 外部效度未完成 | high | |

## 4. Final Answer Based on Revised Tree

作者讨论了混杂、反向因果、选择、测量、删失、竞争风险、聚类和判别泄露。排除早期事件与增加实验室协变量后，累积估计接近主分析；但插补后累积联合指标点估计明显低于主分析，这说明效应量对缺失处理敏感，不能只写成中性缓解。补充材料自查还承认摘要与表不一致、切点与失访原因未写清、偏倚未量化。结论保持关联并限定本队列。这些局限主要限制因果、预测和报告可信度；是否动摇关联方向，原文没有给出足以覆盖外部人群的证据，后一句属于基于验证缺口的推理。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| A1/M2 | accepted | N14 拆成 14a/14b | 插补后点估计下降 |
| A1 证据细节 | rejected in part | 不采用“分析 6–7 累积 HR 为 1.31”的说法 | Table 6 显示 6–7 为 1.50，1.31 属于插补 |
| A2/M4 | accepted | 外部效度标为推理并引用未来验证句 | 避免把外推写成原文 |
| A3 | accepted | N12 补修复门槛 | Limitations 末段 |
| A4/M3 | accepted | 新增 N8b | PH 评估受限 |
| B1–B3 | accepted | 改边并补连接 | 推理强度 |
| M1 | accepted | 新增 N17 | STROBE 自查 |

## 6. Remaining Uncertainty

- 插补后点估计下降的机制原文未解释。
- 信息性删失的方向未量化。
- 摘要与表不一致的具体条目未逐项列出。
