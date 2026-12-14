# Explore mnte01block01Block-new-Final for how NHANES-weighted

- composer_id: `6a48e8f3-80e0-4b6e-a200-66a07c16fc45`
- time: 2026-09-10 15:08
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/6a48e8f3-80e0-4b6e-a200-66a07c16fc45/6a48e8f3-80e0-4b6e-a200-66a07c16fc45.jsonl`

---

## 用户

Explore /mnt/e/01block/01Block-new-Final for how NHANES-weighted incidence dual-batch studies are set up. I need a concrete blueprint to add a NEW database KNHANES (Korea NHANES) that has its OWN survey weighting (NOT NHANES CDC weights).

Return:
1. Path to a complete working incidence dual-batch config (prefer recent NHANES+CHARLS or NHANES+MIMIC) and key sections: dual_db, nhanes survey_weight/cluster/strata, pipeline_nhanes_batch blocks, raw data paths, analysis_exclusion, how indices are limited.
2. How `obj` / `R/nhanes_survey_weight.R` / Blocks/12_obj work — can we add parallel knhanes_survey_weight + knhanes obj, or must we generalize?
3. List of NHANES-specific blocks that check `database == "NHANES"` and would skip for KNHANES unless generalized or duplicated.
4. How studies_run / run_study invokes incidence workers (shared-only then workers --only-index).
5. Whether any existing code mentions KNHANES / wt_itvex / kstrata.
6. Recommended minimal architecture: (A) duplicate nhanes_* blocks as knhanes_*, (B) generalize weighted blocks to survey_db with config-driven weight builder, or (C) treat KNHANES as secondary unweighted — note C is WRONG per methodology.

Be thorough on file paths and function names. Thoroughness: very thorough.

## 助手

我会先梳理现有 NHANES 加权发病 dual-batch 的配置与调用链，再对照 KNHANES 需要的扩展点。
[tool_call: UpdateCurrentStep]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: Glob]

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Shell]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]

## 助手

[tool_call: UpdateCurrentStep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Grep]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: UpdateCurrentStep]

## 助手

[tool_call: Read]
[tool_call: Read]

## 助手

## 1. 完整可用配置蓝本（推荐）

**首选工作配置（近期、完整、NHANES 加权 + CHARLS）：**

`/mnt/g/02block_result/24_diabetes/incidence_38341157/config_incidence_dual_batch.R`

次选（听力 / UHR，同样 NHANES+CHARLS）：

`/mnt/g/02block_result/15_hearing_loss/incidence_38341157/config_incidence_dual_batch.R`

引擎模板（复制起点）：

`/mnt/e/01block/01Block-new-Final/configs/templates/config_incidence_dual_batch.template.R`

程序员薄封装（`.study` → 深合并模板；默认 eICU+MIMIC，发病加权课题一般**不用**它，而是手写完整 config）：

`/mnt/e/01block/01Block-new-Final/configs/study_interface/incidence_dual_batch_build.R`

### 糖尿病配置关键段

| 段 | 关键内容 |
|---|---|
| **raw paths** | NHANES: `Data/nhanes/dabiao.RData` / `dabiao` / `SEQN`；CHARLS: `Data/charls/dabiao.RData` / `dabiao` / `ID` |
| **project** | `database="NHANES"`, `database_type="nhanes"`, 结局 `DN` |
| **dual_db** | `primary`: `name=NHANES`, `db_type="nhanes"`；`secondary`: `name=CHARLS`, `db_type="regular"` |
| **nhanes 权重** | `survey_weight="new_Weight"`, `survey_cluster="SDMVPSU"`, `survey_strata="SDMVSTRA"`, `auto_new_weight=TRUE` |
| **analysis_exclusion** | `disease_vars`（血糖轴/肾轴等）；`exclude_exposure_if_uses_disease_var=TRUE` |
| **指标限制** | `incidence_batch$index_group="dual_safe"` + 共享层后两库交集 + `min_valid_per_db` + 疾病衍生指标过滤 |
| **pipeline_nhanes_batch** | 见下 |
| **pipeline_regular_batch** | CHARLS 非加权 GLM 链 |

**`pipeline_nhanes_batch` 块序（加权主库）：**

`data_clean → column_mapping → dual_db_column_harmonize → index → analysis_exclusion → imputation → cutoff → obj → baseline_nhanes → boxplot → univariate_nhanes → multicollinearity_nhanes_screen → multivariate_nhanes → multivariate_covariate_resolve → multicollinearity_nhanes_final → dual_db_covariate_harmonize → multivariate_nhanes_harmonized → simple_ROC → logistic_*_nhanes_weighted → dual_db_logistic_scheme_harmonize → dual_db_logistic_main_table_realign → rcs_nhanes → logistic_*_nhanes_weighted_rcs → subgroup_nhanes_weighted → mediation_nhanes_weighted → baseline_binary + logistic_*_glm（不加权对照）→ attrition_flowchart`

**指标如何被限制（函数链）：**

1. `incidence_batch_resolve_index_vars()`（`R/incidence_dual_batch_runner.R`）  
   - 若设了 `index_vars` → 用名单；否则 `index_group`：`dual_safe` → `.composite_index_vars_dual_safe`（`configs/indices/composite_index_vars.R`）
2. `incidence_batch_filter_disease_derived_indices()` → `pipeline_indices_using_vars(disease_vars, …)`
3. `--shared-only` 后：`incidence_batch_resolve_from_shared_ck()`：两库都算出且 `n_valid >= min_valid_per_db` 的交集

---

## 2. `obj` / `nhanes_survey_weight` / 能否并行 knhanes

### 调用链

```
imputation
  → cutoff          # 写 nhanes_data_binary/_tert/_quart（仅 .is_nhanes_db）
  → obj             # Blocks/12_obj/01block_obj.R :: block_obj
       ├─ .is_nhanes_db(cfg) 门控（否则整块跳过）
       ├─ .block_obj_apply_new_weight()
       │     └─ compute_nhanes_new_weight()   # R/nhanes_survey_weight.R
       │           读 Source_File + WTMEC*/WTSAF* → 写 new_Weight
       └─ survey::svydesign(id=~SDMVPSU, strata=~SDMVSTRA, weights=~new_Weight)
            → ctx$results$nhanes_design[_binary|_tert|_quart]
  → baseline_nhanes / univariate_nhanes / … 全部吃 nhanes_design*
```

关键函数：

- `compute_nhanes_new_weight()`, `nhanes_survey_weight_source_cols()`, `nhanes_fasting_only_indices()` — `R/nhanes_survey_weight.R`
- `block_obj`, `.block_obj_apply_new_weight` — `Blocks/12_obj/01block_obj.R`
- `.is_nhanes_db()` — `R/utils.R`：`grepl("nhanes|nhance", database_type|database)`（**会误匹配 `KNHANES`/`knhanes`**）
- 加权流水线开关：`dual_db_is_weighted()` — `R/dual_db_harmonize.R`：**仅当 `db_type == "nhanes"` 精确相等**

权重列保护：

- Gate A 保留：`dual_db_reserved_cols()` 在 `db_type=="nhanes"` 时并入 `nhanes_survey_weight_source_cols()`
- 插补：`Blocks/03_imputation/01block_imputation.R` 的 `force_keep_weight_cols` / `exclude_from_mice_cols` 同样调用该函数

### 能否「平行加 knhanes_survey_weight + knhanes obj」？

**短期可 hack，长期必须泛化（推荐 B）。**

陷阱（二选一会错）：

| 做法 | 后果 |
|---|---|
| `db_type="nhanes"` 但数据是 KNHANES | 走加权 pipeline，但 `compute_nhanes_new_weight` 要 `WTMEC*`/`Source_File` → 失败或错权 |
| `db_type="knhanes"` | `dual_db_is_weighted` → FALSE → **整条 regular 非加权链**（方法论错误） |
| `database="KNHANES"` 且仍挂加权块 | `.is_nhanes_db` 因 `grepl("nhanes")` 为真，会当 US NHANES 处理 |

因此：**不要只复制一套 knhanes_* 就完事**；至少要把「是否加权」与「如何造权」拆开。

---

## 3. NHANES 专用 / 门控块清单

### A. 加权主链（`pipeline_nhanes_batch` 用，依赖 `nhanes_design`）

| register_block | 文件 | 门控行为 |
|---|---|---|
| `cutoff` | `Blocks/14_cutoff/01block_cutoff.R` | 非 nhanes → 跳过 |
| `obj` | `Blocks/12_obj/01block_obj.R` | 非 nhanes → 跳过 |
| `baseline_nhanes` | `Blocks/04_baseline/03block_baseline_nhanes.R` | 需 `nhanes_design` |
| `univariate_nhanes` | `Blocks/06_univariate/04block_univariate_nhanes.R` | 非 nhanes → **stop** |
| `multicollinearity_nhanes_screen/final` | `Blocks/08_vif/02block_multicollinearity_nhanes_weighted.R` | 非 nhanes → stop |
| `multivariate_nhanes` (+ `_harmonized`) | `Blocks/07_multivariate/04block_multivariate_nhanes.R` | 非 nhanes → stop |
| `logistic_{quartile,tertile,binary}_nhanes_weighted` (+ `_rcs`) | `Blocks/11_logistic/13–16…` | 非 nhanes → stop |
| `rcs_nhanes` | `Blocks/15_rcs/03block_rcs_nhanes.R` | 非 nhanes → 跳过 |
| `subgroup_nhanes_weighted` | `Blocks/18_subgroup/03block_subgroup_nhanes_weighted.R` | 设计对象槽位硬编码 `nhanes_design_*` |
| `mediation_nhanes_weighted` | `Blocks/20_mediation/03block_mediation_nhanes_weighted.R` | 非 nhanes → 跳过 |

共用逻辑：`Blocks/11_logistic/00logistic_nhanes_weighted_common.R`

### B. 普通块对 NHANES 的互斥 stop

- `univariate_incidence_binary`：若 `.is_nhanes_db` → stop（须用 `univariate_nhanes`）
- `multivariate_incidence_binary` / `_multiclass` / `multivariate_prognosis`：同理 → 须用 `multivariate_nhanes`

### C. runner / harmonize 硬编码「加权 = nhanes」

- `dual_db_is_weighted()`：`db_type == "nhanes"` 才选 `pipeline_nhanes_batch`
- `incidence_batch_apply_db_overrides()`：槽位名仍叫 `nhanes`/`mimic`（角色槽，不是库名）
- `dual_db_reserved_cols()`：只在 `db_type=="nhanes"` 保留 CDC 权重列

KNHANES 若未改这些，要么进不了加权链，要么进了却用错 US 权重公式。

---

## 4. studies_run / run_study → incidence workers

本仓库根下的 `studies_run/` **不是**程序员接口（只有报告/scratch）。真正入口在 DockerHome：

`/mnt/g/DockerHome/5006/medical-blocks-studies/run_study.sh`

流程：

1. `./run_study.sh <研究名> [--shared-only|--workers N|--only-index …]`
2. 读 `studies/<研究>/config.R` + `engine.env` → `MEDICAL_BLOCKS_ROOT`
3. 默认 routine=`incidence` →  
   `Rscript $ENGINE/run/incidence/run_incidence_dual_batch.R --config $CONFIG …`
4. `run_incidence_dual_batch()`（`R/incidence_dual_batch_runner.R`）：
   - Gate A → **每库 shared 层**（`pipeline_shared_nhanes` / `pipeline_shared_regular`）
   - `--shared-only` 则在此返回
   - 否则 `incidence_batch_dispatch_workers()` 起子进程：  
     `run/incidence/run_incidence_dual_batch_worker.R --index <IX> [--db both|nhanes|mimic] --config …`
5. Worker 对每个指标：拷共享 checkpoint → 按库跑 `pipeline_nhanes_batch` 或 `pipeline_regular_batch` → finalize / 拼图 / code 包

等价直接跑：

```bash
MEDICAL_BLOCKS_ROOT=/mnt/e/01block/01Block-new-Final \
Rscript run/incidence/run_incidence_dual_batch.R \
  --config "/mnt/g/02block_result/24_diabetes/incidence_38341157/config_incidence_dual_batch.R" \
  --shared-only

# 再：
... --workers auto --only-index LCI,UHR
```

注意：CLI 的 `--db nhanes|mimic` 是**槽位角色**（primary/secondary），显示目录名才是 `dual_db$*.name`（NHANES/CHARLS）。

---

## 5. 现有代码里的 KNHANES / wt_itvex / kstrata

| 线索 | 结论 |
|---|---|
| `wt_itvex` / `kstrata` | **引擎 Blocks/R/configs 中无实现、无引用** |
| `KNHANES` | **有**：`R/Baseline数据字典.csv` 已有整列「KNHANES对应原始指标名」（临床/问卷列），但 **权重列仍标 nan**；`WTINT2YR`/`SDMVPSU` 等备注为「NHANES独有」 |
| 文献 chunks | 仅引用 KNHANES 论文名，无权重代码 |
| 运行时逻辑 | **零** knhanes survey design 支持 |

---

## 6. 推荐最小架构：**B（泛化 survey 加权）**；拒绝 C；A 仅作过渡

### 否决

- **(C) KNHANES 当次库、不加权** — 方法学错误（复杂抽样必须用本国权）。
- **(A) 整套复制 knhanes_*** — 可冒烟，但会复制 ~15 个 block + runner 分支，且仍要修 `dual_db_is_weighted` / `.is_nhanes_db` 冲突；维护成本高。

### 推荐最小改动路径（B）

1. **加权角色与库名解耦**  
   - `dual_db_is_weighted()`：`db_type %in% c("nhanes","knhanes","survey")` 或 `weighted=TRUE`  
   - `.is_nhanes_db()` → 升级为 `.is_survey_weighted_db()`；**禁止** `grepl("nhanes")` 误匹配 KNHANES，或对 knhanes 用精确匹配

2. **权重建造器可插拔**（保留 CDC 实现）  
   - `R/nhanes_survey_weight.R` 保持 `compute_nhanes_new_weight`  
   - 新增 `R/knhanes_survey_weight.R`：`compute_knhanes_weight()`（`wt_itvex` / `kstrata` / PSU 等按官方手册）  
   - `config$nhanes` 泛化为 `config$survey`（或兼容别名）：
     ```r
     survey = list(
       weight_builder = "knhanes",   # or "nhanes" | "identity"
       survey_weight  = "wt_itvex",  # 或算完的 new_Weight
       survey_cluster = "…",
       survey_strata  = "kstrata",
       auto_new_weight = TRUE,
       source_cols = c("wt_itvex", "kstrata", …)
     )
     ```

3. **`obj` 只读 config 列名 + builder**  
   - 仍写 `ctx$results$nhanes_design*`（避免改下游 10+ 块）**或** 同步别名 `survey_design*`  
   - `auto_new_weight` 时按 builder 分派，**禁止**对 KNHANES 调 CDC `WTMEC*` 公式

4. **pipeline 复用现有 `*_nhanes_*` 块名**（不必改 register 名）  
   - 只要 `db_type` 加权 + `obj` 产出正确 design，下游 svyglm 块可不动  
   - Gate A / imputation 的 `*_source_cols` 改为读 config，不要写死 CDC 列

5. **课题 config 形态（KNHANES 作 primary）**  
   - 复制糖尿病 config：`primary.name="KNHANES"`, `db_type="knhanes"`（或 `survey`）, `secondary` 仍 CHARLS/`regular`  
   - `pipeline_nhanes_batch` 块名可保持（槽位语义=加权主库）  
   - `analysis_exclusion` / `dual_safe` / Gate D 亚组按韩国数据重做列审阅（字典已有 KNHANES 映射可作起点）

### 若必须极速冒烟（临时 A′）

只复制 **权重层**：`compute_knhanes_weight` + 改 `block_obj` 分支；`db_type` 仍临时标 `"nhanes"` 但关掉 `auto_new_weight`、数据里**预计算**好权重列并改 `survey_weight/cluster/strata` 指向韩国列。  
**不要**把整套 logistic/baseline 再复制成 knhanes_*。

---

**一句话结论：** 以 `/mnt/g/02block_result/24_diabetes/incidence_38341157/config_incidence_dual_batch.R` 为蓝本；加权开关在 `dual_db_is_weighted(db_type=="nhanes")`，权在 `obj`→`compute_nhanes_new_weight`；KNHANES 必须走 **config 驱动的 survey weight builder（方案 B）**，不能当 unweighted secondary，也不应整库复制 knhanes 块。仓库目前只有 Baseline 字典的 KNHANES 临床列映射，**没有** `wt_itvex`/`kstrata` 代码。

## 用户

Briefly inform the user about the task result and perform any follow-up actions (if needed). If there's no follow-ups needed, don't explicitly say that.

## 助手

[tool_call: UpdateCurrentStep]

## 助手

全盘检索 `wt_itvex` / `kstrata` / `KNHANES` 的后台任务已中止，但此前在引擎内的定向搜索结论不变：

- **无** `wt_itvex` / `kstrata` 的 R 实现或配置引用  
- **有** `KNHANES`：主要在 `R/Baseline数据字典.csv` 的列映射；权重相关行仍标为 NHANES 独有 / KNHANES 侧为空  

与上一份架构蓝图一致，无需改结论。
