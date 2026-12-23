# 分析套路决策树 — CHARLS 纵向新发 CMM × METS-IR / FI / METS-IR-FI × 两波 k-means

> 对抗证据树：`adversarial_lit_reading/rounds/A_tree_round2_revised_paper_062_Q8.md`（Q1–Q8 已闭环）  
> 文献：Liu et al. Cardiovasc Diabetol, DOI 10.1186/s12933-026-03467-8  
> 地基：**发病 incidence** + 方法后缀 **cum_kmeans**（3B）。主模型是 Cox 时间到事件，问题仍是「会不会新发 CMM」，不改挂预后地基。

## 1. 决策树

```mermaid
flowchart TD
  A["研究问题: 暴露与新发 CMM"] --> B["地基=发病; 后缀=两波累积+k-means"]
  B --> C["数据=34 取数正式字面链"]
  C --> D["禁止凑文献框数 4859/4752"]
  D --> E["暴露公式按原文重算或用已算列"]
  E --> F["METS-IR 用 ln 2G+TG * BMI / ln HDL"]
  F --> G["不改引擎全局 METSIR 公式"]
  G --> H["FI=SI 字面 28 项 fi_main"]
  H --> I["年龄: 剔缺失与 Age<18; 保留配偶 18-44"]
  I --> J["Wave1 原点 Cox: 基线三分位与每 1 SD"]
  J --> K["Wave3 landmark Cox: 累积与 Class"]
  K --> L["K=3 肘部目视 exploratory; 本地记录 seed"]
  L --> M["RCS 仅联合指标; 结点百分位照搬; 参考值本地"]
  M --> N["亚组 Age 切点 60; 二分类"]
  N --> O["MICE m=5 + Rubin; 另排除两年内事件; 加实验室"]
  O --> P["探索性 ROC/DeLong/NRI/DCA 按描述复现"]
  P --> Q["未加权; 局限写 CHARLS 抽样"]
  Q --> R["文献图表键一个不漏"]
```

## 2. 对抗 Q8 可迁移结论（必须遵守）

- 照抄：首次检出访谈为事件时点；访谈年+月换算；实验室血糖标准只用于有血检波次。
- 必须本地重算：三分位切点、每 SD 尺度、RCS 结点与参考值、k-means 种子与 Class 人数。
- 文献人数只作对照锚。正式分析 N 以本地队列为准。
- Fig2 / Fig3 / Table1 / ROC 可能用到事件后暴露，只能按描述复现，Methods 写明。
- 无本文公开代码。

## 3. 队列与暴露

| 项 | 正式口径 |
|---|---|
| 池 | 17,708 |
| 基线按文献 | 9,285；分析前再剔年龄缺失与 Age<18 |
| landmark 按文献 | 5,835 |
| METS-IR | 公式同原文；分析用 `metsir_w1_qc/w3_qc`（脏尾缺失：glu 20–600、tg 10–2000、hdl 10–150、BMI 12–50）。原值含 BMI 2450 一类不可能测量，会把 k-means Class 3 收成 1 人 |
| FI | `fi_main_w1/w3` |
| 乘积 | METS-IR × FI |
| 累积 | 用 QC 后两波值按 `[(X1+X3)/2]×(t3-t1)` 重算 |

## 4. 模型

- Crude；Model 1 = Age + Sex + Marital；Model 2 = Model 1 + Residence, Drink, Smoke, Education, Liver, Kidney, Dyslipidemia, Hypertension, Glucose-lowering, Antihypertensive, Lipid-lowering。
- 完全复现主表跟随文献 Model 2。Glucose-lowering 参与糖尿病组分定义，铁律冲突写入 Methods；另出剔除该药的敏感性。
- Glucose / HbA1c / TG / HDL / CMM 组分 / FI 条目不进协变量。

## 5. 复用

- 复用：两波累积（`01_cumulative_exposure`）与 k-means（`78_kmeans`）思路、`survival`、`pROC`、`dcurves`、`R/attrition_log.R`、`export_sci_table`。
- 不改：旧 CKM/ELSA/HRS 方法块默认行为、全局 METSIR、已完成课题结果。
- 新增：`cmm_charls_ingest`（`05_data_clean`）、`cmm_kmeans_assign`（`78_kmeans`）、`cmm_cox_assoc`（`13_cox`）、`cmm_roc_nri_dca`（`16_roc`）、`cmm_index_finalize` / `cmm_project_finalize`（`77_pub_export`），仅当 `config$cmm_metsir_fi$enable=TRUE`。

## 6. 发表键

见 `reports/paper_062_pub_keys.md`。Fig1–5、Table1–6、Supplementary Table 1–4 一个不漏。
