# Figure 4. ML calibration training internal and external

## 图面说明
本图为多模型校准曲线（NHANES 与 CHARLS 左右拼图）：横轴为预测概率，纵轴为观测事件频率；对角线为完美校准参考。用于评估对 糖尿病 的概率是否可校准，不替代 ROC 判别。

三面板：A=主库训练集；B=主库内部验证；C=次库外部验证（冻结主库模型）。

## 分析上下文
- 暴露: LAP
- 结局: 糖尿病（原字段 Disease_Group）
- 样本量: NHANES=46651; CHARLS=8696；合计 N=55347
- Grouping: 未记录
- 数据库: NHANES, CHARLS
- 是否拼图: 是

