# AI-A Decision Tree Round 1 — paper_061 Q6

question: 如何证明分析有效？

## 1. Evidence Map
| id | location | summary |
|---|---|---|
| E1 | 2.7 | qgcomp 1000 bootstrap CI |
| E2 | 2.8/Table S7 | BKMR 收敛诊断 |
| E3 | Results | FDR；分层敏感性式探索 |
| E4 | Discussion | 横断面、残余混杂、BKMR 探索 |
| E5 | Methods | 无外部验证队列；无 E-value 报告 |

## 2. Mermaid
```mermaid
flowchart TD
  N0[Q6有效性] --> N1[内部:bootstrap CI for qgcomp]
  N0 --> N2[诊断:BKMR Rhat]
  N0 --> N3[多重比较FDR]
  N0 --> N4[无外部验证]
  N0 --> N5[无E-value — 原文未明确说明]
  N0 --> N6[三角法仅部分一致]
```

## 3. Answer
有效性依赖 bootstrap、FDR、BKMR 诊断与多方法互参；无外部验证与 E-value；BKMR 收敛削弱证据强度。

## 4. Uncertainty
分层是否预注册：原文未说明。
