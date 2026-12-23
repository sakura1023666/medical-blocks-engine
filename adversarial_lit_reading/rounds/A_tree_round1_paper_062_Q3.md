# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q3
task_type: literature_decision_tree_reasoning
question: 该方法/模型与既有方法的区别在哪？为何选此法而非彼法？换一种方法结论会变吗？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Statistical analysis | 主模型是 Cox 比例风险，报告 HR 与 CI | N1 |
| E2 | Methods, CMM outcome | 事件时间取首次记录到结局的访谈时点，未发病者在末次随访删失 | N1,N2 |
| E3 | Methods, K-means | 两波剖面用 K-means，不是 LCA/潜类别轨迹 | N3 |
| E4 | Methods, Cumulative exposure | 累积暴露用两波均值乘以间隔年数 | N4 |
| E5 | Methods; Table 2–3 | 未使用倾向评分或逆概率加权作为主分析 | N5 |
| E6 | Table 6 | 敏感性包括多重插补 Rubin 合并、排除早期事件、增加实验室协变量 | N6,N7 |
| E7 | Methods, RCS | 联合指标用 RCS-Cox 检查非线性，作为主 Cox 的形态补充 | N8 |
| E8 | Limitations | 未评估竞争死亡；区间删失；比例风险假设因首次检出日期受限 | N9,N10 |
| E9 | Limitations | 原文未报告用 LCA 或其他聚类替换 K-means | N3,N11 |
| E10 | Introduction | 作者把本研究与既往基线或重复测量研究对照，但未做方法替换实验 | N12 |
| E11 | Methods, ROC | 判别分析是探索性，不是主推断模型 | N13 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q3: 方法选择与替换稳健性？"]
  N1["主推断: 时间到事件 Cox"]
  N2["事件时间=首次检出访谈; 非精确发病时刻"]
  N3["剖面: K-means, 非 LCA/轨迹模型"]
  N4["累积暴露: 两波梯形近似"]
  N5["主分析未用 PSM/IPTW"]
  N6["敏感性: 插补合并"]
  N7["敏感性: 排除早期事件 / 增加协变量"]
  N8["形态补充: RCS-Cox"]
  N9["未做竞争风险"]
  N10["未报告 PH 检验"]
  N11["未做聚类方法替换"]
  N12["换方法后结论是否改变: 原文未直接检验"]
  N13["ROC 不是主推断替代"]

  N0 -->|leads_to| N1
  N1 -->|because| N2
  N0 -->|leads_to| N3
  N0 -->|leads_to| N4
  N0 -->|leads_to| N5
  N1 -->|leads_to| N6
  N1 -->|leads_to| N7
  N1 -->|leads_to| N8
  N1 -->|limitation| N9
  N1 -->|limitation| N10
  N3 -->|limitation| N11
  N6 -->|leads_to| N12
  N11 -->|leads_to| N12
  N0 -->|leads_to| N13
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 方法选择与替换稳健性 | Q3 | 根节点 | high | |
| N1 | method | 主推断为 Cox | Methods | HR/CI | high | |
| N2 | limitation | 事件时间为首次检出访谈 | Methods; Limitations | 区间删失 | high | |
| N3 | method | 剖面用 K-means | Methods | 两波配对 | high | |
| N4 | method | 累积暴露为两波梯形近似 | Methods | 均值乘间隔 | high | |
| N5 | claim | 主分析未用 PSM/IPTW | Methods | 多因素 Cox | high | 证据不足 |
| N6 | method | 插补后 Rubin 合并 | Table 6 | 方向一致 | high | |
| N7 | method | 排除早期事件或增加协变量 | Table 6 | 联合指标敏感性 | high | |
| N8 | method | RCS-Cox 补充非线性 | Methods; Fig. 4 | 联合指标 | high | |
| N9 | limitation | 未做竞争风险 | Limitations | 死亡日期不可得 | high | |
| N10 | limitation | 原文未报告比例风险检验 | Limitations | 首次检出限制 PH 评估 | medium | 证据不足 |
| N11 | limitation | 未用 LCA 替换 K-means | Methods | 原文未说明替换 | high | 证据不足 |
| N12 | uncertainty | 换方法后结论是否改变，原文未直接检验 | 综合 | 仅部分敏感性同向 | medium | 逻辑跳跃 |
| N13 | claim | ROC 不是主推断替代 | Methods, ROC | exploratory | high | |

## 4. Provisional Answer

主方法是 Cox，因为结局是随访中的新发事件。剖面用 K-means 描述两波配对，而不是潜类别轨迹。累积暴露是两波梯形近似。主分析没有用倾向评分加权。敏感性主要是插补、排除早期事件和增加协变量，联合指标方向保持一致，但这不等于已经证明换成竞争风险或 LCA 后结论不变。原文承认竞争死亡未能评估，也承认首次检出限制了比例风险判断。

## 5. Uncertainty List

- U1: 为何不用 logistic 或 Fine-Gray，原文未系统比较。
- U2: K-means 相对 LCA 的选择理由主要是描述两波配对，原文未做对照拟合。
- U3: PH 假设是否成立，原文未给出检验表。

## 6. Follow-up Questions

1. 若死亡竞争不可忽略，复合事件 Cox 是否高估风险？
2. 若改用 LCA，三类剖面是否仍稳定？
3. 区间删失模型是否会改变 HR 大小？
