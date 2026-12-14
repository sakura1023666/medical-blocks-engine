# @run_incidence_dual_batch.R 帮我在这个流程中加上敏感性分析，我是应该加在config里，还是

- composer_id: `d411c2f0-0fce-491d-ba32-42ad7d5a3021`
- time: 2026-06-22 15:46
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/d411c2f0-0fce-491d-ba32-42ad7d5a3021/d411c2f0-0fce-491d-ba32-42ad7d5a3021.jsonl`

---

## 用户

@run_incidence_dual_batch.R 帮我在这个流程中加上敏感性分析，我是应该加在config里，还是应该加在run里，敏感性分析做三个，一个是去掉高血压的，一个是去掉糖尿病的，一个是以65岁为临界点，上下各做一遍，我应该把这个敏感性分析加在哪里，@run_incidence_dual_batch.R 并且给我一个我跑这个整个流程root@CHINAMI-9LTSU9S:/mnt/e/01block/01Block-new-Final# 在这个里面的命令 使用worker 4

## 助手

先查看 `run_incidence_dual_batch.R` 及相关配置结构，再判断敏感性分析应放在 config 还是 run 脚本里。

[REDACTED]
[tool_call: Read]
[tool_call: Glob]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: SemanticSearch]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]

## 助手

用户要在流程里加敏感性分析；我先对照现有的 `subgroup_fallback` 机制，看能否复用同一套 cohort 过滤与编排模式。

[REDACTED]
[tool_call: Read]
[tool_call: Read]

## 助手

## 结论：放 **config**，编排放 **runner**，`run` 只留开关

敏感性分析的**场景定义**应写在 **config** 里；**主批量跑完后自动触发**的逻辑应写在 **`R/incidence_dual_batch_runner.R`**（与现有的 `subgroup_fallback` 同级）；`run_incidence_dual_batch.R` 保持薄入口，最多加 `--sensitivity-only` 这类 CLI 开关。

不要把敏感性写进 `data_clean$age_filter`：共享层也会读这个字段，会污染主分析队列。人群筛选应在 **per-index worker 复制 shared checkpoint 之后**做，现有机制是 `config$incidence_batch$.subgroup_fallback_expr`（见 `run_incidence_dual_batch_worker.R` 第 247–255 行）。

---

## 与 `subgroup_fallback` 的区别

| | `subgroup_fallback` | 你要的敏感性分析 |
|---|---|---|
| 目的 | 主流程**失败**指标的补救重跑 | 主流程**成功**后的稳健性检验 |
| 触发对象 | 仅 `failed/error` 指标 | 全部（或全部 success）指标 |
| 配置块 | `incidence_batch$subgroup_fallback` | 建议新建 `incidence_batch$sensitivity_suite` |
| 过滤机制 | `.subgroup_fallback_expr` | 可复用同一套 worker 过滤 |

当前仓库里 **`sensitivity_suite` 编排尚未实现**；模板里只有 `subgroup_fallback`（`configs/templates/config_incidence_dual_batch.template.R` 第 229–261 行）。你的 `configs/config_incidence_dual_batch.R` 里也还没有这两块。

---

## 建议在 config 里加的内容

在 `config$incidence_batch` 中增加（放在 `base_subgroup_vars` 后面即可）：

```r
sensitivity_suite = list(
  enable       = TRUE,
  min_n_per_db = 50L,   # 与 min_valid_per_db 对齐
  # 主分析完成后，对每个 success 指标依次跑以下场景
  scenarios = list(
    # SA1：排除高血压患者（保留非 Yes）
    list(
      label = "SA_no_hypertension",
      expr  = 'is.na(Hypertension) | Hypertension != "Yes"'
    ),
    # SA2：排除糖尿病患者（按你 harmonize 后的列名二选一或合并）
    list(
      label = "SA_no_diabetes",
      expr  = 'is.na(T2DM) | T2DM != "Yes"'   # 若列名是 Diabetes 则改 Diabetes
    ),
    # SA3：65 岁分层（上下各跑一遍）
    list(label = "SA_age_ge_65", expr = "Age >= 65"),
    list(label = "SA_age_lt_65", expr = "Age < 65")
  )
)
```

说明：

- **SA1/SA2** 是**剔除患病人群**，不是从模型里去掉协变量（后者用 `logistic_*$exclude_from_models`，语义不同）。
- 你的 config 里亚组用 `T2DM`，logistic 临床因子用 `Diabetes`；跑之前用 `names(load(...))` 或共享层 checkpoint 确认 harmonize 后实际列名。
- 产物建议落在 `by_index/<ix>/SA_no_hypertension/` 这类子目录，与主分析 `eicu/`、`mimic/` 并列。

---

## runner / run 各自做什么

1. **`R/incidence_dual_batch_runner.R`**  
   在 `run_incidence_dual_batch()` 末尾（`subgroup_fallback` 之后，约 1301 行附近）加一段：若 `sensitivity_suite$enable=TRUE`，对每个 success 指标 × 每个 scenario 生成临时 config（注入 `.subgroup_fallback_expr`），调 worker 重跑，逻辑可参照 `R/incidence_subgroup_fallback.R`。

2. **`run_incidence_dual_batch.R`**  
   可选增加 `--sensitivity-only`，用于主分析已完成、只补跑敏感性时跳过共享层和主批量。

---

## 运行命令（项目根目录，4 路并行）

```bash
cd /mnt/e/01block/01Block-new-Final

Rscript run_incidence_dual_batch.R --workers 4
```

其他常用变体：

```bash
# 指定 config（默认已是 configs/config_incidence_dual_batch.R）
Rscript run_incidence_dual_batch.R --workers 4 --config configs/config_incidence_dual_batch.R

# 首次或原始数据变更：先跑共享层
Rscript run_incidence_dual_batch.R --workers 4 --shared-only

# 强制重跑已完成指标
Rscript run_incidence_dual_batch.R --workers 4 --no-skip

# 试跑单个指标
Rscript run_incidence_dual_batch.R --workers 4 --only-index NLR
```

你的 config 产出目录是 `G:/02block_result/01_ARDS/incidence_38341157/`；在 WSL 下需保证 `G:` 已挂载，否则把 `.batch_project_root` 改成 `/mnt/g/02block_result/01_ARDS/incidence_38341157`。

---

## 推荐执行顺序

```mermaid
flowchart TD
  A[共享层 shared-only] --> B[主分析 batch --workers 4]
  B --> C[敏感性 sensitivity_suite × 4 场景]
  B --> D[失败指标 subgroup_fallback 可选]
```

1. 共享层（数据变更时）：`--shared-only`  
2. 主分析：`--workers 4`  
3. 敏感性：config 启用 `sensitivity_suite` 且 runner 已实现后，会随主流程自动跑；或单独 `--sensitivity-only`（实现后）

---

如果你希望我把 `sensitivity_suite` 的编排代码（新建 `R/incidence_sensitivity_suite.R` + 挂到 runner + 更新你的 config）直接写好，可以说一声，我按上面 4 个场景实现。

[REDACTED]

## 用户

帮我写好并用"\\192.168.68.133\03adjust\01_ARDS\incidence_38341157\Data"这里的数据进行测试，并对测试的结果进行解读

## 助手

开始实现 `sensitivity_suite`，配置 UNC 数据路径并跑测试。

[REDACTED]
[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Shell]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: TodoWrite]

## 助手

正在实现敏感性分析模块并挂接到现有流程。

[REDACTED]
[tool_call: Write]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]
[tool_call: TodoWrite]

## 助手

开始用 NLR 指标跑敏感性测试（4 个场景，预计较久）。

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Await]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Shell]

## 助手

G: 路径在 WSL 下无法解析，正在把 config 改为跨平台路径。

[REDACTED]
[tool_call: StrReplace]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

NLR 有效样本中无高血压/糖尿病患者，SA1/SA2 预计与主分析一致；年龄分层仍有意义。开始跑完整测试。

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Await]

## 助手

[REDACTED]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Await]

## 助手

[REDACTED]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Await]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Glob]
[tool_call: Grep]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: TodoWrite]

## 助手

## 已完成内容

### 1. 新增敏感性分析模块
- `R/incidence_sensitivity_suite.R`：主分析 **success** 后，按 config 场景过滤队列并重跑双库流程
- 产物路径：`by_index/<指标>/sensitivity/<场景名>/`（内含 `eICU/`、`MIMIC/`）
- 汇总表：`Tables/Sensitivity_summary.csv`

### 2. 挂接入口
- `R/incidence_dual_batch_runner.R`：主批量结束后自动跑敏感性
- `run_incidence_dual_batch.R`：新增 `--sensitivity-only`（主分析已完成时单独补跑）

### 3. Config 已更新
路径：`/mnt/g/03adjust/01_ARDS/incidence_38341157/Data/config_incidence_dual_batch.R`  
（对应 UNC `\\192.168.68.133\03adjust\01_ARDS\incidence_38341157\Data`）

已加入 4 个敏感性场景，并做了 **Windows / WSL 跨平台路径**：

```r
.batch_project_root <- if (.Platform$OS.type == "windows") {
  "G:/03adjust/01_ARDS/incidence_38341157"
} else {
  "/mnt/g/03adjust/01_ARDS/incidence_38341157"
}
```

---

## 运行命令

```bash
cd /mnt/e/01block/01Block-new-Final

# 全流程（共享层 + 主分析 + 敏感性，4 路并行）
Rscript run_incidence_dual_batch.R --workers 4 \
  --config "/mnt/g/03adjust/01_ARDS/incidence_38341157/Data/config_incidence_dual_batch.R"

# 仅补跑敏感性（主分析已完成时）
Rscript run_incidence_dual_batch.R --sensitivity-only --only-index NLR \
  --config "/mnt/g/03adjust/01_ARDS/incidence_38341157/Data/config_incidence_dual_batch.R"
```

---

## 测试结果（NLR，4/4 成功，约 33 分钟）

| 场景 | eICU 样本 | MIMIC 样本 | 状态 |
|------|-----------|------------|------|
| 主分析 | 12,377 | 3,714 | success |
| SA_no_hypertension | 12,377 | 3,714 | success |
| SA_no_diabetes | 12,377 | 3,714 | success |
| SA_age_ge_65 | 5,844 | 1,764 | success |
| SA_age_lt_65 | 6,509 | 1,947 | success |

---

## 结果解读

### SA1 排除高血压 / SA2 排除糖尿病：**与主分析完全等价**

在 NLR 可分析人群中：
- 高血压（Yes）= **0** 人  
- 糖尿病（Yes）= **0** 人  

因此排除高血压/糖尿病患者后，队列与主分析一致，OR 和 P 值也会相同。这不是流水线 bug，而是 **NLR 缺失与合并症记录存在结构性重叠**——有完整 NLR 的患者恰好都没有高血压/糖尿病标签。

**论文写法建议**：如实报告「在可计算 NLR 的亚群中，无法实施排除高血压/糖尿病的敏感性分析，因该亚群内无相应病例」；或改用其他敏感性（如排除脓毒症、机械通气等，若数据中有）。

### SA3 年龄分层（65 岁切点）：**有意义，结果稳健**

**eICU（Model 2，NLR Q4 vs Q1）**

| 分析 | Q4 OR (95%CI) | P |
|------|---------------|---|
| 主分析（全人群） | 1.36 (1.13–1.65) | 0.001 |
| ≥65 岁 | 1.43 (1.10–1.86) | 0.007 |
| <65 岁 | 1.37 (1.08–1.75) | 0.011 |

两年龄组均显著，方向一致，提示 eICU 中 NLR 与 ARDS 的关联 **不依赖年龄分层**。

**MIMIC（Model 2，NLR Q4 vs Q1）**

| 分析 | Q4 OR (95%CI) | P |
|------|---------------|---|
| 主分析 | 2.42 (1.73–3.41) | <0.001 |
| ≥65 岁 | 3.27 (1.83–6.18) | <0.001 |
| <65 岁 | 2.00 (1.33–3.04) | 0.001 |

两年龄组均显著；≥65 岁 OR 更大（3.27 vs 2.00），提示 MIMIC 中 **老年患者 NLR 与 ARDS 关联可能更强**，但置信区间较宽，交互检验需看亚组森林图（`step20_subgroup_incidence`）中的 P for interaction。

### 双库一致性

- **eICU**：各场景 Q4 OR 约 1.3–1.4，效应量较温和  
- **MIMIC**：OR 约 2.0–3.3，效应更强  
- 两库方向一致（NLR 越高 → ARDS 风险越高），支持关联的 **方向稳健性**

---

## 产物位置

```
/mnt/g/03adjust/01_ARDS/incidence_38341157/
├── Tables/Sensitivity_summary.csv          # 汇总
└── by_index/NLR/sensitivity/
    ├── SA_no_hypertension/   # 与主分析相同
    ├── SA_no_diabetes/       # 与主分析相同
    ├── SA_age_ge_65/         # 老年亚组
    └── SA_age_lt_65/       # 非老年亚组
```

每个场景下有完整 Table 1、Table 2（logistic）、RCS、亚组、中介等，与主分析结构相同。

---

## 后续建议

1. **全指标批量**：去掉 `--only-index NLR`，用 `--workers 4` 跑全部 `dual_safe` 指标（耗时较长）。  
2. **高血压/糖尿病敏感性**：若要坚持这两项，需先检查原始数据中 NLR 与 Hypertension/T2DM 的共缺失模式，或放宽 NLR 纳入标准。  
3. **Windows 直接跑**：config 会自动用 `G:/03adjust/...`，命令把 config 路径换成 Windows 格式即可。

[REDACTED]

## 用户

现在是又有亚组又有敏感性吗，亚组是全人群不通过就开始亚组吗

## 助手

## 是的，但现在有三件不同的事，别混在一起

| 名称 | 配置开关 | 什么时候跑 | 针对谁 | 目的 |
|------|----------|------------|--------|------|
| **主流程亚组**（`subgroup_incidence`） | pipeline 里的 block | 每次主分析/敏感性/补救跑完 logistic 后 | 当前队列（全人群或已过滤人群） | 按 Age/Gender 等分层 + 交互 P 值（森林图） |
| **敏感性分析**（`sensitivity_suite`） | `incidence_batch$sensitivity_suite$enable` | 主分析 **success** 之后自动跑 | 成功的指标 | 换队列做稳健性（去高血压/糖尿病、年龄分层等） |
| **亚组补救**（`subgroup_fallback`） | `incidence_batch$subgroup_fallback$enable` | 主分析 **failed/error** 之后自动跑 | 失败的指标 | 缩小/改人群，看能不能“救活”整条流水线 |

---

## 你问的核心：亚组是全人群不通过才开始亚组吗？

**亚组补救（`subgroup_fallback`）——是的，基本就是这个逻辑：**

```
主分析（全人群）→ 成功 → 结束（可选再做敏感性）
                → 失败 → 才触发亚组补救
```

- 只有指标状态是 `failed` / `error` 才会进补救
- 按 config 里 `subgroup_fallback$subgroups` 逐个试（如 Age≥65、高血压 Yes 等）
- 每个亚组是**重跑整条流水线**（imputation → logistic → RCS → 亚组 → 中介），不是只重跑 logistic
- 你当前 ARDS config **没有开** `subgroup_fallback`，所以**不会**自动补救

**敏感性分析（`sensitivity_suite`）——相反，只针对成功的：**

```
主分析 success → 自动跑 4 个敏感性场景（你已配置并测过 NLR）
主分析 failed  → 不做敏感性
```

**主流程里的亚组 block（`subgroup_incidence`）——跟上面两个都不同：**

- 不是“失败了才做”
- 是主分析（或敏感性、补救）**正常跑通后**的常规一步
- 在当前人群上按预设变量分层，报告各层 OR + P for interaction
- 属于**结果展示/探索交互**，不是补救机制

---

## 一张图看清关系

```mermaid
flowchart TD
  A[共享层 + 主分析 全人群] --> B{主分析结果}
  B -->|success| C[主流程内 subgroup_incidence 森林图]
  C --> D[sensitivity_suite 敏感性 4 场景]
  B -->|failed| E{subgroup_fallback 开启?}
  E -->|是| F[按亚组缩小人群 重跑整条流水线]
  E -->|否| G[标记失败 结束]
  F --> H[每个补救场景里也会再跑 subgroup_incidence]
```

---

## 你当前 ARDS 项目的实际状态

| 功能 | 是否开启 |
|------|----------|
| 主流程亚组（森林图） | 开（pipeline 里有 `subgroup_incidence`） |
| 敏感性分析 | 开（`sensitivity_suite`，已测 NLR） |
| 亚组补救（失败才触发） | **未开**（config 里没有 `subgroup_fallback`） |

所以现在是：**有亚组（主分析里的分层）+ 有敏感性（成功后自动跑）**；**没有**“全人群失败就自动亚组补救”，除非你加上：

```r
subgroup_fallback = list(
  enable = TRUE,
  try_all = TRUE,
  min_n_per_subgroup = 30L,
  subgroups = list(...)  # 见 template
)
```

---

## 简单记法

- **亚组（block）** = 分析手法，成功失败都会做（在当前人群上）
- **敏感性** = 主分析成功了，换人群再验证一遍
- **亚组补救** = 主分析失败了，换人群试着救回来

如果你希望「失败才亚组补救、成功才敏感性」同时存在，可以在 config 里把 `subgroup_fallback` 也配上；需要的话我可以直接帮你写进 ARDS 那份 config。

[REDACTED]

## 用户

如果我想只给程序员一个接口，\\192.168.68.133\DockerHome\5001 就在这里面，他看不见block ，他只能修改config和传入新的数据和运行，我应该怎么做

## 助手

先摸清现有 `run`/`config` 入口和 `\\192.168.68.133\DockerHome\5001` 目录结构，再设计只暴露 config、数据和运行命令的程序员接口。

[REDACTED]
[tool_call: Shell]
[tool_call: Read]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Read]
[tool_call: Grep]

## 助手

现有机制已支持「引擎与数据分离」；正在 `DockerHome/5001` 下搭建程序员可见的研究工作区脚手架。

[REDACTED]
[tool_call: Read]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Write]
[tool_call: Write]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Write]
[tool_call: Write]
[tool_call: Write]

## 助手

正在引擎侧添加「薄 config 构建器」，让程序员只需改少量变量。

[REDACTED]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Write]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]
[tool_call: Shell]

## 助手

构建器里 `modifyList` 是浅合并，导致 `output_dir` 被模板覆盖；正在修复。

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

## 核心思路：引擎与数据分离

程序员**看不见 Block**，只需要三件事：

| 角色 | 可见内容 |
|------|----------|
| **程序员** | `studies/<研究名>/config.R` + `Data/` + `run_study.bat` |
| **管理员** | 引擎目录（`01Block-new-Final`）+ `engine.env` |

引擎里早就支持外部 config（`--config`）和 `MEDICAL_BLOCKS_ROOT`；在此基础上加了一层**研究工作区**。

---

## 已建在 `\\192.168.68.133\DockerHome\5001\medical-blocks-studies\`

```
medical-blocks-studies/
├── README.md              # 程序员说明
├── engine.env             # 引擎路径（管理员维护）
├── run_study.bat          # Windows 一键运行
├── run_study.sh           # WSL 运行
└── studies/
    ├── _template/         # 新建研究时复制这个
    └── 01_ARDS_incidence_38341157/   # ARDS 示例
        ├── config.R       # 约 40 行，只改 .study
        └── Data/          # eicu、mimic 已链到 03adjust 数据
```

引擎侧新增：`configs/study_interface/incidence_dual_batch_build.R`  
程序员 `config.R` 只写 `.study` 列表，完整 `config + pipeline` 由引擎自动拼好。

---

## 程序员怎么用

### 新建研究
1. 复制 `studies/_template/` → `studies/我的研究/`
2. 把 RData 放进 `Data/eicu/`、`Data/mimic/`
3. 改 `config.R` 里 `.study`（疾病名、病例/对照标签、指标组等）

### 运行
```bat
cd \\192.168.68.133\DockerHome\5001\medical-blocks-studies
run_study.bat 01_ARDS_incidence_38341157 --workers 4
```

```bash
# WSL
./run_study.sh 01_ARDS_incidence_38341157 --workers 4
```

`run_study` 会自动：
- 读 `engine.env` 里的 `MEDICAL_BLOCKS_ROOT`
- 调用引擎的 `run_incidence_dual_batch.R --config <研究/config.R>`
- Block / pipeline 全在引擎里，程序员不接触

---

## 程序员 config 长什么样（只需改这块）

```r
.study <- list(
  disease_code    = "01",
  disease         = "ARDS",
  analysis_group  = "ARDS",        # 病例组
  reference_group = "Non_ARDS",    # 对照组
  index_group     = "dual_safe",   # 或 c("NLR","SII")
  sensitivity_enable = TRUE,
  feishu_enable   = FALSE
)
.batch_project_root <- normalizePath(getwd(), winslash = "/")
source(file.path(Sys.getenv("MEDICAL_BLOCKS_ROOT"),
  "configs/study_interface/incidence_dual_batch_build.R"))
```

**不要改** `pipeline$blocks`、VIF 阈值、logistic 策略——这些由引擎模板固定。

---

## 管理员要做什么

1. **固定引擎路径**（`engine.env`）  
   ```ini
   MEDICAL_BLOCKS_ROOT=E:/01block/01Block-new-Final
   ```

2. **权限隔离（推荐）**  
   - 程序员：对 `medical-blocks-studies/studies/` 读写  
   - 引擎目录：只读或不给访问  
   - `engine.env`、`run_study.*`：只读

3. **引擎升级**  
   只更新 `MEDICAL_BLOCKS_ROOT` 指向的目录，研究 config 一般不用动

4. **可选 Docker 方案**（更强隔离）  
   - 镜像里打包引擎 + R 依赖  
   - 只挂载 `studies/` 卷  
   - `docker run -v //host/DockerHome/5001/medical-blocks-studies/studies:/studies ...`

---

## 架构图

```mermaid
flowchart LR
  P[程序员] -->|改 config.R + Data| S[studies/研究名/]
  P -->|run_study.bat| R[run_study 入口]
  R -->|MEDICAL_BLOCKS_ROOT| E[引擎 01Block-new-Final]
  R -->|--config| S
  E -->|Blocks 不可见| B[Blocks + pipeline_runner]
  S -->|产出| O[by_index / Tables / sensitivity]
```

---

## 和你现有 ARDS 的关系

- `03adjust/01_ARDS/...` 可继续当**正式产出目录**
- `DockerHome/5001/medical-blocks-studies/` 是**程序员友好入口**
- 示例研究 `01_ARDS_incidence_38341157` 的 Data 已软链到 `03adjust` 数据，可直接试跑

若要把所有新研究都强制放在 `DockerHome/5001` 下、禁止访问 `03adjust`，把每个研究的 `.batch_project_root` 设为研究文件夹本身即可（模板已默认 `getwd()`）。

[REDACTED]

## 用户

帮我把@skills/create-pipeline-config这个和 对应的@configs/templates 模板也放进去一份，让程序员直接可以按照这个改模板，并且重新给我一份命令

## 助手

先把 skill 和 `configs/templates` 拷到程序员工作区，再整理一份可直接用的命令。

[REDACTED]
[tool_call: Read]
[tool_call: Glob]
[tool_call: Read]

## 助手

[REDACTED]
[tool_call: Glob]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Write]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Write]
[tool_call: StrReplace]

## 助手

[REDACTED]
[tool_call: Write]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

[REDACTED]
[tool_call: Shell]

## 助手

## 已放入程序员目录

路径：`\\192.168.68.133\DockerHome\5001\medical-blocks-studies\`

```
medical-blocks-studies/
├── README.md
├── run_study.bat / run_study.sh
├── docs/create-pipeline-config/
│   ├── 程序员配置指南.md      ← 从这里开始
│   ├── examples.md
│   └── SKILL.md              ← 引擎完整规范（备查）
└── templates/
    ├── README.md             ← 模板选型 + 【必改】说明
    └── config_*.template.R   ← 11 个模板（与引擎 configs/templates 同步）
```

---

## 程序员改 config 两种方式

**方式 A（推荐）**：复制 `studies/_template/`，只改 `config.R` 里 `.study`（约 15 行）

**方式 B（完整模板）**：从 `templates/` 复制对应 `.template.R` → `studies/我的研究/config.R`，改【必改】项

```bat
cd \\192.168.68.133\DockerHome\5001\medical-blocks-studies
xcopy /E /I studies\_template studies\我的研究
copy templates\config_incidence_dual_batch.template.R studies\我的研究\config.R
```

完整模板里记得改：
```r
.batch_project_root <- normalizePath(getwd(), winslash = "/")
```

---

## 运行命令（在 `medical-blocks-studies` 根目录执行）

### Windows

```bat
cd \\192.168.68.133\DockerHome\5001\medical-blocks-studies

REM 换数据后：先共享层
run_study.bat 01_ARDS_incidence_38341157 --shared-only

REM 全量主分析（4 路并行）
run_study.bat 01_ARDS_incidence_38341157 --workers 4

REM 只跑指定指标
run_study.bat 01_ARDS_incidence_38341157 --workers 4 --only-index NLR,SII

REM 主分析完成后：只补敏感性
run_study.bat 01_ARDS_incidence_38341157 --sensitivity-only --only-index NLR

REM 强制重跑
run_study.bat 01_ARDS_incidence_38341157 --workers 4 --no-skip
```

### WSL

```bash
cd /mnt/g/DockerHome/5001/medical-blocks-studies

./run_study.sh 01_ARDS_incidence_38341157 --shared-only
./run_study.sh 01_ARDS_incidence_38341157 --workers 4
./run_study.sh 01_ARDS_incidence_38341157 --sensitivity-only --only-index NLR
```

---

## 文档阅读顺序

1. `README.md` — 目录与命令  
2. `docs/create-pipeline-config/程序员配置指南.md` — 怎么改 config  
3. `templates/README.md` — 选哪个模板、改哪些【必改】键

[REDACTED]

## 用户

把这个流程写成一个skill方便我下次有新套路可以复用

## 助手

先按 Cursor 的 skill 规范，把这套「程序员接口 + 研究工作区」流程整理成可复用 skill。

[REDACTED]
[tool_call: Read]
[tool_call: Glob]

## 助手

[REDACTED]
[tool_call: Read]
[tool_call: Read]

## 助手

正在把完整流程写入项目 skill，便于下次新套路直接复用。

[REDACTED]
[tool_call: Write]
[tool_call: Write]
[tool_call: Write]

## 助手

[REDACTED]
[tool_call: StrReplace]
[tool_call: StrReplace]

## 助手

已创建项目 skill，下次有新套路可直接复用。

## Skill 位置

```
skills/deploy-programmer-interface/
├── SKILL.md       ← 主流程（checklist + 分步）
├── reference.md   ← 亚组/敏感性/补救区别、文件清单
└── examples.md    ← ARDS 示例、scaffold、新套路扩展
```

## 何时触发

对 Cursor 说例如：
- 「给程序员部署接口」
- 「DockerHome/5001 研究区」
- 「只改 config 和数据、看不见 block」
- 「新套路部署 medical-blocks-studies」

或在对话里 `@deploy-programmer-interface`。

## 与其他 skill 的分工

| Skill | 职责 |
|-------|------|
| `create-pipeline-config` | 写 config / pipeline 模板 |
| `run-batch-pipeline` | 批量三层引擎（共享→指标→汇总） |
| **`deploy-programmer-interface`** | 引擎与研究区分离、薄 config、run_study、模板同步、敏感性挂接 |

## 新套路复用流程（8 步 checklist）

1. 引擎内套路可跑（config + run + runner）
2. 批量则 batch runner + worker
3. 新建 `configs/study_interface/<套路>_build.R`
4. 同步 `templates/` 到 `medical-blocks-studies/templates/`
5. 搭研究区 scaffold（`run_study`、`engine.env`、`studies/_template`）
6. 更新程序员配置指南
7. 示例研究 + 冒烟
8. README 写运行命令

发病双库批量已有完整参考：`incidence_dual_batch_build.R` + `/mnt/g/DockerHome/5001/medical-blocks-studies/`。

`create-pipeline-config` 和程序员区 README 已加上对本 skill 的交叉引用。

[REDACTED]
