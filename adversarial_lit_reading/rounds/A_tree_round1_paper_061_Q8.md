# AI-A Decision Tree Round 1 — paper_061 Q8

question: 哪些可迁移到我的研究？
我的研究（用户已确认）: NHANES 环境毒物 → 桥本 DN(0/1)；严格A；ATG/TPO仅定义/描述；Fig.2用加和暴露填位；单化学物logistic + qgcomp + BKMR + 性别/种族分层；发病地基。

## 1. Evidence Map
| id | location | summary |
|---|---|---|
| E1 | Methods | 单暴露回归→qgcomp→BKMR 套路可平移 |
| E2 | 2.6 | 性别/种族分层可平移 |
| E3 | 2.6 | 化学加和+相关图可平移（组定义需按本库毒物族重写） |
| E4 | 2.5 | 双log+%效应 → 本课题改 OR |
| E5 | 2.1 | 儿童/邻苯/双抗体 → 不适用原样 |

## 2. Mermaid
```mermaid
flowchart TD
  N0[Q8迁移] --> N1[可直接复用:分析顺序与图角色]
  N0 --> N2[需改编:结局二分类logistic/OR]
  N0 --> N3[需改编:暴露清单非邻苯]
  N0 --> N4[需改编:人群年龄窗与DN定义]
  N0 --> N5[不适用:双疫苗抗体面板原样]
  N0 --> N6[Fig2策略:加和→DN填第二主文图]
  N0 --> N7[加权/MI:按本库缺失与设计列重判]
```

## 3. Answer
可复用方法骨架与图/表角色；必须改结局模型、暴露池、人群与 Fig.1/2 结构（单 DN + 加和升主文）；不照搬邻苯与儿童抗体叙事。

## 4. Uncertainty
本库调查权重列是否齐全；尿肌酐对非尿暴露不适用。
