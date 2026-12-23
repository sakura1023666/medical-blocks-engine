# AI-A Decision Tree Round 1

paper_id: paper_062
question_id: Q1
task_type: literature_decision_tree_reasoning
question: 本研究预设了几个分组/亚型/类别？数量是数据驱动还是先验指定？是否假设了暴露-结局关系的方向（线性、单调、U型）？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Study design; Fig. 1 | 两套分析队列：基线队列（随访自 Wave 1）与 Wave 3 landmark 队列；基线队列要求 0 或 1 个结局组分 | N1,N2 |
| E2 | Methods, CMM outcome | 结局为至少 2/3 个组分；基线已患多病共存者被排除，分析针对新发 | N2,N3 |
| E3 | Methods, Statistical analysis; Table 1 | Table 1 按随访期间是否记录到新发结局二分（No / Incident），属结局状态分组，非聚类亚型 | N3,N4 |
| E4 | Methods, K-means; Fig. 2A–C | 对每个暴露指数，用两波原尺度配对值做 K-means；候选 1–10 类，用组内平方和肘部图目视，保留 3 组，并称为 exploratory description | N5,N6,N7 |
| E5 | Methods, Statistical analysis; Table 2 | 连续暴露按 1-SD 进入 Cox；另做三分位（最低档参照）并用有序类别做趋势检验 | N8,N9,N10 |
| E6 | Methods, Statistical analysis; Table 3 | 两波剖面模型以 Class 1 为参照 | N7,N11 |
| E7 | Methods, RCS; Fig. 4; Results, RCS | 仅对联合指标做 RCS-Cox；结点为暴露分布第 5/35/65/95 百分位；报告 overall 与 nonlinearity；两图均 P-nonlinear < 0.001，曲线随暴露升高而上升，低分段更陡 | N12,N13,N14 |
| E8 | Methods, Subgroup; Table 4 | 亚组按年龄 <60 / ≥60 及其他临床/用药二分，属先验分层，非数据驱动亚型 | N15 |
| E9 | Results, Baseline and cumulative associations | 最高三分位相对最低三分位 HR>1，且趋势检验显著；连续每 1-SD HR>1 | N9,N10,N16 |
| E10 | Discussion | 作者复述联合指标呈正向非线性，并区分三分位/剖面与连续尺度 | N13,N16 |
| E11 | Supplementary STROBE 11 / 16b | 三分位切点未在当前报告中给出 | N8 |
| E12 | Methods, Covariates | 教育四档、城乡、婚姻、吸烟/饮酒当前与否等为测量分类，非研究亚型 | N17 |

## 2. Decision Tree - Mermaid

```mermaid
flowchart TD
  N0["Q1: 分组来源与关系形态？"]
  N1["两套随访队列: 基线起点 vs landmark 起点"]
  N2["结局定义: 多组分达到阈值即事件; 基线已达标者排除"]
  N3["描述分组: Table1 按是否新发事件二分"]
  N4["该二分是结局状态, 不是暴露亚型"]
  N5["暴露剖面: 两波配对值 K-means"]
  N6["候选类数 1-10 + 肘部目视"]
  N7["保留 3 类, 文称 exploratory; Class1 参照"]
  N8["连续暴露另切三分位; 切点样本依赖且未报告"]
  N9["三分位: 最低档参照 + 有序趋势检验"]
  N10["连续: 每 1-SD 的 Cox HR"]
  N11["剖面: Class2/3 vs Class1"]
  N12["联合指标 RCS: 检验非线性"]
  N13["结果: overall 与 nonlinearity 均显著; 正向升高"]
  N14["未预设 U 型或保护阈值; 低分段更陡"]
  N15["亚组: 年龄二分及其他临床二分, 先验指定"]
  N16["主叙事: 暴露越高风险越高; 三分位单调趋势"]
  N17["人口学/行为分类是协变量编码, 非亚型发现"]
  N18["限制: K=3 依赖目视肘部, 无 BIC/轮廓系数报告"]
  N19["限制: 单指标未做 RCS, 线性/非线性未在主文逐一检验"]

  N0 -->|leads_to| N1
  N1 -->|because| N2
  N2 -->|leads_to| N3
  N3 -->|supported_by| N4
  N0 -->|leads_to| N5
  N5 -->|leads_to| N6
  N6 -->|leads_to| N7
  N0 -->|leads_to| N8
  N8 -->|leads_to| N9
  N0 -->|leads_to| N10
  N7 -->|leads_to| N11
  N0 -->|leads_to| N12
  N12 -->|supported_by| N13
  N13 -->|leads_to| N14
  N0 -->|leads_to| N15
  N9 -->|supported_by| N16
  N10 -->|supported_by| N16
  N11 -->|supported_by| N16
  N0 -->|leads_to| N17
  N6 -->|limitation| N18
  N12 -->|limitation| N19
```

## 3. Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 分组来源与暴露-结局形态假设 | Q1 | 本题根节点 | high | |
| N1 | method | 分析分成基线队列与 landmark 队列两套时间原点 | Methods; Fig. 1 | 论文明确两套队列 | high | |
| N2 | claim | 结局按组分计数阈值定义；基线已满足者排除 | Methods, CMM outcome | 新发定义 | high | |
| N3 | method | Table 1 按随访中是否新发事件二分描述 | Table 1 | 两列 No vs Incident | high | |
| N4 | claim | Table 1 二分是结局状态分组，不是暴露亚型 | Table 1 表题 | 列由结局状态定义 | high | |
| N5 | method | 两波暴露剖面用 K-means，输入为原尺度配对值 | Methods, K-means | 每个指数分别聚类 | high | |
| N6 | method | 候选 1–10 类，用 WCSS 肘部图 | Methods, K-means; Fig. 2A–C | 原文写 visual inspection | high | |
| N7 | claim | 保留 3 类并称 exploratory；参照为 Class 1 | Methods; Table 3 | 类数由肘部目视保留 | high | 方法误读 |
| N8 | method | 连续暴露另做三分位；切点样本依赖且未报告 | Table 2; STROBE 16b | 有 T1/T2/T3，无切点数值 | high | 证据不足 |
| N9 | method | 三分位最低档参照，并做有序趋势检验 | Methods, Statistical analysis | P for trend | high | |
| N10 | method | 连续暴露按 1-SD 估计 Cox HR | Methods, Statistical analysis | per SD | high | |
| N11 | method | 剖面模型比较 Class 2/3 与 Class 1 | Table 3 | Class 1 参照 | high | |
| N12 | method | 仅联合指标做 RCS-Cox 检验非线性 | Methods, RCS; Fig. 4 | 两面板、四结点 | high | |
| N13 | evidence | 联合指标 overall 与 nonlinearity 均显著，曲线随暴露上升 | Results, RCS | 两图 P<0.001 | high | |
| N14 | claim | 原文未预设 U 型；描述为正向非线性、低分段更陡 | Results, RCS; Discussion | 未见保护性下降段作为主结论 | medium | 逻辑跳跃 |
| N15 | method | 亚组为年龄及其他临床/用药先验二分 | Table 4 | Age <60 / ≥60 等 | high | |
| N16 | claim | 主结果方向为暴露越高、事件风险越高 | Table 2–3; Results | 连续 HR>1，高三分位 HR>1 | high | 因果过度 |
| N17 | claim | 教育/城乡/婚姻/烟酒分类是协变量编码 | Methods, Covariates | 非聚类亚型 | high | |
| N18 | limitation | K=3 来自目视肘部，原文未报告 BIC/轮廓系数 | Methods, K-means | 仅 WCSS elbow | high | 证据不足 |
| N19 | limitation | 主文 RCS 只针对联合指标，单指标非线性原文未同样报告 | Methods, RCS | 原文只写联合指标两面板 | high | 可迁移性不足 |

## 4. Provisional Answer

本研究同时使用了几套**不同来源**的分组，不能笼统说成“数据驱动亚型”或“全部先验指定”：

1. **结局状态二分**（描述表）：按随访中是否新发事件，先验由结局定义产生。
2. **暴露三分位**：组数 3 为研究者先验指定；切点由样本分布决定，但当前报告未给出切点。
3. **两波 K-means 剖面**：候选类数 1–10 后，依据肘部图**目视**保留 3 类，作者称为 exploratory description。这不是完全先验拍板，也不是用 BIC/轮廓系数自动选定；属于“搜索范围数据驱动 + 最终类数目视确定”。
4. **亚组二分**：年龄及其他临床/用药分层为先验指定。
5. **协变量分类**（教育四档等）是测量编码，不是研究亚型。

关系形态方面：主分析用每 1-SD 的 Cox 与三分位趋势，隐含“越高风险越高”的方向；联合指标另用 RCS 检验非线性。结果显示正向关联且非线性显著，曲线低分段更陡。原文**没有**把 U 型或保护阈值作为预设假设。单指标是否非线性，主文未用同样的 RCS 报告。观察性 Cox 关联不能写成因果证明。

## 5. Uncertainty List

- U1: 肘部“目视保留 3 类”的判定标准原文未给出可复现规则。
- U2: 三分位切点未报告。
- U3: K-means 随机种子、nstart、是否标准化，原文未明确说明。
- U4: 三个指数各自保留 3 类，是否共用同一肘部判断，原文写 “for each index” 但未展示是否三类结构相同。
- U5: 线性 per-SD 与 RCS 非线性并存时，主推断以哪一个为准，原文未明确指定唯一主形态。

## 6. Follow-up Questions

1. 三个指数的肘部图是否都在 K=3 出现拐点，还是统一沿用联合指标的 K？
2. 三分位是在各分析队列内分别切割，还是全样本切割后带入 landmark？
3. RCS 参照值是预先指定还是样本中位数/其他规则？
4. 单指标若也存在非线性，per-SD 线性项是否仍可作为主报告？
