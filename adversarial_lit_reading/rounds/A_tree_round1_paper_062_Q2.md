# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q2
task_type: literature_decision_tree_reasoning
question: 如何处理多亚型/多终点/多层暴露？是否会因多重比较膨胀 I 类错误？是否对相关终点做了主成分/复合终点聚合？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, CMM outcome; Abstract | 主终点是新发多病共存复合结局，定义为三个组分中至少两个 | N1,N2 |
| E2 | Supplementary Table 3 | 报告基线各组分患病率与首次事件波次，组分本身不是并列主终点模型 | N2,N3 |
| E3 | Methods; Table 2–3 | 三个暴露指数并行报告：单代谢、单衰弱、二者乘积 | N4 |
| E4 | Methods, Statistical analysis | 每个指数再分成连续、三分位、两波剖面三层编码 | N5 |
| E5 | Methods; Fig. 1 | 基线队列与 landmark 队列两套时间原点 | N6 |
| E6 | Methods, Statistical analysis | 明确写 Tests were two-sided, with nominal P values reported | N7,N8 |
| E7 | Table 4; Results, Subgroup | 亚组与交互被称为 exploratory | N9 |
| E8 | Methods, ROC; Table 5; Fig. 5 | ROC、DeLong、NRI、决策曲线被称为 exploratory | N10 |
| E9 | Table 6 | 敏感性围绕联合指标及其剖面，而非三个指数全部重复全套 | N11 |
| E10 | Discussion, limitations | 原文承认 multiple exploratory comparisons also limit interpretation | N8,N12 |
| E11 | Methods, Combined measure | 联合指标是两暴露乘积，不是对多终点做主成分 | N4,N13 |
| E12 | Limitations | 乘积关联不能证明生物学交互 | N13 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q2: 多层暴露/多终点如何处理？"]
  N1["主终点: 复合事件, 单终点推断"]
  N2["组分用于定义复合终点, 主文未分别建模"]
  N3["补充表给组分负担, 不是主终点族"]
  N4["三层暴露指数并行: 两单指标 + 乘积"]
  N5["每指数再编码: 连续 / 三分位 / 剖面"]
  N6["两套时间原点: 基线 vs landmark"]
  N7["推断报告名义 P, 双侧"]
  N8["原文未做多重比较校正"]
  N9["亚组标 exploratory"]
  N10["判别/再分类/决策曲线标 exploratory"]
  N11["敏感性主要围绕联合指标"]
  N12["限制: 多重探索比较限制解释"]
  N13["乘积是暴露聚合, 不是终点主成分"]
  N14["风险: 多指数x多编码x两队列会膨胀假阳性"]

  N0 -->|leads_to| N1
  N1 -->|because| N2
  N2 -->|supported_by| N3
  N0 -->|leads_to| N4
  N4 -->|leads_to| N5
  N0 -->|leads_to| N6
  N5 -->|leads_to| N7
  N7 -->|limitation| N8
  N0 -->|leads_to| N9
  N0 -->|leads_to| N10
  N4 -->|leads_to| N11
  N8 -->|supported_by| N12
  N4 -->|supported_by| N13
  N8 -->|leads_to| N14
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 多层暴露与多终点如何处理 | Q2 | 根节点 | high | |
| N1 | claim | 主终点是单一复合事件 | Methods; Abstract | 新发复合结局 | high | |
| N2 | method | 组分用于定义复合终点 | Methods, outcome | 至少两个组分 | high | |
| N3 | evidence | 补充表描述组分负担 | Supp Table 3 | 患病率与时点 | high | |
| N4 | method | 三个暴露指数并行 | Table 2–3 | 两单指标加乘积 | high | |
| N5 | method | 每指数有连续、三分位、剖面编码 | Table 2–3 | 多层暴露编码 | high | |
| N6 | method | 两套时间原点 | Fig. 1; Table 2 note | 基线与 landmark | high | |
| N7 | method | 报告双侧名义 P | Methods | nominal P values | high | |
| N8 | limitation | 原文未做多重比较校正 | Methods; Limitations | 仅名义 P | high | 证据不足 |
| N9 | claim | 亚组称为 exploratory | Results, Subgroup | 探索性交互 | high | |
| N10 | claim | 判别分析称为 exploratory | Methods, ROC | 探索性 AUC | high | |
| N11 | method | 敏感性主要围绕联合指标 | Table 6 | 联合指标及其剖面 | high | |
| N12 | limitation | 多重探索比较限制解释 | Limitations | 原文自认 | high | |
| N13 | claim | 乘积是暴露聚合，不是终点主成分 | Methods, Combined measure | 两暴露相乘 | high | |
| N14 | limitation | 多指数×多编码×两队列会增加名义显著机会 | 由 N4–N8 推出 | 原文未量化 family-wise error | medium | 逻辑跳跃 |

## 4. Provisional Answer

主终点只有一个复合事件，组分用于定义该复合终点，主文没有把三个组分当作并列主终点分别做 Cox。暴露侧是多层的：三个指数 × 连续/三分位/剖面 × 两套时间原点。联合指标是暴露乘积聚合，不是对终点做主成分。亚组和判别分析被标为 exploratory。统计上报告双侧名义 P，原文未做 Bonferroni/FDR。限制节承认多重探索比较限制解释。因此主结论应理解为名义关联，而不是经过多重比较校正的确认性推断。

## 5. Uncertainty List

- U1: 原文未预先定义假设族（primary vs secondary）。
- U2: 三个指数的平行检验是否视为同一家族，原文未说明。
- U3: 补充表中部分组分组合计数为 NA。

## 6. Follow-up Questions

1. 若把三个指数视为同一家族，名义显著是否仍能全部保留？
2. 复合终点是否掩盖了组分特异关联？
3. 探索性标签是否应阻止把亚组交互写成确认性发现？
