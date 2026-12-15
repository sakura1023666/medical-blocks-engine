# Figure 6. ML DCA training internal and external

## 图面说明
本图为决策曲线分析（DCA）（NHANES 与 CHARLS 左右拼图）：横轴为阈值概率，纵轴为净获益；灰色为 treat-all / treat-none，彩色为各机器学习模型。高事件率结局时阈值轴延伸到患病率附近，避免只画 0–50% 时曲线挤在顶部、图面大片空白。

三面板：A=主库训练集；B=主库内部验证；C=次库外部验证（冻结主库模型）。

## 分析上下文
- 暴露: LAP
- 结局: 糖尿病（原字段 Disease_Group）
- 样本量: NHANES=46651; CHARLS=8696；合计 N=55347
- Grouping: 未记录
- 数据库: NHANES, CHARLS
- 是否拼图: 是

