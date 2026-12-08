# OAScore 项目文档

**项目定位：** 复合暴露 **OAScore** 与 **骨关节炎（OA）患病** 的横断面关联研究；NHANES 估计关联，HRS 外验关联方向。  
**OAScore 角色：** 因无合适现成复合指标而 **数据驱动构建的暴露变量**，非独立「评分工具开发」项目。  
**发现队列：** NHANES（复杂抽样加权，主分析）  
**验证队列：** HRS 2008（固定 NHANES 系数，**IPTW + 调整后 OR 外验**；不算 AUC）  
**最后更新：** 2026-06-03（目录定稿：RDATA → Step00 → Step01_0_MI → Step01；建分 2026-06-03 重跑）  
**NHANES 代码根目录：** `New Code-NHANES-weight/`（建分 ✅ | 主分析待按新流程重跑）

---

## 项目定位与叙述顺序（重要）

| 维度 | 说明 |
|------|------|
| **研究问题** | 复合暴露 OAScore 与 OA **患病率**是否相关 |
| **主终点** | NHANES / HRS 中 **调整后 logistic OR**（Model 1） |
| **次要支撑** | 暴露构建过程（Step 1–4 详述）、文献复合指标对比（Step 5，说明为何自建暴露） |
| **代码执行顺序** | Step00 暴露构建 ✅ → 主分析 + 外验 + 敏感性 + Table 1 ✅ → **序号表 Table 1–3 / S1–S10** ✅ |
| **论文 Methods 顺序** | ① 设计与人群 → ② 结局 → ③ **统计模型（主分析）** → ④ **OAScore 构建（完整专节，不简略）** → ⑤ HRS 外验 |
| **论文 Results 顺序** | ① **主分析 OR 表（NHANES + HRS）** → ② Table 1 → ③ 暴露构建结果图/表（Step 1–4）→ ④ 补充（Step 5 对照、敏感性） |

> **构建步骤「在后面」指论文叙述**：先讲清楚「研究要回答什么、主分析怎么做」，再在 Methods 中用 **独立专节完整描述** OAScore 如何构建（见 [Part IV](#part-iv-oascore-暴露构建报告完整保留)）。  
> Part IV 六步报告 **全文保留、不得压缩**——因为是新建复合暴露，方法学可追溯性要求高。

---

# Part I  项目看板

## 1.1 完成状况总览

| 阶段 | 进度 | 说明 | 筛选 / 决策说明 |
|------|------|------|-----------------|
| **数据准备**（C01–C03） | ✅ 100% | 数据1/数据2 双轨插补与保存 | 数据1：`name_HRS` 列 `mice` 插补 → `D02a`；数据2：left join 10 合并症（不插补）→ `D02b`/`D02`；**N=57,883** |
| **Step 1** 合并症–OA 关联 | ✅ 100% | 10 个合并症均显著 | 全样本加权 logistic，**P&lt;0.05** 纳入；10/10 显著 → 供 Step 3 作 LASSO **结局**（gout 仍可分析，但 Step 3 因缺失 40% **不作 LASSO 结局**） |
| **Step 2** 共有变量去冗余 | ✅ 100% | 12 → 9 个候选特征 | 双库共有连续变量 Spearman 去冗余（\|r\|≥0.7）：**剔除 Waist_circumstance**（与 BMI \|r\|=0.89）、**Weight**（与 BMI \|r\|=0.85）、**SBP**（与 PP \|r\|=0.76）；保留 9 个供 Step 3 |
| **Step 3** OA 亚组 LASSO | ✅ 100% | 最终 3 特征已确定 | 仅 **OA 亚组 N=6,208**；9 合并症为结局 × 9 候选为预测，1000 次 bootstrap LASSO；各结局 Top-3 **交集为空** → **并集频率 Top-3 兜底**：**Age、Total_Cholesterol、HbA1c** |
| **Step 4** 加权 logistic 建分 | ✅ 100% | OAScore 公式与系数已固化 | 数据2 继承数据1 插补后三因子；CC 检查 Age+TC+HbA1c + 权重/设计 → **N=57,883**（**未因三因子缺失删人**）；`svyglm` 估 β，z 标准化加权求和 |
| **Step 5** ROC + DeLong | ✅ 100% | 与文献复合指标对比完成 | 与 Step 4 **同一批 57,883 人**；对照 **OBSCORE 型 ABIL_WHtR、ABIL、CRI-I、CRP/HDL、WHtR、MetS 计数、WWI、等权三因子** |
| **Step 6** HRS 外验（C12） | ✅ 100% | HRS 固定系数 **OR 外验** | N=**5,549**；Model 1 IPTW OR **1.49 (1.23–1.80)**，外验通过 |
| **第 5 步** 单因素→VIF→OR（C20/C11） | ✅ 100% | NHANES 主分析 | N=**57,883**；Model 1 OR **2.75 (2.65–2.85)**，协变量 **Gender + Race** → **Table 2 / S7** |
| **Table 1**（C14） | ✅ 100% | 双库基线 | NHANES 57,883；HRS 5,549 → **Table 1** |
| **敏感性**（C13） | ✅ 100% | 暴露变体 / 纳入排除 | S1 三因子 vs 两因子；S2 周期留出待修复 → **Table S8** |
| **亚组 / RCS**（C16/C17） | ✅ 100% | Model 1 分层 + 剂量反应 | N=57,883 → **Table S9 / S10** |

**Step00 暴露构建（C01–C10）：✅ 已完成**

**当前阶段：** 2026-06-01 `RUN_完整重跑.R` 全流程跑通；**13 张序号表**已导出至 `tables_numbered/`。

**一键重跑：** `RUN_完整重跑.R`；断点：`RUN_续跑_C11起.R`、`RUN_续跑_C13起.R`。

**数据筛选与各步样本量：** 见 [§1.2 各步最新结果](#12-各步最新结果2026-06-01-完整重跑) 与 [§2.2](#22-数据与样本流转各步筛选说明)。

---

## 1.2 各步最新结果（2026-06-01 完整重跑）

> 数值来源：`Step*_validation_summary.txt`、`Step_Main_*_summary.txt`、`Table *.csv`（`Step00_Score/`）。  
> 论文用表：`tables_numbered/Table 1–3`、`Table S1–S10`（见 `Table_manifest.csv`）。

| 步 | 脚本 | N | 核心结果 | 序号表 |
|:--:|------|---|----------|--------|
| **0** | C01→C03 | 57,883 | 数据1 插补 → D02a；数据2 +10 合并症 → D02；OA 6,208 / No-OA 51,675 | **S1** |
| **1** | C04 | 57,883* | 10/10 合并症与 OA 显著；OR 1.76–3.16（高血压最高 3.16） | **S2** |
| **2** | C05 | 57,883 | 共有连续变量 12→9；剔除 Waist、Weight、SBP | **S3** |
| **3** | C06 | 6,208† | LASSO 9 结局×9 预测；交集空 → **Age, TC, HbA1c** | **S4** |
| **4** | C07 | 57,883 | OAScore = 0.0619·z(Age) − 0.0190·z(HbA1c) + 0.0008·z(TC)；57883/57883 可算分 | **S5** |
| **5** | C08 | 57,883 | OAScore AUC **0.750 (0.744–0.755)**；DeLong 优于 8 个对照 | **S6** |
| **5.2–5.4** | C20 | 57,883 | 单因素 14 项阳性；VIF 通过 11 项；Model1=Gender+Race；Model2=9 项 | **S7** |
| **5.5** | C11 | 57,883 | Crude OR 2.92；**Model 1 OR 2.75**；Model 2 OR 2.87 | **Table 2** |
| **5.1** | C14 | 57,883 / 5,549 | 双库基线特征 | **Table 1** |
| **6** | C12 | 5,549 | Model 0 OR 1.34；**Model 1 OR 1.49**（IPTW）；外验通过 | **Table 3** |
| **—** | C13 | 57,883 | S1：三因子 OR 2.75 vs 两因子 1.91；S2 周期留出 NA（待修复） | **S8** |
| **—** | C16 | 57,883 | 亚组 Model 1：如 Age&lt;65 OR 4.03，≥65 OR 1.04（P<sub>inter</sub>&lt;0.001） | **S9** |
| **—** | C17 | 57,883 | RCS Model 1：P<sub>overall</sub>&lt;0.001，P<sub>nonlinear</sub>&lt;0.001 | **S10** |

\* Step 1 各合并症因自身缺失，N 略低于 57,883（如 gout N=34,661）。  
† Step 3 仅在 OA 亚组内运行。

**NHANES 主结论（Model 1）：** OAScore 每增加 1 SD，OA 患病 OR = **2.75 (2.65–2.85)**，P &lt; 0.001（调整 Gender、Race）。  
**HRS 外验（Model 1）：** OR = **1.49 (1.23–1.80)**，P &lt; 0.001（IPTW；调整 Age、Gender、BMI、Smoke）。

---

# Part II  项目概述与研究逻辑

## 2.1 项目概述

| 项目 | 内容 |
|------|------|
| **研究类型** | 横断面；OA **患病**关联（不写「发病」） |
| **暴露** | **OAScore**（NHANES 数据驱动构建的复合指标，HRS 固定同一公式） |
| **结局** | 骨关节炎患病（OA vs No_OA） |
| **主分析** | NHANES 复杂抽样加权 logistic；HRS IPTW + logistic |
| **主结果** | NHANES Model 1 OR **2.75 (2.65–2.85)**；HRS Model 1 OR **1.49 (1.23–1.80)** |
| **暴露构建** | Step 1–4 完整记录于 [Part IV](#part-iv-oascore-暴露构建报告完整保留)（论文 Methods 专节，不简略） |
| **参考思路** | Demircan OBSCORE（合并症驱动 LASSO → 稀疏复合暴露）；本项目以 **关联+外验** 为主，非纯判别模型开发 |
| **指标配置** | `indexStrategy.R`（`initConfig.R` 自动加载） |

## 2.2 数据与样本流转（各步筛选说明）

以下按**时间顺序**说明：每一步用了哪批人、符合什么条件、删掉了什么、为何取该子集。样本量以当前流水线实际跑通结果为准。

### 阶段 0：C01 插补与统一变量 → N = 57,883

**两套数据：**

| 数据集 | 内容 | 用途 |
|--------|------|------|
| **数据 1** | `name_HRS` 统一列 + OA 结局 + 权重 | 暴露–结局关联（Table 1、单因素、VIF、多因素、HRS 外验协变量池） |
| **数据 2** | 数据 1 + 10 项 OA 相关合并症 | OAScore 构建（Step 1–3 合并症/LASSO） |

| 操作 | 条件 / 原因 | 结果 |
|------|-------------|------|
| 读入 `D04_dabiao_NHANES` | NHANES 多周期合并后的清洗大表 | 起始为全周期合并样本 |
| 保留 `name_HRS` 列 + `SEQN` + 权重列 | 只保留与 HRS **变量名、定义一致** 的分析列 | **数据 1**（`dabiao_hrs`） |
| **删除**缺失率 &gt; 50% 的列 | `missing.percent > 0.5` 的变量整列剔除 | 极高缺失变量不进插补 |
| **`mice` 插补数据 1**（m=1） | 连续 pmm、分类 cart；**不插补**：`SEQN`、结局、权重 | 数据 1 协变量缺失被插补 |
| **left join 10 项合并症** | `nhanes_oa_clinical_comorbidities.csv`，按 `SEQN` | **数据 2**；**合并症不插补** |
| 写入权重 | `new_weight = WTMEC2YR / 10`（10 个 `Source_File` 周期） | 两套数据均含权重 |

**本阶段输出：**

| 文件 | 说明 |
|------|------|
| `D02a_NHANES_HRS_harmonized_After_IM.RData` | **数据 1**：HRS 统一 + 插补 + 权重 |
| `D02b_NHANES_with_comorbidities_After_IM.RData` | **数据 2**：数据 1 + 10 合并症 |
| `D02_NHANES_OA_Score_After_IM.RData` | 同数据 2（兼容 Step 1–4 旧脚本） |

**N = 57,883**（OA 6,208 / No-OA 51,675）。

---

### Step 1：合并症–OA 关联 → 筛选「显著合并症」

| 项目 | 说明 |
|------|------|
| **分析人群** | D02 全样本 **N = 57,883**（加权 logistic） |
| **逐合并症子集** | 每个合并症单独去掉该变量 **NA** 的个体后再拟合；故各合并症 N 略不同 |
| **纳入标准** | 加权 logistic：OA 为结局，合并症为暴露；**P &lt; 0.05** 视为与 OA 显著相关 |
| **结果** | **10/10** 合并症均显著 → 全部进入 Step 3 的 LASSO **结局池** |
| **特殊** | **gout** 在 Step 1 仍可分析（N ≈ 34,661，缺失 40%），OR 显著；但 Step 3 因缺失过高**不再作为 LASSO 结局** |

**本阶段输出：** 显著合并症名单（`D04_Step1_*`）→ 供 Step 3 作结局变量。

---

### Step 2：Spearman 去冗余 → **12 个共有连续变量 → 保留 9 个**

| 项目 | 说明 |
|------|------|
| **候选池** | NHANES ∩ HRS **共有连续变量** 共 **12 个** |
| **方法** | Spearman \|r\| ≥ **0.7** 时剔除平均相关更高者 |
| **剔除** | Waist_circumstance（\|r\| vs BMI = **0.892**）、Weight（**0.848**）、SBP（**0.761**） |
| **保留 9 个** | Age, BMI, CRP, DBP, HbA1c, HDL_C, Height, PP, Total_Cholesterol |

**本阶段输出：** `step2_features`（9 个）→ 供 Step 3 作 **预测变量池**。

---

### Step 3：OA 亚组 LASSO → 确定 3 个入模特征

| 项目 | 说明 |
|------|------|
| **分析人群** | **仅 OA 患者** N = **6,208**（D02 中 `Disease_Group == OA`） |
| **结局（Y）** | Step 1 显著的 **9 项**合并症（**排除 gout**：缺失 40%，不稳定） |
| **预测（X）** | Step 2 保留的 **9 个**连续变量 |
| **方法** | 1000 次 bootstrap LASSO；每个合并症取入选频率 **Top-3**；再求交集 |
| **交集** | **为空**（不同合并症对应不同特征组合） |
| **兜底规则** | 并集频率 **Top-3** → **Age, Total_Cholesterol, HbA1c** |
| **原因取 OA 亚组** | 参考 OBSCORE：在目标病组内看哪些指标与多种合并症模式相关，而非在全人群直接对 OA 做 LASSO |

**本阶段输出：** 最终 3 特征（`D07_Step3_*`）→ 供 Step 4 建分。

---

### Step 4：全样本加权 logistic 建分 → N = **57,883**

| 项目 | 说明 |
|------|------|
| **分析人群** | D02（数据2 = 数据1 插补后 + 10 合并症） |
| **complete case** | Age、Total_Cholesterol、HbA1c + 结局 + `new_weight` / PSU / STRA 完整 |
| **排除** | **0 人**（相对 57,883；三因子已在 C01 数据1 插补中补齐） |
| **子集构成** | OA **6,208** / No-OA **51,675** |
| **模型** | `svyglm(OA ~ Age + TC + HbA1c)` + 复杂抽样权重 |
| **OAScore** | 各变量 z 标准化（μ/σ 来自本建模样本 57,883）× logistic β 求和 |

> **历史说明：** 改版前若 Step 4 读未插补的 D02，三因子原始缺失约 **2,728** 人，建分 CC 为 **53,155**。当前流水线已统一为插补后 **57,883**。

**本阶段输出：** `OAScore_coefficients_NHANES.csv`（固定 β 与 μ/σ）、带 OAScore 列的 `D08_*`。

---

### Step 5：NHANES 内部 ROC / DeLong → N = **57,883**

| 项目 | 说明 |
|------|------|
| **分析人群** | 与 Step 4 **完全相同**（N = 57,883） |
| **比较对象** | OAScore vs 文献/内部复合指标（公平比较：全部指标 complete case 仍为 57,883） |
| **用途** | 内部判别力验证；**非主终点** |

**本阶段输出：** AUC 表、DeLong P 值（`D09_*`、`Table Step5-*`）。

---

### Step 6：HRS 固定系数外验 → NHANES 57,883 + HRS **5,549**

| 队列 | 筛选 | 说明 |
|------|------|------|
| **NHANES** | 与 Step 4/5 一致，N = 57,883 | 复杂抽样加权；OAScore 用 Step 4 固定系数 |
| **HRS** | Age、TC、HbA1c、OA 结局 **complete case** → N = **5,549** | **不重估 β**；z 仍用 NHANES 的 μ/σ |
| **HRS 加权** | IPTW（OAScore 以 NHANES 中位数 −0.0038 分高/低；分母调整 Age、Gender、BMI、Smoke） | 平衡 OAScore 高低组协变量 |

**本阶段输出：** NHANES AUC + OR、HRS OR 外验（`D10_*`、`Table Step6-*`）、`D08_HRS_with_OAScore.RData`。

---

### 样本量一览（自原表至最终分析）

```
D04 清洗大表（多周期）
    ↓ 第2步：name_HRS 对齐
    ↓ 第3步：数据1 插补 → D02a
57,883（数据1，无 10 合并症）
    ↓ 第4.1步：left join 10 合并症 → D02b
57,883（数据1 插补 + 数据2 合并症）
    ↓ 第4.3–4.6：Step1–4 建分（CC：三因子+权重/设计）
57,883（Step 4/5 建分 + AUC）          ← 与主分析同 N
    ↓ 第5步主分析：D02a + 公式 OAScore
57,883（Table 1 / 单因素 / VIF / OR）
    ↓ 第6步 HRS 外验
 5,549（HRS，三因子 complete case）
```

---

## 2.3 定稿代码流程（RDATA → Step00 → Step01_0_MI → Step01）

| 阶段 | 目录 | 内容 | 脚本 | 产出 |
|------|------|------|------|------|
| 清洗 | `RDATA` | baseline + OA | `C01_CleanData`【一】 | `D04` |
| 清洗 | `RDATA` | HRS 统一 + OAScore | `C01_CleanData`【二】 | `D05` |
| 建分 | `Step00_Score` | Step0–5（独立插补） | `RUN_仅OAScore建分.R` | 系数 CSV、`D02`/`D08` |
| 主分析插补 | `Step01_0_MI` | m=1，不插 OAScore/三成分 | `C01_MI.R` | `RDATA/D01` |
| 描述 / 筛选 | `Step01_Tableone` | Table1、ROC、VIF | C01→C00→C04→C05→C03 | — |
| 主分析 OR | `Step02_Logistic` | 三模型 | `C01_LogisticCode` | Table 2 |
| 扩展 | Step06/03/07 | 亚组、RCS、敏感性 | 各 C01 | S8–S10 |

一键入口：`New Code-NHANES-weight/RUN_原版流程_NHANES.R`（`RUN_CLEAN` + `RUN_MI` + Step01 之后）。

> **归档说明：** 原 `Step00_Score/_archive_主分析/` 内 `RUN_完整重跑.R`（C11–C20 一体）为 2026-06-01 历史流程，**非当前定稿**；序号表 `tables_numbered/` 仍可作为论文参考，重跑后需更新。

### 2.3b 旧版 Step00 一体流程（归档，勿再跑）

| 大步骤 | 内容 | 关键脚本 |
|--------|------|----------|
| **5.1–5.5** | Table1 / OR | `_archive_主分析/` C14、C20、C11 |
| **6** | HRS 外验 | C12 |
| **—** | 序号表 | `tables_numbered/`（归档输出） |

**序号表映射（`tables_numbered/`）：**

| 序号 | 来源脚本 | 内容 |
|------|----------|------|
| **Table 1** | C14 | 双库基线 |
| **Table 2** | C11 | NHANES 三模型 OR |
| **Table 3** | C12 | HRS 外验 OR |
| **Table S1** | C01 | 数据1 插补与 HRS 统一 |
| **Table S2–S6** | C04–C08 | Step1–5 建分 / AUC |
| **Table S7** | C20 | 单因素 / VIF / 多因素筛选 |
| **Table S8–S10** | C13 / C16 / C17 | 敏感性 / 亚组 / RCS |

清单文件：`tables_numbered/Table_manifest.csv`

**第 5 步模型定义：**

- **Crude：** `OA ~ OAScore_z`
- **Model 1：** `OA ~ OAScore_z + intersect(baseline_pool, vif_covs)`  
  baseline_pool = Age, Gender, Race, Education, Marital_status（**取交集，不强制**）
- **Model 2：** `OA ~ OAScore_z + model2_covs`（5.4 多因素 P&lt;0.05）

---

| 步骤 | 符合 / 保留条件 | 剔除或不用 | 取用的子集/变量 |
|------|-----------------|------------|-----------------|
| C01 | 与 HRS 共有变量；列缺失 ≤50% | 缺失&gt;50% 的列；HRS 无对应列 | 全样本 57,883 |
| Step 1 | P&lt;0.05 的合并症 | 无（10 项均显著） | 10 项 → Step3 结局池 |
| Step 2 | \|r\|&lt;0.7；双库共有 | Waist_circumstance、Weight、SBP | 9 个连续变量 → Step3 预测池 |
| Step 3 | OA 亚组；gout 不作结局 | gout 作 LASSO 结局；非 OA 个体 | Age、TC、HbA1c |
| Step 4–5 | 三因子 + 权重/设计 complete | 当前 **0**（插补后三因子齐全） | 57,883 建分 + AUC |
| Step 6 HRS | 三特征 complete；固定 NHANES 系数 | HRS 中三特征缺失者 | 5,549 外验 |

## 2.4 研究逻辑

```
NHANES（全样本 + OA 亚组）
  → 合并症驱动特征发现（Step 1–3）  ✅
  → 全样本加权 logistic 估系数（Step 4）→ OAScore  ✅
  → ROC / DeLong 内部验证（Step 5，NHANES）  ✅
HRS 2008
  → 固定 NHANES 系数；IPTW logistic **OR 外验**（C12 Model 1）  ✅
双库
  → Table 1（C14）+ 主分析 OR（C11/C12）+ 敏感性（C13）  ✅
  → 亚组 / RCS / XGBoost 探索（C16/C17/C19）  ✅
  → 论文序号表 Table 1–3 / S1–S10（tables_numbered/）  ✅
```

**核心原则**

- 合并症筛选、LASSO **仅在 NHANES** 完成。
- 进入最终评分的预测变量必须是 **NHANES ∩ HRS 共有、定义一致** 的连续变量。
- 合并症分析使用 **小写列**（`hypertension` 等）；勿与 HRS 格式的 `Hypertension` / `Diabetes` 混淆。
- HRS **必须使用 NHANES 固定系数**，不可在 HRS 重估。
- **判别力（AUC/ROC）仅在 NHANES 评估**；HRS 外验只看 **IPTW logistic OR &gt; 1**。

## 2.5 业务流程图

```mermaid
flowchart TB
    subgraph prep [数据准备]
        C01[C01 插补与统一变量<br/>N=57,883]
        C03[C03 构建 svydesign 加权对象]
    end

    subgraph discovery [NHANES 特征发现]
        S1[Step1 合并症–OA 关联<br/>10/10 显著]
        S2[Step2 Spearman 去冗余<br/>11→9 特征]
        S3[Step3 OA 亚组 LASSO<br/>→ Age, TC, HbA1c]
    end

    subgraph modeling [建分与验证]
        S4[Step4 加权 logistic 建分<br/>OAScore]
        S5[Step5 ROC + DeLong<br/>NHANES 内部验证]
        S6[Step6 HRS 固定系数外验<br/>OR 外验]
    end

    C01 --> C03
    C01 --> S1
    S1 --> S2
    S2 --> S3
    S3 --> S4
    C03 --> S4
    S4 --> S5
    S5 --> S6
```

## 2.6 脚本依赖图

```mermaid
flowchart LR
    C01[C01 插补] --> C02[C02 补回权重]
    C02 --> C03[C03 加权对象]
    C01 --> C04[C04 Step1]
    C04 --> C05[C05 Step2]
    C05 --> C06[C06 Step3]
    C03 --> C07[C07 Step4]
    C06 --> C07
    C07 --> C08[C08 Step5]
    C08 --> C09[C09 Step6]
    C09 --> C10[C10 报告配图]

    style C01 fill:#d4edda
    style C02 fill:#d4edda
    style C03 fill:#d4edda
    style C04 fill:#d4edda
    style C05 fill:#d4edda
    style C06 fill:#d4edda
    style C07 fill:#d4edda
    style C08 fill:#d4edda
    style C09 fill:#d4edda
    style C10 fill:#d4edda
```

### 分步脚本一览

| 步骤 | 脚本 | 数据库 | 方法 | 关键产出 | 状态 |
|:----:|------|--------|------|----------|:----:|
| **1** | `C01_统一变量_构建评分.R` | NHANES | `mice`（pmm/cart，`m=1`）；10 合并症；权重 | `D02_*.RData`、`Table S1-*.xlsx` | ✅ |
| **2** | `C02_补回权重.R` | NHANES | 从 D04 补回抽样权重（可选） | 更新 `D02` 权重列 | ✅ |
| **3** | `C03_构建加权对象.R` | NHANES | `svydesign` | `D03_final_design_Score.RData` | ✅ |
| **4** | `C04_Step1_合并症与OA关联.R` | 全样本 | 加权 logistic，P&lt;0.05 | `D04_Step1_*` | ✅ |
| **5** | `C05_Step2_共有变量去冗余.R` | NHANES | Spearman \|r\|&lt;0.7 | `D06_Step2_*` | ✅ |
| **6** | `C06_Step3_OA亚组LASSO.R` | OA 亚组 | 1000× bootstrap LASSO；Top-3 交集/兜底 | `D07_Step3_*` | ✅ |
| **7** | `C07_Step4_加权logistic建分.R` | 全样本 | `svyglm` → β → **OAScore** | `D08_*`、系数表 | ✅ |
| **8** | `C08_Step5_ROC_DeLong.R` | NHANES | vs 文献复合指标；DeLong | ROC 表/图 | ✅ |
| **9** | `C09_Step6_双库外验.R` | NHANES+HRS | 固定系数 OR 外验；IPTW | `D10_*`、双库表 | ✅ |
| **10** | `C10_报告_配图.R` | NHANES | 报告配图 | `report_figures/Fig01–07` | ✅ |

---

# Part III  数据与运维

## 3.1 数据库与样本

> 各步删人、取子集、变量筛选的详细说明见 [§2.2](#22-数据与样本流转各步筛选说明)。

### NHANES（Step00_Score 分析集）

| 项目 | 数值 |
|------|------|
| 来源 | `RDATA/D04_dabiao_NHANES.RData` → C01 筛 `name_HRS` + 合并症 |
| 插补后 N | **57,883**（OA 6,208 / No-OA 51,675） |
| 建分 / 主分析 N | **57,883**（数据1 插补后三因子无缺失；Step 4 CC 与第 5 步主分析一致） |
| OA 亚组（Step 3） | **6,208** |
| 合并周期 | 10 个（`Source_File`） |
| 主数据 | `Step00_Score/D02_NHANES_OA_Score_After_IM.RData`（32 列，含权重） |
| 加权对象 | `Step00_Score/D03_final_design_Score.RData` |

### HRS 2008（外验）

| 项目 | 内容 |
|------|------|
| 插补后数据 | `New Code-HRS/RDATA/D01_AfterMI_Data_HRS.RData` |
| 共有变量名 | `New Code-HRS/RDATA/name_HRS.RData` |
| Step 6 分析 N | **5,549**（OA 2,095 / No-OA 3,454） |
| 带 OAScore 数据 | `New Code-HRS/RDATA/D08_HRS_with_OAScore.RData` |

> 注：HRS 代码目录名含历史后缀，与当前主指标 OAScore 无关。

## 3.2 权重说明（NHANES）

| 列 | 含义 |
|----|------|
| `WTMEC2YR` | NHANES 官方体检权重 |
| `SDMVSTRA` | 分层 |
| `SDMVPSU` | 聚类（PSU） |
| `new_weight` | **合并权重** = `WTMEC2YR / 10`（10 个周期） |

- `D02` 已含上述 4 列（C01 或 C03 写入）。
- Step 1、Step 4、Step 6（NHANES 臂）使用 `svyglm()` + 复杂抽样设计。
- Step 2（Spearman）、Step 3（LASSO）**不加权**。

## 3.3 腰围 harmonization（双库共有）

| 项目 | NHANES | HRS |
|------|--------|-----|
| 原始变量 | `Waist_circumstance` | `pmwaist`（测量腰围） |
| 原始单位 | **cm**（范围约 30–190） | **英寸 in**（范围 22–74） |
| 统一列名 | `Waist_circumstance` | 同左 |
| 换算 | 无需 | **`× 2.54` → cm** |
| QC | — | 剔除 &lt;50 或 &gt;190 cm |
| 插补后均值（约） | ~90 cm | ~100 cm |

脚本：`New Code-HRS/RDATA/C01_CleanData---清洗数据，不用自动化.R`（HRS）；NHANES 经 C01 保留 `name_HRS` 中的 `Waist_circumstance`。

## 3.4 变量名对照

| NHANES 原始 | 项目列名 |
|-------------|----------|
| LBDHDD | HDL_C |
| LBXTC | Total_Cholesterol |

## 3.5 关键路径与目录结构（2026-06-03 定稿）

**NHANES 执行顺序：** `RDATA` → `Step00_Score` → `Step01_0_MI` → `Step01_Tableone` → `Step02` …

```
OA/
├── OAScore项目文档.md
├── indexStrategy.R
├── 续做备忘_2026-05-27.md
├── New Code-NHANES-weight/
│   ├── RUN_原版流程_NHANES.R       ← 主分析一键入口
│   ├── 原版流程说明.md
│   ├── RDATA/                      ← D04、D05、D01（D01 由 Step01_0_MI 写入）
│   │   ├── C01_CleanData---清洗数据-无需自动化.R
│   │   └── initConfig.R
│   ├── Step00_Score/               ← OAScore 建分 Step0–5
│   │   ├── RUN_仅OAScore建分.R
│   │   ├── OAScore_coefficients_NHANES.csv
│   │   └── report_figures/
│   ├── Step01_0_MI/                ← 主分析多重插补
│   │   └── C01_MI.R
│   ├── Step01_Tableone/            ← Table1、ROC、VIF
│   ├── Step02_Logistic/            ← 主分析 OR
│   └── Step06_SubGroup/ …          ← 亚组、RCS、敏感性
└── New Code-HRS/RDATA/             ← HRS 外验
```

**关键 RData 流转：**

| 文件 | 生成脚本 | 用途 |
|------|----------|------|
| `D04_dabiao_*` | RDATA/C01_CleanData【一】 | 基线 + OA |
| `D05_ready_for_MI_*` | RDATA/C01_CleanData【二】 | 插补前 OAScore |
| `D01_AfterMI_Data_*` | Step01_0_MI/C01_MI | 主分析底表 |
| 系数 CSV | Step00/C07 | CleanData 与 HRS 外验共用 |

---

# Part IV  OAScore 暴露构建报告（完整保留）

> **本 Part 定位：** 新建复合暴露的方法学全文档，供论文 Methods「OAScore 构建」专节与补充材料引用。  
> **不可简略：** Step 1–4 每步的方法、样本量、结果表/图均需保留；Step 5–6 为暴露合理性及外验支撑。

## 4.0 摘要

本报告系统记录了 **OAScore** 从数据准备到双库外验的完整六步构建流程。OAScore 参考 Demircan 等（*Nat Med* 2026，OBSCORE）思路，在 NHANES 中通过「合并症驱动特征发现 → 共有变量去冗余 → OA 亚组 LASSO → 全样本加权 logistic 建分 → ROC/DeLong 内部验证 → HRS 固定系数外验」建立。

**最终评分公式（NHANES 固定系数，z 标准化基于 NHANES 建模样本）：**

$$\text{OAScore} = 0.0619 \cdot z(\text{Age}) - 0.0190 \cdot z(\text{HbA1c}) + 0.0008 \cdot z(\text{Total\_Cholesterol})$$

| 关键指标 | NHANES | HRS（外验） |
|----------|--------|-------------|
| 分析样本 | **N = 57,883**（建分、主分析、Step 5 AUC 均为同一批） | N = 5,549 |
| **主分析 OR（Model 1，每 1 SD）** | **2.75** (2.65–2.85), P&lt;0.001 | **1.49** (1.23–1.80), P&lt;0.001 |
| Model 1 协变量 | Gender + Race | Age + Gender + BMI + Smoke（IPTW） |
| **补充 AUC（N=57,883）** | **0.750** (0.744–0.755) | **不评估** |

NHANES Model 1 调整后 OR 为论文主结论；HRS Model 1 IPTW 外验 **OR &gt; 1 且 CI 下限 &gt; 1**，方向一致。补充 AUC 显著优于文献复合指标（DeLong P&lt;0.05）。

---

## 4.0b 六步操作概览

以下六步均在 NHANES 完成特征发现与建分（Step 1–5），Step 6 在 HRS 做固定系数外验。每步的主要输出及用途如下。

**Step 1 — 合并症与 OA 患病关联**  
输出：`D04_Step1_*.RData`、`Table Step1-NHANES. OA相关合并症.csv/xlsx`（各合并症的加权 OR、95% CI、P 值）。  
用途：确认哪些合并症与 OA 显著相关（本项目 10/10 均显著），筛出的合并症作为 Step 3 LASSO 的「结局变量」集合，驱动后续特征发现。

**Step 2 — 共有变量 Spearman 去冗余**  
输出：`D06_Step2_*.RData`、`Table Step2-NHANES. 共有变量Spearman去冗余.xlsx`（相关矩阵、保留/剔除变量列表）。  
用途：在 NHANES∩HRS 共有的连续变量中剔除高相关冗余项（**12→9**），得到低共线性的候选预测变量池，供 Step 3 LASSO 使用，并保证最终特征可在 HRS 外验。

**Step 3 — OA 亚组 Bootstrap LASSO**  
输出：`D07_Step3_*.RData`、`Table Step3-NHANES. LASSO入选频率.csv/xlsx`（各合并症 Top-3 特征、并集兜底结果）。  
用途：在 OA 患者亚组内，以 Step 1 合并症为结局、Step 2 变量为预测因子，1000 次 LASSO 重抽样，汇总得到最终入模特征 **Age、Total_Cholesterol、HbA1c**，供 Step 4 建分。

**Step 4 — 全样本加权 Logistic 建分**  
输出：`OAScore_coefficients_NHANES.csv`（β 及 μ/σ）、`D08_NHANES_with_OAScore.RData`、`Step4_validation_summary.txt`、`Table Step4-*.xlsx`。  
用途：在全样本上用 `svyglm` 估计三特征系数，z 标准化后加权求和得到 **OAScore 公式**；系数文件是 HRS 外验的固定参数，带 OAScore 列的数据供 Step 5 ROC 及后续主分析使用。

**Step 5 — NHANES 内部 ROC 与 DeLong**  
输出：`D09_Step5_*.RData`、`Table Step5-NHANES. AUC_fair.csv`、`DeLong_fair.csv`（**N=57,883**）、`Step5_validation_summary.txt`、`report_figures/Fig03_*`、`Fig04_*`。  
用途：补充分析——在统一 complete case 下比较 OAScore 与文献复合指标；对照 z 固定建模样本 μ/σ。**非主终点**。

**Step 6 — HRS 固定系数 OR 外验**  
输出：`D10_Step6_*`、`D12_HRS_main_association.RData`、`Table Main-HRS. OAScore_OA_association.csv`（**正式外验主表，C12**）、`Table Step6-HRS. OR_validation.csv`（C09 粗 OR）。  
用途：HRS 固定 NHANES 系数；IPTW + Model 1 调整后 OR 外验；**不算 AUC**。

---

## 4.1 Step 0：数据与预处理

### 方法要点

- **插补：** `mice`（pmm/cart，`m=1`），脚本 `C01_统一变量_构建评分.R`
- **合并症：** 10 项临床合并症（高血压、高胆固醇、冠心病、糖尿病、COPD、心衰、卒中、痛风、肝病、抑郁）
- **NHANES 权重：** `new_weight = WTMEC2YR / 10`；`svydesign(id=SDMVPSU, strata=SDMVSTRA, weights=new_weight)`
- **建分 complete case：** 数据1 已对 Age、TC、HbA1c 插补 → 数据2 继承 → **N = 57,883**（`Step4_validation_summary.txt`：57883/57883 有 OAScore）

### 结果

- **N** = 57,883（OA 6,208 / No-OA 51,675）
- **数据1 插补后**：`name_HRS` 内 Age、TC、HbA1c、CRP、BMI 等**无缺失**
- **数据2 合并症**（不插补）：gout 缺失 **40.1%**；hypercholesterolemia 分析 N **49,003**（缺失 15.3%）；其余合并症缺失 &lt; 3%
- **插补前参考**（D04 原始）：CRP 缺失约 30%（C01 日志）

**产出：** `D02a_*`、`D02b_*`、`D02_*`、`D03_final_design_Score.RData`、`Table S1-NHANES. 数据1_HRS统一_插补.xlsx`

---

## 4.2 Step 1：合并症与 OA 患病关联

### 方法

- **人群：** NHANES 全样本（N ≈ 57,695–57,883，因合并症缺失略有差异）
- **模型：** 复杂抽样加权 logistic，逐一以各合并症为暴露、OA 为结局
- **筛选标准：** P &lt; 0.05 → 进入 Step 3 作为 LASSO 结局集合

### 结果

**10/10 合并症均与 OA 显著相关（P &lt; 0.05）。** OR 范围 1.76–3.16，高血压 OR 最高。

| 合并症 | 加权 OR (95% CI) | P |
|--------|------------------|---|
| 高血压 (Hypertension) | 3.16 (2.94–3.41) | &lt;0.001 |
| 高胆固醇 (Hypercholesterolemia) | 2.44 (2.26–2.63) | &lt;0.001 |
| 冠心病 (CHD) | 3.08 (2.71–3.50) | &lt;0.001 |
| 糖尿病 (Diabetes) | 2.29 (2.08–2.52) | &lt;0.001 |
| COPD | 2.72 (2.40–3.08) | &lt;0.001 |
| 心衰 (Heart failure) | 2.93 (2.53–3.40) | &lt;0.001 |
| 卒中 (Stroke) | 2.57 (2.24–2.96) | &lt;0.001 |
| 痛风 (Gout) | 2.74 (2.28–3.29) | &lt;0.001 |
| 肝病 (Liver disease) | 2.15 (1.83–2.52) | &lt;0.001 |
| 抑郁 (Depression) | 1.76 (1.56–1.99) | &lt;0.001 |

> **说明：** 痛风缺失率约 40%，Step 3 LASSO 中排除。

![Step1 合并症 OR 森林图](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig01_Step1_comorbidity_OR.png)

**脚本 / 产出：** `C04_Step1_合并症与OA关联.R` → `D04_Step1_*`、`Table Step1-NHANES. OA相关合并症.csv`

---

## 4.3 Step 2：NHANES–HRS 共有变量 Spearman 去冗余

### 方法

- 在 NHANES 上计算 NHANES ∩ HRS **共有连续变量** 的 Spearman 相关矩阵
- 迭代剔除 |r| ≥ 0.7 的冗余对中「与其它变量平均相关更高」者
- 目的：为 Step 3 LASSO 提供低共线性的候选预测变量池

### 结果（12 → 9）

| 类别 | 变量 |
|------|------|
| **候选（12）** | Age, BMI, CRP, DBP, HbA1c, HDL_C, Height, PP, SBP, Total_Cholesterol, Waist_circumstance, Weight |
| **保留（9）** | Age, BMI, CRP, DBP, HbA1c, HDL_C, Height, PP, Total_Cholesterol |
| **剔除（3）** | Waist_circumstance（\|r\| vs BMI = 0.89）、Weight（\|r\| vs BMI = 0.85）、SBP（\|r\| vs PP = 0.76） |

**脚本 / 产出：** `C05_Step2_共有变量去冗余.R` → `D06_Step2_*`、`Table Step2-NHANES. 共有变量Spearman去冗余.xlsx`

---

## 4.4 Step 3：OA 亚组 Bootstrap LASSO 特征筛选

### 方法

- **亚组：** OA 患者 N = 6,208
- **结局：** Step 1 显著合并症（9 项，排除 gout）
- **预测变量：** Step 2 保留的 9 个共有特征
- **重抽样：** 1,000 次 bootstrap LASSO；各合并症取 Top-3 高频特征
- **汇总规则：** 取各合并症 Top-3 的**交集**；若交集为空 → **并集频率 Top-3 兜底**

### 各合并症 Top-3 特征

| 合并症 | Top-3 特征 |
|--------|------------|
| 高血压 | Age, BMI, DBP |
| 高胆固醇 | Age, HbA1c, HDL_C |
| 冠心病 | Age, Total_Cholesterol, HDL_C |
| 糖尿病 | HbA1c, Total_Cholesterol, BMI |
| COPD | CRP, HbA1c, HDL_C |
| 心衰 | Age, HbA1c, Total_Cholesterol |
| 卒中 | Age, HbA1c, Height |
| 肝病 | HDL_C, HbA1c, Total_Cholesterol |
| 抑郁 | Age, BMI, HDL_C |

**交集结果：** 无共同特征 → 触发并集频率兜底。

**→ Step 4 最终入模特征：`Age`, `Total_Cholesterol`, `HbA1c`**

![Step3 LASSO 入选频率热图](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig02_Step3_LASSO_heatmap.png)

**脚本 / 产出：** `C06_Step3_OA亚组LASSO.R` → `D07_Step3_*`、`Table Step3-NHANES. LASSO入选频率.csv`

---

## 4.5 Step 4：全样本加权 Logistic 建分

### 方法

- **人群：** NHANES N = 57,883（OA 6,208 / No-OA 51,675）
- **模型：** `svyglm(Disease_Group ~ Age + Total_Cholesterol + HbA1c, design=final_design)`
- **标准化：** 各特征 z 分数基于 NHANES 建模样本 μ、σ
- **OAScore：** 各 z 分数 × 对应 β 加权求和（**不含截距**）

### z 标准化参数与回归系数

| 特征 | 均值 (μ) | 标准差 (σ) | β（logistic） | 加权 OR (95% CI) | P |
|------|----------|------------|---------------|------------------|---|
| Age | 50.35 | 18.29 | 0.0619 | 1.06 (1.06–1.07) | &lt;0.001 |
| Total_Cholesterol | 193.99 | 42.75 | 0.0008 | 1.00 (1.00–1.00) | 0.047 |
| HbA1c | 5.73 | 1.07 | −0.0190 | 0.98 (0.94–1.02) | 0.358 |

### 最终公式

```
OAScore = 0.0619 × z(Age) − 0.0190 × z(HbA1c) + 0.0008 × z(Total_Cholesterol)
```

**OAScore 组间差异（NHANES，N=57,883）：**

| 分组 | N | OAScore 均值 (SD) |
|------|---|-------------------|
| 非 OA | 51,675 | −0.0055 (0.058) |
| OA | 6,208 | **+0.0459 (0.047)** |

![Step4 加权 logistic 系数](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig06_Step4_coefficients.png)

![OAScore 分布（NHANES）](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig05_OAScore_distribution_NHANES.png)

**脚本 / 产出：** `C07_Step4_加权logistic建分.R` → `OAScore_coefficients_NHANES.csv`、`D08_NHANES_with_OAScore.RData`、`Step4_validation_summary.txt`

---

## 4.6 Step 5：NHANES 内部 ROC 与 DeLong 检验（vs 文献复合指标）

### 方法

- **人群：** 与 Step 4 相同（N = 57,883；公平比较亦为 57,883）
- **主指标：** OAScore（Step 4 加权 logistic 系数）
- **对照（`indexStrategy.R` + `C08_Step5_ROC_DeLong.R`）：**

| 对照 | 公式/说明 |
|------|-----------|
| **ABIL_WHtR** | z(Age) + z(WHtR) + z(CRP/HDL)，OBSCORE 型三域复合 |
| **ABIL** | z(Age) + z(BMI) + z(CRP/HDL) |
| **CRI-I** | TC / HDL-C |
| **CRP/HDL** | CRP ÷ HDL-C |
| **WHtR** | Waist_circumstance / Height |
| **MetS_WC_count** | 4 项：高 WC + 低 HDL + 高血压/血压升高 + HbA1c≥5.7 或糖尿病 |
| **WWI** | WC / √Weight |
| **Triple_equal** | 等权 z(Age+TC+HbA1c)，同成分无 logistic 权重 |

- DeLong 检验（α = 0.05）：各对照 vs OAScore

### AUC 排序（N = 57,883，2026-06-01 完整重跑）

| 排名 | 指标 | N | AUC (95% CI) |
|:----:|------|---|--------------|
| 1 | **OAScore (Step4 weighted)** | 57,883 | **0.750** (0.744–0.755) |
| 2 | OBSCORE-type: Age + WHtR + CRP/HDL | 57,883 | 0.718 (0.712–0.724) |
| 3 | ABIL: Age + BMI + CRP/HDL | 57,883 | 0.710 (0.704–0.715) |
| 4 | Equal z: Age + TC + HbA1c | 57,883 | 0.685 (0.679–0.691) |
| 5 | WWI | 57,883 | 0.650 (0.643–0.657) |
| 6 | MetS count (4-item) | 57,883 | 0.629 (0.622–0.635) |
| 7 | WHtR | 57,883 | 0.622 (0.614–0.629) |
| 8 | CRP/HDL ratio | 57,883 | 0.533 (0.526–0.541) |
| 9 | CRI-I (TC/HDL-C) | 57,883 | 0.466 (0.458–0.473) |

> 插补后全部对照指标在同一 **N=57,883** 上评估。旧版 N=52,055 / 53,155 结果见历史 `Table Step5-NHANES. AUC.csv`。

### DeLong vs OAScore

**OAScore 显著优于全部 8 个文献/内部复合对照**（DeLong P &lt; 0.05）；**无显著劣于**的对照。

**解读：** OBSCORE 型 ABIL_WHtR AUC **0.718** 为最强文献对照，仍显著低于 OAScore（0.750）。

### 结果图

**图 4-1. Step 5 AUC 对比（条形图，含 95% CI）**

![Step5 AUC 对比条形图](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig03_Step5_AUC_comparison.png)

**图 4-2. Step 5 ROC 曲线（OAScore vs 8 个文献/内部复合对照）**

![Step5 ROC 曲线](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig04_Step5_ROC_curves.png)

> 矢量版：`New Code-NHANES-weight/Step00_Score/Fig Step5-NHANES. ROC_OAScore_comparators.pdf`（由 `C08_Step5_ROC_DeLong.R` 输出）

**脚本 / 产出：** `C08_Step5_ROC_DeLong.R` → `Table Step5-NHANES. AUC_fair.csv`、`DeLong_fair.csv`、`Step5_validation_summary.txt`、`report_figures/Fig03_*`、`Fig04_*`

---

## 4.7 Step 6：NHANES 判别力 + HRS OR 外验

### 设计原则

| 队列 | 系数来源 | 主要终点 | 说明 |
|------|----------|----------|------|
| **NHANES** | 本队列 Step 4 估计 | **AUC** + OR | 建分、内部判别与关联 |
| **HRS** | **固定 NHANES 系数**（不重估） | **OR only** | 外验患病关联；**不报告 HRS AUC** |

理由：OAScore 的 β 与 z 参数均来自 NHANES，HRS 仅验证「固定评分与 OA 患病是否仍同向关联」，目标 **OR &gt; 1**。

### NHANES 主分析（C11，N = 57,883，D02a + 公式 OAScore）

| 模型 | OAScore OR (95% CI) per 1 SD | P | 协变量 |
|------|------------------------------|---|--------|
| Crude | **2.92 (2.82–3.03)** | &lt;0.001 | 无 |
| **Model 1** | **2.75 (2.65–2.85)** | &lt;0.001 | Gender + Race |
| Model 2 | **2.87 (2.73–3.02)** | &lt;0.001 | + Smoke, Height, BMI, PP, HDL_C, Hypertension, Diabetes |

| 指标 | 说明 |
|------|------|
| 底表 | D02a + `OAScore_coefficients_NHANES.csv` 公式重算 |
| Model 1 规则 | `intersect(baseline_pool, vif_covs)`；当前 **无 Education**（`name_HRS` 未保留） |
| 加权 | 复杂抽样 `new_weight`；结局用 `y_oa`（0/1） |

### HRS 外验（C12，N = 5,549）

| 指标 | 结果 |
|------|------|
| **Model 1 OR per 1 SD** | **1.49 (1.23–1.80)**, P &lt; 0.001 |
| Model 0 粗 OR | 1.34 (1.23–1.46), P &lt; 0.001 |
| 外验通过（Model 1） | **是**（OR &gt; 1 且 CI 下限 &gt; 1） |
| 加权 | IPTW（OAScore 高/低，切点 = NHANES 中位数 −0.0036） |
| AUC | **未计算** |

**外验解读：** C12 Model 1 为论文正式外验结论；C09 Step6 为早期粗 OR 探索（OR 1.29）。

**图 4-3. Step 6 HRS OR 外验（IPTW，非 AUC）**

![Step6 HRS OR 外验](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig07_Step6_HRS_OR_validation.png)

**脚本 / 产出：** `C11_NHANES_主分析_logistic.R`、`C12_HRS_主分析_logistic.R` → `Table Main-*.csv`、`Fig07`、`Fig08`

---

## 4.8 结论与讨论

### 主要结论

1. **主分析（NHANES）：** Model 1 调整后 **OR = 2.75 (2.65–2.85)**（Gender + Race），OAScore 与 OA 患病正相关。  
2. **外验（HRS）：** 固定 NHANES 系数，Model 1 IPTW 调整后 **OR = 1.49 (1.23–1.80)**，方向一致。  
3. **暴露构建完整可复现：** Step 1–4 详见 Part IV；三因子 Age+TC+HbA1c 经 LASSO 与敏感性分析保留。  
4. **补充判别力：** NHANES **AUC = 0.750** (0.744–0.755)，优于文献复合指标；**非主终点**。

### 局限性

- 横断面设计；不能写「发病」或因果推断  
- Step 4 建分中 HbA1c 单项 logistic **P = 0.358**；三因子联合暴露仍与 OA 相关，但 S1 两因子（Age+TC 等权 z）Model 1 OR **1.91**，低于三因子 **2.75**，需在讨论中说明 HbA1c 贡献  
- HRS 外验 Model 1 协变量（Age+Gender+BMI+Smoke）与 NHANES Model 1（Gender+Race）**规则不同**，外验侧重 IPTW 方向一致性  

---

# Part V  主分析路线图

## 5.0 主分析方案（已定稿）

### 分析人群

| 队列 | 纳入 | N |
|------|------|---|
| **NHANES（建分 + 主分析 + Step 5）** | D02a/D02：数据1 插补后 + 公式 OAScore；权重/PSU/STRA 完整 | **57,883** |
| **HRS** | 三特征 + OA 结局完整；OAScore 用 NHANES 固定 β、μ、σ | **5,549** |

> **说明：** C01 在**数据1**对 Age、TC、HbA1c 等 `name_HRS` 变量插补；**数据2** left join 10 合并症（合并症不插补）。因此 Step 4 建分 CC 与第 5 步主分析 **样本量相同**，均为 57,883。旧版未插补建分路径曾为 53,155（删 2,728），已废弃。

### 暴露

| 形式 | 定义 |
|------|------|
| **主分析** | OAScore **连续**，per **1 SD**（在各自分析样本内对 OAScore 标准化） |
| **补充** | NHANES 中位数二分类（高/低） |

### 结局

`Disease_Group`：OA = 1，No_OA = 0（横断面 **患病**关联）。

### 数据底表（第 5 步）

| 项目 | 规则 |
|------|------|
| **来源** | **D02a**（数据1：无 10 合并症、已插补） |
| **OAScore** | 读 `OAScore_coefficients_NHANES.csv`，**公式重算**，不用 D08 现成列 |
| **工具** | `utils_main_analysis_data.R` → `load_main_analysis_dat()` |

### 模型（NHANES：复杂抽样加权 `svyglm`）

| 步骤 | 内容 | 脚本 |
|------|------|------|
| **5.1** | Table 1 baseline | `C14` |
| **5.2** | 全变量单因素，P &lt; 0.05 | `C20` |
| **5.3** | VIF 迭代至全部 &lt; 5 → `vif_covs`；`model1_covs = baseline_pool ∩ vif_covs` | `C20` |
| **5.4** | `OA ~ OAScore_z + vif_covs`，协变量 P &lt; 0.05 → `model2_covs` | `C20` |
| **5.5** | 三模型 OR 表 | `C11` |

**baseline_pool（Model 1 候选，与 vif_covs 取交集，不强制）：** Age、Gender、Race、Education、Marital_status

| 模型 | 公式 | 用途 |
|------|------|------|
| **Crude** | `OA ~ OAScore_z` | 粗 OR |
| **Model 1** | `OA ~ OAScore_z + model1_covs` | **主模型**（人口学子集 ∩ VIF 通过） |
| **Model 2** | `OA ~ OAScore_z + model2_covs` | 数据驱动全调整（5.4 多因素阳性） |

**VIF 规则：** 纳入 OAScore_z；**不得**纳入 Age、TC、HbA1c（OAScore 成分）；**不含** 10 项合并症。

**当前跑通结果（2026-06-01）：**

| 步骤 | 产出 |
|------|------|
| vif_covs | Gender, Race, Smoke, Height, BMI, DBP, PP, HDL_C, Hypertension, Diabetes, CRP |
| model1_covs | **Gender, Race** |
| model2_covs | Gender, Race, Smoke, Height, BMI, PP, HDL_C, Hypertension, Diabetes |
| VIF 剔除 | SBP, Weight, Waist_circumstance |

**实现注意（C11）：** 仅对字符/因子列 `factor()`；**勿**将 Height、BMI 等连续变量转因子，否则 `svyglm` 极慢。

### HRS 外验（IPTW + `svyglm`）

| 模型 | 公式 | 用途 |
|------|------|------|
| **Model 0** | `OA ~ OAScore_z`（IPTW 权重） | 粗 OR |
| **Model 1** | `OA ~ OAScore_z + Age + Gender + BMI + Smoke` | **外验主结论** |

**外验通过标准：** Model 1 中 OAScore **OR &gt; 1 且 95%CI 下限 &gt; 1**。

**IPTW：** 暴露为 OAScore 高/低（切点 = NHANES 中位数）；分母 Age + Gender + BMI + Smoke（与 C09 一致）。

---

## 5.1 执行路线图（第 5–6 步）

| 步 | 任务 | 脚本 | 产出 |
|:--:|------|------|------|
| **5.0** | 拼主分析底表（D02a + 公式 OAScore） | `utils_main_analysis_data.R` | 内存 `dat` |
| **5.1** | Table 1 | `C14_Table1_双库基线.R` | `Table1-*.xlsx` → **Table 1** |
| **5.2–5.4** | 单因素 → VIF → 多因素筛选 | `C20_单因素VIF多因素_数据驱动.R` | `D20` → **Table S7** |
| **5.5** | Crude / Model1 / Model2 OR | `C11_NHANES_主分析_logistic.R` | `D11` → **Table 2** |
| **6** | HRS 外验 OR | `C12_HRS_主分析_logistic.R` | `D12` → **Table 3** |
| **—** | 敏感性 / 亚组 / RCS | `C13` / `C16` / `C17` | **Table S8–S10** |
| **—** | SCI 三线表批量导出 | `C15_导出全部表格_三线表Excel.R` | `tables_excel_sci/` |
| **—** | 序号表汇总 | `utils_table_numbering.R` | `tables_numbered/` |

**推荐运行顺序：**

```r
setwd(".../Step00_Score")
source("RUN_完整重跑.R")   # C01→C03–C08→C20→C11→C14→C12→C13→C16→C17→C15→序号表
```

**断点续跑（C01–C20 已完成时）：**

| 脚本 | 起点 |
|------|------|
| `RUN_续跑_C11起.R` | C11 → C14 → C12 → C13 → C16 → C17 → C15 → 序号表 |
| `RUN_续跑_C13起.R` | C13 → C16 → C17 → C15 → 序号表 |

---

## 5.2 论文 Results 推荐顺序

1. **Table 主分析**：NHANES Model 0/1/2 OR + HRS Model 0/1 OR  
2. **Table 1**：双库基线  
3. **Figure/Table 暴露构建**：Step 1 森林图、Step 3 LASSO 热图、Step 4 系数与分布（已有 `report_figures/`）  
4. **补充**：Step 5 与文献复合指标对比（说明为何不用 CRI-I/ABIL 作暴露）；敏感性分析  

---

## 5.3 NHANES 后续扩展（主分析完成之后）

| 步骤 | 脚本 | 加权 | 状态 |
|------|------|------|------|
| 清洗 | `RDATA/C01_CleanData` | — | ✅ |
| 主分析插补 | `Step01_0_MI/C01_MI` | — | ✅ |
| 建分 | `Step00/RUN_仅OAScore建分` | — | ✅（2026-06-03） |
| **主分析 logistic** | `Step02/C01_LogisticCode` | 加权 | 待新流程重跑 |
| **Table 1** | `Step01/C03_TableONE` | 加权 | 待新流程重跑 |
| 单因素 / VIF / 筛选 | **C20**（主路径） | 加权 | ✅ |
| 单因素 / VIF（旧） | `C18` | 加权 | 保留，非主路径 |
| XGBoost 探索 | `C19` | 加权 hold-out | ✅ |
| 亚组森林图 | `C16` | 加权 Model 1 | ✅ |
| RCS 剂量反应 | `C17` | 加权 | ✅ |

## 5.4 HRS 外验说明

- **正式外验表：** C12 → **Table 3**（Model 1 IPTW OR 1.49）  
- **C09 Step6：** 早期探索脚本，**未纳入** `RUN_完整重跑.R`；`Step6_validation_summary.txt` 中 NHANES N=53,155 为**过期结果**，请勿引用  

---

## 5.5 亚组分析（C16，Table S9）

Model 1 调整（Gender + Race）下，OAScore 每 1 SD 与 OA 患病的分层 OR（N=57,883）：

| 亚组 | 水平 | OR (95% CI) | P | P<sub>interaction</sub> |
|------|------|-------------|---|------------------------|
| 年龄 | &lt;65 | 4.03 (3.69–4.39) | &lt;0.001 | &lt;0.001 |
| 年龄 | ≥65 | 1.04 (0.92–1.17) | 0.556 | |
| 性别 | 女 / 男 | 2.86 / 2.58 | &lt;0.001 | 0.004 |
| BMI | 正常 / 超重 / 肥胖 | 3.05 / 2.86 / 2.71 | &lt;0.001 | 0.003 |
| 吸烟 | 从不 / 曾经 / 现在 | 2.98 / 2.38 / 2.60 | &lt;0.001 | &lt;0.001 |

配图：`report_figures/Fig09_Subgroup_forest_Model1.png`

---

## 5.6 RCS 剂量反应（C17，Table S10）

| 模型 | P<sub>overall</sub> | P<sub>nonlinear</sub> |
|------|---------------------|----------------------|
| Crude | &lt;0.001 | &lt;0.001 |
| Model 1（Gender + Race） | &lt;0.001 | &lt;0.001 |

结点（OAScore）：−0.0773、−0.0036、0.085（10th/50th/90th 分位）。配图：`Fig10_RCS_OAScore_Model1.png`

---

## 5.7 NHANES 主分析结果（C11，2026-06-01）

| 模型 | N | OAScore OR (95% CI) per 1 SD | P | 协变量 |
|------|---|------------------------------|---|--------|
| Crude | 57,883 | **2.92 (2.82–3.03)** | &lt;0.001 | 无 |
| **Model 1** | 57,883 | **2.75 (2.65–2.85)** | &lt;0.001 | Gender + Race |
| Model 2 | 57,883 | **2.87 (2.73–3.02)** | &lt;0.001 | 见 §5.0 model2_covs |

**论文主结论：** Model 1 调整后 OR = **2.75**。

![主分析 OR Model 1](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig08_Main_OR_Model1.png)

---

## 5.8 HRS 外验结果（C12，2026-06-01）

| 模型 | N | OAScore OR (95% CI) per 1 SD | P | 外验通过 |
|------|---|------------------------------|---|:--------:|
| Model 0 (IPTW 粗) | 5,549 | 1.34 (1.23–1.46) | &lt;0.001 | 是 |
| **Model 1 (IPTW 调整)** | 5,549 | **1.49 (1.23–1.80)** | **&lt;0.001** | **是** |

![HRS Model 1 外验](New%20Code-NHANES-weight/Step00_Score/report_figures/Fig07_Step6_HRS_OR_validation.png)

---

## 5.9 方法学回应与敏感性（C13）

| 分析 | 结果 | 解读 |
|------|------|------|
| S1 三因子 vs 两因子 Age+TC（Model 1） | OR **2.75** vs **1.91** (P&lt;0.001) | 两因子仍显著但低于三因子；**需讨论**是否改用两因子暴露 |
| S2 周期留出 Model 1 | 开发/验证均为 NA | D08 缺 `Source_File` 合并失败；待改用 D02a 修复 |
| S3 纳入 vs 排除 | 纳入 57,883；排除 0 | 插补后三因子无缺失，无排除组 |

产出：**Table S8**（`tables_numbered/Table S8.xlsx`）

---

## 5.10 Table 1 与序号表（C14 + numbering）

| 队列 | N（OA / No-OA） | 说明 |
|------|-----------------|------|
| NHANES | 57,883（6,208 / 51,675） | 复杂抽样加权 |
| HRS（IPTW 样本） | 5,549（2,095 / 3,454） | 外验队列 |

| 类型 | 路径 |
|------|------|
| 原始导出 | `Table1. Dual_cohort_baseline.xlsx`、`Table1-NHANES/HRS. Baseline.xlsx` |
| **论文序号表** | `tables_numbered/Table 1.xlsx` |
| 清单 | `tables_numbered/Table_manifest.csv` |

### 5.10a NHANES 主流程基线表（`Step01_Tableone/C04_TableONE_noPSM.R`）

定稿脚本与双库 C14 归档版不同；NHANES 单库基线由 **`C04_TableONE_noPSM.R`** 生成：

| 表 | 数据 | 输出文件 |
|----|------|----------|
| **Table 1**（正文） | `D03_final_design_1.RData`，`tbl_svysummary` 加权 | `Table 1-{Database}. … Weighted.xlsx` |
| **Table S5**（敏感性） | `RDATA/D01_AfterMI_Data_*`，`tbl_summary` 不加权 | `Table S5-{Database}. … Unweighted.xlsx` |

**连续变量：** 每次运行按当前数据偏度自动选 mean (SD) / median (IQR)；`Table1_continuous_variables.csv` **仅存档**，不参与下次分析。配置：`RDATA/initConfig.R`（`table1_skew_median_threshold` 等）。

**OAScore 展示规则（避免 Table S5 中 Overall / No-OA 显示为 0.00）：**

- gtsummary 主估计保留 2 位小数时若为 `0` / `0.00`，导出 Excel 时改为主估计 **`0.001`**，SD 不变（例：`0.001 (0.06)`）。
- 配置：`table1_zero_floor_vars`、`table1_zero_floor_display`（`initConfig.R`）。
- 实现：`RDATA/table1_helpers.R` → `table1_apply_zero_floor_to_summary()` + 导出前 `table1_apply_zero_floor_to_export_df()`；脚注 `table1_footnote_format()`。
- **详细说明：** `New Code-NHANES-weight/Step01_Tableone/README.md`。

---


## 5.11 论文 Limitations（定稿）

1. 横断面；不能推断因果  
2. 建分 logistic 中 HbA1c 单项 P = 0.358；S1 两因子暴露 OR（1.91）低于三因子（2.75）  
3. NHANES Model 1（Gender+Race）与 HRS Model 1（Age+Gender+BMI+Smoke）协变量集不一致  
4. ROC 为补充分析；主终点为 OR  
5. HRS 单队列外验；插补 m=1  
6. C13 周期留出（S2）因 `Source_File` 未合并至 D08，结果 NA，待修复  
7. C09 / `Step6_validation_summary.txt` 为旧版输出，勿与本次 57,883 结果混用  

---

# Part VI  附录

## 6.1 脚本清单

| 文件 | 用途 |
|------|------|
| `C01_统一变量_构建评分.R` | 插补 + 统一变量 + 权重 |
| `C02_补回权重.R` | C01 后从 D04 补回 NHANES 抽样权重 |
| `C03_构建加权对象.R` | 构建 `svydesign` |
| `C04_Step1_合并症与OA关联.R` | Step 1 加权 logistic |
| `C05_Step2_共有变量去冗余.R` | Step 2 Spearman |
| `C06_Step3_OA亚组LASSO.R` | Step 3 bootstrap LASSO |
| `C07_Step4_加权logistic建分.R` | Step 4 建分 |
| `C08_Step5_ROC_DeLong.R` | Step 5 公平 ROC / DeLong |
| `C09_Step6_双库外验.R` | Step 6 早期外验（粗 OR） |
| `C10_报告_配图.R` | 报告配图 Fig01–08 |
| `RUN_完整重跑.R` | **一键完整重跑**（C01→…→C15→序号表） |
| `RUN_续跑_C11起.R` | 从 C11 续跑（主分析段） |
| `RUN_续跑_C13起.R` | 从 C13 续跑（敏感性及之后） |
| `utils_table_numbering.R` | Table 1–3 / S1–S10 序号映射与导出 |
| `utils_main_analysis_data.R` | 第5步：D02a + 公式 OAScore |
| `C20_单因素VIF多因素_数据驱动.R` | 5.2–5.4 单因素/VIF/筛选（**主路径**） |
| `C18_单因素与VIF.R` | 旧版单因素/VIF（保留，非主路径） |
| `C11_NHANES_主分析_logistic.R` | 5.5 三模型 OR |
| `C12_HRS_主分析_logistic.R` | HRS 外验主分析 |
| `C13_敏感性分析.R` | 敏感性 / 方法学回应 |
| `C14_Table1_双库基线.R` | Table 1 |
| `C15_导出全部表格_三线表Excel.R` | SCI 三线表 Excel 批量导出 |
| `C16_亚组分析_森林图.R` | 亚组 OR + 森林图 |
| `C17_RCS_剂量反应.R` | RCS 剂量-反应 |
| `C18_单因素与VIF.R` | 单因素 OR + VIF |
| `C19_XGBoost_探索.R` | XGBoost 探索性分析 |

## 6.2 数据与结果文件

| 文件 | 内容 |
|------|------|
| `D02a_NHANES_HRS_harmonized_After_IM.RData` | 数据 1：HRS 统一 + 插补 + 权重 |
| `D02b_NHANES_with_comorbidities_After_IM.RData` | 数据 2：数据 1 + 10 合并症 |
| `D02_NHANES_OA_Score_After_IM.RData` | 同数据 2（Step 1–4 兼容） |
| `D03_final_design_Score.RData` | survey 设计对象 |
| `D04_Step1_NHANES_OA_related_comorbidities.RData` | Step 1 结果 |
| `D06_Step2_NHANES_candidate_features.RData` | Step 2 候选特征 |
| `D07_Step3_NHANES_lasso_features.RData` | Step 3 最终 3 特征 |
| `D08_NHANES_with_OAScore.RData` | Step 4 带 OAScore |
| `D09_Step5_ROC_validation.RData` | Step 5 ROC 对象 |
| `D10_Step6_dual_cohort_validation.RData` | Step 6 早期双库结果 |
| `D11_NHANES_main_association.RData` | NHANES 主分析 |
| `D12_HRS_main_association.RData` | HRS 外验主分析 |
| `D13_sensitivity_analyses.RData` | 敏感性分析 |
| `D14_Table1.RData` | Table 1 对象 |
| `D16_subgroup_analysis.RData` | 亚组分析 |
| `D17_RCS_analysis.RData` | RCS 分析 |
| `D18_univariate_vif.RData` | 单因素 + VIF |
| `D19_xgboost_exploratory.RData` | XGBoost 探索 |
| `D20_data_driven_multivariable.RData` | C20 单因素/VIF/多因素筛选 |
| `OAScore_coefficients_NHANES.csv` | 固定系数与 μ/σ |
| `tables_numbered/Table 1.xlsx` … `Table S10.xlsx` | **论文序号表** |
| `tables_numbered/Table_manifest.csv` | 序号表导出清单 |
| `New Code-HRS/RDATA/D08_HRS_with_OAScore.RData` | HRS 带 OAScore |
| `Table Step1`–`Step6` 系列 | 各步结构化表格 |
| `Step_Main_NHANES_summary.txt` / `Step_Main_HRS_summary.txt` | 主分析摘要 |
| `Step_Sensitivity_summary.txt` | 敏感性摘要 |
| `Table Main-NHANES. OAScore_OA_association.csv` | NHANES 主分析 OR |
| `Table Main-HRS. OAScore_OA_association.csv` | HRS 外验 OR |
| `Table Sensitivity.*` | 敏感性分析 |
| `Table1. Dual_cohort_baseline.xlsx` | 双库 Table 1 |
| `Table Step5-*_fair.csv` | 公平 AUC/DeLong |
| `report_figures/Fig01`–`Fig08` | 报告配图 |

## 6.3 R 运行顺序

```r
setwd(".../New Code-NHANES-weight/Step00_Score")

# ── 完整重跑（推荐）──
source("RUN_完整重跑.R")

# ── 或分步手动 ──
# source("C01_统一变量_构建评分.R")   # → D02a, D02b
# source("C03_构建加权对象.R")
# source("C04_Step1_合并症与OA关联.R") … C08 …
# source("C20_单因素VIF多因素_数据驱动.R")
# source("C11_NHANES_主分析_logistic.R")
# source("C14_Table1_双库基线.R")
# source("C12_HRS_主分析_logistic.R")
# source("C13_敏感性分析.R"); source("C16_亚组分析_森林图.R"); source("C17_RCS_剂量反应.R")
# source("C15_导出全部表格_三线表Excel.R")
# source("utils_table_numbering.R"); finalize_all_numbered_tables(".")
```

## 6.4 注意事项

1. **Step 3 交集为空**属正常：不同合并症关联不同临床域；已按规则兜底为 Age + TC + HbA1c。
2. **gout** 缺失 40%，Step 3 已排除；可后续做敏感性分析。
3. **CRP / HbA1c** 在 `C01_CleanData` 已 harmonize；列名分别为 `CRP`、`HbA1c`。
4. Step 4 建分后，HRS **必须使用 NHANES 固定系数**，不可在 HRS 重估。
5. **主分析 OR：** NHANES Model 1 **2.75 (2.65–2.85)**；HRS Model 1 **1.49 (1.23–1.80)**（见 Part V §5.6–5.7）。  
6. **补充 AUC（N=57,883）：** OAScore **0.750**，优于 ABIL_WHtR（0.718）。  
7. **序号表：** 投稿用表格见 `Step00_Score/tables_numbered/`。  
8. 旧版探索性对比见 `Comparison_MII/`（非当前主路径）。

---

*数值以各步 `*_validation_summary.txt` 及 Table 文件为准；文档路径：`OA/OAScore项目文档.md`*
