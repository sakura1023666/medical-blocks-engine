# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q8
task_type: literature_decision_tree_reasoning
question: 该文的方法与套路中，哪些可迁移到我的研究？我的研究：完全复现 Liu 2026 CHARLS 纵向队列中基线、累积暴露与两波剖面的代谢胰岛素抵抗评分、衰弱指数及其乘积与新发心脏代谢多病共存的关联；数据为同一 CHARLS 取数产物。哪些步骤可原样套用，哪些必须按我的数据改写？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Abstract; Methods | 研究类型为纵向新发事件关联，主模型 Cox | N1 |
| E2 | Methods, Study design; Fig. 1 | 两套队列：基线与 Wave 3 landmark | N2 |
| E3 | Methods | 暴露为单指标、衰弱指数、乘积、累积梯形、两波聚类 | N3 |
| E4 | Methods, Statistical analysis | 三分位、RCS、亚组交互、插补敏感性、探索性 ROC | N4 |
| E5 | Fig. 1 counts | 原文报告基线与 landmark 人数及事件数 | N5 |
| E6 | 用户研究设定 | 复现目标要求图表与补充一个不漏；本地正式队列人数与原文框数可能不一致 | N6,N7 |
| E7 | Methods, METS-IR | 公式使用对数比形式，实验室单位有规定 | N8 |
| E8 | Methods, FI | 28 项缺陷，剔除与结局重叠及高血压 | N9 |
| E9 | Limitations | 描述图与 ROC 可能用到事件后暴露 | N10 |
| E10 | Table 4 | 亚组含年龄二分等分层 | N11 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q8: 方法能否迁移到完全复现？"]
  N1["研究类型对齐: 纵向新发 + Cox"]
  N2["可复用: 基线队列与 landmark 两套原点"]
  N3["可复用: 单指标/指数/乘积/累积/两波剖面"]
  N4["可复用: 三分位 Cox / RCS / 亚组 / 插补 / 探索性 ROC"]
  N5["原文人数是对照锚点, 不是本地强制凑数目标"]
  N6["必须改编: 本地纳排后实际 N 与事件数写实"]
  N7["禁止: 为贴近原文框数改排除规则凑数"]
  N8["必须改编: 按原文公式与单位重算暴露"]
  N9["必须改编: 按原文条目重算衰弱指数"]
  N10["不可照搬为预测结论: 探索性 ROC 泄露风险"]
  N11["可复用: 亚组二分切点按原文"]
  N12["原样套用统计骨架"]
  N13["按本地数据改写输入与报告"]
  N14["不适用: 把描述性泄露分析写成验证完成"]

  N0 -->|leads_to| N1
  N1 -->|leads_to| N2
  N1 -->|leads_to| N3
  N1 -->|leads_to| N4
  N0 -->|leads_to| N5
  N5 -->|leads_to| N6
  N6 -->|limitation| N7
  N3 -->|leads_to| N8
  N3 -->|leads_to| N9
  N4 -->|limitation| N10
  N4 -->|leads_to| N11
  N2 -->|leads_to| N12
  N8 -->|leads_to| N13
  N9 -->|leads_to| N13
  N6 -->|leads_to| N13
  N10 -->|leads_to| N14
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 方法迁移到完全复现 | Q8 | 根节点 | high | |
| N1 | claim | 研究类型对齐 | Abstract | 纵向新发 Cox | high | |
| N2 | method | 两套时间原点可复用 | Fig. 1 | 基线与 landmark | high | |
| N3 | method | 暴露家族可复用 | Methods | 单指标到剖面 | high | |
| N4 | method | 统计骨架可复用 | Methods | Cox 到探索性 ROC | high | |
| N5 | evidence | 原文人数是对照锚点 | Fig. 1 | 报告 N 与事件 | high | |
| N6 | method | 本地实际 N 必须写实 | 用户数据设定 | 复现不等于凑数 | high | |
| N7 | limitation | 禁止为贴近原文改排除凑数 | 复现纪律 | 人数不一致须登记 | high | |
| N8 | method | 暴露公式与单位必须按原文 | Methods, METS-IR | 对数比公式 | high | |
| N9 | method | 衰弱指数条目必须按原文 | Methods, FI | 28 项 | high | |
| N10 | limitation | 探索性 ROC 不能写成验证完成 | Limitations | 泄露风险 | high | |
| N11 | method | 亚组切点按原文 | Table 4 | 分层二分 | high | |
| N12 | claim | 统计骨架可原样套用 | 综合 | 结构迁移 | high | |
| N13 | claim | 输入映射与人数报告必须改写 | 综合 | 本地数据 | high | |
| N14 | limitation | 泄露分析不可迁移为预测验证 | Limitations | 解释边界 | high | |

## 4. Provisional Answer

用户研究方向已确认为完全复现该纵向关联研究。可直接复用的是两套时间原点、暴露家族、Cox/三分位/RCS/亚组/插补敏感性，以及按原文列出的图表键。必须按本地数据改写的是暴露公式与单位、衰弱指数条目、纳排后实际人数。原文人数只作对照，不得为对齐框数改规则。探索性 ROC 可以复现图表，但不能把区分度写成已验证预测工具。

## 5. Uncertainty List

- U1: 本地公开库重算后的人数是否能回到原文框数，需以实际数据为准。
- U2: 原文未公开完整分析代码，实现细节需按 Methods 重建。
- U3: 抽样权重未在原文分析中报告，复现应跟随原文未加权口径并另作说明。

## 6. Follow-up Questions

1. 本地正式队列与原文框数的差额来自哪一步排除？
2. 乘积与累积公式在本地单位换算后是否与原文一致？
3. 图表键是否能在不改旧项目的前提下用现有方法块拼出？
