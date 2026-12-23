<!-- glm_call provenance: model=GLM-5.3-Flash | ts=2026-12-23T14:27:19 | request_id=msg_20261223142655f267623eeba748c1 | usage={"input_tokens": 30139, "output_tokens": 1994, "cache_read_input_tokens": 0, "server_tool_use": {"web_search_requests": 0}, "service_tier": "standard"} | char_len=3146 -->
# AI-B Tree Attack

paper_id: paper_062
question_id: Q4
review_target: @rounds/A_tree_round1_paper_062_Q4.md
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Attack Summary

总体判断：**部分可信**。主干（协变量名单固定、Model 1/2 分层、无自动变量选择、VIF 检查、RCS 仅对联合指标）与原文一致，Provisional Answer 中“是否预先确定”的谨慎表述合理。但存在若干节点表述过度、边关系错误、以及遗漏关键分支（敏感性分析的额外调整集、cumulative/landmark 模型的 VIF 未评估、三分位切点未报告）需要修正。

主要问题：
1. N6→N7 边的逻辑方向错误，N7 不是从 N6 推出的。
2. N10“未报告筛选”属否定性主张，证据定位为 Methods 不当，应为全文级缺失证据，且不应暗示作者隐瞒。
3. 遗漏敏感性分析 7 的额外生化调整集，这是协变量逻辑的重要分支。
4. N8 的 VIF 仅覆盖 Wave 1 模型，cumulative/landmark 模型未评估，AI-A 未指出该局限。

## 2. Node-level Attacks

| attack_id | target_node | AI-A original claim | critique | original evidence check | suggested revision | severity |
|---|---|---|---|---|---|---|
| B1 | N5 | “分层变量剔出调整集” | 表述正确但应限定为 Table 4 亚组分析（Model 2 except stratifying variable），非全局规则 | Table 4 note 支持原文说法 | 改为“仅亚组分析中剔除” | 低 |
| B2 | N6 | “结点分位预设” | 原文写 knots at 5/35/65/95 percentiles，是方法描述；“预设”暗示分析前锁定，原文未提供统计分析计划证据，属轻度过度引申 | Methods, Statistical analysis | 改为“结点固定于 5/35/65/95 分位（原文未说明是否分析前预定）” | 中 |
| B3 | N10 | “原文未报告 DAG / 单因素筛选 / 自动选择” | 否定性主张成立，但 AI-A 把 evidence_location 写为 Methods，实际是全文无此类报告；且不应与“limitation”混淆——这是研究者未采用某方法，非论文缺陷本身 | 全文核查（需复查 Supp 材料确认无补充筛选流程） | evidence_location 改为“全文”；claim 区分“未采用”与“缺失报告”两种含义 | 中 |
| B4 | N8 | “基线三模型分别评估 VIF” | 正确但需限定：原文明确 VIF 仅针对 **Wave 1 exposure models**，cumulative/landmark 模型的共线性未评估，AI-A 树未呈现此局限 | “VIFs were assessed separately for the three Wave 1 exposure models” | 补充限定分支：cumulative/landmark 模型无 VIF 报告 | 中 |
| B5 | N13 | “主分析样本规则另写” | 表述含糊：原文主分析用 complete-case（Table 2 基于 4,859 分析样本），插补是敏感性分析，AI-A 未明确主分析为完整病例分析 | Methods; Table 6 | 改为“主分析为可用样本；MICE 插补仅用于敏感性分析（5 套数据集，Rubin's rules 合并）” | 中 |

## 3. Edge-level Attacks

| attack_id | target_edge | critique | suggested revision | severity |
|---|---|---|---|---|
| B6 | N6 → N7 | N7（单指标主模型为 per-SD 与三分位）由 Table 2 直接支持，不是从“仅联合指标做 RCS”推出的；此边方向误导 | 改为 N7 独立连接 N4 或 N0，evidence 为 Table 2 | 高 |
| B7 | N1 → N3 与 N3 → N4 | 边成立，但树未体现“是否预先确定”这一 Q4 核心判断节点；模型分层是分析策略，不直接证明分析前预定 | 增加 N1 →（no SAP evidence）→ 判断节点“预设定不可验证，仅 Methods 名单固定” | 中 |
| B8 | N0 → N12 | N12 是 FI 构建细节，与 Q4“协变量筛选”仅间接相关，应标 distractor/clarification 边而非 leads_to | 边标签改为 clarifies（防止误读为协变量筛选证据） | 低 |

## 4. Evidence Problems

- E5 引用 “Fig. 4” 作为 RCS 证据可接受，但 AI-A 用其支持“预设”表述（见 B2）。
- E7 的 location 不准确（见 B3）。
- E10 说“缺失处理部分报告，插补模型细节不完整”——STROBE 12c 确为 "Partly reported"，准确；但 AI-A 未引用 STROBE item 11 指出**三分位切点未报告**（"Tertile cut points are unavailable"），这与 Q4 建模逻辑直接相关，属证据遗漏。

## 5. Missing Branches

1. **敏感性分析 7**：进一步调整 LDL-C、TC、CRP、肌酐、尿酸——这是一个额外的协变量扩展模型，直接属于“建模逻辑”范畴，树完全遗漏。
2. **K-means 类别作为暴露分类**（Table 3）使用同一套 Model 1/2 调整集，但树未说明 profile 模型沿用同一调整逻辑。
3. **协变量测量时点**：所有协变量为 Wave 1 基线测量，cumulative/landmark 模型仍用 Wave 1 协变量（AI-A 的 U3 已提及但未进树）。
4. **Table 1 按结局分组的比较**：虽非筛选手段，但读者可能误以为存在数据驱动的变量选择；建议加 clarification 节点。

## 6. Required Fixes

1. 删除或改向 N6→N7 边（高）。
2. 修正 N10 的 evidence_location 与否定性主张的措辞（中）。
3. 补充敏感性分析 7 的额外调整集分支，及 cumulative/landmark 模型无 VIF 的限定（中）。
4. N13 明确主分析为完整病例分析、插补仅敏感性（中）。
5. 增加“是否预先确定”的显式判断节点，注明无独立 SAP/预注册证据，仅 Methods 固定名单可作依据（中）。
6. N2 补充三分位切点未报告的 STROBE 证据（低）。