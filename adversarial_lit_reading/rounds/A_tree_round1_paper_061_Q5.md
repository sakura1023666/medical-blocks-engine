# AI-A Decision Tree Round 1 — paper_061 Q5

question: 参数假设？加权？缺失？

## 1. Evidence Map
| id | location | summary |
|---|---|---|
| E1 | 2.1 | 完整病例：缺暴露/抗体/肌酐排除 |
| E2 | 2.2 | LOD 以下用 LOD/√2 |
| E3 | Discussion | 提及 survey weights were applied |
| E4 | Methods 2.5–2.8 | 主模型叙述未详写 svydesign/PSU/strata |
| E5 | 2.5 | 双log 线性假设；BKMR 放宽 |
| E6 | 3.4 | BKMR Rhat 超阈值 |

## 2. Mermaid
```mermaid
flowchart TD
  N0[Q5假设] --> N1[缺失:完整病例+LOD替换]
  N0 --> N2[线性:双log尺度]
  N0 --> N3[加权:Discussion称应用权重]
  N3 --> N4[Methods未详述svydesign — 迁移须核]
  N0 --> N5[BKMR收敛假设可能不满足]
  N0 --> N6[未见MI/m=5叙述]
```

## 3. Answer
完整病例为主；LOD/√2；Discussion 称用了调查权重但 Methods 细节不足；无 MI；BKMR 收敛不佳。

## 4. Uncertainty
权重变量名、是否全部模型加权：原文未充分说明。
