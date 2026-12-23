<!-- glm_call provenance: model=GLM-5.3-Flash | ts=2026-12-23T14:23:42 | request_id=msg_202612231422582fb509b7ed3b4cdd | usage={"input_tokens": 30244, "output_tokens": 2275, "cache_read_input_tokens": 0, "server_tool_use": {"web_search_requests": 0}, "service_tier": "standard"} | char_len=4442 -->
```markdown
# AI-B Tree Attack

paper_id: paper_062
question_id: Q2
review_target: @rounds/A_tree_round1_paper_062_Q2.md
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Attack Summary

总体判断：部分可信（结构基本正确，但存在若干边方向错误、一个证据引用不精确、一处方法细节遗漏）

主要问题：
1. N7→N8 的推理链把「报告名义 P」直接当作「未做校正」的证明；原文只写了 "Tests were two-sided, with nominal P values reported"，未写 "no correction applied"。结论方向正确但证据强度被高估（N8 的 risk_tag「证据不足」其实是对的，但 confidence 又标 high，自相矛盾）。
2. Mermaid 中 `N8 -->|supported_by| N12` 边方向有问题：N12（限制节自认）支撑的应是「多重比较未被处理」这一事实，但树里 N8 已经是 limitation，再让 limitation 支撑 limitation 属冗余；真正应支撑 N8 的是 E6（Methods 原文）。
3. N13 的节点声称「乘积是暴露聚合，不是终点主成分」——方向正确，但 Q2 问的是「是否对相关终点做了主成分/复合终点聚合」。树的回答只覆盖了「没做 PCA/复合终点」，遗漏了原文中一个直接相关的设计细节：FI 构建时主动剔除了糖尿病、心脏病、卒中、高血压以避免与 CMM 定义重叠（Methods, Frailty index; Supp Table 1）。这是「多终点-多暴露重叠」处理的关键节点，不应缺失。

## 2. Node-level Attacks

| attack_id | target_node | AI-A original claim | critique | original evidence check | suggested revision | severity |
|---|---|---|---|---|---|---|
| A-N1 | N8 | 原文未做多重比较校正（confidence: high） | 原文只报告 "Tests were two-sided, with nominal P values reported"，属「未提及校正」的沉默证据，不等价于「明确声明不做校正」。AI-A 自己也打了 risk_tag「证据不足」，与 confidence high 矛盾 | Methods（Page 7）确实仅有 nominal P 表述；Limitations 提到 "multiple exploratory comparisons also limit interpretation" | confidence 降为 medium，改写为「原文未报告任何多重比较校正方法，且限制节自认多重探索比较限制解释」 | 中 |
| A-N2 | N2 | 组分用于定义复合终点，主文未分别建模 | 表述正确，但遗漏了更强的原文证据：FI 的 32 个候选缺陷中主动剔除糖尿病、心脏病、卒中（及高血压），明确目的是 "to reduce direct overlap with the CMM definition"。这是处理暴露-结局定义重叠的直接方法学决策，与 Q2「多层暴露如何处理」高度相关 | Methods, Frailty index（Page 3）；Supp Table 1 note | 新增节点：FI 剔除与 CMM 重叠的组分以避免结局污染（Methods; Supp Table 1） | 高 |
| A-N3 | N3 | 补充表给组分负担，不是主终点族 | 正确，但应补充 Supp Table 3 中疾病组合计数为 NA——原文自己也未报告组分特异的 CMM 组合，这是 Q2 follow-up 2「复合终点是否掩盖组分特异关联」的直接原文证据 | Supp Table 3, "Disease combinations at first CMM ascertainment: NA" | N3 补充：「原文未报告各疾病组合的 CMM 计数（NA）」 | 中 |
| A-N4 | N10 | 判别/再分类/决策曲线标 exploratory | 正确但遗漏一个更严重的原文自认问题：ROC/决策曲线/Table 1 的比较使用 Wave 1 cohort follow-up 期间记录的 CMM 状态，「can use exposure information collected after an event and can overstate apparent separation or discrimination」（Limitations）。这不只是多重比较问题，还存在信息泄露导致的过拟合 | Limitations（Page 15） | N10 补充限制：判别分析存在事后暴露信息可重叠事件的偏倚，原文自认可能夸大区分度 | 高 |
| A-N5 | N6 | 两套时间原点 | 正确。但注意 Wave 3 landmark 排除了基线已有 0–1 组分的入组者中 Wave 2/3 发病者，两队列事件数与人群不同（416 vs 309），「同一暴露族跨两队列重复检验」的膨胀风险比树中表述更具体 | Methods; Fig. 1 | 无需修改，建议 N14 量化时引用两队列事件数差异 | 低 |

## 3. Edge-level Attacks

| attack_id | target_edge | critique | suggested revision | severity |
|---|---|---|---|---|
| A-E1 | N7 → N8 | 「报告名义 P」是必要非充分证据；且原文的 exploratory 标签（N9/N10）本身就是一种对多重性的口头缓解措施，树中未体现这条支路（N9/N10 → N8 的关系缺失） | 增加 N9 → N12、N10 → N12 的边，说明 exploratory 标签是原文对多重性的处理方式之一 | 中 |
| A-E2 | N8 → supported_by → N12 | limitation 支撑 limitation，证据指向错误。N8 的原文证据应是 E6（Methods 的 nominal P）+ Limitations 引言 | 改为 N8 supported_by E6（Methods）；N12 作为 N8 的 corroborating limitation | 低 |
| A-E3 | N8 → leads_to → N14 | N14 是研究者推断，非原文结果，标「逻辑跳跃」正确；但边标签 leads_to 会诱导读者以为是原文因果链 | 边标签改为 `inferred_risk`，并在 N14 中注明 family-wise error 未被原文量化 | 中 |
| A-E4 | N4 → supported_by → N13 | N13 说的是「乘积是暴露聚合不是终点 PCA」，它支撑的是 N4 中「第三个指数」的性质，而非三个指数并行的整体事实。边的指向过宽 | 边改为 N4(乘积分支) supported_by N13，或拆分 N4 | 低 |

## 4. Evidence Problems

1. E6 引文准确（"Tests were two-sided, with nominal P values reported"），但被用于证明一个否定性结论（「未校正」），证据类型应为 absence-of-evidence，需降级。
2. E10 引文不完整：原文为 "Same-sample threshold selection, censoring, and multiple exploratory comparisons also limit interpretation"——AI-A 只取了多重比较部分，遗漏了同一样本阈值选择与删失两个并列限制，而这两个限制同样影响 I 类错误与判别膨胀的解读（影响 N10、N12）。
3. 未引用 Supp Table 3 的 NA 组合计数（见 A-N3）。

## 5. Missing Branches

1. **暴露-结局重叠处理**：FI 构建剔除 4 个 CMM 相关组分（Methods; Supp Table 1）——直接回答「多层暴露如何避免与多终点定义纠缠」，树中完全缺失（对应 A-N2）。
2. **Exploratory 标签作为多重性的软处理**：原文用 exploratory 标注亚组、K-means 聚类、ROC/决策曲线，这是对多重比较的定性而非定量应对，应作为独立节点连入 N8/N12。
3. **交互检验的多重性**：Table 4 有 11 个亚组 × 2 个暴露 × 交互 P 值，其中 4 个名义显著（P<0.01/0.03/0.03/0.01），这是 N14「膨胀风险」最直接的量化例证，树中未使用。
4. **复合终点 vs 组分特异终点**：原文未对糖尿病/心脏病/卒中分别建模，也未报告组合计数（Supp Table 3 NA），是回答 Q2「是否对相关终点聚合」的否定性证据，应显式成节点。

## 6. Required Fixes

1. 将 N8 的 confidence 降为 medium，改写为「未报告任何校正方法 + 限制节自认」，并修正 N8 的证据指向 E6（Methods）而非 N12。
2. 新增节点：FI 剔除 CMM 重叠组分（Methods; Supp Table 1）及「未做组分特异建模、组合计数 NA」（Supp Table 3）。
3. 修正 `N8 -->|supported_by| N12` 边，并补充 N9/N10（exploratory 标签）到 N12 的支路；N14 的边标签改为 `inferred_risk` 并引用 Table 4 的 4 个名义交互 P 值作为膨胀实例。
4. 在 N10 补充原文自认的判别分析信息泄露限制（Limitations：可使用事件后暴露信息、夸大区分度）。
```