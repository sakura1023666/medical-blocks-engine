# @adversarial_lit_readingpapers两阶段transfomer.pdf 这篇文献的使用的变量都是

- composer_id: `06b990e5-0561-4970-bb13-a7629ef95ba9`
- time: 2026-09-24 15:10
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/06b990e5-0561-4970-bb13-a7629ef95ba9/06b990e5-0561-4970-bb13-a7629ef95ba9.jsonl`

---

## 用户

@adversarial_lit_reading/papers/两阶段transfomer.pdf 这篇文献的使用的变量都是哪些，哪些是静态的哪些是动态的

## 助手

先按对抗式文献阅读流程读技能说明和这篇 PDF，再从原文把静态/动态变量名单拆出来。
[tool_call: Read]
[tool_call: Read]
[tool_call: Glob]
[tool_call: GetDynamicTools]

## 助手

这是文献变量清单问题，不是完整对抗阅读。接下来从 PDF 和项目里已有的特征名单摘静态/动态变量。
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Read]
[tool_call: Grep]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Glob]
[tool_call: Glob]

## 助手

PDF 可能被忽略或在补充材料里。我直接读原文和 Supp Table 1，核对静态/动态变量。
[tool_call: Read]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: GetDynamicTools]

## 助手

正文只写了 226 维并指向 Supp Table 1。正在找补充材料，把完整名单和静态/动态划分对上。
[tool_call: CallDynamicTool]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Grep]

## 助手

[tool_call: Grep]
[tool_call: GetDynamicTools]

## 助手

[tool_call: Read]
[tool_call: CallDynamicTool]
[tool_call: Shell]

## 助手

补充材料已找到。正在从 Supp Table 1 抽出完整变量名单。
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

依据是 Yang 等 2025 *Precision Clinical Medicine*（pbaf003，`两阶段transfomer.pdf`）**Methods · Data collection** 和 **Supplementary Table 1**。正文没有给「静态/动态」对照表；226 维完整名单只在补充表。下面按原文写法，再按变量语义拆开。

## 原文怎么说

正文只写了三类，合计 **226 维**，全部送进 **每天 24 小时 × 226** 的时序矩阵（Methods；Supp Table 1）：

1. **人口学**：gender、age、ethnicity  
2. **入 ICU 后生命体征**：heart rate、mean arterial pressure、respiratory rate、oxygen saturation  
3. **入 ICU 后实验室**：creatinine、hemoglobin 等  

插补上原文明确分了两种（Missing data）：

- **时序变量**：前向填充（forward fill）  
- **非时间依赖的基础变量**：随机森林插补  

架构上，这 226 列都进小时级 Transformer，所以人口学/病区这类静态量是**按小时广播**进去的，不是另开一条静态支路。  
**院内死亡**是结局，不是特征。**APACHE II** 只在 Table 1/2 做对照，不在 226 维里。

---

## 静态（入院即定，不随时钟跳）

对应原文「not time-dependent」+ Supp Table 1 中的人口学/入院情境（约 **73** 维）。

| 组 | 维数 | 变量 |
|---|---|---|
| 人口学 | 5 | `gender`，`age`，`admissionheight`，`admissionweight`，`> 89`（eICU 年龄封顶哑变量） |
| 种族 one-hot | 6 | African American / Asian / Caucasian / Hispanic / Native American / Other/Unknown |
| ICU 类型 | 8 | CCU-CTICU、CSICU、CTICU、Cardiac ICU、MICU、Med-Surg ICU、Neuro ICU、SICU |
| 入室来源 | 12 | Acute Care/Floor、Chest Pain Center、Direct Admit、ED、Floor、ICU、OR、Other Hospital、Other ICU、PACU、Recovery Room、SDU |
| 住 ICU 类型 | 3 | admit / readmit / transfer |
| 医师专科 one-hot | 39 | CCM、hospitalist、pulmonary/CCM、各外科专科等（No.186–224） |

Table 1 还展示了 ICU stay、APACHE II，那是基线描述/对照分，**不是**这 226 维输入。

---

## 动态（随时钟变化）

对应原文 vital signs + labs，以及它们的缺失指示和小时编码（约 **146** 维）。

### 1. 生命体征 / 血流动力学（约 16）

`heartrate`，`temperature`，`respiration`，`RR (patient)`，`noninvasivesystolic/mean/diastolic`（无创血压），`systemicsystolic/mean/diastolic`（有创动脉压），`cvp`，`sao2` / `SaO2` / `O2 Sat (%)`，`st1`/`st2`/`st3`

### 2. 通气 / 呼吸机（约 11）

`FiO2`，`PEEP`，`LPM O2`，`Exhaled MV`，`Mean Airway Pressure`，`Peak Insp. Pressure`，`Plateau Pressure`，`Tidal Volume (set)`，`TV/kg IBW`，`Total RR`，`Vent Rate`

### 3. 实验室 / 血气 / 凝血 / 血常规（约 45）

血常规与分类：`-basos`、`-eos`、`-lymphs`、`-monos`、`-polys`，`WBC x 1000`，`RBC`，`Hgb`，`Hct`，`MCV`，`MCH`，`MCHC`，`RDW`，`MPV`，`platelets x 1000`  

生化：`glucose`，`bedside glucose`，`BUN`，`creatinine`，`sodium`，`potassium`，`chloride`，`calcium`，`magnesium`，`phosphate`，`albumin`，`total protein`，`total bilirubin`，`ALT (SGPT)`，`AST (SGOT)`，`alkaline phos.`，`lactate`，`troponin - I`，`urinary specific gravity`  

血气/酸碱：`pH`，`paO2`，`paCO2`，`HCO3`，`bicarbonate`，`Base Excess`，`anion gap`  

凝血：`PT`，`PT - INR`，`PTT`

### 4. 缺失指示（72 维）

上面 72 个时序槽各配一个 `*_mask`（No.72–143）。这是观测是否缺失，不是新的生理量。

### 5. 小时位置编码（2 维）

`hour_x`，`hour_y`（一天 24 点的周期编码）

---

## 原文没写清、介于静态和动态之间（7 维）

Supp Table 1 里还有：`intubated`，`vent`，`dialysis`，`eyes`，`motor`，`verbal`（GCS 三组分），`meds`。

正文 Data collection **没有点名**它们。在 eICU 里它们常来自入院 24 小时 APS/护理记录，可能只取入院窗，也可能逐时更新。**原文未明确说明**，不宜硬标成纯静态或纯动态。

---

## 和建模的关系（避免口径混）

| 口径 | 事实 |
|---|---|
| 模型输入 | 226 列全部进入 `24 × 226` 小时矩阵，再做小时级 → 日级两阶段 Transformer |
| 插补 | 时序前向填；非时序基础变量随机森林 |
| 传统 ML 对照 | 把每天 24 小时平均成 226 维向量再喂决策树 / XGBoost 等（Table 3） |
| SHAP 正文点名的动态激活 | Day1：lactate、tidal volume、chloride、glucose、IBW；Day2：RDW、albumin、alkaline phosphatase、calcium；Day3–4：PT-INR、PTT、平台压/峰压、通气频率、TV/kg IBW；Day5：RBC、WBC、creatinine 等（Fig. 4） |

**一句话**：静态是人口学 + 身高体重 + 病区/来源/专科 one-hot（约 73）；动态是 72 个生命体征/化验/通气 + 72 个 mask + 2 个小时编码（146）；另有 7 个通气/透析/GCS/用药列，原文没说采样频率。完整编号 0–225 见 [Supplementary Table 1](https://academic.oup.com/pcm/article/8/1/pbaf003/8005968)（本地文件：`docs/literature_assets/pbaf003_supplemental_file.docx`）。

## 用户

我想复现这篇文献，我想取数，给我一个详细的取数清单

## 助手

按原文 Methods 和 Supp Table 1 整理可落地的 eICU 取数清单，先对照项目里已有的表名映射和纳排口径。
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: GetDynamicTools]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Grep]
[tool_call: Read]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

下面是按 **Yang 等 2025 pbaf003** 复现用的取数清单。名单以原文 Methods + **Supplementary Table 1** 为准；表名/字段是按 Supp 表原文字面和 eICU 官方字段对齐后给出的。作者 GitHub（`yanghaoljx/Sepsis-ICU-timeseries`）目前几乎是空的，**没有公开 SQL**，所以部分规则标了「原文未写清，复现建议」。

目标验收：主分析 **eICU，n = 13 610**（死亡 2 114 / 存活 11 496）。差太多说明纳排或缺失口径偏了。

---

## 0. 库、主键、时间零点

| 项 | 取值 |
|---|---|
| 库 | eICU-CRD v2.0（PhysioNet），PostgreSQL |
| 主键 | `patient.patientunitstayid`（一次 ICU stay） |
| 时间零点 | **入本科 ICU**，各表 `*offset` 单位 = **分钟** |
| 主分析窗 | 入科后 **0 ≤ offset < 7200**（前 5 天，120 小时） |
| 小时槽 | `hour = floor(offset / 60)`，范围 0–119；日内小时 `h = hour % 24` |
| 槽内聚合 | 原文：「每个小时采样点取 **nearest available**」。复现建议：该小时内若有多条，取 **距小时中点 ±30 min 最近** 的一条；并列则取 offset 更近、再取较新 `revisedoffset` |
| 禁止 | 不要把 `HCO3` 和 `bicarbonate`、`glucose` 和 `bedside glucose`、`sao2`/`SaO2`/`O2 Sat (%)`、`respiration`/`RR (patient)`/`Total RR` 合并。Supp 表是 **分列** |

建议先落 4 张表，再拼 24×226：

1. `cohort`：纳排后 ID + 结局 + LOS  
2. `ts_raw`：长表 `(patientunitstayid, offset, source, item, value)`  
3. `static`：一人一行  
4. `hourly`：`(id, hour0_119, 226列)`  

---

## 1. 必须打开的源表

| 源表 | 用途 | 时间字段 | 取值字段 |
|---|---|---|---|
| `patient` | 队列、结局、人口学、病区 one-hot | — | 见第 3、7 节 |
| `diagnosis` | 脓毒症入选；「出院时诊断无效」 | `diagnosisoffset` | `diagnosisstring`, `icd9code`, `activeupondischarge` |
| `lab` | 化验 45 项 | `labresultoffset` | `labname`, `labresult` |
| `vitalperiodic` | 监护仪高频生命体征 | `observationoffset` | 宽表列直接取 |
| `vitalaperiodic` | 无创血压 | `observationoffset` | 无创收缩/舒张/平均 |
| `respiratorycharting` | 通气 13 项 | `respchartoffset` | `respchartvaluelabel`, `respchartvalue`（转数值） |
| `apacheapsvar` | `intubated/vent/dialysis/eyes/motor/verbal/meds` | 入院 24 h 窗，**不是逐小时** | 同名列 |
| `careplancareprovider` | 医师专科 39 个 dummy | `careprovidersaveoffset`（只取一人） | `specialty` |
| `apachepatientresult` | **只给 Table 1 / APACHE 对照**，不进 226 | — | `apachescore` 等 |

`nursecharting` **不是** 226 维主来源。GCS 在 Supp 表里叫 `eyes/motor/verbal`，与 `apacheapsvar` 列名一致。只有 APS 缺失时才建议用护理记录补，并单独记账。

---

## 2. 队列取数（先筛人，再拉长表）

从 `patient` 起步，逐步记账（对齐 Fig.1）。

| 步 | 规则 | 字段 | 原文 | 复现建议 |
|---|---|---|---|---|
| 1 | 脓毒症 | `diagnosis` | 「diagnostic table 中诊断为 sepsis」 | `diagnosisstring ILIKE '%sepsis%'` **或** `icd9code` 含 `995.91` / `995.92` / `785.52`。同一 stay 多条诊断去重 |
| 2 | ≥18 岁 | `patient.age` | 排除 <18 | `age` 是字符串：`'> 89'` 当 90 岁留下；能转数字且 `<18` 删除 |
| 3 | 性别已知 | `patient.gender` | 排除 unknown gender | 只留 `Male`/`Female` |
| 4 | 出院时诊断仍有效 | `diagnosis.activeupondischarge` | 「diagnosis deemed invalid at discharge」 | **原文没给 SQL**。建议：至少 1 条 sepsis 诊断 `activeupondischarge = true`；否则剔除 |
| 5 | ICU≥24 h | `unitdischargeoffset` | ICU stay <24 h 排除 | `unitdischargeoffset >= 1440` |
| 6 | 结局可判定 | `hospitaldischargestatus` | 院内死亡 = 出院 disposition | `Expired`→1，`Alive`→0；空/其它剔除 |
| 7 | 缺失>30% | 拼完小时矩阵后 | 「records with >30% missing data」 | **原文没写分母**。建议：72 个原始生理槽、入科后实际小时（最多 120）的缺失比例 >30% 剔人；**不要**把 `*_mask`、one-hot 算进分母 |
| 8 | 是否仅首次 ICU | `unitvisitnumber` | **未写** | 建议先 `unitvisitnumber = 1`；若 n 远小于 13610 再放宽到全部 stay |

对照分（不算 226 输入）：`apachepatientresult` 里 Table 1「Apache II」均数约 66/88，**更像 APACHE IV `apachescore`**，不像经典 APACHE II（0–71）。对照模型按原文 Table 2 用他们的 APACHE 分；取数时 **APS IV 与 apache2 都留下**，出表时再对均数。

---

## 3. 结局与描述列（`cohort`）

| 变量 | 源 | 规则 |
|---|---|---|
| `y` 院内死亡 | `patient.hospitaldischargestatus` | Expired=1, Alive=0 |
| `unit_los_hour` | `unitdischargeoffset/60` | 用于 5 天后 sliding window |
| `hospital_los_min` | `hospitaldischargeoffset` | 可选审计 |
| Table 1：Gender/Age/Ethnicity/Height/Weight/Unit type | `patient` | 描述用；Height/Weight 同时进 226 |

---

## 4. 动态 72 项：按源表精确取（禁止改名）

`item` 必须用 **Supp 表原文字面**（大小写、空格、括号、前导 `-` 都不要改）。

### 4.1 `lab`（`labname IN (...)`，值=`labresult`）

共 45 个，**原文字面照抄**：

```
-basos
-eos
-lymphs
-monos
-polys
ALT (SGPT)
AST (SGOT)
BUN
Base Excess
HCO3
Hct
Hgb
MCH
MCHC
MCV
MPV
PT
PT - INR
PTT
RBC
RDW
WBC x 1000
albumin
alkaline phos.
anion gap
bedside glucose
bicarbonate
calcium
chloride
creatinine
glucose
lactate
magnesium
pH
paCO2
paO2
phosphate
platelets x 1000
potassium
sodium
total bilirubin
total protein
troponin - I
urinary specific gravity
```

注意：`HCO3` 与 `bicarbonate`、`glucose` 与 `bedside glucose` 各算一列。`labresult` 非空、能转数值才收；`labresultoffset` 可先保留负值做审计，**建模只入 offset≥0**（入科前点是否并入 hour 0，原文未写，建议 **不并**）。

### 4.2 `vitalperiodic`（宽表拆成长表）

| Supp 名 | 列名 |
|---|---|
| `heartrate` | `heartrate` |
| `respiration` | `respiration` |
| `temperature` | `temperature` |
| `sao2` | `sao2` |
| `cvp` | `cvp` |
| `st1` `st2` `st3` | `st1` `st2` `st3` |
| `systemicsystolic` | `systemicsystolic` |
| `systemicdiastolic` | `systemicdiastolic` |
| `systemicmean` | `systemicmean` |

这是有创动脉压 + 监护仪 SpO2/心率，**不要**和下面无创压、呼吸机 SpO2 合并。

### 4.3 `vitalaperiodic`

| Supp 名 | 列名 |
|---|---|
| `noninvasivesystolic` | `noninvasivesystolic` |
| `noninvasivediastolic` | `noninvasivediastolic` |
| `noninvasivemean` | `noninvasivemean` |

### 4.4 `respiratorycharting`（`respchartvaluelabel IN (...)`）

```
Exhaled MV
FiO2
LPM O2
Mean Airway Pressure
O2 Sat (%)
PEEP
Peak Insp. Pressure
Plateau Pressure
RR (patient)
SaO2
TV/kg IBW
Tidal Volume (set)
Total RR
Vent Rate
```

`respchartvalue` 常是文本，先 `CAST` 成数值，失败丢弃。同一小时同一 label 多条：按第 0 节 nearest。

---

## 5. 由动态 72 项衍生（不进源库）

| Supp No. | 变量 | 算法 |
|---|---|---|
| 72–143 | `原名_mask` | 该小时槽 **插补前** 有观测=1，否则=0。72 个 mask 与 72 个原值一一对应 |
| 144, 149 | `hour_x`, `hour_y` | **原文无公式**。建议 `sin(2π·h/24)`、`cos(2π·h/24)`，`h = hour%24` |

插补（原文 Missing data）：

- 72 个时序列：按 stay、按小时 **只向前填**（forward fill），不要后向填  
- 静态/APS：随机森林（在 **训练集** 上拟合；复现防泄漏）  
- mask **不要**被 ffill 改掉  

---

## 6. 半静态 7 项（`apacheapsvar`，一人一行再广播到 120 小时）

原文没说它们是逐小时还是入院窗。列名与 APS 表完全一致，按 **入院 24 h 最差值、整段广播** 取：

| Supp 名 | 列 | 含义 |
|---|---|---|
| `intubated` | `intubated` | 0/1 |
| `vent` | `vent` | 0/1 |
| `dialysis` | `dialysis` | 0/1 |
| `eyes` | `eyes` | GCS 眼 1–4（eICU 常见 −1=缺失） |
| `motor` | `motor` | GCS 运动 1–6 |
| `verbal` | `verbal` | GCS 言语 1–5 |
| `meds` | `meds` | APS 用药标记 |

`-1` 当缺失，进 RF 插补，不要当真实评分。

---

## 7. 静态（`patient` + `careplancareprovider`）

全部 **一人一行**，拼小时矩阵时复制 120 次。

### 7.1 连续 / 二分类

| Supp 名 | 源字段 | 处理 |
|---|---|---|
| `gender` | `gender` | Male=1 / Female=0（或 one-hot，但 Supp 是单列 `gender`） |
| `age` | `age` | `'> 89'`→90；其余转数值 |
| `admissionheight` | `admissionheight` | cm，≤0 当缺失 |
| `admissionweight` | `admissionweight` | kg，≤0 当缺失 |
| `> 89` | 由 `age` 派生 | `age = '> 89'` 则为 1 |

### 7.2 种族（6 列，互斥 one-hot）

原文字面：

- `ethnicity_African American`  
- `ethnicity_Asian`  
- `ethnicity_Caucasian`  
- `ethnicity_Hispanic`  
- `ethnicity_Native American`  
- `ethnicity_Other/Unknown`  

`patient.ethnicity` 对不上的全部打进 Other/Unknown。

### 7.3 ICU 类型（8 列）

`unittype_` +  

`CCU-CTICU` / `CSICU` / `CTICU` / `Cardiac ICU` / `MICU` / `Med-Surg ICU` / `Neuro ICU` / `SICU`

对不上的 stay：8 列全 0，或并入 Med-Surg（**原文未写**，建议全 0 并在审计里计数）。

### 7.4 入室来源（12 列）

`unitadmitsource_` +  

`Acute Care/Floor` / `Chest Pain Center` / `Direct Admit` / `Emergency Department` / `Floor` / `ICU` / `Operating Room` / `Other Hospital` / `Other ICU` / `PACU` / `Recovery Room` / `Step-Down Unit (SDU)`

### 7.5 住 ICU 类型（3 列）

`unitstaytype_admit` / `unitstaytype_readmit` / `unitstaytype_transfer`  

eICU 还有 `convert`，原文没有对应 dummy，建议记审计，**不要擅自多开一列**。

### 7.6 医师专科（39 列）

来源：`careplancareprovider.specialty`。一人多条时 **原文未写取哪条**。建议：`managingphysician = 'True'` 优先，否则 offset 最接近 0 的一条。

列名必须带前缀 `physicianspeciality_`（原文是 **speciality**）：

```
Specialty Not Specified
anesthesiology
anesthesiology/CCM
cardiology
critical care medicine (CCM)
emergency medicine
endocrinology
family practice
gastroenterology
hematology
hematology/oncology
hospitalist
infectious disease
internal medicine
nephrology
neurology
nurse practitioner
obstetrics/gynecology
oncology
orthopedics
other
otolaryngology
physical medicine/rehab
psychiatry
pulmonary
pulmonary/CCM
radiology
rheumatology
surgery-cardiac
surgery-critical care
surgery-general
surgery-neuro
surgery-orthopedic
surgery-plastic
surgery-transplant
surgery-trauma
surgery-vascular
unknown
urology
```

`specialty` 先 `lower` 再映射；对不上 → `physicianspeciality_unknown` 或 `other`（先出映射表再锁）。

---

## 8. 拼成 226 维的顺序（按 Supp Table 1）

| No. | 内容 | 维数 |
|---|---|---|
| 0–71 | 72 个生理/化验/通气原值 | 72 |
| 72–143 | 对应 `_mask` | 72 |
| 144 | `hour_x` | 1 |
| 145–148 | gender, age, admissionheight, admissionweight | 4 |
| 149 | `hour_y` | 1 |
| 150–156 | APS 7 项 | 7 |
| 157–162 | 种族 | 6 |
| 163–170 | unittype | 8 |
| 171–182 | unitadmitsource | 12 |
| 183–185 | unitstaytype | 3 |
| 186–224 | physicianspeciality | 39 |
| 225 | `> 89` | 1 |
| **合计** | | **226** |

每天 `24 × 226`；最多 5 天；LOS>5 天用 **最近 5 天滑窗**（原文 sliding time-window）。不足 5 天的日用 **day mask**，不要用 0 冒充真实日。

---

## 9. 建议 SQL 拉数范围（减少扫全库）

```text
WHERE patientunitstayid IN (cohort_ids)
  AND offset >= 0
  AND offset <  GREATEST(unitdischargeoffset, 7200)   -- 主分析可先截 7200
```

`vitalperiodic` 很大，务必先 ID 子集再按 offset 过滤。

---

## 10. 取数验收（没对齐先别训练）

| 检查 | 目标 |
|---|---|
| 队列 n | ≈ **13 610** |
| 死亡 / 存活 | **2 114 / 11 496** |
| 特征列 | **正好 226**，名字与 Supp Table 1 一致 |
| 72 个 lab/vital/vent item | 在库里的命中率（有 ≥1 条的人数）逐项打印 |
| mask | 与 72 原值同步；ffill 后 mask 仍反映「该小时是否真测过」 |
| 静态 one-hot | 每组互斥，行和 ≈1（允许未知全 0） |
| Table 1 | Age、性别、种族、身高、体重、unit type 分布对照原文 Table 1 |
| 划分 | 患者级 **7:2:1**，先划分再 RF 插补 |

某一 lab 名 0 命中，多半是字符串差了一个空格（例如 `PT - INR`、`troponin - I`、`alkaline phos.`）。

---

## 11. 原文没写死、取数前必须拍板的 5 件事

1. 脓毒症：字符串 `%sepsis%` 还是 ICD，是否要求 `activeupondischarge`  
2. 是否只保留首次 ICU  
3. 「>30% missing」的分母（建议：72 生理槽 × 实际小时）  
4. 小时内多条：nearest-to-midpoint 还是该小时最后一条  
5. APS 7 项：只广播入院窗，还是再从护理记录做逐时 GCS  

这 5 条会直接改变能不能贴近 13 610。

---

## 12. 外验（主分析跑通后再取）

原文还有两套外验，**不是同一套 226 全量**：

- 华西/国内 ICU：417 人（存活 350 / 死亡 67），LOS≥5 天；特征要对齐训练列  
- MIMIC-IV 3.1：ICD-9 `99591`/`99592`/`78552`，结局用 `patients.dod`；原文写了 **feature selection**，列集会少于 eICU 226  

先把 eICU 主分析 4 张表取齐即可。

---

如果你下一步要落地，我可以按这份清单写成一份可跑的 PostgreSQL（cohort → lab/vital/resp → 226 宽表）脚本。需要的话先确认第 11 节 5 个口径。
