# AI-A Decision Tree Round 1 — paper_061 Q4

question: 变量/协变量筛选与建模逻辑？预先确定？

## 1. Evidence Map
| id | location | summary |
|---|---|---|
| E1 | 2.4 Fig.S3 | DAG 最小充分集：age, sex, PIR, race/ethnicity |
| E2 | Abstract vs 2.4 | Abstract 另写 BMI、creatinine；与 Methods 不完全一致 |
| E3 | 2.3 | 尿肌酐用于暴露浓度校正（相除） |
| E4 | 2.6 | 无逐步/LASSO；全代谢物进入单模型循环 |
| E5 | 2.6 | 加和事后；分层性别/种族 |
| E6 | Methods | 未见 VIF 表；相关用 Fig.S2/Table S3 |

## 2. Mermaid
```mermaid
flowchart TD
  N0[Q4建模逻辑] --> N1[入模:DAG先验充分集]
  N1 --> N2[不确定性:Abstract含BMI清单漂移]
  N0 --> N3[暴露预处理:肌酐校正+log2]
  N0 --> N4[无自动变量选择]
  N0 --> N5[共线:相关图+加和事后]
  N0 --> N6[无RCS主分析;BKMR放宽非线性]
```

## 3. Answer
协变量以 DAG 先验为主，非 p 值筛选；无 LASSO/逐步；肌酐主用于暴露校正；共线靠相关与加和；主分析无 RCS。

## 4. Uncertainty
BMI 是否入回归：Abstract/Methods 不一致；未见正式 VIF。
