#!/usr/bin/env python3
"""Graphical-abstract delivery QC. Fail closed before 34 sync."""
from __future__ import annotations

import argparse
import json
import re
import subprocess
from pathlib import Path

from PIL import Image


FORBIDDEN_TEXT = [
    (r"figure\s*2", "图面禁止出现 Figure 2 / (Figure 2)"),
    (r"not incidence", "方法学限定 not incidence 不得上图"),
    (r"unweighted", "Unweighted 脚注不得上图"),
    (r"internal design draft", "内部稿标注不得上图"),
]

REQUIRED_FILES = [
    "graphical_abstract.svg",
    "graphical_abstract.pdf",
    "graphical_abstract.png",
    "graphical_abstract.tiff",
    "brief.json",
    "template.json",
    "palette.json",
    "provenance.json",
]


def pdf_text(pdf: Path) -> str:
    try:
        return subprocess.check_output(["pdftotext", "-layout", str(pdf), "-"], text=True, stderr=subprocess.DEVNULL)
    except Exception:
        return ""


def header_has_swatches(png: Path) -> bool:
    """Detect small colored legend squares on the title bar (forbidden chrome)."""
    im = Image.open(png).convert("RGB")
    w, h = im.size
    # Sample the interior of the title bar only; rounded corners are not swatches.
    y0 = max(8, int(h * 0.028))
    y1 = max(y0 + 8, int(h * 0.062))
    x0 = int(w * 0.78)
    crop = im.crop((x0, y0, int(w * 0.96), y1))
    colors = crop.getcolors(maxcolors=20000) or []
    # Many small saturated non-header patches ⇒ swatch row
    sat = 0
    for n, rgb in colors:
        r, g, b = rgb
        mx, mn = max(r, g, b), min(r, g, b)
        if mx - mn > 40 and n < crop.width * crop.height * 0.04:
            sat += 1
    return sat >= 3


def panel_edge_ink(path: Path, band: int = 4, thr: int = 40) -> bool:
    """True if non-white ink sits on the outer band (possible clipping)."""
    im = Image.open(path).convert("RGB")
    px = im.load()
    w, h = im.size
    hits = 0
    total = 0

    def dark(x, y):
        r, g, b = px[x, y]
        return (r + g + b) / 3 < 230

    for x in range(w):
        for y in list(range(min(band, h))) + list(range(max(0, h - band), h)):
            total += 1
            if dark(x, y):
                hits += 1
    for y in range(h):
        for x in list(range(min(band, w))) + list(range(max(0, w - band), w)):
            total += 1
            if dark(x, y):
                hits += 1
    return hits > max(12, total * 0.002)


def run_qc(job: Path) -> dict:
    job = job.resolve()
    fails: list[str] = []
    warns: list[str] = []

    for name in REQUIRED_FILES:
        if not (job / name).exists():
            fails.append(f"缺文件 {name}")

    pdf = job / "graphical_abstract.pdf"
    png = job / "graphical_abstract.png"
    text = pdf_text(pdf) if pdf.exists() else ""
    low = text.lower()
    for pat, msg in FORBIDDEN_TEXT:
        if re.search(pat, low, re.I):
            fails.append(msg)

    if text.count("WQS") > 4:
        warns.append("WQS 字样偏多，核对 Methods 是否又贴了一次 WQS 图")

    svg = job / "graphical_abstract.svg"
    if svg.exists():
        raw = svg.read_text(encoding="utf-8", errors="replace")
        if re.search(r'y="18\.0"[^>]*width="14\.0"', raw):
            fails.append("标题栏右上仍有配色小色块")
        if "not incidence" in raw.lower() or "unweighted" in raw.lower():
            fails.append("SVG 仍含 not incidence / Unweighted")
        if "Times New Roman" not in raw:
            fails.append("SVG 未使用 Times New Roman")

    if png.exists():
        im = Image.open(png)
        dpi = im.info.get("dpi") or (0, 0)
        if min(dpi) and min(dpi) < 599:
            fails.append(f"PNG DPI {dpi} < 600")
        if header_has_swatches(png):
            fails.append("标题栏右上疑似配色色块")

    panels = job / "panels"
    for key in ("flowchart", "wqs", "ppi", "nlrp3_umap", "venn"):
        p = panels / f"{key}.png"
        if panels.exists() and not p.exists():
            fails.append(f"缺 panel {key}.png")
    for key in ("ppi", "nlrp3_umap", "flowchart"):
        p = panels / f"{key}.png"
        if p.exists() and panel_edge_ink(p):
            fails.append(f"{key} 贴边有墨迹，疑似裁切不全")

    brief = {}
    if (job / "brief.json").exists():
        brief = json.loads((job / "brief.json").read_text(encoding="utf-8"))
    notes = brief.get("design_notes") or []
    if notes:
        fails.append("brief.design_notes 非空，禁止把方法限定画上图")

    report = {
        "job": str(job),
        "pass": not fails,
        "fails": fails,
        "warns": warns,
        "agent_visual_qa": [
            "必须打开 PNG 逐栏看：A 流程图完整；B 的 WQS 只出现一次且 Model 2 数字对得上报告；C 的 Venn/PPI/火山图来自报告且 PPI 整网有白边；D 为 Nlrp3 定位图且标签完整；无 Figure 2、无色块、无 not incidence、无 incidence 措辞",
        ],
    }
    (job / "qc_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("job", help="Local Output/<job> directory")
    args = ap.parse_args()
    report = run_qc(Path(args.job))
    print(json.dumps(report, ensure_ascii=False, indent=2))
    if not report["pass"]:
        raise SystemExit(2)


if __name__ == "__main__":
    main()
