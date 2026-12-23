<!-- glm_call provenance: model=GLM-5.3-Flash | ts=2026-12-23T14:21:57 | request_id=msg_2026122314212710e7f5116aca420a | usage={"input_tokens": 31317, "output_tokens": 2292, "cache_read_input_tokens": 0, "server_tool_use": {"web_search_requests": 0}, "service_tier": "standard"} | char_len=3907 -->
```markdown
# AI-B Tree Attack

paper_id: paper_062
question_id: Q1
review_target: @rounds/A_tree_round1_paper_062_Q1.md
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Attack Summary

总体判断：**部分可信（需小幅修改）**。决策树对五套分组（结局二分、三分位、K-means 三类、亚组二分、协变量编码）的拆分基本准确，方向假设部分（per-SD 线性 + 联合指标 RCS 非线性）也基本正确。但存在对 RCS 曲线形态的过度泛化、K-means 聚类与「轨迹」表述的混淆风险、以及遗漏的方向假设分支。

主要问题：
1. 「两图均低分段更陡」缺乏 Panel A 的原文支撑。
2. 未指出 Table 1/原文把 K-means 结果称为 "trajectory class"，与两波配对聚类的实质不符（AI-A 用「剖面」是对的，但应攻击原文术语以防止下游误读）。
3. 遗漏「趋势检验本身隐含单调/有序假设」这一方向假设节点。
4. N7 的 risk_tag「方法误读」指向不明，属于自标可疑但内容正确。

## 2. Node-level Attacks

| attack_id | target_node | AI-A original claim | critique | original evidence check | suggested revision | severity |
|---|---|---|---|---|---|---|
| ATK-N13-1 | N13 / N14 | 「两图均 P<0.001，曲线低分段更陡」 | 原文「rose more steeply at lower cumulative scores and more gradually at higher scores」只针对 **cumulative METS-IR-FI（Fig. 4B）**；Panel A（Wave 1 METS-IR-FI）的形态在文字中未逐段描述，仅报告显著性。「两图均低分段更陡」是对 Panel A 的过度泛化。 | Results, RCS 段落；需复查 Fig. 4A 图形本身才能确认 Panel A 形态 | 改为「Fig. 4B 明确低分段更陡；Fig. 4A 仅报告整体与非线性 P<0.001，形态需看图确认」 | 中 |
| ATK-N07-1 | N7 | 保留 3 类、称 exploratory；risk_tag 标「方法误读」 | 节点内容正确（原文 Visual inspection of the elbow plots supported retaining three groups… exploratory description），但 risk_tag「方法误读」与其自身 claim 矛盾，指向不明，会被下游误读为该节点被判定有误。 | Methods, K-means | 删除或改 risk_tag 为「无」/「目视判定不可复现」 | 低 |
| ATK-N16-1 | N16 | 「主结果方向为暴露越高风险越高」 | 内容正确，但「单调趋势」应归因于**三分位有序趋势检验这一设计选择**——p-for-trend 显著不等于经验证的单调剂量反应；联合指标 RCS 显示高段趋缓（饱和），与严格单调线性不完全一致。AI-A 在 N14 部分提及，但 N16 未加限定。 | Table 2 note；Results RCS 段 | N16 补充限定：「方向为正向；趋势检验为有序类别设计，非严格单调的经验证明；RCS 显示高段斜率趋缓」 | 中 |
| ATK-N11-1 | N11 | 剖面模型比较 Class 2/3 vs Class 1 | 正确，但需补充：Table 3 分析在 Wave 3 landmark 队列、随访自 Wave 3 起；而 Table 1 / Fig. 2J–L / Fig. 3 下列中 class 与结局的交叉描述使用的是 **Wave 1 随访期结局（含 Wave 2–3 事件，即暴露信息可晚于事件）**。原文 limitations 明确指出这类比较可 overstate separation。AI-A 树未标注此时间不一致。 | Table 1 note; Discussion limitations | N11 补充「Table 3 = landmark 随访；Table 1/Fig 2J–L/Fig 3 下列 = Wave 1 随访结局，存在 immortal-time 型偏倚，原文自认」 | 中 |

## 3. Edge-level Attacks

| attack_id | target_edge | critique | suggested revision | severity |
|---|---|---|---|---|
| ATK-E13-14 | N13 → N14 | 该边由「两图均低分段更陡」支撑，但如 ATK-N13-1 所述，此描述仅对 Panel B 有文字证据。 | 将边证据限定为 Fig. 4B；Panel A 部分标注「需复查图形」。 | 中 |
| ATK-E9-16 | N9 → supported_by → N16 | 三分位结果支撑「正向」成立，但被同时用于暗示「单调趋势」；trend test 是模型内有序编码假设，非独立证据。 | 拆分：N9 支撑「正向、T3>T1」；单调性仅作为设计隐含假设单独成节点。 | 中 |
| ATK-E6-18 | N6 → limitation → N18 | 正确且证据充分（原文只报 WCSS elbow；STROBE 11 亦自认部分报告）。无需修改。 | 保留。 | — |

## 4. Evidence Problems

1. **E10（Discussion）被用于支撑 N13/N16**：Discussion 是复述，非独立证据；RCS 形态应以 Results 段与 Fig. 4 为唯一证据源。低。
2. **术语混淆风险**：原文 Table 1 将 K-means 结果称 "trajectory class"，但输入仅为两波配对值、未拟合任何轨迹模型（无 latent class growth / group-based trajectory）。AI-A 正确使用「剖面」表述，但应在树中显式攻击原文术语，防止下游读者把 3 类当作「轨迹亚型」并错误迁移（severity 中）。
3. **N8/E11 证据准确**：Supplementary STROBE 16b 自认 "Tertile cut points are unavailable"，AI-A 引用正确，无攻击。

## 5. Missing Branches

1. **有序趋势检验的单调假设分支缺失**：p-for-trend 使用 ordered categories，本身即预设了暴露-结局的单调（线性对数风险）关系。这是 Q1 第三问（「是否假设了线性/单调」）的关键答案之一，树中只以 N9 一笔带过（severity 高）。
2. **RCS 曲线「高段趋缓/饱和」分支**：原文明确 cumulative 曲线在高分段更平缓，意味着既非严格线性也非 U 型——AI-A 的 N14 只写了「未预设 U 型」，遗漏「正向上凹转平（递减边际）」这一实际形态描述（severity 中）。
3. **ROC 阈值 19.91 作为「数据驱动切点」与分组的对照**：ROC 的 sample-derived threshold 与三分位切点同为样本依赖切点，可作为「切点来源」分支的补充对照（severity 低）。
4. **反向因果/状态依赖分支**：FI 在 Wave 3 的缺陷积累可能已反映进行中的疾病过程（原文 limitations 自认），这对「暴露分组→结局」方向解读构成限制，树未收录（severity 中）。

## 6. Required Fixes

1. **修改 N13/N14 及对应边**：明确「低分段更陡」仅有 Fig. 4B 文字证据；Fig. 4A 形态标注需复查图形。
2. **新增节点**：三分位有序趋势检验隐含单调性假设（设计层面），并与 RCS 饱和形态（高段趋缓）作显式对照；补充「非严格线性、非 U 型、正向递减边际」作为关系形态的完整回答。
3. **修改 N11**：标注 Table 3（landmark 随访）与 Table 1 / Fig. 2J–L / Fig. 3 下列（Wave 1 随访结局、含事后暴露信息）的时间不一致，引用原文 limitations。
4. **修正 N7 的 risk_tag**，删除「方法误读」这一自相矛盾标签。
5. **新增术语警告节点**：原文 "trajectory class" 实为两波配对 K-means 剖面，非轨迹建模；迁移时应避免当作动态轨迹亚型使用。
```