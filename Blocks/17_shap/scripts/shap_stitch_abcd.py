#!/usr/bin/env python3
"""把 SHAP 面板 A–D 拼成一张发表 PDF（矢量，pymupdf）。

Usage:
  python Blocks/17_shap/scripts/shap_stitch_abcd.py \\
    --panels DIR --out Figure.pdf [--md image_information.md]
"""
from __future__ import annotations

import argparse
from pathlib import Path

import fitz


def stitch(panels_dir: Path, out_pdf: Path, gap: float = 14.0) -> tuple[float, float]:
    panels = []
    sizes = []
    for k in "ABCD":
        doc = fitz.open(panels_dir / f"{k}.pdf")
        panels.append(doc)
        sizes.append((doc[0].rect.width, doc[0].rect.height))
    w = max(s[0] for s in sizes)
    h = max(s[1] for s in sizes)
    out = fitz.open()
    page = out.new_page(width=2 * w + 3 * gap, height=2 * h + 3 * gap)
    for i, doc in enumerate(panels):
        r, c = divmod(i, 2)
        rect = fitz.Rect(
            gap + c * (w + gap),
            gap + r * (h + gap),
            gap + c * (w + gap) + w,
            gap + r * (h + gap) + h,
        )
        page.show_pdf_page(rect, doc, 0)
    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_pdf, deflate=True)
    return page.rect.width / 72.0, page.rect.height / 72.0


def main() -> None:
    p = argparse.ArgumentParser(description="Stitch SHAP panels A-D")
    p.add_argument("--panels", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--md", default="")
    p.add_argument("--title", default="Figure 4. SHAP")
    p.add_argument("--model", default="")
    args = p.parse_args()
    w_in, h_in = stitch(Path(args.panels), Path(args.out))
    print(f"wrote {args.out} {w_in:.2f}x{h_in:.2f}in")
    if args.md:
        md = Path(args.md)
        md.parent.mkdir(parents=True, exist_ok=True)
        model = args.model or "primary model"
        md.write_text(
            "\n".join(
                [
                    f"# {args.title}",
                    "",
                    "## 图面说明",
                    f"主模型 {model}：A 置换重要性或 mean|SHAP|；B SHAP bee swarm；"
                    "C waterfall；D 前 4 特征 dependence（验证集）。",
                    "展示名已去下划线；字体 Times New Roman。",
                    "",
                    "## 分析上下文",
                    f"SHAP 解释对象必须等于主模型（{model}），禁止主模型改了仍解释旧算法。",
                    "",
                ]
            ),
            encoding="utf-8",
        )


if __name__ == "__main__":
    main()
