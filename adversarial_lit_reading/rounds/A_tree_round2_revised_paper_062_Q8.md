# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q8
task_type: literature_decision_tree_reasoning
question: 该文的方法与套路中，哪些可迁移到我的研究？我的研究：完全复现 Liu 2026 CHARLS 纵向队列中基线、累积暴露与两波剖面的代谢胰岛素抵抗评分、衰弱指数及其乘积与新发心脏代谢多病共存的关联；数据为同一 CHARLS 取数产物。哪些步骤可原样套用，哪些必须按我的数据改写？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q8.md + B_attack_tree_paper_062_Q8.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q8.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q8.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Abstract; Methods | 纵向新发事件，主模型 Cox | N1 |
| E2 | Methods; Fig. 1 | 基线与 landmark 两套原点 | N2 |
| E3 | Methods, CMM outcome | 事件时间=首次检出访谈；实验室血糖标准仅部分波次 | N15,N16 |
| E4 | Methods | 暴露家族：单指标、指数、乘积、累积、聚类 | N3 |
| E5 | Methods; STROBE | 三分位策略有，切点未报告 | N4,N17 |
| E6 | Methods, RCS | 结点百分位规则给出，位置依赖本地分布 | N18 |
| E7 | STROBE 12c | 插补细节不完整 | N19 |
| E8 | Methods, K-means | 肘部目视定类，exploratory | N20 |
| E9 | Methods, METS-IR | 公式要求特定实验室单位 | N8 |
| E10 | Methods, FI | 28 项，剔除重叠与高血压 | N9 |
| E11 | Limitations | Table 1、Fig 2、Fig 3 部分面板与 ROC 可能用事件后暴露 | N10 |
| E12 | Methods | 统计方法未见抽样加权 | N21 |
| E13 | Fig. 1 | 暴露缺失驱动大规模排除 | N22 |
| E14 | 用户设定 | 本地 N 必须写实，禁止凑原文框数 | N6,N7 |

## 2. Revised Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q8: 方法能否迁移到完全复现？"]
  N1["研究类型对齐: 纵向新发 + Cox"]
  N2["可复用: 两套时间原点"]
  N15["必须照抄: 首次检出为事件日与访谈时间差"]
  N16["必须照抄: 实验室血糖标准仅用于有血检的波次"]
  N3["可复用: 暴露家族结构"]
  N4["策略可复用: Cox / 三分位 / RCS / 亚组 / 插补 / 探索性 ROC"]
  N17["三分位切点必须本地重算"]
  N18["RCS 百分位规则照搬, 位置与参考值本地重算"]
  N19["插补框架可复用, 模型细节需本地登记"]
  N20["类数判断与随机种子必须本地记录"]
  N5["原文人数是对照锚点"]
  N6["本地实际 N 必须写实"]
  N7["禁止为贴近原文框数凑数"]
  N8["按原文公式重算暴露, 并做单位换算"]
  N9["按原文条目重算衰弱指数"]
  N22["缺失驱动纳排是本地差异最大来源"]
  N10["描述图与 ROC 均可能泄露, 只能按描述复现"]
  N11["亚组切点按原文; 结果仍属探索性"]
  N12["模型结构与调整集可原样; 参数按本地重算"]
  N21["跟随原文未加权, 并在局限中说明"]
  N13["输入映射与人数报告必须改写"]
  N14["不可把泄露分析写成验证完成"]

  N0 -->|leads_to| N1
  N1 -->|leads_to| N2
  N2 -->|leads_to| N15
  N15 -->|leads_to| N16
  N1 -->|leads_to| N3
  N1 -->|leads_to| N4
  N4 -->|leads_to| N17
  N4 -->|leads_to| N18
  N4 -->|leads_to| N19
  N3 -->|leads_to| N20
  N0 -->|leads_to| N5
  N5 -->|leads_to| N6
  N6 -->|limitation| N7
  N3 -->|leads_to| N8
  N3 -->|leads_to| N9
  N8 -->|leads_to| N22
  N9 -->|leads_to| N22
  N4 -->|limitation| N10
  N4 -->|leads_to| N11
  N2 -->|leads_to| N12
  N4 -->|leads_to| N12
  N0 -->|leads_to| N21
  N8 -->|leads_to| N13
  N9 -->|leads_to| N13
  N6 -->|leads_to| N13
  N22 -->|leads_to| N13
  N10 -->|leads_to| N14
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 方法迁移到完全复现 | Q8 | 根节点 | high | |
| N1 | claim | 研究类型对齐 | Abstract | 纵向新发 Cox | high | |
| N2 | method | 两套时间原点可复用 | Fig. 1 | 基线与 landmark | high | |
| N15 | method | 事件时间定义必须逐步照抄 | Methods | 首次检出与访谈年月 | high | |
| N16 | method | 实验室血糖标准仅用于有血检波次 | Methods | 其余波次问卷+用药 | high | |
| N3 | method | 暴露家族结构可复用 | Methods | 单指标到剖面 | high | |
| N4 | method | 统计策略可复用 | Methods | 非全部参数原样 | high | |
| N17 | method | 三分位切点本地重算 | STROBE | 原文切点未报告 | high | |
| N18 | method | RCS 位置与参考值本地重算 | Methods | 百分位规则可照搬 | high | |
| N19 | method | 插补模型细节本地登记 | STROBE | 原文不完整 | high | |
| N20 | method | 类数与种子本地记录 | Methods | 肘部主观 | high | |
| N5 | evidence | 原文人数是对照锚点 | Fig. 1 | 非凑数目标 | high | |
| N6 | method | 本地实际 N 写实 | 用户数据 | 复现纪律 | high | |
| N7 | limitation | 禁止凑原文框数 | 复现纪律 | 差额须登记 | high | |
| N8 | method | 公式重算并做单位换算 | Methods | 实验室单位 | high | |
| N9 | method | 按原文条目重算指数 | Methods | 条目清单 | high | |
| N22 | limitation | 缺失驱动纳排是最大差异来源 | Fig. 1 | 排除规模大 | high | |
| N10 | limitation | 描述图与 ROC 均可能泄露 | Limitations | 不只 ROC | high | |
| N11 | method | 亚组切点按原文，结果仍探索性 | Table 4 | exploratory | high | |
| N12 | claim | 模型结构可原样，参数本地重算 | 综合 | 纠正原样套用 | high | |
| N21 | method | 跟随原文未加权并说明 | Methods | 未见 survey 估计 | high | |
| N13 | claim | 输入与人数必须改写 | 综合 | 本地数据 | high | |
| N14 | limitation | 泄露分析不可写成验证完成 | Limitations | 解释边界 | high | |

## 4. Final Answer Based on Revised Tree

用户研究方向已确认是完全复现该纵向关联研究。可复用的是研究类型、两套时间原点、暴露家族、Cox 与 Model 1/2 调整结构。必须按本地数据重算的包括暴露单位换算、指数条目、三分位切点、RCS 位置、聚类种子与插补模型。事件时间与分波次结局判定必须逐步照抄。原文人数只作对照。描述图与 ROC 可以复现，但必须标明可能使用事件后暴露，不能写成预测验证完成。分析跟随原文未加权口径。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| A-N4a/A-N12 | accepted | 切点本地重算；原样仅限结构 | 高严重项 |
| A-N4b/c | accepted | 插补与 RCS 参数本地化 | STROBE; Methods |
| A-N3 | accepted | 聚类种子与肘部本地记录 | 可复现性 |
| A-N8 | accepted | 补单位换算 | 公式单位 |
| A-E2 | accepted | 新增事件时间节点 | 复现易错点 |
| A-E3 | accepted | 新增缺失纳排节点 | 队列差异来源 |
| 泄露范围 | accepted | N10 扩展到描述图表 | Limitations 原句 |
| 加权与分波次血糖 | accepted | 新增 N21、N16 | 缺失分支 |
| 中位随访算法 | accepted as uncertainty | 原文未给出算法，重建并登记 | 不编造公式 |

## 6. Remaining Uncertainty

- 中位随访的精确算法原文未给出。
- 插补预测矩阵原文未写全。
- 本地重算后人数与原文框数的差额需跑数后登记。
