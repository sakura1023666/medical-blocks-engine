# AI-A Decision Tree Round 1 — paper_061 Q2

question: 如何处理多亚型/多终点/多层暴露？多重比较？是否聚合？

## 1. Evidence Map
| id | location | summary |
|---|---|---|
| E1 | Abstract/Results | 双终点：百日咳与破伤风抗体并行 |
| E2 | 2.6 | 16 个单代谢物 + 五类加和 |
| E3 | Results 3.2 | FDR 校正；分层后部分仍显著 |
| E4 | 2.6/Results | 加和为 post hoc 探索 |
| E5 | 2.7–2.8 | qgcomp/BKMR 作混合物降维，非 PCA |

## 2. Mermaid
```mermaid
flowchart TD
  N0[Q2多终点多层暴露] --> N1[双连续抗体终点并行]
  N0 --> N2[16单暴露主分析]
  N0 --> N3[五类加和事后探索]
  N0 --> N4[混合物qgcomp与BKMR]
  N0 --> N5[FDR多重比较]
  N5 --> N6[分层后FDR族范围原文未明确说明]
  N1 --> N7[未设单一主终点优先序 — 原文未明确说明]
```

## 3. Answer
双终点并行报告；单代谢物主分析 + 加和/混合物；FDR 校正，但分层后检验族范围原文未明确说明；无 PCA 复合终点。

## 4. Uncertainty
主/次终点优先级原文未明确说明；分层×双终点×16 暴露的 FDR 族未界定。
