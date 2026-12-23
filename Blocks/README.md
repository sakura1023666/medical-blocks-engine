# Blocks/

通用分析引擎模块。编号从 `00` 到 `78`，每个编号只对应一个方法目录，序号连续。正式跑批由 `R/pipeline_runner.R` 按 block 名加载。

| 编号 | 目录 |
|------|------|
| `00` | `00_attrition` 纳排流程图 |
| `01` | `01_cumulative_exposure` 累积暴露 |
| `02` | `02_dual_db` 双库对齐 |
| `03` | `03_index` 复合指标 |
| `04` | `04_column_mappings` 列名映射 |
| `05` | `05_data_clean` 数据清洗与入库 |
| `06` | `06_imputation` 插补与分析排除 |
| `07` | `07_baseline` 基线表 |
| `08` | `08_boxplot` |
| `09` | `09_univariate` |
| `10` | `10_multivariate` |
| `11` | `11_vif` |
| `12` | `12_correlation` |
| `13` | `13_cox` |
| `14` | `14_logistic` |
| `15` | `15_obj` |
| `16` | `16_roc` |
| `17` | `17_cutoff` |
| `18` | `18_rcs` |
| `19` | `19_segmented_cox` |
| `20` | `20_shap` |
| `21` | `21_subgroup` |
| `22` | `22_feature_selection` |
| `23` | `23_mediation` |
| `24` | `24_train_validation` |
| `25` | `25_ml_models` |
| `26` | `26_ml_performance` |
| `27` | `27_ml_dual` |
| `28` | `28_ml_supplementary` |
| `29` | `29_shiny` |
| `30` | `30_trajectory` |
| `31` | `31_KM` |
| `32` | `32_plot` |
| `33` | `33_chord_diagram` |
| `34` | `34_lca` |
| `35` | `35_subtype_viz` |
| `36` | `36_stepp` |
| `37` | `37_composite_risk` |
| `38` | `38_IPTW` |
| `39` | `39_environment` |
| `40` | `40_sensitivity` |
| `41`–`78` | 其余方法目录，编号连续、不重复 |
| — | `Figures_Blocks/` `Tables_Blocks/` 出图/出表渲染钩子 |

专题辅助脚本放在对应方法目录的 `scripts/`（如 `65_two_stage_transformer_stroke/scripts/`），不要堆到仓库根目录。

**命名**：`NNblock_<method_snake>.R`。新 block 放进对应方法目录，序号接该目录现有最大号。不要再按套路另建 `_full` 目录，也不要让两个目录共用同一个编号。
