# In mnte01block01Block-new-Final and mntg02block_result, find

- composer_id: `684ad972-aa76-41a0-b87a-e6560781b096`
- time: 2026-08-27 11:36
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/684ad972-aa76-41a0-b87a-e6560781b096/684ad972-aa76-41a0-b87a-e6560781b096.jsonl`

---

## 用户

In /mnt/e/01block/01Block-new-Final and /mnt/g/02block_result, find how Kaplan-Meier strata figures are styled in other prognosis/survival projects (NOT sle_aki). Look at Blocks/27_KM/02block_km_strata.R usage in configs, compare with survival_dual or competing risk projects. Return: key config params (ylim, risk_table, labels, time axis), example output paths, and what differs from SLE config km_strata settings in config_sle_aki_inc_prog_batch.R.

## 助手

正在搜索 KM strata 在各预后/生存项目中的配置与用法，并与 SLE 配置对比。

[REDACTED]
[tool_call: UpdateCurrentStep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Shell]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Await]
[tool_call: Shell]
[tool_call: Shell]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: UpdateCurrentStep]

## 助手

## 调研结论：`km_strata` 样式（排除 sle_aki 对比基准外的其它项目）

核心实现均在 `/mnt/e/01block/01Block-new-Final/Blocks/27_KM/02block_km_strata.R`。样式参数读取顺序：`config$km_strata` → 回退 `config$km` → 代码默认值。

---

### 1. Block 层关键样式参数（所有项目共用逻辑）

| 参数 | 默认/行为 | 代码位置 |
|------|-----------|----------|
| **ylim** | 未设 → 不限制（0–100% 全幅） | `bl_cfg$ylim %||% km_cfg$ylim` |
| **risk_table** | `TRUE`（合并拼图时关闭） | 默认 `TRUE` |
| **risk_table_height** | `0.28` | 可覆盖 |
| **risk_table_y_text** | `FALSE` | SLE 显式 `TRUE` |
| **xlab / ylab** | `"Follow-up time (days)"` / `"Survival probability (%)"` | `fun="pct"` 时纵轴为百分比 |
| **time axis** | `auto_xlim`/`auto_break_time` 默认 `TRUE`；自动规则：span≤28→7天刻度，≤84→14，≤168→28 | `.kms02_resolve_time_axis()` |
| **fun** | `"pct"` | survminer 百分比生存曲线 |
| **图例标签** | `Q1 (N=…, E=…)` 格式，来自 `quartile_factor` / Cox 锁定分组 | runner 注入 `strata_defs` |
| **字体** | `Times New Roman`（`font_family` 可覆盖） | 全图强制 TNR |

---

### 2. 典型非 SLE 项目配置对比

#### A. `survival_dual_batch`（SAE / 缺血性卒中等双库预后）

**配置源：**
- `/mnt/e/01block/01Block-new-Final/configs/templates/config_survival_dual_batch.template.R`
- 项目覆盖：`/mnt/g/02block_result/18_SAE/prognosis_38902748/config_survival.R`
- `/mnt/g/02block_result/11_ischemic stroke/prognosis_38902748/config_survival.R`

```r
km_strata = list(
  time_var = "futime", event_var = "fustatus", event_value = 1,
  time_divisor = 1,
  auto_xlim = TRUE, auto_break_time = TRUE,   # 数据驱动横轴
  id_column = "subject_id",
  figure_number = 3L,
  figure_caption_template = "Kaplan-Meier curves of {index} {method} and mortality in {disease}",
  font_family = "Times New Roman",
  export_combined = FALSE
  # 无 ylim / 无 risk_table_* 覆盖 → 用 block 默认
)
```

**Runner 注入**（`R/survival_dual_batch_runner.R`）：`{index}_quartile` / `{index}_tertile`，`strata_defs` 用 `quartile_factor`/`tertile_factor`，标签 Q1–Q4 / T1–T3。

**样式特点：**
- 横轴：随数据自动延展（通常覆盖完整随访，非锁死 28 天）
- 纵轴：全幅 0–100%，**无 ylim 收紧**
- risk table：默认开启，高度 0.28，**无** `risk_table_y_text`
- 图号：**Figure 3**（各库 `Figure 3-eICU` / `Figure 3-MIMIC`）

#### B. `config_survival_sae.template.R`（早期单库 SAE 模板）

```r
config$km = list(xlim = c(0, 180), break_time_by = 14, ...)  # 全局 km 层
km_strata = list(
  single_filename_template = "KM Plot {strata}.pdf",  # 不占主文 Figure 编号
  font_family = "sans",
  strata_vars = c("RAR_quartile"),  # 手写 strata_defs
  # 无 auto_xlim 覆盖 → 默认 TRUE，km$xlim 实际被 auto 逻辑绕过
)
```

#### C. `config_hf_dual_clustering.template.R`（HF 聚类亚型）

```r
km_strata = list(
  strata_vars = c("Subphenotype"),  # 非四分位
  time_var = "survival_time_28d", event_var = "survival_28d",
  fun = "pct", risk_table = TRUE,
  export_combined = TRUE, combined_ncol = 1
)
```

#### D. 竞争风险（**不用** `km_strata`）

`/mnt/e/01block/01Block-new-Final/configs/templates/config_competing_risk_stroke_batch.template.R` 走 `competing_risk` + **CIF**（`cif_horizon = 28`），`Blocks/55_competing_risk_full/` 中无 `km_strata`/`ggsurvplot`。

#### E. IPW 卒中（相关但不同 block）

`config_ipw_diabetes_stroke_batch.template.R` → `ipw_weighted_km_pub`（非 `km_strata`）：
- `xlim = c(0,28)`, `break_time_by = 7`
- `ylim = c(0.28, 1.00)`（**概率 0–1**，非百分比）
- `risk_table_height = 0.18`, `risk_table_fontsize = 3.7`

---

### 3. 示例输出路径（`02block_result`）

**survival_dual — SAE BAR：**
```
/mnt/g/02block_result/18_SAE/prognosis_38902748/by_index/【success】BAR/eICU/step17_km_strata/Figures/Figure 3-eICU. Kaplan-Meier curves of BAR quartile and mortality in SAE.pdf
/mnt/g/02block_result/18_SAE/prognosis_38902748/by_index/【success】BAR/MIMIC/step17_km_strata/Figures/Figure 3-MIMIC. Kaplan-Meier curves of BAR quartile and mortality in SAE.pdf
/mnt/g/02block_result/18_SAE/prognosis_38902748/by_index/【success】BAR/Figures/Figure 3. Kaplan-Meier curves of BAR quartile and mortality in SAE.pdf  # 双库拼图
```

**survival_dual — 缺血性卒中 ACAG：**
```
/mnt/g/02block_result/11_ischemic stroke/prognosis_38902748/by_index/【success】ACAG/eICU/step17_km_strata/Figures/Figure 3-eICU. Kaplan-Meier curves of ACAG quartile and mortality in ischemic stroke.pdf
/mnt/g/02block_result/11_ischemic stroke/prognosis_38902748/by_index/【success】ACAG/MIMIC/step17_km_strata/Figures/Figure 3-MIMIC. Kaplan-Meier curves of ACAG quartile and mortality in ischemic stroke.pdf
```

**通用路径模式：**
- Step 级：`by_index/<INDEX>/<db>/step17_km_strata/Figures/Figure <N>-<db>. …pdf`
- 指标汇总：`by_index/<INDEX>/Figures/` 或 `Figures/pdf/`
- 未占主文编号时：`KM Plot {strata}.pdf`（SAE 旧模板）

---

### 4. 与 SLE 配置的差异（`config_sle_aki_inc_prog_batch.R`）

实际文件：`/mnt/g/02block_result/29_SLE/inincidence_prognosis_39003396_42304330/config_sle_aki_inc_prog_batch.R`  
引擎模板：`/mnt/e/01block/01Block-new-Final/configs/templates/config_sle_aki_inc_prog_batch.template.R`

| 维度 | survival_dual（SAE/卒中） | SLE (`km_strata`) |
|------|---------------------------|-------------------|
| **横轴** | `auto_xlim=TRUE`，随数据延展 | **固定** `xlim=c(0,28)`, `break_time_by=7`, `auto_xlim/break=FALSE` |
| **纵轴 ylim** | 未设（0–100% 全幅） | **`c(50, 100)`** 收紧下半空白 |
| **risk_table** | 默认 TRUE, height=0.28, y_text=FALSE | TRUE, **height=0.25**, **`risk_table_y_text=TRUE`** |
| **图号** | Figure **3** | 配置 **Figure 5**（`km_binary` 为 S3）；磁盘有多轮重跑残留（Figure 3/5/6 并存） |
| **标题模板** | `…mortality in {disease}` | `…**28-day mortality** in {disease}` |
| **id_column** | `subject_id` | **`ID`** |
| **dual_db** | `TRUE`（双库） | **`FALSE`**（仅 MIMIC） |
| **strata 分支** | quartile/tertile | 额外 **`extend_binary` / `degrade_*`**（`ip_two_stage_patch_km_strata_for_index`） |
| **发表 profile** | 无 | **`pub_figure$profile = "mimic_inc_prog_sle_aki"`** → KM 叠加文献版 theme |
| **km_binary** | `auto_xlim=TRUE` | 同样锁死 **0–28 天 / 7 天刻度** |

**SLE 示例输出：**
```
/mnt/g/02block_result/29_SLE/.../by_index/【success】RAR/Figures/pdf/Figure 5-MIMIC. Kaplan-Meier curves of RAR quartile and 28-day mortality in SLE.pdf
/mnt/g/02block_result/29_SLE/.../by_index/【success】RAR/step35_km_strata/Figures/Figure 3-MIMIC. Kaplan-Meier curves of RAR quartile and 28-day mortality in SLE.pdf
```

---

### 5. 要点摘要

1. **survival_dual 标准样式**：自动横轴 + 全幅纵轴 + 默认 risk table；图号 Figure 3；双库各出一张 + 可选拼图。
2. **SLE 是特例**：28 天 landmark 窗口、ylim 50–100%、risk table 更紧凑且显示 Y 轴文字、专用 `pub_figure` profile、单库、图号体系与双库预后不同。
3. **竞争风险不走 `km_strata`**，无法用该 block 的 config 对标；若要对齐 28 天 KM 观感，更接近 SLE/IPW 的固定 `xlim`/`ylim` 写法，而非 survival_dual 的 `auto_xlim=TRUE`。

[REDACTED]

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

## 调研结果摘要

已在引擎与 `/mnt/g/02block_result` 中对比了 `Blocks/27_KM/02block_km_strata.R` 在各预后项目中的用法（SAE、缺血性卒中等 **survival_dual** 套路），并与 SLE 配置做了对照。

**典型 survival_dual 样式（SAE/卒中）：**
- 横轴：`auto_xlim=TRUE`，随数据自动延展
- 纵轴：不设 `ylim`（0–100% 全幅）
- risk table：默认开启（height=0.28，无 Y 轴文字）
- 图号：**Figure 3**（双库各一张）
- 示例：`.../step17_km_strata/Figures/Figure 3-MIMIC. Kaplan-Meier curves of BAR quartile and mortality in SAE.pdf`

**SLE 明显不同：**
- 固定 **0–28 天** 横轴（`break_time_by=7`）
- **`ylim = c(50, 100)`** 收紧纵轴
- `risk_table_height=0.25`、`risk_table_y_text=TRUE`
- 图号 **Figure 5**（quartile），标题含 **28-day mortality**
- 单库 MIMIC + 专用 `pub_figure$profile = "mimic_inc_prog_sle_aki"`

**竞争风险**不走 `km_strata`，而是用 CIF 块，无法直接对标。

如需把 SLE 的 KM 样式改回 survival_dual 默认（自动横轴、全幅纵轴），或反过来让其它项目对齐 SLE 的 28 天 landmark 样式，可以说一下目标项目，我可以直接改对应 config。

[REDACTED]

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

[REDACTED]
[tool_call: Read]

## 助手

## KM 图文件扫描结果

对 `/mnt/g/02block_result` 做了 `*KM*` 文件名扫描（pdf/tiff/png，取前 40 条）。匹配较宽，主要命中两类，**不是** survival_dual 的 `km_strata` 四分位 KM：

1. **BKMR 环境课题**（DKD、骨质疏松等）：`Figure_BKMR_*.pdf`，来自 `step20/21_bkmr_analysis`
2. **轨迹预后**（HF、缺血性卒中）：`Figure KM TrajectoryClass <INDEX>.pdf`，来自 `step15_trajectory_km_class`

**survival_dual 标准 KM**（`Figure 3-*. Kaplan-Meier curves of ... quartile ...`）需用更精确模式，例如：

```bash
find /mnt/g/02block_result -iname "*Kaplan-Meier*" -name "*.pdf" | head -20
```

上一轮已定位到 SAE、缺血性卒中、`km_strata` step 目录下的典型路径。若要我对某个病种或指标做定向清单，直接说项目名即可。

[REDACTED]
