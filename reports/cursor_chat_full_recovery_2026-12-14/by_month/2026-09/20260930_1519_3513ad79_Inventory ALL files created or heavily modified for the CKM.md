# Inventory ALL files created or heavily modified for the CKM

- composer_id: `3513ad79-3455-442a-91f3-d123faa2d23f`
- time: 2026-09-30 15:19
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/3513ad79-3455-442a-91f3-d123faa2d23f/3513ad79-3455-442a-91f3-d123faa2d23f.jsonl`

---

## 用户

Inventory ALL files created or heavily modified for the CKM cum-eGDR / Wang 2026 / Blocks76 work in this conversation era. Goal: plan consolidation for cross-project reuse.

Search under:
- /mnt/e/01block/01Block-new-Final/Blocks/76_cum_egdr_kmeans_ckm_full/
- /mnt/e/01block/01Block-new-Final/R/literature_ckm_cum_egdr.R
- /mnt/e/01block/01Block-new-Final/run/cum_egdr_kmeans_ckm/
- /mnt/e/01block/01Block-new-Final/configs/ (templates, feature priority, study configs for CKM)
- /mnt/e/01block/01Block-new-Final/reports/pub_qc_ckm*
- /mnt/e/01block/01Block-new-Final/tmp* related to ckm/egdr
- /mnt/g/02block_result/46_CKM/累计暴露聚类_41654871/ (scripts/ only if any; ignore huge data)
- .cursor/rules or skills mentions

For each file: path, ~lines, role (engine reusable / project config / one-off rebuild / junk), last mtime if easy.

Also list which rebuild_*.R scripts duplicate each other (rebuild_pub_tables_fig2.R, rebuild_figures_match_paper.R, rebuild_summary_publication.R).

Return a structured inventory table. DO NOT move files yet — inventory only.

## 助手

先盘点 CKM cum-eGDR / Blocks76 相关文件，只做清单、不移动。
[tool_call: UpdateCurrentStep]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Glob]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: GetDynamicTools]
[tool_call: Shell]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Shell]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: UpdateCurrentStep]

## 助手

## CKM cum-eGDR / Wang 2026 / Blocks76 清单（仅盘点，未移动）

**结论：** 可复用引擎核心是 `Blocks/76_*`（11 块，偏薄）+ `R/literature_ckm_cum_egdr.R`；发表层重量在 3 个 `rebuild_*.R`（~2600 行，高度重叠）。G 盘无 `scripts/`。`.cursor/rules|skills` **无** CKM 专条。

---

### A. 引擎可复用（Blocks + R）

| Path | ~lines | Role | mtime (Sep 30) |
|------|-------:|------|----------------|
| `/mnt/e/01block/01Block-new-Final/Blocks/76_cum_egdr_kmeans_ckm_full/00block_ckm_attrition_flowchart.R` | 124 | engine：纳排流程图 | 12:04 |
| `…/01block_ckm_stroke_data_ingest.R` | 28 | engine：4d 宽表入库 | 11:55 |
| `…/02block_cum_exposure_build.R` | 39 | engine：两波累积暴露 | 11:55 |
| `…/03block_kmeans_elbow_bivar.R` | 61 | engine：2D k-means + elbow + Class 锚定 | 11:55 |
| `…/04block_kmeans_trajectory_panels.R` | 56 | engine：轨迹/分布面板（流水线版） | 11:55 |
| `…/04b_block_table1_by_class_ckm.R` | 127 | engine：按 Class Table1 | 12:08 |
| `…/05block_logistic_cum_index_bundle.R` | 83 | engine：Class/连续/三分位 logistic 捆 | 12:05 |
| `…/06block_rcs_ckm_strata_panels.R` | 80 | engine：CKM 分层 RCS | 12:12 |
| `…/07block_sensitivity_cox_mice_bundle.R` | 258 | engine：Cox/MICE 敏感性（本套最重块） | 12:12 |
| `…/08block_table3_class_subgroup_forests.R` | 157 | engine：Table3 亚组森林 | 12:04 |
| `…/09block_ckm_pub_finalize.R` | 91 | engine：每指标 `summary_results` 收口 | 13:21 |
| `/mnt/e/01block/01Block-new-Final/R/literature_ckm_cum_egdr.R` | 271 | engine helper：列对齐 / eGDR 重算 / kmeans / OR·HR / Age_Group | 12:03 |
| `/mnt/e/01block/01Block-new-Final/R/pipeline_runner.R` | *(改注册)* | engine：挂载 11 个 `76_*` block 名 | 14:26 |
| `/mnt/e/01block/01Block-new-Final/docs/Blocks_catalog.md` | *(AUTO 段)* | catalog 同步产物，非业务逻辑 | 14:27 |

---

### B. 项目配置 / 入口

| Path | ~lines | Role | mtime |
|------|-------:|------|-------|
| `/mnt/e/01block/01Block-new-Final/configs/templates/config_cum_egdr_kmeans_ckm_batch.template.R` | 198 | project template（发病地基 + cum-eGDR 后缀） | 12:08 |
| `/mnt/g/02block_result/46_CKM/累计暴露聚类_41654871/configs/config_cum_egdr_kmeans_ckm_batch.R` | 38 | project config（source 模板 + Windows 盘符纠偏） | 12:05 |
| `/mnt/e/01block/01Block-new-Final/run/cum_egdr_kmeans_ckm/run_cum_egdr_kmeans_ckm_batch.R` | 57 | batch 入口（`--shared-only` / workers） | 11:57 |
| `/mnt/e/01block/01Block-new-Final/run/feishu/run_feishu_mark_cum_egdr_kmeans_ckm.R` | 76 | 飞书标记（课题入口） | 11:57 |
| `/mnt/g/02block_result/46_CKM/累计暴露聚类_41654871/README_看这里_发表汇总.md` | 14 | 项目说明短文 | 13:21 |

**未发现：** `configs/tst_feature_priority/*ckm*`（非 TST 课题，预期无）；引擎 `configs/` 下无其它 CKM study config。

**顺带：** `configs/indices/composite_index_vars.R` 仅有既有 `eGDR` 公式条目，非本轮新建。

---

### C. One-off 发表重导（重叠重灾区）

| Path | ~lines | Role | mtime |
|------|-------:|------|-------|
| `run/cum_egdr_kmeans_ckm/rebuild_pub_tables_fig2.R` | **1181** | **现行主表脚本**：T1/T2/T3/S1–S4 + Fig2 合并重画 + junk 清理 | **14:52**（最新） |
| `run/cum_egdr_kmeans_ckm/rebuild_figures_match_paper.R` | **819** | **现行主图脚本**：Fig1 / Fig2 合并 / Fig3 / FigS1–S3 | **14:51** |
| `run/cum_egdr_kmeans_ckm/rebuild_summary_publication.R` | **605** | **旧全量重导**：表+图一体；Class 标签与现行文献映射不一致；路径偏 Windows 硬编码 | 13:21 |
| `tmp/rebuild_ckm_sci_tables_only.R` | 207 | junk/one-off：只刷表，写到**项目根** `summary_results/Tables`（旧路径） | 13:14 |
| `tmp/repair_ckm_rcs_fig.R` | 35 | junk/one-off：单修 RCS 图 | 12:10 |

**G 盘 `…/累计暴露聚类_41654871/scripts/`：** 不存在（无 scripts 目录、无 `*.R`）。

---

### D. 报告 / 决策树 / 对抗阅读（文档，非引擎）

| Path | ~lines | Role | mtime |
|------|-------:|------|-------|
| `reports/pub_qc_ckm_cum_egdr_wang2026.md` | 35 | pub QC 主报告 | 14:52 |
| `reports/pub_qc_ckm_cum_egdr_wang2026_gap.md` | 37 | pub QC gap | 14:51 |
| `reports/pub_qc_2026-09-30_ckm_cum_egdr.md` | 59 | 较早 QC / 过程记录 | 12:14 |
| `reports/ckm_stroke_composite_index_pool.md` | 59 | 指标池门控记录 | 11:36 |
| `reports/disease_age_cutoff_ckm_stroke_charls.md` | 28 | 年龄切点依据 | 11:36 |
| `Decisiontree/decision_tree_cum_egdr_kmeans_ckm.md` | 155 | 地基决策树 | 12:14 |
| `adversarial_lit_reading/chunks/paper_022_2026_wang_ckm_cum_egdr_stroke.md` | *(大)* | PDF 切块 | 10:55 |
| `adversarial_lit_reading/chunks/paper_022_supp_MOESM1.md` | — | 补充材料切块 | — |
| `adversarial_lit_reading/papers/CKM累积eGDR卒中_Wang2026.pdf` (+ `_supp.docx`) | — | 原文/补充 | — |
| `adversarial_lit_reading/rounds/{A,B}_*paper_022_Q1–Q8*` + `labels/paper_022_Q*.jsonl` | ~40 文件 | Q1–Q8 对抗产物 | — |

---

### E. `.cursor/rules` / skills

| 范围 | 结果 |
|------|------|
| `.cursor/rules` 含 `cum_egdr` / `ckm_cum` / `76_cum_egdr` / Wang2026 | **无匹配** |
| `.cursor/skills` 同上 | **无匹配** |
| 仅通用铁律间接适用（`pub_figure_*`、`pub_digits`、地基 skill 等） | 非 CKM 专条 |

---

## 三脚本重复关系（consolidation 关键）

| 产物 | `rebuild_summary_publication` (旧) | `rebuild_pub_tables_fig2` (新) | `rebuild_figures_match_paper` (新) |
|------|:---:|:---:|:---:|
| Table 1/2/3/S1–S4 | ✅ | ✅ **应保留** | — |
| Fig2（A/B/C） | ✅ 分文件 A/B/C | ✅ **合并+hull B**（与 figures 重叠） | ✅ **合并** |
| Fig1 / Fig3 / FigS1–S3 | ✅ | —（仅 Fig2） | ✅ **应保留** |
| Class 映射 / OR·HR helpers | 本地拷贝（且标签与文献映射不同） | 本地拷贝 | 本地拷贝 |
| 落盘根 | `by_index/【success】eGDR/summary_results` | 同左 | 同左 |

**重复判定：**
1. **`rebuild_summary_publication.R` ≈ 被后两者整体取代**（旧版全量；Class 命名还错位）→ consolidation 候选删除/归档。
2. **`rebuild_pub_tables_fig2` ∩ `rebuild_figures_match_paper` 在 Fig2** 双写（同 stem `Figure 2. eGDR change patterns`）→ 应只留一处（建议 figures 管全部图，tables 只管表）。
3. **`tmp/rebuild_ckm_sci_tables_only.R` ∩ 表逻辑** 与上两者重复，且写错目录 → junk。
4. **三处 `.class_map` + 回归 helper** 应下沉到 `literature_ckm_cum_egdr.R`（或新 `R/ckm_pub_rebuild.R`），避免再分叉。

---

## 复用分层建议（不动文件，仅规划）

| 层 | 保留进跨项目套路 | 课题私有 / 归档 |
|----|------------------|-----------------|
| Blocks 02–05, 07 + literature helpers | **高**：累积暴露 × k-means × Class 锚定可泛化到其它 CHARLS 两波指标 | 01 ingest / 00 attrition 绑死 Wang 列名 |
| config template + batch runner | 模板可留；G 盘 config 课题私有 | — |
| 3× rebuild_* | 抽公共「文献版式发表」引擎后，保留 1 表入口 + 1 图入口 | `rebuild_summary_publication` + `tmp/*` |
| reports / adversarial / Decisiontree | 不进引擎 | 课题/训练资产 |

**规模粗算：** Blocks76 ≈ 1.1k 行；literature ≈ 0.3k；rebuild 三件套 ≈ 2.6k；tmp ≈ 0.2k。发表层是引擎的 ~2×，是 consolidation 优先砍点。

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

CKM / Blocks76 盘点已完成（先前卡住的全盘 `find` 已中止，改用定向统计收齐）。

**要点：** 引擎可复用是 `Blocks/76_*`（11 块）+ `R/literature_ckm_cum_egdr.R`；发表重量在三个 `rebuild_*.R`（约 2600 行，表/图/Fig2 重叠）；`rebuild_summary_publication.R` 与 `tmp/*` 偏旧版；G 盘无 `scripts/`；`.cursor` 无 CKM 专条。文件未移动。
