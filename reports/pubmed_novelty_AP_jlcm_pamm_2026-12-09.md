# PubMed / 文献查重：急性胰腺炎 × JLCM+PAMM 轨迹 × 28 天死亡

日期：2026-12-09  
课题：`41_AP/Prognosis_Trajectory_v2_38882552`  
方法口径：ICU 复合指标纵向轨迹 + Joint latent class mixed model（JLCM）+ PAMM；MIMIC 单库；结局 = admission-anchored 28-day mortality  
检索指标：本批 **成功** 指标 28 个（已排除失败 SII/BMI/AFR/MCH/MCV/MCHC）  

## 判定规则（指标 × 结局 × 方法）

须**三者同时命中**才算「已发表、勿再交/应剔除」：

1. **方法**：JLCM / joint latent class / PAMM / latent-class+trajectory 对该复合指标的日级/ICU 内轨迹（非单点 Cox/logistic）  
2. **指标**：本批成功名单中的具体复合指标  
3. **结局**：急性胰腺炎人群的死亡 / 28 天 / 院内预后  

仅静态基线指标与 AP 死亡关联、或 JLCM 用在体温/血红蛋白等非本指标上 → **不算同构**，可保留。

检索层：
- **strict**：疾病 ∩ 指标 ∩ 结局 ∩（JLCM/PAMM/latent-class trajectory）
- **soft**：疾病 ∩ 指标 ∩ 结局 ∩（trajectory / latent class / GBTM 宽松）
- **assoc**：疾病 ∩ 指标 ∩ 结局（任意方法，供对照）

## 总览

| 口径 | 数量 |
|---|---|
| strict 无命中（方法×指标×结局新颖） | **28** / 28 |
| strict 命中（同构已发表） | **0** / 28 |
| soft 轨迹类有命中（需人工看是否同构） | 3 |
| AP×指标×死亡 任意方法文献（对照） | 见下表 |

## 逐指标结果

| 指标 | strict | soft | assoc | 新颖？ | 代表 PMID/题名 |
|---|---:|---:|---:|---|---|
| NLR | 0 | 2 | 113 | YES | 27885969;40429414 36th International Symposium on Intensive Care and Emergency Medicine : Brussels, Belgium. 15-18 March 2016. // Evaluati |
| PLR | 0 | 1 | 39 | YES | 40429414 Evaluation of Acute Pancreatitis Severity and Prognosis Using the Aggregate Systemic Inflammation Index (AISI) as a New  |
| NLPR | 0 | 0 | 0 | YES |   |
| ANLR | 0 | 0 | 0 | YES |   |
| HALP | 0 | 0 | 3 | YES | 37791438;42881954;41104362 Predictive power of HALP score in estimating short-term mortality in patients with acute pancreatitis. // Comparative Pr |
| GLR | 0 | 0 | 2 | YES | 34526812;41968991 Prognostic Value of Glucose-to-Lymphocyte Ratio in Critically Ill Patients with Acute Pancreatitis. // Comparative progn |
| TyG | 0 | 0 | 22 | YES | 41356831;39849025;40131923;40486349;40926228 Triglyceride-glucose index as a key predictor of ARDS in acute pancreatitis: SHAP analysis reveals its critical role in  |
| GPR | 0 | 0 | 0 | YES |   |
| De_Ritis | 0 | 0 | 15 | YES | 41163933;41268356;15555619;37899813;24650960 COVID-19-Induced Acute Pancreatitis: Clinical Profiles, Outcomes, and Prognostic Indicators From a Global Review-Based S |
| FIB4 | 0 | 0 | 2 | YES | 42180695;37724408 Association between the Fibrosis-4 index and mortality risk in acute pancreatitis. // Changes in coagulation indices and |
| APRI | 0 | 0 | 1 | YES | 24650960 Liver stiffness measured by transient elastography in patients with acute pancreatitis. |
| BAR | 0 | 0 | 14 | YES | 41171733;40403080;37855819;40247063;40373080 Blood urea nitrogen to serum albumin ratio predicts 28-day and 90-day mortality in patients with acute pancreatitis: A r |
| LAR | 0 | 0 | 14 | YES | 36591285;40538408;41461844;42158114;42164159 Association between lactate-to-albumin ratio and 28-days all-cause mortality in patients with acute pancreatitis: A retr |
| log2LAR | 0 | 0 | 14 | YES | 36591285;41461844;41056810;40521831;42164159 Association between lactate-to-albumin ratio and 28-days all-cause mortality in patients with acute pancreatitis: A retr |
| CAR | 0 | 0 | 24 | YES | 37811202;38686375;41170250;39061613;38096527 Prognostic value of C-reactive protein-to-albumin ratio in acute pancreatitis: a systematic review and meta-analysis. // |
| BUN_Cr | 0 | 0 | 3 | YES | 32670639;40108699;29749327 Continuous Hemofiltration Reduces Mortality in Severe Acute Pancreatitis: A Meta-Analysis. // J-shaped association betwe |
| RAR | 0 | 0 | 10 | YES | 38184456;39919086;43026632;42259120;41752648 The red cell distribution width-to-albumin ratio: A simple index has high predictive accuracy for clinical outcomes in p |
| HRR | 0 | 0 | 2 | YES | 39155558;42840433 Association Between Hemoglobin-to-Red Blood Cell Distribution Width Ratio and 30-Day Mortality in Patients with Acute Pa |
| PNI | 0 | 0 | 13 | YES | 40989798;36676694;37378221;39407962;34712906 Association of nutritional status indices with clinical outcomes in acute pancreatitis. // Controlling Nutritional Statu |
| EASIX | 0 | 0 | 3 | YES | 41901648;42482914;39722816 Dynamic Assessment of Modified EASIX (m-EASIX) at 48 Hours Predicts Adverse Outcomes in Acute Pancreatitis: A Propensity |
| SOSM | 0 | 0 | 2 | YES | 24102960;41690517 Retrospective evaluation of hyperosmolar hyperglycemia in 66 dogs (1993-2008). // Association between serum osmolality a |
| TyG_BMI | 0 | 0 | 3 | YES | 39285256;41575163;42464089 Association between triglyceride glucose-body mass index and all-cause mortality in critically ill patients with acute p |
| GNRI | 0 | 0 | 1 | YES | 41775765 Association between the geriatric nutritional risk index and all-cause mortality in patients with acute pancreatitis in  |
| ZJU | 0 | 0 | 0 | YES |   |
| RDW_CV | 0 | 0 | 57 | YES | 39233941;25339831;23602743;41835252;37378221 The Role of Red Cell Distribution Width (RDW), RDW/Platelet Ratio, and Mean Platelet Volume as Prognostic Markers in Acu |
| HHR | 0 | 0 | 0 | YES |   |
| ACAG | 0 | 0 | 7 | YES | 40844993;40764528;39779808;37313307;39100030 The association between Albumin-Corrected Anion Gap (ACAG) and the risk of acute kidney injury in patients with acute pa |
| ALI | 0 | 1 | 76 | YES | 27885969 36th International Symposium on Intensive Care and Emergency Medicine : Brussels, Belgium. 15-18 March 2016. |

## 方法模板文献（非本指标撞车）

AP ∩ 死亡 ∩ JLCM/PAMM/latent-class trajectory：count=10
- PMID 41126272 (2025 Oct 22) Decoding dynamic lipase trajectory patterns and in-hospital mortality in acute pancreatitis: insights from machine learning in intensive care units. — Eur J Med Res
- PMID 40968736 (2026 Jan 1) Association of albumin trajectories and cumulative exposure with in-hospital mortality in acute pancreatitis: a retrospective cohort study. — Int J Surg
- PMID 38828047 (2024) Blood Urine Nitrogen Trajectories of Acute Pancreatitis Patients in Intensive Care Units. — J Inflamm Res
- PMID 41024056 (2025 Sep 29) Cumulative intra-abdominal pressure exposure and dynamic trajectories in ICU-admitted patients reveal prognostic determinants of severe acute pancreatitis. — World J Emerg Surg
- PMID 42591209 (2026) Association of fluid balance trajectories and cumulative fluid balance with in-hospital mortality in patients with acute pancreatitis. — Front Med (Lausanne)
- PMID 41345687 (2025 Dec 5) Early fluid therapy trajectories in acute pancreatitis: a retrospective cohort study. — World J Emerg Surg
- PMID 42780899 (2026) Early in-hospital triglyceride clearance trajectories and time-weighted mean exposure in hypertriglyceridemia-associated acute pancreatitis: associations with disease severity and pancreatic necrosis. — Front Med (Lausanne)
- PMID 40990508 (2026 Jan 1) Cumulative burden and dynamic trajectories of heart rate as predictors of prognosis in acute pancreatitis: an 18-year cohort study. — Int J Surg

ICU/MIMIC ∩ JLCM ∩ mortality（病种不限）：count=6
- PMID 38882552 (2024) Serial platelet count as a dynamic prediction marker of hospital mortality among septic patients. — Burns Trauma
- PMID 40890615 (2025 Sep 1) Time series analysis between platelet counts and 60-day mortality in sepsis patients with thrombocytopenia: a retrospective cohort study. — BMC Infect Dis
- PMID 42081495 (2026) Association between hemoglobin dynamic trajectories and 28-day mortality in elderly patients with sepsis: A retrospective cohort study using the MIMIC-IV database. — PLoS One
- PMID 42558177 (2026) Body temperature as a dynamic host-response biomarker in sepsis: trajectories and time-varying mortality risk. — Front Cell Infect Microbiol
- PMID 42106598 (2026 May 9) Impact of heart rate trajectories on mortality in critically Ill patients with atrial fibrillation and heart failure: a longitudinal cohort study. — BMC Cardiovasc Disord
- PMID 42059137 (2026 Jan-Dec) Trajectory-Defined Thrombo-Inflammatory Phenotypes Predict 30-Day ICU Mortality in Post-cardiac Arrest Syndrome: A Multicenter Retrospective Longitudinal Cohort Study. — Inquiry

## 结论

**28 个成功指标在 strict「指标×急性胰腺炎死亡×JLCM/PAMM 轨迹」口径下均无同构命中，全部可视为未发表过的方法组合。**

`exclude_published` 建议：`character(0)`（本批无需因查重剔除）。

注：assoc 列偏高（如 NLR/PLR）多来自**静态基线**炎症指标与 AP 预后文献，不构成轨迹 JLCM 同构。

机器可读表：`/mnt/g/02block_result/41_AP/Prognosis_Trajectory_v2_38882552/reports/pubmed_novelty_AP_jlcm_pamm_2026-12-09.csv`
