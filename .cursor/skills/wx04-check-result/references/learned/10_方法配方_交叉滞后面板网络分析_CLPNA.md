# 10_方法配方_交叉滞后面板网络分析(CLPNA)

> 来源:141 姜小胖(休闲活动×痴呆,ELSA/HRS/SHARE/CLHLS 四队列面板,2026-09-16 第五批裁决+第七批作者口径写实)首次出厂落地;设计参考=NC 案例文献 Zhang Z et al. Nat Commun 2025;16:6008, doi:10.1038/s41467-025-61089-2(PMID 40595747,141 终稿 [23])。适用:**多波次面板队列项目**的暴露条目级有向预测关联补充分析(人群/疾病无关,同类项目直接套)。与 05 预后套路的 Cox/RCS 主链互补,不替代主分析。

## 一、构网口径(09-16 作者写实版,勿再用旧表述)

- **估网单元**:每队列单独估计(exploratory,不合并)。
- **节点构造**:基线波=预测节点(暴露条目+协变量);基线后**全部波次整合为单一随访结局波**(结局状态+活动条目);重复随访样本**取首次结局事件**。~~"前两波数据构网"~~(第五批初述)已细化为本口径。
- **有向边估计**:每个结局节点对全部基线节点做 **LASSO 惩罚 logistic 回归**,`glmnet::cv.glmnet`,λ = **lambda.min**(交叉验证最小惩罚)。
- **汇总**:`bootnet::estimateNetwork(directed = TRUE)`;**展示**:`qgraph`,边宽=**OR = exp(β)**,颜色编码 β 符号(蓝=负、红=正),箭头=时序方向。
- **稳定性**:bootstrap 重抽样 + case-dropping subsets(bootnet 标准输出)。
- **软件行写实**:R 4.5.1 + mice/survival/rms 之外,**glmnet、bootnet、qgraph 必须点名进 Methods 软件句**(09-16 重评分新增扣分点="未报 CLPNA 估计软件/包")。

## 二、成果物三件套(表-图-注)

| 成果物 | 内容 | 141 实例 |
|---|---|---|
| 主图(Figure 5 位) | 每队列一个面板的有向网络图,粉色节点=结局,DN1/DN2…=暴露条目(条目文字在面板旁图注逐条给出,side legend 列 Disease/DN 内容) | Figure 5 A–D(pdf/png/tiff) |
| 边权表(Table S6 位) | 逐队列 **signed coefficients β**(不是 OR),xlsx 分库 | Table S6-{ELSA,HRS,SHARE,CLHLS}.edgeWeight.xlsx |
| 稳定性附图(Figure S2 位) | case-dropping 上条(Sample 红点 vs Bootstrap mean 黑线+灰带)+ Average correlation with original sample 下线;窄带高位=更稳 | Figure S2 A–D |

图注规矩:说明"基线波=预测波、后续波合一=结局波、边=LASSO 惩罚预测关联、打印边权=exp(β)",边权数值指向 Table S6;**图注零结果数值**(箭头=时序方向必写明)。

## 三、写作口径(三段各一句模板)

1. **Methods**(exploratory 定性开头):"In an exploratory analysis, cross-lagged panel network models of … were estimated separately for each cohort [22,23], with the baseline wave providing the predictor nodes and all subsequent waves integrated into a single follow-up outcome wave…, participants observed at several follow-up assessments contributing their first outcome event. Directed edges were estimated by LASSO-penalized logistic regression … using glmnet::cv.glmnet with the cross-validated minimum penalty (λ = lambda.min), aggregated with bootnet::estimateNetwork (directed = TRUE) and rendered with qgraph, with edge widths mapped to odds ratios, exp(β)…; the stability … bootstrap resampling and case-dropping subsets [24]."
2. **Results**:只写方向模式+稳定性相对高低(如 "most stable in ELSA and SHARE"),挂 Figure 5;Table S6;数值不重复。
3. **Discussion/Limitations 定位词**:descriptive/exploratory only,"pattern more consistent with item-level redundancy within a general engagement construct than with activity-specific pathways"式收束;因果措辞禁用;"require confirmation in independent samples"入 Limitations。
4. **引文三件套**:网络方法综述 Borsboom & Cramer 2013(Annu Rev Clin Psychol)+ **CLPNA 构造法原始出处=NC 案例文献同括**(`[22,23]` 式)+ 稳定性方法 Epskamp 2018(Behav Res Methods,单独挂稳定性句)。交付版裁切时随 Methods 重排。

## 四、本案实测的坑(复用必读)

1. **结局移植陷阱**:NC 原文无死亡结局(其死亡仅作竞争风险敏感性);141 曾把案例文献链错移植成"Table 3=全因死亡",09-16 作者更正=**痴呆新发、时间尺度=确诊新发时的波次间隔年**。CLPNA/Cox 每条链的结局必须逐句对实体产出核对,不照搬案例文献。
2. **"仅作方法背景、正文不声明 CLP"式旧裁决与实体链冲突时按实体定**:S6-edgeWeight 表+bootnet 稳定性图+有向边图=CLPNA 输出铁证,正文按实体写实,不为旧裁决删真实分析。
3. **"构网"两字未对表前不写**:节点构成(哪波对哪波、重复样本取哪条事件)、λ 选择(lambda.min vs lambda.1se)、首次结局规则——全部列作者确认清单;141 即"前两波构网→基线→单一结局波"两轮才定稿。
4. **多库条目不对称**:同类目在不同库条目措辞不同(如 CLHLS"园艺/田间"双节点合并否待确认),网络图 DN 节点逐库定义,不强行统一。
5. **未算的中心性(CS coefficients)不自曝**:没做就不提(全局三禁令③),省略即可,禁写"CS 系数未报"。
6. **估计软件/包不写=评分必扣**:Methods 软件句与 2.7 段两头都要有 glmnet/bootnet/qgraph。

## 五、适用判断与档位

- 需要 **≥2 波面板**、暴露为多条目量表、目标档位偏综合项(8 分档打法有交叉滞后层,见 `03_8分_playbook.md` / 8_Paper03 同款);单波横断面不适用。
- 传统交叉滞后面板模型(CLPM/RI-CLCM)可被 CLPNA 替代或互补:CLPNA 优势=条目级有向边+正则收缩+稳定性诊断,适合作为"主链(回归/Cox)之外"的探索性补充分析节。
