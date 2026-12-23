# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q6
task_type: literature_decision_tree_reasoning
question: 论文如何证明分析有效？证据强度如何？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Table 2–3 | 主证据是调整后 Cox 关联，不是预测验证 | N1 |
| E2 | Methods, ROC; Table 5; Fig. 5 | 探索性 AUC、DeLong、NRI、决策曲线 | N2,N3 |
| E3 | Methods, ROC | 结局为基线队列随访期间二元状态；同样本阈值 | N4 |
| E4 | Limitations | 判别分析可用事件后暴露，可能夸大区分度 | N5 |
| E5 | Discussion | 作者要求共同预测时点、校准与独立验证 | N6,N7 |
| E6 | Table 6 | 敏感性 1–5 为单套插补；6 排除两年内事件；7 增加实验室协变量；8 为 Rubin 合并 | N8,N9,N10 |
| E7 | Discussion | 插补合并后方向一致，但累积联合指标点估计低于主分析 | N10 |
| E8 | Methods | 原文未报告 bootstrap、交叉验证、外部队列、阴性对照或 E-value | N11,N12 |
| E9 | Fig. 3 | 累积风险与 log-rank 作为可视化补充 | N13 |
| E10 | Fig. 4 | RCS 补充联合指标形态 | N14 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q6: 有效性证据层级？"]
  N1["主证据: 调整 Cox 关联"]
  N2["探索性区分度: AUC / DeLong / NRI"]
  N3["探索性临床净获益: 决策曲线"]
  N4["同样本阈值与二元随访状态"]
  N5["可能用到事件后暴露, 夸大区分度"]
  N6["无校准曲线"]
  N7["无外部或时间验证"]
  N8["敏感性: 排除早期事件"]
  N9["敏感性: 增加实验室协变量"]
  N10["敏感性: 插补与 Rubin 合并"]
  N11["无 bootstrap / 交叉验证"]
  N12["无 E-value / 阴性对照"]
  N13["累积风险图作描述补充"]
  N14["RCS 作形态补充"]
  N15["有效性对主关联的支持有限"]

  N0 -->|leads_to| N1
  N0 -->|leads_to| N2
  N2 -->|leads_to| N3
  N2 -->|limitation| N4
  N4 -->|leads_to| N5
  N0 -->|limitation| N6
  N0 -->|limitation| N7
  N1 -->|leads_to| N8
  N1 -->|leads_to| N9
  N1 -->|leads_to| N10
  N0 -->|limitation| N11
  N0 -->|limitation| N12
  N1 -->|leads_to| N13
  N1 -->|leads_to| N14
  N5 -->|limitation| N15
  N7 -->|limitation| N15
  N12 -->|limitation| N15
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 有效性证据层级 | Q6 | 根节点 | high | |
| N1 | claim | 主证据是调整后关联 | Table 2–3 | HR/CI | high | |
| N2 | method | 探索性 AUC、DeLong、NRI | Table 5 | exploratory | high | |
| N3 | method | 探索性决策曲线 | Fig. 5 | 净获益 | high | |
| N4 | limitation | 同样本阈值与二元状态 | Methods, ROC | 非时间到事件预测 | high | |
| N5 | limitation | 可能用到事件后暴露 | Limitations | 原文自认 | high | |
| N6 | limitation | 无校准评估 | Discussion | 作者要求未来做校准 | high | |
| N7 | limitation | 无外部验证 | Discussion | 独立验证列为未来工作 | high | |
| N8 | method | 排除两年内事件 | Table 6 分析 6 | 方向检查 | high | |
| N9 | method | 增加实验室协变量 | Table 6 分析 7 | 残余混杂检查 | high | |
| N10 | method | 插补与 Rubin 合并 | Table 6 分析 1–5,8 | 点估计可不同于主分析 | high | |
| N11 | limitation | 无内部重抽样验证 | Methods | 未报告 | medium | 证据不足 |
| N12 | limitation | 无 E-value 或阴性对照 | Methods | 未报告 | medium | 证据不足 |
| N13 | method | 累积风险图作补充 | Fig. 3 | 描述性 | high | |
| N14 | method | RCS 作形态补充 | Fig. 4 | 联合指标 | high | |
| N15 | claim | 有效性证据对主关联支持有限 | 综合 | 关联可重复方向，预测未充分验证 | high | |

## 4. Provisional Answer

主结果靠调整后 Cox 关联及其方向一致性。敏感性覆盖插补、排除早期事件和增加实验室协变量。判别分析只提供探索性 AUC、NRI 与决策曲线，且使用同样本阈值和可能含事件后信息的暴露，原文承认可能夸大区分度。没有校准、外部验证、bootstrap、E-value 或阴性对照。因此有效性证据足以支持“关联方向在若干敏感性下仍在”，不足以支持预测工具已经得到验证。

## 5. Uncertainty List

- U1: 主分析与 Rubin 合并的点估计差异是否改变临床解释，原文只强调方向一致。
- U2: 决策曲线的对照模型构成，图注信息有限。
- U3: 同样本最优阈值的乐观偏倚未被定量校正。

## 6. Follow-up Questions

1. 若改用 landmark 后的时间到事件 AUC，区分度是否下降？
2. 若补校准曲线，联合指标是否仍优于单指标？
3. E-value 是否足以抵御未测混杂？
