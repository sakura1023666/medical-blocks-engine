# Figure 1. Flowchart

## 图面说明
本图为纳排流程图（NHANES 与 CHARLS 左右拼图），展示outpatient cohort construction相关分析队列从原始提取到最终纳入的逐步筛选。左列为主流程，右侧为对应排除原因与人数，底部分叉为发病病例/对照（或预后死亡/存活）。

多库拼图：A 面板=NHANES；B 面板=CHARLS。

各库逐步人数（来自与图1同一来源的 Flowchart_attrition.csv，相邻步差额为本步排除人数）：

### NHANES

- Starting cohort：n=62,727
- Age filter (Age >= 20; excluded 0)：n=62,727
- After data cleaning：n=62,727
- After excluding missing LAP：n=46,651（本步排除 16,076 人）
- After imputation：n=46,651
- Eligible survey-weighted cohort：n=45,035（本步排除 1,616 人）
- 底部分叉：Yes group n=7,127；No group n=37,908

### CHARLS

- Starting cohort：n=16,364
- Age filter (Age >= 20; excluded 0)：n=16,364
- After data cleaning：n=16,364
- After excluding missing LAP：n=8,696（本步排除 7,668 人）
- After imputation：n=8,696
- 底部分叉：Yes group n=2,455；No group n=6,241

指标级最终分析样本量：NHANES=46651；CHARLS=8696；合计 N=55347。

## 分析上下文
- 暴露: LAP
- 结局: outpatient cohort construction（原字段 Disease_Group）
- 样本量: NHANES=46651; CHARLS=8696；合计 N=55347
- Grouping: 未记录
- 数据库: NHANES, CHARLS
- 是否拼图: 是

