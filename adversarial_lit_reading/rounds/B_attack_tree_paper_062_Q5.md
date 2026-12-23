<!-- glm_call provenance: model=GLM-5.3-Flash | ts=2026-12-23T14:28:08 | request_id=msg_2026122314274520b1dbe2e4f54c14 | usage={"input_tokens": 30238, "output_tokens": 2006, "cache_read_input_tokens": 0, "server_tool_use": {"web_search_requests": 0}, "service_tier": "standard"} | char_len=3690 -->
# AI-B Tree Attack

paper_id: paper_062
question_id: Q5
review_target: @rounds/A_tree_round1_paper_062_Q5.md
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Attack Summary

总体判断：**部分可信**

主要问题：
1. 两个负向断言（N2 无 PH 检验、N9 无 survey 加权）只是“chunk 中未见”，置信度被标为 medium/high 均属过度自信，应标注“需复查全文与补充材料”。
2. N6 把 Shapiro–Wilk 说成“描述统计依赖分布判断”，忠实于原文，但作为对 Q5“参数假设”的回答，它不是模型层面的分布假设——放在假设分支下可能误导读者以为主分析有正态性假设。
3. 遗漏了原文自认的两个关键问题分支：信息性删失/竞争死亡未处理，以及 Model 2 的过度调整/碰撞偏倚风险。
4. N11 称 Rubin 合并“作为敏感性而非主推断”成立，但应补充：敏感性分析 1–5 是逐个插补数据集、分析 8 才是合并，AI-A 的表述略简化。

## 2. Node-level Attacks

| attack_id | target_node | AI-A original claim | critique | original evidence check | suggested revision | severity |
|---|---|---|---|---|---|---|
| A-N1 | N2 | 原文未报告比例风险检验 | 负向断言，正文 chunk 确无 Schoenfeld 结果，但补充材料未见；不能凭 chunk 断定“未报告” | 正文 Limitations 只说首次检出限制 PH 评估；未见检验表（需复查补充材料） | 改为“正文未见 PH 检验结果（补充材料未核查）”，severity 保留，confidence 降为 low | 中 |
| A-N2 | N9 | 未报告抽样权重/PSU/分层估计 | 同为负向断言。正文 Statistical analysis 段确实只字未提权重/PSU，但 CHARLS 惯例含纵向权重；AI-A 结论方向正确但表述应限定为“统计方法段未提及” | 正文 Methods, Statistical analysis 无 survey 估计字样，成立（限正文） | 限定为“正文统计方法段未报告 survey 加权/PSU/分层估计”，保留 limitation 标签 | 中 |
| A-N3 | N6 | 描述统计依赖分布判断 | 准确但被归入“参数假设”分支易误导：Shapiro–Wilk 仅用于选择描述统计量，非 Cox 模型假设 | 原文：'according to their distribution as assessed by graphical inspection and the Shapiro–Wilk test' | 加注“仅用于描述统计量选择，与主模型假设无关” | 低 |
| A-N4 | N4 | 事件时间为区间删失 | 表述正确（原文自认 interval-censored between interviews），但节点名“区间删失”与 claim 混合了事实与推断；原文用首次检出访谈时间做 Cox 事件时间，并未做区间删失似然处理——这是“实际未按区间删失建模”的关键点，AI-A 未点明 | Limitations: 'CMM onset was interval-censored between interviews. Using first detection as the event date…' | 改写为“CMM 真实发生时间为区间删失，但分析以首次检出访谈时间建模，未使用区间删失方法” | 高 |
| A-N5 | N7 | VIF 可接受（共线性假设） | VIF 范围 1.0–2.1 确认；但称“共线性假设”不严谨——VIF 检查的是估计稳定性，非 Cox 的参数假设 | Supp Table 2 成立 | 表述改为“共线性诊断：VIF 1.0–2.1，无提示问题” | 低 |
| A-N6 | N11 | Rubin 合并作为敏感性而非主推断 | 成立，但应说明敏感性 1–5 为逐套插补估计、8 为 Rubin 合并（Table 6 note），且插补仅覆盖协变量缺失、暴露缺失者已在建队时排除（N13），AI-A 未把两层缺失处理串联 | Table 6 note；Results Sensitivity analyses | 在 N11 补充说明插补范围仅限协变量 | 低 |

## 3. Edge-level Attacks

| attack_id | target_edge | critique | suggested revision | severity |
|---|---|---|---|---|
| A-E1 | N2 → supported_by N3 | N3 只支持“PH 难以评估”，不能支持“未做检验”——作者完全可能做了检验但没写在正文；edge 应为 separate_issue 而非 supported_by | 改为 N2 -\|related\| N3 | 低 |
| A-E2 | N2 → N15 | N15（无备选模型）同样是负向断言，需复查原文；且 N5 → N15 的边逻辑不通——聚类肘部选择与“PH 失败后备选模型缺失”无关 | 删除 N5 → N15；N15 标注需复查 | 中 |

## 4. Evidence Problems

- E2 位置准确；但 AI-A 未引用 Limitations 中同样相关的原句：'Death dates… unavailable for evaluating competing mortality, and censoring may be informative'——这是 Q5 中删失假设的核心证据，被遗漏。
- E10 位置准确（STROBE 12c 'Details of the imputation model are incomplete'），N12 成立。
- N15、N2、N9 的“原文未给出/未报告”均应加“需复查补充材料”标记，不应用 high confidence。

## 5. Missing Branches

| missing_branch | 原文依据 | severity |
|---|---|---|
| M1 信息性删失与竞争死亡未处理：死亡日期不可得，删失可能信息性 | Limitations | 高 |
| M2 Model 2 潜在过度调整/碰撞偏倚：原文自认 comorbidity/用药可能在因果通路上 | Limitations: 'overadjustment or collider bias if comorbidity or medication use lies on causal pathways' | 中 |
| M3 ROC/描述比较使用 Wave 1 随访结局，“可使用事件后暴露信息，可能夸大区分度”——同一样本阈值问题之外更严重的设计问题，AI-A 只提了 N14 | Limitations 最后段 | 高 |
| M4 暴露缺失规模未报告（6,868 人因 METS-IR 缺失被排除，占 Wave 1 参与者近四成），选择性偏倚未量化 | Methods, Study design；STROBE 14b partly reported | 高 |

## 6. Required Fixes

1. N4 重写：明确“分析以首次检出时间建模，未使用区间删失方法”，而非仅说事件时间是区间删失。
2. N2/N9/N15 全部降为 low confidence 并标注“需复查补充材料”，负向断言不得标 high/medium。
3. 新增 M1、M3、M4 三个节点：信息性删失/竞争死亡、ROC 用 Wave 1 随访结局与事件后暴露信息、暴露缺失排除规模（6,868/17,708）未讨论选择偏倚。
4. 删除边 N5 → N15；将 N2 → N3 的 supported_by 改为 related。
5. N6 加注 Shapiro–Wilk 仅用于描述统计，不属于主模型参数假设。
6. N11 补充：插补仅针对协变量缺失；敏感性 1–5 为逐套估计，8 为 Rubin 合并（Table 6 note）。