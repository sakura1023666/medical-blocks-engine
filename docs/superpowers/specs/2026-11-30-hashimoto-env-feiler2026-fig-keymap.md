# 原文 → 桥本严格 A（暴露 → DN）图/表键对照

文献：Feiler et al., Environ Res 2026（邻苯 × 儿童疫苗抗体，双连续结局）。  
本课题：NHANES 环境毒物 → **桥本 `DN`（0/1）**；ATG/TPO 仅作定义/描述，不作平行主结局。  
地基：**发病** + 环境方法后缀（单化学物 logistic、qgcomp、BKMR、性别/种族分层）。

原则：原文每个 Figure/Table/Supp **都有交付键**；双抗体面板改为 **单结局 DN**，面板用 overall / sex / race 填满，不编造第二疾病结局。

## 主文

| 原文 | 本课题键 | 说明 |
|------|----------|------|
| Table 1 人口学 + 两种抗体均值（按性别/种族） | `Table 1. Baseline…` | 人口学 + **DN 患病率**；可附 TPO/ATG 分布作定义指标描述（脚注写 DN 与 TPO 界值关系） |
| Fig.1 单化学物 → 百日咳（总体+性别/种族） | `Figure 1. Individual exposures → DN` | **logistic OR** 森林/点估计；总体 + 性别 + 种族分层；FDR |
| Fig.2 单化学物 → 破伤风 | `Figure 2. Grouped parent-compound exposures → DN` | 原文 Fig.2 第二抗体位：改放 **父系/功能加和**（对应原文 Fig.S4–S8 主文升级），避免空第二病结局 |
| Fig.3 qgcomp 双面板（百日咳/破伤风） | `Figure 3. qgcomp mixture → DN` | 单结局；面板改为 overall + sex（或 overall 权重图 + ψ）；种族进 S |
| Fig.4 BKMR overall 双面板 | `Figure 4. BKMR overall mixture → DN` | 单结局 overall；分层 BKMR 进 S |

## 补充图

| 原文 | 本课题键 | 说明 |
|------|----------|------|
| Fig.S1 纳排 | `Figure S1` / 可升主文 Fig.1 flowchart 若期刊习惯 | 桥本+暴露+协变量完整病例 |
| Fig.S2 暴露相关热图 | `Figure S2` | 入模毒物相关 |
| Fig.S3 DAG | `Figure S3` | 暴露–DN–协变量；DAG 最小充分集 |
| Fig.S4–S8 五类加和 × 双抗体 | `Figure S4–S8` | 五类加和 × **仅 DN**（每图 overall+sex+race） |
| Fig.S9–S10 qgcomp 性别/种族分层双抗体 | `Figure S9–S10` | qgcomp → DN，按性别、种族分面 |
| Fig.S11–S17 BKMR 分层/单化学物函数 | `Figure S11–S17` | 全部改为 DN；原「百日咳/破伤风」对图合并为单结局系列（编号保留，缺面板不留白编造） |

## 补充表

| 原文 | 本课题键 | 说明 |
|------|----------|------|
| Table S1 暴露分布 | `Table S1` | log 变换后毒物分布（总体+性别/种族） |
| Table S2 单化学物全结果 | `Table S2` | 单毒物 logistic OR/CI/P/q，总体+分层 |
| Table S3 相关矩阵 | `Table S3` | 与 Fig.S2 同源 |
| Table S4 加和暴露关联 | `Table S4` | 加和 → DN |
| Table S5 qgcomp | `Table S5` | 混合物 ψ + 权重，总体+分层 |
| Table S6 BKMR PIP | `Table S6` | PIP |
| Table S7 BKMR 收敛 | `Table S7` | Rhat 等 |

## 效应量与暴露改写（必须写进 Methods）

- 原文 `(2^β−1)×100`% → 本课题 **OR (95% CI)**（log2 暴露倍增或每 IQR，config 锁定一种）。
- 原文 16 邻苯 → 本课题 `Envrioment_code` 可算毒物（LOD/缺失筛后）；无邻苯不假装。
- 肌酐：尿暴露有 `UrineCreatinine` 则校正；血清标志物按原文逻辑不套尿肌酐。
- 完整病例 vs MI：对抗阅读 Q5 定稿后写入决策树；默认对齐原文完整病例，若本库缺失高再开 m=5。

## 不做什么

- 不用 ATG/TPO 充当「第二主结局」去填 Fig.1/2（与 DN 循环）。
- 不改已有 【success】 旧课题目录。
