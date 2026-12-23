# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q2
task_type: literature_decision_tree_reasoning
question: 如何处理多亚型/多终点/多层暴露？是否会因多重比较膨胀 I 类错误？是否对相关终点做了主成分/复合终点聚合？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q2.md + B_attack_tree_paper_062_Q2.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q2.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q2.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, CMM outcome | 主终点为复合事件 | N1,N2 |
| E2 | Supp Table 3 | 组分负担有报告；疾病组合计数为 NA | N3,N15 |
| E3 | Methods; Table 2–3 | 三个暴露指数并行 | N4 |
| E4 | Methods, Statistical analysis | 连续/三分位/剖面编码 | N5 |
| E5 | Fig. 1 | 两套时间原点 | N6 |
| E6 | Methods | 双侧名义 P；未报告校正方法 | N7,N8 |
| E7 | Results, Subgroup; Methods, ROC; Methods, K-means | 亚组、判别、聚类均标 exploratory | N9,N10,N16 |
| E8 | Table 6 | 敏感性主要围绕联合指标 | N11 |
| E9 | Limitations | 多重探索比较、同样本阈值、删失限制解释；判别分析可用事件后暴露 | N10,N12 |
| E10 | Methods, Combined measure; Limitations | 乘积是暴露聚合；不能证明生物学交互 | N13 |
| E11 | Methods, Frailty index; Supp Table 1 | 衰弱指数剔除与结局定义重叠的组分 | N17 |
| E12 | Table 4 | 多个亚组交互给出名义 P | N14 |

## 2. Revised Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q2: 多层暴露与复合终点如何处理？"]
  N1["主终点: 单一复合事件"]
  N2["组分用于定义复合终点"]
  N3["补充表给组分负担; 组合计数未报告"]
  N15["未对组分分别建模"]
  N4["多个暴露指数并行"]
  N5["每指数再分连续/分位/剖面编码"]
  N6["两套时间原点重复报告"]
  N7["报告双侧名义 P"]
  N8["未报告多重比较校正方法"]
  N9["亚组标 exploratory"]
  N10["判别分析标 exploratory; 原文自认可夸大区分度"]
  N11["敏感性主要围绕联合指标"]
  N12["限制: 多重探索比较限制解释"]
  N13["乘积是暴露聚合, 不是终点主成分"]
  N14["推断风险: 多层检验增加名义显著机会"]
  N16["exploratory 标签是定性而非定量多重性处理"]
  N17["暴露构建剔除与结局重叠的组分"]

  N0 -->|leads_to| N1
  N1 -->|because| N2
  N2 -->|supported_by| N3
  N2 -->|leads_to| N15
  N0 -->|leads_to| N4
  N4 -->|leads_to| N5
  N0 -->|leads_to| N6
  N5 -->|leads_to| N7
  N7 -->|leads_to| N8
  N0 -->|leads_to| N9
  N0 -->|leads_to| N10
  N4 -->|leads_to| N11
  N9 -->|leads_to| N16
  N10 -->|leads_to| N16
  N16 -->|leads_to| N12
  N8 -->|limitation| N12
  N4 -->|supported_by| N13
  N8 -->|limitation| N14
  N0 -->|leads_to| N17
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 多层暴露与复合终点如何处理 | Q2 | 根节点 | high | |
| N1 | claim | 主终点是单一复合事件 | Methods | 复合新发结局 | high | |
| N2 | method | 组分用于定义复合终点 | Methods, outcome | 阈值计数 | high | |
| N3 | evidence | 补充表给组分负担，组合计数未报告 | Supp Table 3 | 组合为 NA | high | |
| N15 | claim | 主文未对组分分别建模 | Methods; Table 2 | 模型结局是复合事件 | high | |
| N4 | method | 多个暴露指数并行 | Table 2–3 | 两单指标加乘积 | high | |
| N5 | method | 每指数多层编码 | Table 2–3 | 连续/分位/剖面 | high | |
| N6 | method | 两套时间原点 | Fig. 1 | 基线与 landmark | high | |
| N7 | method | 报告双侧名义 P | Methods | nominal P | high | |
| N8 | limitation | 原文未报告任何多重比较校正方法 | Methods; Limitations | 沉默证据+自认 | medium | 证据不足 |
| N9 | claim | 亚组标 exploratory | Results | 探索性交互 | high | |
| N10 | limitation | 判别分析标 exploratory，且原文自认可夸大区分度 | Methods; Limitations | 事件后暴露信息 | high | |
| N11 | method | 敏感性主要围绕联合指标 | Table 6 | 联合指标及其剖面 | high | |
| N12 | limitation | 多重探索比较限制解释 | Limitations | 原文自认 | high | |
| N13 | claim | 乘积是暴露聚合，不是终点主成分 | Methods | 两暴露相乘 | high | |
| N14 | uncertainty | 多层检验可能增加名义显著机会 | Table 4 名义交互 | 原文未量化 family-wise error | medium | 逻辑跳跃 |
| N16 | claim | exploratory 标签是定性多重性处理 | Methods/Results | 非 Bonferroni/FDR | high | |
| N17 | method | 暴露构建剔除与结局重叠组分 | Methods; Supp Table 1 | 避免定义重叠 | high | |

## 4. Final Answer Based on Revised Tree

主终点是单一复合事件，组分用于定义该终点，主文未对组分分别建模，补充表也未报告疾病组合计数。暴露侧是多层并行：多个指数、多种编码、两套时间原点。联合指标是暴露乘积，不是终点主成分。衰弱指数构建时剔除了与结局定义重叠的组分。原文报告名义 P，未报告校正方法；亚组、聚类和判别分析被标为 exploratory，这是定性而非定量的多重性处理。限制节承认多重探索比较限制解释。因此主结果应读作名义关联。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| A-N1 | accepted | N8 confidence 降为 medium | 未报告校正属于沉默证据 |
| A-N2 | accepted | 新增 N17 | Methods 明确剔除重叠组分 |
| A-N3 | accepted | N3 补组合计数 NA | Supp Table 3 |
| A-N4 | accepted | N10 补判别偏倚 | Limitations 原文 |
| A-E1/A-E2 | accepted | 重连 N8/N12/N16 | 避免 limitation 支撑 limitation |
| A-E3 | accepted | N14 改为 uncertainty | family-wise error 未量化 |
| 交互多重性 | accepted | N14 引用 Table 4 名义交互 | 作为膨胀实例，不写成原文结论 |

## 6. Remaining Uncertainty

- 原文未预先定义假设族。
- 三个指数是否视为同一家族，原文未说明。
- 组分特异关联未知。
