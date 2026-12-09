# ICUAKI RLoS 绝对误差 + 患者聚类 AUROC 复用地图（2026-12-07）

沉淀自 ICUAKI 四库 units 包审稿补充（原对话称 R1/R2）。**下一课题直接走引擎入口**，禁止复活 `/tmp/eval_icuaaki*` 或结果盘私有脚本。

## 正式入口（唯一）

| 角色 | 路径 |
|---|---|
| 方法实现 | `Blocks/78_database_pooling_full/scripts/eval_icuaaki_rlos_mae_cluster_auroc.py` |
| 薄 CLI | `run/dbpool/run_icuaaki_rlos_cluster_supp.py` |
| Finalize 挂点 | `finalize_icuaaki_paper_pub.py` → `_maybe_append_rlos_cluster_supp`（`ICUAKI_SKIP_RLOS_CLUSTER=1` 可关） |
| P0 防再犯 | `Blocks/78_…/scripts/dbpool_pub_p0_assert.py`（chain N / equal-n / hour-5 / MAPE 存活者 / 2,000 boot / TPC 超参 / S9） |
| Methods 模板 | `R/pub_dbpool_methods.R`（ICUAKI `n_boot` 默认 2000） |
| 发表收口 | `run/dbpool/finalize_summary_delivery.R` |

## 产出编号（接现有 S9 / Fig S1）

- **Table S10**：真实存活者 RLoS — MAE（小时）、中位 AE、分层 MAPE、外验十分位校准点
- **Table S11**：外验 headline AUROC — DeLong vs 患者聚类 bootstrap；首次 stay 敏感性；Pooling−MIMIC 差值
- **Figure S2**：eICU / HiRID 剩余住院十分位校准（≠ Figure 3 死亡校准）

## 硬口径

1. **不重训**：只读 `test_predictions_los/mort.csv`。
2. **不改** Table 1–4、S1–S9 单元格；写前用 Table S3 点估计门控，对不上则退出。
3. MAPE / MAE 区间 = **stay 级** percentile bootstrap（2,000，seed 42），与 Table S3 MAPE 同单位。
4. 聚类 AUROC = 重抽样 **patient / uniquepid**，保留该人全部 scored stays。
5. 旧脚注「patient-level bootstrap」若实际抽的是 stay → 改写 **stay-level**（本课题已改 Table 2/3/S2/S3/S6 脚注用词）。

## 一次性脚本（勿当入口）

| 文件 | 去向 |
|---|---|
| `repair_icuaaki_units_p0_gate.py` | `Blocks/78_…/scripts/_archive_oneoff/`（P0 修理已拆入 assert + Methods + finalize） |

## 环境变量

- `ICUAKI_ROOT` / `ICUAKI_MAIN_OUT` / `ICUAKI_PUB_OUT` / `ICUAKI_BLENDED_SUBDIR`
- `ICUAKI_COHORT_SOURCE`（默认 `$ROOT/cohort_source`）
- `ICUAKI_N_BOOT`（默认 2000）
- `ICUAKI_SKIP_RLOS_CLUSTER=1` 跳过 S10/S11/Fig S2
- `ICUAKI_SKIP_CSA=1` 跳过 CSA 外验

## 反例

- 把对话里 `/tmp/icuaaki_r1r2_*` 当下一课题入口
- 表名继续叫 `eval_icuaaki_r1r2_supp`（已改方法名）
- 再写一套 G 盘 hotfix 改 Methods 却不回写 `R/pub_dbpool_methods.R` / assert
