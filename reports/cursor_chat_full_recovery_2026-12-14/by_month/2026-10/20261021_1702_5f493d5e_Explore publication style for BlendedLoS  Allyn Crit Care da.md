# Explore publication style for BlendedLoS  Allyn Crit Care da

- composer_id: `5f493d5e-17ea-4de0-afb8-4de0e13d2dd1`
- time: 2026-10-21 17:02
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/5f493d5e-17ea-4de0-afb8-4de0e13d2dd1/5f493d5e-17ea-4de0-afb8-4de0e13d2dd1.jsonl`

---

## 用户

Explore publication style for BlendedLoS / Allyn Crit Care database pooling paper to guide redraw.

Workspace: /mnt/e/01block/01Block-new-Final

Files:
1) PDF: 26年9月--8分AI+医学--Project05--多数据库融合（数据库池化）(3).pdf — note figure 1/2 layout (panels, colors, boxes, fonts) if extractable; use pdftotext or python if available.
2) 13054_2026_6034_MOESM1_ESM.docx and MOESM2_ESM.docx — table structures for Table 1/2/3/S1/S2 (column headers, footnotes style).
3) Current delivery: /mnt/g/02block_result/50_Cirrhosis/database_pooled_42151996/summary_results/ — list Tables/*.xlsx and Figures/* ; peek table column names via openpyxl or python.
4) Code: Blocks/78_database_pooling_full/scripts/finalize_easl_paper_pub.py — how fig1/fig2/tables are built; also build_liver_easl_dili_publication.py if better styled.

Return concrete style specs:
- Fig1 panel structure & visual language from paper
- Fig2 axes, series, legend style from paper  
- Table column order/headers from MOESM for main tables
- Gaps vs current finalize output
- Suggested code changes in finalize_easl_paper_pub.py

Thoroughness: medium

## 助手

正在从 PDF、MOESM 文档、当前交付物与构建脚本中提取发表版式规范。

[REDACTED]
[tool_call: UpdateCurrentStep]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Shell]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Glob]
[tool_call: Shell]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Glob]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: UpdateCurrentStep]

## 助手

## 来源说明

- **原文版式**：`/mnt/e/01block/01Block-new-Final/26年9月--8分AI+医学--Project05--多数据库融合（数据库池化）(3).pdf`（Allyn et al., *Critical Care* 2026, DOI 10.1186/s13054-026-06034-5）
- **补充方法/表**：`13054_2026_6034_MOESM1_ESM.docx`（Methods + Table S1 叙述）、`MOESM2_ESM.docx`（Table S2 宽表）
- **当前交付**：`/mnt/g/02block_result/50_Cirrhosis/database_pooled_42151996/summary_results/`
- **构建脚本**：`Blocks/78_database_pooling_full/scripts/finalize_easl_paper_pub.py`（数据驱动、Fig2=规模曲线）；`build_liver_easl_dili_publication.py`（硬编码、**Fig2=四策略柱图**，与原文 Fig.2 角色不同）

---

## Fig 1 — 面板结构与视觉语言（原文）

### 结构（1×2）

| 面板 | 内容 |
|------|------|
| **左（无字母，caption 称 “seven sequential steps”）** | 竖向 7 步流程，步间向下箭头 |
| **右（Step 6 / “right panel”）** | 四种训练策略 ①–④，带 N 与 specialization/generalization 说明 |

### 左栏 7 步（caption 原文顺序）

1. BlendedICU 四库（MIMIC-IV, eICU-CRD, HiRID, AmsterdamUMCdb）抽取  
2. 预处理：生理范围 clip、MNAR 前向填充 + 缺失指示 mask、归一化  
3. 患者级划分 70/15/15  
4. TPC 联合预测 ICU 死亡 + RLoS  
5. **内验**：同库 test；AUROC、AUPRC（死亡）、MAPE（RLoS）  
6. **外验 / 四策略**（与右栏呼应）  
7. **输出**：每小时更新 — 死亡概率 + 条件存活下的 RLoS（天）

### 右栏四策略（caption）

- ① AmsterdamUMC alone（N=3,574）  
- ② MIMIC-IV alone（N=10,915）  
- ③ Transfer：MIMIC 预训练 → Amsterdam 微调（N=14,489）；**仅评 Amsterdam specialization**  
- ④ Pooling：MIMIC+Amsterdam 单阶段（N=14,489）；评 specialization + generalization（eICU/HiRID）

术语：**Specialization** = 训练见过的站点；**Generalization** = 未见过的 eICU/HiRID。

### 视觉语言（PDF 不可读像素时，以仓库 `build_publication.py` / `finalize` / `build_liver` 共同约定为准）

- 画布约 **11.4–11.6 × 6.4–6.6 in**，`width_ratios` 左略窄、右略宽  
- 面板标题：**A** / **B** 粗体 ~13 pt；副标题 “Study pipeline” / “Four training strategies” ~11 pt  
- 流程框：`FancyBboxPatch`，圆角，`edgecolor #243040`，`linewidth ~0.7`  
- 正文 ink `#1b2430`，副文 `#3d4a5c`  
- 库色块：Amsterdam `#d7e6f5`，MIMIC `#f6dfd4`，eICU `#dceee4`，HiRID `#efe6c9`  
- 策略序号：深色圆 `#243040` + 白字 1–4（原文 caption 用 ①–④）  
- Transfer 行：MIMIC chip → 箭头 → Amsterdam chip  

**EASL  redraw 建议**：左栏第 1 步保留 “EASL/DILI lab gate”，2–7 步文案尽量贴 Allyn caption；右栏从 `build_liver_easl_dili_publication.py` 迁入 **N、评估范围、Transfer 箭头**（`build_publication.py` 的 “Evaluated on …” / 右侧 N 标签模式也可复用）。

---

## Fig 2 — 坐标轴、序列、图例（原文）

### 类型

**单图、双 Y 轴、离散点、不插值**（caption 明确）。

### 度量

- **RLoS → MAPE**（越低越好）  
- **Mortality → AUROC**  
- **Mcomposite → 灰色**（与 AUROC/MAPE 同图趋势）

### 横轴

训练样本量 **1,000–55,000**；要点：<5,000 明显变差，**≥15,000 平台**。

### 图例/线型（caption + `finalize` 实现）

- MAPE：`o`，蓝色（`tab:blue`）  
- AUROC：`s`，橙色（`tab:orange`）  
- Mcomposite：`^`，**gray**  
- `frameon=False`，合并双轴 legend  

### 与脚本的对应关系

| 脚本 | Fig 2 角色 |
|------|------------|
| **`finalize_easl_paper_pub.py`** | ✅ 规模曲线 + Mcomposite（对齐原文 Fig.2 **类型**） |
| **`build_liver_easl_dili_publication.py`** | ❌ 1×2 **柱状图**（四策略 × eICU/HiRID），仅旧交付 “槽位占位”，**不是** Allyn Fig.2 |
| **`build_publication.py`** | 规模曲线但 **未画 Mcomposite**；ylabel 更简单 |

**当前交付 Fig.2 文件名**：`Figure 2. Training size.pdf`（来自 finalize）。

**差距**：横轴仅 ~235–2,219（非 1k–55k）；ylabel 写 “External MAPE (mean eICU+HiRID)”；标题含 “EASL/DILI”；原文未强调 “外验均值” 口径（需 Methods/上游 `training_size_study` 对齐评哪里）。

---

## 主表列结构（MOESM + 正文 PDF）

### Table 1（正文）

- **行**：Characteristics 分层（Multi-centric、Patients、ICU Stays、Demographics、Vitals、Laboratory、Unit Type、Drug Exposure 等）  
- **列**：四库并排 — **eICU | AmsterdamUMC | HiRID | MIMIC-IV**（非长表 Database 一列）  
- **格式**：连续变量 mean [SD]；分类 n (%)；时序变量先 stay 内 hourly 均值再 cohort 汇总  
- **脚注**：HiRID 无 patient ID、stay=patient；Unit Type/Drug 计数规则；`–` = 该库无此变量  

**MOESM1 Table S1（Additional File 1）**：clip 前后描述统计（变量 Block + q5/q95 等），不是 cohort 表。

### Table 2（正文）

- 按 **训练库** 分块（Amsterdam / eICU / HiRID / MIMIC 四源单训 benchmark）  
- 任务：**RLoS MAPE [95% CI]**、**Mortality AUROC [95% CI]**（及 AUPRC 叙述）  
- 列：**Internal validation | External validation**（外验 = 其余库）  

### Table 3（正文）

- **宽表矩阵**：行 = Evaluation set（Specialization Amsterdam、Specialization MIMIC、Generalization）× 指标（AUROC、MAPE、Mcomposite，带 [95% CI]）  
- **列** = 四训练法（Amsterdam solo / MIMIC solo / Transfer / Pooling），列头带 **N**  
- Transfer 列在 MIMIC specialization / generalization 为空；Pooling 与 Transfer 同 N  
- 脚注：DeLong（AUROC）、bootstrap 10k（MAPE/AUPRC）、Mcomposite bootstrap 1k；generalization 仅 eICU+HiRID；**最优加粗**

### Table S2（MOESM2）

- **Prediction**（RLoS MAPE / Mortality AUROC）× **Validation dataset**（四库）  
- 列：**LSTM | Transformer | TPC**，单元格 `点估计 [95% CI]`  
- 脚注：单次训练、分库汇报验证集；DeLong / bootstrap 10k  

### Table S1（正文指向 Additional File 1）

预处理 scaling / clip 前后统计；与当前交付 **`Table S1. Scaling.xlsx`**（Block, Variable, Train q5/q95, Clip, Fit sample）**角色一致**。

---

## 当前交付清单与列名（peek）

**Tables/**（节选）：  
`Table 1. Cohort characteristics` · `Table 2. Internal and external` · `Table 2b. Dataset benchmark four DBs` · `Table 3. Four training strategies` · `Table 4. Comparison with the paper` · `Table S1. Scaling` · `Table S2. Model architectures` · `Table CI.*` · `Figure 2 data`

**Figures/**：`Figure 1. Study pipeline` · `Figure 2. Training size`（pdf/png/tiff + image_information）

**Table 1 当前列**（长表 10 列）：Database, Stays, Patients, Train/Val/Test patients, Age median, Sex code 1 proportion, LOS days median, ICU mortality — **远窄于原文 Table 1**。

**Table 3 当前列**（长表）：Training, Train patients, Evaluation, Role, AUROC, AUPRC, MAPE, Mcomposite, `*_CI_*` — **信息够，版式非正文宽矩阵**。

**Table 2 当前**：仅 Amsterdam only / MIMIC-IV only 两臂 × 三任务；外验 = eICU+HiRID **均值** — 缺四库单训 + CI 括号版式；**Table 2b** 部分补 benchmark。

**Table S2 当前**：长表 Setting/Model/Evaluation(eICU|HiRID)/AUROC/MAPE — **非 MOESM2 三模型宽表**。

---

## 差距汇总（原文/MOESM vs finalize 输出）

| 维度 | 原文 | 当前 finalize |
|------|------|----------------|
| Fig1 左栏 | 全体 ICU BlendedICU 七步 | Step1=EASL 门控；Step6–7=规模/S2、DeLong 等 |
| Fig1 右栏 | ①–④ + 原文 N | 有 chip，**缺** N 标注、Transfer 箭头、策略评估说明（build_liver 有） |
| Fig2 | 1k–55k，Mcomposite 灰线，不插值 | ~7–11 点、外验均值、标题带 EASL/DILI |
| Table 1 | 四列宽表 + 大量临床变量 | 简化长表 + median/code |
| Table 2 | 四训练源 × 内外 + CI | 两臂 + 外验均值；2b 为简化 benchmark |
| Table 3 | 宽矩阵 + 脚注 | 长表 + CI 列 |
| Table S2 | LSTM/Trans/TPC 宽表四库 | 长表，常仅 eICU/HiRID |
| 额外 | — | Table 2b、Table 4、Table CI（发表加分，非原文主表） |

---

## 建议改动：`finalize_easl_paper_pub.py`

1. **`make_fig1()`**  
   - 左栏：在 EASL Step1 之后，2–7 步文案对齐 `build_publication.py` / Allyn caption（预处理→划分→TPC→内验指标→外验四策略→双 hourly 输出）。  
   - 右栏：从 `build_liver_easl_dili_publication.py` 复制 `rows` 的 **line1/line2、Transfer 箭头**；N 用 `store[arm]["n_train"]` 动态填（857 / 4186 / 5043 等）。  
   - 可选：序号改为 ①–④；右栏增加 “generalization: eICU + HiRID” 小字。

2. **`fig2_training_size()`**  
   - 标题改为中性（如 “Performance vs training cohort size”），副标题一行注明 **EASL/DILI + 外验口径**。  
   - 保留三色标记；caption 式脚注：“Discrete training sizes; no interpolation.”  
   - 若上游有内验 test 指标，增加开关 `eval_mode=internal|external_mean`；默认与 Allyn 一致时再定。  
   - `Mcomposite` 基准：与原文一致应用 **各训练规模下内验 baseline** 归一（现用最大 n 一档作 baseline，需核对 Methods）。  
   - X 轴：点数少时用线性 + 整数刻度；若扩展到多数量级再考虑 log。

3. **表导出（新增函数，不改引擎）**  
   - `table1_wide()`：至少 Demographics + LOS + mortality 四列并排（数据从 parquet 聚合）。  
   - `table3_manuscript_matrix()`：Specialization AMS/MIMIC + Generalization 块 + 四列训练法 + CI 字符串；最优单元格标记（导出 xlsx 或 TeX 辅助表）。  
   - `table2_with_ci()`：合并 `table_dataset_benchmark` + CI CSV，MAPE/AUROC 格式 `value [lo–hi]`。  
   - `table_s2_wide()`：pivot 为 MOESM2 列 LSTM/Transformer/TPC。

4. **`write_notes()` / image_information**  
   - Fig1：写清 panel B 各策略 N 与 specialization/generalization 定义（贴 caption）。  
   - Fig2：列出每个 n_train 的 AUROC/MAPE/Mcomposite（已有，补 “discrete points only”）。

5. **勿回退**  
   - redraw 主路径用 **finalize 的规模曲线 Fig2**；不要把 `build_liver` 的 `Figure 2. External performance` 当作 Allyn Fig.2，除非 deliberately 做 **补充图** 并重命名。

6. **样式常量**  
   - 抽 shared dict（`INK`, `DB_COLORS`, `figsize`, `FancyBboxPatch` 参数）到模块顶，与 `build_publication.py` 单源维护，避免三脚本漂移。

---

## Redraw 优先级（medium thoroughness）

1. **P0**：Fig1 右栏 N + Transfer 箭头 + 左栏 2–7 步 Allyn 化（保留 EASL Step1）。  
2. **P0**：Fig2 去 EASL 主标题、加 “discrete points” 说明、Mcomposite 灰色三角保留。  
3. **P1**：Table 3 宽表导出（正文版式）。  
4. **P1**：Table S2 MOESM2 宽表。  
5. **P2**：Table 1 宽表（变量多，可分期）。  
6. **P2**：扩大 `liver_training_size_study` 扫描范围以接近 15k 平台叙事（依赖实验，非纯绘图）。

如需下一步，我可以直接在 `finalize_easl_paper_pub.py` 里实现 P0+P1 的 patch 并重跑 finalize。

[REDACTED]
