<!-- glm_call provenance: model=GLM-5.3-Flash | ts=2026-12-23T14:29:25 | request_id=msg_202612231428353f03569d24054d3d | usage={"input_tokens": 30116, "output_tokens": 2490, "cache_read_input_tokens": 0, "server_tool_use": {"web_search_requests": 0}, "service_tier": "standard"} | char_len=4705 -->
```markdown
# AI-B Tree Attack

paper_id: paper_062
question_id: Q6
review_target: @rounds/A_tree_round1_paper_062_Q6.md
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Attack Summary

总体判断：**部分可信，需要中等程度修改**。

AI-A 的证据分层（关联 vs. 探索性区分度 vs. 缺失验证）方向正确，且准确抓住了原文自认的关键局限（事件后暴露、同样本阈值）。但存在以下主要问题：
1. N11/N12 是"未报告"型否定主张，AI-A 自己标注 confidence=medium/证据不足，但在 N15 中仍作为高置信结论输入，存在权重不一致。
2. 树中遗漏了原文 Limitations 中多个直接影响"有效性"判断的条目（PH 假设、区间删失、竞争性死亡、过度调整/碰撞偏头、探索性多重比较），使 N15 的论证基础不完整。
3. 敏感性分析 1–5 与 8 的描述有细节混淆风险（N8/N9/N10 表述顺序与 Table 6 对不上）。
4. 未利用原文自带的 STROBE 自查（Supp Table 4 指出摘要 HR 与表格不一致）这一对"证据强度"极相关的证据。

## 2. Node-level Attacks

| attack_id | target_node | AI-A original claim | critique | original evidence check | suggested revision | severity |
|---|---|---|---|---|---|---|
| BA1 | N8 | "敏感性: 排除早期事件" 但 evidence_location 写 Table 6 分析 6，同时 N10 写"分析 1–5,8" | Table 6 中敏感性 6 确实是排除两年内 CMM，位置正确；但注意排除早期事件主要针对**累积暴露/landmark 模型**（累积行 HR 回到 1.50），对基线模型几乎无变化——AI-A 未区分这一不对称性，而这恰恰提示基线分析可能存在反向因果残留 | Table 6：基线行各敏感性均 ~1.43；累积行敏感性 6–7 为 1.50，其余 1.31 | 在 N8 中补充"排除早期事件仅对累积暴露估计有实质影响" | 中 |
| BA2 | N9 | "增加实验室协变量" 位置写"Table 6 分析 7" | 正确，但同样存在不对称：实验室协变量仅改变累积行（1.50 vs 1.31），基线行不变。AI-A 的"方向检查"概括掩盖了点估计的实质差异 | 同上 | 补充限定：敏感性 6–7 使累积 METS-IR-FI 的 HR 从 1.31 回升至与主表一致的 1.50，说明插补或事件后暴露可能是主分析 1.50 的偏倚来源之一 | 高 |
| BA3 | N11 | "无内部重抽样验证" | 从 chunk 中确实未出现 bootstrap/交叉验证，主张成立；但这是"未做"而非"未报告"，且对一篇**关联性队列研究**而非预测建模研究，缺少内部验证不应作为同等权重的缺陷。TRIPOD 只是被"inform by"，不是预测模型研究 | Methods："Reporting of these analyses was informed by TRIPOD guidance" | 降级为 low/medium，并改写为"作为探索性 ROC 分析未做内部验证" | 中 |
| BA4 | N12 | "无 E-value 或阴性对照" | "未报告"属实，但阴性对照/E-value 对此类队列研究并非标准要求；把二者并列作为 validity 缺陷属于标准过严。且原文 Limitations 已明确承认残余混杂、反向因果、选择偏倚，AI-A 未引用这些原文自认的局限作为替代证据 | Strengths and limitations 段落 | 改写为"原文自认残余混杂与反向因果可能，且未提供定量敏感性（如 E-value）"，保留高严重度但换证据来源 | 中 |
| BA5 | N15 | "有效性证据对主关联支持有限…预测未充分验证" | 结论方向合理，但 confidence 标 high 不当：(a) 依赖 N11/N12 两个 medium 的"未报告"节点；(b) 未纳入 PH 假设、区间删失、竞争性死亡、过度调整等 Limitations 证据；(c) STROBE 自查披露摘要 HR 与表格不一致，直接影响证据可信度评级，树中完全缺失 | Supp Table 4 item 1b；Limitations 段 | 将 N15 拆为两条：关联有效性（medium-high，方向稳健但点估计对插补/事件后暴露敏感）与预测有效性（low，明确未验证）；confidence 降为 medium | 高 |
| BA6 | N2 | "探索性区分度: AUC / DeLong / NRI" | 遗漏了原文同样承认的"多重探索性比较"问题——六个分数、多个 DeLong 与 NRI 检验均为 nominal P，无校正 | Limitations："multiple exploratory comparisons also limit interpretation" | 在 N2 中补加多重比较未校正的限定 | 中 |

## 3. Edge-level Attacks

| attack_id | target_edge | critique | suggested revision | severity |
|---|---|---|---|---|
| BE1 | N4 → N5 (leads_to) | N5（事件后暴露）不依赖于 N4（同样本阈值/二元状态），二者是并列的两个独立偏倚来源，都源自"ROC 结局定义用 Wave 1 随访期状态而累积暴露用到 Wave 3"。leads_to 暗示因果/推导链，不成立 | 改为 N4 与 N5 并列，均 `limitation` 指向 N2 或共同指向一个"ROC 偏倚汇聚节点" | 中 |
| BE2 | N2 → N3 (leads_to) | 决策曲线与 AUC 同属探索性判别评估，是并列而非推导；且决策曲线基于同样本阈值下的标准化净获益，同样受 N4/N5 偏倚影响，AI-A 未把此偏倚传到 N3 | 改为并列边，并从 N4/N5 加 limitation 边指向 N3 | 中 |
| BE3 | N1 → N8/N9/N10 (leads_to) | 敏感性分析并非由"主证据是 Cox 关联"这一 claim 推导出来的结论，而是对 N1 的稳健性检验。leads_to 语义应为 `tested_by` | 更换边标签 | 低 |

## 4. Evidence Problems

- **EP1（E6/N10）**：AI-A 写"插补合并后方向一致，但累积联合指标点估计低于主分析"，位置标 Discussion。实际该信息在 Results 的 Sensitivity analyses 段与 Table 6 都有，且 Discussion 只重复累积行。需将位置改为 "Results, Sensitivity analyses; Table 6"。
- **EP2（遗漏证据）**：Supplementary Table 4（STROBE 自查）item 1b 明确写 "Association estimates in the abstract differ from those in the revised tables"。这是评估"证据强度"时的重要内证，AI-A 证据图完全没有收录。
- **EP3（遗漏证据）**：原文 Limitations 中 "Clinical adjustment may introduce overadjustment or collider bias" 直接影响主关联 HR 的可解释性，是 N15 关联有效性判断的关键输入，未被纳入。
- **EP4（E8）**：N11/N12 的 evidence_location 仅写 "Methods"，"未报告"类主张的证据应为全文检索结果，建议标注为"全文未见（需复查补充材料）"——补充材料内容在 chunk 中仅部分可见。

## 5. Missing Branches

- **MB1（高）**：PH 假设与事件时间定义缺陷：原文明确指出 "Using first detection as the event date limits assessment of the underlying hazard and the proportional-hazards assumption"，且未报告 PH 检验。这是主关联有效性的直接威胁，应新增 limitation 节点指向 N15。
- **MB2（高）**：竞争风险与信息性删失：死亡数据不可用，"censoring may be informative"。对老年队列 CMM 结局，这是有效性证据强度的重要限定。
- **MB3（中）**：区间删失与医疗接触影响诊断概率（ ascertainment bias），影响结局判定效度。
- **MB4（中）**：亚组/交互分析（Table 4）作为有效性证据的一部分被完全遗漏；其中基线分析在降糖药使用者中 HR=1.05 (0.81–1.35)，是关联稳健性的重要反例信号，应作为"关联方向并非在所有亚组一致"的分支。
- **MB5（低）**：STROBE 自查披露的摘要-表格数值不一致（EP2）。

## 6. Required Fixes

1. **N15 降级并拆分**：区分"关联有效性"（方向稳健但受插补/事件后暴露/过度调整影响，confidence=medium）与"预测有效性"（明确未验证，AI-A 原判断保留）。
2. **修正 N8/N9**：写明敏感性 6–7 仅改变累积暴露估计（1.31→1.50），并讨论这提示主分析 1.50 可能含事件后暴露带来的偏倚，而非简单"方向一致"。
3. **新增 limitation 节点**：PH 假设未检验/事件时间为首次检出、竞争性死亡与信息性删失、过度调整/碰撞偏头、多重探索性比较未校正，全部指向 N15。
4. **修正边语义**：BE1（N4→N5 并列）、BE2（N2 与 N3 并列且共享 ROC 偏倚来源）、BE3（敏感性边改为 tested_by）。
5. **补充证据**：STROBE 自查的摘要-表格不一致（Supp Table 4, item 1b）纳入证据图；N11/N12 改为"全文及可见补充材料中未报告（需复查完整补充材料）"。
6. **新增亚组反例分支**：Table 4 中降糖药使用者 HR=1.05，作为关联稳健性的限定。
```