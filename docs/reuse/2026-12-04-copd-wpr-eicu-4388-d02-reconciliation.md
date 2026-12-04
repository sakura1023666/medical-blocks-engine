# eICU 队列 4,388 人对账闭环（WPR 轨迹×COPD）

生成日期：2026-12-04  
用途：投稿前第 3 项——unit-stay 层 CSV（5,992）→ 报告层患者数（4,388）可回溯归档说明。

## 归档位置（事实源）

| 层级 | 路径 |
|------|------|
| 原始 unit-stay COPD 提取 | `原始数据/eICU/COPD-EICU预后数据.csv`（5,992 行；`patientunitstayid` 唯一） |
| 分析用副本 | `data/eicu/COPD-EICU预后数据(1).csv`（同 5,992） |
| D01 基线（eICU firstAll 外延） | `data/eicu/D01_baseline_EICU_firstAll_ext_20261024 (1).RData`（`baseline`，n=164,317） |
| 生存字段 | `data/eicu/eICU_ICU_survival_20261024 (1).csv` |
| **患者层 D02（报告起点）** | `data/eicu/D02_COPD_EICU_surv28.RData`（对象 `data_imp`，**n=4,388**；events=609） |
| 组装脚本 | 引擎仓库 `run/trajectory_prognosis/prepare_copd_trajectory_data.R` → `.prepare_eicu()` |

复现命令（仓库根）：

```bash
Rscript run/trajectory_prognosis/prepare_copd_trajectory_data.R
```

课题根绝对路径：`/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177/`（Windows：`G:\02block_result\55_COPD\Prognosis_Trajectory_v2_42558177\`）。

## 漏斗（本机 2026-12-04 重算，与脚本逻辑一致）

| 步 | 规则 | n |
|----|------|---|
| 0 | COPD 预后 CSV（unit-stay 层） | 5,992 |
| 1 | ∩ D01 baseline（`subject_id` = `patientunitstayid` / `ID`） | 5,992（COPD ID 全在 D01） |
| 2 | 与 survival 表 **inner join**（按 `subject_id`；survival 表有唯一 stay 行） | **4,433**（缺 survival 链接 1,559） |
| 3 | 剔除 `death_within_hosp_28days` 缺失 | −45 → **4,388** |
| 4 | 写入 `D02_COPD_EICU_surv28.RData` | **4,388** |

Figure S1 / Methods 报告层「eICU COPD D02 起点 **4,388**」= 上表第 3–4 步。  
其后 WPR 轨迹不足排除 651 → 分析集 **3,737**（3,737+651=4,388 算术闭合）。

## 口径说明

1. **5,992 不是报告层分析起点**：是 COPD 提取 CSV 的 unit-stay 行数；D02 在 survival merge + 结局非缺失后才是患者层 4,388。
2. 脚本内 `all.x = FALSE` 对 survival：无 survival 行的 COPD stay **不进入** D02（故 5,992→4,433）。
3. 结局字段：`death_within_hosp_28days` → `survival_28d`（入院锚定 28 天死亡；Methods 已写明含窗口内出院后死亡，≠ 单纯院内死亡）。
4. 交付 Figure S1 **不画** D02 内部文件名；本说明仅作审计归档，不进 `summary_results` 白名单根。

## 快速核验（R）

```r
library(data.table)
eicu <- ".../data/eicu"
stopifnot(nrow(fread(file.path(eicu, "COPD-EICU预后数据(1).csv"))) == 5992L)
e <- new.env(); load(file.path(eicu, "D02_COPD_EICU_surv28.RData"), envir = e)
stopifnot(nrow(e$data_imp) == 4388L)
```
