---
name: graphical-abstract
description: >-
  One-click scientific graphical abstract from a report. Same report reuses its
  locked template and palette; a different report must redraw both. QC before
  34 delivery. Use when the user asks for 图文摘要, graphical abstract, 一键出图,
  or drops a report into Graphical_Abstract/Inbox.
---

# 图文摘要

执行前必须读取并遵守：

`Graphical_Abstract/SKILL.md`

权威细则、踩坑清单与 QC 表以该文件为准。工作目录：`Graphical_Abstract/`。

要点：

1. 成品只交到 34：`/home/ps/Project/Report/Clinical/Graphical_Abstract/Output/<短名>/`
2. 已定稿报告锁定模板+配色；**不同报告必须重新抽取**
3. 方法学限定（`not incidence`、`Unweighted`）、`(Figure 2)`、标题栏色块禁止上图
4. `python scripts/one_click.py` 会在交付前跑 `qc_ga.py`；Agent 仍须打开 PNG 做图面 QA
