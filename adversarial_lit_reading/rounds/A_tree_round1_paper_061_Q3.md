# AI-A Decision Tree Round 1 — paper_061 Q3

question: 方法与既有方法区别？为何选此法？换方法结论会变吗？

## 1. Evidence Map
| id | location | summary |
|---|---|---|
| E1 | 2.6 | 单化学物线性回归（双log） |
| E2 | 2.7 | qgcomp 混合物 + 1000 bootstrap |
| E3 | 2.8 | BKMR 非线性/交互；10000 iter |
| E4 | Results | 线性/qgcomp 有信号；BKMR overall 空+收敛差 |
| E5 | Discussion | 三角互证混合物；BKMR 探索 |

## 2. Mermaid
```mermaid
flowchart TD
  N0[Q3方法选择] --> N1[基线:单暴露线性回归]
  N0 --> N2[混合物1:qgcomp可解释权重与总体psi]
  N0 --> N3[混合物2:BKMR捕捉非线性交互]
  N2 --> N4[相对WQS:qgcomp不强制同向权重]
  N3 --> N5[相对仅线性:可检交互但收敛脆弱]
  N0 --> N6[三角法:方法间结论不完全一致]
```

## 3. Answer
相对单暴露线性，qgcomp/BKMR 处理混合物；相对 WQS，qgcomp 不强制同向。换方法后显著性与效应量不完全一致，故不能声称三角完全一致。

## 4. Uncertainty
未与 WQS/弹性网直接头对头；BKMR 收敛限制可比性。
