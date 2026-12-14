# In mnte01block01Block-new-Final, find engine-level code for

- composer_id: `1f0a4d88-bf66-4cf1-84b0-5a90a5f64514`
- time: 2026-10-21 17:21
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/1f0a4d88-bf66-4cf1-84b0-5a90a5f64514/1f0a4d88-bf66-4cf1-84b0-5a90a5f64514.jsonl`

---

## 用户

In /mnt/e/01block/01Block-new-Final, find engine-level code for:
1) incidence dual-batch summary_results / remirror / finalize that aggregates Tables+Figures from by_index success dirs
2) flowchart/attrition Fig1 styling (especially dual-panel NHANES)
3) sensitivity complete-case (SA_complete_case / unimputed) aggregation into summary tables
4) Methods md + software versions txt writers for incidence dual-batch

Search paths: R/, run/incidence/, run/pub/, Blocks/ related to attrition, flowchart, incidence_batch_finalize, remirror_index_pub_outputs, methods, software_versions.

Also check if /mnt/g/02block_result or /mnt/*/02block_result exists for:
- 22_depression/incidence_38341157/by_index/
- 40_Cataract/ml_40395549/by_index/

Return: key file paths, function names, how to invoke CLI, what Cataract TyG_WWI Fig1 looks like (file path), what Periodontitis success dir currently contains (top-level + Tables/Figures/sensitivity), and gaps vs user request (summary_results, Fig1 style, SA in summary, methods md, software versions). Thoroughness: very thorough.

## 助手

正在搜索引擎级 incidence dual-batch 相关代码与结果目录。

[REDACTED]
[tool_call: UpdateCurrentStep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Glob]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: UpdateCurrentStep]

## 助手

## 1) Incidence dual-batch：`summary_result` / remirror / finalize

### 核心文件与函数

| 路径 | 函数 / 作用 |
|------|-------------|
| `/mnt/e/01block/01Block-new-Final/R/incidence_dual_batch_runner.R` | **`incidence_batch_finalize_index_outputs`**：指标收尾主入口（Tables 聚合、S 表重排、Fig 拼图、software、summary_result、pub QC） |
| 同上 | **`incidence_batch_finalize_index_figures`**：`dual_db_combine_paired_figures` → **`incidence_batch_ensure_real_figure1`** → **`export_pub_figures`** / **`pub_figure_ensure_formats`** |
| 同上 | **`incidence_batch_finalize_summary_result`** → 加载并调用 `incidence_finalize_summary_result` |
| 同上 | **`incidence_batch_write_software_versions`** → **`pub_write_software_versions`** |
| 同上 | **`incidence_batch_mirror_index_aggregate_from_ctx`**：局部续跑后刷新指标根 Tables/Figures |
| 同上 | **`incidence_batch_ensure_index_root_tables`**：`mirror_aggregate=FALSE` 时把分库 xlsx 提到指标根 |
| `/mnt/e/01block/01Block-new-Final/R/dual_db_harmonize.R` | **`mirror_dual_db_aggregate`**：从各库槽 `Tables/`、`Figures/` 拷到指标根（过滤 tex/csv/ROC 等） |
| `/mnt/e/01block/01Block-new-Final/R/dual_db_combine_figures.R` | **`dual_db_combine_paired_figures`**：分库 PDF → A\|B 拼图 |
| `/mnt/e/01block/01Block-new-Final/R/incidence_summary_result.R` | **`incidence_finalize_summary_result`**：`by_index/【success】*` → **`project/summary_result/`**（Tables/Figures 四目录 + Methods + 修剪） |
| `/mnt/e/01block/01Block-new-Final/run/incidence/run_incidence_dual_batch_worker.R` | worker 成功时调用 **`incidence_batch_finalize_index_outputs`** |
| `/mnt/e/01block/01Block-new-Final/run/ml/run_ml_dual_batch_worker.R` | ML dual-batch **复用同一 finalize** |
| `/mnt/e/01block/01Block-new-Final/run/incidence/remirror_index_pub_outputs.R` | 仅重镜像 Figures（可选 **`--protect-tables`**） |

### `incidence_batch_finalize_index_outputs` 流程（`mirror_aggregate=TRUE`）

1. 各库 **`incidence_batch_sync_db_pub_outputs`**
2. **`mirror_dual_db_aggregate`**
3. **`incidence_batch_curate_index_pub_outputs`** / **`incidence_batch_realign_dual_supp_tables`** 等
4. **`incidence_batch_finalize_index_figures`**
5. **`incidence_batch_write_software_versions`**（指标根 + 可选课题根）
6. **`incidence_batch_finalize_summary_result`**
7. **`pub_qc_run_after_project`**

`mirror_aggregate=FALSE` 时仍会做：指标根 Tables 汇总、四目录图、software、**summary_result**、**code 包**（`on.exit`）。

### CLI 调用

**批量主入口**

```bash
MEDICAL_BLOCKS_ROOT=/mnt/e/01block/01Block-new-Final \
Rscript /mnt/e/01block/01Block-new-Final/run/incidence/run_incidence_dual_batch.R \
  --config /path/to/config_incidence_dual_batch.R \
  [--workers auto|N] [--shared-only] [--only-index IX] [--sensitivity-only] \
  [--only-scenario SA_complete_case] [--from mediation --to sensitivity]
```

**仅重拼图 / 刷新 Fig（单库 worker 后只剩一侧时常用）**

```bash
MEDICAL_BLOCKS_ROOT=/mnt/e/01block/01Block-new-Final \
INCIDENCE_BATCH_ROOT=/path/to/study \
Rscript /mnt/e/01block/01Block-new-Final/run/incidence/remirror_index_pub_outputs.R \
  --config /path/to/config.R --index TyG_WWI \
  [--dbs nhanes,charls] [--protect-tables|--no-protect-tables]
```

**summary_result 单独收口**：`run/incidence/` 下**没有**独立 CLI；需在 R 里：

```r
source("/mnt/e/01block/01Block-new-Final/R/incidence_summary_result.R")
incidence_finalize_summary_result(
  project_root = "/mnt/g/02block_result/22_depression/incidence_38341157",
  config = NULL,  # 或 source config
  index = "Periodontitis",  # NULL = 全部 success
  include_sa_complete_case = TRUE
)
```

（或在指标 finalize 已跑过的前提下重跑 worker/finalize。IPW 有专用脚本：`run/ipw_pe_alteplase/finalize_summary_result.R`。）

**发表 QC**

```bash
Rscript /mnt/e/01block/01Block-new-Final/run/pub/run_pub_qc_after_project.R \
  --project /mnt/g/02block_result/<课题根>
```

文档：`/mnt/e/01block/01Block-new-Final/run/pub/README.md`。

---

## 2) Flowchart / attrition Fig1（含 NHANES 双栏）

| 路径 | 作用 |
|------|------|
| `/mnt/e/01block/01Block-new-Final/Blocks/00_attrition/01block_attrition_flowchart.R` | Block **`attrition_flowchart`**：分库 CSV + 单库 PDF |
| `/mnt/e/01block/01Block-new-Final/R/attrition_log.R` | **`attrition_record`** / **`attrition_record_survey_weight_step`**（NHANES 权重步）；**`attrition_draw_pdf`**；**`attrition_draw_dual_panel_pdf`**（两页横拼 + **`footnotes_by_db`**）；**`attrition_draw_pv2_pdf`**（发病 pv2 版式，优先于 dual_panel）；**`attrition_finalize_rows`** |
| `/mnt/e/01block/01Block-new-Final/R/incidence_dual_batch_runner.R` | **`incidence_batch_write_dual_flowchart_from_db_attrition`**：读各库 `Flowchart_attrition*.csv` → 写 `Flowchart_attrition_<ix>_dual.csv` + **`Figure 1. Flowchart.pdf`**；NHANES 权重 **`footnotes_by_db`** |
| 同上 | **`incidence_batch_ensure_real_figure1`**：双库发病/ML 强制双栏；预后走 **`survival_batch_write_index_flowcharts`** |

双库发病逻辑：先 **`attrition_draw_pv2_pdf`**（`config$attrition$pv2`），失败则 **`attrition_draw_dual_panel_pdf`**（`pub_figure_combine_ab_pdfs` 或 `pdftools::pdf_combine`）。**`light_fin`（敏感性轻量）会跳过 Fig1 保障**。

---

## 3) 敏感性 `SA_complete_case` / unimputed → summary

| 路径 | 函数 |
|------|------|
| `/mnt/e/01block/01Block-new-Final/R/incidence_sensitivity_suite.R` | **`incidence_sensitivity_suite_enabled`**；**`incidence_sensitivity_is_complete_case`**；**`incidence_sensitivity_pass`**；complete_case 需 **`sensitivity_suite$complete_case = TRUE`** |
| `/mnt/e/01block/01Block-new-Final/R/incidence_summary_result.R` | **`incidence_summary_sa_complete_case_dirs`**（`sensitivity/【success】SA_complete_case` 或旧 `SA_unimputed_cc`）；**`incidence_promote_sig_complete_case`**（Model2 P&lt;0.05 双库门槛才在指标根 Tables 写 `Complete-case …`）；**`incidence_finalize_summary_result`** 只把**已晋升**的 Complete-case 表并入 **`summary_result/Tables`** |
| Worker | `config$incidence_batch$.sensitivity_light` / **`--only-scenario SA_complete_case`**（`run_incidence_dual_batch.R`） |

**不会**把整个 `sensitivity/【success】SA_*` 目录批量拷进 `summary_result`；其它 SA 场景（年龄、去糖尿病等）仍留在指标下 `sensitivity/`。

---

## 4) Methods md + 软件版本

| 路径 | 函数 / 产出 |
|------|-------------|
| `/mnt/e/01block/01Block-new-Final/R/pub_software_versions.R` | **`pub_collect_software_versions`**；**`pub_write_software_versions`** → `Methods_software_versions.txt`（指标根 + 可选课题根）；**`pub_write_methods_software_section`**；**`pub_default_methods_lines`** |
| `/mnt/e/01block/01Block-new-Final/R/incidence_summary_result.R` | 写 **`summary_result/Methods_statistical_analysis.md`**，Software 节 append 后删除临时 **`Methods_software_section.md`** |
| `/mnt/e/01block/01Block-new-Final/R/incidence_dual_batch_runner.R` | finalize 时在**指标根**也调 **`incidence_batch_write_software_versions`** |
| `/mnt/e/01block/01Block-new-Final/R/pub_delivery_prune.R` | **`pub_prune_delivery_root`**：交付白名单 |
| ML 文献终稿（不同路径） | `/mnt/e/01block/01Block-new-Final/R/ml_literature_pub_finalize.R` → **`ml_lit_write_methods`**；CLI `run/ml/finalize_ml_literature_publication.R` |

开关：`config$pub$summary_result`（默认 TRUE）、`config$pub$include_sa_complete_case`（默认 TRUE）、`config$software_versions$extra_pkgs`。

---

## `/mnt/g/02block_result` 核查

- **`/mnt/g/02block_result` 存在**（`/mnt/*/02block_result` 目前即此挂载）。
- **`/mnt/g/02block_result/22_depression/incidence_38341157/by_index/`**：仅 **`【success】Periodontitis`**（单库 NHANES 发病，非 dual-batch 双库）。
- **`/mnt/g/02block_result/40_Cataract/ml_40395549/by_index/`**：多个 ML success（含 **`【success】TyG_WWI`** 等）；**无** Periodontitis 条目。

### Cataract `TyG_WWI` Fig1

- **PDF**：`/mnt/g/02block_result/40_Cataract/ml_40395549/by_index/【success】TyG_WWI/Figures/pdf/Figure 1. Flowchart.pdf`
- **说明 md**：同目录 `Figures/image_information/Figure 1. Flowchart.md`  
  - **CONSORT 式 NHANES | CHARLS 左右拼图**；NHANES 含 **Eligible survey-weighted cohort**（n 5091，排除 482）；CHARLS 无权重步；底部分叉 Cataract / Non-Cataract；Age≥45 等逐步 n 与 md 一致。

### Periodontitis success 目录现状

**根**：`/mnt/g/02block_result/22_depression/incidence_38341157/by_index/【success】Periodontitis/`

| 顶层 | 内容 |
|------|------|
| `Tables/` | 21 项：Table 1/2、S1–S12、Flowchart CSV、grade OR 等（**无** `Complete-case` 晋升表） |
| `Figures/` | 四目录 + 根级 `Figure 1. Flowchart.pdf`；**单库 NHANES**（md 写明「是否拼图: 否」） |
| `NHANES/` | step 树 + 分库 Tables/Figures |
| `sensitivity/` | 8 场景：`【success】SA_complete_case`、`SA_age_*`、`SA_no_*` 等；**failed** `SA_no_Antihypertensive_agents` |
| 其它 | `code/`、`_batch_status.json`、`_index_summary.csv`、`mediation_*`、`image_information/`（根级） |

**Figures/pdf**：Fig1 纳排；Fig2 敏感性 moderate-severe；Fig3 亚组；S1–S3 等。

**`SA_complete_case`**：`NHANES/Tables` 与根下 `Tables` 均有 `Table S12/S13 … SA-complete_case`；**未**晋升到指标主 Tables 的 `Complete-case …` 命名（summary 引擎不会收这些原件，除非 **`incidence_promote_sig_complete_case`** 通过）。

**课题根** `/mnt/g/02block_result/22_depression/incidence_38341157/`：**无** `summary_result/`、**无** `Methods_statistical_analysis.md`、**无** `Methods_software_versions.txt`。  
Cataract 课题根与 `TyG_WWI` 指标根同样**无**上述 Methods / summary_result 文件。

---

## 与用户诉求的差距（引擎 vs 磁盘）

| 诉求 | 引擎 | 两课题磁盘现状 |
|------|------|----------------|
| **summary_result 聚合 success** | 有，`incidence_finalize_summary_result` + finalize 挂点 | **未生成**（需 finalize 或手动 R 调用） |
| **Fig1 双栏 NHANES 样式** | 有，dual flowchart + 权重脚注 | TyG_WWI **已有**双栏；Periodontitis **单库**，符合 KNHANES/NHANES-only |
| **SA_complete_case 进 summary 表** | 仅 **显著** complete case **晋升**后进 summary Tables | Periodontitis 有 SA 目录与 S12/S13，**未晋升**、**无 summary_result** |
| **Methods md + software txt** | 指标 finalize + summary_result 双写 | **两项目均未落盘**（旧跑或未走完整 finalize） |
| **remirror CLI** | `remirror_index_pub_outputs.R` | 可针对 Cataract 双库指标使用 |
| **incidence 专用 summary CLI** | **缺**（仅 IPW/ML 文献有类似脚本） | 需 R 一行或重跑 worker finalize |

**ML vs 发病**：Cataract 走 **`run_ml_dual_batch_worker.R`**，finalize 链路与发病相同（含 summary_result 挂点），但 **`pub_default_methods_lines`** 偏发病 logistic 表述；ML 定稿更常走 **`finalize_ml_literature_publication.R`** / `ml_lit_write_methods`。

如需把 depression Periodontitis 或 Cataract 补全 `summary_result` + Methods，最短路径是：对课题根执行 **`incidence_finalize_summary_result(...)`**（并确认 config 与 `include_sa_complete_case`），或重跑对应指标的 **`incidence_batch_finalize_index_outputs`**（需有效 config 与 `mirror_aggregate` 设置）。

[REDACTED]
