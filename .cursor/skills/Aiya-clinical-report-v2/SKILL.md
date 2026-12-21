---
name: Aiya-clinical-report-v2
description: >-
  Aiya 临床报告第二版全流程（优先读 7010/p6/：第1–14步+11.0–11.9+12.1–12.6）。
  每次写/整理临床出厂报告必须按本技能逐步闸门执行，禁止跳步、禁止
  11.9 有 FAIL 仍进12、禁止交付包结构自创。Use when 用户说 写报告、
  整理报告、临床报告、出厂包、第12步、7010、Aiya-临床报告、交付包、
  中期后写报告、NB005。
---

# Aiya 临床报告第二版（强制全流程）

**权威母本（只读，以后每次写报告必须按此）**

1. **优先**：`http://192.168.68.34:7010/p6/`（第二版全文页；**不要**只开带 `#6` 的门户根页——哈希不进 curl/无头正文）
2. 34 本机等价：`http://127.0.0.1:7010/p6/`
3. 落盘兜底（离线/网页挂时）：本技能 `reference-母本全文.md` 与 34  
   `/home/ps/Project/Report/Clinical/Project_files/Aiya-临床报告-第二版.md`（冲突以 **/p6/ 现行页**为准）
4. 配套薄技能：`.cursor/skills/aiya-report-after-midterm/SKILL.md`（双 AI 隔离 + 第2步 P0 闭环）
5. **第1–2步执行岗**：`.cursor/skills/wx04-check-result/SKILL.md`（查结果；强制 nature-statistics + nature-figure 实核）

**铁律：先打开/抓取 `/p6/`（或 Read 同源 md 对应步骤节）+ 本 SKILL，再动手。账本有行≠合格；闸门 FAIL 不得进下一步。**

### 第 2 步审计铁律（用户 2026-12-16；802 Flash 速写事故）

- **唯一合法路径**：`wx04-check-result` + **`nature-statistics`** + **`nature-figure`** 实核（xlsx 逐件 dump、`Figures/pdf/` pdftoppm 逐张看 + pdftotext、R12 同数据一律 P0、跨图表 P0 三连）。
- **禁止** `GLM-*-Flash`（或任意模型）只读 evidence 文本包 / `table_dump` / 摘要后「速写」`第2步_统计审查与图表审计报告.md`。
- **禁止**写作会话自审、自拟「诚实复盘」替代 wx04；修完后必须 **wx04 复审模式** 或独立 R* 复审落盘。
- 合格对照严口径：418 `第2步_统计审查与图表审计报告(16).md`；规则 `clinical_report_step2_wx04_nature_only.mdc`。
- 报告头须写明：`执行: wx04-check-result` + `nature-statistics` + `nature-figure`。

### 表号与全文篇幅（用户 2026-12-14；802 教训；规则 `clinical_report_table_numbering.mdc`）

- **表号**：补充表/图文件名与题名**禁止**字母后缀（`S16b`、`2B` 等）；冲突只向下整数顺延；不得两张同号主表。
- **全文**：中英 docx 必须是 Intro–Methods–Results–Discussion–Refs 投稿级全文，**禁止**摘要短稿交差；出包前 `wc -m` 抽检（中文正文经验 ≥6000 汉字、英文 ≥10000 字符量级）。
- 交付前：`资料03` 对 `S*b`/`2B` 的 grep 必须为空；字数不够 → 重写再 `md2docx`，不得进 12/交客户。
- **一次达标总门控（2026-12-15；802）**：宣称可交付前必跑  
  `python Project_files/check_clinical_report_p6_gate.py --project "<34项目根>"`（镜像 `run/pub/check_clinical_report_p6_gate.py`）退出码 0；规则见 `clinical_report_p6_gate.mdc`。覆盖包结构、**EN Title Page 417 字段**、TRIPOD 非空壳、10b A–G、第13步实质、EN/CN 补充表引用覆盖实体等。
- **版式母本铁律（2026-12-15 二次裁定）**：**gate PASS ≠ 可交付**。必须对开 `417 …/园&园老师-交付-ELSA` 实核 Title Page（Running head + to be inserted + Summary + Trial registration）与 Figure 1（Exclude 在两主框正中）；禁止 Running title / [[CONFIRM]] / Exclude 贴上框仍交差。

---

## 0. 开工硬条件

- [ ] **`http://192.168.68.34:7010/p6/`**（或 34 上 `127.0.0.1:7010/p6/`）可访问且已读本步相关节
- [ ] GLM 审计 API（`Project/zy/API.md`）探测通过；不通 → **停**并呈报（唯一硬停）
- [ ] 项目根：`/home/ps/Project/Report/Clinical/Project/<编号 客户>/`
- [ ] 分析源：`summary_results`（Tables/Figures/Methods/项目信息/Data）已同步到 34
- [ ] `修改记录_changelog.md` + `进度账本.md`（第3步起必建；第1–2步也要记账）
- [ ] 流程判属写明：**Aiya-临床报告-第二版**
- [ ] 案例 PMID：从 `prediction_<PMID>` 或 config `literature_pmid` 解析，禁止猜

### API / 算力落点（用户 2026-12-14 定版）

| 落点 | 用途 |
|---|---|
| **wx04 + nature（第1–2步）** | **第2步唯一合法审计**：`wx04-check-result` 实核 + nature-statistics/nature-figure；可在 34 宿主或便携模式跑；**禁止 Flash 文本包速写** |
| **34 API**（`Project/zy/API.md` → GLM / 评分三模型 / `claude -p --settings …/zy/API.md`） | **第3步起默认**：写作与核查子会话、第9步评分、第13步客户包检查；第2步**不得**用 Flash 读文本包替代 wx04 |
| **本机 Cursor（经 133/`/mnt/g` 分析根）** | **仅**在第2步审计打出分析侧 P0 后：**回 133 修表/图/Methods/重导分析产物**，再同步回 34 并 **wx04 复审** |
| **非 LLM** | PubMed efetch、md2docx、figures_600dpi、delivery-qc 机检、md5 打包：在 34 项目目录跑脚本即可，不占「133 API」 |

**34 登录（用户 2026-12-14）**：临床报告默认自动 SSH 34 + 调 `zy/API.md`，**禁止再向用户逐次索要授权**（规则 `lab_34_clinical_report_auto_auth.mdc`）。

**禁止**：报告写作/审计/评分/第13步检查走本机 Cursor 会话模型却写进账本冒充「34 GLM」；也禁止分析 P0 不回 133 真源、只在 34 报告目录改数字交差。

### 多面板图版式（用户 2026-12-14：Word 可放）

- **双库×三时点列线图（Fig2）默认左三右三**：左列主库 A–C、右列外验 D–F；引擎 `R/dual_db_compose_nomogram_horizons.py --layout grid`，长边 ≤ `pub_figures$max_edge_in`（默认 11 in）。
- **禁止**把六面板竖叠成超长塔（如 920×4272）塞进 Word/交付包；缺分面板时**不得**回退竖叠两库 ABC 单页。
- 第 2B / 11.9 / 交付前：`pdfinfo` 核 Page size；h/w > 2.2 或长边 >11 in → **P0 重拼**，不得交差。

---

## 主链（必须逐步；缺产物=未完成）

| 步 | 产物（最低） | 放行条件 |
|---|---|---|
| **1** | `01方法与纳排.md`（六节）+ 开工判型入 changelog | 无模板残留；结局作者口径；统计参数写实 |
| **2** | `第2步_…审计报告.md`（头标 wx04+nature）+ `Numbers_Master` + **`第2步_R*增量复审_*.md`（最新轮 P0=0）** + 补全后的 01 | **wx04 实核→修→wx04 复审** 直到 P0=0；`check_step2_p0_reaudit.py` PASS；禁 Flash 文本包速写；禁只凭闭环记录放行（API 坏才停） |
| **2B** | `Figures/png`+`tiff` 600dpi + `work/figures_1B_manifest_*.txt` | 退出码0；与 pdf 同名；tiff=LZW |
| **3** | `交付报告/第3步_文献检索与证据整理.md` + `参考文献库.nbib` | C5=案例 PMID 必引；**正文 References 硬下限 ≥10 篇**（用户 2026-12-14；Intro+Discussion 须按 Claim 筛真相关，禁只留定义/数据源壳）；池可导 EndNote |
| **4** | `第4步_论证骨架.md` | 判型一致 |
| **5A–C** | Methods/Results、Discussion、Intro/Abstract/Title 三份草稿 | 数字只来自 Numbers_Master |
| **6** | 硬性核查报告 + PMID 对照表 + `参考文献列表_第6步.md` + 替换编号后草稿 | 引用↔列表双向；题录真实 |
| **7** | 润色稿 + 定刊后适配清单 | 数字勾销 PASS |
| **8** | 定稿配套稿 + STROBE/TRIPOD + 待作者确认清单 | 交付级完整再评分 |
| **9** | 评分复盘；三模型（能跑尽跑） | 出厂线均值 >70；配额不足记 WARN 但不得假过线 |
| **10** | 审校版冻结 md | 过线或取历史最佳轮 |
| **10b** | 全面自检报告 A–G | WARN 须登记；P0 禁放行 |
| **11.0–11.9** | 交付报告 9 件齐 + delivery-qc | **11.9 零 FAIL** 才写 `11 \| 出厂9件齐(进12步)` |
| **12.1–12.6** | 客户包：有客户名→`客户名老师-交付-库名/`；**未指定客户名**→34 `Pre_made/{疾病}/{方法}_{PMID}/by_index/{指标}/交付/`（五层目录，见规则 `clinical_delivery_premade_unnamed`） | 对齐母本 + 417 样例结构；开题须有案例 PDF |
| **13** | `第13步_客户交付包检查-修改方案.md` | 只列不改 |
| **14** | `第14步_文字层修复批.md` | 文字层修；图/表/数据级→待确认清单 |

断点续跑以 `进度账本.md` 为准；**补跑缺步时从缺步起，不得只改包交差。**

---

## 第 12 步硬锁（用户 2026-10-29 / 本对话纠偏）

参考合格包：`…/417 园&园/2/园&园老师-交付-ELSA/`

1. **包名**：`客户名老师-交付-数据库名`（客户名←项目信息；多库空格分隔）
2. **移动=复制→逐件 md5+字节→全批过才删源**（文件名含空格禁 awk 截断）
3. **资料01**：双 docx，按 `报告标题.txt` 冒号前题名改名（可含中文）
4. **STROBE/TRIPOD**：包**根**目录
5. **资料02**：`Figure_Legends.txt` + `pdf/` `png/` `tiff/`
6. **资料03**：全部 `Table *.xlsx` / `Table S*.xlsx`
7. **资料04**：`参考文献库.nbib`（**正文参考文献库**；条目=英文原题 MEDLINE；条数须覆盖 Intro–Discussion 实际引用）
8. **资料05**：仅分析用**基线+结局**数据实体，平铺；**禁止** README/说明/EULA 文案/无关 ICD 清单；**禁止** `Flowchart_attrition*` 纳排账本；用户指定 133 `Data/` 基线表+结局时严格照办；PhysioNet 外发限制记《待作者确认清单》
9. **资料06**：**参考案例文献 PDF ≠ 参考文献库**；文件名=文献**英文全题**（可去非法字符），禁止客户中文昵称命名
10. **资料07**：写作模版 pptx 保留
11. 交付报告留守：双 md + 第3步检索 + 待确认 + `报告标题.txt`（docx/nbib/Legends 入包后按母本处置）
12. **133↔34 与 summary_results 白名单（用户 2026-12-14 定版）**：
    - **客户交付包**（`*老师-交付-*`）**只留 34**，**不**整包回传 133。
    - 133 `summary_results/` **只允许**：`Figures/` `Tables/` `Methods_statistical_analysis.md` `Methods_software_versions.txt` `*中期*.pdf` `项目信息.md` `Data/`（开工从 34/课题带入并实际用到的原始数据）。其余（`reports/`、`Numbers_Master`、案例 PDF、nbib、交付包等）一律 prune 到同级 `*_delivery_workspace/`。
    - **P0 分工**：34 独立审计出清单 → **分析侧 P0 回 133 修真源**（表/图/Methods/Data）→ 再同步 34 用 34 API 复审，直到无 P0。禁止只改 34 报告目录数字交差。

---

## 参考文献 vs 案例（严禁混用）

| | 资料04 Endnote | 资料06 案例 |
|---|---|---|
| 是什么 | 正文引用的参考文献库 `.nbib` | 方法学对标/案例 PDF 一篇（可多篇若确有） |
| 命名 | 库文件名按母本 `参考文献库.nbib`；**题录字段英文原题** | PDF 文件名=论文英文全题 |
| 条数 | **≥10 篇硬下限**（与正文 References 条数一致；Intro+Discussion 按 Claim 扩引，禁只剩定义+库说明书） | 通常=案例 PMID 对应 PDF |

第3步建池允许备条；第6/10b 收敛后 nbib 与正文文献表必须一致。**禁止** 11.9 报 `nbib vs 文献表` FAIL 仍进 12。

---

## 每次开跑检查清单（复制到 changelog）

```
[ ] 已读 `/p6/`（或同源 md）本步节 + 本 SKILL
[ ] 第1步 01方法与纳排.md 在
[ ] 第2步 P0=0 + Numbers_Master + **最新 R* 复审落盘且门控 PASS**
[ ] P0 清零后已重跑受影响下游（至少 md2docx/资料01；表图变过则含 2B）
[ ] 2B png/tiff 与 pdf 对齐
[ ] 第3步 nbib 多条 + C5 案例 PMID；非仅1条
[ ] 第6步 列表↔正文双向；PMID 真实
[ ] 11.9 delivery-qc 零 FAIL
[ ] 12 包结构=母本/417；资料05无说明件；资料06英文全题；**无自创资料目录/根 Methods_***
[ ] `check_clinical_report_p6_gate.py --project …` **PASS**
[ ] **对开 417**：EN Title Page 八要素一致；无 Running title / [[CONFIRM]]
[ ] **Figure 1**：Exclude 在两主框正中间隙（引擎 CONSORT）；肉眼/raster 已核
[ ] 10b 含 A–G 证据且总评 PASS；第13步非薄 stub（含 P0/P1/P2 表 + 相对417版式）
[ ] 13/14 落盘；交付≠发送
[ ] 133 `summary_results` 仅白名单七项（含 Data/项目信息/中期）；无 reports/案例 PDF/交付包
[ ] 分析侧 P0 已在 133 修完并经 34 复审清零
[ ] fix-doc-properties；提醒 WPS 保存
[ ] 资料03 无 S*b / 2B；表号仅整数顺延
[ ] 中英 docx 为投稿级全文（非摘要短稿）；字数抽检过线
```

## 反例（禁止）

- 账本写 complete 但缺 `01方法与纳排.md`
- 正文 References &lt;10 篇却称 Intro/Discussion 写完（硬禁；壳式 5 条=定义+库+案例也不合格）
- 正文 References 只有案例 1 条却称 Intro/Discussion 写完
- 案例 PDF 命名「某某老师极速交付案例文献.pdf」
- 资料05 塞 README / 项目说明 / 混放非基线结局 / 纳排 `Flowchart_attrition*` CSV
- 11.9 FAIL「已登记」后直接 12
- 第12步不 md5 校验就删源；或自创目录结构
- gate PASS / 账本 complete，但 Title Page 未对标 417 或 Fig1 Exclude 重叠仍说可交付
- 分析 P0 只改 34 不回 133 真源
- `summary_results` 残留 reports / Numbers_Master / 案例 PDF / 交付包
- 把客户交付包整包回传 133 课题根（包只留 34）
- 用本会话自审冒充第2/13步独立审计
- 双库列线图六面板竖叠超长塔（Word 放不下）仍进交付

## 提示词（总入口）

完整可粘贴版：`docs/prompts/aiya_clinical_report_v2_entry.txt`

```text
按 Aiya-clinical-report-v2 写报告；母本优先 http://192.168.68.34:7010/p6/。
项目 <34路径>；分析源 <133 summary_results>；从账本断点续跑。
报告链走 34 API；分析 P0 回 133 修。11.9 零 FAIL 才进12；交付包只留34。
```

