# Graphical Abstract 一键出图

1. 把结果报告放进 `Inbox/`
2. 运行 `python scripts/one_click.py`，或双击 `一键出图.bat`
3. **到 34 取图**（不是本机 E 盘）：

`/home/ps/Project/Report/Clinical/Graphical_Abstract/Output/<短名>/`

详细规则见 `SKILL.md`。

- **已定稿报告**：锁定 `layouts/locked_reports.json` 的模板与配色
- **新报告**：重新从 `Image_Library` 与 https://color.amfe.space/ 抽取
- 内嵌图必须来自报告插图
- 字体：Times New Roman
- 交付前强制 `scripts/qc_ga.py`；未过 QC 不同步
- 交付：`.ai` `.pdf` `.svg` `.png` `.tiff`（≥600 dpi）
