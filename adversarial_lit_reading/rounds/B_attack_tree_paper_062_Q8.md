<!-- glm_call provenance: model=GLM-5.3-Flash | ts=2026-12-23T14:31:12 | request_id=msg_20261223143046bc04c97b50264a75 | usage={"input_tokens": 30323, "output_tokens": 2030, "cache_read_input_tokens": 0, "server_tool_use": {"web_search_requests": 0}, "service_tier": "standard"} | char_len=3277 -->
```markdown
# AI-B Tree Attack

paper_id: paper_062
question_id: Q8
review_target: @rounds/A_tree_round1_paper_062_Q8.md
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Attack Summary

总体判断：部分可信。主结构（哪些可复用、哪些必须改写）方向正确，但多处把「可复用」说成「原样套用」过于绝对，且遗漏若干复现必需的改编分支（三分位切点不可得、插补模型细节不完整、实验室资格判定的波次差异、聚类随机性等）。

主要问题：
- 决策树未体现原文自认的不可复现点（STROBE 11/16b：三分位切点未报告）。
- 「统计骨架可原样套用」（N12）与 N4 的「探索性 ROC 需限定」存在张力，骨架中含不可照搬成分。
- 缺少对描述性泄露范围（Table 1、Fig 2J–L、Fig 3 下两行均用 Wave 1 随访结局）的完整迁移限制。

## 2. Node-level Attacks

| attack_id | target_node | AI-A original claim | critique | original evidence check | suggested revision | severity |
|---|---|---|---|---|---|---|
| A-N4a | N4 | 「三分位…可复用」 | 原文 STROBE 自查 11、16b 明确「Tertile cut points are unavailable」；复现者无法得到与原文相同的三分位边界，只能用本地分布重新切分 | Supp Table 4 item 11/16b「Not reported」 | 改为「三分位策略可复用，切点必须按本地分布重算，不得照抄任何已发布数值」 | 高 |
| A-N4b | N4 | 「插补敏感性可复用」 | 原文 MICE 插补模型细节不完整（STROBE 12c「Details of the imputation model are incomplete」），复现只能自建插补模型 | Supp Table 4 item 12c | 补充限定：插补框架可复用，插补模型变量集与 m=5 需本地自行设定并登记差异 | 中 |
| A-N4c | N4 | 「RCS 可复用」 | RCS 节点位于 5/35/65/95 百分位，reference 值 5.25/21.86 是本地样本分布的产物；本地样本不同则 knot 与参考值必然不同 | Methods, Statistical analysis; Fig 4 | 改为「RCS 策略可复用；knot 百分位规则照搬，knot 位置与参考值必须本地重算」 | 中 |
| A-N3 | N3 | 「两波聚类可复用」 | K-means 类数靠「visual inspection of elbow plots」的主观判断，且聚类存在随机初始化/种子问题；「可复用」未提示可复现性风险 | Methods, K-means | 补充：K=3 依原文肘部图，但本地肘部可能不同；需固定种子并报告本地肘部图 | 中 |
| A-N12 | N12 | 「统计骨架可原样套用」 | 与 A-N4a/b/c 冲突：三分位切点、插补模型、RCS 参数均非原样；「原样」过度 | 综合 | 改为「模型结构（Cox/模型 1–2 调整集）可原样，参数与切点按本地数据重算」 | 高 |
| A-N8 | N8 | 「按原文公式与单位重算暴露」 | 基本成立，但漏掉一点：METS-IR 需 mg/dL 输入，CHARLS 发布值为 mmol/L 须换算——这本身就是「必须改写」的具体清单项 | Methods, METS-IR | 在 N8 补充单位换算（葡萄糖 TG mg/dL 换算）作为必做步骤 | 中 |
| A-N5/N6 | N5,N6 | 「本地实际 N 写实」 | 成立。补充原文分层信息：Supp Table 3 多项 NA（基线 0/1 病数、组合不可得），复现报告可能比原文更细，属合理增量 | Supp Table 3 | 无需修改，可在 N6 加注：本地可报告原文标 NA 的分层计数 | 低 |

## 3. Edge-level Attacks

| attack_id | target_edge | critique | suggested revision | severity |
|---|---|---|---|---|
| A-E1 | N4 → N11 | N11 称「亚组切点按原文」，但亚组变量（年龄 <60/≥60、用药）切点在原文确有给出，且 P for interaction 为探索性——边应标注「探索性结果复现时不得过度解读」 | 在 N11 加 risk_tag：exploratory | 低 |
| A-E2 | N2 → N12 | 两套时间原点「可复用」→「骨架原样套用」跳跃过事件时点定义（区间删失、以访谈年月计算、首次检出为事件日），这是复现中最易出错的环节之一 | 插入节点：事件时间定义（Waves 2–5 首次检出、访谈年月差）必须逐步照抄 | 高 |
| A-E3 | N3 → N9 | N9 只提「按原文条目重算 FI」，但边缺少「资格筛选依赖 FI/METS-IR 完整性」这一定性：6,868 人因 METS-IR 数据不足被排除，本地血检缺失模式若不同将改变整个队列 | 在 N8/N9 边上补充分支：缺失驱动的纳排是本地差异最大来源 | 高 |

## 4. Evidence Problems

- N10 的范围不完整：泄露问题不限于 ROC。原文 Limitations 明确 Table 1、Fig 2J–L、Fig 3 下两行同样使用 Wave 1 随访结局且可能用到事件后暴露。决策树仅把泄露挂在 N10（ROC），建议扩展 N10 或新增节点覆盖全部描述性泄露分析。
- 证据定位基本准确，未发现凭空引用。

## 5. Missing Branches

1. **抽样权重分支**：U3 已列出但未进树。CHARLS 为多阶段概率抽样，原文未加权；复现需决策「跟随原文未加权」并在局限性说明——应作为显式节点。
2. **血糖/ HbA1c 资格判定仅限 Waves 1 与 3**（Methods, CMM outcome）；Waves 2、4、5 仅问卷+用药。复现时若误在各波使用实验室标准会改变事件判定——关键分支，缺失。
3. **区间删失与竞争风险**：原文明示死亡/失访信息不可得、删失可能 informative。复现写作时不能声称解决了这些局限——缺失。
4. **中位随访 9 年的计算口径**：原文未给出算法，属「需自行重建并登记」项——缺失。
5. **聚类可复现性（种子/迭代）**：见 A-N3。

## 6. Required Fixes

1. 修改 N4/N12：把「原样套用」限定为「模型结构与调整集原样；切点、knot、插补模型、类数判断按本地数据重算」（高）。
2. 新增节点：事件时间定义（首次检出为事件日、访谈年月差、区间删失、各波血糖实验室标准仅限 W1/W3）（高）。
3. 扩展 N10 泄露分支至 Table 1 / Fig 2J–L / Fig 3 下两行，且复现报告中同样标注描述性性质（中）。
4. 新增节点：抽样权重口径决策与缺失驱动的纳排差异登记（中）。
5. N8 补充 mg/dL 单位换算步骤（中）。
```