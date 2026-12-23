# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q6
task_type: literature_decision_tree_reasoning
question: 论文如何证明分析有效？证据强度如何？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q6.md + B_attack_tree_paper_062_Q6.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q6.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q6.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Table 2–3 | 主证据是调整后 Cox 关联 | N1 |
| E2 | Table 5; Fig. 5 | 探索性 AUC、DeLong、NRI、决策曲线 | N2,N3 |
| E3 | Methods, ROC | 同样本阈值与二元随访状态 | N4 |
| E4 | Limitations | 判别可用事件后暴露 | N5 |
| E5 | Discussion | 要求校准与独立验证 | N6,N7 |
| E6 | Table 6 | 1–5 逐套插补；6 排除早期事件；7 加实验室协变量；8 Rubin | N8,N9,N10 |
| E7 | Table 6 | 基线联合指标各敏感性接近；累积联合指标在插补下低于主分析，分析 6–7 回到主分析水平 | N8,N9,N10 |
| E8 | Limitations | 首次检出限制 PH 评估；竞争死亡不可评估 | N16,N17 |
| E9 | Limitations | 临床调整可能过度或 collider；多重探索比较 | N18,N19 |
| E10 | Table 4 | 基线联合指标在降糖药使用者中 CI 跨过无效值 | N20 |
| E11 | Supp Table 4 item 1b | 摘要估计与修订表不一致 | N21 |
| E12 | 全文 chunk | 未见 bootstrap、外部验证、E-value | N11,N12 |

## 2. Revised Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q6: 有效性证据层级？"]
  N1["主证据: 调整 Cox 关联"]
  N2["探索性区分度"]
  N3["探索性决策曲线"]
  N4["同样本阈值与二元状态"]
  N5["可能用到事件后暴露"]
  N6["无校准曲线"]
  N7["无外部验证"]
  N8["敏感性: 排除早期事件; 主要改变累积估计"]
  N9["敏感性: 增加实验室协变量; 主要改变累积估计"]
  N10["敏感性: 插补后累积点估计低于主分析"]
  N11["探索性 ROC 未见内部重抽样验证"]
  N12["原文自认残余混杂; 未见定量未测混杂指标"]
  N15a["关联有效性: 方向较稳, 点估计对插补敏感"]
  N15b["预测有效性: 明确未验证"]
  N16["PH 评估受限"]
  N17["竞争死亡与信息性删失"]
  N18["过度调整或 collider"]
  N19["多重探索比较未校正"]
  N20["亚组反例: 部分层关联不显著"]
  N21["摘要与修订表估计不一致"]

  N0 -->|leads_to| N1
  N0 -->|leads_to| N2
  N0 -->|leads_to| N3
  N2 -->|limitation| N4
  N2 -->|limitation| N5
  N3 -->|limitation| N4
  N3 -->|limitation| N5
  N0 -->|limitation| N6
  N0 -->|limitation| N7
  N1 -->|tested_by| N8
  N1 -->|tested_by| N9
  N1 -->|tested_by| N10
  N2 -->|limitation| N11
  N1 -->|limitation| N12
  N8 -->|leads_to| N15a
  N10 -->|leads_to| N15a
  N16 -->|limitation| N15a
  N17 -->|limitation| N15a
  N18 -->|limitation| N15a
  N20 -->|limitation| N15a
  N21 -->|limitation| N15a
  N4 -->|limitation| N15b
  N5 -->|limitation| N15b
  N6 -->|limitation| N15b
  N7 -->|limitation| N15b
  N19 -->|limitation| N15b
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 有效性证据层级 | Q6 | 根节点 | high | |
| N1 | claim | 主证据是调整后关联 | Table 2–3 | HR/CI | high | |
| N2 | method | 探索性区分度 | Table 5 | exploratory | high | |
| N3 | method | 探索性决策曲线 | Fig. 5 | 与区分度并列 | high | |
| N4 | limitation | 同样本阈值与二元状态 | Methods | 独立偏倚源 | high | |
| N5 | limitation | 可能用到事件后暴露 | Limitations | 独立偏倚源 | high | |
| N6 | limitation | 无校准评估 | Discussion | 未来工作 | high | |
| N7 | limitation | 无外部验证 | Discussion | 未来工作 | high | |
| N8 | method | 排除早期事件主要改变累积估计 | Table 6 分析 6 | 基线几乎不变 | high | |
| N9 | method | 增加实验室协变量主要改变累积估计 | Table 6 分析 7 | 累积回到主分析水平 | high | |
| N10 | method | 插补后累积点估计低于主分析 | Table 6; Results | 方向仍同 | high | |
| N11 | limitation | 探索性 ROC 未见内部重抽样 | 全文 chunk | 关联研究非预测建模主业 | medium | |
| N12 | limitation | 自认残余混杂，未见定量未测混杂指标 | Limitations | 非强制标准 | medium | |
| N15a | claim | 关联方向较稳，点估计对插补敏感 | 综合 | 降为 medium | medium | |
| N15b | claim | 预测有效性未验证 | Discussion | 作者自认 | high | |
| N16 | limitation | PH 评估受限 | Limitations | 首次检出 | high | |
| N17 | limitation | 竞争死亡与信息性删失 | Limitations | 死亡日期不可得 | high | |
| N18 | limitation | 过度调整或 collider | Limitations | 原文自认 | high | |
| N19 | limitation | 多重探索比较未校正 | Limitations | 判别检验名义 P | high | |
| N20 | evidence | 部分亚组关联不显著 | Table 4 | 降糖药使用者 | high | |
| N21 | limitation | 摘要与修订表估计不一致 | Supp Table 4 | 自查披露 | high | |

## 4. Final Answer Based on Revised Tree

主结果是调整后关联。敏感性显示方向大体保持，但累积联合指标在插补下的点估计低于主分析，排除早期事件和增加实验室协变量后又回到主分析水平；这只说明点估计对分析样本与调整敏感，不能直接写成某一偏倚机制已被证明。预测证据停留在探索性 AUC、NRI 与决策曲线，受同样本阈值和事件后暴露限制，且无校准与外部验证。关联有效性中等，预测有效性未成立。摘要与修订表不一致进一步限制报告可信度。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| BA1/BA2 | partial | 接受点估计不对称；拒绝把 1.50 直接写成事件后暴露偏倚已被证明 | Table 6 支持数字，不支持机制断言 |
| BA3/BA4 | accepted | 降级并改写 N11/N12 | 关联研究标准 |
| BA5 | accepted | N15 拆成关联与预测 | 高严重项 |
| BA6 | accepted | 补多重比较 | Limitations |
| BE1–BE3 | accepted | 并列偏倚源；敏感性改 tested_by | 边语义 |
| EP2/MB4/MB5 | accepted | 补摘要不一致与亚组反例 | STROBE; Table 4 |
| MB1/MB2/MB3 | accepted | 补 PH、竞争死亡；测量偏倚并入结局定义限制 | Limitations |

## 6. Remaining Uncertainty

- 插补后累积 HR 下降的具体原因，原文只报告数字。
- 摘要与表不一致的具体单元格，自查未逐项列出。
- 无校准曲线。
