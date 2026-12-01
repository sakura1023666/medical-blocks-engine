# AHF Sodium/eGFR：两套队列

## A. 主分析（各自排除）— 当前

- 路径：`67_AHF/Prognosis_Trajectory_v2_42558177`
- 轨迹窗：**住院日 1–28**；结局：**28 天院内死亡**（`death_within_hosp_28days` → `survival_28d`，对齐 COPD）
- Sodium：`obs_days_na >= 3`（`trajectory_calc_28d_index`）
- eGFR：`obs_days_egfr >= 3`
- 两指标 N 可不同
- 环境：`AHF_TRAJ_COHORT=per_index`（默认）
- 修复：去 Age/age、stay_id 等泄漏；`stop_on_ng2_fail=FALSE`
- JLCM（主分析已跑）：曾用 `class_range = 2:3`，两侧最终选 ng=2
- 变换：Sodium `value_transform=none`；eGFR 分指标 `log1p`（`value_transform_by_index`）

## B. 第二套（交集 ≥3）— 必跑

- 路径：`67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3`（新建，不覆盖 A）
- 入组：`obs_days_na >= 3 & obs_days_egfr >= 3`
- 环境：`AHF_TRAJ_COHORT=intersect_ge3`
- JLCM：`class_range = 2:6`（含 ng=1 → 共试 1–6）；自适应上限 6
- 变换同主分析：Sodium `none`；eGFR `log1p`
- 日志：`/tmp/ahf_prepare_intersect_ge3.log`、`/tmp/ahf_batch_intersect_ge3_ng1to6.log`
