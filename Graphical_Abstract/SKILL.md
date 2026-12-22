---
name: graphical-abstract-oneclick
description: >-
  One-click scientific graphical abstract from a report. Same report reuses its
  locked template and palette; a different report must redraw both from
  Image_Library and color.amfe.space. Embeds the report figures, Times New Roman,
  QC before 34 delivery. Use when the user asks for 图文摘要, graphical abstract,
  一键出图, or drops a report into Graphical_Abstract/Inbox.
---

# 图文摘要一键出图

**交付根（只在 34，禁止只留本机 E 盘）：**

`/home/ps/Project/Report/Clinical/Graphical_Abstract/Output/<短名>/`

当前定稿项目短名：`stroke_nlrp3`。`Output/` 同时只留这一份终稿。

本机 `Graphical_Abstract/` 只作脚本与模板工作区。`one_click.py` 默认 QC 通过后同步到 34，并删除本地 job（调试用 `--keep-local`）。

## 模板 / 配色（用户 2026-12-21 定版）

- **同一份已定稿报告**（现为卒中×毒物×NLRP3）：锁定 `layouts/locked_reports.json` 里的模板与配色，重跑不得另抽。
- **换成不同报告**：必须重新从 `Image_Library` 抽模板、从 [color.amfe.space](https://color.amfe.space/) 抽配色。禁止沿用上一份报告的锁定对。
- `--redraw` 仅当用户明确要求该报告重抽时使用。
- 模板只借版式语法，禁止抄模板论文的病名、数字、照片、logo。

## 用户一键

1. 把报告放进 `Inbox/`（`.docx` / `.pdf` / `.md` / `.txt`）。
2. 运行：`python scripts/one_click.py`（或双击 `一键出图.bat`）。
3. 到 34 取图。

## Agent 必做顺序（不可跳 QC）

```
- [ ] 读报告全文：设计类型、分母、主效应、机制边界；横断面写 history，图面不写 incidence
- [ ] 抽出报告插图；docx 抽空则用 Inbox/report_figures
- [ ] 按报告裁 panels（完整、不渗邻格、标签不被切）
- [ ] 修订 brief.json：数字只来自报告
- [ ] 同一报告用锁定模板/配色；新报告重新抽取
- [ ] 重渲 Times New Roman 矢量图
- [ ] 导出 PDF + PNG/TIFF ≥600 dpi
- [ ] 跑 python scripts/qc_ga.py Output/<job>  —— 未 PASS 禁止交付
- [ ] 打开 PNG 做人工图面 QA（见下表）；有问题当场改再 QC
- [ ] 交付 34 短名目录；确认 Output 只有一份终稿
```

## 出图前 QC（强制）

入口：`python scripts/qc_ga.py <job目录>`，已挂在 `one_click.py` 交付前。未通过直接退出，不同步 34。

机器检查：

- 必备矢量/栅格/json 齐全；PNG/TIFF ≥600 dpi
- 图面禁词：`Figure 2` / `(Figure 2)`、`not incidence`、`Unweighted`、`internal design draft`
- 标题栏右上禁止配色小色块
- SVG 主字体 Times New Roman
- `brief.design_notes` 必须为空（方法限定不上图）
- `flowchart` / `ppi` / `umap` 外缘不得贴墨（裁切不全）

机器过了仍必须看 PNG，因为裁切对错不能只靠文本。

人工图面必看：

| 位置 | 合格 | 不合格 |
|---|---|---|
| A 栏流程图 | 顶栏到底部分叉完整，含 140 / 3,700 | 底框被切、只剩半截 |
| B 栏 | 报告 Model 2 数字 + WQS 真图只出现一次 | 示意假森林，或 WQS 贴两次 |
| C 栏 | Venn 445/1/26、PPI 整网白边、火山图与 NLRP3 箱线来自报告 | 贴边、缺角、只剩半网 |
| D 栏 Nlrp3 | image8 Panel A，细胞名与色标完整 | 渗入 Panel B，或切掉标签 |
| 标题栏 | 配色站浅洗标题，无色卡、无圆角色块 | AMFE 色块、圆角卡片墙、胶囊标签 |
| Take-home | 写 stroke history，机制用 candidate；落在浅底上，不要粉色通栏色块 | `incidence`、`not incidence`、`Unweighted`、底部粉色框 |
| 全文 | 无 Figure 编号残留 | `(Figure 2)` |

## 本对话已踩过的错（禁止再犯）

1. 用示意假图 / 简图顶替报告插图。
2. 图面用无衬线字体，或做成浅彩卡片、圆角徽章、胶囊标签的生成稿样式。本课题保留 A–D 阅读顺序和报告真图。背景不得留成纯白：标题与 A/B/C/D 用锁定配色站色板的浅洗色，栏底直角、少装饰；禁止另造库外颜色。底部 take-home 不要做成粉色通栏框。
3. 四象限随机模板硬套本报告；重叠文字、OR 压在柱子上。
4. docx 抽出空图却不改用 Inbox 真图。
5. 裁错邻格：WQS 渗入 C、GLM 误当 D、UMAP 把 C+D+E 一起切。
6. 流程图裁不全。
7. WQS 在 Methods 与 Results 各出现一次。
8. 中栏标题残留 `(Figure 2)`。
9. PPI 按质心方裁导致缺边、不居中；修好后又把外圈节点贴边。
10. Mouse brain 不是 Panel D 独占，或右侧标签被切。
11. 配色发灰、现场色板失败却静默用错色；后又把 AMFE 色块画上标题栏。
12. 左下角写 `Unweighted` 或 `Stroke history, not incidence` —— 方法学限定只进 Methods，不上图。
13. 成品堆在本机 E 盘、`Output` 多份长中文目录。
14. 未看 PNG 就宣称完成；SSH/QC 失败仍交付。
15. 同一报告每次重跑又随机换模板配色（本课题已锁定）；或新报告沿用旧锁定。

## 科研规范

- 图只回答一句主结论；本定稿报告阅读路径：A 队列与暴露 → B 混合暴露流行病学 → C 候选机制 → D 单细胞定位。
- Methods / Results 内嵌图必须来自本报告插图。
- 数字必须能在报告中对上。
- 横断面自报病史在 Methods 写 history / prevalence；**图面用结局名即可，不要加 not incidence**。
- 机制写 candidate target，禁止画成已证实因果。
- 配色按语义：标题条深色，主结果强调色；色板来源记入 provenance，**不要画在图上**。

## 输出

`graphical_abstract.svg` / `.pdf` / `.ai` / `.png` / `.tiff`（≥600 dpi），以及 `brief.json` `template.json` `palette.json` `provenance.json` `qc_report.json` `panels/`。

## 禁止

- 把密码写进 skill、脚本、provenance 或聊天
- 新报告沿用上一份锁定模板/配色
- 已定稿报告擅自 `--redraw`
- 示意假图代替报告插图
- 非 Times New Roman 主字体
- 只交位图
- QC 未 PASS 或未看 PNG 就交付
- Output 根目录散文件、多份旧稿
