# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q4
task_type: literature_decision_tree_reasoning
question: 变量/协变量筛选与建模逻辑是什么？该逻辑是否在分析前预先确定？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q4.md + B_attack_tree_paper_062_Q4.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q4.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q4.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Covariates | 基线协变量名单列出 | N1,N2 |
| E2 | Methods, Statistical analysis | Model 1 与 Model 2 分层调整 | N3,N4 |
| E3 | Methods | VIF 仅针对三个 Wave 1 暴露模型 | N8,N9 |
| E4 | Methods; Fig. 4 | 仅联合指标做 RCS，结点写在分位上 | N6 |
| E5 | Table 2 | 单指标主模型为连续与三分位 | N7 |
| E6 | Table 4 note | 亚组调整集剔除分层变量 | N5 |
| E7 | 全文 | 未见 DAG、单因素筛选或自动变量选择的报告 | N10 |
| E8 | Table 6 分析 7 | 敏感性增加实验室协变量 | N14 |
| E9 | Methods, Covariates | 协变量为基线测量 | N15 |
| E10 | STROBE | 三分位切点未提供；无独立预注册计划 | N16,N17 |
| E11 | Table 6 | 插补用于敏感性，不是主推断替换 | N13 |
| E12 | Limitations | 临床调整可能过度调整或 collider | N11 |
| E13 | Methods, FI | 暴露构建剔除重叠条目 | N12 |
| E14 | Table 3 | 剖面模型沿用同一调整分层 | N18 |

## 2. Revised Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q4: 协变量与建模逻辑？"]
  N1["Methods 给出固定基线协变量名单"]
  N2["含人口学、生活方式、共病与用药"]
  N3["Model 1: 人口学三项"]
  N4["Model 2: 加入其余基线协变量"]
  N5["仅亚组分析剔除分层变量"]
  N6["仅联合指标做 RCS; 结点写在分位"]
  N7["单指标主模型: 连续与三分位"]
  N8["VIF 仅评估基线三模型"]
  N9["累积或 landmark 模型未报告 VIF"]
  N10["全文未见 DAG / 单因素筛选 / 自动选择"]
  N11["限制: 临床调整可能过度或 collider"]
  N12["澄清: 暴露构建剔除不等于协变量筛选"]
  N13["主分析用分析样本; 插补仅敏感性"]
  N14["敏感性扩展实验室协变量"]
  N15["landmark 模型仍用基线协变量"]
  N16["三分位切点未报告"]
  N17["是否分析前预定: 无独立计划可核"]
  N18["剖面模型沿用同一调整分层"]

  N0 -->|leads_to| N1
  N1 -->|supported_by| N2
  N1 -->|leads_to| N3
  N3 -->|leads_to| N4
  N4 -->|leads_to| N5
  N0 -->|leads_to| N6
  N0 -->|leads_to| N7
  N4 -->|leads_to| N8
  N8 -->|limitation| N9
  N0 -->|leads_to| N10
  N4 -->|limitation| N11
  N0 -->|clarifies| N12
  N0 -->|leads_to| N13
  N4 -->|leads_to| N14
  N4 -->|leads_to| N15
  N7 -->|limitation| N16
  N1 -->|limitation| N17
  N4 -->|leads_to| N18
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 协变量与建模逻辑 | Q4 | 根节点 | high | |
| N1 | method | Methods 给出固定基线协变量名单 | Methods | 名单明确 | high | |
| N2 | evidence | 名单含人口学、生活方式、共病与用药 | Methods | 分组描述 | high | |
| N3 | method | Model 1 调整人口学三项 | Methods | 调整集 | high | |
| N4 | method | Model 2 加入其余基线协变量 | Methods | 全调整 | high | |
| N5 | method | 仅亚组分析剔除分层变量 | Table 4 note | 非全局规则 | high | |
| N6 | method | 仅联合指标做 RCS，结点写在分位 | Methods | 是否分析前预定未说明 | high | |
| N7 | method | 单指标主模型为连续与三分位 | Table 2 | 独立于 RCS | high | |
| N8 | method | VIF 仅评估基线三模型 | Methods | 原文限定 Wave 1 | high | |
| N9 | limitation | 累积或 landmark 模型未报告 VIF | Methods | 限定范围 | high | |
| N10 | claim | 全文未见 DAG、单因素筛选或自动选择报告 | 全文 | 未采用不等于隐瞒 | high | |
| N11 | limitation | 临床调整可能过度或 collider | Limitations | 原文自认 | high | |
| N12 | claim | 暴露构建剔除不等于协变量筛选 | Methods, FI | 澄清 | high | |
| N13 | method | 主分析用分析样本，插补仅敏感性 | Table 6; STROBE | 插补细节不完整 | high | |
| N14 | method | 敏感性扩展实验室协变量 | Table 6 分析 7 | 额外调整集 | high | |
| N15 | method | landmark 模型仍用基线协变量 | Methods | covariates 定义为 baseline | high | |
| N16 | limitation | 三分位切点未报告 | STROBE | 切点不可得 | high | |
| N17 | uncertainty | 是否分析前预定，无独立计划可核 | STROBE; Methods | 仅能依据固定名单 | high | |
| N18 | method | 剖面模型沿用同一调整分层 | Table 3 | Model 1/2 | high | |

## 4. Final Answer Based on Revised Tree

协变量名单在 Methods 中固定给出，Model 1 与 Model 2 分层调整；剖面模型沿用同一分层。未见 DAG、单因素筛选或自动选择的报告。RCS 只用于联合指标，单指标仍走连续与三分位。VIF 只评估基线模型。敏感性另有实验室扩展调整集。是否在分析前预定，原文没有独立统计分析计划可核，只能依据 Methods 固定名单。三分位切点未报告。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| B1 | accepted | N5 限定为亚组 | Table 4 note |
| B2 | accepted | 去掉“预设”措辞 | 无 SAP 证据 |
| B3 | accepted | N10 改为全文未见报告 | 否定性主张 |
| B4 | accepted | 补 landmark 无 VIF | Methods 限定 Wave 1 |
| B5 | partial | 不写死完整病例，改为分析样本 + 插补敏感性 | Methods 未明确 complete-case 原句 |
| B6 | accepted | 删除 N6→N7 | 边方向错误 |
| B7 | accepted | 新增 N17 | Q4 核心判断 |
| 敏感性 7 / 剖面 / 基线协变量 / 切点 | accepted | 新增 N14–N16、N18 | 攻击遗漏项 |

## 6. Remaining Uncertainty

- 主分析对协变量缺失是完整病例还是可用观测，原文未写清。
- 无预注册文件。
- 单指标未做 RCS 的理由未说明。
