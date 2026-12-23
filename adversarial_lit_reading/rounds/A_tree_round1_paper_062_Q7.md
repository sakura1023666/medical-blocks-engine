# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q7
task_type: literature_decision_tree_reasoning
question: 局限有哪些？是否被合理讨论，是否影响主要结论的方向？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Limitations | 观察性设计留下残余混杂、反向因果与数据可得性选择 | N1,N2,N3 |
| E2 | Limitations | landmark 估计只适用于两波暴露完整且到该波仍未发病者 | N4 |
| E3 | Limitations | 入组时 0 或 1 个组分的人走向不同，总体估计是平均 | N5 |
| E4 | Limitations | 临床调整可能过度调整或 collider | N6 |
| E5 | Limitations | 血糖确认跨波不一致，就医可影响诊断概率 | N7 |
| E6 | Limitations | 发病区间删失；竞争死亡无法评估；删失可能信息性 | N8,N9 |
| E7 | Limitations | 两次测量对累积暴露粗糙；功能缺陷可能已反映进行中病程 | N10 |
| E8 | Limitations | 聚类选择 exploratory；部分组事件稀疏 | N11 |
| E9 | Limitations | 描述比较与 ROC 可用事件后暴露 | N12 |
| E10 | Limitations | 乘积不能证明生物学交互；同样本阈值、删失与多重探索比较限制解释 | N13 |
| E11 | Table 6 | 排除早期事件与增加协变量用于缓解部分反向因果和残余混杂 | N14 |
| E12 | Conclusions | 结论表述为关联与风险差异，未写成已证实因果 | N15 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q7: 局限与结论可信度？"]
  N1["残余混杂"]
  N2["反向因果"]
  N3["数据可得性选择偏倚"]
  N4["landmark 选择: 仅完整配对且未发病者"]
  N5["不同基线组分状态被总体平均"]
  N6["临床调整过度或 collider"]
  N7["结局测量误差: 跨波确认与就医"]
  N8["区间删失"]
  N9["竞争死亡不可评估; 删失可能信息性"]
  N10["两波累积粗糙; Wave3 暴露可能含病程"]
  N11["聚类 exploratory 与稀疏事件"]
  N12["描述与 ROC 信息泄露"]
  N13["乘积非交互; 多重探索比较"]
  N14["部分缓解: 排除早期事件 / 增加协变量 / 插补"]
  N15["主结论应保持为关联, 方向未被作者撤回"]
  N16["局限动摇的是因果与预测解释, 不是表格中的关联方向陈述"]

  N0 -->|leads_to| N1
  N0 -->|leads_to| N2
  N0 -->|leads_to| N3
  N0 -->|leads_to| N4
  N0 -->|leads_to| N5
  N0 -->|leads_to| N6
  N0 -->|leads_to| N7
  N0 -->|leads_to| N8
  N0 -->|leads_to| N9
  N0 -->|leads_to| N10
  N0 -->|leads_to| N11
  N0 -->|leads_to| N12
  N0 -->|leads_to| N13
  N1 -->|leads_to| N14
  N2 -->|leads_to| N14
  N14 -->|leads_to| N15
  N12 -->|limitation| N16
  N9 -->|limitation| N16
  N15 -->|leads_to| N16
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 局限与结论可信度 | Q7 | 根节点 | high | |
| N1 | limitation | 残余混杂 | Limitations | 观察性 | high | |
| N2 | limitation | 反向因果 | Limitations | 病程可先于测量 | high | |
| N3 | limitation | 数据可得性选择 | Limitations | 暴露完整者入队 | high | |
| N4 | limitation | landmark 适用人群受限 | Limitations | 配对且未发病 | high | |
| N5 | limitation | 不同基线状态被平均 | Limitations | 0 或 1 组分 | high | |
| N6 | limitation | 过度调整或 collider | Limitations | 共病与用药 | high | |
| N7 | limitation | 结局测量误差 | Limitations | 跨波确认差异 | high | |
| N8 | limitation | 区间删失 | Limitations | 访谈间隔 | high | |
| N9 | limitation | 竞争死亡不可评估 | Limitations | 死亡日期不可得 | high | |
| N10 | limitation | 两波累积粗糙 | Limitations | Wave3 可能含病程 | high | |
| N11 | limitation | 聚类探索性且事件稀疏 | Limitations | 精度限制 | high | |
| N12 | limitation | 描述与 ROC 信息泄露 | Limitations | 事件后暴露 | high | |
| N13 | limitation | 乘积非交互；多重探索 | Limitations | 解释受限 | high | |
| N14 | method | 部分局限有敏感性缓解 | Table 6 | 早期事件与额外协变量 | high | |
| N15 | claim | 结论保持关联表述 | Conclusions | 未写成因果证明 | high | |
| N16 | claim | 局限主要限制因果与预测解释 | 综合 | 不自动推翻关联方向 | medium | 逻辑跳跃 |

## 4. Provisional Answer

作者较完整地讨论了残余混杂、反向因果、选择、测量、删失、竞争风险、聚类探索性和判别泄露。排除早期事件与增加实验室协变量只能部分缓解反向因果和已测混杂。竞争死亡、未测混杂和预测验证不足无法靠现有分析消除。主结论写成关联而非因果，因此这些局限主要限制因果与临床预测解释；原文并未提供足以证明关联方向一定稳健到外部人群的证据。

## 5. Uncertainty List

- U1: 信息性删失会使 HR 高估还是低估，原文写方向不明。
- U2: 未加权分析对目标人群的偏倚未被讨论。
- U3: 选择进入 landmark 的人是否系统更健康，原文承认适用范围受限。

## 6. Follow-up Questions

1. 若能获得死亡日期，竞争风险是否改变绝对风险解释？
2. 失访与暴露缺失是否与基线暴露相关？
3. 主关联在未调整共病的模型中是否同向？
