# AI-A Revised Decision Tree

paper_id: paper_062
question_id: Q1
task_type: literature_decision_tree_reasoning
question: 本研究预设了几个分组/亚型/类别？数量是数据驱动还是先验指定？是否假设了暴露-结局关系的方向（线性、单调、U型）？
source_file: adversarial_lit_reading/chunks/paper_062_liu2026_metsir_fi_cmm_charls.md
based_on: A_tree_round1_paper_062_Q1.md + B_attack_tree_paper_062_Q1.md
revision_source:
  - original_tree: @rounds/A_tree_round1_paper_062_Q1.md
  - attack_file: @rounds/B_attack_tree_paper_062_Q1.md
  - paper: @chunks/paper_062_liu2026_metsir_fi_cmm_charls.md

## 1. Revised Evidence Map

| evidence_id | location | evidence_summary | used_by_node |
|---|---|---|---|
| E1 | Methods, Study design; Fig. 1 | 基线队列与 landmark 队列两套时间原点 | N1 |
| E2 | Methods, CMM outcome | 结局按组分计数阈值；基线已达标者排除 | N2 |
| E3 | Table 1 | 按随访是否新发事件二分描述 | N3,N4 |
| E4 | Methods, K-means; Fig. 2A–C | 两波原尺度配对 K-means；候选 1–10；肘部目视保留 3 类；exploratory | N5,N6,N7 |
| E5 | Table 1 / Table 3 行名 | 原文把 K-means 类别写成 trajectory class，但方法节只描述两波配对聚类 | N20 |
| E6 | Methods, Statistical analysis; Table 2 | 连续每 1-SD Cox；三分位最低档参照；有序类别趋势检验 | N8,N9,N10,N21 |
| E7 | Methods; Table 3 | 剖面模型 Class 1 参照；landmark 随访 | N11 |
| E8 | Methods, RCS; Results, RCS; Fig. 4 | 仅联合指标 RCS；两图 overall 与 nonlinearity 均显著；低分段更陡的文字只针对 cumulative 面板 | N12,N13,N14 |
| E9 | Table 4 | 年龄及其他临床/用药先验二分亚组 | N15 |
| E10 | Results; Table 2–3 | 连续与高三分位方向为正向关联 | N16 |
| E11 | STROBE 16b | 三分位切点未报告 | N8 |
| E12 | Methods, Covariates | 教育等为协变量编码 | N17 |
| E13 | Discussion, Strengths and limitations | Table 1、Fig. 2J–L、Fig. 3 下两行及 ROC 使用 Wave 1 随访结局，可能用到事件后的暴露信息；反向因果与 Wave 3 缺陷可能反映已启动病程 | N22,N23 |
| E14 | Table 5; Fig. 5 | ROC 样本衍生阈值属于另一类样本依赖切点 | N24 |

## 2. Revised Decision Tree - Mermaid

> 脱敏：图中不出现具体疾病名、指标名、数值、样本量。

```mermaid
flowchart TD
  N0["Q1: 分组来源与关系形态？"]
  N1["两套随访队列: 基线起点 vs landmark 起点"]
  N2["结局: 多组分达阈值即事件; 基线已达标者排除"]
  N3["描述分组: 按是否新发事件二分"]
  N4["该二分是结局状态, 不是暴露亚型"]
  N5["暴露剖面: 两波配对值聚类"]
  N6["候选类数搜索 + 肘部目视"]
  N7["保留固定类数, 文称 exploratory; 最低类参照"]
  N20["术语警告: 原文 trajectory 用语不等于轨迹模型"]
  N8["连续暴露另切三分位; 组数先验, 切点样本依赖且未报告"]
  N9["三分位: 最低档参照; 支撑正向与最高档对照"]
  N21["有序趋势检验: 设计上隐含单调假设, 非独立经验证明"]
  N10["连续: 每标准差 Cox, 设计上为对数风险线性"]
  N11["剖面模型用 landmark 随访"]
  N22["描述/ROC 图用基线随访结局, 原文自认可夸大分离"]
  N12["仅联合指标做样条, 检验非线性"]
  N13["两图 overall 与 nonlinearity 均显著"]
  N14["形态: 正向非线性; 高段趋缓的文字证据仅限累积面板"]
  N15["亚组二分: 先验指定"]
  N16["主方向: 暴露越高风险越高; 非线性故非严格线性"]
  N17["人口学分类是协变量编码"]
  N18["限制: 类数目视判定, 无信息准则报告"]
  N19["限制: 单指标未同样做样条"]
  N23["限制: 观察性; 反向因果与病程重叠"]
  N24["对照: 判别分析另有样本衍生切点"]

  N0 -->|leads_to| N1
  N1 -->|because| N2
  N2 -->|leads_to| N3
  N3 -->|supported_by| N4
  N0 -->|leads_to| N5
  N5 -->|leads_to| N6
  N6 -->|leads_to| N7
  N7 -->|limitation| N20
  N0 -->|leads_to| N8
  N8 -->|leads_to| N9
  N9 -->|leads_to| N21
  N0 -->|leads_to| N10
  N7 -->|leads_to| N11
  N11 -->|limitation| N22
  N0 -->|leads_to| N12
  N12 -->|supported_by| N13
  N13 -->|leads_to| N14
  N0 -->|leads_to| N15
  N9 -->|supported_by| N16
  N10 -->|supported_by| N16
  N11 -->|supported_by| N16
  N14 -->|contradicted_by| N16
  N0 -->|leads_to| N17
  N6 -->|limitation| N18
  N12 -->|limitation| N19
  N16 -->|limitation| N23
  N8 -->|leads_to| N24
```

## 3. Revised Node Table

| node_id | node_type | claim | evidence_location | evidence_summary | confidence | risk_tag |
|---|---|---|---|---|---|---|
| N0 | question | 分组来源与暴露-结局形态假设 | Q1 | 本题根节点 | high | |
| N1 | method | 分析分成两套时间原点队列 | Methods; Fig. 1 | 论文明确两套队列 | high | |
| N2 | claim | 结局按组分阈值定义；基线已满足者排除 | Methods, outcome | 新发定义 | high | |
| N3 | method | 描述表按是否新发事件二分 | Table 1 | 结局状态列 | high | |
| N4 | claim | 该二分不是暴露亚型 | Table 1 表题 | 列由结局定义 | high | |
| N5 | method | 两波配对值做聚类剖面 | Methods, K-means | 每个指数分别聚类 | high | |
| N6 | method | 候选类数搜索后看肘部图 | Methods; Fig. 2 | visual inspection | high | |
| N7 | claim | 保留固定类数并称 exploratory | Methods; Table 3 | 目视保留 | high | |
| N20 | limitation | 原文 trajectory 用语不等于拟合了轨迹模型 | Table 1 行名 vs Methods | 方法节只写聚类 | high | 方法误读 |
| N8 | method | 三分位组数先验，切点未报告 | Table 2; STROBE 16b | 有档位无切点 | high | 证据不足 |
| N9 | method | 三分位最低档参照，支撑正向对照 | Table 2 | 高档 HR 高于参照 | high | |
| N21 | claim | 有序趋势检验在设计上隐含单调假设 | Methods, Statistical analysis | ordered categories | high | 逻辑跳跃 |
| N10 | method | 连续暴露按标准差进入 Cox | Methods | per SD | high | |
| N11 | method | 剖面主模型用 landmark 随访 | Table 3 | 自 landmark 起随访 | high | |
| N22 | limitation | 部分描述图用基线随访结局，原文自认可夸大分离 | Limitations | 含事件后暴露信息 | high | |
| N12 | method | 仅联合指标做样条非线性检验 | Methods, RCS | 两面板 | high | |
| N13 | evidence | 两图 overall 与 nonlinearity 均显著 | Results, RCS | 非线性显著 | high | |
| N14 | claim | 正向非线性；高段趋缓文字仅针对累积面板 | Results, RCS | 基线面板只报 P 值 | medium | 证据不足 |
| N15 | method | 亚组为先验二分 | Table 4 | 年龄等分层 | high | |
| N16 | claim | 主方向为暴露越高风险越高，但非线性意味着非严格线性 | Table 2–3; Fig. 4 | 正向且非线性 | high | 因果过度 |
| N17 | claim | 人口学分类是协变量编码 | Methods, Covariates | 非亚型发现 | high | |
| N18 | limitation | 类数目视判定，原文未报告信息准则 | Methods, K-means | 仅肘部 | high | 证据不足 |
| N19 | limitation | 主文样条只针对联合指标 | Methods, RCS | 单指标未同样报告 | high | 可迁移性不足 |
| N23 | limitation | 观察性设计，存在反向因果与病程重叠 | Limitations | 原文自认 | high | |
| N24 | method | 判别分析另有样本衍生切点，与三分位切点来源不同 | Table 5 | sample-derived threshold | medium | |

## 4. Final Answer Based on Revised Tree

分组不能收成单一来源：

1. 结局状态二分：由是否新发事件定义，用于描述。
2. 暴露三分位：组数先验为 3，切点样本依赖且未报告；有序趋势检验在设计上隐含单调假设。
3. 两波聚类剖面：候选类数搜索后目视保留固定类数，作者称为 exploratory；原文 trajectory 用语不等于轨迹模型。
4. 亚组二分：先验指定。
5. 协变量分类：测量编码，不是亚型。

关系形态：连续模型按标准差进入 Cox，设计上是对数风险线性；三分位趋势检验预设有序方向；联合指标样条显示正向非线性。累积面板文字写明低分段更陡、高分段趋缓，因此既非严格线性，也不是 U 型。基线面板只报告 overall 与 nonlinearity 显著，形态需看图确认。部分描述图使用了可能晚于事件的暴露信息，原文限制节已承认。观察性关联不能写成因果。

## 5. Revision Log

| critique_id | accepted_or_rejected | action | reason |
|---|---|---|---|
| ATK-N13-1 / ATK-E13-14 | accepted | N14 改为仅累积面板有“低段更陡”文字证据 | Results 原文该句紧跟 cumulative 面板 |
| ATK-N07-1 | accepted | 删除 N7 的“方法误读”标签 | 原标签与正确 claim 矛盾 |
| ATK-N16-1 / ATK-E9-16 | accepted | 新增 N21；N16 改为正向但非严格线性 | 趋势检验是有序编码设计 |
| ATK-N11-1 | accepted | 新增 N22，区分 landmark 主模型与描述图时间原点 | Limitations 原文明确 |
| 术语 trajectory | accepted | 新增 N20 | Table 1 行名与 Methods 聚类描述并存 |
| 缺失单调假设分支 | accepted | 新增 N21，severity 高原文对应 | Q1 要求判断是否假设方向 |
| 高段趋缓分支 | accepted | N14 写入递减边际 | Results 累积面板原文 |
| ROC 切点对照 | accepted | 新增 N24 | Table 5 确有 sample-derived threshold |
| 反向因果分支 | accepted | 新增 N23 | Limitations 原文 |
| Discussion 作独立证据 | accepted | N13/N16 改绑 Results/Table | Discussion 只是复述 |

## 6. Remaining Uncertainty

- 肘部目视保留类数的可复现规则原文未给出。
- 三分位切点未报告。
- 聚类种子、是否标准化，原文未明确说明。
- 基线联合指标样条面板的分段斜率，正文未逐段描述。
- 线性 per-SD 与样条并存时，原文未指定唯一主形态。
