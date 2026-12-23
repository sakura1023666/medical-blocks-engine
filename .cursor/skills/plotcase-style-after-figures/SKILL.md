---
name: plotcase-style-after-figures
description: >-
  After a Medical Blocks project finishes drawing figures, call PlotCase MCP
  at http://127.0.0.1:17890/mcp, randomly lock one project-wide palette and
  layout from same-family cases, and redraw. Use when 跑完项目出图,
  随机抽取图样式, PlotCase, or figures all look the same across projects.
---

# 出图后 PlotCase 随机样式

图型、分母、OR/HR/CI/P、CONSORT 纳排结构一律保持引擎原样。每个课题从 PlotCase **同类**案例重抽模板，锁定 **一套主色板 + 一套版式**，全文所有图共用。

## 何时做

项目图已生成（`Figures/` 或 `summary_results/Figures/`）之后、本地 QC 之前。全流程步骤 2 收口后立刻做。PlotCase 需已启动。

## 命令

```bash
Rscript run/pub/run_plotcase_style_after_figures.R --project "<课题根>"
```

同一课题默认复用 `reports/plotcase_style_lock.json`。要重抽加 `--force`。只锁定不重绘加 `--pick-only`。

关闭：`MEDICAL_BLOCKS_PLOTCASE_STYLE=0`。

## 铁律

1. MCP 在 Windows `127.0.0.1:17890`；WSL 经仓库 Python 客户端走 `powershell.exe`。
2. 禁止把森林图改成热图/火山图，禁止改 CONSORT 结构，禁止改统计数字。
3. 无同类案例的图族只借用主色板，几何仍走引擎。
4. Fig1 仍走 `attrition_draw_pdf` CONSORT；病例/对照语义色保留。
5. 同一课题全文共用 `master.colors` 与 `master.layout`（主题、图例位置、线型、点形）。
6. Times New Roman、矢量 PDF、禁下划线、双库拼图规则不变。
7. MCP 不通：写 `reports/plotcase_style_error.json`，保留引擎默认配色，不阻断 QC。
8. 锁定文件不进 `summary_results` 交付白名单。

## 检查

- [ ] `reports/plotcase_style_lock.json` 存在且 `enable=true`，含 `master.colors` 与 `master.layout`
- [ ] 同一课题森林 / KM / RCS / ROC 使用同一套主色
- [ ] 不同课题 lock 里的 `case_id` / `plot_colors` / `layout_signature` 不完全相同
- [ ] 重绘后 Figures 仍是原来的图号与图型
- [ ] 再跑 nature / pub QC
