# Locate exact source field names and files for CHARLS and SHH

- composer_id: `87c4d501-6b9b-409e-87a3-03614c9fcfbf`
- time: 2026-11-03 15:22
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/87c4d501-6b9b-409e-87a3-03614c9fcfbf/87c4d501-6b9b-409e-87a3-03614c9fcfbf.jsonl`

---

## 用户

Locate exact source field names and files for CHARLS and SHHS used in sleep+dyslipidemia prognosis_v2.

Check:
1. `/mnt/e/01block/01Block-new-Final/run/prognosis_v2/run_prognosis_v2_literature.R` full CHARLS/SHHS prep
2. Any data_root under `/mnt/g` or `/mnt/e` for:
   - CHARLS: D01_baseline_2011_DN.RData column names TG TC HDL LDL, sleep file CHARLS-2011-sleep-duration*, da049
   - SHHS: shhs1-dataset-0.18.0.csv fields hrswd02 chol hdl trig, any LDL field?, age_s1, vital, censdate
3. Figure 1 attrition counts / exclusion steps if documented in image_information or Methods
4. Whether CHARLS lipids are mg/dL already or need conversion; any NA exclusion codes for sleep

Return precise:
- file paths (relative to data root)
- field names for sleep, TC, TG, HDL, LDL (if missing for SHHS say so)
- exclusion rules actually coded (age>=45, dyslipidemia OR of thresholds, sleep NA/invalid, death/follow-up)
- any refused/don't know codes for CHARLS/SHHS sleep

Be factual from code/data headers; don't invent fields.

## 助手

我先从 prognosis_v2 文献入口和 CHARLS/SHHS 数据路径入手，核对真实字段名与纳排规则。
[tool_call: UpdateCurrentStep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Glob]

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]

## 助手

数据根路径已定位，接着核对磁盘上的字段头、睡眠编码，以及 Fig1/Methods 里的纳排记录。
[tool_call: Shell]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[tool_call: Read]
[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: UpdateCurrentStep]

## 助手

## Data root

`pv2_paths.R` →  
`/mnt/g/02block_result/49_Dyslipidemia/prognosis_41904528/data`  
（`G:/02block_result/49_Dyslipidemia/prognosis_41904528/data`）

主入口：`run/prognosis_v2/run_prognosis_v2_literature.R`（CHARLS L74–129；SHHS L131–162；年龄门 L176）。

---

## CHARLS

| 用途 | 相对 data root 路径 | 字段 |
|------|---------------------|------|
| 基线/血脂 | `CHARLS/最终数据/D01_baseline_2011_DN.RData`（对象 `baseline`） | `TG`, `TC`, `HDL`, `LDL`；另有 `Age`, `ID`, `exb001_1`, `exb001_2`, `exb002` |
| 睡眠 | `CHARLS/CHARLS_2011_sleep_duration_check/CHARLS-2011-sleep-duration_sample_17596.csv` | 连接键 `ID_h_charls`→`ID`；睡眠列 **`da049_sleep_hrs`**（源问卷 `da049`） |
| 死亡标志 | `CHARLS/merged_baseline_death.csv` | `death_status` |
| 死因（竞争风险） | `CHARLS/Exit_Interview/charls_eol_cause.csv` | `ragcod` |

CSV 头（实测）：`ID_w1`, `da049_sleep_hrs`, `da050_nap`, `proxy`, `ID_h_charls`, `sex`, `agey`, `inw1`。

**血脂单位：** 代码**不做** mmol↔mg/dL 换算，直接套 mg/dL 切点。实测分布（中位 TG≈107、TC≈191、HDL≈49、LDL≈116）与 mg/dL 一致，**已是 mg/dL**。

**血脂异常（OR）：**  
`TG≥150 | TC≥200 | LDL≥130 | HDL≤40`（任一项非 NA 且达标）。

**睡眠剔除（代码）：**  
`!is.na(Sleep_hours) & Sleep_hours > 0 & Sleep_hours <= 15`，且 `!is.na(death_status)`。  
无专门 refuse/DK 码映射。核查笔记（同目录 `README_data_notes.md`）：`da049` **无** 77/99/997/999；空串 1505（8.6%）=缺失；0–15 小时。

**随访/死亡：** `charls_assign_followup(exb001_1, exb001_2, exb002, death_status==1)` → `futime_years` / `fustatus`；起点 2011-06-15，截尾 2014-01-31。

**年龄：** 三库统一 `!is.na(Age) & Age >= 45`（在血脂/睡眠筛选**之后**）。

---

## SHHS

| 用途 | 相对路径 | 字段 |
|------|----------|------|
| Visit 1 | `SHHS(1)/EXCEL/shhs1-dataset-0.18.0.csv` | `nsrrid`, **`hrswd02`**（睡眠）, **`chol`**(TC), **`hdl`**, **`trig`**(TG), `age_s1`, `gender`, `bmi_s1`, … |
| 结局 | `SHHS(1)/EXCEL/shhs-cvd-summary-dataset-0.18.0.csv` | `vital`, `censdate`, `cvd_death` |

**LDL：** shhs1 及同目录其它 CSV **无** `ldl`/`LDL`/`ldl_s1`。代码 Friedewald：  
`chol - hdl - trig/5`，仅当 `trig < 400` 且 chol/hdl 非 NA；否则 LDL=NA（仍可用 TG/TC/HDL 进 OR）。

字典单位（实测）：`chol`/`hdl`/`trig` = **mg/dl**；`hrswd02` = hours（weekday 自报睡眠）。

**血脂异常：** 同 CHARLS 切点（用 `trig`/`chol`/算得 LDL/`hdl`）。

**睡眠/随访剔除：**  
`Sleep_hours > 0 & < 24`，且 `!is.na(vital) & censdate > 0`。  
`futime_years = censdate/365.25`；`fustatus = (vital == 0)`。  
`hrswd02` 实测：0–12 或 NaN（112 缺失）；字典 domain **无** refuse/DK 值表；分析脚本**不**解码 8/9 类拒答码。

---

## 代码里实际纳排顺序（≠ Fig1 展示顺序）

**CHARLS：** 全基线 → 血脂 OR → merge 睡眠 → merge `death_status` → 睡眠范围+死亡非空 → 随访赋值 → **Age≥45**。

**SHHS：** merge 基线+CVD → 血脂 OR（含算 LDL）→ 睡眠范围 + vital/censdate → **Age≥45**。

性别缺失不因性别剔除；协变量再 MICE。

---

## Figure 1 / Methods 人数

来源：`Figures/image_information/Figure 1….md`、`draw_fig1_nhanes.R` 的 `pv2_fig1_default_panels`、归档 `Flowchart_attrition.csv`。

| 库 | 顶层 | ≥45 | 血脂后 | 睡眠/随访后 | 死亡/存活 |
|----|------|-----|--------|-------------|-----------|
| CHARLS | 10,414 | 10,093（排 321） | 4,268（排 5,825 lipids normal/missing） | **4,068**（排 200 sleep/death） | 58 / 4,010 |
| SHHS | 5,802 | 5,460（排 342） | 3,984（排 1,476） | **3,896**（排 88 sleep/FU） | 915 / 2,981 |

Methods（`summary_results/Methods_statistical_analysis.md`）只写 “aged ≥45 with dyslipidemia” + 睡眠五分组，**不写**字段名/单位换算/拒答码。

---

## 拒答/不知道码（事实结论）

| 库 | 睡眠拒答/DK |
|----|-------------|
| CHARLS | 无哨兵码；空=缺失；代码只剔 NA/`≤0`/`>15` |
| SHHS | 无在用 refuse/DK 码；NaN 或 `≤0`/`≥24` 或 vital/censdate 不合格则剔 |

**SHHS 原生 LDL 字段：不存在**（仅算得）。

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

CHARLS / SHHS 源字段已定位完毕。

**数据根：** `/mnt/g/02block_result/49_Dyslipidemia/prognosis_41904528/data`

- **CHARLS：** `D01_baseline_2011_DN.RData` 的 `TG/TC/HDL/LDL`（已是 mg/dL，无换算）；睡眠 CSV 的 `da049_sleep_hrs`（连 `ID_h_charls`）；死亡用 `death_status`。
- **SHHS：** `hrswd02`、`chol`/`hdl`/`trig`；**无原生 LDL**（代码 Friedewald）；结局 `vital` + `censdate`。
- 睡眠两侧都没有 refuse/DK 哨兵码，只按空值与小时范围剔除；最终分析 n：CHARLS 4,068，SHHS 3,896。
