# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q3
task_type: literature_decision_tree_reasoning
question: 该方法/模型与既有方法的区别在哪？为何选此法而非彼法？换一种方法结论会变吗？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q3.md + B_attack_tree_paper_062_Q3.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q3.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q3.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Statistical analysis | 主模型报告 Cox HR 与 CI | N1 |
| E2 | Methods, CMM outcome; Limitations | 事件时间为首次检出访谈；该定义限制潜在风险与 PH 评估 | N2,N3 |
| E3 | Methods, K-means | 肘部目视保留三类，称为 exploratory description | N4,N5 |
| E4 | Methods, Cumulative exposure; Limitations | 累积暴露为两波梯形近似；两次测量估计粗糙 | N6,N7 |
| E5 | Discussion | 对照既往均值+持续时间与时间加权平均构造 | N8 |
| E6 | Introduction; references | 相关文献使用重复测量或轨迹方法，本文未做对照拟合 | N9 |
| E7 | Methods | Statistical analysis 未报告倾向评分加权 | N10 |
| E8 | Table 6 | 敏感性仍在同一 Cox 框架内 | N11 |
| E9 | Methods, ROC; Limitations | 判别为探索性二分类 ROC，非主推断替代 | N12 |
| E10 | Limitations | 未评估竞争死亡；临床调整可能过度调整 | N13,N14 |
| E11 | Methods, RCS | RCS-Cox 检查联合指标非线性，不是方法替换 | N15 |

## 2. Revised Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q3: 方法选择与替换稳健性？"]
  N1["原文声明: 主推断用 Cox"]
  N2["事件时间=首次检出访谈"]
  N3["原文声明: 该定义限制 PH 评估"]
  N4["原文声明: 剖面用 K-means"]
  N5["选择理由原文有限: 肘部描述, exploratory"]
  N6["原文声明: 累积暴露用两波梯形近似"]
  N7["原文声明: 两次测量估计粗糙"]
  N8["原文对照: 既往均值/持续时间或时间加权平均"]
  N9["未做潜轨迹或 LCA 对照拟合"]
  N10["主分析未报告倾向评分加权"]
  N11["现有敏感性仍在同一 Cox 框架内"]
  N12["判别比较是探索性二分类 ROC, 非替代推断"]
  N13["未检验替换: 竞争风险"]
  N14["未检验替换: 区间删失模型"]
  N15["RCS 是形态检验, 不是方法替换"]
  N16["换方法后结论是否改变: 原文未检验"]
  N17["选择理由中多数为推断, 原文几乎未系统比较替代法"]

  N0 -->|leads_to| N1
  N1 -->|defines_event_time| N2
  N2 -->|supported_by| N3
  N0 -->|leads_to| N4
  N4 -->|supported_by| N5
  N0 -->|leads_to| N6
  N6 -->|limitation| N7
  N6 -->|supported_by| N8
  N4 -->|limitation| N9
  N0 -->|leads_to| N10
  N1 -->|leads_to| N11
  N0 -->|leads_to| N12
  N1 -->|leads_to| N15
  N11 -->|limitation| N16
  N9 -->|leads_to| N16
  N13 -->|leads_to| N16
  N14 -->|leads_to| N16
  N0 -->|limitation| N13
  N2 -->|limitation| N14
  N1 -->|limitation| N17
  N5 -->|limitation| N17
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 方法选择与替换稳健性 | Q3 | 根节点 | high | |
| N1 | method | 原文声明主推断用 Cox | Methods | 报告 HR/CI | high | |
| N2 | method | 事件时间取首次检出访谈 | Methods | 区间删失 | high | |
| N3 | limitation | 该定义限制潜在风险与 PH 评估 | Limitations | 原文原句 | high | |
| N4 | method | 剖面用 K-means | Methods | 两波配对 | high | |
| N5 | evidence | 选择理由主要是肘部描述并称 exploratory | Methods | 未做 LCA 对照 | high | |
| N6 | method | 累积暴露用两波梯形近似 | Methods | 均值乘间隔 | high | |
| N7 | limitation | 两次测量使累积估计粗糙 | Limitations | 原文自认 | high | |
| N8 | evidence | 原文对照了既往均值或时间加权构造 | Discussion | 同领域既有方法 | high | |
| N9 | limitation | 未做潜轨迹或 LCA 对照拟合 | Methods; Limitations | 聚类选择 exploratory；未替换为推断 | medium | 非原文直接声明 |
| N10 | claim | 主分析未报告倾向评分加权 | Methods | 未出现 PS/IPTW | high | |
| N11 | method | 现有敏感性仍在同一 Cox 框架 | Table 6 | 插补/排除早期/加协变量 | high | |
| N12 | limitation | 判别 ROC 不是 Cox 的替代推断 | Methods; Limitations | exploratory | high | |
| N13 | uncertainty | 竞争风险替换未被检验 | Limitations | 死亡日期不可得 | high | |
| N14 | uncertainty | 区间删失模型替换未被检验 | Limitations | 首次检出限制评估 | high | |
| N15 | method | RCS 是形态检验 | Methods | 非线性 | high | |
| N16 | uncertainty | 换方法后结论是否改变，原文未检验 | 综合 | 现有敏感性不构成替换证据 | high | |
| N17 | limitation | 原文几乎未系统比较替代法选择理由 | Methods | 理由需与声明分开 | high | |

## 4. Final Answer Based on Revised Tree

原文明确使用 Cox、K-means 和两波梯形累积，并与既往均值、持续时间或时间加权构造做了文字对照。选择这些方法而非 logistic、潜轨迹、竞争风险或倾向评分的系统理由，原文基本没有写出；能直接引用的主要是随访新发事件、肘部描述和 exploratory 聚类。Table 6 的敏感性仍在同一 Cox 框架内，不能回答换方法后结论是否改变。区间删失、竞争死亡和聚类替换都未被检验，因此“换方法结论是否变”在原文中属于未知。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| A1/A9 | accepted | 拆开“用了 Cox”与选择理由，事件时间边改名 | 原文未系统说明为何不用 logistic |
| A2/A5 | accepted | 区分未报告检验与 PH 评估受限 | Limitations 原句是后者 |
| A3 | accepted | 补肘部 exploratory 理由 | Methods 原文 |
| A4 | accepted | N10 去掉互相矛盾的证据不足标签 | Methods 未出现 PS |
| A6 | accepted | 聚类替换改写并降为 medium | 缺失证据不能当 high limitation |
| A7/A10 | accepted | 删除敏感性支撑换方法结论的边 | 同一 Cox 框架不等于方法替换 |
| A8 | accepted | ROC 改写为非替代推断 | 二分类探索性分析 |
| M1 | accepted | 新增既往累积构造对照 | Discussion |
| M2–M5 | accepted | 把未检验替换与调整偏倚纳入 | Follow-up 转入树结构 |

## 6. Remaining Uncertainty

- 原文未解释为何不用 logistic 主模型。
- 原文未提供 LCA 对照拟合。
- 线性主模型若改为非线性主推断，点估计如何变化，原文未报告。
