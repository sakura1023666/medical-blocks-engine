# 分析套路决策树：环境毒物 → 桥本 DN（Feiler 2026 方法迁移）

对抗阅读：`adversarial_lit_reading/rounds/A_tree_round2_revised_paper_061_Q*.md`（Q1–Q8 均 PASS）  
文献：Feiler et al., Environ Res 2026（邻苯 × 儿童疫苗抗体）  
数据：`G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/data/RawData`  
图键：`…/reports/fig_table_keymap_feiler2026_to_hashimoto_DN.md`

## 地基判定

| 项 | 结论 |
|----|------|
| 地基 | **发病**（暴露 → 是否发生桥本 `DN`） |
| 路径 | **3A**：发病地基 + 环境算法后缀；**Block 按方法进夹**（02 组装/加和、06 UV、08 VIF、84 DAG、18 亚组森林；35/38/39 仅 qgcomp/BKMR/单毒物等） |
| 后缀 | 单毒物 logistic、加和、分层、qgcomp、BKMR；缺块在**对应方法夹**接着序号，**禁止**一律塞进 `35_environment`，**不新开地基** |
| 停 | 无 |

## 用户锁定

1. 严格 **A**：主结局 = `DN`（0/1）；`LBXATG`/`LBXTPO` 仅定义/描述（与 DN 高度同源，不作第二主结局）。  
2. **Fig.2** = 父系/功能 **加和暴露 → DN**（原文 S4–S8 升主文；脚注 **exploratory**）。  
3. 一个图/表角色尽量不缺；双抗体面板全部改为单 DN。  
4. **协变量路径（用户 2026-11-30 改）**：**单因素 → VIF → DAG**（不用原文「纯 DAG 最小充分集」直接定模）。

### 协变量三步（锁定）

```text
候选池（列审阅后）
  → 硬排除（全程不得进 UV/VIF/DAG/Model）：
       · 疾病相关：DN、LBXATG、LBXTPO，及其他甲状腺/桥本泄漏列（analysis_exclusion$disease_vars）
       · 暴露相关：全部入模毒物列、加和暴露列、尿肌酐校正用暴露原料（analysis_exclusion / 暴露成分闭包）
  → ① 单因素：候选对 DN 的 UV logistic，按 P 阈值初筛
  → ② VIF screen：初筛集去共线 → VIF-pass
  → ③ DAG 收口：VIF-pass 上最小充分集裁剪
       · **强制保留 Age + Gender（或 Sex）**（即使用户 UV 不显著也保留）
       · 踢对撞/中间变量
  → 终末调整集 = 全主分析统一 Model（单毒物 / 加和 / qgcomp / BKMR / 分层层内）
```

- Methods 必须写实三步 + 强制 Age+Gender + 疾病/暴露硬排除。  
- 终末集与筛选轨迹落盘表。  
- 与原文差异：原文偏纯 DAG；本课题 UV→VIF→DAG，属预期改编。

## 纳排（Figure 1 / attrition）

在原文精神上落地到桥本队列，并**额外强制**排除无权重、无尿肌酐者：

```text
1. 起点：可链接 baseline ∩ 结局 CSV（有 SEQN / DN）的人群
2. 对齐原文类步骤（按本库改写标签，禁止假池层）：
   - 暴露关键列 / 结局 DN 缺失 → 排除（完整可得）
   - （若做年龄窗）年龄不合格 → 排除；否则 Methods 写明未限制儿童窗
   - 种族等本课题是否限制：默认不照搬原文仅 White/Black/Hispanic，除非用户另定
   - IQR×3 离群（若启用，与原文一致可配）→ 排除
3. 【本课题新增·强制】
   - 主分析权重缺失或 ≤0（默认 WTSVOC2Y；缩放后 new_weight 同规）→ 排除；Exclude 框写权重名与 n（含 0）
   - 尿肌酐缺失或 ≤0（UrineCreatinine）→ 排除；Exclude 框写明（含 0）
     （即使某周期/某人只有血清暴露、无尿项：因主分析含尿暴露校正链，仍按课题统一要求排除无尿肌酐者）
4. 入分析集后：LOD/缺失筛具体毒物；再 Table1 / 建模
```

- `config$attrition$steps` 必须写实上述步骤；`outcome_breakdown = TRUE`（DN 病例/对照分叉）。  
- 禁止 Exclude 写成 Incomplete covariates 却实为权重/肌酐/结局缺失。

## 分析顺序

```mermaid
flowchart TD
  A[合并 baseline + 结局CSV + enviroment-factors] --> A1[纳排: 缺暴露/结局]
  A1 --> A2[纳排新增: 无权重或权重非正]
  A2 --> A3[纳排新增: 无尿肌酐或非正]
  A3 --> B[LOD/缺失筛暴露 + 尿肌酐相除校正]
  B --> C[完整病例或按缺失率决定MI m=5]
  C --> D[Table1 基线+DN患病率 按性别/种族]
  D --> Cov[协变量: 单因素 → VIF → DAG 收口]
  Cov --> E[单毒物 logistic OR + FDR 总体与分层]
  E --> F[Fig1 森林]
  E --> G[加和暴露 logistic → Fig2 exploratory]
  G --> H[相关热图 FigS2 + DAG FigS3]
  H --> I[qgcomp 混合物 → Fig3 + TableS5 分层]
  I --> J{事件数/收敛门控}
  J -->|过| K[BKMR → Fig4 + PIP/Rhat 表]
  J -->|不过| L[BKMR降级探索或跳过并写Methods]
  K --> M[S4-S17 / S1-S7 角色齐全]
  L --> M
```

## 对抗阅读采纳的边界（chosen）

- 效应量：原文 `%` → **OR (95% CI)**（log2 暴露倍增或每 IQR，config 锁一种）。  
- 协变量：**单因素 → VIF → DAG 收口**（用户改）；**强制 Age+Gender**；终末集统一用于主分析；ATG/TPO 与暴露列不进协变量。  
- **尿肌酐校正（用户锁定，对齐原文）**：凡 **尿液** 暴露（`URX*` 等）在 log 变换前做 **浓度 ÷ 尿肌酐**（本库 `UrineCreatinine` / 等价列）；血清暴露（`LBX*`）**不做**尿肌酐相除。肌酐作稀释校正，**默认不作为回归调整协变量**（除非 DAG 收口另有充分理由）。  
- **调查权重（用户 2026-11-30 按引擎建议锁定）**  
  - 原文 Methods 未写清权重名，仅 Discussion 提及 applied。  
  - 本库有 `WTSVOC2Y` / `WTSC2YR` / `WTMEC2YR` + `SDMVSTRA`/`SDMVPSU`。  
  - **主分析默认**：入模暴露以尿 **VOC 代谢物**为主 → 权重 **`WTSVOC2Y`**；多周期缩放  
    `new_Weight = WTSVOC2Y / C`（C = 合并的 2 年周期数；Methods 写死 C 与周期列表）。  
  - 若 LOD 后最终入模池转为金属/综合环境子样本为主 → 主权重改为 **`WTSC2YR / C`**（同一套缩放规则）。  
  - **敏感性**：`WTMEC2YR / C`（及必要时 `WTSC2YR`↔`WTSVOC2Y` 对换）。  
  - survey design：`ids = SDMVPSU`，`strata = SDMVSTRA`，`weights = new_Weight`。  
  - 权重缺失或 ≤0 → 剔除；Fig1/attrition 记账（即使 n=0 也写框）。  
  - 缺设计列则不假装加权，Limitations 写明。
- 加和：标 **post hoc / exploratory**（即使用户升 Fig.2）。  
- BKMR：先事件数/收敛门控；失败则探索或省略，不硬报确证。  
- 横断面：只写关联。

## Block 组织铁律（用户纠正，全项目按此执行）

**按「方法」进对应 `Blocks/<序号>_<方法>/`，禁止把组装/加和/UV/VIF/DAG/森林一律塞进 `35_environment`。**  
`35–42` 只放**环境暴露专用算法**（qgcomp/BKMR/单毒物 glm/LOD 等）；通用清洗、单因素、VIF、亚组、DAG 走地基方法夹。

### 直接复用

| 方法步骤 | 文件夹 | register_block（优先） |
|----------|--------|------------------------|
| 列对齐 | `01_column_mappings` | 既有 mapping 块（若需） |
| 硬排除疾病/暴露 | `03_imputation` | `analysis_exclusion` |
| 插补 | `03_imputation` | `imputation` |
| Table1 | `04_baseline` | `baseline_binary` / `baseline_nhanes` |
| **单因素 UV** | `06_univariate` | `univariate_incidence_binary` / `univariate_nhanes` |
| **VIF** | `08_vif` | `multicollinearity_screen` / `multicollinearity_final` |
| 相关热图 | `09_correlation` 或环境 descriptive | `correlation` / `voc_correlation` |
| **分层 OR / 森林** | `18_subgroup` | **优先复用** `subgroup_environment_or`；不够再在 `18_subgroup/` 接着序号补森林图块 |
| LOD / 暴露变换 / 离群 | `35_environment/prep|single` | `environment_lod_screen`、`environment_single_exposure_transform`、`remove_outliers` |
| 单毒物主回归 | `35_environment/glm` 或 `36_environment_glm` | `glm_environment_quartile` / `exwas_unweighted` |
| qgcomp | `35_environment/qgcomp` / `39_*` | `qgcomp_environment` |
| BKMR | `35_environment/bkmr` / `38_*` | `bkmr_fit`、`bkmr_analysis` |

### 需要新建（按方法夹接着序号；不堆进 environment prep）

| 新能力 | 正确落点 | 拟文件名 |
|--------|----------|----------|
| 桥本数据组装（baseline+结局+暴露） | **`02_data_clean/`** | `04block_hashimoto_env_assemble.R`（现有到 03） |
| 化学族/功能加和衍生 | **`02_data_clean/`** | `05block_environment_parent_sum.R` |
| UV 后写出协变量初筛集（若现有 UV 块不够写盘） | **`06_univariate/`** | `05block_…` 薄扩展或 config 驱动复用，**不新建 environment 收口大杂烩** |
| VIF 后衔接 | **`08_vif/`** | 复用为主；缺导出再 `03block_…` |
| **DAG 收口 + Fig.S3 绘图** | **新开方法夹 `84_dag/`**（当前最大套路号 83） | `01block_dag_minimal_adjust.R`（强制 Age+Gender；在 VIF-pass 上裁最小充分集）+ 必要时 `02block_dag_draw.R` |
| Fig.1 分层森林（若 `subgroup_environment_or` 只有表无图） | **`18_subgroup/`** | `16block_subgroup_environment_or_forest.R`（接着 15） |

### 协变量链在 pipeline 中的位置（方法夹顺序）

```text
02 assemble / parent_sum
  → 03 analysis_exclusion（疾病+暴露硬排除）→ imputation
  → 04 Table1
  → 06 univariate（UV 初筛）
  → 08 vif（VIF-pass）
  → 84 dag（DAG 收口；强制 Age+Gender；输出终末调整集）
  → 35/36/38/39 单毒物 / qgcomp / BKMR（吃终末调整集）
  → 18 subgroup（分层表/森林 Fig.1）
```

### 本课题默认不用

- WQS（原文无；除非你另加敏感性）  
- ERS / omics / target  
- 预后 Cox 全套  

公开代码：原文未见 GitHub；缺口按上表方法夹自建。

## 交付入口（确认后写）

- config：`…/environment_v2_42248383/config_environment_hashimoto_feiler2026.R`  
- run：`run/environment/` 或 `run/environment_exwas/` 下 batch+worker（并行 `--shared-only` → `--workers`）  
- 飞书：`run/feishu/` + base `RBjfb2iwmamW14s4WhKcS7kwnie`  
- Rscript：`"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"`

## 交付（已落盘，2026-11-30）

- [x] 地基=发病 + 环境后缀  
- [x] 严格 A + Fig.2 加和升格 exploratory  
- [x] 协变量=单因素 → VIF → DAG；强制 Age+Gender；疾病/暴露硬排除  
- [x] 尿肌酐：尿暴露相除校正；血清不做；**纳排排除无/非正尿肌酐**  
- [x] 权重：主 `WTSVOC2Y/C`（池偏金属则 `WTSC2YR/C`）；敏 `WTMEC2YR/C`；**纳排排除无/非正权重**  
- [x] 图/表键对照可执行  
- [x] Block：`02_data_clean/04|05` + `84_dag/01`；基线 `baseline_pipelines.json` environment 已对齐  
- [x] config：`…/environment_v2_42248383/config_environment_hashimoto_feiler2026.R`  
- [x] run：`run/environment/run_environment_hashimoto_feiler2026_batch.R`  
- [x] 飞书：`run/feishu/run_feishu_mark_hashimoto_env_feiler2026.R`（base `RBjfb2iwmamW14s4WhKcS7kwnie`）  

## 跑法

```bash
"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  run/environment/run_environment_hashimoto_feiler2026_batch.R --shared-only
"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  run/environment/run_environment_hashimoto_feiler2026_batch.R --workers auto
```

