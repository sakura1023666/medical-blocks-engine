# AI-A Revised Decision Tree

paper_id: paper_061
question_id: Q1
task_type: literature_decision_tree_reasoning
question: 本研究预设了几个分组/亚型/类别？数量是数据驱动还是先验指定？是否假设了暴露-结局关系的方向（线性、单调、U型）？
source_file: adversarial_lit_reading/chunks/paper_061_racial_ethnic_phthalate_vaccine_nhanes_2026.md
based_on: A_tree_round1_paper_061_Q1.md + B_attack_tree_paper_061_Q1.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Section 2.1 | 儿童年龄窗；种族三分；其他组因样本小排除；IQR 离群 | N1,N2,N3 |
| E2 | Section 2.1 / Fig.S1 | 完整病例纳排链 | N1 |
| E3 | Section 2.2 / 2.5 | 暴露与结局 log2；目的含降偏态与 address nonlinearity；百分比公式 | N5,N5b,N6 |
| E4 | Section 2.6 | 性别/种族分层探索差异 | N7 |
| E5 | Section 2.6 / Results | 五类加和；文中写 post hoc exploratory | N9 |
| E6 | Section 2.7 | qgcomp：全部代谢物单独进入、分位、bootstrap | N10 |
| E7 | Section 2.8 / 3.4 | BKMR；overall 不显著；收敛诊断不理想 | N11,N12 |
| E8 | Results 3.2 | FDR；分层后校正范围原文未明确说明 | N13 |
| E9 | Abstract vs 2.4 | Abstract 调整清单含 BMI/肌酐表述；Methods 最小充分集含种族未并列 BMI；肌酐主要用于尿暴露校正 | Uncertainty |
| E10 | Results | 双结局；不同方法显著性不完全一致 | N15 |

## 2. Decision Tree - Mermaid（脱敏框架）

```mermaid
flowchart TD
  N0["Q1: 分组来源与关系形态？"]
  N1["人群框: 年龄窗 + 完整病例 + 离群规则"]
  N2["人口学测量分类: 种族/族裔有限类别"]
  N3["小样本类别排除: 非亚型算法"]
  N4["推断: Methods列出的模型中未见聚类/LCA定K"]
  N5["尺度变换: 双侧 log 变换"]
  N5b["变换目的: 降偏态 + 处理非线性 → 后续在变换尺度建模"]
  N6["单暴露主形态: 双log尺度线性模型 + 倍增百分比解读"]
  N7["分层: 性别与种族/族裔先验分层"]
  N9["暴露加和: 化学结构/来源组; 文称事后探索"]
  N10["混合物qgcomp: 全部单暴露进入分位混合物"]
  N11["混合物BKMR: 允许非线性与交互"]
  N12["结果: overall不显著 + 收敛问题 → 探索"]
  N13["多重比较: FDR; 分层后族范围原文未明确说明"]
  N15["双结局并行: 方法间显著性可不一致"]
  N16["方向: 科学叙事偏负向关联; 统计以估计与CI为准"]
  N0 -->|leads_to| N1
  N0 -->|leads_to| N2
  N2 -->|leads_to| N3
  N0 -->|leads_to| N4
  N0 -->|leads_to| N5
  N5 -->|leads_to| N5b
  N5b -->|leads_to| N6
  N0 -->|leads_to| N7
  N0 -->|leads_to| N9
  N0 -->|leads_to| N10
  N0 -->|leads_to| N11
  N11 -->|supported_by| N12
  N0 -->|leads_to| N13
  N0 -->|leads_to| N15
  N0 -->|leads_to| N16
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | Q1 | — | 根 | high | |
| N1 | method | 分析人群由年龄窗、完整病例与离群规则界定 | Section 2.1, Fig.S1 | 纳排 | high | |
| N2 | method | 种族/族裔为人口学测量分类（非亚型发现） | Section 2.1 | 有限类别 | high | |
| N3 | method | 其他类别因样本小排除 | Section 2.1 | 排他规则 | high | |
| N4 | inference | 基于 Methods 所列方法，未见用聚类/LCA 定类别数 | Methods | 缺席需降级为推断 | medium | absence_inference |
| N5 | method | 暴露与结局做 log 变换 | Section 2.2/2.5 | 变换 | high | |
| N5b | method | 变换目的含降偏态与处理非线性 | Section 2.2 | address nonlinearity | high | |
| N6 | method | 单暴露在双 log 尺度线性建模，系数按倍增百分比解读 | Section 2.5–2.6 | 公式明确 | high | |
| N7 | method | 性别与种族/族裔分层为先验分层 | Section 2.6 | explore differences | high | |
| N9 | method | 化学加和组；文称事后探索 | Section 2.6, Results | post hoc | high | exploratory_grouping |
| N10 | method | qgcomp 混合物含全部单暴露、分位进入 | Section 2.7 | individually | high | |
| N11 | method | BKMR 放宽线性/可加 | Section 2.8 | 标准化 | high | |
| N12 | evidence | overall 不显著且收敛诊断不理想 → 探索 | Section 3.4 | Rhat | high | convergence |
| N13 | method | FDR；分层后多重比较范围原文未明确说明 | Results 3.2 | 不确定性 | medium | fdr_family_unclear |
| N15 | evidence | 双结局并行，跨方法显著性可不一致 | Results | 多终点 | high | |
| N16 | claim | 科学假设偏负向；推断不靠单侧强制 | Abstract/Intro | 叙事 | medium | |

## 4. Answer（脱敏）

1. **类别来源**：人口学分层（性别、有限种族/族裔类别）为**测量/先验分类**；化学加和为**结构先验且文称事后探索**；**不是**聚类定 K（N2–N4,N9）。  
2. **关系形态**：单暴露主分析在变换尺度上按**线性**报告；qgcomp 估分位混合物位移；BKMR **允许**非线性/交互但 overall 与收敛限制其解释（N5–N12）。原文**未**强制 U 型。  
3. **方向**：叙事偏负向关联；统计报告以估计与区间为准（N16）。  
4. **双结局**：两连续结局并行，方法间显著性不必一致（N15）。

## 5. Uncertainty List

- Abstract 与 Methods 协变量清单不一致：Abstract 含 BMI/肌酐表述且未并列种族调整；Methods 最小充分集含种族未并列 BMI；肌酐主要用于尿暴露校正（E9）。  
- 加和组组成与代谢物主列表个别命名需复查（攻击意见指出疑似笔误）。  
- qgcomp 分位数具体 q 与软件默认需实现时核对。  
- 分层后 FDR 族范围原文未明确说明（N13）。

## 6. Risk Tags

- `absence_inference_no_clustering`
- `covariate_list_abstract_methods_mismatch`
- `grouped_exposures_post_hoc`
- `bkmr_convergence_exploratory`
- `dual_outcome_method_disagreement`

## 7. Revision Log

| 攻击项 | 采纳? | 修改 |
|---|---|---|
| N4 缺席论证降级 | 是 | evidence→inference，confidence medium，改表述 |
| N14 协变量误读 + 移出树 | 是 | 移入 Uncertainty；重写差异为 BMI/种族清单与肌酐角色 |
| N9 post hoc + 数量/笔误 | 是 | 标明事后探索；笔误进 Uncertainty |
| N1–N2–N3 边 | 是 | N1/N2 平行自 N0；N3 挂 N2 |
| N5 nonlinearity | 是 | 增 N5b |
| N12 收敛 | 是 | 写入收敛问题 |
| 双结局/方向分支 | 是 | 增 N15、N16 |
| 删 N8 弱 claim | 是 | 删除过度推断节点 |
| FDR 分层族 | 是 | N13 限定 |
