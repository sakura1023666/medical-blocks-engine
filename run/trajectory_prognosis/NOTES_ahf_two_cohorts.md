# AHF Sodium/eGFR：两套队列

## A. 主分析（各自排除）— 当前

- 路径：`67_AHF/Prognosis_Trajectory_v2_42558177`
- 轨迹窗：**住院日 1–28**；结局：**28 天院内死亡**（`death_within_hosp_28days` → `survival_28d`，对齐 COPD）
- Sodium：`obs_days_na >= 3`（`trajectory_calc_28d_index`）
- eGFR：`obs_days_egfr >= 3`
- 两指标 N 可不同
- 环境：`AHF_TRAJ_COHORT=per_index`（默认）
- 修复：去 Age/age、stay_id 等泄漏；`stop_on_ng2_fail=FALSE`

## B. 第二套（交集 ≥3）— 主分析跑完后自动开

- 路径：`67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3`（新建，不覆盖 A）
- 入组：`obs_days_na >= 3 & obs_days_egfr >= 3`
- 环境：`AHF_TRAJ_COHORT=intersect_ge3`
- 链式：`run/trajectory_prognosis/chain_ahf_after_per_index.sh`（等 A 两侧 【success】后 prepare+batch）
- 日志：`/tmp/ahf_batch_per_index_rerun.log`、`/tmp/ahf_chain_intersect_ge3.log`；worker=`…/logs/Sodium.log`、`eGFR.log`
