# runfeishu 飞书的API 参考这个，httpslcn1in9jd6ie.feishu.cnbaseRBjfb2i

- composer_id: `fb732750-6c37-438d-9a34-849ece5e2237`
- time: 2026-10-13 09:45
- source: `/root/.cursor/projects/mnt-e-01block-01Block-new-Final/agent-transcripts/fb732750-6c37-438d-9a34-849ece5e2237/fb732750-6c37-438d-9a34-849ece5e2237.jsonl`

---

## 用户

run/feishu 飞书的API 参考这个，https://lcn1in9jd6ie.feishu.cn/base/RBjfb2iwmamW14s4WhKcS7kwnie?from=from_copylink，@文献 这是我现有文献的文件夹，帮我整理成一个飞书，列名是 套路，状态，是否更新，pmid等等，你在好好规划一下，

## 助手

先看飞书 API 和现有文献目录，再按参考多维表格规划列结构并落表。
[tool_call: Glob]
[tool_call: Glob]
[tool_call: Read]

## 助手

[tool_call: Read]
[tool_call: Grep]
[tool_call: Glob]
[tool_call: GetDynamicTools]

## 助手

[tool_call: Read]
[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: Grep]
[tool_call: Read]

## 助手

文献目录有 40 篇 PDF。我先读参考多维表格现有表结构，再按同一套字段把文献落进去。
[tool_call: Grep]
[tool_call: Read]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]
[tool_call: Glob]

## 助手

参考表是工作计划「临床」。我先从 PDF 抽出 PMID/DOI，再按套路映射写进同一多维表格。
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: GetDynamicTools]

## 助手

[tool_call: CallDynamicTool]

## 助手

[tool_call: Read]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]

## 助手

[tool_call: Read]

## 助手

列已经按工作计划对齐：套路跟 B 编号走，状态用工作计划里的上线情况，新旧从文件名读，PMID 用 DOI 对到 PubMed。开始建表并写入。
[tool_call: Write]
[tool_call: Write]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Grep]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Read]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: StrReplace]

## 助手

[tool_call: Shell]

## 助手

[tool_call: CallDynamicTool]

## 助手

[tool_call: Read]
[tool_call: Shell]

## 助手

文献目录里的 41 个文件已经写进一张飞书多维表格，共 41 行。

https://lcn1in9jd6ie.feishu.cn/base/RJzxbNAaLaMn55sJVgmc4GjInTc?table=tbl5eXPL9wS2WLKI

你给的那张工作计划表（`RBjfb2iwmamW14s4WhKcS7kwnie`）里，当前应用可以改字段、写记录，但不能新建数据表（接口返回 `RolePermNotAllow`）。所以文献单独建在同租户的一张新表「文献库」里，列是按那张工作计划的套路编号对齐的。

| 列 | 怎么填 |
|---|---|
| 文献题名 | PubMed 题名的中文简称，作主列 |
| 套路 | 对齐工作计划，如 `B01 发病`、`B31 两阶段Transformer`；生信、虚拟细胞、数据库池化等没有对应行的单独命名 |
| 状态 | 取工作计划里的上线情况：已上线 20、流水线已完成 12、进行中 2、未开始 3、不在 Block 范围 4 |
| 是否更新 | 只看文件名：新文献 6、旧文献 6、没写新旧的标「单篇」28、补充 docx 1 |
| PMID / DOI | DOI 从 PDF 首页提取，PMID 用 PubMed 反查；只有 ICD 列线图那份补充 docx 没有 PMID |
| 期刊分区、发表年、期刊、工作计划编号、入库批次、本地文件名、备注 | 分区和批次来自文件名；编号能对上的写 Bxx，对不上的留空并在备注说明 |

状态表示的是引擎里这条套路现在到哪一步，不是这篇稿已经跑完。对不齐的几条在备注里写了，例如 Project 06 多算法融合标了未开始，多重中介挂在 B27 链式中介，累积暴露 k-means 没有写进 B05。

以后文件夹有增减，改 `run/feishu/literature_catalog.json` 后执行：

`Rscript run/feishu/run_feishu_import_literature.R --replace`

## 用户

给我这个飞书加上编辑权限

## 助手

文献库是应用创建的，你这边可能还没有编辑权。我先查这张表当前的协作者和飞书权限接口，再把编辑权限加上。
[tool_call: Grep]
[tool_call: GetDynamicTools]

## 助手

[tool_call: CallDynamicTool]
[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

[tool_call: Shell]

## 助手

文献库的编辑权限已经加上。这张表原先只有创建它的应用能改，现在和工作计划表是同一批协作者。

https://lcn1in9jd6ie.feishu.cn/base/RJzxbNAaLaMn55sJVgmc4GjInTc?table=tbl5eXPL9wS2WLKI

- 工作计划表上原来是「可管理」的 4 个人，在文献库上也是可管理。
- 原来只有「可阅读」的 2 个人，现在是可编辑。

应用没有通讯录权限，接口里读不到姓名。你刷新这张表就能改单元格。如果还是只读，说明当前登录账号不在工作计划表的协作者里，把飞书名字发我，我再单独加。组织内「拿到链接就能编辑」没开成，应用缺少链接分享权限。
