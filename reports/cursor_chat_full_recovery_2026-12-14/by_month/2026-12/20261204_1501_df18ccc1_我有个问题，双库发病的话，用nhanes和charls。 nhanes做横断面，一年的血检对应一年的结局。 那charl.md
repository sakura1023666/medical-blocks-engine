# 我有个问题，双库发病的话，用nhanes和charls。 nhanes做横断面，一年的血检对应一年的结局。 那charl

- composer_id: `df18ccc1-d072-4656-92e3-2a7ed6108ffd`
- time: 2026-12-04 15:01
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/df18ccc1-d072-4656-92e3-2a7ed6108ffd/df18ccc1-d072-4656-92e3-2a7ed6108ffd.jsonl`

---

## 用户

我有个问题，双库发病的话，用nhanes和charls。
nhanes做横断面，一年的血检对应一年的结局。
那charls纵向，血检只有2011和2015，结局在2020，可以吗。

## 助手

这是双库发病设计口径问题，我先对照项目地基技能里对 NHANES×CHARLS 的写法再给你结论。
[tool_call: Read]
[tool_call: Grep]
[tool_call: Grep]

## 助手

**可以做，但两边不能都写成「发病」。**

### 两边各自是什么

| 库 | 你说的设计 | 实际能支持的结论 |
|---|---|---|
| **NHANES** | 同年血检 ↔ 同年结局 | **横断面关联**（现患/共现）。不是真正 incidence |
| **CHARLS** | 2011/2015 血检 → 2020 结局 | **可以**做成前瞻关联/新发，前提要卡死 |

### CHARLS 怎么才站得住

1. **基线血检时点写死**：主分析用哪一波（2011 或 2015），暴露只取该波。
2. **基线已患剔除**：暴露测量时已有该病的人排除，2020 只算**新发**。
3. **结局定义可核**：2020 自报/医诊是否「ever」还是「新发」；若 2020 只能判 ever，而中间访视没追问，要承认可能混入间隔期已患。
4. **随访窗口写实**：暴露到结局隔 5–9 年，Methods/Limitations 写时间滞后与反向因果相对弱于横断面。

### 双库怎么配对才不挨审稿

- **可以**：NHANES 横断面发现关联 + CHARLS 纵向新发做外推/验证（很多发表就是这个结构）。
- **不可以**：正文/Methods 两边都写 *incidence*，却把 NHANES 同年结局当发病。
- 本仓库铁律也一致：横断面自报 ever → 写 **prevalence / cross-sectional**，禁止 Methods 冒充 incidence。

### 一句话

CHARLS「早期血检 → 后期结局」本身没问题，甚至比 NHANES 更接近因果时间序；问题在于**题名和 Methods 要对两边分别定性**——NHANES 横断面、CHARLS 前瞻新发——并写清 CHARLS 基线波次与基线已患排除。
