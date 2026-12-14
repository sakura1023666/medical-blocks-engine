# 单个动态暴露（single dynamic exposure） → 疾病发生 → 动态因果推断 + 个体化治疗效应（IT

- composer_id: `85a2b5ea-339a-4a1a-8c1f-360281ebfc27`
- time: 2026-09-23 11:39
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/85a2b5ea-339a-4a1a-8c1f-360281ebfc27/85a2b5ea-339a-4a1a-8c1f-360281ebfc27.jsonl`

---

## 用户

单个动态暴露（single dynamic exposure） → 疾病发生 → 动态因果推断 + 个体化治疗效应（ITE/Heterogeneous Treatment Effect） 我想做这个方向的研究，给我几篇2026年的5分以上文献

## 助手

先按项目规范核对可用技能，再检索 2026 年、影响因子 5 分以上、且贴近「单动态暴露 → 发病 → 动态因果 + ITE/HTE」的文献。
[tool_call: Read]
[tool_call: GetDynamicTools]
[tool_call: GetDynamicTools]

## 助手

按规范先检索，再核对期刊影响因子与论文是否真实存在。接下来会并行搜 PubMed 和近年因果推断/ITE 文献。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: Glob]

## 助手

已有一批候选，但还要核对：是否为 2026 年发表、期刊 IF 是否 ≥5，以及是否真覆盖「单动态暴露 + 发病 + ITE」。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

继续核对期刊、发表年和影响因子，并补搜 Environment International、Epidemiology 等更高分期刊上的 2026 年文章。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: Read]
[tool_call: Read]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Grep]

## 助手

先说结论：**2026 年几乎没有一篇 IF≥5 论文，把「单个时变暴露 → 发病 → 动态因果 + ITE/HTE」四块一次做完。** 现有高分文要么做动态暴露的人群平均效应，要么做静态干预的个体效应。下面只列已核实的 **2026 年、期刊最新 JCR IF≥5** 文献；IF 用出版社/JCR 2025 年指标（2026 年论文还没有自己的 2026 IF）。

---

## 最贴近你方向的 2026 高分文献

### 1. 动态暴露 + 发病 + 纵向因果（缺 ITE）

**Kakhaia S, Portengen L, Oberski D, Chadeau-Hyam M, Vermeulen R.**  
An exposome approach to estimating causal effects of time-varying air pollution mixtures on CVD incidence.  
*Environment International*. 2026;215:110441.  
DOI: [10.1016/j.envint.2026.110441](https://doi.org/10.1016/j.envint.2026.110441)  
**IF ≈ 9.7**

UK Biobank 上，把 **逐年 PM2.5 / NO2** 当成时变暴露，结局是 **10 年累积 CVD 发病**。干预用 **modified treatment policy**（按比例降暴露、以及净零政策情景），估计用 **sequential doubly robust** + ensemble learning，并处理删失。25% 降暴露对应 10 年累积发病 −0.62/100（RR 0.90）。

这是目前最接近「单（类）动态暴露 → 发病 → 动态因果」的 2026 高分应用。缺的是个体 CATE/ITE，估的是政策级平均效应。

---

### 2. 流行病学里的 ITE/HTE 操作手册（缺动态暴露）

**Komura T, Bargagli-Stoffi FJ, Arah OA, Inoue K.**  
Estimating and discovering heterogeneous treatment effects using machine learning in epidemiological studies: a practical guide.  
*International Journal of Epidemiology*. 2026;55(3):dyag092.  
DOI: [10.1093/ije/dyag092](https://doi.org/10.1093/ije/dyag092) · PMID: 42287695  
**IF = 5.7**

系统讲 meta-learner、causal forest、CATE 校准、绝对/相对尺度解释，并给代码。覆盖 RCT 和观察性研究。这是你做 ITE 时最该对标的 2026 方法文。

注意：示例仍是 **基线协变量上的静态处理**，不是时变暴露下的 longitudinal CATE。

---

### 3. 个体效应如何写进高分临床期刊（框架，不是估计算法）

**Coral DE, Sargent JL, Carrasco-Zanini J, et al.**  
Five tenets for advancing evidence-based precision medicine.  
*Nature Medicine*. 2026;32:1211–1222.  
DOI: [10.1038/s41591-026-04309-6](https://doi.org/10.1038/s41591-026-04309-6)  
**IF ≈ 50–52.5**

Perspective：风险异质性、治疗反应异质性、信号稳健性、精度试验设计、个体/社会风险收益。审稿人会按这个口径问你：ITE 是否可重复、是否优于平均效应、是否能指导决策。不提供 g-formula / LMTP 公式。

---

### 4. 高分临床落地：平均效应 vs 个体效应必须分开写

**Drake C, Buckman C, Brucker A, et al.**  
Produce Prescription Subsidy for Patients With Diabetes: A Pragmatic Randomized Clinical Trial.  
*JAMA Internal Medicine*. 2026;186(4):416–424.  
DOI: [10.1001/jamainternmed.2025.8008](https://doi.org/10.1001/jamainternmed.2025.8008)  
**IF ≈ 23–26**

同一试验的主文是 **ATE 阴性**（12 个月 HbA1c 未改善）。后续 HTE 分析发在 ADA 新刊 *Diabetes Obesity and Cardiometabolic CARE*（2026，新刊尚无稳定 IF，故不计入「5 分以上」）。

对你有用的是发表策略：主文先锁平均因果，ITE 单独成文，且不能把阴性 ATE 写成「人人无效」。

---

## 2026 年相关、但未达 IF≥5（方法上更贴动态因果）

这些不能当「5 分以上文献」交差，但写 Methods 时几乎避不开：

| 文献 | 期刊 / 出处 | 为何相关 | 为何不进主清单 |
|---|---|---|---|
| Oganisian A. Considerations for estimating causal effects of informatively timed treatments. 2026 | *Epidemiology* 37(2). DOI: 10.1097/EDE.0000000000001943 | 治疗时机本身是时变混杂，g-methods 必须调 waiting time | 期刊 IF **4.4** |
| Cai 等. Causal estimands… N-of-1 mobile device data. 2026 | *Biostatistics* 27(1):kxag014 | 时变暴露的个体动态效应、g-formula、人与时间双重异质性 | *Biostatistics* 通常 **<5** |
| Hoffman 等. Estimating effects of LMTPs on rates of change. 2026 | *Statistics in Medicine*. DOI: 10.1002/sim.70604 | 连续时变暴露 + LMTP，但结局是轨迹斜率不是发病 | *SIM* 通常 **<5** |
| arXiv:2605.24167 (2026-05) | 预印本 | LMTP 可依赖**整个自然治疗史**；应用是延迟疼痛治疗后的 **12 个月 OUD 发病** | 尚未见 IF≥5 期刊正式发表 |

---

## 对你这个选题意味着什么

四块里，2026 高分文是**拆开的**：

| 你要的块 | 2026 高分里谁在做 | 缺口 |
|---|---|---|
| 单个时变暴露 | Env Int 空气污染（连续、逐年） | 多数 HTE 文仍是基线一次处理 |
| 疾病发生 | Env Int 的 CVD 累积发病 | ITE 文多为死亡/加重/化验值 |
| 动态因果（时变混杂、g-methods/LMTP） | Env Int；方法多在 *Epidemiology/SIM* | 高分临床刊很少写 identification |
| ITE / CATE | IJE 指南；Nat Med 框架 | 几乎都不是 longitudinal CATE |

**可发表切口**（也是空白）：把 **LMTP / sequential DR / g-formula** 的时变单一暴露，接到 **history-conditional CATE** 上，结局用 **发病或累积发病**，并按 IJE 2026 的校准/尺度/解释来写。审稿时用 Nat Med 五条检查「这是可决策的个体效应，不是再拟合一层交互」。

如果你确定病种（如糖尿病、CVD、认知、AKI）和暴露类型（连续剂量 / 二分类用药 / 环境），我可以按同一口径再收一 lupus 该病 2024–2026 的对标清单。

## 用户

Kakhaia S, Portengen L, Oberski D, Chadeau-Hyam M, Vermeulen R.
An exposome approach to estimating causal effects of time-varying air pollution mixtures on CVD incidence.
Environment International. 2026;215:110441. 这篇文献具体怎么做

## 助手

先核对可用技能，再尽量拿到这篇 *Environment International* 原文，按研究设计、暴露、结局、因果识别和估计步骤说明他们具体怎么做。
[tool_call: Read]
[tool_call: GetDynamicTools]
[tool_call: GetDynamicTools]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

论文是 CC BY，正在抓全文 PDF 和方法细节，避免只凭摘要复述。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: Shell]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: Read]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

OpenAlex 上有全文 PDF。正在下载并解析方法部分。
[tool_call: Shell]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: CallDynamicTool]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]

## 助手

[tool_call: Read]

## 助手

[tool_call: Read]

## 助手

这篇是 **UK Biobank 上的靶试验模拟 + 纵向修正治疗策略（LMTP）**，估的是「如果每年都把住址 PM2.5 和 NO2 一起改掉，10 年累积 CVD 发病会差多少」。它做的是**人群平均政策效应**，不是个体 ITE。下面按原文 Methods 把流水线拆开。

---

## 他们到底在回答什么

传统空气污染文多半是：Cox + 基线一次暴露 + 每 5 μg/m³ 的 HR。作者认为这回答不了监管问题。

他们改成：

> 在符合入组的 UKB 人群里，把每年住址上的 **PM2.5 + NO2 联合**按某种现实政策改掉，10 年累积 CVD 发病（含 CVD 死亡）相对「自然病程」差多少。

设计按 Hernán 的 **target trial** 七要素写（资格、策略、分配、结局、随访、对照、分析计划），对应补充表 S1–S2。

因果量是反事实累积发病：

\[
\theta = E[Y(A^d)]
\]

\(A^d\) 是 **modified treatment policy**：每人每年的干预暴露 = 其**自然暴露的函数**（按比例往下压），不是「全国统一改成某个固定值」。这样更贴近政策、也更不容易破 positivity。

---

## 队列怎么建

| 步骤 | 原文做法 |
|---|---|
| 数据 | UK Biobank，2006–2010 入组 |
| Time zero | **每人自己的基线体检日**（不是统一日历年） |
| 时间轴 | 从 time zero 起切成 **10 个 1 年区间** |
| 合格 | 基线无既有 CVD |
| 排除 | 基线 CVD \(n=35{,}907\)；暴露/协变量缺失 >50% \(n=496\) |
| 分析样本 | **464,115** |
| 事件 | CVD 发病或 CVD 死亡 **46,835** |
| 删失 | 其他原因死亡 33,561；失访 1,197，一律当删失 |
| 随访终点 | 发病 / 死亡 / 失访 / **2020-12-31**，取最早 |

他们刻意用「入组后第 t 年」，因为入组日历年不同。

---

## 暴露怎么来（单个时变「混合物」）

- 污染物：**PM2.5 和 NO2**（联合，不是 5–6 种全混合物）。
- 模型：Shen 等 2024 的 **欧洲尺度 LUR**，第一次挂到 UKB；25 m 分辨率，2005–2019。
- 赋值：每人每年用**住址**上的年均值。
- **滞后 1 年**：第 \(t\) 年用的是 \(t-1\) 年均值，保证暴露窗口完全在结局年之前。
- 交叉验证 \(R^2\)：NO2 0.66，PM2.5 0.77。
- 相关很强：10 年 Spearman 均值约 **0.74**。所以主分析必须是**联合干预**；单污染物干预只当敏感性。

文里把年均值写成 10.5 / 22.5 **mg/m³**，按空气污染惯例应是 **μg/m³**，这是排版笔误。

---

## 结局怎么定

复合终点（Elliott 2020）：

- 心肌梗死
- 非出血性卒中
- 心绞痛
- 短暂性脑缺血发作
- 加上同一套 ICD-9/ICD-10 的 **CVD 死亡**

来源：住院记录 + 国家死亡登记。基线既有 CVD 还用自报病史排除。

这样把「发病」和「因 CVD 死掉」绑在一起，减少因心血管死亡造成的信息性删失。作者也承认：严重程度不同的事件捆在一起，解释会变糊。

---

## 混杂怎么选（这篇的方法卖点）

先从 UKB 抽出 **75** 个候选（人口学、社会经济、建成环境、生活方式、气温/噪声、临床中间因素），再走两套调整集。

**1. 知识集（对照）**  
年龄、性别、吸烟/包年、饮酒、出生国、教育、收入、MET、饮食分、1 km 绿视、**评估中心地区**、城乡、到主干道倒数距离，加上时变气温。

**2. 主分析：数据驱动 CSD**

1. 用 **GRaSP**（Tetrad）在 UKB 上学生图  
2. 加入生命历程**时间先验**（谁不能指向谁）  
3. **非参数 bootstrap 500 次**，只保留出现 >50% 的边  
4. 不看整张大图，只看暴露和结局周围的局部结构  
5. 用 VanderWeele 的 **disjunctive cause criterion**：调整「暴露的因、结局的因、或两者」，去掉工具变量  

主模型留下 **39** 个变量，包括评估中心地区、道路/交通、绿地、气温、吸烟、收入等（原文 3.2 节有完整名单）。

**地区为什么麻烦（他们自己写得很清楚）**  
评估中心地区被当成住址区域的粗代理：

- 留着：可能挡住空间混杂，而且净零情景本身是**按地区定义**的 MTP，留地区才能满足 SDR 的渐近条件  
- 去掉：效应放大 **一倍以上**（25% 降暴露：RD −0.62 → −1.62）  

作者明确说：这既可能是「真的控住了空间混杂」，也可能是「把识别所需的暴露变异砍掉了」，**数据分不开**。所以主文以「带地区」为准，无地区只作敏感性。

**缺失**：Python `miceforest` + LightGBM，**m=10**，然后连续变量取 10 套均值、分类取众数，**折成一份完整数据再估因果**。这不是把 10 套 complete 分别跑完再 Rubin 合并。

---

## 反事实干预怎么定义（LMTP）

参照是「不干预 / 自然病程」。另外两个：

**干预 1：每年联合降 25%**

\[
A_t^d = 0.75 \times A_t^{\text{自然}}
\]

PM2.5、NO2 每年都乘 0.75。依据是英国清洁空气区 / ULEZ 事后大约降了 26–31%。

加权年均：PM2.5 10.5 → 7.9；NO2 22.5 → 16.9。

**干预 2：净零/控排共效益（接到 2050 情景）**

1. 用 Macintyre 2023 的 EMEP4UK 化学输送模型，拿英格兰 9 区 + 苏/威/北爱的 2050 人口加权浓度  
2. 用 **评估中心所在区** 当代理住址区  
3. 算「研究期末该区观测均值 → 2050 情景」需要降百分之几  
4. 把这个**区、年特异百分比**套回每人每年的自然暴露  

加权年均被压到约 PM2.5 5.2、NO2 6.1。

为什么不用「全国一律降到 WHO 限值」：那种静态干预很容易破 positivity；MTP 只是平移每个人自己的自然值，更落在数据支撑里。

---

## 估计器怎么跑

识别靠三条：consistency、positivity、**逐期强序贯可忽略**（没有未测的时变混杂）。

估计用 Díaz 等 2023 的 **ICE g-formula + sequentially doubly robust (SDR)**，R 包 **`lmtp`**：

1. 从第 10 年往回做迭代条件期望：先建模结局，再在干预暴露下算伪结局，一层层回到 \(t=1\)  
2. 同时估**处理机制**，用 **density ratio**（改写成分类问题）把观测数据重权到干预分布  
3. 每一年只要「结局模型或暴露模型对一个」，该年就一致（逐期双重稳健）  
4. 删失按无信息删失处理  
5. 标准误来自 **EIF**，RD 用 delta method，给 Wald 95% CI  

**Nuisance 模型**用 **discrete Super Learner**（5 折 CV，选 CV 风险最小的那一个，不是加权堆叠）：

- GLM  
- GAM  
- MARS/EARTH  
- 前馈神经网络  
- RPART  

10 个时点都 cross-fit。最后 CV 风险最小的往往是 GLM / GAM / MARS，不是神经网络。计算在帝国理工 HPC 上并行。

报告三种数：

- 绝对风险差 RD  
- 相对风险 RR  
- **TEA**（避免事件数）= 分析人群 × RD  

---

## 主结果（带地区的数据驱动调整集）

10 年累积发病，自然病程约 **6.87%**。

| 情景 | RD（每 100 人） | RR | 避免事件 |
|---|---|---|---|
| 联合降 25% | **−0.62**（−0.70, −0.55） | 0.90 | 2,611 |
| 净零共效益 | **−1.05**（−1.12, −1.07） | 0.85 | 4,423 |

敏感性（只记方向）：

- 只降 NO2：RD −0.44；只降 PM2.5：−0.13 且很不稳——相关太高，几乎没有「降一种、另一种不变」的数据支撑  
- 知识集：25% 情景 RD −0.84，和主分析同方向  
- 去掉交通/环境近工具变量：几乎不动  
- **去掉地区**：25% 情景变成 −1.62，净零变成 −2.94  

所以主数字高度依赖「地区算不算混杂」。

---

## 整条流水线（按时间）

```mermaid
flowchart TD
  A["UKB 基线无 CVD<br/>n=464115"] --> B["住址 LUR 年暴露<br/>滞后1年"]
  B --> C["75个候选协变量"]
  C --> D["GRaSP+先验+bootstrap500"]
  D --> E["disjunctive cause<br/>主分析39变量含地区"]
  E --> F["MICE/LightGBM 折成1套"]
  F --> G["定义 LMTP<br/>降25% 或 按区净零"]
  G --> H["lmtp SDR + Super Learner<br/>10年 ICE g-formula"]
  H --> I["对比自然病程<br/>RD / RR / TEA"]
```

---

## 和你那个方向差在哪

| 你要的 | 这篇做了没有 |
|---|---|
| 单个（类）动态暴露 | 做了：住址年暴露，滞后 1 年；但是 **两种污染物联合** |
| 疾病发生 | 做了：10 年累积发病/CVD 死亡 |
| 动态因果 | 做了：时变混杂、ICE g-formula、LMTP、SDR |
| ITE / HTE | **没做**。只有人群平均政策效应 |

另外几个方法选择也要看清：

- 缺失插补后**折叠成一份数据**，没有按 m=10 分别估再合并  
- Super Learner 是 **discrete**（挑一个），不是加权 ensemble  
- 主调整集很大（39 个），作者承认可能混进近工具变量，主要冲击来自**地区**  
- 没有做个体 CATE，也没有按年龄/共病分层的条件效应（描述里只有 KM 按年龄分层）

如果你要复用到自己课题，可直接抄的骨架是：**靶试验 → 时变单一暴露的 LMTP（按比例平移）→ CSD/文献定调整集 → `lmtp` SDR → 累积发病 RD**。ITE 必须在这套之上再加 history-conditional CATE，这篇原文没有这一步。需要的话我可以按他们的 `lmtp` 设定，对照写成你课题的可执行分析提纲。

## 用户

有没有临床方向的啊，比如某个炎症指标

## 助手

你要的是临床暴露（例如某个炎症指标），不是空气污染。我先检索时变炎症标志物 + 发病 + 动态因果（LMTP/g-formula/MSM）的高分文献，再按是否真做因果、是否 2026、IF 是否达标来筛。
[tool_call: Read]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

有临床方向，但**2026 年 IF≥5、而且把某个炎症指标当成「时变因果暴露」、用 LMTP/g-formula 去估发病**的文章，我没检索到。炎症在现有动态因果文里，多半是**混杂或中介**，不是 Kakhaia 那种被干预的暴露。

---

## 先说清楚差在哪

Kakhaia 的结构是：

> 每年改 **A（暴露）** → 10 年累积发病

你要的临床版应是：

> 每年改 **hs-CRP / IL-6 / NLR** → CVD / 糖尿病发病

2026 高分临床刊里，炎症几乎都走两条别的路：

1. **药当暴露**（MTX、他汀、IL-6R 抗体），CRP 只是监测指标  
2. **遗传当工具**（IL-6 通路 MR），不是纵向 LMTP  

所以不是「没有临床因果」，而是**几乎没人用动态因果去干预一个炎症化验值**。

---

## 最接近的临床动态因果（不是 2026 高分，但方法对得上）

### 1. 2026，临床暴露，但是血压不是炎症，结局是轨迹不是发病

**Shahu A, Xia W, Wei Y, Malinsky D.**  
Estimating effects of LMTPs on rates of change in health outcomes.  
*Statistics in Medicine*. 2026. DOI: [10.1002/sim.70604](https://doi.org/10.1002/sim.70604)

- 暴露：时变 **收缩压**（连续临床指标）  
- 干预：LMTP，每年把血压按自然值平移  
- 结局：痴呆进展**斜率**，不是发病  
- 数据：Columbia Brain Health DataBank  

方法上最像 Kakhaia（`lmtp` + 连续时变暴露），但期刊 IF 通常 **<5**，也不是炎症。

### 2. 炎症当**中介**，不是暴露（临床问题最贴）

**Shinozaki T, et al.**  
Mediational g-formula… atorvastatin’s effect on CVD via cholesterol lowering and anti-inflammatory actions.  
*Statistical Methods in Medical Research*. 2021. DOI: [10.1177/09622802211025988](https://doi.org/10.1177/09622802211025988)

- 暴露：阿托伐他汀（时变用药）  
- 中介：LDL + **白细胞计数**（原文写明：没有 CRP，用 WBC 代替抗炎通路）  
- 结局：6 年 CVD 复合事件  
- 方法：mediational g-formula  

总效应 RD −3.65%；经 LDL −0.90%；经 WBC **几乎为 0**（−0.03%）。

这是「临床炎症 + g-formula + 发病」里最完整的一篇，但炎症不是 A，是 M。

### 3. 炎症当**时变混杂**（2026 临床，但暴露是药）

**RA 生物制剂安全性的纵向 MSM**  
*Drug Safety*. 2026. DOI: [10.1007/s40264-026-01687-1](https://link.springer.com/article/10.1007/s40264-026-01687-1)

- 暴露：b/tsDMARD 切换  
- 时变混杂：每 3 个月更新的 **ESR、CRP**  
- 方法：MSM + IPW  

CRP 在这里是「影响下一次用药、又被上次用药改变」的 L，不是被干预的指标。

同类更早、分数更高：

**Johnson TM, et al.** MTX 与 RA 患者新发 CVD，MSM；DAS28-CRP 做时变疾病活动/中介。  
*Annals of the Rheumatic Diseases*. 2021;80:1385. IF 通常 >10。

### 4. 临床指标当暴露的 g-formula 经典（不是炎症，但是「某个化验/体征 → 发病」）

**Vangen-Lønne AM, et al.**  
Effects of hypothetical interventions on ischemic stroke using parametric g-formula.  
*Stroke*. 2019. DOI: [10.1161/STROKEAHA.119.025749](https://doi.org/10.1161/strokeaha.119.025749)  
**IF 通常 >7**

MESA 队列，11 年缺血性卒中。干预的是：

- BMI <25  
- 血压 <140/90  
- 戒烟  
- HDL、LDL  
- 运动  

**CRP、纤维蛋白原只是基线混杂，没有被干预。** 男人联合干预可降约 85% 风险。这是临床方向里最接近 Kakhaia「政策情景」写法的高分应用。

再早一篇锚点：

**Taubman SL, et al.** Intervening on risk factors for CHD: parametric g-formula.  
*IJE*. 2009;38:1599–1611.（吸烟、运动、饮食、饮酒 → CHD）

---

## 炎症本身：高分临床在做什么（不是动态暴露）

| 路线 | 代表 | 和你方向的关系 |
|---|---|---|
| RCT 干预炎症通路 | CANTOS（canakinumab / IL-1β），*NEJM* 2017 | 金标准，但是一次随机，不是时变观察暴露 |
| 遗传干预 IL-6 通路 | Georgakis 等，*BMC Medicine* 2022；IL6/IL6R MR | 支持 **IL-6 信号** 对 CVD 可能因果 |
| 遗传干预 CRP | *BMJ* 2011 IPD MR | **CRP 本身多半不是冠心病原因** |
| 重复测量关联 | Parrinello 等 hs-CRP 6 年变化 → 糖尿病/CVD | 时变，但是 Cox，不是 g-methods |

这就是高分刊很少写「把 CRP 每年压低 25%」的原因：CRP 更像下游标记，直接拿它当 A 做 LMTP，审稿会问「你干预的是标记还是通路」。

---

## 对你选题的含义

如果你要「Kakhaia 的临床炎症版」，2026 高分里**没有现成模板**。更稳的切口是下面三个之一：

1. **暴露改成可干预的临床连续量**（血压、HbA1c、LDL、体重），用 LMTP 估发病 —— 方法直接抄 Kakhaia / Shahu 2026。  
2. **暴露是抗炎药或 IL-6 通路干预，炎症指标做时变中介** —— 对标 Shinozaki 2021，比「干预 CRP」更好讲。  
3. **真要做 hs-CRP / NLR 当 A**：必须在 Methods 写清这是 **MTP on a surrogate**，并引用 CRP-MR 阴性、IL-6-MR 阳性，否则会被说成把标记当原因。

如果你指定一个指标（hs-CRP、IL-6、NLR、铁蛋白、GDF-15）和一个结局（CVD、糖尿病、痴呆），我可以按这个口径再收一 lup 该指标的「动态关联 vs 真因果」对标清单。

## 用户

2026 高分，给我一篇做发病的，单暴露的的，什么方法都行，最好使用公共数据库就能做的，高分的

## 助手

按你的新口径检索：2026 年、高分期刊、单暴露、结局是发病、最好用公共库。先核真实论文再给你一篇最可复用的。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Read]

## 助手

就一篇，按你现在的口径选这篇。

---

**Kurt B, Reugels M, Schneider KM, et al.**  
C-reactive protein and cardiovascular risk in the general population.  
*European Heart Journal*. **2026;47:1799–1810**.  
DOI: [10.1093/eurheartj/ehaf937](https://doi.org/10.1093/eurheartj/ehaf937)  
OA PDF：[这篇](https://www.zhh.ch/sites/default/files/zhh/2026/files/CRP_GenerlaPopulation_ehaf937.pdf)

- **期刊 IF**：EHJ 最新 JCR 大约 **35+**  
- **单暴露**：基线 **hsCRP**（一个炎症指标）  
- **发病**：无 ASCVD 人群的 **新发 MACE**（另报心血管死亡、全因死亡）  
- **库**：UK Biobank，**448,653** 人；方法就是 Cox，公共库能复现  
- 年份：印刷卷是 **2026 年第 47 卷**；网上提前发表是 2025-12-11。若你卡「必须 2026 年上线」，下面补一篇 2026-05 的。

主结果（调整后）：hsCRP **>3 vs <1 mg/L**，MACE **+34%**，心血管死亡 **+61%**；**≥2 vs <2 mg/L**，MACE **+22%**。加进 SCORE2 后连续 NRI **14.1%**。约 1.6 万人 4.4 年后复查，hsCRP 长期较稳，所以他们用**一次基线值**当暴露。

UKB 字段：`30710`（hsCRP）。申请过 UKB 就能按他们的纳排重跑。

---

若必须「2026 年才上线」：

**McParland J, Rikhi R, Bhatia HS, et al.**  
Comparative associations of LDL-C, Lp(a), hsCRP, and IL-6 with cardiovascular risk… UK Biobank and MESA.  
*Progress in Cardiovascular Diseases*. 2026 May 22.  
DOI: [10.1016/j.pcad.2026.05.005](https://doi.org/10.1016/j.pcad.2026.05.005)  
PMID: 42173333  
期刊 IF 大约 **9–10**。

也是发病（incident ASCVD），UKB + MESA 都能申请。主结论是四个标志物里 **IL-6 最强**（UKB 最高 vs 最低四分位 HR **1.67**）。不是严格「只报一个暴露」，而是四个各报一遍再互调。

对你现在「公共库、单暴露、发病、高分」三个条件，**优先跟 Kurt 的 EHJ**。

## 用户

五分以上，2026年的就行，就是一定要单暴露

## 助手

按「2026 + IF≥5 + 必须单暴露」再筛一遍，排除同时报多个标志物的文章。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

按你卡的三条：**IF≥5、2026、必须单暴露**，就这一篇。

---

**Kurt B, Reugels M, Schneider KM, et al.**  
C-reactive protein and cardiovascular risk in the general population.  
*European Heart Journal*. **2026;47:1799–1810**.  
DOI: [10.1093/eurheartj/ehaf937](https://doi.org/10.1093/eurheartj/ehaf937)

- **IF**：EHJ 最新 JCR 大约 **35+**  
- **单暴露**：全文只分析 **基线 hsCRP**，没有并列 IL-6 / Lp(a) / LDL  
- **发病**：无 ASCVD 人群的 **新发 MACE**  
- **库**：UK Biobank，448,653 人（字段 `30710`）  
- **方法**：Cox；切点用临床常用的 1 / 2 / 3 mg/L  

结果：hsCRP **>3 vs <1 mg/L**，MACE **HR 约 1.34**；**≥2 vs <2 mg/L**，MACE **+22%**。加上 SCORE2 后 NRI 14.1%。

年份：印刷卷就是 **2026 年第 47 卷**（网上提前刊是 2025-12-11）。按卷期算 2026。

---

后面那些 2026 的 CTI / IL-6+hsCRP+LDL / Lp(a)×炎症交互文，都**不是单暴露**，按你这条不推荐。

## 用户

那不用公共数据库，我主要是想要一个方法，临床方向的，单指标，发病，2026年，五分以上

## 用户

<available_subagent_types>
Available subagent_types and a quick description of what they do:
- generalPurpose: General-purpose agent for researching complex questions, searching for code, and executing multi-step tasks. Use when searching for a keyword or file and not confident you'll find the match quickly.
- explore: Fast agent specialized for exploring codebases. Use this when you need to quickly find files by patterns (eg. "src/components/**/*.tsx"), search code for keywords (eg. "API endpoints"), or answer questions about the codebase (eg. "how do API endpoints work?"). When calling this agent, specify the desired thoroughness level: "quick" for basic searches, "medium" for moderate exploration, or "very thorough" for comprehensive analysis across multiple locations and naming conventions.
- cursor-guide: Read Cursor product documentation to answer questions about how Cursor Desktop, IDE, CLI, Cloud Agents, Bugbot, and other features work. Use when the user asks 'In Cursor, how do I...?' or similar questions about Cursor products.
- ci-investigator: Investigate a single failing PR CI check and return a short root-cause summary. Use when the user asks to summarize, explain, diagnose, or investigate a specific failed check from a pull request.
- bugbot: Use only when the user *explicitly* asks for a Bugbot-like review of local code changes. When launching this subagent, set the Task description to exactly "Bugbot". Launch exactly one Bugbot subagent with `run_in_background: false` unless the user explicitly asks to run in background. Use this fixed prompt form: "Full Repository Path: ...\nDiff: <one of: \"branch changes\", \"uncommitted changes\", \"natural language\">\nChange Description: ...\nCustom Instructions: ..."; default to `Diff: branch changes`; include `Change Description` only when `Diff` is `natural language`, formatting it as one block per changed file (a `<path> (added|modified|deleted|renamed)` header followed by bullets of what changed, mentioning line numbers or ranges inline where helpful), and only use `natural language` as a last resort after a regular diff-based review failed because the diff could not be computed; include `Custom Instructions` only when the user gave specific review instructions. This subagent is single-shot and does not support `resume`; always launch a fresh subagent instead.
- security-review: Use only when the user *explicitly* asks for a security review of local code changes. When launching this subagent, set the Task description to exactly "Security Review". Launch exactly one security-review subagent with `run_in_background: false` unless the user explicitly asks to run in background. Use this fixed prompt form: "Full Repository Path: ...\nDiff: <one of: \"branch changes\", \"uncommitted changes\">\nCustom Instructions: ..."; default to `Diff: branch changes`; include `Custom Instructions` only when the user gave specific review instructions. This subagent is single-shot and does not support `resume`; always launch a fresh subagent instead.
- best-of-n-runner: Run a task in an isolated git worktree. Each best-of-n-runner gets its own branch and working directory. Use for best-of-N parallel attempts or isolated experiments.
</available_subagent_types>

<available_subagent_models>
If the user explicitly asks for the model of a subagent/task, you may ONLY use model slugs from this list:
- inherit (default; required unless the user explicitly requested another model)
- composer-2.5-fast

If the user isn't asking for a specific version, prefer the latest version of the model family. As an example, if the user just says "gpt" or "claude", use the latest available version of GPT or Claude.

IMPORTANT: If the user requests a model that is NOT in the list above, do NOT substitute a different model or guess. Instead, skip launching the subagent with that model and tell the user which model was unavailable and which models are available.

When speaking to the USER about which model you selected for a subagent, do NOT use the kebab-case model names unless the user requested the model using that format. Ue the same naming scheme the user used to discuss the model when they requested it.
</available_subagent_models>

<dynamic_tools>
You have access to tools through dynamic namespaces, e.g. MCP servers, using `GetDynamicTools` and `CallDynamicTool`.

## Dynamic Tool Discovery and Invocation

Use `GetDynamicTools` to discover tool schemas, then `CallDynamicTool` to invoke one tool. Aim to minimize round-trips: ideally one discovery call followed by one invocation.

If the user mentions a product or service represented by an available namespace, and the request likely depends on it, proactively inspect that namespace before answering. If you are unsure which namespace matches, search with a relevant pattern.

`GetDynamicTools` supports these modes:

1. `{"namespace":"<id>"}`: returns schemas and full descriptions for every tool in that namespace.
2. `{"namespace":"<id>","toolName":"<name>"}`: returns one tool schema with its full description.
3. `{"pattern":"<regex>"}`: searches namespace and tool names.
4. `{"namespace":"<id>","pattern":"<regex>"}`: searches tools within one namespace.
5. No arguments: returns the full catalog.

Pattern-search and catalog results shorten long descriptions, marked by a trailing "... [truncated]"; namespace and single-tool lookups always return the complete description.

Always inspect a tool's schema before invoking it with `CallDynamicTool`.

If the available dynamic tools do not fully support what the user asked you to do, complete the work you can with the current tool set. In your work summary, include what you were unable to do and why. Do not use browser automation to work around missing tools unless the user explicitly asks you to use the browser.

Available dynamic tool namespaces:

<dynamic_tool_namespaces>
<namespace name="cursor" tools="AwaitShell, CreateGoal, Delete, EditNotebook, FetchMcpResource, GenerateImage, ReadLints, SwitchMode, Task, TodoWrite, UpdateGoal, WebFetch, WebSearch" namespaceUseInstructions="Native Cursor tools for this session. These are highly recommended and useful tools that you should use when the right situation arises. Don't be afraid to look at one if it seems relevant, even if you don't end up using it. You MUST read the tool schemas before calling them.

Here are some crucial instructions:
- AwaitShell: Use to sleep and check shell progress. Never sleep using shell.
- ReadLints: Check for linter errors after substantive edits.
- SwitchMode: Switch between modes: Agent and Plan. Proactively consider switching modes for relevant requests.
- TodoWrite: Use this tool to manage complex multi-step tasks." source="cursor" />
</dynamic_tool_namespaces>

If an MCP-backed namespace requires authentication, call `mcp_auth` through `CallDynamicTool` for that namespace, then inspect it again and retry if appropriate. Do not authenticate namespaces preemptively or repeatedly.
</dynamic_tools>

## 用户

那不用公共数据库，我主要是想要一个方法，临床方向的，单指标，发病，2026年，五分以上

## 助手

公共库不作为条件。按你现在的口径找：临床、单指标、发病、2026、IF≥5，并且方法本身值得学。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

用药对比先放下。继续按「单指标 + 发病 + 方法」筛 2026、IF≥5 的临床论文。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: GetDynamicTools]

## 助手

再核几篇 2026 临床高分文：单指标当暴露、结局是发病、方法不能只是普通 Cox。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

核对两篇候选文的年份、期刊和是否真是单指标发病。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: Read]
[tool_call: CallDynamicTool]
[tool_call: Read]

## 助手

就按你现在的口径：**临床、单暴露、发病、2026、IF≥5、要方法本身**。公共库不再作为条件。

最贴的一篇是这篇。

**Xu Y, Malek ND, Chang AR, et al. Glucagon-like peptide-1 receptor agonists for major cardiovascular and kidney outcomes in type 1 diabetes. *Nat Med*. 2026;32:1682–1685.**  
doi: [10.1038/s41591-026-04274-0](https://doi.org/10.1038/s41591-026-04274-0)  
2026-03-19 上线；*Nature Medicine* 近年 IF 约 50，远高于 5。OA：https://www.nature.com/articles/s41591-026-04274-0

方法就一个：**序贯目标试验模拟（sequential target trial emulation）**。暴露只有 **GLP-1RA 启动 vs 不启动**，不是多药头对头、也不是一篮子生物标志物。结局是新发 MACE（心梗 / 卒中 / 全因死亡）和新发 ESKD（透析或肾移植）。数据是 Optum Labs 全美 EHR，不是公共库。

怎么做：

1. 先写一份虚拟 RCT 方案：T1D、在用胰岛素、既往未用过 GLP-1RA、基线有 BMI 和 HbA1c、入组前至少 12 个月就诊记录；排除甲状腺癌 / MEN2、已有 ESKD、妊娠。
2. 2013-01 到 2024-03 **按月滚 135 个试验**。当月新开 GLP-1RA 记为启动，其余为对照。随访从当月 T0 起算，避免永生时间偏倚；同一人可进多个月，共 174,678 人、6,092,537 个 person-trial。
3. 用倾向评分 **overlap weighting** 模拟随机化，权重盯临床均势人群；加权后 SMD 全部 <10%。
4. 主分析是 ITT：加权 Kaplan–Meier 给 5 年绝对风险差（bootstrap 500 次），再加按试验分层、稳健标准误的 Cox HR。
5. 协议分析：启动组停药超过 90 天、对照组后来开药，都删失。
6. 阴性对照用交通事故（HR 0.96，0.77–1.20）；E-value：MACE 1.63，ESKD 1.77。

主结果（加权）：5 年 MACE 4.3% vs 5.0%，RD −0.7%（−1.2 至 −0.2），HR 0.85（0.77–0.95）；5 年 ESKD 1.6% vs 1.9%，RD −0.3%（−0.6 至 0），HR 0.81（0.69–0.95）。住院 DKA、严重低血糖没有升高。

你要学的方法就是这套：**先写 target trial 协议 → 按月对齐 T0 → overlap weighting → 绝对风险 + HR → 阴性对照**。2026 年临床高分发病文里，这是方法最完整、暴露又只有一条的一篇。

有两点必须说清楚：

- 「单指标」在这里是 **一种干预（是否启动 GLP-1RA）**，不是 hsCRP / HbA1c 那种化验指标。高分临床因果文几乎都这样写：能干预的暴露，而不是直接给化验值一个因果效应。
- 数据是 Optum，不公开。方法可以原样搬到你自己的医院队列或医保库。

如果必须是 **化验单指标 + 发病 + 2026 + IF≥5**，方法就退回普通 Cox，仍是上一篇：Kurt 等，*Eur Heart J* 2026;47:1799–1810，只做基线 hsCRP → 新发 MACE。那篇没有 target trial，不是新方法。

## 用户

也可以是化验复合指标，发病 + 2026 + IF≥5，也可以是轨迹，动态因果这种的

## 助手

口径放宽到：化验复合指标也可，轨迹或动态因果也可，仍要求发病、2026、IF≥5、单暴露。先按这个交集核文献。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

复合指标和轨迹两条线分开核：先锁定 2026、IF≥5、单暴露、结局是发病。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

动态因果这条线有一篇很贴。正在核对期刊年份、影响因子，以及复合指标那篇是否真是单暴露发病。
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]
[tool_call: CallDynamicTool]

## 助手

[tool_call: Read]
[tool_call: CallDynamicTool]

## 助手

按你现在的口径，可以给两篇，各管一条线。交叉点要先说清楚：**2026、IF≥5、化验复合指标、同时又是 LMTP / g-formula 动态因果、结局还是发病**，我没有核到干净的一篇，不编。

---

**1. 动态因果 + 发病（优先学方法）**

**Tian X, Wu S, Xia X, Xu Q, Chen S, Wang A, Fang R. Cardiovascular outcomes under hypothetical blood-pressure-lowering intervention in type 2 diabetes: a target trial emulation. *Diabetes Obes Metab*. 2026.**  
doi: [10.1111/dom.70472](https://doi.org/10.1111/dom.70472)  
期刊近年 JCR IF 约 **5.7–6.1**。

暴露只有一条：**随时间把收缩压压到某个阈值**（<140 / <130 / ≤120 mmHg），不是一篮子指标。结局是 10 年新发 CVD，顺带全因死亡。数据是开滦 4264 例 2 型糖尿病。

方法是 **target trial + parametric g-formula**：先写「如果人人长期维持 SBP 低于某阈值」的虚拟试验，再用 g-formula 处理时变混杂（血压既是暴露，又被用药、体重、血糖等反馈），输出相对风险和 NNT，不是普通 Cox。

相对「自然病程」：维持 SBP <140 / <130 / ≤120，10 年 CVD 的 RR 分别是 **0.82、0.76、0.69**，NNT 32 / 24 / 19。但 ≤120 时全因死亡 RR **1.15（1.02–1.32）**，≥60 岁或未用降压药更差。结论是：CVD 越压越低，死亡在 120 反而上去。

这就是你要的方法模板：单指标、时变干预、发病、处理 treatment-confounder feedback。

---

**2. 化验复合指标 + 发病（可带累积/轨迹味道）**

**Yue C, Wang X, Li Y, et al. Association of the C-reactive protein-triglyceride-glucose (CTI) index and its central obesity-modified derivatives with incident cardiometabolic multimorbidity. *Cardiovasc Diabetol*. 2026.**  
doi: [10.1186/s12933-026-03238-5](https://doi.org/10.1186/s12933-026-03238-5)  
2026-06-10；*Cardiovasc Diabetol* 最新 JCR IF **15.6**。

主暴露预指定为 **CTI-WC / CTI-WHtR**（CTI = 炎症 + TyG，再乘中心性肥胖），TyG 等只作对照，不是多暴露并列主分析。结局是新发心脏代谢共病（糖尿病 / 心脏病 / 卒中中至少 2 个）。CHARLS 6498、ELSA 2455，基线都无这三种病。死亡用 **Fine-Gray** 当竞争风险。

CHARLS：每升高 1 SD，CTI-WC 和 CTI-WHtR 的 sHR 都是 **1.59**；最高四分位大约是最低的 4 倍。ELSA 方向一致，CTI-WC 每 1 SD 的 sHR **1.18（1.03–1.35）**。7 年 AUC 约 0.69。

同刊还有一篇更「累积暴露」的：2026-02-13，CHARLS 10863 人，基线 CTI 每升 1 单位，新发 CMM 的 HR **1.71（1.39–2.11）**，并算了 2011–2015 累积 CTI（doi: [10.1186/s12933-026-03109-z](https://doi.org/10.1186/s12933-026-03109-z)）。方法仍是 Cox / logistic，不是 g-formula。

---

**怎么选**

- 要 **方法**（时变混杂、反事实、可写成干预）：学第 1 篇 g-formula。暴露换成你的复合指标（如 CTI、TyG），问的是「若把该指标长期压到某阈值，发病风险差多少」。
- 要 **化验复合指标 + 发病 + 高分**：抄第 2 篇 CTI-WC，Fine-Gray + 双队列。
- 不要去跟 2026 年那批「11 个 IR 替代指标一起扫」的 *Cardiovasc Diabetol* 文，那又回到多暴露比较，和你之前的单暴露要求冲突。

第 1 篇不是化验复合指标，是血压；第 2 篇不是动态因果。两边同时满足的 2026 高分发病文，目前没有核到。
