---
name: full-project-flow
description: >-
  从已就绪 config/数据一口气跑完 Medical Blocks 课题全流程：跑项目代码 →
  summary_results + 删 failed + 自动联网 PubMed 查重并删未过检查点 → 出图后 PlotCase 随机样式 → 133 本地 QC（字体/图格式/白名单）
  → 同步 34 做 wx04+nature 审阅 → 分析 P0 回 133 修并复审至 P0=0 → 出中期 →
  34 写报告第 2B 与第 3–14 步，客户包只留 34。Use when 用户说 全流程、
  全流程skill、跑全流程、我要跑某某项目、自动跑完全部流程、跑到交付包、
  从分析到报告、出所有结果。config 未写好时先转 pipeline-foundation，禁止跳步。
---

# 课题全流程（分析 → QC → 34 报告 3–14）

用户说「跑某某项目 / 全流程 skill」时，**按本技能顺序跑到底**，不要只跑分析就停。  
细节命令、路径表、白内障对照见 [reference.md](reference.md)。短提示词见 [PROMPT.md](PROMPT.md)。

**机器分工（铁律）**

| 落点 | 职责 |
|------|------|
| **133**（本机，`/mnt/g/02block_result/...`） | 跑分析、出 `summary_results`、本地 QC、修分析侧 P0、出中期 |
| **34** | wx04 独立审阅、写报告第 3–14 步、客户交付包 |

账号读仓库 `.secrets/lab_servers.env` 的 `LAB_34_*`。**禁止**把密码/token 写进回复、日志、规则。  
**交付 ≠ 发送**：做完包只报路径，不得自行外发。

## 触发后立刻做

1. 解析当次输入：课题路径或「疾病+方法」、客户名（可空）、案例 PDF（可 `@`）。缺案例 PDF → **停下要文献**，禁止开跑后再 silently 找替代。
2. 有 config + 原始数据 → 从 **步骤 1** 开跑。无 config / 新文献接套路 → 先按 `pipeline-foundation` 补齐 config；能自动判定的门控自行落盘后继续，**不要为查新停住**。
3. 用户当次明确说「不要报告 / 先别质控 / 不要中期 / 不要查重」才可截断对应段，并在回复里声明截了哪一段。
4. 复制下方清单，逐步勾。**全流程默认不停**：查重、QC 修补、P0 闭环都自动做完再进入下一步。任一步缺产物 = 未完成，禁止宣称跑完。

```
全流程进度:
- [ ] 0 开工：路径 / 客户 / 案例 PDF / 34 API
- [ ] 1 跑项目代码（shared-only → workers）
- [ ] 2 summary_results + prune failed + 自动联网查重并删未过
- [ ] 3 133 本地 QC（结构/字体/图格式/白名单 + nature P0 清）
- [ ] 4 同步 34，wx04 审阅，收回 P0 清单
- [ ] 5 133 修 P0 → 再同步 → wx04 复审，循环至 P0=0
- [ ] 5b 出中期 PDF（wx04 复审 P0=0 之后；用户说不要则跳并声明）
- [ ] 6 34：2B → 写报告第 3–14 步；包只留 34
```

## 步骤 0 — 开工登记

从用户话、课题目录、`项目信息.md`、config 收集，写不出的留空，**禁止编造**：

| 项 | 来源 |
|----|------|
| 133 分析根 | `/mnt/g/02block_result/<疾病>/<方法>_<分析PMID>/` 或用户 `@` |
| 客户名 | 当次点名（例：张墩墩）；未点名则客户栏空，包走 Pre_made |
| 案例文献 | 用户提供的 PDF；C5 / 资料06 = 该文 PMID。分析目录历史 PMID **不是**默认案例（白内障案例是 Paper11 / **41881115**，目录仍叫 `ml_40395549`） |
| 34 报告根 | 有客户名：`/home/ps/Project/Report/Clinical/Project/<编号 客户名 病种>/`；未点名：工作目录仍可先建 34 Project，**第 12 步包**必须进 Pre_made 五层 |
| 库名 | 写入包内标题，不替代 Pre_made 分层 |

探测 34：SSH 通、`http://127.0.0.1:7010/p6/` 200、`zy/API.md` 的 GLM 短探测有可读 text。任一失败 → **停**，不得用本会话自审顶替。

案例 PDF 落到课题 `Data/case_literature/`（及 34 `_case_literature/`）；文件名用英文全题。开题未给 PDF 时先在课题 `Data/` 与用户附件里找；仍缺则分析/查重/QC 继续跑，写报告前再找一次，还没有就记《待作者确认》并继续其余步骤，禁止卡死整条全流程。

## 步骤 1 — 跑项目代码

在 133 引擎根 `/mnt/e/01block/01Block-new-Final` 执行该套路官方 batch（入口见 [reference.md](reference.md)）：

1. 先 `--shared-only --config "<课题 Data/config_*.R>"`
2. 再 `--workers auto`（或课题惯例路数）
3. 断点续跑可以；禁止无故 `--no-skip` 推倒重来。用户指定某指标才加 `--only-index`。
4. 长跑放后台，盯日志直到 batch 收口。禁止杀进程后假装完成。
5. 写 config / 换病种仍受列审阅、特征白名单、年龄与对照评分、疾病硬排除等既有门控；本技能不放宽。

零个 `【success】` → 停在本步，报失败原因，不进入交付审阅。

## 步骤 2 — summary_results + 清理检查点

对每个 `by_index/【success】<INDEX>/`（或 unit 等价根）：

1. 确认已有 `summary_results/`：`Figures/` `Tables/` `Methods_statistical_analysis.md` `Methods_software_versions.txt` `项目信息.md` `Data/`。缺则跑该套路 finalize / `run/pub/finalize_delivery_root.R`，禁止只留散落表图。`Data/` 只放原始/分析输入；**禁止** `Flowchart_attrition*` 纳排账本（收口会 scrub）。
2. **失败清理**：引擎默认 `batch_prune_after_batch`。收口后核：无 `【failed】*` 占盘（嵌套仍有 success 的父目录除外）；`checkpoints/` 与 `checkpoints/by_index|by_unit|*_sensitivity/<bare>` 同步清掉。汇总 CSV 失败名单保留。
3. **查重（默认自动、不停）**：结果齐后立刻  
   `Rscript run/pub/run_pubmed_novelty_auto.R --project "<133课题根>"`  
   联网 PubMed 四维查新（疾病 × 指标 × 结局 × 方法；库名不参与去重；近 15 年），落盘 `reports/pubmed_novelty_method_latest.csv` + `.md`。四维命中 > 0 的 success **自动删除**结果包与检查点，无需用户确认。  
   联网失败：写 `reports/pubmed_novelty_auto_error.txt`，本轮不删 success，**继续步骤 3**，禁止停下来等人。  
   关闭仅当用户当次明确说不要查重，或 `MEDICAL_BLOCKS_PRUNE_NOVELTY=0`。
4. 审计件：`Tables/Pruned_failed_outputs.csv`、`Tables/Pruned_novelty_failed_outputs.csv`。查重后只把**仍留盘的** `【success】` 送进后续 QC/报告。若查重后零 success → 停并报告（没有可交付指标）。
5. **出图后 PlotCase 随机样式（默认开启）**：图已生成后立刻  
   `Rscript run/pub/run_plotcase_style_after_figures.R --project "<133课题根>"`  
   经 Windows PlotCase MCP `http://127.0.0.1:17890/mcp` 按图族随机锁定同类案例模板，全文共用一套主色板和版式后重绘。图型与数字不变。同一课题复用 `reports/plotcase_style_lock.json`。MCP 不通写 `reports/plotcase_style_error.json`，保留默认配色，**继续步骤 3**。关闭：`MEDICAL_BLOCKS_PLOTCASE_STYLE=0`。细则：`.cursor/skills/plotcase-style-after-figures/SKILL.md`。

## 步骤 3 — 133 本地 QC

只审 `【success】`。按顺序：

1. `Rscript run/pub/run_pub_qc_after_project.R --project "<133课题根>"`
2. 读并执行 `.cursor/skills/pub-qc-after-project/SKILL.md`（含对应专项清单：ML / NHANES / 预后 v2 等）
3. 读并执行 `nature-statistics` + `nature-figure`；结构层同时核：
   - 字体 Times 系；展示层禁下划线
   - 图：`Figures/pdf/` + `image_information/`，交付 PDF 为矢量
   - 交付根白名单；单库文件名不加 `-库名`
4. 本地能修的分析 P0 **当场修并复检**，落盘 `reports/pub_qc_*.md` 与 `reports/nature_*_qc_*.md`
5. 本步总评 FAIL 或 Nature P0 未清 → 不得进入步骤 4 宣称可审完

本步是预检。**不能**代替步骤 4 的 34 wx04。

## 步骤 4 — 传到 34，wx04 审阅

对每个 success 指标各建一个 34 项目目录（多指标禁止五指标混在一个审计根里 silently 共用一份 P0 清单）。

1. rsync/tar 该指标 `summary_results`（Tables/Figures/Methods/项目信息/Data）到 34 项目根。中文路径加引号。
2. 同步案例 PDF。
3. 在 **34** 真实跑 `~/.claude/skills/wx04-check-result/`：一句话 `查结果:<34项目目录>`。必须内联 **nature-statistics + nature-figure**；xlsx 逐件 dump；`Figures/pdf/` **pdftoppm 逐张看** + pdftotext。
4. 合格产物：`01方法与纳排.md`、`第2步_统计审查与图表审计报告.md`（头标 `执行: wx04-check-result` + nature 两技能）、Numbers_Master。
5. **禁止**：本机快照/只读 evidence 文本包/Flash 速写冒充第 2 步；禁止本会话自审。
6. 把 P0 清单（含证据路径）传回本会话；无 P0 也要有复审/门控痕迹。

第 2 步 wx04 **不做** 2B、不进第 3 步。

## 步骤 5 — P0 回 133 修，再回 34 复审

循环直到最新复审件写明 **P0=0**（或用户书面接受残留并落盘）：

```
34 wx04 出 P0
  → 分析侧（表/图/Methods/Data/纳排）回 133 真源修
  → 写作侧仅文字层可在 34 修，但数字必须与 133 一致
  → 再 rsync 133 → 34
  → 34 wx04 复审模式，落盘 第2步_R*增量复审_*.md
  → python run/pub/check_step2_p0_reaudit.py --project "<34项目根>" 退出码 0
```

R12 同数据重复 = P0，二选一须有可核证据。证据不足记《待作者确认清单》，不得假装已清。  
API/SSH 不通立即停。禁止只写 `第2步_P0闭环记录` 放行。

## 步骤 5b — 中期 PDF

仅当：本地 QC 非 FAIL、34 最新 wx04 复审 **P0=0**、步骤 5 门控 PASS。  
按 `.cursor/skills/Aiya-NB004-midterm-report/SKILL.md` 对每个 success 的 `summary_results` 出中期；封面客户名=当次指定，禁止「客户老师」。  
然后 `pub_prune_delivery_root`；中期 PDF 走 `fix-doc-properties`。  
用户说不要中期 → 跳过并声明。

## 步骤 6 — 34 接报告第 2B 与第 3–14 步

先确认步骤 5 已 P0=0。然后严格按：

- `.cursor/skills/Aiya-clinical-report-v2/SKILL.md`
- `.cursor/skills/aiya-report-after-midterm/SKILL.md`
- 母本优先 `http://192.168.68.34:7010/p6/`

顺序：

1. **2B**：34 上 `figures_600dpi_from_pdf.py`（仅 P0=0 且 `check_step2_p0_reaudit.py` PASS 后）
2. **第 3–14 步**逐步闸门，禁止跳步；第 6 步卡住必须修第 6 步，禁止跳到第 7 步
3. 第 3 步 C5 = 开工登记的案例 PMID；正文 References ≥ 10
4. 11.9 零 FAIL 才进 12
5. 第 12 步落盘：
   - **有客户名** → `Project/<编号 客户名 病种>/<指标>/<客户名>老师-交付-<库名>/`
   - **未指定客户名** → Pre_made **五层目录**（禁止拼成单层文件夹名）：

```
/home/ps/Project/Report/Clinical/Pre_made/{疾病}/{方法}_{分析PMID}/by_index/{指标}/交付/
```

6. 资料06 = 案例 PDF，英文全题；资料04 = 正文 nbib。二者禁止混用
7. 第 13 步只列不改；第 14 步只修文字层。图/表/数据级进待确认清单
8. 客户包 **只留 34**，不整包回传 133
9. `check_clinical_report_p6_gate.py` 与第 13 步实质检查；gate 对 10b 路径的已知误报记入回复，不得为此跳过 13–14
10. 凡新建/改写的 docx/xlsx/pptx/pdf 跑 `fix-doc-properties`；`author.json` 为空则问当次姓名/单位，**勿擅自回写默认**
11. 提醒：正式提交前在 WPS 打开保存一次，PDF 用 WPS 导出

多指标：每个 success 指标独立走完 4→5→5b→6。可串行；并行时 34 项目目录必须隔离。

## 完成后回复用户（最低）

- 133 分析根；success 列表；failed/查重 prune 结果
- 133 QC 总评与报告路径
- 34 各指标项目根；wx04 首轮与末轮复审路径；P0=0
- 中期 PDF 路径（若已出）
- 客户包绝对路径（具名 Project 或 Pre_made 五层）
- 账本是否到第 14 步；作者待确认条数
- 明确写 **交付≠发送**；WPS 保存提醒

## 硬停（除此不得中途收工）

- 无 config 且无法从现有课题目录定位入口
- 34 SSH / 7010 / GLM API 不通（写报告段）
- 步骤 1 或查重后零 success
- 用户当口 `停(待裁决:…)`

查重完成、查新未过已删、联网查新失败，都**不是**停点。

## 反例（禁止）

- 只跑 workers 就说「项目跑完了」
- 133 Nature PASS 后跳过 34 wx04 直接出中期或写报告
- Flash 读文本包写出「无 P0」
- P0 只改 34 报告目录、不回 133 真源
- 未点名客户却用「客户老师」进 `Project/`
- Pre_made 写成单层 `40_Cataract-----ml---byindex WWI-交付`
- 白内障资料06 继续用 Guo 40395549 顶替 Paper11
- 第 12 步后不跑 13–14
- 结果齐了还等「有查新表才删」或等人确认查重
- 把密码写进 skill 执行日志或聊天
- 把 `Flowchart_attrition*` 纳排账本放进 `Data/` 或资料05 原始数据
