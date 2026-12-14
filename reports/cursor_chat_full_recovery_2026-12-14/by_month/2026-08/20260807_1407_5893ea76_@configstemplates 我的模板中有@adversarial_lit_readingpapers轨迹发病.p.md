# @configstemplates 我的模板中有@adversarial_lit_readingpapers轨迹发病.p

- composer_id: `5893ea76-3fb9-4a6d-9259-f64c5a10327f`
- time: 2026-08-07 14:07
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/5893ea76-3fb9-4a6d-9259-f64c5a10327f/5893ea76-3fb9-4a6d-9259-f64c5a10327f.jsonl`

---

## 用户

@configs/templates 我的模板中有@adversarial_lit_reading/papers/轨迹发病.pdf这个的模板吗，对应的block有吗，我做过测试吗

## 助手

我来查 `configs/templates`、对应 block，以及是否做过与 `轨迹发病.pdf` 相关的测试。
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Read]

## 助手

[tool_call: Glob]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Shell]

## 助手

[tool_call: Read]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]

## 助手

[tool_call: Shell]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

**有。** `轨迹发病.pdf` 对应整套「轨迹发病 · AKI / LCMM」套路，但本仓库里**几乎看不到可复现的跑通痕迹**。

## 1. 论文 ↔ 模板

| 项 | 状态 |
|---|---|
| PDF | `adversarial_lit_reading/papers/轨迹发病.pdf`（index 为 **paper_019**，Takkavatakarn *Critical Care* 2024;28:156） |
| 当前模板 | `configs/templates/config_trajectory_incidence_aki_batch.template.R` |
| 归档完整配置 | `configs/_archive/config_trajectory_incidence_aki.R`（含数据/轨迹参数） |
| 决策树 | `Decisiontree/decision_tree_trajectory_incidence_aki.md` |
| 入口 | `run/trajectory_incidence/run_trajectory_incidence_aki_batch.R`（批量） |
| 飞书编号 | **B08** |

对照见 `configs/README.md` 中「轨迹发病 · AKI」一行。

注意：

- **templates 里只有 batch 模板**，没有单独的 `config_trajectory_incidence_aki.template.R`。
- 单库入口 `run_trajectory_incidence_aki.R` 仍写死要读上述单库 template → **路径已对不上**，实际参数在 archive。
- batch 模板会 `source("configs/_archive/config_trajectory_incidence_aki.R")`。

## 2. 对应 Blocks：有

目录：`Blocks/52_trajectory_incidence/`（8 个 block，已挂到 `pipeline_runner.R`）：

| register_block | 文件 |
|---|---|
| `trajectory_creatinine_pct` | `00block_...` |
| `trajectory_wide_to_long` | `01block_...` |
| `trajectory_lcmm_fit` | `02block_...` |
| `trajectory_outcome_models` | `03block_...` |
| `trajectory_prepare_wide_rdata` | `04block_...` |
| `trajectory_lcmm_mpcmp_plot` | `05block_...` |
| `trajectory_lcmm_external_validate` | `06block_...` |
| `trajectory_outcome_adjusted` | `07block_...` |

归档 config 里的全链路大致是：

`data_clean` → `imputation` → 肌酐% → 宽转长 → LCMM → MPCMP 图 → 外验 → 结局模型 → 调整模型。

Batch 默认 worker 只跑：`trajectory_wide_to_long` / `trajectory_lcmm_fit` / `trajectory_outcome_models`。

## 3. 做过测试吗？

**代码/流程层面：规划过 smoke 验收；本机仓库几乎没有实测产物。**

能说明“做过/要做 smoke”的证据：

- 配置指向 smoke 数据：`Data/smoke/D01_trajectory_incidence_aki.RData`（对象 `TrajectoryAKI`）
- 被纳入四文献并行：`run/study/run_four_literature_studies_parallel_batch.R`（含 B08）
- 飞书完工脚本写明验收：`4/4 smoke PASS` 且含 LCMM BIC+MPCMP+外验（`run/feishu/run_feishu_mark_four_literature_pipelines_done.R`）

本仓库现状却是：

| 检查项 | 结果 |
|---|---|
| `Data/smoke/` | **空**（无 `D01_trajectory_incidence_aki.RData`） |
| `Output/Trajectory_Incidence_*` | **无** |
| 相关 checkpoint | **无** |
| `tests/` | **无** trajectory_incidence 专用测试 |

因此：

- **工程配套齐全**（模板 + blocks + run + 决策树 + 飞书 B08）
- **当前工作区没有可核对的 smoke/产出/RData**，无法证明“现在就能本地复跑并 PASSED”
- **对抗式文献阅读**：只有 paper_019 chunk，**没有** `rounds/A_*` / `B_*` / `labels/paper_019_*` 那套对抗训练记录

---

**一句话**：`轨迹发病.pdf` = B08 轨迹发病 AKI（LCMM），模板是 `config_trajectory_incidence_aki_batch.template.R`，block 在 `52_trajectory_incidence/`；历史上按 smoke 验收设计过，但**本机 smoke 数据与 Output 都已不在**，单库 template 也已从 templates 挪走。若要验证，需要先恢复 smoke RData，并修好单库 config 路径或只用 batch 入口。
