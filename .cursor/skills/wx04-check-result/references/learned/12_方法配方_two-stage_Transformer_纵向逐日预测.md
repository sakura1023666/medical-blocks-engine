# 方法配方 12:two-stage Transformer 纵向逐日风险预测(小时→日两级架构)

> 沉淀:2026-09-25,应 377(创伤性脑损伤 Eric)用户令精读其纵向数据案例文献后沉淀,套路库第 12 号(配方系列第 2 条,与 10 CLPNA 并列)。
> 案例文献:**Yang H, Li J, Zhang C, Pazos Sierra A, Shen B. Predictive model for daily risk alerts in sepsis patients in the ICU: visualization and clinical analysis of risk indicators.** *Precision Clinical Medicine* 2025;8:pbaf003(doi:10.1093/pcmedi/pbaf003,"Methodology"栏目;eICU 脓毒症逐日死亡风险 Transformer)。
> 代码:https://github.com/yanghaoljx/Sepsis-ICU-timeseries
> **定位与分工**:本类项目的**流程主模板 = 08**(十四版步骤/参数表/step06 配方/交付口径),本文件 = **案例文献的设计与写法原版**——复现或按案例文献体例整报告时两文并读;数字冲突以项目 Numbers_Master/changelog 为准,不以本文献抄值。

---

## 一、设计要领(文献原版口径)

1. **输入矩阵**:每小时采样,24 点/日 × 226 特征(vital signs + 实验室 + 人口学广播),按 eICU `offset` 时间序排列,每小时点取最近可用值 → 逐日 24×226 张量。
2. **窗口**:重点前 5 日(临床理由:脓毒症死亡集中于早期,须引文献支撑选择);>5 日住院用**滑动时间窗**滚动更新。
3. **two-stage 架构(本文献定义,★与 374 不同)**:
   - Stage 1 **hour-level Transformer encoder**:逐日把 `batch×days, hours, features` 的时级序列编码 → 日内 average pooling 得日表征;
   - Stage 2 **day-level Transformer encoder**:标准 5 日窗,不足 5 日**掩码**;
   - 输出取 **Day-5 日级表征**接全连接层。
   - ⚠️ 374 的"two-stage = 静态分支+动态分支融合"是**同名异构**;报告里"two-stage"必须按本项目真实架构写实,禁直接沿用案例句(08 A 节同训)。
4. **掩码辩护段**(可直接化用):缺失日可能源于记录技术问题/患者死亡/早出院/转科四种情形,掩码使模型**不对缺失原因作任何假设**,保持 5 日时间结构且不引入偏倚。
5. **缺失处理(文献式)**:时序列 forward imputation(前向填充,保时间连续性)+ 非时序静态列 **random forest imputation**。⚠️ 与 08 C 节三层(MICE pmm m=5)口径不同——按本项目实际写,引用文献时须注明差异,勿混。
6. **不平衡**:focal loss。**划分**:train/val/test = 7:2:1 随机。
7. **对照**:传统 ML 基线 decision tree / XGBoost / MLP / LSTM(输入=24 h 均值压成 226 维日向量)+ 临床评分 APACHE II;指标 AUC / Accuracy / F1,逐日 mean (SD)。
8. **外部验证**:冻结模型直接迁移——本院数据(2021–2023,入 ICU≥5 日,n=417,死 67)accuracy 81.8%、AUC 0.73;MIMIC-IV-3.1(Open Insights ICD-9 `99591/99592/78552`,n=2069,死 1192)accuracy 76.56%、AUC 0.84;外验前"特征选择 + 随机分组"稳定性能。
9. **可解释性**:SHAP 权重热力图(纵轴 24 h,颜色=激活强度);正文每例图仅展示逐日最显著特征,全量入补充图 S1–S5。
10. **临床落地节**(本文献特色,可仿):图形摘要=医院系统集成框架;正文设 Clinical application 小节——数据中心汇集→API 调用→逐日风险输出至监护系统→医生决策闭环,并如实标注"仅完成框架设计"(=04 标准"边界性如实陈述"句式的文献原型)。

## 二、数字锚(仅作复现量级参照,★禁抄进任何报告正文)

- 队列:eICU 13,610(死 2,114 / 存 11,496,死亡率 15.5%);测试集 211 死 + 1,150 存。
- 逐日性能(Day 1→5):AUC 0.87 (0.021)→0.92 (0.009);Accuracy 77.82 (1.63)→83.92 (0.69);F1 0.704 (0.058)→0.804 (0.024)。
- 模型对比(Table 3):DT AUC 0.733 / XGBoost 0.727 / MLP 0.905 / LSTM 0.876 / two-stage Transformer 0.92;APACHE II 0.68。
- 叙事主线 = **"AUC 随住院日递增"**:数据累积→预测确定性上升,这是本类报告 Results/Discussion 的核心论点句。

## 三、Results/Discussion 写法模板(按此文献体例整报告时套用)

- **Results 顺序**:基线(Table 1)→逐日性能 vs 临床评分(Table 2 + Fig 3 ROC/混淆矩阵)→多模型对比(Table 3)→SHAP 逐日热力图(Fig 4)→外部验证→临床应用框架。
- **Discussion 五段骨架**:
  1. 架构优势段(日内+跨日双依赖;逐日性能上升的机理解释);
  2. **逐日 top 特征段**(本文献最大篇幅):Day1 lactate/TV/chloride/glucose/IBW → Day2 RDW/albumin/ALP/Ca → Day3–4 PT/APTT/通气参数(peak insp./plateau pressure/TV per kg IBW/RR)→ Day5 RBC/WBC/creatinine;每日一段 = **模型发现句 + 该指标的病理生理解释 + 密集文献支撑**(一篇指标一段,引用带方向与阈值,如 lactate ≥4 mmol/L ↔ 28% 院内死亡);
  3. Day-5 时点选择辩护段(死亡时间分布引文);
  4. Limitations 段(三件套:时序稀疏+前向填充可能失真、**development 库单中心**限制泛化、性能受输入数据质量/缺噪敏感;收尾"正在收集真实世界数据验证"=未来工作句);
  5. Conclusion(参数化汇总 + 未来方向:更多数据源如 MetaSepsisBase、精化特征选择)。
- **统计段**:SPSS 做描述统计,Mann–Whitney U(连续)+ χ²(分类);硬件与配置写实(i7-12700F/32 GB/RTX 3060Ti/Windows 11)——三禁令①的正面示范(给了就写,无"未记录"句)。

## 四、案例已知短板(复现与评分必补强,勿照抄)

1. **组间比较检验错位**:ROC/性能比较用 Mann–Whitney U(Fig 3 图注),规范应为 **DeLong**(AUC 比较)+ bootstrap CI;08 R3 审稿问题点同源。
2. **时点信息口径含糊**:"Day 3 model relies on Day 1 and Day 2"——Day-t 预测究竟用 ≤t 还是 <t 日数据、因果掩码如何实现,全文未定 = 374 A12/08 J 清单必问项。
3. **逐日测试集漂移**:Day-t 评估隐含"住院≥t 日"子集,各天是否同一测试集无口径句 = 选择偏倚必点;复现须写衔接句(08 E 节三段链)。
4. **SD 无定义**:重复运行次数未给,mean (SD) 语义不明(377 已由作者解决:bootstrap n_boot=400、seed=42、L120 test set n=67,同批协议——此类口径句是案例文献所缺、我们稿件必须超出的部分)。
5. **外验自相矛盾**:外部验证要求 ICU≥5 日,与掩码段"短住患者同样可用"叙事冲突;外验回落(AUC 0.73)亦无 CI、无"域迁移衰减"机理解释。
6. **Table 1 描述口径打架**:Methods 写 median (IQR)+MW-U,Table 1 题注却是 mean (SD)——**全文统一描述口径**(08 H 节:median (Q1,Q3))。
7. Table 3 P 值列(<0.001)无检验名称;输出层"continuous value"回归/分类表述混用。
8. 无校准(Brier/校准曲线)、无阈值敏感性、无决策曲线——08 R3 审稿问题点清单的标配补强项。
9. 代码链接置于 Methods 正文(GitHub),Data availability 与补充材料走期刊制式;复现交付时对应"代码可用性声明"节(04 标准/11.9 配套)。

## 五、引用著录(即用)

```
[Yang2025-sepsis-ts] Yang H, Li J, Zhang C, Pazos Sierra A, Shen B. Predictive model for
  daily risk alerts in sepsis patients in the ICU: visualization and clinical analysis of
  risk indicators. Precis Clin Med. 2025;8:pbaf003. doi:10.1093/pcmedi/pbaf003.
```
(本类项目的 C5 方法学引用清单——Transformer/SHAP/focal loss/XGBoost/LSTM/AdamW/PyTorch/数据库/评分量表原始文献——照 08 I 节复用;本文献本身即案例论文,进 C1/C5。)

## 六、流程挂接

- 项目执行:08 主模板十四版 1–11 步,步 2 人工关卡 = 08 J 清单 + 本文件第四节"必补强"逐项裁决。
- 评分:口径 v3(方法+结果裁切,表格内嵌);中期报告:08 step06 配方。
- 交付:双语(规则 10)、标准名 `<暴露>_<结局>_two-stage transformer_EN/_CN.docx`、STROBE 照常(观察性预测模型研究适用 TRIPOD 报告规范,评分如抓可补 TRIPOD 清单——与预后类 STROBE 并行或替代由作者裁决)。
