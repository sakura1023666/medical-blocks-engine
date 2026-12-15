# 分析决策树 — 子痫前期 × 血常规炎症联合轨迹发病（PE aspirin 304）

> 对标方法：Liu et al. Cardiovasc Diabetol 2026;25:207（GBMTM 联合轨迹 → 新发结局序贯 Cox）  
> 数据：`G:/02block_result/27_eclampsia/Trajectory_incidence_42402573`（N=304，PE 事件=53）  
> 地基：**发病 incidence** + 方法后缀联合轨迹（`tj_*` 方法块，非 `82` 套路目录）  
> 用户确认：2026-12-15（指标全组合并行、UV→VIF、M1 不调整、年龄 35、FG 做、小样本披露）

对抗阅读：`adversarial_lit_reading` paper_013 Q1–Q8；本树为**套路树**。

---

## 0. 锁定结论摘要

| 节点 | 锁定 |
|------|------|
| 地基 | 发病；不新建 Block；串 `26_trajectory` / `10_cox` / `18_subgroup` / `36_sensitivity` / `55_competing_risk` / `85_pub_export` |
| 暴露体系 | **三对全跑**：`SII_NLR`、`SII_PLR`、`NLR_PLR`；batch **2 workers** 并行 |
| 指标 | 库内复合指标 SII/NLR/PLR；三波齐全；**禁止** BMI 作纵向轴、禁止裸血细胞单列当指标 |
| 结局 | `诊断`→PE；时间=孕周（事件 `诊断孕周`，删失 `分娩孕周`） |
| 协变量选取 | **UV（P&lt;0.05）→ VIF**（非原文 a priori）；Methods 写实 |
| Model 1–4 | 见 §2（**M1=不调整**；原文无纯不调整档，本课题以 M1 承担） |
| 亚组年龄 | **35** |
| Fine-Gray | **做**（文献敏感性②）；竞争≈分娩时仍未 PE（非原文 non-CVD 死亡，Methods 写实） |
| 小样本 | N=304 / 事件 53；Limitations + 选 K 软门控披露 |

---

## 1. 数据流

```
xlsx 宽表（中文列）→ 列映射/标准化名 → master（SII_w1..3, NLR_*, PLR_*, pe_event, pe_time_gw, …）
  → tj_data_ingest（纳排诚实分项；无 age≥50；无基线现患 CVD 链）
  → tj_gbmtm_fit（每体系一对；K=2:6 + 软门控）
  → imputation（m≥5，Rubin；grp_*/event/time 不入插补目标）
  → [UV 协变量 vs PE] → [VIF] → 锁定 model3/model4 通过集
  → tj_cox_rubin（M1–M4）
  → tj_finegray_rubin
  → tj_subgroup → tj_sensitivity → tj_pub_export → tj_lit_export
```

---

## 2. 序贯 Cox Model 1–4（用户定稿）

| Model | 内容 | 说明 |
|-------|------|------|
| **Model 1** | **不调整**（仅轨迹类别） | `model_sets$model1 = character(0)`；对应「不加协变量」 |
| **Model 2** | **人口学固定** | `Age` + `Primiparity`（初产；与产次二选一，默认初产） |
| **Model 3** | M2 + UV→VIF **通过**的共病/产科高危 | 从通过集中取：慢性高血压、孕前糖尿病、慢性肾脏病史、自身免疫疾病、多胎妊娠、IVF（未通过则不进） |
| **Model 4** | M3 + UV→VIF **通过**的干预/人体测量/血压 | 从通过集中取：口服阿司匹林、规律口服、BMI 或肥胖、MAP（或收缩压）；无剩余则 M4=M3 脚注 |

**UV→VIF 候选池**（跑前名单；跑后以通过集为准）：  
`Aspirin`、`Aspirin_adherence`、`BMI`/`Obesity`、`Chronic_HTN`、`Pregestational_DM`、`CKD_history`、`Autoimmune`、`Multiple_gestation`、`IVF`、`MAP`。

**永不进模**：`诊断`/`分组`/`诊断孕周`/`既往PE史`/`PE家族史`/分娩方式/产后出血；LY/NE/PLT 等指标成分；`高龄` 与 `Age` 共线默认不双进（VIF 裁决）。

**与原文差异（Methods 必写）**：原文 M1–M4 均为 a priori，且最低档已含人口学；本课题 M1=crude，M2=人口学，M3/M4=数据驱动 UV→VIF。

亚组默认模型 = **Model 4**（若 M4=M3 则用 M3）；分层：Age_Group(35)、Aspirin、Chronic_HTN、Pregestational_DM（事件过少→NE）。

---

## 3. 指标三对 + 并行

```
index_pairs = list(
  SII_NLR = c("SII", "NLR"),
  SII_PLR = c("SII", "PLR"),
  NLR_PLR = c("NLR", "PLR")
)
```

- Gate：Exploratory（换病+换暴露，非复刻 TyG×BMI）；检索落盘 `reports/tj_index_screen_pe_aspirin.md`  
- 并行：`study_batch` / pair-level worker，**`--workers 2`**

---

## 4. Fine-Gray

- `competing_risk$enable = TRUE`  
- 构造：`delivery_no_pe`（未发生 PE 者在分娩孕周记竞争事件）  
- 脚注/Methods：**非**原文 non-CVD 死亡语义  

---

## 5. 发表键（文献一个不能少）

Fig1–5 + lit 补齐 Fig；Table1–3；S1–S8（九项敏感性 + 亚组 + 判别）；交付白名单 + Nature QC + 中期。

---

## 6. UV→VIF 实跑锁定（2026-12-15 resolve）

| Model | 锁定列 |
|-------|--------|
| M1 | （空）不调整 |
| M2 | Age + Primiparity |
| M3 | M2 + Chronic_HTN + CKD_history + Autoimmune + IVF |
| M4 | M3 + Aspirin_adherence + BMI + Obesity + MAP |

UV 未过故未进模：Aspirin、Pregestational_DM、Multiple_gestation 等。产物：`Data/model_sets_uv_vif.rds`。

## 7. 出厂检查

```
[x] 用户确认：三对全跑 + 2 workers
[x] M1 不调整 / M2 人口学 / M3–M4 UV-VIF 分层分配
[x] 年龄亚组 35；FG 做；小样本披露
[x] master + UV→VIF 锁定 M3/M4
[x] config / batch / 飞书脚本
[ ] 用户确认试跑 → --workers 2 → 发表收口 → QC → 中期
```
