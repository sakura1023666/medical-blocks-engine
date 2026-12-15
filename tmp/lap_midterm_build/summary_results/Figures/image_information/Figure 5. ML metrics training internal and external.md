# Figure 5. ML metrics training internal and external

## 图面说明
本图为多模型平行线指标图（NHANES 与 CHARLS 左右拼图）：横轴依次为 roc_auc、accuracy、sens、spec、f_meas（与主库 performance 宽表同口径）；纵轴为估计值。分类指标用主库训练集 Youden 切点套用到三集，各模型折线连接同一模型的五项指标。

三面板：A=主库训练集；B=主库内部验证；C=次库外部验证（冻结主库模型，不重训）。

## 分析上下文
- 暴露: LAP
- 结局: 糖尿病（原字段 Disease_Group）
- 样本量: NHANES=46651; CHARLS=8696；合计 N=55347
- Grouping: 未记录
- 数据库: NHANES, CHARLS
- 是否拼图: 是

