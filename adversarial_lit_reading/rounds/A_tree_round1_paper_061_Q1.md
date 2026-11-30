# AI-A Decision Tree Round 1

paper_id: paper_061
question_id: Q1
task_type: literature_decision_tree_reasoning
question: 本研究预设了几个分组/亚型/类别？数量是数据驱动还是先验指定？是否假设了暴露-结局关系的方向（线性、单调、U型）？
source_file: adversarial_lit_reading/chunks/paper_061_racial_ethnic_phthalate_vaccine_nhanes_2026.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Section 2.1 | 年龄限制为儿童（&lt;18，分析 6–17）；种族/族裔先验三分：White / Black / Hispanic；其他种族因样本小排除；IQR×3 剔离群 | N1,N2,N3 |
| E2 | Section 2.1 / Fig.S1 | 纳排为完整病例链（缺失暴露/抗体/肌酐→种族限制→离群），非聚类定 K | N1,N4 |
| E3 | Section 2.5–2.6 | 暴露与结局均 log2；单化学物线性回归；效应写成倍增暴露的百分比变化公式 | N5,N6 |
| E4 | Abstract / 2.6 / Results | 性别、种族/族裔分层为预设亚组探索异质性，非数据驱动亚型发现 | N7,N8 |
| E5 | Section 2.6–2.7 | 父系/功能加和（LMW/HMW/ΣDEHP/个人护理/抗雄激素）为化学结构先验分组，非聚类 | N9 |
| E6 | Section 2.7 | qgcomp：混合物分位数（文中写 deciles）+ bootstrap；估计总体混合物效应方向 | N10 |
| E7 | Section 2.8 / Results | BKMR 允许非线性与交互；主文报告 overall 无显著，作探索 | N11,N12 |
| E8 | Results 3.2 | 多重比较用 FDR；部分名义显著在 FDR 后不显著 | N13 |
| E9 | Abstract Methods vs 2.4 | Abstract 写调整含 BMI、creatinine；Methods 2.4 最小充分集写 age/sex/PIR/race；肌酐用于暴露校正 | N14 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q1: 分组来源与关系形态假设？"]
  N1["人群框: 儿童完整病例 + IQR离群规则"]
  N2["种族三分: White/Black/Hispanic 先验"]
  N3["排除其他种族: 样本小 — 先验便利"]
  N4["非数据驱动亚型: 无LCA/聚类定K"]
  N5["尺度: 暴露与结局 log2"]
  N6["主形态: 单化学物线性回归 + 倍增百分比解读"]
  N7["分层: 性别 / 种族 先验指定"]
  N8["目的: 异质性描述而非定亚型"]
  N9["暴露加和: 化学结构/来源先验组"]
  N10["混合物1: qgcomp 分位混合物效应"]
  N11["混合物2: BKMR 允许非线性与交互"]
  N12["BKMR: 主文总体不显著 → 探索性"]
  N13["推断: FDR 校正多重比较"]
  N14["不确定性: Abstract与Methods协变量清单不完全一致"]
  N0 -->|leads_to| N1
  N1 -->|because| N2
  N2 -->|because| N3
  N1 -->|supported_by| N4
  N0 -->|leads_to| N5
  N5 -->|leads_to| N6
  N0 -->|leads_to| N7
  N7 -->|because| N8
  N0 -->|leads_to| N9
  N0 -->|leads_to| N10
  N0 -->|leads_to| N11
  N11 -->|limitation| N12
  N6 -->|if| N13
  N0 -->|limitation| N14
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | Q1 分组与关系形态 | — | 根 | high | |
| N1 | method | 分析人群由年龄窗+完整病例+IQR 规则界定 | Section 2.1, Fig.S1 | 最终 n=387 | high | |
| N2 | method | 种族/族裔三类为先验分类 | Section 2.1 | White/Black/Hispanic | high | |
| N3 | method | 其他种族排除因样本小 | Section 2.1 | 非算法选类 | high | |
| N4 | evidence | 未见聚类/LCA 定类别数 | Methods 全文 | 原文未说明亚型发现 | high | |
| N5 | method | 双侧 log2 变换 | Section 2.5 | 降偏态 | high | |
| N6 | method | 单化学物默认线性（log2 尺度） | Section 2.6 | 百分比公式 | high | |
| N7 | method | 性别与种族分层预设 | Section 2.6, Results | 分层表/图 | high | |
| N8 | claim | 分层服务于差异描述 | Abstract, Introduction | 健康差异框架 | medium | |
| N9 | method | 加和暴露按化学先验 | Section 2.6 | LMW/HMW/ΣDEHP 等 | high | |
| N10 | method | qgcomp 估混合物总体方向 | Section 2.7 | bootstrap CI | high | |
| N11 | method | BKMR 放宽线性/可加 | Section 2.8 | 标准化暴露 | high | |
| N12 | evidence | BKMR 总体无统计显著 | Results | 探索 | high | |
| N13 | method | FDR 处理多代谢物检验 | Results 3.2 | q-value | high | |
| N14 | limitation | BMI/肌酐是否入回归调整清单文内不一致 | Abstract vs 2.4 | 原文未完全对齐 | medium | 迁移风险 |

## 4. Answer（绑定证据）

1. **分组/类别数量与来源**：种族/族裔 **3 类先验指定**（White/Black/Hispanic），性别 2 类；另有化学加和 **5 类先验组**。**不是**数据驱动定 K（E1,E4,E5,E4）。  
2. **关系形态**：单化学物在 log2 尺度上按 **线性回归** 报告；qgcomp 估混合物分位位移；BKMR **允许**非线性与交互但主文 overall 不显著（E3,E6,E7）。原文**未**预先声明必须为 U 型。  
3. **方向假设**：科学假设偏 **负向**（更高邻苯 ↔ 更低抗体），但统计上以估计与 CI 为准，非单侧强制（Abstract, Introduction）。

## 5. Uncertainty List

- Abstract 写调整 BMI 与 creatinine，Methods 2.4 最小充分集未并列 BMI；肌酐主要用于尿暴露校正——迁移时须统一。  
- qgcomp「deciles」与常见 q=4 表述并存风险：以 Methods 2.7 用词为准，实现时核对软件默认。  
- 分层是否预先注册：原文未明确说明 SAP。

## 6. Risk Tags

- `prior_strata_not_data_driven`  
- `covariate_list_abstract_methods_mismatch`  
- `bkmr_exploratory_null_overall`
