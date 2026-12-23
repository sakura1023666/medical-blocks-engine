# 小样本 ML 发表入口

逻辑在主仓，课题目录只保留数据、config 与薄封装。

| 步骤 | 命令 |
|------|------|
| 训练 | `python python/ml_small_sample_train.py --matrix ml_matrix.csv --out ml_python_results.csv --models <config model_order>` |
| 表 + 2×4 图 + 补充表 | `Rscript run/ml_small_sample/rebuild_pub_from_probs.R --config <config.R>` |
| 主模型 SHAP | `Rscript run/ml_small_sample/redraw_shap_primary.R --config <config.R>` |
| 发表收口 | `Rscript run/ml_small_sample/finalize_summary_delivery.R --summary …/summary_results --project … --client … --midterm-no-date` |

## 块归位

- SHAP 字体 / 面板 / 拼图：`Blocks/20_shap/`（`shap_primary_kernel`）
- 宽表 + 2×4：`Blocks/26_ml_performance/`（`ml_small_sample_pub`）
- Log-Loss / DeLong / NRI / 超参：`Blocks/28_ml_supplementary/`（`ml_small_sample_supp`）
- 模型集与主模型：`R/ml_small_sample_modelset.R`

## 禁止再犯

- 课题目录写 `16_drop_*.py` / `05b_fig7_shap_windows.py` 当长期方案
- 主模型改成 TabPFN 后 SHAP 仍解释 RF
- SHAP / matplotlib 让 sans 回落到 DejaVu
- `summary_results` 默认交 png/tiff；白名单外文件留给客户
- 改模型集后不重出中期，叙述仍写旧主模型
- 近亲模型（TabPFN vs TabPFNv2）在小 hold-out 上 AUC 相同就当成复制错误；先对概率与排序
