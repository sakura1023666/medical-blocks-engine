# 对抗攻击输入 paper_061 Q1

## 研究问题
Q1：本研究预设了几个分组/亚型/类别？数量是数据驱动还是先验指定？是否假设了暴露-结局关系的方向（线性、单调、U型）？

## AI-A 初稿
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

## 论文 CHUNK
# Page 1

Racial and ethnic differences in the association between pediatric phthalate 
exposures and antibody response to vaccination from NHANES 2015-2016
Marina Oktapodas Feiler a,*,1
, Michele Salerno b,c,1
, Xuewen Pei a, Elena Colicino b,d
a Department of Epidemiology and Environmental Health, School of Public Health and Health Professions, State University of New York at Buffalo, USA
b Department of Environmental Medicine, Icahn School of Medicine at Mount Sinai, NY, USA
c Data Science Unit, Fondazione IRCCS Istituto Nazionale Dei Tumori di Milano, Milan, Italy
d Department of Biosciences, University of Milan, Milan, Italy
A R T I C L E I N F O
Keywords:
Plasticizers
Vaccine
DTP
Sex-differences
Mixtures
Qgcomp
BKMR
A B S T R A C T
Background: Phthalates are endocrine-disrupting chemicals widely present in consumer products. Increasing 
evidence suggests phthalates may impair immune responses, including antibody production following vaccina­
tion. Racial and ethnic disparities in phthalate exposure have been documented in the United States, yet little is 
known about whether associations with vaccine-induced immunity differ across sexes and racial/ethnic groups.
Methods: Data from the 2015-2016 National Health and Nutrition Examination Survey (NHANES) were analyzed 
for 387 children aged 6-17 years with complete data on urinary phthalate metabolites, serum antibody con­
centrations against tetanus and pertussis, and relevant covariates. Linear regression, Quantile G-computation, 
and Bayesian Kernel Machine Regression (BKMR) were used to evaluate associations between phthalates and 
antibody levels, with models adjusted for age, sex, BMI, family income-to-poverty ratio, and creatinine. Sex and 
racial/ethnic differences were evaluated in stratified analyses.
Results: Two phthalate metabolites, mono-(2-ethylhexyl) phthalate (MEHP) and mono-(2-ethyl-5-hydroxyhexyl) 
phthalate (MEHHP), were negatively associated with tetanus and pertussis antibody concentrations in individual 
chemical analysis, with antibody levels approximately 10-12% lower for each doubling of exposure, several 
associations remained after correction for multiple testing comparisons. In stratified analyses, associations were 
more pronounced among females and White children. Using quantile g-computation, the phthalate mixture was 
associated with lower pertussis antibody levels in females (ψ = −0.26; 95% CI: −0.51, −0.01), but not in males 
or in the overall population. Grouped analyses of correlated metabolites (e.g., ∑DEHP) revealed inverse as­
sociations with antibody levels, particularly in females. Bayesian Kernel Machine Regression did not identify 
statistically significant overall mixture effects, but suggested heterogeneity driven by specific metabolites.
Conclusions: Higher phthalate exposures were associated with lower vaccine-induced antibody concentrations in 
U.S. children, with potential sex and racial/ethnic differences. These findings underscore the importance of 
addressing environmental exposures as contributors to health disparities in the US.
1. Introduction
Phthalates are a group of synthetic chemicals widely used to increase 
the flexibility and durability of plastics and are present in numerous 
consumer products, including toys, food packaging, medical devices, 
and personal care products (Casale and Rice, 2025; Wang et al., 2019). 
Human exposure occurs through ingestion, inhalation, and dermal ab­
sorption, making it nearly unavoidable in daily life (Casale and Rice, 
2025; Wang et al., 2019; Wang and Qian, 2021; Hauser and Calafat, 
2005). Although phthalates are rapidly metabolized and excreted, 
repeated and prolonged exposure can still have harmful effects (Wang 
and Qian, 2021). Phthalates are recognized endocrine-disrupting 
chemicals, potentially causing long-term damage to various organs. 
For instance, they have been linked to complications during pregnancy, 
developmental delays in children, and disruptions in the reproductive 
system, affecting both young children and adolescents (Wang and Qian, 
* Corresponding author. 270 Farber Hall, Department of Epidemiology and Environmental Health School of Public Health and Health Professions, University at 
Buffalo, Buffalo, NY, 14214, USA.
E-mail address: marinaok@buffalo.edu (M.O. Feiler). 
1 Authors contributed equally to manuscript.
Contents lists available at ScienceDirect
Environmental Research
journal homepage: www.elsevier.com/locate/envres
https://doi.org/10.1016/j.envres.2026.124973
Received 10 February 2026; Received in revised form 2 June 2026; Accepted 4 June 2026  
Environmental Research 305 (2026) 124973 
Available online 4 June 2026 
0013-9351/© 2026 Elsevier Inc. All rights are reserved, including those for text and data mining, AI training, and similar technologies. 


# Page 2

2021; Swan, 2008; Ferguson et al., 2019).
Children are disproportionately exposed to and vulnerable to 
phthalates compared with adults. Children receive higher chemical 
doses per kilogram body weight and have rapidly developing organ 
systems (endocrine, reproductive, and nervous) with immature meta­
bolic and detoxification pathways, increasing susceptibility to disrup­
tion during critical windows of development (Hauser and Calafat, 2005; 
Braun et al., 2013). Children and adolescents experience elevated 
exposure to phthalates through age-specific behaviors and product use 
patterns. In younger children, exposure may occur through playing on 
floors, hand-to-mouth behaviors, and contact with phthalate-containing 
toys and indoor dust (Wang et al., 2019; Braun et al., 2013). In ado­
lescents, exposures may more commonly arise from diet, food pack­
aging, and increased use of personal care products such as lotions, 
shampoos, and cosmetics, contributing to dermal absorption and inha­
lation exposures (Wang et al., 2019; Braun et al., 2013). Phthalates are 
ubiquitous in indoor environments, food packaging, personal care 
products, and household materials, producing multiple simultaneous 
exposure routes that are difficult to eliminate (Giovanoulis et al., 2018). 
Although individual phthalate metabolites have short biological 
half-lives, continuous contact with multiple sources results in a “pseu­
do-persistent” internal exposure profile during critical windows of 
development (Silva et al., 2004; Wittassek et al., 2011).
Previous studies have demonstrated that phthalates can negatively 
affect the endocrine system, leading to hormonal imbalances that in­
fluence immune development and function (Sharma et al., 2020), and 
supporting the sexually dimorphic effects of phthalates. Hormones 
regulate critical immune processes, including the differentiation and 
balance of T-helper 1 (Th1) and T-helper 2 (Th2) cells, which regulate 
cell-mediated 
responses 
and 
stimulate 
antibody 
production 
(Yavropoulou et al., 2000). Prior research has linked phthalate exposure 
to altered immune function, slower neurodevelopment, higher rates of 
respiratory diseases, and changes in cytokine and immunoglobulin 
levels in children (Braun et al., 2013; Xiang et al., 2025). These findings 
support the hypothesis that phthalates may be associated with altered 
immune regulation and potentially with differences in vaccine-induced 
antibody responses.
Racial and ethnic disparities in both environmental exposures and 
immune-related outcomes are well documented in the United States. 
Prior studies show that children from minoritized racial and ethnic 
groups often experience higher phthalate exposures, partly due to 
product use patterns, diet, and housing environments (James-Todd 
et al., 2016; Welch et al., 2023). At the same time, differences in base­
line health and social determinants of health may shape immune re­
sponses to vaccines (Zimmermann and Curtis, 2019). Despite these 
known inequities, few studies have examined whether the immunotoxin 
effects of phthalates vary across racial and ethnic groups. Existing evi­
dence from U.S. studies suggests potential effect modification by race, 
with stronger associations observed among Black and Hispanic partici­
pants for outcomes such as preterm birth and metabolic disruption 
(Welch et al., 2023; Huang et al., 2014). Identifying racial and ethnic 
differences in phthalate exposure and associated immune outcomes is 
important for understanding and addressing environmental health dis­
parities. These differences often reflect underlying structural and envi­
ronmental inequities, including variations in housing, consumer product 
use, and access to resources, rather than inherent biological suscepti­
bility (Trasande et al., 2013; Zota et al., 2014; Nguyen et al., 2020). 
Moreover, heterogeneity in immune responses across populations may 
contribute to variability in vaccine-induced antibody concentrations, 
potentially affecting the strength and duration of protection against 
vaccine-preventable 
infectious 
diseases 
(Poland 
et 
al., 
2018; 
Haralambieva et al., 2014). Accounting for these differences is therefore 
essential for identifying vulnerable subgroups and informing targeted, 
equitable public health interventions. Due to the limited number of 
studies on phthalates and immune outcomes, only one prior study has 
investigated phthalate mixtures in relation to vaccine-induced antibody 
responses (Feiler et al., 2025). To fill this gap, the present study uses data 
from the 2015–2016 National Health and Nutrition Examination Survey 
(NHANES), a nationally representative sample of the U.S. population, to 
examine the association between phthalate exposure and antibody 
concentrations against tetanus and pertussis in children aged 6-17 years. 
Specifically, we evaluate whether these associations differ by sex and 
race/ethnicity, providing new insight into the intersection of environ­
mental exposures and immune function across demographics.
2. Materials and methods
2.1. Study population
The National Health and Nutrition Examination Survey (NHANES) 
2015-2016 cycle initially recruited 9971 participants. For this analysis, 
we restricted the sample to individuals younger than 18 years. Partici­
pants with missing data on phthalate metabolites, antibody levels, or 
creatinine values were excluded, yielding a reduced sample of 450 
children. Race/ethnicity was categorized as White, Black, or Hispanic; 
other groups were excluded due to small sample sizes. Outliers were 
then identified and removed using the interquartile range (IQR) method, 
defined as values outside the range of (Q1 −3 ⋅IQR) to (Q3 +3 ⋅IQR) for 
any variable. A total of 6 participants were excluded as outliers. After 
these exclusions, the final analytic sample consisted of 387 children 
(Fig. S1).
2.2. Concentration of antibody response to vaccination
Blood samples from the 2015-2016 NHANES cycle were analyzed for 
immunoglobulin G (IgG) levels to assess antibody concentrations in the 
population against two bacterial toxins: pertussis toxin (PT) from Bor­
detella pertussis and tetanus toxin (TT) from Clostridium tetani(NCHS) 
CfDCaPCNCfHS). Antibody concentrations were quantified using a 
microsphere-based multiplex antibody capture assay (MMACA), in 
which diluted serum samples are incubated with antigen-conjugated 
fluorescent beads and antibody binding is detected using a 
phycoerythrin-labeled secondary antibody on an xMAP platform. Lab­
oratory analyses were conducted at the Microbial Pathogenesis and 
Immune Response Laboratory, Division of Bacterial Diseases, National 
Center for Disease Control and Prevention (CDC), Atlanta, GA, following 
NHANES laboratory protocols (Zota et al., 2014). Antibody concentra­
tions were reported in International Unites per milliliter (IU/mL) and 
log2-transformed to reduce skewness and address nonlinearity (Zota 
et al., 2014). These antigens are included in the diphtheria, tetanus, 
and pertussis (DTaP) vaccine, a five-dose series given at 2-, 4-, 6-, 15-18 
months, and 4-6 years of age ((CDC) CfDCaP, 2025).
There is no established threshold for IgG levels that definitively in­
dicates immunological protection against pertussis. However, IgG anti­
body concentrations against pertussis toxin are commonly used to 
evaluate immune response to vaccination or natural infection (Mattoo 
and Cherry, 2005). In contrast, for tetanus, an antibody level of ≥0.01 
IU/mL, as measured by specific neutralization tests, is generally 
considered sufficient to confer protection (Organization, 2018).
2.3. Concentrations of phthalate metabolites
Urine samples were treated by enzyme deconjugation, to remove the 
glucuronic group, after which they used a technique called Solid Phase 
Extraction (SPE) to purify the samples. The technique used to detect the 
presence of the various phthalate metabolites in the samples is High 
Performance Liquid Chromatography (HPLC), that is, the sample is 
separated in a chromatographic column, based on its chemical proper­
ties. Each metabolite was analyzed with specific detection limits for the 
minimum concentration at which a substance can be detected. In case 
the results were below the limit of detection (LOD), these values were 
imputed and calculated by dividing the LOD by the square root of 2.
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
2 


# Page 3

We quantified all phthalate and plasticizer metabolites available in 
the NHANES 2015-2016 laboratory dataset, comprising 16 urinary 
biomarkers: Mono(carboxyisononyl) phthalate (MCNP), Mono(carbox­
yisoctyl) phthalate (MCOP), Mono-2-ethyl-5-carboxypentyl phthalate 
(MECPP), MHIBP phthalate (MHIBP), Mono-n-butyl phthalate (MnBP), 
Mono-(3-carboxypropyl) 
phthalate 
(MCPP), 
MCOCH 
phthalate 
(MCOCH), Mono-ethyl phthalate (MEP), Mono-3-hydroxy-n-butyl 
phthalate 
(MHBP), 
Mono-(2-ethyl-5-hydroxyhexyl) 
phthalate 
(MEHHP), Cyclohexane 1,2-dicarboxylic acid monohydroxy isononyl 
ester (MINCH), Mono-(2-ethyl)-hexyl phthalate (MEHP), Mono-isobutyl 
phthalate (MiBP), Mono-isononyl phthalate (MINP), Mono-(2-ethyl-5- 
oxohexyl) phthalate (MEOHP), Mono-benzyl phthalate (MBzP). Con­
centrations are reported with the unit nanograms per milliliter (ng/mL) 
and reported in Table S1, correlations among phthalates are reported in 
Fig. S2.
Phthalate concentrations were then adjusted by considering the 
presence of creatinine in the urine. The adjustment for creatinine helps 
to account for variability in urine dilution, which can vary among in­
dividuals due to factors such as fluid intake. Because creatinine is pro­
duced in relatively constant amounts by the body, its concentration in 
urine is considered a reliable indicator of urinary dilution (O'Brien et al., 
2016). Variables for phthalates were adjusted by dividing the concen­
tration of phthalates with the concentration of creatinine in urine. To 
reduce the effect of skewness, the concentrations of all metabolites were 
log2-transformed.
2.4. Covariates
Several covariates were considered as risk factors or potential con­
founders for the phthalate-vaccine response associations based on a- 
priori knowledge which was used to develop a directed acyclic graph 
(DAG) developed in DAGitty, version 3.1 (Fig. S3). (Textor et al., 2016) 
The minimally sufficient set of confounders that appeared in the DAG 
and were available in NHANES were ultimately adjusted for in models 
including children's age (in years), children's sex (boys vs. girls), the 
ratio of family income to poverty, and race/ethnicity categorized into 
three groups: White, Black, and Hispanic. The ratio of family income to 
poverty was calculated by dividing family income by the poverty 
guidelines specific to the survey year. When family income was reported 
in detailed categories, the midpoint of the range was used to compute 
the ratio. If the respondent only reported income as “<$20,000” or 
“≥$20,000,” the value was not calculated due to insufficient accuracy of 
the income data. The ratio provides insights into the economic status of 
households, with a range of 0.00-5.00 or greater. Values below 1.00 
indicate that the household income is below the poverty line, between 
1.00 and 1.99 indicate household income is marginally above the 
poverty line, a ratio of 1.50 has an income equal to 150% of the poverty 
line, and so on. Finally, values of 5.00 or more indicate households with 
incomes well above the poverty line, while missing data or generic 
categories prevented the calculation of the ratio in some cases.
2.5. Statistical analysis
Both the outcomes (pertussis and tetanus antibody concentrations) 
and the phthalate exposures were log2-transformed across analyses, and 
both the coefficients and confidence intervals were transformed into 
percentage terms using the formula 
(
2β −1
)
× 100 for individual and 
parent group chemical analysis.
2.6. Individual chemical analysis
Linear regression models estimated the associations between indi­
vidual phthalates and antibody concentrations, adjusting for age, sex, 
race/ethnicity, and ratio of family income to poverty. Subgroup analyses 
were conducted by stratifying data by sex and race/ethnicity to explore 
potential differences in associations (Table S2). After that, we conducted 
additional analysis grouping metabolites by parent compound to reduce 
collinearity, given the moderate correlation (Table S3, Fig. S2) observed 
among several phthalate metabolites (Table S4). We constructed expo­
sure variables by summing phthalates concertation sharing structural or 
functional similarities. Specifically, low molecular weight metabolites 
(MEP, MnBP, MiBP, MHIBP, MCPP, MHBP, MBzP) were combined to 
create the low molecular weight variable, high molecular weight me­
tabolites (MEHHP, MEOHP, MECPP, MCOCH, MCNP, MCOP, MINCH, 
MINP)were combined to create the high molecular weight variable, 
DEHP metabolites (MHBP, MEHHP, MEOHP, MECPP, MEHP) were 
combined to create a ∑DEHP variable, the phthalates present into the 
personal care product (MHBP, MnBP, MEP) were combined to create a 
∑personal care product variable and the antiandrogenic metabolites 
(MHBP, MEHHP, MEOHP, MECPP, MEHP, MnBP, MiBP, MBzP) were 
combined to create the antiandrogenic variable. All summed variables 
were log2 transformed and analyzed using the same modeling frame­
work as individual metabolites.
2.7. Quantile G-computational approach
The Quantile G-Computation Approach was applied using the 
qgcomp R package (R version 4.3.1), to examine the association between 
log2-transformed antibody levels for pertussis and tetanus and mixtures 
of phthalate exposures. In the phthalate mixture we included all 
phthalates individually, ranked in deciles. To obtain robust estimates 
and confidence intervals, we performed 1000 bootstrap iterations of the 
model. All analyses were adjusted for the same set of covariates, and we 
also stratified the analyses by sex and race/ethnicity (Table S5).
2.8. Bayesian Kernel Machine Regression (BKMR)
Bayesian Kernel Machine Regression (BKMR) method was applied to 
analyze the association between log2-transformed antibody response for 
tetanus and pertussis and the phthalate exposure mixtures, considering 
non-linear and non-additive relationships, while adjusting for the set of 
covariates. All phthalate exposures were standardized and the BKMR 
model was fitted using the bkmr R package (R version 4.3.1) with 
10,000 iterations. To assess convergence, we generated trace plots, re­
sidual variance and exposure significance. We also calculated posterior 
inclusion probabilities (PIP) to identify the significance of each exposure 
into the model (Table S6). We estimated the overall association of 
phthalate exposure at different quantiles. For further interpretation, we 
visualized the associations of individual phthalates at various percen­
tiles of other exposures and examined the chemical synergies. We also 
evaluated sex- and race/ethnicity-stratified analyses. Due to correlation 
among exposures, we also evaluated whether grouping variables 
improved model stability (e.g., convergence diagnostics) (Table S7).
3. Results
3.1. Study population characteristics
Demographic characteristics are shown in Table 1. The cohort con­
sisted of 387 children aged 6-17 years, with a mean age of 11.17 years 
(SD = 3.39). The sample was evenly distributed by gender, with 46% 
girls (n = 177) and 54% boys (n = 210). Age distribution across the three 
categories (6-9, 10-13, 14-17 years) was similar between boys and girls. 
The ratio of family income to poverty was comparable across genders, 
with a mean of 1.88 (SD = 1.39).
Hispanic children constituted the largest group (43%), followed by 
White (34%) and Black (23%) children. Tetanus and pertussis antibody 
levels had some gender and racial/ethnic differences. For example, boys 
had higher average levels of antibodies against both tetanus toxin, (2.87 
(SD = 1.72) IU/mL versus 2.82 (SD = 1.95) IU/mL in girls) and for 
antibody levels against pertussis toxin (−0.48 (SD = 1.90) IU/mL versus 
−0.50 (SD = 2.09) IU/mL in girls). Among racial/ethnic groups, 
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
3 


# Page 4

Hispanic children had slightly higher levels of tetanus antibodies 
compared to their White and Black counterparts. Specifically, Hispanic 
children had an average of 3.03 (SD = 1.80) IU/mL for tetanus anti­
bodies, whereas White children had 2.55 (SD = 1.91) IU/mL, and Black 
children had 2.94 (SD = 1.70) IU/mL, respectively. In contrast, pertussis 
antibody levels were highest among White children, with a mean of 
−0.42 (SD = 2.07), compared with Black children −0.53 (SD = 2.01) 
and Hispanic children −0.53 (SD = 1.93).
3.2. Phthalate metabolite concentrations
Linear regressions models revealed that among the 16 phthalates 
included in the study, two, MEHHP and MEHP, corresponding to Mono- 
(2-ethyl-5-hydroxyhexyl) phthalate and Mono-(2-ethyl)-hexyl phtha­
late, respectively, showed statistically significant negative associations 
with antibody levels for pertussis and tetanus. For a doubling increase in 
MEHHP, pertussis antibody levels had a 11.66% reduction (β = −11.66 
(95% CI: −21.85, −0.13; q-value = 0.31) (Fig. 1, Table S2)), while for 
each doubling of MEHP concentrations, there was a 12% reduction in 
pertussis antibodies (β =
−11.81 (95% CI: −20.85, −1.74; q- 
value = 0.31), and for tetanus antibodies (β = −11.70 (95% CI: −21.12, 
−1.15; q-value = 0.46 (Fig. 2, Table S2)). After adjusting for multiple 
comparisons using the false discovery rate (FDR) method, the adjusted 
p-values exceeded the conventional threshold for statistical significance 
(p > 0.05).
Figs. 1 and 2, and Table S2 also illustrate the results of the gender- 
stratified analyses; these results highlight the potential gender-specific 
effects of phthalates on the immune response to pertussis and tetanus. 
For pertussis antibody levels, the phthalates MEHP, MECPP, and 
MEHHP were observed to be nominally associated with reduced 
response in females and not in males. In females, the MEHP-antibody 
relationship remained statistically significant after FDR correction, 
showing that a doubling in MEHP led to a 23.11% reduction of pertussis 
antibody levels (95% CI: −35.21, −8.76; q-value = 0.045). The phtha­
lates MEHP (β = −19.36; 95% CI: −32.56, −3.56; q-value = 0.24) and 
MEHHP (β = −19.61; 95% CI: −33.97, −2.14; q-value = 0.24) were 
negatively associated with tetanus antibody levels in female only, but 
those findings did not survive the multiple testing comparisons.
In race/ethnicity-stratified models, a doubling increase in exposure 
to both MEHHP, MEOHP phthalates was associated with a reduction of 
antibody levels for both tetanus and pertussis in White children (Figs. 1 
and 2, Table S2). In White children, the associations with pertussis 
antibody levels remained significant after correcting for multiple testing 
comparisons: for every doubling of MEHHP concentrations, pertussis 
antibody levels had a 33.6% reduction (95% CI: −48.12, −15.00; q- 
value = 0.021) (Fig. 1, Table S2), while for every doubling in MEOHP 
concentrations, we observed a 30.6% reduction of pertussis antibody 
levels (95% CI: −45.96, −10.95; q-value = 0.035 (Fig. 1, Table S2)).
To address potential collinearity among correlated metabolites, we 
examined grouped exposures based on parent compounds (Fig. S4–S8). 
Table 1 
Demographic characteristics and antibody levels (NHANES, 2015-2016).
Characteristic
Full sample
Girls
Boys
White
Black
Hispanic
(n = 387)
(n = 177, 46%)
(n = 210, 54%)
(n = 131, 34%)
(n = 88, 23%)
(n = 168, 43%)
Child age (years)
11.17 (3.39)
11.14 (3.41)
11.20 (3.39)
11.53 (3.40)
11.13 (3.29)
10.91 (3.43)
6-9
39%
41%
38%
34%
41%
42%
10-13
30%
29%
33%
32%
28%
29%
14-17
31%
30%
29%
34%
31%
29%
Family income to poverty ratio
1.88 (1.39)
1.87 (1.34)
1.90 (1.42)
2.51 (1.40)
1.43 (1.17)
1.63 (1.32)
Log 2 Tetanus and Pertussis antibody levels (IU/mL)
Pertussis toxin antibody
−0.49 (1.99)
−0.50 (2.09)
−0.48 (1.90)
−0.42 (2.07)
−0.53 (2.01)
−0.53 (1.93)
Tetanus toxin antibody
2.85 (1.83)
2.82 (1.95)
2.87 (1.72)
2.55 (1.91)
2.94 (1.70)
3.03 (1.80)
Race/Ethnicity
White
33%
34%
33%
100%
-
-
Black
23%
24%
22%
-
100%
-
Hispanic
44%
42%
45%
-
-
100%
Gender
Boys
54%
-
100%
53%
52%
56%
Girls
46%
100%
-
47%
48%
44%
Fig. 1. Associations between individual creatinine-adjusted phthalate exposures and response levels of the pertussis (SSPT) toxoid in the overall population, and in 
sex- and race/ethnicity stratified analysis. All linear models were adjusted for child age, sex, race/ethnicity, and ratio of family income to poverty. All results are 
reported as the percent change (%) in mean antibody levels for a doubling of the individual phthalate exposure (ie, (2β – 1) × 100%, where β represents regression 
coefficients).
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
4 


# Page 5

Notably, the ∑DEHP metabolites showed a statistically significant in­
verse association with pertussis antibody levels (β = −3.12, 95% CI: 
−5.95, −0.20). This association was stronger in stratified analyses, 
particularly among females (β = −5.69, 95% CI: −9.96, −1.22) and 
white children (β = −8.38, 95% CI: −13.66, −2.78) (Fig. S6, Table S4). 
These findings suggest that grouping correlated metabolites may reveal 
associations that are less apparent in single-metabolite models.
3.3. Quantile G-computational approach
Results from the quantile G-computation regressions suggested 
insufficient statistical evidence to support a significant association be­
tween the phthalate exposure mixture and antibody response to both 
pertussis and tetanus vaccination in the overall population (Fig. 3, 
Table S5).
Sex-stratified analyses showed that the phthalate mixture was asso­
ciated with a reduced pertussis antibody levels in females (ψ = −0.26; 
95%CI: −0.51, −0.01; p-value = 0.048), but not in males (ψ = 0.10; 95% 
CI: −0.11, 0.31; p-value = 0.36). No significant associations were 
identified between the phthalate mixture and tetanus antibody levels 
(Fig. S9, Table S5).
Stratifying by race/ethnicity, no significant associations were 
observed. The p-values for exposure mixture coefficients (ψ) remained 
non-significant across all ethnic groups (White, Black, Hispanic), sug­
gesting the absence of a relationship between the phthalate mixture and 
antibody levels across all ethnic groups. However, it is worth noting 
Fig. 2. Associations between individual creatinine-adjusted phthalate exposures and response levels of the tetanus (SSTT) toxoid in the overall population, and in 
sex- and race/ethnicity stratified analysis. All linear models were adjusted for child age, sex, race/ethnicity, and ratio of family income to poverty. All results are 
reported as the percent change (%) in mean antibody levels for a doubling of the individual phthalate exposure (ie, (2β – 1) × 100%, where β represents regression 
coefficients).
Fig. 3. Associations between the creatinine-adjusted phthalate mixture and antibody response levels to pertussis (A) and tetanus (B) toxoids in the overall popu­
lation, estimated using a quantile g-computation regression model. Models were adjusted for child age, sex, race/ethnicity, and family income-to-poverty ratio. Effect 
estimates represent the expected change in log-transformed antibody levels associated with a simultaneous one decile increase in all phthalate exposures.
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
5 


# Page 6

that, although no statistical significance was found, the point estimates 
and confidence intervals suggest slightly negative associations (Fig. S10, 
Table S5).
3.4. Bayesian Kernel Machine Regression
No statistically significant associations were observed in the BKMR 
analyses. Estimated exposure–response functions suggested some non- 
significant patterns across exposure quantiles; however, these should 
be interpreted cautiously. For pertussis antibody levels, the overall 
mixture trend indicated slightly lower antibody levels at lower exposure 
quantiles and a modest increase at higher quantiles relative to the me­
dian exposure level (Fig. 4). Among the metabolites, MCNP (PIP: 0.50) 
showed the highest relative contribution within the model, followed by 
MECPP (PIP: 0.30) and MEHHP (PIP: 0.23). For tetanus antibody levels, 
the overall mixture trend suggested a gradual decrease in antibody 
levels as exposure quantiles increased, with MEHP (PIP: 0.31) showing 
the highest contribution, followed by MINCH (PIP: 0.18) and MECPP 
(PIP: 0.17) (Table S6). However, given the absence of statistically sig­
nificant associations, these results should be considered descriptive 
rather than indicative of strong effects. Convergence diagnostics indi­
cated some evidence of suboptimal convergence for selected parameters, 
with Rhat values exceeding recommended thresholds. This may reflect 
the moderate-to-high correlation among exposures, which is known to 
affect mixing and stability in BKMR models. Therefore, BKMR findings 
should be considered exploratory (Table S7). Findings were similar and 
null across sexes and races/ethnicities (Fig. S11–S17).
4. Discussion
The aim of this study was to investigate how phthalate exposure 
influence antibody response to common childhood vaccines among 
children in the United States. In a nationally representative population 
of children, sourced from the National Health and Nutrition 
Examination Survey (NHANES), we examined a group of 16 urinary 
phthalate metabolites in children and observed inverse associations 
between MEHP, MEHHP, MEOHP and antibody response to tetanus and 
pertussis, with more pronounced effects in females and White children. 
Some associations remained after multiple testing correction, particu­
larly in stratified analyses.
To gain a more comprehensive perspective on the joint exposure to 
multiple phthalates, we applied two different statistical approaches to 
investigate phthalate mixtures. Considering phthalates as a mixture is 
important because these chemicals co-occur in real-world environments, 
may interact biologically, and their combined effects cannot be 
adequately captured using single-compound analyses (Phthalates and 
Cumulative Risk Assessment, 2008; Carlin et al., 2013). When 
applying both the quantile g-computation and BKMR approaches we 
observed a complex association between phthalates and antibody 
response.
The qgcomp analysis showed a negative association between 
phthalate mixture and pertussis antibody levels in females only. We did 
not identify statistically significant associations between the phthalate 
mixture and tetanus antibody levels.
To further explore potential interactions and nonlinear relationships 
between phthalate exposure and immune responses, we applied the 
BKMR model. This approach allowed us to examine synergistic or 
antagonistic effects. In the NHANES data, BKMR analysis revealed that 
some phthalates, particularly MCNP and for pertussis and MEHP for 
tetanus, had the highest posterior inclusion probabilities (PIP), indi­
cating a potential role in modulating antibody responses. However, 
overall results showed wide confidence intervals preventing definitive 
conclusions of an association between the mixture and antibody levels. 
Given the lack of statistical significance and evidence of no complete 
convergence, BKMR results should be considered exploratory and 
interpreted with caution.
Previous human studies of phthalates and vaccine-specific antibody 
response have generally modeled single metabolites, reporting lower 
Fig. 4. Overall association estimates between the creatinine-adjusted phthalate mixture and antibody response levels to pertussis (A) and tetanus (B) toxoids in the 
overall population. Estimates are shown across selected quantiles of the exposure distribution, with points representing risk estimates and vertical bars indicating 
95% confidence intervals. Models were adjusted for child age, race/ethnicity, and family income-to-poverty ratio.
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
6 


# Page 7

hepatitis B antibody concentrations among adolescents with higher 
prenatal and childhood phthalate exposure and altered IgM responses to 
vaccination in newborns with higher phthalate levels (Wen et al., 2020). 
To our knowledge, only one prior study has applied advanced mixture 
methods such as Bayesian Kernel Machine Regression (BKMR) or 
Quantile G-Computation Approach to evaluate phthalate mixtures in 
relation to vaccine antibody responses (Feiler et al., 2026), although 
similar approaches have been used for other environmental mixtures 
(PFAS and heavy metals), where higher mixture burdens have been 
associated with vaccine-specific antibody concentrations following 
childhood or adult vaccination (Sigvaldsen et al., 2024; Zhang et al., 
2024; Protano et al., 2024; Stein et al., 2016; Grandjean et al., 2017).
Overall, the results from the Quantile G-Computation Approach and 
the Bayesian Kernel Machine Regression analyses consistently showed 
limited statistical evidence of an association between the phthalate 
mixture and antibody responses. While the Quantile G-Computation 
models evaluated the overall mixture effect, the Bayesian Kernel Ma­
chine Regression analysis allowed exploration of the relative contribu­
tion of individual metabolites through posterior inclusion probabilities 
(PIP), suggesting that some metabolites may contribute more strongly to 
the modeled exposure-response patterns within the mixture. This 
finding underscores the complexity of phthalate immunotoxicity, high­
lighting how different metabolites may exert distinct biological effects 
depending on their chemical structure, metabolism, and bio­
accumulation patterns (Hoppin et al., 2013; Ferguson et al., 2014). 
While some metabolites showed stronger associations with immune 
response modulation, others appeared to have minimal or no impact, 
suggesting that the immune effects of phthalates are not simply additive 
but may involve intricate interactions between different compounds 
within the mixture (James-Todd et al., 2016; Meng et al., 2024).
Importantly, analyses based on grouped exposures provided addi­
tional insight into the role of correlated phthalates. In particular, the ∑
DEHP metabolites showed consistent inverse associations with pertussis 
antibody levels, especially in females and white children. These findings 
highlight the importance of accounting for correlation among exposures. 
When highly correlated metabolites are included simultaneously, as in 
mixture models such as BKMR, multicollinearity can lead to unstable 
estimates and poor chain mixing, as reflected by elevated Rhat values. 
Grouping metabolites by parent compound represents a biologically 
informed strategy that reduces dimensionality and may improve model 
stability. In our study, the grouped analyses revealed associations that 
were less evident in individual or mixture models, suggesting that 
collinearity may have attenuated or obscured some exposure-response 
relationships. Therefore, these results should be interpreted as comple­
mentary rather than contradictory to the primary analyses. Because 
these grouped analyses were conducted post hoc to address collinearity 
among correlated metabolites, they should be considered exploratory 
and hypothesis-generating.
Notably, the specific metabolites that demonstrated the most 
consistent associations across models, MEHP, MEHHP, and, in mixture 
analyses, oxidative DiNP/DiDP metabolites such as MCNP, are primarily 
high-molecular-weight phthalates commonly found in flexible PVC 
materials, food packaging, and children's products (Wormuth et al., 
2006; Fromme et al., 2004; Guo and Kannan, 2013). MEHP and 
MEHHP reflect exposure to DEHP, a traditional phthalate with 
well-documented endocrine-disrupting and immunomodulatory prop­
erties, while DiNP and DiDP are replacement phthalates increasingly 
used in place of DEHP but with similar biological activity (Wittassek 
et al., 2011; Phthalates and Cumulative Risk Assessment, 2008; 
Erythropel et al., 2014). Experimental and epidemiologic studies show 
these compounds can alter Th1/Th2 balance, cytokine production, and 
B-cell maturation, providing biological plausibility for effects on vaccine 
antibody responses (Hansen et al., 2015; Kimber and Dearman, 2010; 
Zhang et al., 2022). However, we did not observe consistent differences 
between traditional and replacement phthalates, and the possibility 
remains that these associations reflect correlated exposures or chance 
findings. Given not statistically significant findings in mixture models 
and attenuation after multiple-testing correction, these results should be 
interpreted cautiously and considered hypothesis-generating.
The analysis did not provide strong evidence of significant large- 
scale effects but identified potentially relevant associations that war­
rant further investigation. While statistical significance was not consis­
tently achieved across models, the observed trends indicate that certain 
phthalates may contribute to subtle immune alterations that, over time, 
could have meaningful public health implications, particularly in 
vulnerable populations such as children (Trasande et al., 2018). Given 
the widespread presence of phthalates in consumer products and their 
potential role in immune system modulation, future research should 
focus on elucidating the mechanistic pathways through which these 
chemicals influence immune function, considering both direct immu­
notoxic effects and indirect pathways such as endocrine disruption 
(Swan, 2008; Zota et al., 2014). Expanding study designs to incorporate 
longitudinal assessments, exposure biomonitoring, and functional im­
mune assays will be crucial in clarifying these associations and 
informing regulatory policies aimed at minimizing potential risks asso­
ciated with phthalate exposure (Woodruff et al., 2011; Hauser, 2008).
While overall associations between phthalate exposure and vaccine- 
induced antibody concentrations were modest, the stronger effects 
observed in females and White children suggest that certain subgroups 
may be more susceptible to immune modulation. Our finding of stronger 
associations among White children differs from prior studies, which 
have reported higher phthalate exposures or stronger health effects in 
Black and Hispanic children (Welch et al., 2023; Huang et al., 2014). 
This discrepancy may reflect differences in exposure sources, age dis­
tribution, behavioral patterns, or residual confounding. For example, 
NHANES includes a nationally representative sample with variable 
product use, diet, and housing characteristics which may not fully reflect 
the experiences of children in prior cohorts. Measurement timing, 
metabolite selection, and statistical power could also contribute to dif­
ferences in observed associations. These observed associations in the 
present study are biologically plausible as phthalates are endocrine 
disruptors and can interfere with sex hormones such as estrogen and 
testosterone, which regulate immune processes including B-cell matu­
ration and antibody production (Klein et al., 2015; Meeker and 
Ferguson, 2011; Fischinger et al., 2019). Understanding which groups 
are most effected is important as even small reductions in 
vaccine-induced antibody concentrations could influence both individ­
ual protection and population-level immunity (Poland et al., 2018; 
Haralambieva et al., 2014; Feiler et al., 2026). This highlights the need 
to consider demographic variability when assessing immunotoxic effects 
of environmental chemicals. Additionally, identifying vulnerable sub­
groups can inform targeted public health interventions, exposure miti­
gation strategies, and future research to reduce disparities in 
immune-health related health outcomes.
This study has several strengths that enhance its robustness and 
reliability. First, we applied multiple statistical approaches to assess the 
association between phthalate exposure and immune response. The 
combined use of linear regression, Quantile G-Computation Approach 
(qgcomp), and Bayesian Kernel Machine Regression (BKMR) enabled us 
to analyze both individual phthalate effects and their interactions within 
complex mixtures. The consistency of trends observed across different 
models reinforces the reliability of our findings and reduces the likeli­
hood that associations are driven by methodological artifacts. Another 
strength is the use of biomonitoring data to assess phthalate exposure. 
Measuring urinary phthalate metabolites provides an objective 
approach that minimizes recall bias, which is common in self-reported 
environmental exposure data. Furthermore, adjusting for multiple con­
founders, including age, sex, and ratio of family income to poverty, 
enhances the validity of our statistical models and helps isolate the 
potential effects of phthalates on immune response. Finally, our study 
highlights sex-specific differences in the immunological effects of 
phthalates, suggesting that susceptibility to these chemicals may differ 
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
7 


# Page 8

between boys and girls. This finding contributes to a growing body of 
evidence on sex-related differences in immune response to endocrine 
disruptors, which should be further explored in future pediatric studies.
Despite these strengths, our study has several limitations. One of the 
main concerns is the transient nature of phthalates in the body. Phtha­
lates are rapidly metabolized and excreted in urine within hours or days, 
meaning that a single urinary measurement may not accurately reflect 
chronic exposure (Koch et al., 2013). This limitation is particularly 
relevant for NHANES data, where exposure was assessed at a single time 
point, increasing the risk of exposure misclassification. However, given 
phthalate exposure sources should remain relatively consistent in 
childhood, we expect a single measurement to be a reliable indicator of 
previous exposure. Another limitation involves unmeasured confound­
ing variables. While we adjusted for key demographic and socioeco­
nomic factors, certain variables that could influence immune function 
and vaccine response were not included in our models. Notably, 
maternal age was not included in the NHANES dataset, despite evidence 
suggesting that maternal age at birth may impact the child's immune 
system development (Levenson et al., 2020). Given, higher maternal age 
might lead to reduced vaccine response through immune dysfunction 
and increased phthalate exposure, maternal age might be a negative 
confounder for this association. This would lead to an attenuation of our 
results towards the null. Additionally, adult women should have rela­
tively consistent phthalate exposure over time, it is unlikely maternal 
age is strongly associated with phthalate exposure, making maternal age 
a potential risk factor and producing imprecision in our findings. Other 
residual confounding is possible from unmeasured variables including 
maternal diet, household pollution, or exposure to additional endocrine 
disruptors (e.g., bisphenols, parabens). Maternal diet is likely a negative 
confounder, causing an underestimation of our main findings. A further 
limitation is the potential for selection bias in the dataset. In NHANES, 
participants are selected through a complex multi-stage sampling 
design, and although survey weights were applied, there may still be 
biases due to differential participation rates among subpopulations. 
Finally, although we applied multiple statistical models, the results 
obtained from BKMR, qgcomp, and linear regression varied in signifi­
cance and effect sizes. In particular, the BKMR analysis revealed wide 
confidence 
intervals 
suggesting 
potential 
variability 
in 
exposure-response associations. This variability highlights the need for 
future studies with larger sample sizes and repeated exposure assess­
ments to better understand the immunotoxic effects of phthalates.
Future research should focus on longitudinal studies with repeated 
exposure assessments, mechanistic investigations of phthalate-immune 
interactions, and evaluations of co-exposures to other environmental 
agents that may have synergistic effects with phthalates.
5. Conclusion
In this nationally representative study of U.S. children, higher uri­
nary phthalate exposures, particularly MEHP and MEHHP, were asso­
ciated with lower antibody responses to tetanus and pertussis 
vaccination. These associations appeared stronger among females and 
White children. While many findings attenuated after correction for 
multiple comparisons, the observed trends may indicate potential 
immunomodulatory associations that warrant confirmation in longitu­
dinal studies. Future research should use longitudinal designs with 
repeated exposure measures and mechanistic endpoints to confirm these 
findings and to inform strategies aimed at reducing environmental 
contributors to disparities in vaccine responsiveness.
Source of funding
None declared.
CRediT authorship contribution statement
Marina Oktapodas Feiler: Conceptualization, Investigation, Meth­
odology, Supervision, Writing – review & editing, Writing – original 
draft. Michele Salerno: Data curation, Formal analysis, Software, 
Visualization, Writing – original draft, Writing – review & editing. 
Xuewen Pei: Visualization, Writing – original draft, Writing – review & 
editing. Elena Colicino: Formal analysis, Investigation, Methodology, 
Software, Supervision, Writing – review & editing.
Declaration of competing interest
The authors declare that they have no known competing financial 
interests or personal relationships that could have appeared to influence 
the work reported in this paper.
Appendix A. Supplementary data
Supplementary data to this article can be found online at https://doi. 
org/10.1016/j.envres.2026.124973.
Data availability
NHANES data are publicly available at https://www.cdc. 
gov/nchs/nhanes/index.html.
References
Braun, J.M., Sathyanarayana, S., Hauser, R., 2013. Phthalate exposure and children's 
health. Curr. Opin. Pediatr. 25 (2), 247–254. https://doi.org/10.1097/ 
MOP.0b013e32835e1eb6.
Carlin, D.J., Rider, C.V., Woychik, R., Birnbaum, L.S., 2013. Unraveling the health effects 
of environmental mixtures: an NIEHS priority. Environ. Health Perspect. 121 (1), 
A6–A8. https://doi.org/10.1289/ehp.1206182.
Casale, J., Rice, A.S., 2025. Phthalates toxicity. StatPearls.
(CDC) CfDCaP, 2025. Child and Adolescent Immunization Schedule by Age (Addendum 
Updated August 7, 2025):Recommendations for Ages 18 Years or Younger. U.S. 
Department of Health and Human Services, Centers for Disease Control and 
Prevention, United States. https://www.cdc.gov/vaccines/hcp/imz-schedules/child- 
adolescent-age.html?CDC_AAref_Val=https://www.cdc.gov/vaccines/schedules/hc 
p/imz/child-adolescent.html. 
Erythropel, H.C., Maric, M., Nicell, J.A., Leask, R.L., Yargeau, V., 2014. Leaching of the 
plasticizer di(2-ethylhexyl)phthalate (DEHP) from plastic containers and the 
question of human exposure. Appl. Microbiol. Biotechnol. 98 (24), 9967–9981. 
https://doi.org/10.1007/s00253-014-6183-8.
Feiler, M.O., Odiko, E., Nie, J., et al., 2025. Pediatric lead exposure and risk of influenza 
and pneumonia in an underrepresented, urban sample. Sci. Total Environ. 969, 
178963. https://doi.org/10.1016/j.scitotenv.2025.178963.
Feiler, M.O., Salerno, M., Quataert, S.A., et al., 2026. Pregnancy exposure to individual 
phthalate concentrations and their mixtures in relation to pediatric serum antibody 
response. Eur. J. Epidemiol. 1–15.
Ferguson, K.K., McElrath, T.F., Meeker, J.D., 2014. Environmental phthalate exposure 
and preterm birth. JAMA Pediatr. 168 (1), 61–67. https://doi.org/10.1001/ 
jamapediatrics.2013.3699.
Ferguson, K.K., Rosen, E.M., Rosario, Z., et al., 2019. Environmental phthalate exposure 
and preterm birth in the PROTECT birth cohort. Environ. Int. 132, 105099. https:// 
doi.org/10.1016/j.envint.2019.105099.
Fischinger, S., Boudreau, C.M., Butler, A.L., Streeck, H., Alter, G., 2019. Sex differences 
in vaccine-induced humoral immunity. Semin. Immunopathol. 41 (2), 239–249. 
https://doi.org/10.1007/s00281-018-0726-5.
Fromme, H., Lahrz, T., Piloty, M., Gebhart, H., Oddoy, A., Ruden, H., 2004. Occurrence 
of phthalates and musk fragrances in indoor air and dust from apartments and 
kindergartens in Berlin (Germany). Indoor Air 14 (3), 188–195. https://doi.org/ 
10.1111/j.1600-0668.2004.00223.x.
Giovanoulis, G., Bui, T., Xu, F., et al., 2018. Multi-pathway human exposure assessment 
of phthalate esters and DINCH. Environ. Int. 112, 115–126. https://doi.org/ 
10.1016/j.envint.2017.12.016.
Grandjean, P., Heilmann, C., Weihe, P., et al., 2017. Estimated exposures to 
perfluorinated compounds in infancy predict attenuated vaccine antibody 
concentrations at age 5-years. J. Immunot. 14 (1), 188–195. https://doi.org/ 
10.1080/1547691X.2017.1360968.
Guo, Y., Kannan, K., 2013. A survey of phthalates and parabens in personal care products 
from the United States and its implications for human exposure. Environ. Sci. 
Technol. 47 (24), 14442–14449. https://doi.org/10.1021/es4042034.
Hansen, J.F., Nielsen, C.H., Brorson, M.M., et al., 2015. Influence of phthalates on in 
vitro innate and adaptive immune responses. PLoS One 10 (6), e0131168. https:// 
doi.org/10.1371/journal.pone.0131168.
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
8 


# Page 9

Haralambieva, I.H., Salk, H.M., Lambert, N.D., et al., 2014. Associations between race, 
sex and immune response variations to rubella vaccination in two independent 
cohorts. Vaccine 32 (17), 1946–1953. https://doi.org/10.1016/j. 
vaccine.2014.01.090.
Hauser, R., 2008. Urinary phthalate metabolites and semen quality: a review of a 
potential biomarker of susceptibility. Int. J. Androl. 31 (2), 112–117. https://doi. 
org/10.1111/j.1365-2605.2007.00844.x.
Hauser, R., Calafat, A.M., 2005. Phthalates and human health. Occup. Environ. Med. 62 
(11), 806–818. https://doi.org/10.1136/oem.2004.017590.
Hoppin, J.A., Jaramillo, R., London, S.J., et al., 2013. Phthalate exposure and allergy in 
the U.S. population: results from NHANES 2005-2006. Environ. Health Perspect. 121 
(10), 1129–1134. https://doi.org/10.1289/ehp.1206211.
Huang, T., Saxena, A.R., Isganaitis, E., James-Todd, T., 2014. Gender and racial/ethnic 
differences in the associations of urinary phthalate metabolites with markers of 
diabetes risk: National health and nutrition examination survey 2001-2008. Environ. 
Health 13 (1), 6. https://doi.org/10.1186/1476-069X-13-6.
James-Todd, T.M., Chiu, Y.H., Zota, A.R., 2016. Racial/Ethnic disparities in 
environmental endocrine disrupting chemicals and women's reproductive health 
outcomes: epidemiological examples across the life course. Curr. Epidemiol. Rep. 3 
(2), 161–180. https://doi.org/10.1007/s40471-016-0073-9.
Kimber, I., Dearman, R.J., 2010. An assessment of the ability of phthalates to influence 
immune and allergic responses. Toxicology 271 (3), 73–82. https://doi.org/ 
10.1016/j.tox.2010.03.020.
Klein, S.L., Marriott, I., Fish, E.N., 2015. Sex-based differences in immune function and 
responses to vaccination. Trans. R. Soc. Trop. Med. Hyg. 109 (1), 9–15. https://doi. 
org/10.1093/trstmh/tru167.
Koch, H.M., Lorber, M., Christensen, K.L., Palmke, C., Koslitz, S., Bruning, T., 2013. 
Identifying sources of phthalate exposure with human biomonitoring: results of a 
48h fasting study with urine collection and personal activity patterns. Int. J. Hyg 
Environ. Health 216 (6), 672–681. https://doi.org/10.1016/j.ijheh.2012.12.002.
Levenson, D., Romero, R., Garcia-Flores, V., et al., 2020. The effects of advanced 
maternal age on T-cell subsets at the maternal-fetal interface prior to term labor and 
in the offspring: a mouse study. Clin. Exp. Immunol. 201 (1), 58–75. https://doi.org/ 
10.1111/cei.13437.
Mattoo, S., Cherry, J.D., 2005. Molecular pathogenesis, epidemiology, and clinical 
manifestations of respiratory infections due to Bordetella pertussis and other 
bordetella subspecies. Clin. Microbiol. Rev. 18 (2), 326–382. https://doi.org/ 
10.1128/CMR.18.2.326-382.2005.
Meeker, J.D., Ferguson, K.K., 2011. Relationship between urinary phthalate and 
bisphenol A concentrations and serum thyroid measures in U.S. adults and 
adolescents from the national health and nutrition examination survey (NHANES) 
2007-2008. Environ. Health Perspect. 119 (10), 1396–1402. https://doi.org/ 
10.1289/ehp.1103582.
Meng, M., Yang, Y., Song, L., et al., 2024. Association between urinary phthalates and 
phthalate metabolites and cancer risk: a systematic review and meta-analysis. 
Heliyon 10 (8), e29684. https://doi.org/10.1016/j.heliyon.2024.e29684.
(NCHS) CfDCaPCNCfHS. National Health and Nutrition Examination Survey (NHANES), 
2015–2016: Pertussis and Tetanus—Serum (Surplus) (SSPT_I) Data Documentation, 
Codebook, and Frequencies. U.S. Department of Health and Human Services, Centers 
for Disease Control and Prevention https://wwwn.cdc.gov/Nchs/Data/Nhanes/Pub 
lic/2015/DataFiles/SSPT_I.htm.
Nguyen, V.K., Kahana, A., Heidt, J., et al., 2020. A comprehensive analysis of racial 
disparities in chemical biomarker concentrations in United States women, 1999- 
2014. Environ. Int. 137, 105496. https://doi.org/10.1016/j.envint.2020.105496.
O'Brien, K.M., Upson, K., Cook, N.R., Weinberg, C.R., 2016. Environmental chemicals in 
urine and blood: improving methods for creatinine and lipid adjustment. Environ. 
Health Perspect. 124 (2), 220–227. https://doi.org/10.1289/ehp.1509693.
Organization, W.H., 2018. The immunological basis for immunization series: module 3: 
tetanus, update 2018. Immunological Basis for Immunization Series; Module 3. 
https://iris.who.int/handle/10665/275340.
Phthalates and Cumulative Risk Assessment: the Tasks Ahead, 2008.
Poland, G.A., Ovsyannikova, I.G., Kennedy, R.B., 2018. Personalized vaccinology: a 
review. Vaccine 36 (36), 5350–5357. https://doi.org/10.1016/j. 
vaccine.2017.07.062.
Protano, C., Valeriani, F., Vitale, K., et al., 2024. Exposure to pollutants and vaccines' 
effectiveness: a systematic review. Vaccines (Basel) 12 (11). https://doi.org/ 
10.3390/vaccines12111252.
Sharma, A., Mollier, J., Brocklesby, R.W.K., Caves, C., Jayasena, C.N., Minhas, S., 2020. 
Endocrine-disrupting chemicals and male reproductive health. Reprod. Med. Biol. 19 
(3), 243–253. https://doi.org/10.1002/rmb2.12326.
Sigvaldsen, A., Hojsager, F.D., Paarup, H.M., et al., 2024. Early-life exposure to 
perfluoroalkyl substances and serum antibody concentrations towards common 
childhood vaccines in 18-month-old children in the odense child cohort. Environ. 
Res. 242, 117814. https://doi.org/10.1016/j.envres.2023.117814.
Silva, M.J., Barr, D.B., Reidy, J.A., et al., 2004. Urinary levels of seven phthalate 
metabolites in the U.S. population from the National health and nutrition 
examination survey (NHANES) 1999-2000. Environmental health perspectives 112 
(3), 331–338. https://doi.org/10.1289/ehp.6723.
Stein, C.R., McGovern, K.J., Pajak, A.M., Maglione, P.J., Wolff, M.S., 2016. 
Perfluoroalkyl and polyfluoroalkyl substances and indicators of immune function in 
children aged 12-19 Y: National health and nutrition examination survey. Pediatr. 
Res. 79 (2), 348–357. https://doi.org/10.1038/pr.2015.213.
Swan, S.H., 2008. Environmental phthalate exposure in relation to reproductive 
outcomes and other health endpoints in humans. Environ. Res. 108 (2), 177–184. 
https://doi.org/10.1016/j.envres.2008.08.007.
Textor, J., van der Zander, B., Gilthorpe, M.S., Li´skiewicz, M., Ellison, G.T.H., 2016. 
Robust causal inference using directed acyclic graphs: the R package ‘dagitty’. Int. J. 
Epidemiol. 45 (6), 1887–1894. https://doi.org/10.1093/ije/dyw341.
Trasande, L., Attina, T.M., Sathyanarayana, S., Spanier, A.J., Blustein, J., 2013. Race/ 
Ethnicity-Specific associations of urinary phthalates with childhood body mass in a 
nationally representative sample. Environ. Health Perspect. 121 (4), 501–506. 
https://doi.org/10.1289/ehp.1205526.
Trasande, L., Shaffer, R.M., Sathyanarayana, S., Council On Environmental, H., 2018. 
Food additives and child health. Pediatrics 142 (2). https://doi.org/10.1542/ 
peds.2018-1408.
Wang, Y., Zhu, H., Kannan, K., 2019. A review of biomonitoring of phthalate exposures. 
Toxics 7 (2). https://doi.org/10.3390/toxics7020021.
Wang, Y., Qian, H., 2021. Phthalates and their impacts on human health. Healthcare 
(Basel) 9 (5). https://doi.org/10.3390/healthcare9050603.
Welch, B.M., Keil, A.P., Buckley, J.P., et al., 2023. Racial and ethnic disparities in 
phthalate exposure and preterm birth: a pooled study of sixteen U.S. cohorts. 
Environ. Health Perspect. 131 (12), 127015. https://doi.org/10.1289/EHP12831.
Wen, H.J., Guo, Y.L., Su, P.H., Sun, C.W., Wang, S.J., 2020. Prenatal and childhood 
exposure to phthalic acid esters and vaccination antibodies in children: a 15-year 
follow-up birth cohort study. Environ. Int. 145, 106134. https://doi.org/10.1016/j. 
envint.2020.106134.
Wittassek, M., Koch, H.M., Angerer, J., Bruning, T., 2011. Assessing exposure to 
phthalates - the human biomonitoring approach. Mol. Nutr. Food Res. 55 (1), 7–31. 
https://doi.org/10.1002/mnfr.201000121.
Woodruff, T.J., Zota, A.R., Schwartz, J.M., 2011. Environmental chemicals in pregnant 
women in the United States: NHANES 2003-2004. Environ. Health Perspect. 119 (6), 
878–885. https://doi.org/10.1289/ehp.1002727.
Wormuth, M., Scheringer, M., Vollenweider, M., Hungerbuhler, K., 2006. What are the 
sources of exposure to eight frequently used phthalic acid esters in Europeans? Risk 
Anal. 26 (3), 803–824. https://doi.org/10.1111/j.1539-6924.2006.00770.x.
Xiang, Y., Lv, Y., Fu, W., Wen, J., Li, B., Li, X., 2025. Maternal phthalate exposure and 
allergic diseases in children: a meta-analysis and network toxicology. Int. J. Mol. Sci. 
26 (13). https://doi.org/10.3390/ijms26136103.
Yavropoulou, M.P., Sfikakis, P.P., Chrousos, G.P., 2000. In: Feingold, K.R., Ahmed, S.F., 
Anawalt, B., et al. (Eds.), Immune System Effects on the Endocrine System. Endotext.
Zhang, H., Wang, J., Zhang, K., et al., 2024. Association between heavy metals exposure 
and persistent infections: the mediating role of immune function. Front. Public 
Health 12, 1367644. https://doi.org/10.3389/fpubh.2024.1367644.
Zhang, Y., Lyu, L., Tao, Y., Ju, H., Chen, J., 2022. Health risks of phthalates: a review of 
immunotoxicity. Environ Pollut 313, 120173. https://doi.org/10.1016/j. 
envpol.2022.120173.
Zimmermann, P., Curtis, N., 2019. Factors that influence the immune response to 
vaccination. Clin. Microbiol. Rev. 32 (2). https://doi.org/10.1128/CMR.00084-18.
Zota, A.R., Calafat, A.M., Woodruff, T.J., 2014. Temporal trends in phthalate exposures: 
findings from the national health and nutrition examination survey, 2001-2010. 
Environ. Health Perspect. 122 (3), 235–241. https://doi.org/10.1289/ehp.1306681.
M.O. Feiler et al.                                                                                                                                                                                                                                
Environmental Research 305 (2026) 124973 
9 
