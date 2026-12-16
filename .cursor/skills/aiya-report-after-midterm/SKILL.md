---
name: aiya-report-after-midterm
description: >-
  中期 PDF 之后接写报告全链：在本机 Cursor 执行，审计 AI 走 192.168.68.34
  GLM API（与写作 AI 会话隔离）；第 2 步 P0 闭环修到清零不停人审；API 不通立即停。
  Use when 用户说 写报告、整理报告、中期后出报告、接 NB005、P0 闭环、7010 报告流程.
---

# 中期后写报告（双 AI 隔离 + 第 2 步 P0 闭环）

挂在 Medical Blocks **中期之后**：`Nature P0 清零 → 中期 PDF → **本技能** → 临床出厂报告`。

权威流程母本（只读，**优先**）：`http://192.168.68.34:7010/p6/`（34 本机 `http://127.0.0.1:7010/p6/`；勿只开 `#6` 根页）。  
落盘兜底：`/home/ps/Project/Report/Clinical/Project_files/Aiya-临床报告-第二版.md`（冲突以 **/p6/** 为准）。  
**全流程强制技能（每次写报告先加载）**：`.cursor/skills/Aiya-clinical-report-v2/SKILL.md`  
（含 `reference-母本全文.md`；个人副本 `~/.cursor/skills/Aiya-clinical-report-v2/`）。  
全链入口技能（34）：`Aiya-NB005-Report`；第 1–2 步段：`wx04-check-result`。

**禁止**只跑本薄技能而跳过 `Aiya-clinical-report-v2` 的第1步 / 11.9 零 FAIL / 12.1–12.6 硬锁。  
**禁止**正文 References &lt;10 篇（用户 2026-12-14 硬下限；须按 Claim 扩 Intro/Discussion，禁只留定义+库说明书壳）。

## 铁律

1. **先测 API，不通即停**（唯一允许的流程停点之外的硬停）：
   - 母本页：`http://192.168.68.34:7010/p6/` HTTP 200（优先于门户根/`#6`）
   - 审计 LLM：读 `/home/ps/Project/Report/Clinical/Project/zy/API.md` 的 `env.ANTHROPIC_*`，对  
     `https://open.bigmodel.cn/api/anthropic/v1/messages` 发短探测，须返回可读 text（如 `API_OK`）
   - SSH：`LAB_34_*` 来自仓库 `.secrets/lab_servers.env`（禁止把密码写进回复/规则/日志）
   - **任一失败 → 立即停止并向用户呈报「34 API 不可用」**，禁止改用本会话自审冒充独立审计

2. **第 2 步审计落点（用户 2026-12-16：强制 wx04 + nature 实核；禁 Flash 文本包速写）**：
   - **唯一合法路径**：技能 **`wx04-check-result`** + **`nature-statistics`** + **`nature-figure`**（xlsx 逐件 dump、`Figures/pdf/` pdftoppm 逐张看、R12/跨图三连）；合格对照=418 `(16).md`
   - **禁止** `GLM-*-Flash`（或任意模型）只读 evidence 文本包 / table_dump / 摘要后「速写」第2步报告（802 vivili-RFM 事故）
   - **禁止**本机 Cursor 会话自审冒充独立审计；规则 `clinical_report_step2_wx04_nature_only.mdc`
   - **34 API**（`zy/API.md` / 评分三模型 / headless）：用于**第3步起**写作/评分/第13步；第2步若需模型辅助仍不得跳过 wx04 实核步骤
   - **本机 Cursor + 133 分析根（`/mnt/g/...`）**：**仅**当第2步打出**分析侧 P0**时回 133 重导/外科修表，再同步 34 并走 **wx04 复审模式**
   - **列线图 Fig2**：双库×三时点默认左三右三；禁六面板竖叠超长塔进 Word（h/w>2.2 或长边>11in=P0）
   - **summary_results 白名单（每项目）**：仅 `Figures/` `Tables/` Methods md/txt、中期 PDF、`项目信息.md`、`Data/`；客户交付包**只留 34、不回传 133**
   - **P0**：wx04 实核 → 分析侧回 **133 修** → 同步 34 → **wx04 复审** 至无 P0

3. **第 2 步不停人审（本技能覆盖母本「唯一人工点」）**：
   - 母本默认：P0 清单等人审拍板  
   - **本技能用户授权口径**：wx04 出 P0 清单 → 本 AI 按证据修复/裁决留痕 → **再走 wx04 复审** → 直到 **P0 = 0**（或仅剩用户明示接受的残留并写入清单）
   - R12 二选一、结局口径等：本 AI 必须有**可核证据**（代码/重算/表值）才可代裁；证据不足 → 记《待作者确认清单》且**不得假装 P0 已清**
   - 唯一继续停：API/环境坏了；或用户当口 `停(待裁决:…)`

4. **全程 `fix-doc-properties`**：凡新建/改写交付 docx/xlsx/pptx/pdf，按  
   `.cursor/skills/fix-doc-properties/SKILL.md` 清洗；`author.json` 空则交付前问当次姓名/单位。

5. **项目落盘**：报告工程在  
   `/home/ps/Project/Report/Clinical/Project/<编号 客户名>/`  
   分析源：`summary_results`（Tables/Figures/Methods/项目信息/Data）。同步用 tar/rsync，注意中文路径引号。

6. **案例/方法参考文献 PMID（用户 2026-12-14 定版，以后一律）**：
   - 从分析项目路径解析：`…/<disease>/prediction_<PMID>/…` 或 config `literature_pmid`
   - **本课题案例文献 = 该 PMID**（优先于对抗阅读目录名 `paper_*`、中期备注里的其它号）
   - 例：`36_sepsis/prediction_41194138` → **PMID 41194138**（Jin et al. Cardiovasc Diabetol 2025; doi:10.1186/s12933-025-02969-1）
   - 第 3 步文献检索：该 PMID **必引**（方法学原始文献 / C5）；发表面可写方法迁移、**正文禁写内部对抗阅读 id**
   - 缺 `prediction_<PMID>` 段时：读 config `literature_pmid`；再缺 → 问用户，禁止猜

## 标准顺序

```
0) API 连通性探测（门户 + GLM）；失败→停并提醒用户
1) 同步 summary_results → 34 Clinical/Project/<项>
2) 第 1 步：01方法与纳排 + 开工判型（母本）
3) 第 2 步环（**硬环，不可跳；wx04 + nature 实核**）：
     a. **wx04-check-result** + nature-statistics + nature-figure → 第2步_统计审查与图表审计报告.md + Numbers_Master（头标执行岗）
     b. 本 AI 修 P0（分析侧回 133 真源；同步 34）+ changelog
     c. **再走 wx04 复审模式**（R6/R7/…；落盘 `第2步_R*增量复审_*.md`）
     d. **直到复审件写明 P0=0**（禁止只用「闭环记录」放行；禁止 Flash 文本包速写）
     e. 机器门控：`python run/pub/check_step2_p0_reaudit.py --project <34项目根>` 退出码 0
4) 第 2B：figures_600dpi_from_pdf.py（PDF 唯一源）——**仅 P0=0 后门控通过后**
5) 第 3–14：按《Aiya-临床报告-第二版》自动接跑；**若复审轮次中改过表/图/Methods，清零后须重跑受影响下游（至少 md2docx+资料01），不得沿用复审前旧 docx**
6) 交付件 fix-doc-properties；提醒 WPS 打开保存一次
```

### 反例（802 vivili-RFM Flash 2026-12-16；802 绮红 2026-12-15；357 魏魏魏神马 2026-12-14）

- **Flash 读 evidence 文本包速写第2步** → 账本 complete、首轮「零 P0」却漏 C-1/MI–CC、Fig1 假起点（vivili-RFM）——**以后一律作废重开**
- 写了 `第2步_P0闭环记录` / `第2步_P0裁决_闭环写作侧` 就标账本 complete，**未**跑 R6 → 后又发现 Methods 仍引用已删 Figure S2
- R7 才 P0=0，但 **docx/资料01 仍是 R7 之前的旧件** 却当已交付
- **357**：首轮审计有 P0-1~7，却用短 stub `第2步_独立复审_GLM.md`（几乎只写 P0_CLEAR=YES）+ 写作侧闭环就进 3–14；**未**证据级循环复审、**未**跑 `check_step2_p0_reaudit.py`。合格对照=418 的 `第2步_统计审查与图表审计报告(16).md`（多条带证据 P0 + 停点声明）


## 独立审计调用（摘要 · 第2步）

**第2步不做「Flash 文本包 → 一篇 MD」捷径。** 执行 `wx04-check-result`（宿主/便携），内联或 Skill 调用 nature-statistics / nature-figure；图面 `pdftoppm`+`pdftotext`；表 xlsx dump；R12 同数据=P0。  
第3步起写作/第13步客户包检查仍可用 34 `zy/API.md`（含 Flash）headless 子会话；**与第2步审计路径分离**。

## 与引擎衔接

- 分析侧收口仍走 `nature_pub_qc_after_project` + 中期（NB004）
- 本技能**不替代**发表质控；写报告发现的分析 P0 须回分析根重导后再同步报告工程
- 进度以项目根 `进度账本.md` 为准（第 3 步起建）

## 反例

- Flash / 任意模型读文本包速写第2步，或本会话跑 nature 后贴给 GLM「确认一下」当独立审计
- API 401/超时仍继续写到第 5 步
- P0 未清却建账进第 3 步
- 交付 docx 未跑 fix-doc-properties
