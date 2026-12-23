# GLM attack input
paper_id: paper_062
question_id: Q1
question: 本研究预设了几个分组/亚型/类别？数量是数据驱动还是先验指定？是否假设了暴露-结局关系的方向（线性、单调、U型）？

## AI-A draft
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


## Paper chunk
# Page 1

RESEARCH | Article in Press
https://doi.org/10.1186/s12933-026-03467-8
This Article in Press is shared early to give you faster access to new research. It is citable and carries a permanent DOI. 
The final edited version will replace it automatically.
Cardiovascular Diabetology
Cardiovascular Diabetology
Associations of baseline, cumulative exposure, and 
two-wave exposure profiles of the metabolic score for 
insulin resistance, frailty index, and their combined 
measure with incident cardiometabolic multimorbidity 
comprising diabetes, heart disease, and stroke: a 
longitudinal analysis of CHARLS
Dandan Liu · Peng Wang · Xueliang Qi · Jun Min · Min Yin · Weiping Chen · Xinming Luo · 
Jianglong Tu · Binbin Zhou
Received: 29 September 2026 / Accepted: 1 December 2026
© The Author(s) 2026
Abstract
Background  Insulin resistance and frailty may both be associated with cardiometabolic multimorbidity (CMM). 
We examined the associations of the metabolic score for insulin resistance (METS-IR) and the frailty index (FI) 
with incident CMM, assessing the two measures individually and jointly.
Methods  We used data from the China Health and Retirement Longitudinal Study. Cardiometabolic multimor­
bidity (CMM) was defined as the presence of at least two of three conditions (diabetes or hyperglycaemia, heart 
disease, and stroke). Multivariable Cox models assessed the associations of baseline measures with incident 
CMM. Cumulative exposures and K-means exposure profiles were derived from measurements at Waves 1 and 3, 
and their associations with subsequent CMM were evaluated using a Wave 3 landmark analysis. Restricted cubic 
splines assessed nonlinear associations. Exploratory receiver operating characteristic (ROC) analyses evaluated 
the ability of each index to discriminate CMM status, and DeLong tests compared areas under the curve (AUCs).
Results  In the baseline cohort, CMM was first recorded in 416 of 4,859 participants over a median follow-up of 9 
years. In the landmark cohort, CMM was first recorded after the landmark in 309 of 4,752 participants. Per stan­
dard-deviation increase in METS-IR, FI, and the combined score (METS-IR-FI), adjusted hazard ratios (HRs) 
were 1.28, 1.35, and 1.42 for baseline measures and 1.36, 1.49, and 1.50 for cumulative measures, respectively. 
The 95% confidence intervals (CIs) for baseline and cumulative METS-IR-FI were 1.32–1.53 and 1.37–1.65, 
respectively. In the landmark cohort, the adjusted HR for METS-IR-FI Class 3 versus Class 1 was 4.71 (95% CI, 
3.30–6.72). Baseline and cumulative METS-IR-FI both showed positive nonlinear associations with CMM (both 
P for nonlinearity < 0.001). In the exploratory ROC analysis using CMM status recorded over Wave 1 follow-up, 
the AUC for cumulative METS-IR-FI was 0.76 (95% CI, 0.73–0.78), compared with 0.72 for cumulative FI and 
0.68 for cumulative METS-IR (both DeLong P < 0.05).

# Page 2

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Conclusions  In a cohort of middle-aged and older Chinese adults, higher baseline and cumulative METS-IR, FI, 
and METS-IR-FI were associated with a higher risk of incident CMM. CMM hazards also differed across two-
wave exposure profiles, supporting further evaluation of repeated metabolic and frailty assessments for CMM 
risk assessment.
Keywords  Cardiometabolic multimorbidity · Metabolic score for insulin resistance · Frailty index · 
Cumulative exposure · Two-wave exposure profiles · CHARLS
Introduction
Cardiometabolic multimorbidity (CMM) describes the coexistence of two or more cardiometabolic conditions. 
Its associations with mortality and functional or cognitive outcomes have been documented in several popula­
tions [1–4]. In Chinese cohorts, CMM has also been examined in relation to adiposity and lifestyle [5–9], cogni­
tive frailty and lipid measures [10, 11], physical function and body composition [12–15], and renal or metabolic 
markers [16, 17].
Insulin resistance is one pathway linking glycaemic and lipid abnormalities with cardiometabolic disease. 
METS-IR combines glucose, triglycerides, high-density lipoprotein cholesterol (HDL-C), and body mass index 
(BMI) [18]. Studies have examined METS-IR in relation to CMM and related outcomes [19–22]. In CHARLS, 
Yang et al. found that baseline METS-IR, the mean of two measurements, and the duration of elevated METS-
IR were associated with incident CMM [23]. Other cohorts have evaluated longitudinal metabolic profiles and 
related measures [24–27]. In CHARLS and the English Longitudinal Study of Ageing, Pan et al. examined base­
line and repeated measurements of a product of the triglyceride-glucose index and a cholesterol ratio [28].
Frailty captures the accumulation of functional, clinical, and psychosocial deficits [29–33]. Observational 
studies link insulin resistance surrogates with frailty progression [34–38], and both frailty and metabolic risk 
have been examined in relation to incident cardiometabolic conditions [39–43]. Joint metabolic and frailty indi­
ces have been investigated in studies of cardiovascular events and CMM [44–48].
We assessed whether METS-IR, FI, and their product were associated with subsequent CMM in CHARLS. We 
examined each index at Wave 1 and evaluated the corresponding cumulative exposures and two-wave profiles in 
a Wave 3 landmark cohort.
Methods
Study design and participants
CHARLS is a longitudinal survey of Chinese adults aged 45 years or older and their spouses, recruited through 
multistage probability sampling [49]. In the analytic cohort, Wave 1 interviews occurred from June 2011 through 
March 2012, and Wave 3 interviews from July 2015 through January 2016. Of the 17,708 Wave 1 participants, 
5,078 had prevalent CMM or insufficient information to establish CMM status. After sequential exclusions of 
903 participants with insufficient FI data and 6,868 with insufficient METS-IR data, 4,859 participants entered 
the baseline cohort (Fig. 1). Eligibility at Wave 1 required zero or one CMM component. Incident CMM was first 
assessed at Wave 2 in 2013 and was ascertained through Wave 5.
The Wave 3 landmark cohort required complete exposure data at both waves, continued observation at Wave 
3, and no CMM recorded through that visit. Participants with CMM first recorded at Wave 2 or Wave 3 were 
excluded from the landmark risk set. Follow-up began at each participant’s Wave 3 assessment, with subsequent 
CMM ascertained at Waves 4 and 5.

# Page 3

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
METS-IR
Glucose, triglycerides, and HDL-C were obtained from the Wave 1 and Wave 3 CHARLS blood files. CHARLS 
recorded fasting status at venous blood collection. The Wave 1 protocol requested an overnight fast, and plasma 
was separated locally, frozen, and transported for central laboratory testing. Glucose, triglycerides, and HDL-C 
were assayed by enzymatic colorimetry, with daily quality-control testing and external quality assessment. 
CHARLS describes the Wave 3 collection, processing, and assays in its blood biomarker documentation [49, 50]. 
The published METS-IR equation is [ln(2 × fasting glucose + triglycerides) × BMI] / ln(HDL-C), with laboratory 
inputs expressed in mg/dL and BMI in kg/m², as described by Bello-Chavolla et al. [18].
Frailty index
FI was constructed using the deficit-accumulation approach [29–31]. Of 32 candidate deficits, diabetes, heart 
disease, and stroke were excluded to reduce direct overlap with the CMM definition. Hypertension was excluded 
because of its close relation to cardiometabolic burden. The 28 retained items cover chronic conditions, sensory 
function, self-rated health, daily activities, mobility, mood, and cognition (Supplementary Table 1). Binary defi­
cits were coded 0 or 1, depressive symptoms were scored using the CESD-10 threshold, and cognitive impairment 
Fig. 1  Participant selection for the Wave 1 baseline and Wave 3 landmark cohorts. Note. The baseline cohort comprised 
4,859 participants. Of these, 107 with CMM first identified at Wave 2 or Wave 3 were excluded from the Wave 3 risk set. 
The landmark cohort comprised 4,752 participants and contributed 309 incident CMM events through Wave 5. CMM, car-
diometabolic multimorbidity. FI, frailty index. METS-IR, metabolic score for insulin resistance

# Page 4

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
contributed a continuous deficit score from 0 to 1. The sum of deficit scores was divided by 28. FI ranged theoreti­
cally from 0 to 1, with higher values denoting greater frailty.
Combined measure and cumulative exposure
METS-IR-FI is the product of METS-IR and FI and summarises metabolic and frailty burden on the scales used 
in this study. For each measure X, cumulative exposure was calculated as [(X₁ + X₃)/2] × (t₃ − t₁), with elapsed 
time in years calculated from the interview year and month. This is a trapezoidal estimate of the area under the 
exposure curve between assessments and corresponds to linear interpolation between the observations. A longer 
interval increases the estimated cumulative score at a given two-wave mean. Longitudinal studies have used 
related time-integrated measures [21, 51–53].
CMM outcome
CMM was defined as the presence of at least two of three conditions, diabetes or hyperglycaemia, heart disease, 
and stroke [8, 9, 23]. Heart disease and stroke were ascertained at all five waves from questionnaire reports of 
physician diagnoses. Diabetes or hyperglycaemia was identified from a reported physician diagnosis or glucose-
lowering medication use. At Waves 1 and 3, available fasting plasma glucose ≥ 7.0 mmol/L or glycated hae­
moglobin ≥ 6.5% also qualified. Event time for the Cox analysis was the interval from the applicable starting 
assessment to the first interview at which CMM was identified, calculated from the interview year and month. 
Participants without recorded CMM were right-censored at the end of their recorded follow-up.
Covariates
Baseline covariates comprised age, sex, marital status, residence, education, smoking, alcohol use, liver disease, 
kidney disease, dyslipidaemia, hypertension, and current use of glucose-lowering, antihypertensive, or lipid-low­
ering medication. Education was grouped as below primary, primary, middle school, or high school and above. 
Residence was classified as urban or rural, marital status as married or other, and smoking and drinking as current 
or not current. The Wave 1 health questionnaire included physician-diagnosis items for hypertension, dyslipidae­
mia, liver disease other than fatty liver or tumours, and kidney disease other than tumours. The analysis used the 
recorded baseline disease indicators and separate treatment indicators. Comorbidity and treatment variables were 
included in the expanded model to account for differences in clinical status at baseline.
K-means two-wave exposure profiles
For each index, K-means used the paired Wave 1 and Wave 3 values on their original scale. Candidate solutions of 
one to ten clusters were examined using total within-cluster sums of squares. Visual inspection of the elbow plots 
supported retaining three groups as an exploratory description of the observed pairs [28, 54]. The three groups 
are designated Classes 1–3. Figure 2 shows the paired exposure values, the group means at each assessment, and 
the proportion with CMM recorded over Wave 1 cohort follow-up.
Statistical analysis
Continuous variables were summarised as mean (standard deviation) or median (interquartile range), according 
to their distribution as assessed by graphical inspection and the Shapiro–Wilk test. Categorical variables were 
summarised as counts and percentages. Table 1 compares baseline characteristics, Wave 3 measurements, cumu­
lative scores, and profile membership by CMM status recorded during Wave 1 cohort follow-up. Group compari­
sons used tests appropriate to the variable type and distribution.

# Page 5

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Fig. 2  K-means clustering of two-wave exposure profiles. Note. Panels A–C show within-cluster sums of squares by number 
of clusters. Panels D–F show paired Wave 1 and Wave 3 exposure values, and panels G–I show group means at each wave. 
Panels J–L show the proportion with CMM recorded during Wave 1 cohort follow-up, including cases first recorded at 
Waves 2–3. Columns show METS-IR, FI, and METS-IR-FI, respectively. CMM, cardiometabolic multimorbidity. FI, frailty 
index. METS-IR, metabolic score for insulin resistance

# Page 6

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Characteristic
No incident CMM
(n = 4,443)
Incident CMM
(n = 416)
P value
Overall cohort, No.
4,443
416
Age, y
57.77 (8.76)
59.50 (7.88)
< 0.01
Height, m
1.58 (0.08)
1.57 (0.08)
0.20
Weight, kg
58.50 (10.63)
62.73 (11.44)
< 0.01
BMI, kg/m2
23.42 (3.51)
25.28 (3.75)
< 0.01
METS-IR Wave 1
35.26 (8.06)
40.20 (8.85)
< 0.01
METS-IR Wave 3
35.39 (7.39)
39.43 (8.01)
< 0.01
FI Wave 1
0.09 (0.05–0.17)
0.17 (0.09–0.24)
< 0.01
FI Wave 3
0.12 (0.08–0.21)
0.22 (0.14–0.34)
< 0.01
METS-IR-FI Wave 1
3.27 (1.69–5.80)
6.14 (3.55–9.81)
< 0.01
METS-IR-FI Wave 3
4.22 (2.45–7.24)
8.83 (5.45–13.12)
< 0.01
Cumulative METS-IR
140.97 (29.11)
159.22 (31.46)
< 0.01
Cumulative FI
0.45 (0.27–0.73)
0.80 (0.52–1.16)
< 0.01
Cumulative METS-IR-FI
15.67 (9.18–25.99)
31.12 (19.94–46.16)
< 0.01
Sex
< 0.01
  Female
2497 (56.20%)
265 (63.70%)
  Male
1946 (43.80%)
151 (36.30%)
Residence
0.64
  Urban
1435 (32.30%)
139 (33.41%)
  Rural
3008 (67.70%)
277 (66.59%)
Marital status
0.71
  Other
424 (9.54%)
42 (10.10%)
  Married
4019 (90.46%)
374 (89.90%)
Education level
0.44
  Below primary
2121 (47.75%)
216 (51.92%)
  Primary school
995 (22.40%)
85 (20.43%)
  Middle school
913 (20.55%)
78 (18.75%)
  High school or above
413 (9.30%)
37 (8.89%)
Drinking status
0.01
  No
2973 (66.91%)
304 (73.08%)
  Current
1470 (33.09%)
112 (26.92%)
Smoking status
0.02
  No
3147 (70.94%)
318 (76.44%)
  Current
1289 (29.06%)
98 (23.56%)
Liver disease
< 0.01
  No
4287 (96.99%)
391 (94.44%)
  Yes
133 (3.01%)
23 (5.56%)
Kidney disease
< 0.01
  No
4202 (95.02%)
377 (91.28%)
  Yes
220 (4.98%)
36 (8.72%)
Dyslipidemia
< 0.01
  No
3986 (91.67%)
313 (76.16%)
  Yes
362 (8.33%)
98 (23.84%)
Antihypertensive medication use
< 0.01
  No
3703 (83.85%)
272 (65.38%)
  Yes
713 (16.15%)
144 (34.62%)
Glucose-lowering medication use
< 0.01
  No
4323 (98.00%)
368 (89.10%)
  Yes
88 (2.00%)
45 (10.90%)
Lipid-lowering medication use
< 0.01
  No
4159 (95.68%)
351 (85.40%)
  Yes
188 (4.32%)
60 (14.60%)
DM
< 0.01
Table 1  Characteristics and exposure measures in the Wave 1 cohort by observed cardiometabolic multimorbidity status

# Page 7

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Cox proportional hazards models estimated hazard ratios (HRs) and 95% confidence intervals (CIs). In Tables 2 
and 3, models for Wave 1 exposures used follow-up from Wave 1, and models for cumulative exposures and two-
wave profiles used follow-up from the Wave 3 landmark. Continuous exposures were expressed per 1-standard-
deviation increase. Tertile models used the lowest tertile as the reference and tested trend using the ordered 
categories. Profile models used Class 1 as the reference. Model 1 adjusted for age, sex, and marital status. Model 
2 additionally adjusted for residence, alcohol use, smoking, education, liver disease, kidney disease, dyslipi­
daemia, hypertension, and use of glucose-lowering, antihypertensive, and lipid-lowering medications. Variance 
inflation factors (VIFs) were assessed separately for the three Wave 1 exposure models.
The cumulative hazard plots and log-rank comparisons in Fig. 3 use time from Wave 1 in all panels. The groups 
are defined by Wave 1 exposure tertiles, cumulative exposure tertiles, or two-wave profiles.
Restricted cubic spline Cox models examined Wave 1 METS-IR-FI in the Wave 1 cohort, with follow-up from 
Wave 1 and CMM ascertainment at Waves 2–5 (Fig. 4A), and cumulative METS-IR-FI in the Wave 3 landmark 
cohort, with follow-up from Wave 3 and CMM ascertainment at Waves 4–5 (Fig. 4B). Knots were set at the 5th, 
35th, 65th, and 95th percentiles of the corresponding exposure distribution, with reference values of 5.25 and 
21.86, respectively. Wald tests assessed overall and nonlinear associations. The exploratory subgroup models 
used the corresponding follow-up origin for each measure in Table 4: Wave 1 for the Wave 1 score and the Wave 
3 landmark for the cumulative score. Multiplicative interaction terms assessed effect modification. The stratifying 
variable was omitted from the remaining adjustment set.
Sensitivity analyses used five datasets generated by multiple imputation by chained equations for covariates 
with missing data. Model 2 was fitted in each dataset, and log-HRs and their variances were pooled using Rubin’s 
rules. The pooled variance accounts for within- and between-imputation variation. Other analyses excluded par­
ticipants with CMM recorded within two years or further adjusted for low-density lipoprotein cholesterol, total 
cholesterol, C-reactive protein, creatinine, and uric acid. Tests were two-sided, with nominal P values reported. 
Model analyses used R version 4.6.1.
Characteristic
No incident CMM
(n = 4,443)
Incident CMM
(n = 416)
P value
  No
3944 (89.31%)
290 (70.05%)
  Yes
472 (10.69%)
124 (29.95%)
Heart disease
< 0.01
  No
4086 (92.21%)
322 (77.40%)
  Yes
345 (7.79%)
94 (22.60%)
Stroke
< 0.01
  No
4393 (99.01%)
403 (96.88%)
  Yes
44 (0.99%)
13 (3.12%)
METS-IR trajectory class
< 0.01
  Class 1
1893 (42.61%)
77 (18.51%)
  Class 2
1812 (40.78%)
191 (45.91%)
  Class 3
738 (16.61%)
148 (35.58%)
FI trajectory class
< 0.01
  Class 1
2644 (59.51%)
109 (26.20%)
  Class 2
1472 (33.13%)
196 (47.12%)
  Class 3
327 (7.36%)
111 (26.68%)
METS-IR-FI trajectory class
< 0.01
  Class 1
2809 (63.22%)
107 (25.72%)
  Class 2
1341 (30.18%)
192 (46.15%)
  Class 3
293 (6.59%)
117 (28.12%)
Note. Continuous variables are shown as mean (standard deviation) or median (interquartile range). Categorical variables are shown as n (%), 
with percentages based on available observations. Columns are defined by CMM status during Wave 1 cohort follow-up, including cases first 
recorded at Waves 2–3. The Wave 3 and cumulative measures and class assignments use exposure data through Wave 3. BMI, body mass index. 
CMM, cardiometabolic multimorbidity. FI, frailty index. METS-IR, metabolic score for insulin resistance
Table 1  (continued)

# Page 8

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Supplementary Table 4 provides the STROBE cohort reporting checklist [55]. Exploratory discrimination 
analyses used conventional receiver operating characteristic (ROC) curves for the six continuous scores. The 
outcome was binary CMM status recorded during Wave 1 cohort follow-up, including cases first recorded by 
Wave 3. We report the area under the curve (AUC), its 95% CI, and same-sample sensitivity and specificity at the 
sample-derived thresholds. DeLong tests compared the AUC of cumulative METS-IR-FI with that of each other 
score. Table 5 also reports net reclassification improvement (NRI) estimates with 95% CIs. Figure 5 presents the 
Table 2  Associations of baseline and cumulative METS-IR, FI, and METS-IR-FI with incident cardiometabolic multimor­
bidity
Exposure
Crude model
Model 1
Model 2
HR (95% CI)
P value
HR (95% CI)
P value
HR (95% CI)
P value
Baseline METS-IR (per SD increase)
1.45 (1.37–1.55)
< 0.01
1.48 (1.39–1.57)
< 0.01
1.28 (1.19–1.38)
< 0.01
Baseline METS-IR tertiles
  T1
Reference
Reference
Reference
  T2
1.61 (1.17–2.20)
< 0.01
1.70 (1.24–2.33)
< 0.01
1.63 (1.18–2.26)
< 0.01
  T3
4.20 (3.18–5.54)
< 0.01
4.48 (3.38–5.93)
< 0.01
3.47 (2.56–4.71)
< 0.01
  P for trend
< 0.01
< 0.01
< 0.01
Baseline FI (per SD increase)
1.50 (1.39–1.61)
< 0.01
1.46 (1.35–1.57)
< 0.01
1.35 (1.24–1.47)
< 0.01
Baseline FI tertiles
  T1
Reference
Reference
Reference
  T2
1.86 (1.37–2.53)
< 0.01
1.82 (1.34–2.47)
< 0.01
1.62 (1.18–2.22)
< 0.01
  T3
3.76 (2.85–4.97)
< 0.01
3.49 (2.62–4.64)
< 0.01
2.66 (1.96–3.62)
< 0.01
  P for trend
< 0.01
< 0.01
< 0.01
Baseline METS-IR-FI (per SD increase)
1.59 (1.50–1.69)
< 0.01
1.57 (1.47–1.67)
< 0.01
1.42 (1.32–1.53)
< 0.01
Baseline METS-IR-FI tertiles
  T1
Reference
Reference
Reference
  T2
2.34 (1.68–3.26)
< 0.01
2.28 (1.64–3.18)
< 0.01
1.97 (1.41–2.78)
< 0.01
  T3
5.12 (3.78–6.94)
< 0.01
4.80 (3.52–6.54)
< 0.01
3.40 (2.45–4.73)
< 0.01
  P for trend
< 0.01
< 0.01
< 0.01
Cumulative METS-IR (per SD increase)
1.54 (1.41–1.69)
< 0.01
1.57 (1.44–1.72)
< 0.01
1.36 (1.22–1.51)
< 0.01
Cumulative METS-IR tertiles
  T1
Reference
Reference
Reference
  T2
1.60 (1.14–2.24)
< 0.01
1.69 (1.21–2.37)
< 0.01
1.55 (1.09–2.18)
0.01
  T3
3.30 (2.44–4.47)
< 0.01
3.55 (2.61–4.82)
< 0.01
2.61 (1.87–3.64)
< 0.01
P for trend
< 0.01
< 0.01
< 0.01
Cumulative FI (per SD increase)
1.63 (1.50–1.77)
< 0.01
1.59 (1.46–1.74)
< 0.01
1.49 (1.35–1.64)
< 0.01
Cumulative FI tertiles
  T1
Reference
Reference
Reference
  T2
2.50 (1.69–3.70)
< 0.01
2.43 (1.64–3.61)
< 0.01
2.03 (1.36–3.04)
< 0.01
  T3
5.69 (3.97–8.16)
< 0.01
5.36 (3.70–7.77)
< 0.01
4.03 (2.73–5.95)
< 0.01
  P for trend
< 0.01
< 0.01
< 0.01
Cumulative METS-IR-FI (per SD increase)
1.69 (1.57–1.82)
< 0.01
1.66 (1.54–1.80)
< 0.01
1.50 (1.37–1.65)
< 0.01
Cumulative METS-IR-FI tertiles
  T1
Reference
Reference
Reference
  T2
2.77 (1.82–4.21)
< 0.01
2.70 (1.78–4.11)
< 0.01
2.27 (1.48–3.47)
< 0.01
  T3
7.13 (4.85–10.46)
< 0.01
6.76 (4.57–10.01)
< 0.01
4.94 (3.27–7.45)
< 0.01
  P for trend
< 0.01
< 0.01
< 0.01
Note. Follow-up began at Wave 1 for baseline measures and at the Wave 3 landmark for cumulative measures. Values are hazard ratios (HRs) 
and 95% CIs from Cox proportional hazards models. Model 1 was adjusted for age, sex, and marital status. Model 2 was adjusted for age, sex, 
marital status, residence, drinking status, smoking status, education level, liver disease, kidney disease, dyslipidemia, hypertension, glucose-
lowering medication use, antihypertensive medication use, and lipid-lowering medication use. Per-SD estimates use the analytical-sample SD. 
T1 was the reference category. Abbreviations: CI, confidence interval. CMM, cardiometabolic multimorbidity. FI, frailty index. HR, hazard 
ratio. METS-IR, metabolic score for insulin resistance. SD, standard deviation

# Page 9

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
ROC curves and exploratory decision curves showing standardised net benefit across threshold probabilities. 
Reporting of these analyses was informed by TRIPOD guidance [56].
Results
Study population and baseline characteristics
The Wave 1 cohort included 4,859 participants, of whom 416 (8.56%) had CMM first recorded over a median 
follow-up of 9 years. CMM was first recorded in 18 participants at Wave 2 and 89 at Wave 3. Excluding these 107 
participants left 4,752 in the Wave 3 landmark cohort. Of these, 309 had CMM first recorded at Waves 4–5. Fig­
ure 1 shows cohort selection, and Supplementary Table 3 summarises baseline disease burden and event timing.
Among participants with available baseline data, 596 of 4,830 (12.34%) had diabetes or hyperglycaemia, 439 
of 4,847 (9.06%) had heart disease, and 57 of 4,853 (1.17%) had stroke (Supplementary Table 3). Participants 
with CMM recorded during Wave 1 cohort follow-up were older and more often had each component condition at 
Wave 1. They also had higher Wave 1, Wave 3, and cumulative indices in the descriptive comparisons in Table 1.
Baseline and cumulative associations with incident CMM
In the Wave 1 cohort, the fully adjusted HRs per 1-standard-deviation increase were 1.28 (95% CI, 1.19–1.38) 
for METS-IR, 1.35 (95% CI, 1.24–1.47) for FI, and 1.42 (95% CI, 1.32–1.53) for METS-IR-FI (Table 2). In the 
highest versus lowest baseline tertile, the corresponding HRs were 3.47 (95% CI, 2.56–4.71), 2.66 (95% CI, 
1.96–3.62), and 3.40 (95% CI, 2.45–4.73). VIFs ranged from 1.0 to 2.1 across the baseline models, and the VIF 
was 1.2 for each exposure (Supplementary Table 2).
In the Wave 3 landmark cohort, the fully adjusted HRs per 1-standard-deviation increase were 1.36 (95% CI, 
1.22–1.51) for cumulative METS-IR, 1.49 (95% CI, 1.35–1.64) for cumulative FI, and 1.50 (95% CI, 1.37–1.65) 
for cumulative METS-IR-FI. The top versus bottom tertile HRs were 2.61 (95% CI, 1.87–3.64), 4.03 (95% CI, 
2.73–5.95), and 4.94 (95% CI, 3.27–7.45), respectively (Table 2).
Table 3  Associations of two-wave exposure profiles with incident cardiometabolic multimorbidity in the Wave 3 landmark 
cohort
Exposure
Crude model
Model 1
Model 2
HR (95% CI)
P value
HR (95% CI)
P value
HR (95% CI)
P value
METS-IR trajectory class
  Class 1
Reference
Reference
Reference
  Class 2
2.23 (1.66–2.99)
< 0.01
2.36 (1.75–3.17)
< 0.01
2.05 (1.51–2.79)
< 0.01
  Class 3
3.86 (2.83–5.26)
< 0.01
4.13 (3.01–5.65)
< 0.01
2.79 (1.97–3.94)
< 0.01
FI trajectory class
  Class 1
Reference
Reference
Reference
  Class 2
2.93 (2.26–3.82)
< 0.01
2.84 (2.17–3.72)
< 0.01
2.41 (1.82–3.20)
< 0.01
  Class 3
5.69 (4.16–7.79)
< 0.01
5.32 (3.82–7.41)
< 0.01
4.31 (3.03–6.14)
< 0.01
METS-IR-FI trajectory class
  Class 1
Reference
Reference
Reference
  Class 2
3.42 (2.63–4.45)
< 0.01
3.35 (2.56–4.38)
< 0.01
2.70 (2.03–3.58)
< 0.01
  Class 3
6.86 (5.02–9.39)
< 0.01
6.46 (4.66–8.97)
< 0.01
4.71 (3.30–6.72)
< 0.01
Note. Follow-up began at the Wave 3 landmark. Values are HRs and 95% CIs from Cox proportional hazards models. Model 1 and Model 2 
adjustments are defined in Table 2. Class 1 was the reference group. Abbreviations: CI, confidence interval. CMM, cardiometabolic multimor­
bidity. FI, frailty index. HR, hazard ratio. METS-IR, metabolic score for insulin resistance

# Page 10

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Fig. 3  Cumulative hazard of cardiometabolic multimorbidity by baseline and cumulative exposure tertiles and two-wave 
exposure profiles. Note. The top row shows Wave 1 exposure tertiles, the middle row shows cumulative exposure tertiles, 
and the bottom row shows two-wave profiles. All panels show time from Wave 1 and include cases first recorded at Waves 
2–3. Groups in the middle and bottom rows incorporate exposure data through Wave 3. Panels show cumulative hazards 
and log-rank comparisons. CMM, cardiometabolic multimorbidity. FI, frailty index. METS-IR, metabolic score for insulin 
resistance

# Page 11

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Two-wave exposure profiles and incident CMM
Figure 2 shows how the classes differed in their exposure levels at Waves 1 and 3. During Wave 1 cohort follow-
up, CMM was recorded in 3.7%, 12.5%, and 28.5% of participants assigned to METS-IR-FI Classes 1, 2, and 3, 
respectively. Figure 3 displays cumulative hazards from Wave 1 by baseline tertile, cumulative tertile, and two-
wave profile.
In the Wave 3 landmark cohort, fully adjusted HRs for Classes 2 and 3 versus Class 1 were 2.05 (95% CI, 
1.51–2.79) and 2.79 (95% CI, 1.97–3.94) for METS-IR, 2.41 (95% CI, 1.82–3.20) and 4.31 (95% CI, 3.03–6.14) 
for FI, and 2.70 (95% CI, 2.03–3.58) and 4.71 (95% CI, 3.30–6.72) for METS-IR-FI (Table 3).
Restricted cubic spline analyses of METS-IR-FI
In the Wave 1 cohort, the adjusted hazard of CMM increased nonlinearly with Wave 1 METS-IR-FI, using 5.25 
as the reference (Fig. 4A). In the Wave 3 landmark cohort, the adjusted hazard of CMM first recorded at Waves 
4–5 increased nonlinearly with cumulative METS-IR-FI, using 21.86 as the reference (Fig. 4B). The curve rose 
more steeply at lower cumulative scores and more gradually at higher scores. For both measures, the P values for 
the overall association and for nonlinearity were < 0.001.
Subgroup and interaction analyses
In exploratory subgroup analyses, the association with baseline METS-IR-FI varied by glucose-lowering medica­
tion use (P for interaction < 0.01). The HRs per standard-deviation increase were 1.46 (95% CI, 1.35–1.57) for 
Fig. 4  Restricted cubic spline curves for Wave 1 and cumulative METS-IR-FI in relation to recorded cardiometabolic mul-
timorbidity. Note. Panel A shows Wave 1 METS-IR-FI in the Wave 1 cohort, with follow-up from Wave 1 and CMM ascer-
tainment at Waves 2–5. Panel B shows cumulative METS-IR-FI in the Wave 3 landmark cohort. Follow-up began at Wave 
3 among participants free of CMM through that assessment, and CMM was ascertained at Waves 4–5. Solid lines indicate 
hazard ratios and shaded bands indicate 95% confidence intervals. Dashed reference lines identify METS-IR-FI values of 
5.25 and 21.86, respectively. Histograms show the distribution of exposure values. METS-IR-FI, product of the metabolic 
score for insulin resistance and the frailty index

# Page 12

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
non-users and 1.05 (95% CI, 0.81–1.35) for users. Nominal interactions were observed for cumulative METS-
IR-FI by hypertension (P = 0.03), antihypertensive medication use (P = 0.03), and lipid-lowering medication use 
(P = 0.01) (Table 4).
Exploratory discrimination and decision curves
For CMM status recorded during Wave 1 cohort follow-up, the AUC was 0.76 (95% CI, 0.73–0.78) for cumula­
tive METS-IR-FI, 0.72 (95% CI, 0.70–0.75) for cumulative FI, and 0.68 (95% CI, 0.65–0.70) for cumulative 
METS-IR. Both DeLong comparisons of the cumulative product with its cumulative components yielded P < 0.05. 
Table 5 reports NRI estimates of 8.98% (95% CI, 3.13%–14.83%) and 4.44% (95% CI, 1.49%–7.39%) on the 
cumulative METS-IR and cumulative FI rows, respectively. The cumulative product score had a same-sample 
Table 4  Stratified associations of Wave 1 and cumulative METS-IR-FI with incident cardiometabolic multimorbidity
Subgroup
Baseline METS-IR-FI
HR (95% CI)
P for
interaction
Cumulative METS-IR-FI
HR (95% CI)
P for
interaction
Age, y
0.26
0.23
  <60
1.48 (1.34–1.63)
1.58 (1.41, 1.79)
  ≥60
1.37 (1.24–1.51)
1.43 (1.27, 1.62)
Sex
0.76
0.72
  Female
1.43 (1.32–1.55)
1.52 (1.37, 1.67)
  Male
1.39 (1.20–1.62)
1.46 (1.22, 1.75)
Drinking status
0.71
0.34
  No
1.41 (1.30–1.53)
1.47 (1.33, 1.63)
  Current
1.45 (1.26–1.67)
1.61 (1.37, 1.91)
Smoking status
0.27
0.56
  No
1.40 (1.29–1.52)
1.49 (1.35, 1.64)
  Current
1.56 (1.30–1.87)
1.59 (1.30, 1.94)
Hypertension
0.20
0.03
  No
1.53 (1.34–1.75)
1.73 (1.49, 2.00)
  Yes
1.38 (1.27–1.51)
1.41 (1.27, 1.58)
Liver disease
0.55
0.41
  No
1.41 (1.31–1.53)
1.52 (1.38, 1.67)
  Yes
1.54 (1.18-2.00)
1.30 (0.89, 1.90)
Kidney disease
0.88
0.40
  No
1.42 (1.32–1.54)
1.52 (1.38, 1.67)
  Yes
1.39 (1.04–1.86)
1.31 (0.94, 1.84)
Dyslipidemia
0.16
0.06
  No
1.46 (1.35–1.58)
1.57 (1.42, 1.73)
  Yes
1.30 (1.12–1.51)
1.31 (1.09, 1.56)
Glucose-lowering medication use
< 0.01
0.10
  No
1.46 (1.35–1.57)
1.54 (1.40, 1.69)
  Yes
1.05 (0.81–1.35)
1.23 (0.93, 1.61)
Antihypertensive medication use
0.15
0.03
  No
1.48 (1.35–1.61)
1.62 (1.45, 1.80)
  Yes
1.32 (1.17–1.50)
1.32 (1.13, 1.53)
Lipid-lowering medication use
0.09
0.01
  No
1.46 (1.35–1.58)
1.58 (1.44, 1.74)
  Yes
1.25 (1.05–1.48)
1.18 (0.95, 1.47)
Note. Follow-up began at Wave 1 for baseline measures and at the Wave 3 landmark for cumulative measures. Values are Model 2 h and 95% 
CIs for each SD increase in the corresponding exposure. Model 2 was adjusted for all covariates listed in Table 2 except the stratifying variable. 
P values for interaction were derived from multiplicative interaction terms. Abbreviations: CI, confidence interval. CMM, cardiometabolic 
multimorbidity. HR, hazard ratio. METS-IR, metabolic score for insulin resistance. SD, standard deviation

# Page 13

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
sensitivity of 0.75 and specificity of 0.63 at the sample-derived threshold of 19.91. Figure 5 shows the ROC 
curves and exploratory decision curves.
Sensitivity analyses
The pooled HRs across five imputed datasets were 1.43 (95% CI, 1.32–1.53) per standard deviation of baseline 
METS-IR-FI and 1.31 (95% CI, 1.19–1.44) per standard deviation of cumulative METS-IR-FI. In the landmark 
cohort, the pooled HRs were 2.70 (95% CI, 2.03–3.58) for Class 2 and 4.71 (95% CI, 3.30–6.72) for Class 3, with 
Class 1 as the reference. Estimates for the other sensitivity analyses are reported in Table 6.
Table 5  Exploratory discrimination and reclassification comparisons for baseline and cumulative METS-IR, FI, and METS-
IR-FI
Predictor
AUC (95%CI)
Sample-derived
ROC threshold
Specificity
Sensitivity
NRI (95%CI), %
Baseline METS-IR
0.68 (0.65–0.71) *
38.13
0.70
0.61
7.42 (1.26, 13.59)
Baseline FI
0.67 (0.64–0.70) *
0.12
0.62
0.65
11.57 (7.52, 15.61)
Baseline METS-IR-FI
0.70 (0.68–0.73) *
4.48
0.64
0.67
7.15 (3.46, 10.84)
Cumulative METS-IR
0.68 (0.65–0.70) *
142.99
0.58
0.71
8.98 (3.13, 14.83)
Cumulative FI
0.72 (0.70–0.75) *
0.62
0.66
0.68
4.44 (1.49, 7.39)
Cumulative METS-IR-FI
0.76 (0.73–0.78)
19.91
0.63
0.75
-
Note. AUCs and 95% CIs were obtained from conventional ROC analyses using binary CMM status observed during Wave 1 cohort follow-up, 
including cases first recorded at Waves 2–3. Cumulative scores incorporate measurements through Wave 3. The sample-derived thresholds 
are on the original score scales. Sensitivity and specificity were evaluated in the same sample. An asterisk indicates P < 0.05 for the DeLong 
comparison with cumulative METS-IR-FI. NRI estimates are reported with 95% CIs. Abbreviations: AUC, area under the receiver operating 
characteristic curve. CI, confidence interval. CMM, cardiometabolic multimorbidity. FI, frailty index. METS-IR, metabolic score for insulin 
resistance. NRI, net reclassification improvement. ROC, receiver operating characteristic
Fig. 5  Exploratory ROC and decision-curve analyses for baseline and cumulative METS-IR, FI, and METS-IR-FI. Note. 
Panel A shows conventional receiver operating characteristic curves for binary CMM status observed during Wave 1 cohort 
follow-up, including cases first recorded at Waves 2–3. Cumulative scores incorporate data through Wave 3. Panel B shows 
exploratory standardised net benefit across threshold probabilities. CMM, cardiometabolic multimorbidity. FI, frailty index. 
METS-IR, metabolic score for insulin resistance

# Page 14

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Discussion
In this cohort study of middle-aged and older Chinese adults, higher baseline and cumulative METS-IR, FI, and 
METS-IR-FI were associated with a higher hazard of incident CMM. Participants in exposure Classes 2 and 3 
had higher CMM hazards than those in Class 1. Both baseline and cumulative METS-IR-FI showed positive 
nonlinear associations with CMM, with the estimated hazard rising more steeply at lower cumulative scores and 
more gradually at higher scores. Multiple imputation yielded estimates in the same direction as the main analysis. 
For cumulative METS-IR-FI, the pooled HR per standard-deviation increase was 1.31, compared with 1.50 in 
the main analysis.
Recent cohort studies have linked higher levels of insulin resistance surrogates to incident CMM and have 
increasingly examined repeated measurements to characterise exposure over time. In CHARLS, Yang et al. found 
associations of both baseline and repeated METS-IR measures with incident CMM. They summarised repeated 
exposure using the mean of two measurements and the duration of elevated exposure [23]. Pan et al. examined 
a product of the triglyceride–glucose index and a lipid ratio in CHARLS and an English cohort. They defined 
CMM using four self-reported physician-diagnosed conditions, including hypertension, summarised cumulative 
exposure using a time-weighted average, and reported a two-year landmark sensitivity analysis [28]. In our study, 
CMM was defined using three components, with laboratory measurements contributing to glycaemic ascertain­
ment when available. Follow-up for the main repeated-measure analyses began at the Wave 3 landmark, when 
both exposure measurements were available. Within this design, the associations observed for METS-IR, FI, and 
their combined measure extend the evidence on repeated metabolic exposure by incorporating changes in frailty 
status into the same analytical framework.
The association between FI and incident CMM is consistent with evidence linking deficit accumulation and 
functional decline to adverse metabolic and cardiovascular outcomes [36, 37, 57–59]. FI captures several aspects 
of health, including chronic conditions, mobility, and the ability to perform daily activities. Individuals with simi­
lar metabolic profiles can therefore differ in functional capacity and overall deficit burden. Previous studies have 
examined several insulin resistance surrogates in relation to CMM, its progression, and cardiovascular outcomes 
[26, 27, 60, 61]. Studies combining metabolic indices with frailty have extended this approach to consider both 
domains in the same population [44, 46, 47, 62, 63]. In our cohort, associations were observed for both METS-
IR and FI. Examining these measures alongside their product helps characterise the metabolic and functional 
features accompanying a higher CMM hazard.
Table 6  Sensitivity analyses for associations of baseline and cumulative METS-IR-FI and its two-wave profiles with incident 
cardiometabolic multimorbidity
Exposure
Sensitivity
analysis 1
Sensitivity
analysis 2
Sensitivity
analysis 3
Sensitivity
analysis 4
Sensitivity
analysis 5
Sensitivity
analysis 6
Sensitivity
analysis 7
Sensitivity
analysis 8
Baseline METS-IR-FI (per 
SD increase)
1.43 
(1.33–1.54)
1.43 
(1.33–1.54)
1.43 
(1.33–1.54)
1.42 
(1.32–1.53)
1.43 
(1.32–1.53)
1.43 
(1.33–1.54)
1.42 
(1.32–1.54)
1.43 
(1.32–1.53)
Cumulative METS-IR-FI 
(per SD increase)
1.31 (1.19, 
1.44)
1.31 (1.19, 
1.44)
1.31 (1.19, 
1.44)
1.31 (1.19, 
1.44)
1.31 (1.19, 
1.44)
1.50 (1.37, 
1.65)
1.50 (1.37, 
1.64)
1.31 (1.19, 
1.44)
METS-IR-FI trajectory 
class
Class 1
Reference
Reference
Reference
Reference
Reference
Reference
Reference
Reference
Class 2
2.70 (2.03, 
3.58)
2.70 (2.03, 
3.58)
2.70 (2.03, 
3.58)
2.70 (2.03, 
3.58)
2.70 (2.03, 
3.58)
2.70 (2.03, 
3.58)
2.75 (2.07, 
3.65)
2.70 (2.03, 
3.58)
Class 3
4.71 (3.30, 
6.72)
4.71 (3.30, 
6.72)
4.71 (3.30, 
6.72)
4.71 (3.30, 
6.72)
4.71 (3.30, 
6.72)
4.71 (3.30, 
6.72)
4.59 (3.21, 
6.58)
4.71 (3.30, 
6.72)
Note. Estimates are Model 2 h and 95% CIs. Sensitivity analyses 1–5 present estimates from the individual imputed datasets. Sensitivity analy­
sis 6 excluded participants who developed CMM within 2 years. Sensitivity analysis 7 further adjusted for low-density lipoprotein cholesterol, 
total cholesterol, C-reactive protein, creatinine, and uric acid. Sensitivity analysis 8 pools the log-HR estimates and their variances from analy­
ses 1–5 using Rubin’s rules. Class 1 was the reference group. Abbreviations: CI, confidence interval. CMM, cardiometabolic multimorbidity. 
HR, hazard ratio. METS-IR-FI, combined metabolic score for insulin resistance and frailty index. SD, standard deviation

# Page 15

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
The METS-IR-FI product increases when either component rises and the other is held at a positive value. Par­
ticipants with the same product score can consequently have different combinations of metabolic status and frailty. 
The component-specific estimates help interpret this variation, while the cumulative measures and K-means 
profiles describe different aspects of the paired observations. The cumulative measure combines the mean level 
across the two assessments with the time between them. The profiles group participants according to the levels 
observed at both assessments, allowing a similar cumulative burden to be interpreted in light of the paired values. 
For example, relatively similar levels at both assessments and a higher level at the later assessment can yield 
similar cumulative values if their two-assessment means and intervals are similar. This use of paired measure­
ments builds on previous studies of repeated metabolic exposures and cardiometabolic outcomes [21, 25, 51–53].
Several processes could contribute to the observed associations. Insulin resistance can accompany dysgly­
caemia, inflammation, and vascular dysfunction, which may contribute to the accumulation of cardiometabolic 
conditions. Functional decline may also restrict physical activity and make it more difficult to maintain muscle 
strength. In turn, established metabolic or vascular disease may contribute to reduced mobility and further deficit 
accumulation. This reciprocal relationship is consistent with longitudinal evidence linking frailty to glycaemic 
progression and cardiovascular events [38, 64–66]. The deficit-accumulation framework situates these processes 
within a broader pattern of vulnerability across physiological and functional domains [32, 67–69]. In this context, 
a higher METS-IR-FI score may reflect the coexistence of metabolic disturbance and accumulated health deficits 
among participants who are more susceptible to developing CMM.
The associations observed for both METS-IR and FI suggest that CMM risk assessment in middle-aged and 
older adults could benefit from considering metabolic status alongside frailty. The findings provide a rationale 
for evaluating whether repeated assessment of both domains adds information beyond routinely assessed clini­
cal risk factors. Future cohorts with more frequent measurements could distinguish persistently high levels from 
recent increases and examine whether the timing and sequence of changes are associated with subsequent CMM. 
Independent validation and calibration at a prespecified prediction horizon would help determine whether these 
measures improve risk assessment, and clinical impact studies could then assess whether using them informs 
preventive care.
Strengths and limitations
Strengths include examining metabolic and frailty measures in parallel, assessing associations from separate 
baseline and landmark time origins, and providing item-level definitions for the FI. The paired observations allow 
direct description of the exposure levels observed at both waves.
The observational design leaves scope for residual confounding, reverse causation, and selection related to 
data availability. The landmark estimates apply to participants with paired exposure data who remained CMM-
free through Wave 3. Participants with zero or one component condition at entry have different routes to CMM, 
and the cohort-wide estimates average over these starting states. Clinical adjustment may introduce overad­
justment or collider bias if comorbidity or medication use lies on causal pathways or acts as a common effect. 
Glycaemic ascertainment varied across waves, and healthcare contact may affect the probability of diagnosis. 
CMM onset was interval-censored between interviews. Using first detection as the event date limits assessment 
of the underlying hazard and the proportional-hazards assumption. Death dates and reasons for discontinuing 
follow-up were unavailable for evaluating competing mortality, and censoring may be informative. Two measure­
ments provide a coarse estimate of cumulative exposure, and functional deficits may reflect disease processes 
already underway, particularly at Wave 3. Cluster selection was exploratory. Sparse events in some groups and 
exposure tails limit precision. The comparisons of paired exposures and CMM status in Table 1; Fig. 2J–L, the 
lower two rows of Fig. 3, and the ROC analyses use outcomes observed during Wave 1 cohort follow-up. These 
comparisons can use exposure information collected after an event and can overstate apparent separation or 
discrimination. The product score combines two measures, so its association cannot establish biological interac­
tion. Same-sample threshold selection, censoring, and multiple exploratory comparisons also limit interpretation.

# Page 16

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Prospective evaluation of discrimination, reclassification, and clinical net benefit requires a common prediction 
horizon, a model evaluated for calibration, and independent validation in a defined clinical setting.
Conclusions
In a cohort of middle-aged and older Chinese adults, higher METS-IR, FI, and METS-IR-FI were associated with 
a higher risk of incident CMM. CMM risk differed across cumulative exposure levels and two-wave exposure 
profiles, and cumulative METS-IR-FI had the highest observed AUC in the exploratory ROC analysis. These 
findings support further prospective evaluation of repeated measures of metabolic insulin resistance and frailty 
for CMM risk assessment.
Abbreviations
AUC	
Area under the receiver operating characteristic curve
CHARLS	
China Health and Retirement Longitudinal Study
CI	
Confidence interval
CMM	
Cardiometabolic multimorbidity
FI	
Frailty index
HR	
Hazard ratio
IQR	
Interquartile range
METS-IR	
Metabolic score for insulin resistance
ROC	
Receiver operating characteristic
RCS	
Restricted cubic spline
SD	
Standard deviation
Supplementary Information  The online version contains supplementary material available at ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​
3​3​-​0​2​6​-​0​3​4​6​7​-​8​.​
Acknowledgements  The authors thank the participants, investigators, and staff of CHARLS for making this research pos­
sible.
Author contributions  Conceptualization, methodology, supervision, and project administration: BB-Z and JL-T. Software, 
formal analysis, validation, data curation, investigation, and writing-original draft preparation: DD-L, P-W, XL-Q, J-M, 
M-Y, WP-C, XM-L and BB-Z. Writing-reviewing and editing: DD-L, JL-T, and BB-Z. All authors read and approved the 
final manuscript.
Funding  This work was supported by project grants from Jiangxi Provincial Natural Science Youth Fund (Grant Nos. 
20262BAC200216) and Research Project Fund of the Health Commission of Jiangxi Province (Grant No. 2027Y0040).
Data availability  No datasets were generated or analysed during the current study.
Declarations
Ethics approval and consent to participate  This secondary analysis used deidentified CHARLS data. The original CHARLS 
study was approved by the Ethics Review Committee of Peking University (IRB00001052-11015), and all participants pro­
vided written informed consent.
Consent for publication  Not applicable.
Competing interests  The authors declare no competing interests.

# Page 17

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
Open Access 
 This article is licensed under a Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 Interna­
tional License, which permits any non-commercial use, sharing, distribution and reproduction in any medium or format, as 
long as you give appropriate credit to the original author(s) and the source, provide a link to the Creative Commons licence, 
and indicate if you modified the licensed material. You do not have permission under this licence to share adapted material 
derived from this article or parts of it. The images or other third party material in this article are included in the article’s Cre­
ative Commons licence, unless indicated otherwise in a credit line to the material. If material is not included in the article’s 
Creative Commons licence and your intended use is not permitted by statutory regulation or exceeds the permitted use, you 
will need to obtain permission directly from the copyright holder. To view a copy of this licence, visit ​h​t​t​p​:​/​/​c​r​e​a​t​i​v​e​c​o​m​m​o​
n​s​.​o​r​g​/​l​i​c​e​n​s​e​s​/​b​y​-​n​c​-​n​d​/​4​.​0​/​.​
References
	 1.	Emerging Risk Factors Collaboration, Di Angelantonio E, Kaptoge S, Wormser D, Willeit P, Butterworth AS, Bansal 
N, O’Keeffe LM, Gao P, Wood AM, Burgess S, Freitag DF, Pennells L, Peters SA, Hart CL, Håheim LL, Gillum RF, 
Nordestgaard BG, Psaty BM, Yeap BB, Knuiman MW, Nietert PJ, Kauhanen J, Salonen JT, Kuller LH, Simons LA, 
van der Schouw YT, Barrett-Connor E, Selmer R, Crespo CJ, Rodriguez B, Verschuren WM, Salomaa V, Svärdsudd K, 
van der Harst P, Björkelund C, Wilhelmsen L, Wallace RB, Brenner H, Amouyel P, Barr EL, Iso H, Onat A, Trevisan 
M, D’Agostino RB, Cooper C, Kavousi M, Welin L, Roussel R, Hu FB, Sato S, Davidson KW, Howard BV, Leening 
MJ, Leening M, Rosengren A, Dörr M, Deeg DJ, Kiechl S, Stehouwer CD, Nissinen A, Giampaoli S, Donfrancesco C, 
Kromhout D, Price JF, Peters A, Meade TW, Casiglia E, Lawlor DA, Gallacher J, Nagel D, Franco OH, Assmann G, 
Dagenais GR, Jukema JW, Sundström J, Woodward M, Brunner EJ, Khaw KT, Wareham NJ, Whitsel EA, Njølstad I, 
Hedblad B, Wassertheil-Smoller S, Engström G, Rosamond WD, Selvin E, Sattar N, Thompson SG, Danesh J. Association 
of Cardiometabolic Multimorbidity With Mortality. JAMA. 2015;314(1):52–60. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​0​0​1​/​j​a​m​a​.​2​0​1​5​.​7​0​0​8​
. PMID: 26151266.
	 2.	Zhang D, Tang X, Shen P, Si Y, Liu X, Xu Z, Wu J, Zhang J, Lu P, Lin H, Gao P. Multimorbidity of cardiometabolic 
diseases: prevalence and risk for mortality from one million Chinese adults in a longitudinal cohort study. BMJ Open. 
2019;9(3):e024476. https://doi.org/10.1136/bmjopen-2018-024476. Epub 2019 03 03. PMID: 30833320.
	 3.	Han Y, Hu Y, Yu C, Guo Y, Pei P, Yang L, Chen Y, Du H, Sun D, Pang Y, Chen N, Clarke R, Chen J, Chen Z, Li L, Lv J. 
China Kadoorie Biobank Collaborative Group. Lifestyle, cardiometabolic disease, and multimorbidity in a prospective 
Chinese study. Eur Heart J. 2021;42(34):3374–3384. https://doi.org/10.1093/eurheartj/ehab413. PMID: 34333624.
	 4.	Jin Y, Liang J, Hong C, Liang R, Luo Y. Cardiometabolic multimorbidity, lifestyle behaviours, and cognitive function: a 
multicohort study. Lancet Healthy Longev. 2023;4(6):e265–73. https://doi.org/10.1016/S2666-7568(23)00054-5. Epub 
2023 05 04. PMID: 37150183.
	 5.	Freisling H, Viallon V, Lennon H, Bagnardi V, Ricci C, Butterworth AS, Sweeting M, Muller D, Romieu I, Bazelle P, 
Kvaskoff M, Arveux P, Severi G, Bamia C, Kühn T, Kaaks R, Bergmann M, Boeing H, Tjønneland A, Olsen A, Overvad 
K, Dahm CC, Menéndez V, Agudo A, Sánchez MJ, Amiano P, Santiuste C, Gurrea AB, Tong TYN, Schmidt JA, Tzoulaki 
I, Tsilidis KK, Ward H, Palli D, Agnoli C, Tumino R, Ricceri F, Panico S, Picavet HSJ, Bakker M, Monninkhof E, 
Nilsson P, Manjer J, Rolandsson O, Thysell E, Weiderpass E, Jenab M, Riboli E, Vineis P, Danesh J, Wareham NJ, Gunter 
MJ, Ferrari P. Lifestyle factors and risk of multimorbidity of cancer and cardiometabolic diseases: a multinational cohort 
study. BMC Med. 2020;18(1):5. https://doi.org/10.1186/s12916-019-1474-7. Epub 2020 01 10. PMID: 31918762.
	 6.	Kivimäki M, Kuosma E, Ferrie JE, Luukkonen R, Nyberg ST, Alfredsson L, Batty GD, Brunner EJ, Fransson E, Goldberg 
M, Knutsson A, Koskenvuo M, Nordin M, Oksanen T, Pentti J, Rugulies R, Shipley MJ, Singh-Manoux A, Steptoe A, 
Suominen SB, Theorell T, Vahtera J, Virtanen M, Westerholm P, Westerlund H, Zins M, Hamer M, Bell JA, Tabak AG, 
Jokela M. Overweight, obesity, and risk of cardiometabolic multimorbidity: pooled analysis of individual-level data for 
120 813 adults from 16 cohort studies from the USA and Europe. Lancet Public Health. 2017;2(6):e277–85. ​h​t​t​p​s​:​/​/​d​o​i​.​
o​r​g​/​1​0​.​1​0​1​6​/​S​2​4​6​8​-​2​6​6​7​(​1​7​)​3​0​0​7​4​-​9​. Epub 2017 05 19. PMID: 28626830.
	 7.	Chen W, Wang X, Chen J, You C, Ma L, Zhang W, Li D. Household air pollution, adherence to a healthy lifestyle, and risk 
of cardiometabolic multimorbidity: Results from the China health and retirement longitudinal study. Sci Total Environ. 
2023;855:158896. https://doi.org/10.1016/j.scitotenv.2022.158896. Epub 2022 09 20. PMID: 36150596.
	 8.	Zhang Z, Zhao L, Lu Y, Meng X, Zhou X. Relationship of triglyceride-glucose index with cardiometabolic multi-
morbidity in China: evidence from a national survey. Diabetol Metab Syndr. 2023;15(1):226. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​
3​0​9​8​-​0​2​3​-​0​1​2​0​5​-​8​. Epub 2023 11 06. PMID: 37926824.
	 9.	Qin K, Bai S, Chen W, Li J, Guo VY. Association of comorbid depression and obesity with cardiometabolic multimorbidity 
among middle-aged and older Chinese adults: A cohort study. Arch Gerontol Geriatr. 2023;107:104912. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​
0​.​1​0​1​6​/​j​.​a​r​c​h​g​e​r​.​2​0​2​2​.​1​0​4​9​1​2​. Epub 2022 12 19. PMID: 36565606.

# Page 18

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
	10.	Zhu X, Ding L, Zhang X, Xiong Z. Association of cognitive frailty and abdominal obesity with cardiometabolic 
multimorbidity among middle-aged and older adults: A longitudinal study. J Affect Disord. 2023;340:523–8. Epub 2023 
08 16. PMID: 37595895.
	11.	Zhao Y, Zhuang Z, Li Y, Xiao W, Song Z, Huang N, Wang W, Dong X, Jia J, Clarke R, Huang T. Elevated blood 
remnant cholesterol and triglycerides are causally related to the risks of cardiometabolic multimorbidity. Nat Commun. 
2024;15(1):2451. https://doi.org/10.1038/s41467-024-46686-x. Epub 2024 03 19. PMID: 38503751.
	12.	He L, Lin C, Tu Y, Yang Y, Lin M, Tu H, Li J. Correlation of cardiometabolic index and sarcopenia with cardiometabolic 
multimorbidity in middle-aged and older adult: a prospective study. Front Endocrinol (Lausanne). 2024;15:1387374. 
https://doi.org/10.3389/fendo.2024.1387374. Epub 2024 05 28. PMID: 38863933.
	13.	Liu J, Liu W, Wang L, Wang N, Wu L, Liu X, Liu Z, Zhou Y, Yin X, Liu Y, Wu Q, Cui Y, Liang L. Association of Visceral 
Adiposity Index and Handgrip Strength with Cardiometabolic Multimorbidity among Middle-Aged and Older Adults: 
Findings from Charls 2011–2020. Nutrients. 2024;16(14):2277. https://doi.org/10.3390/nu16142277. Epub 2024 07 15. 
PMID: 39064720.
	14.	Wang J, Yang Y, Su Q, Wang J, Zeng H, Chen Y, Zhou J, Wang Y. Association between muscle strength and cardiometabolic 
multimorbidity risk among middle-aged and older Chinese adults: a nationwide longitudinal cohort study. BMC Public 
Health. 2024;24(1):2012. https://doi.org/10.1186/s12889-024-19521-7. Epub 2024 07 27. PMID: 39068419.
	15.	Yu B, Jia S, Sun T, Liu J, Jin J, Zhang S, Xiao Q, Dong H, Ou Y. Sarcopenic obesity is associated with cardiometabolic 
multimorbidity in Chinese middle-aged and older adults: a cross-sectional and longitudinal study. J Nutr Health Aging. 
2024;28(10):100353. https://doi.org/10.1016/j.jnha.2024.100353. Epub 2024 09 07. PMID: 39244787.
	16.	Sun H, Wu Z, Wang G, Liu J. Normalized Creatinine-to-Cystatin C Ratio and Risk of Cardiometabolic Multimorbidity 
in Middle-Aged and Older Adults: Insights from the China Health and Retirement Longitudinal Study. Diabetes Metab 
J. 2025;49(3):448–61. https://doi.org/10.4093/dmj.2024.0100. Epub 2025 01 20. PMID: 39829108.
	17.	Lai H, Tu Y, Liao C, Zhang S, He L, Li J. Joint assessment of abdominal obesity and non-traditional lipid parameters 
for primary prevention of cardiometabolic multimorbidity: insights from the China health and retirement longitudinal 
study 2011–2018. Cardiovasc Diabetol. 2025;24(1):109. https://doi.org/10.1186/s12933-025-02667-y. Epub 2025 03 08. 
PMID: 40057762.
	18.	Bello-Chavolla OY, Almeda-Valdes P, Gomez-Velasco D, Viveros-Ruiz T, Cruz-Bautista I, Romo-Romo A, Sánchez-
Lázaro D, Meza-Oviedo D, Vargas-Vázquez A, Campos OA, Sevilla-González MDR, Martagón AJ, Hernández LM, 
Mehta R, Caballeros-Barragán CR, Aguilar-Salinas CA. METS-IR, a novel score to evaluate insulin sensitivity, is 
predictive of visceral adiposity and incident type 2 diabetes. Eur J Endocrinol. 2018;178(5):533–544. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​
1​5​3​0​/​E​J​E​-​1​7​-​0​8​8​3​. PMID: 29535168.
	19.	Zhao Z, Wei L, Dong H, Luo G. Association between metabolic score for insulin resistance and risk of cardiometabolic 
multimorbidity: an analysis based on two national prospective cohorts. Nutr Metab (Lond). 2026. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​
6​/​s​1​2​9​8​6​-​0​2​6​-​0​1​1​7​0​-​9​. Epub 2026 07 07. PMID: 42415157.
	20.	Zhang R, Ma J, Wang L. Cardiometabolic multimorbidity in relation to the metabolic score for insulin resistance and 
creatinine-to-cystatin C ratio in a middle-aged and aged population. Front Endocrinol (Lausanne). 2025;16:1694959. 
https://doi.org/10.3389/fendo.2025.1694959. PMID: 41404507.
	21.	Zhao W, Tang R, Tian J, Gao D. Association between insulin resistance surrogate markers and cardiovascular disease 
risk in individuals with subclinical metabolic disorders: a prospective cohort study based on baseline levels, cumulative 
exposure, and longitudinal trajectories. Cardiovasc Diabetol. 2026. https://doi.org/10.1186/s12933-026-03230-z. Epub 
2026 06 23. PMID: 42337758.
	22.	Li Q, Yan J, Zhao C, Li M, Gu Y, Wang B, Pang Y, Yue C. Association of metabolic score for insulin resistance and 
preeclampsia: a multicenter cohort study. Lipids Health Dis. 2025;24(1):323. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​4​4​-​0​2​5​-​0​2​7​0​
5​-​4​. Epub 2025 10 15. PMID: 41094658.
	23.	Yang M, Liu J, Shen S, Shen Q, Liu Y, Qian Y. The association between baseline and long-term status of metabolic score 
for insulin resistance index and the incidence of cardiometabolic multimorbidity. BMC Public Health. 2025;25(1):3626. 
https://doi.org/10.1186/s12889-025-24480-8. Epub 2025 10 28. PMID: 41152806.
	24.	Liu L, Yu G, Ji X, Wang Y, He H. Associations of six insulin resistance-related indices with the risk and progression of 
cardio-renal-metabolic multimorbidity: evidence from the UK Biobank. Cardiovasc Diabetol. 2025;24(1):377. ​h​t​t​p​s​:​/​/​d​
o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​3​3​-​0​2​5​-​0​2​9​2​8​-​w​. Epub 2025 09 30. PMID: 41029369.
	25.	Zhou L, Wang J, Zhou Z, Wang L, Guo Q, Zeng H, Zhong Z, Zhang Y. Long-term dual-trajectories of TyG and LAP 
and their association with cardiometabolic multimorbidity in midlife: the CARDIA study. Cardiovasc Diabetol. 
2025;24(1):198. https://doi.org/10.1186/s12933-025-02761-1. Epub 2025 05 09. PMID: 40346669.
	26.	Tian Z, Yang L, Li Y, Huang Y, Yang J, Xue F. Associations of different insulin resistance-related indices with the 
incidence and progression trajectory of cardiometabolic multimorbidity: a prospective cohort study from UK biobank. 
Cardiovasc Diabetol. 2025;24(1):257. https://doi.org/10.1186/s12933-025-02819-0. Epub 2025 06 18. PMID: 40533754.

# Page 19

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
	27.	Zhao E, Xie H, Wang R, Dong B, Zhang C. Estimated glucose disposal rate outperforms thirteen other insulin resistance 
indices in predicting new-onset cardiometabolic multimorbidity: a longitudinal study from the china health and retirement 
longitudinal study (CHARLS) and cross-sectional replication from the national health and nutrition examination survey 
(NHANES). Cardiovasc Diabetol. 2026;25(1):205. https://doi.org/10.1186/s12933-026-03218-9. Epub 2026 06 01. 
PMID: 42226282.
	28.	Pan Y, Bi J, Feng L, He X. Association of a novel triglyceride-glucose and non-HDL-to-HDL cholesterol ratio (TyG-
NHHR) index with cardiometabolic multimorbidity: a dual-cohort prospective study in Chinese and European adults. J 
Health Popul Nutr. 2026;45(1):128. https://doi.org/10.1186/s41043-026-01307-9. PMID: 41906188.
	29.	Searle SD, Mitnitski A, Gahbauer EA, Gill TM, Rockwood K. A standard procedure for creating a frailty index. BMC 
Geriatr. 2008;8:24. https://doi.org/10.1186/1471-2318-8-24. Epub 2008 09 30. PMID: 18826625.
	30.	Rockwood K, Mitnitski A. Frailty in relation to the accumulation of deficits. J Gerontol A Biol Sci Med Sci. 
2007;62(7):722–727. https://doi.org/10.1093/gerona/62.7.722. PMID: 17634318.
	31.	Theou O, Haviva C, Wallace L, Searle SD, Rockwood K. How to construct a frailty index from an existing dataset in 10 
steps. Age Ageing. 2023;52(12):afad221. https://doi.org/10.1093/ageing/afad221. PMID: 38124255.
	32.	Chen X, Mao G, Leng SX. Frailty syndrome: an overview. Clin Interv Aging. 2014;9:433–41. 10.2147/CIA.S45300. 
Epub 2014 03 19. PMID: 24672230.
	33.	O’Caoimh R, Sezgin D, O’Donovan MR, Molloy DW, Clegg A, Rockwood K, Liew A. Prevalence of frailty in 62 countries 
across the world: a systematic review and meta-analysis of population-level studies. Age Ageing. 2021;50(1):96–104. 
https://doi.org/10.1093/ageing/afaa219. PMID: 33068107.
	34.	Tian H, Li YM, Wang CQ, Chen GQ, Lian Y. Association between non-insulin-based insulin resistance indicators and 
frailty progression: a national cohort study and mendelian randomization analysis. Cardiovasc Diabetol. 2025;24(1):31. 
https://doi.org/10.1186/s12933-025-02597-9. Epub 2025 01 22. PMID: 39844267.
	35.	Liao J, Wang L, Duan L, Gong F, Zhu H, Pan H, Yang H. Association between estimated glucose disposal rate and 
cardiovascular diseases in patients with diabetes or prediabetes: a cross-sectional study. Cardiovasc Diabetol. 
2025;24(1):13. https://doi.org/10.1186/s12933-024-02570-y. Epub 2025 01 13. PMID: 39806389.
	36.	Wang Z, Zhu J, Xuan S, Dong S, Shen Z, Chen S, He D, Huang H. Associations of estimated glucose disposal rate with 
frailty progression: results from two prospective cohorts. Cardiovasc Diabetol. 2025;24(1):81. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​
1​2​9​3​3​-​0​2​5​-​0​2​6​5​0​-​7​. Epub 2025 02 19. PMID: 39972476.
	37.	Hou D, Liu S, Sun Y, Liu C, Shang X, Pei L, Chen G. Estimated Glucose Disposal Rate Associated With Risk of Frailty 
and Likelihood of Reversion. J Cachexia Sarcopenia Muscle. 2025;16(2):e13814. https://doi.org/10.1002/jcsm.13814. 
Epub 2025 04. PMID: 40245241.
	38.	Ke Z, Wen H, Huang R, Xu X, Yang K, Liu W, Wang S, Zhang X, Guo Y, Liao X, Zhuang X, Zhao J, Pan L, Liao L. Long-
term insulin resistance is associated with frailty, frailty progression, and cardiovascular disease. J Cachexia Sarcopenia 
Muscle. 2024;15(4):1578–86. https://doi.org/10.1002/jcsm.13516. Epub 2024 06 20. PMID: 39031905.
	39.	Li D, Lin J, Yang H, Zhou L, Li Y, Xu Z, Sun L, Zhang X, Xu W, Wang Y. Causal association of modifiable factors 
with cardiometabolic multimorbidity: an exposome-wide Mendelian randomization investigation. Cardiovasc Diabetol. 
2025;24(1):241. https://doi.org/10.1186/s12933-025-02790-w. Epub 2025 06 06. PMID: 40481456.
	40.	Lv L, Zhang P, Chen X, Gao Y. The association between triglyceride glucose-waist height ratio index and cardiometabolic 
multimorbidity among Chinese middle-aged and older adults: a national prospective cohort study. Cardiovasc Diabetol. 
2025;24(1):358. https://doi.org/10.1186/s12933-025-02919-x. Epub 2025 09 02. PMID: 40898229.
	41.	Ruan X, Ling Y, Chen J, Xiang Y, Ruan H, Zhang W, Jing L, Gao X, He Y, Lu X, Chang T, Xu J, Chen J. Joint effects 
of triglyceride glucose index and its obesity-related derivatives with estimated glucose disposal rate on cardiometabolic 
multimorbidity in middle-aged and older Chinese adults: a nationwide cohort study. Cardiovasc Diabetol. 2025;24(1):382. 
https://doi.org/10.1186/s12933-025-02939-7. Epub 2025 10 02. PMID: 41039463.
	42.	Lai H, Deng C, Liao C, Tian R, Liu K, Luo Z, He L, Tu H, Li J. Joint assessment of insulin resistance surrogate indices 
and basal metabolic rate for primary prevention of cardiometabolic multimorbidity: evidence from the China Health and 
Retirement Longitudinal Study (2011–2020). Cardiovasc Diabetol. 2026;25(1):37. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​3​3​-​0​2​5​-​0​
3​0​6​7​-​y​. Epub 2026 01 12. PMID: 41527106.
	43.	Xu Q, Tian X, Xia X, Zhang Y, Zheng M, Wang A. Estimated glucose disposal rate, high sensitivity C-reactive protein 
and cardiometabolic multimorbidity in middle-aged and older Chinese adults: A nationwide prospective cohort study. 
Diabetes Res Clin Pract. 2024;217:111894. https://doi.org/10.1016/j.diabres.2024.111894. Epub 2024 10 15. PMID: 
39414087.
	44.	Peng Y, Zhu BM, You BB, Zhang L, Zhao P, Xiang P, Cheng M. The association of combined metabolic score for insulin 
resistance and frailty index with incident cardiometabolic multimorbidity. Sci Rep. 2026. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​0​3​8​/​s​4​1​5​9​
8​-​0​2​6​-​6​2​1​3​7​-​7​. Epub 2026 07 14. PMID: 42449137.
	45.	Hou X, Wang G, Gao Y. The association between triglyceride glucose-frailty index and cardiometabolic multimorbidity 
among Chinese middle-aged and older adults: a national prospective cohort study. Cardiovasc Diabetol. 2026. ​h​t​t​p​s​:​/​/​d​o​
i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​3​3​-​0​2​6​-​0​3​1​9​1​-​3​. Epub 2026 05 03. PMID: 42071205.

# Page 20

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
	46.	Zhao YC, Wu SQ, Li JK, Sun ZH, Zhang BK, Fu R, Yan M. Predictive value of the combined triglyceride-glucose and 
frailty index for cardiovascular disease and stroke in two prospective cohorts. Cardiovasc Diabetol. 2025;24(1):318. 
https://doi.org/10.1186/s12933-025-02880-9. Epub 2025 08 04. PMID: 40759963.
	47.	Huo G, Chen Y, Tang Y, Zhou D. Association between combined atherogenic and frailty index and cardiovascular events: 
evidence from the CHARLS cohort. Cardiovasc Diabetol. 2025;25(1):33. https://doi.org/10.1186/s12933-025-03051-6. 
Epub 2025 12 31. PMID: 41476290.
	48.	Liu M, Li J, Yan K, Zhang K, Wang M, Guo J, Heisha N, Yang Y, Yuan J, Ye Y, Zhao X. Synergistic interaction and 
cumulative effect between frailty and triglyceride-glucose index exacerbate cardiovascular disease burden in middle-
aged and older adults. Diabetes Res Clin Pract. 2025;226:112354. https://doi.org/10.1016/j.diabres.2025.112354. Epub 
2025 06 27. PMID: 40582575.
	49.	Zhao Y, Hu Y, Smith JP, Strauss J, Yang G. Cohort profile: the China Health and Retirement Longitudinal Study 
(CHARLS). Int J Epidemiol. 2014;43(1):61–8. https://doi.org/10.1093/ije/dys203. Epub 2012 12 12. PMID: 23243115.
	50.	Chen X, Crimmins E, Hu PP, Kim JK, Meng Q, Strauss J, Wang Y, Zeng J, Zhang Y, Zhao Y. Venous blood-based 
biomarkers in the China Health and Retirement Longitudinal Study: rationale, design, and results from the 2015 wave. 
Am J Epidemiol. 2019;188(11):1871–1877. https://doi.org/10.1093/aje/kwz170. PMID: 31364691.
	51.	Wang C, He S, Xie G, Zhang S, Xiong Z, Lu H, Wang Q, Xie L, Wang W, Zou Y, Li X. Associations of longitudinal 
trajectories of triglyceride-glucose index combined with classical and novel obesity indices and cardiovascular disease: 
evidence from a nationwide prospective cohort study in China. Cardiovasc Diabetol. 2025;24(1):431. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​
1​1​8​6​/​s​1​2​9​3​3​-​0​2​5​-​0​2​9​7​2​-​6​. Epub 2025 11 12. PMID: 41225604.
	52.	Zheng X, Han W, Li Y, Jiang M, Ren X, Yang P, Jia Y, Sun L, Wang R, Shi M, Zhu Z, Zhang Y. Changes in the estimated 
glucose disposal rate and incident cardiovascular disease: two large prospective cohorts in Europe and Asia. Cardiovasc 
Diabetol. 2024;23(1):403. https://doi.org/10.1186/s12933-024-02485-8. Epub 2024 11 07. PMID: 39511639.
	53.	Zhang J, Sun Z, Li Y, Yang Y, Liu W, Huang M, Yao K. Association between the cumulative estimated glucose disposal 
rate and incident cardiovascular disease in individuals over the age of 50 years and without diabetes: data from two large 
cohorts in China and the United States. Cardiovasc Diabetol. 2025;24(1):51. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​3​3​-​0​2​5​-​0​2​5​7​
5​-​1​. Epub 2025 01 31. PMID: 39891229.
	54.	Zeng P, Jiang C, Yin H, Zhou M, He H, Yin D, Lin F. Weight-adjusted waist index and deficit accumulation frailty 
trajectories in middle-aged and older adults: a longitudinal study. Nutr J. 2025;24(1):89. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​/​s​1​2​9​3​
7​-​0​2​5​-​0​1​1​5​3​-​1​. Epub 2025 06 03. PMID: 40462132.
	55.	von Elm E, Altman DG, Egger M, Pocock SJ, Gøtzsche PC, Vandenbroucke JP, Initiative STROBE. The Strengthening 
the Reporting of Observational Studies in Epidemiology (STROBE) statement: guidelines for reporting observational 
studies. PLoS Med. 2007;4(10):e296. https://doi.org/10.1371/journal.pmed.0040296. PMID: 17941714.
	56.	Collins GS, Moons KGM, Dhiman P, Riley RD, Beam AL, Van Calster B et al. TRIPOD + AI statement: updated guidance 
for reporting clinical prediction models that use regression or machine learning methods. BMJ. 2024;385:e078378. 
https://doi.org/10.1136/bmj-2023-078378. PMID: 38626948.
	57.	Li C, Ma Y, Yang C, Hua R, Xie W, Zhang L. Association of Cystatin C Kidney Function Measures With Long-term 
Deficit-Accumulation Frailty Trajectories and Physical Function Decline. JAMA Netw Open. 2022;5(9):e2234208. 
https://doi.org/10.1001/jamanetworkopen.2022.34208. Epub 2022 09 01. PMID: 36178684.
	58.	Yan L, Zhou Z, Wu X, Qiu Y, Liu Z, Luo L, Yang Y, Lu X, He J, Xia W. Association between the changes in the estimated 
glucose disposal rate and new-onset cardiovascular disease in middle-aged and elderly individuals: A nationwide 
prospective cohort study in China. Diabetes Obes Metab. 2025;27(4):1859–67. https://doi.org/10.1111/dom.16179. Epub 
2025 01 06. PMID: 39762991.
	59.	Li Y, Li H, Chen X, Liang X. Association between various insulin resistance indices and cardiovascular disease in middle-
aged and elderly individuals: evidence from two prospectives nationwide cohort surveys. Front Endocrinol (Lausanne). 
2024;15:1483468. https://doi.org/10.3389/fendo.2024.1483468. Epub 2024 11 22. PMID: 39649228.
	60.	Zhang Z, Zhao L, Lu Y, Xiao Y, Zhou X. Insulin resistance assessed by estimated glucose disposal rate and risk of 
incident cardiovascular diseases among individuals without diabetes: findings from a nationwide, population based, 
prospective cohort study. Cardiovasc Diabetol. 2024;23(1):194. https://doi.org/10.1186/s12933-024-02256-5. Epub 
2024 06 06. PMID: 38844981.
	61.	Zhang Z, Wang B, Qu L, Huang B. Estimated glucose disposal rate and cardiovascular disease risk: a meta-analysis 
of cohort studies. Front Endocrinol (Lausanne). 2025;16:1740472. https://doi.org/10.3389/fendo.2025.1740472. Epub 
2025 12 12. PMID: 41458544.
	62.	Fan H, Jiang G, Cheng J, Chen H. Predictive value of the combined cholesterol, high-density lipoprotein, glucose 
and frailty indices for cardiometabolic multimorbidity incidence: evidence from a national prospective cohort study. 
Cardiovasc Diabetol. 2026;25(1):200. https://doi.org/10.1186/s12933-026-03213-0. Epub 2026 05 17. PMID: 42144600.
	63.	Feng X, Deng B, Pan Y, Liu K, Lei W, Tang X, Xia J. Associations of cumulative exposure and dynamic trajectories of 
the combined atherogenic and frailty index with incident cardiometabolic multimorbidity: a longitudinal analysis based 
on the China Health and Retirement Longitudinal Study (CHARLS). Cardiovasc Diabetol. 2026. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​1​8​6​
/​s​1​2​9​3​3​-​0​2​6​-​0​3​2​3​5​-​8​. Epub 2026 06 06. PMID: 42251331.

# Page 21

Article in Press
Cardiovascular Diabetology
https://doi.org/10.1186/s12933-026-03467-8
	64.	He D, Li J, Li Y, Zhu J, Zhou T, Xu Y, Wu Q, Cheng Z, Chen Q, Liu Z, Zhu Y. Frailty is associated with the progression of 
prediabetes to diabetes and elevated risks of cardiovascular disease and all-cause mortality in individuals with prediabetes 
and diabetes: Evidence from two prospective cohorts. Diabetes Res Clin Pract. 2022;194:110145. ​h​t​t​p​s​:​/​/​d​o​i​.​o​r​g​/​1​0​.​1​0​1​6​
/​j​.​d​i​a​b​r​e​s​.​2​0​2​2​.​1​1​0​1​4​5​. Epub 2022 11 07. PMID: 36356844.
	65.	He D, Wang Z, Li J, Yu K, He Y, He X, Liu Y, Li Y, Fu R, Zhou D, Zhu Y. Changes in frailty and incident cardiovascular 
disease in three prospective cohorts. Eur Heart J. 2024;45(12):1058–1068. https://doi.org/10.1093/eurheartj/ehad885. 
PMID: 38241094.
	66.	Li J, Chen H, He W, Luo L, Guo X. Frailty index and risk of cardiovascular diseases: a mendelian randomization study. 
Ann Transl Med. 2022;10(18):1007. https://doi.org/10.21037/atm-22-4239. PMID: 36267743.
	67.	Rockwood K. Conceptual Models of Frailty: Accumulation of Deficits. Can J Cardiol. 2016;32(9):1046–50. ​h​t​t​p​s​:​/​/​d​o​i​.​
o​r​g​/​1​0​.​1​0​1​6​/​j​.​c​j​c​a​.​2​0​1​6​.​0​3​.​0​2​0​. Epub 2016 04 20. PMID: 27402367.
	68.	Rockwood K, Howlett SE. Age-related deficit accumulation and the diseases of ageing. Mech Ageing Dev. 2019;180:107–
16. https://doi.org/10.1016/j.mad.2019.04.005. Epub 2019 04 16. PMID: 31002924.
	69.	Atkins JL, Jylhävä J, Pedersen NL, Magnusson PK, Lu Y, Wang Y, Hägg S, Melzer D, Williams DM, Pilling LC. A 
genome-wide association study of the frailty index highlights brain pathways in ageing. Aging Cell. 2021;20(9):e13459. 
https://doi.org/10.1111/acel.13459. Epub 2021 08 25. PMID: 34431594.
Publisher’s note  Springer Nature remains neutral with regard to jurisdictional claims in published maps and institutional 
affiliations.
Authors and Affiliations
Dandan Liu1 · Peng Wang1 · Xueliang Qi1 · Jun Min1 · Min Yin1 · Weiping Chen1 · 
Xinming Luo1 · Jianglong Tu1 · Binbin Zhou1
	 Jianglong Tu
tujianglong85@126.com
	 Binbin Zhou
zhoubinbin15@qq.com
1	
Department of Neurology, The Second Affiliated Hospital of Nanchang University, Nanchang 330006, China

# Supplement MOESM1

Supplementary Table
Supplementary Table 1. Item-level specification of the 28 health deficits included in the frailty index after excluding conditions overlapping with the cardiometabolic multimorbidity outcome.
No.
Domain
Deficit item
Scoring rule
Interpretation
1
Chronic conditions
Physician-diagnosed cancer
Yes = 1; no = 0
Higher score = greater deficit
2
Chronic conditions
Physician-diagnosed arthritis
Yes = 1; no = 0
Higher score = greater deficit
3
Chronic conditions
Physician-diagnosed chronic lung disease
Yes = 1; no = 0
Higher score = greater deficit
4
Chronic conditions
Physician-diagnosed asthma
Yes = 1; no = 0
Higher score = greater deficit
5
Chronic conditions
Physician-diagnosed emotional, nervous, or psychiatric problems
Yes = 1; no = 0
Higher score = greater deficit
6
Chronic conditions
Physician-diagnosed memory-related disease
Yes = 1; no = 0
Higher score = greater deficit
7
Sensory/general health
Vision problems
Yes = 1; no = 0
Higher score = greater deficit
8
Sensory/general health
Hearing problems
Yes = 1; no = 0
Higher score = greater deficit
9
Sensory/general health
General health status
Poor/fair = 1; excellent/very good/good = 0
Higher score = greater deficit
10
Activities of daily living
Difficulty dressing
Yes = 1; no = 0
Higher score = greater deficit
11
Activities of daily living
Difficulty bathing or showering
Yes = 1; no = 0
Higher score = greater deficit
12
Activities of daily living
Difficulty eating
Yes = 1; no = 0
Higher score = greater deficit
13
Activities of daily living
Difficulty getting in or out of bed
Yes = 1; no = 0
Higher score = greater deficit
14
Activities of daily living
Difficulty using the toilet
Yes = 1; no = 0
Higher score = greater deficit
15
Instrumental activities
Difficulty managing money
Yes = 1; no = 0
Higher score = greater deficit
16
Instrumental activities
Difficulty taking medications
Yes = 1; no = 0
Higher score = greater deficit
17
Instrumental activities
Difficulty shopping for groceries
Yes = 1; no = 0
Higher score = greater deficit
18
Instrumental activities
Difficulty preparing meals
Yes = 1; no = 0
Higher score = greater deficit
19
Instrumental activities
Difficulty doing housework
Yes = 1; no = 0
Higher score = greater deficit
20
Mobility/physical function
Difficulty walking 100 yards
Yes = 1; no = 0
Higher score = greater deficit
21
Mobility/physical function
Difficulty rising from a chair after prolonged sitting
Yes = 1; no = 0
Higher score = greater deficit
22
Mobility/physical function
Difficulty climbing several flights of stairs without resting
Yes = 1; no = 0
Higher score = greater deficit
23
Mobility/physical function
Difficulty lifting or carrying >10 pounds
Yes = 1; no = 0
Higher score = greater deficit
24
Mobility/physical function
Difficulty picking up a coin from a table
Yes = 1; no = 0
Higher score = greater deficit
25
Mobility/physical function
Difficulty stooping, kneeling, or crouching
Yes = 1; no = 0
Higher score = greater deficit
26
Mobility/physical function
Difficulty reaching arms above shoulder level
Yes = 1; no = 0
Higher score = greater deficit
27
Mental health
Depressive symptoms (CESD-10)
CESD-10 <=10 = 0; >10 = 1
Higher score = greater deficit
28
Cognitive function
Memory and orientation performance
Continuous deficit score from 0 to 1
Higher score = greater deficit
Note. Hypertension, diabetes, heart disease, and stroke were excluded from the original 32-item deficit list because they overlap with the cardiometabolic multimorbidity outcome. The final frailty index therefore comprised 28 health deficits covering chronic conditions, sensory and self-rated health, activities of daily living, instrumental activities of daily living, mobility and physical function, depressive symptoms, and cognitive performance. Binary deficits were coded as 1 when present and 0 when absent. Depressive symptoms were classified according to the prespecified CESD-10 threshold, whereas cognitive performance was represented by a continuous deficit score ranging from 0 to 1. The frailty index was calculated as the sum of the deficit scores divided by the total number of included deficits (28), with higher values indicating greater frailty burden. Detailed item definitions and scoring rules are provided in the table.
Supplementary Table 2. Variance inflation factors for baseline exposure models of incident cardiometabolic multimorbidity
Variable
METS-IR model
FI model
METS-IR-FI model
Exposure in the corresponding model
1.2
1.2
1.2
Sex
2
2.1
2.1
Marital status
1.1
1.1
1.1
Age
1.3
1.3
1.3
Residence
1.1
1.1
1.1
Drinking status
1.4
1.4
1.4
Smoking status
1.6
1.6
1.6
Education level
1.3
1.3
1.3
Liver disease
1
1
1
Kidney disease
1
1
1
Dyslipidemia
1.5
1.5
1.5
Hypertension
1.4
1.3
1.3
Glucose-lowering medication use
1.1
1.1
1.1
Antihypertensive medication use
1.4
1.4
1.4
Lipid-lowering medication use
1.5
1.5
1.5
Note. Variance inflation factors (VIFs) were assessed separately for each baseline exposure and its covariates. The exposure row gives the VIF for the exposure named in each column. Abbreviations: FI, frailty index; METS-IR, metabolic score for insulin resistance; VIF, variance inflation factor.
Supplementary Table 3. Baseline Cardiometabolic Disease Burden and Incident Cardiometabolic Multimorbidity in the CHARLS Cohort
Characteristic
n / N
%
Baseline disease burden at Wave 1
No cardiometabolic disease
NA
NA
Exactly one cardiometabolic disease
NA
NA
Baseline component diagnoses
Diabetes or hyperglycaemia
596 / 4,830
12.34
Heart disease
439 / 4,847
9.06
Stroke
57 / 4,853
1.17
Incident CMM and timing of first assessment
All incident CMM cases
416 / 4,859
8.56
First recorded at Wave 2
18 / 416
4.33
First recorded at Wave 3
89 / 416
21.39
First recorded after Wave 3
309 / 416
74.28
Participants excluded at the Wave 3 landmark with CMM
107 / 4,859
2.20
Participants retained at the Wave 3 landmark
4,752 / 4,859
97.80
Disease combinations at first CMM ascertainment
Diabetes or hyperglycaemia and heart disease only
NA
NA
Diabetes or hyperglycaemia and stroke only
NA
NA
Heart disease and stroke only
NA
NA
All three component diseases
NA
NA
Note. CMM was defined as the presence of at least two of the following conditions: diabetes or hyperglycaemia, heart disease, and stroke. Baseline component percentages use the number with data for each condition. Wave 1 interviews took place from June 2011 to March 2012 and Wave 3 interviews from July 2015 to January 2016 in the analytic cohort. The first follow-up outcome assessment was at Wave 2. Participants with CMM first recorded at Wave 2 or Wave 3 were excluded from the Wave 3 landmark risk set. NA indicates that the joint disease status needed to identify the count was unavailable. Abbreviations: CHARLS, China Health and Retirement Longitudinal Study. CMM, cardiometabolic multimorbidity. NA, not available.
Supplementary Table 4. STROBE reporting checklist for cohort studies
Item
Reporting recommendation
Manuscript location and status
1a
Identify the study design in the title or abstract.
Reported. Title and Abstract, Methods.
1b
Provide a balanced summary of the methods and findings.
Partly reported. Abstract. Association estimates in the abstract differ from those in the revised tables.
2
Describe the scientific background and rationale.
Reported. Introduction.
3
State the objectives and any prespecified hypotheses.
Reported. Introduction, final paragraph.
4
Present key elements of the study design early.
Partly reported. Abstract, Methods and Study design and participants. The repeated-measure time origin is not specified in the main text.
5
Describe the setting, locations, and relevant recruitment, exposure, and follow-up dates.
Reported across Methods, Study design and participants, and Supplementary Table 3.
6a
Specify eligibility, selection, and follow-up methods.
Partly reported. Methods, Study design and participants and CMM outcome, Figure 1, and Supplementary Table 3. Landmark eligibility is described in the supplementary material.
6b
For matched studies, specify matching criteria and group sizes.
Not applicable. No matched design.
7
Define outcomes, exposures, predictors, confounders, and effect modifiers. Give diagnostic criteria where applicable.
Partly reported. Methods, METS-IR through Statistical analysis, and Supplementary Table 1. Details on clinical covariate derivation and biomarker input units are incomplete.
8*
Give data sources and measurement details. Describe comparability across groups, where relevant.
Partly reported. Methods, METS-IR through Covariates, and Supplementary Table 1. Wave-specific sources require clarification.
9
Describe efforts to address potential bias.
Partly reported. Methods, eligibility and sensitivity analyses. Discussion, Strengths and limitations.
10
Explain how the study size was determined.
Reported. Methods, Study design and participants, and Figure 1 describe the cohort and sequential selection.
11
Explain how quantitative variables were handled and why cut points were chosen.
Partly reported. Methods, Statistical analysis, and Table 2. Standardization, tertiles, and spline percentiles are described. Tertile cut points are unavailable in the current report.
12a
Describe statistical methods, including how confounding was addressed.
Reported. Methods, Statistical analysis, and Table 2 note.
12b
Describe methods for subgroup and interaction analyses.
Reported. Methods, Statistical analysis, and Table 4.
12c
Explain the handling of missing data.
Partly reported. Methods, Study design and participants and Statistical analysis, and Table 6 note. The pooling method is reported. Details of the imputation model are incomplete.
12d
Explain the handling of loss to follow-up, if applicable.
Partly reported. Methods, CMM outcome. Last available assessment is specified. Reasons for end of follow-up are not separated.
12e
Describe sensitivity analyses.
Reported. Methods, Statistical analysis, and Table 6.
13a*
Report participant counts at each stage of selection and follow-up.
Partly reported. Figure 1 and Supplementary Table 3. Baseline and landmark counts are available. Follow-up completion counts are not separately reported.
13b*
Report reasons for non-participation or exclusion at each stage.
Partly reported. Methods, Study design and participants, and Figure 1. Prevalent CMM and missing diagnostic information are combined.
13c*
Consider using a participant flow diagram.
Reported. Figure 1.
14a*
Report participant characteristics, exposures, and potential confounders.
Reported. Table 1 and Supplementary Table 3.
14b*
Report the number with missing data for each variable of interest.
Partly reported. Condition-specific denominators appear in Supplementary Table 3. A complete variable-level summary is not included in the current report.
14c*
Summarize follow-up time, including overall duration as applicable.
Partly reported. Supplementary Table 3 reports interview periods. Follow-up summary statistics are not yet in the current manuscript.
15*
Report the number of outcome events or summary measures over time.
Reported. Results, Study population and baseline characteristics, and Supplementary Table 3.
16a
Give unadjusted and adjusted estimates with precision. State what was adjusted for and why.
Partly reported. Tables 2–4 and Methods, Covariates and Statistical analysis. The adjustment sets are listed.
16b
Report category boundaries for categorized continuous variables.
Not reported. Table 2 identifies tertile groups.
16c
Consider translating relative estimates into absolute risks for a meaningful period, if relevant.
Not reported. Association estimates are presented as HRs.
17
Report subgroup, interaction, sensitivity, and other analyses.
Reported. Results, Tables 3–6, and Figures 3–5.
18
Summarize key results in relation to the study objectives.
Reported. Discussion, opening paragraph.
19
Discuss sources of bias and imprecision, and their possible direction and magnitude.
Partly reported. Discussion, Strengths and limitations. Direction and magnitude are not quantified.
20
Interpret results in light of the study objectives, limitations, multiplicity, and related evidence.
Partly reported. Discussion and Conclusions. Interpretation of prediction metrics is qualified.
21
Discuss the external validity of the findings.
Reported. Discussion, Strengths and limitations.
22
Report funding sources and the role of funders.
Partly reported. Declarations, Funding. The funders’ role is not stated.
Note. The recommendations are adapted from the STROBE checklist for cohort studies. The asterisk denotes items for which the checklist requests reporting by exposure group where applicable. STROBE, Strengthening the Reporting of Observational Studies in Epidemiology. HR, hazard ratio. CMM, cardiometabolic multimorbidity. Source: https://www.strobe-statement.org/checklists/.

