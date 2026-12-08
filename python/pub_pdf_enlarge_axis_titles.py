#!/usr/bin/env python3
"""Enlarge vertical (and optional horizontal) axis titles in delivery PDFs.

Used after dual compose / underscore scrub so y-axis labels like
「OAScore z」/「Sensitivity」remain readable on wide dual panels.

Preserves rotation for vertical spans. Does not touch drawings.

Usage:
  python3 python/pub_pdf_enlarge_axis_titles.py \\
    --pdf path/to/fig.pdf --min-pt 22 --titles "OAScore z,Sensitivity"
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import tempfile
from pathlib import Path

import fitz


def _norm(s: str) -> str:
    return re.sub(r"\s+", " ", (s or "").replace("\xa0", " ").replace("_", " ")).strip().lower()


def _fontfile() -> str | None:
    for cand in (
        "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf",
    ):
        if Path(cand).is_file():
            return cand
    return None


def _insert_label(page: fitz.Page, h: dict, size: float, fontfile: str | None) -> bool:
    text = h["text"]
    dx, dy = float(h["dir"][0]), float(h["dir"][1])
    vertical = abs(dx) < 0.25 and abs(dy) > 0.75
    color = h["color"]
    if isinstance(color, int):
        rgb = (
            ((color >> 16) & 255) / 255,
            ((color >> 8) & 255) / 255,
            (color & 255) / 255,
        )
    else:
        rgb = (0, 0, 0)
    bbox = fitz.Rect(h["bbox"])
    # Estimate text length in points
    approx_w = max(len(text) * size * 0.55, size * 2)

    if vertical:
        # Reading bottom→top (dir 0,-1): rotate=90; need a tall×modest-wide box
        # centered on original label spine
        cx = (bbox.x0 + bbox.x1) / 2.0
        cy = (bbox.y0 + bbox.y1) / 2.0
        half_h = max(bbox.height, approx_w) / 2.0 + 4.0
        half_w = max(bbox.width, size * 1.35) / 2.0 + 2.0
        rect = fitz.Rect(cx - half_w, cy - half_h, cx + half_w, cy + half_h)
        # Keep inside page
        pr = page.rect
        rect = fitz.Rect(
            max(pr.x0 + 1, rect.x0),
            max(pr.y0 + 1, rect.y0),
            min(pr.x1 - 1, rect.x1),
            min(pr.y1 - 1, rect.y1),
        )
        kw = dict(
            fontsize=size,
            color=rgb,
            rotate=90,
            align=fitz.TEXT_ALIGN_CENTER,
        )
        if fontfile:
            rc = page.insert_textbox(rect, text, fontfile=fontfile, **kw)
        else:
            rc = page.insert_textbox(rect, text, fontname="times-roman", **kw)
        if rc >= 0:
            return True
        # Fallback: insert_text at spine
        pt = fitz.Point(cx - size * 0.35, cy + approx_w / 2.0)
        if fontfile:
            page.insert_text(pt, text, fontsize=size, fontfile=fontfile, color=rgb, rotate=90)
        else:
            page.insert_text(pt, text, fontsize=size, fontname="times-roman", color=rgb, rotate=90)
        return True

    # Horizontal: grow box downward/sideways
    rect = fitz.Rect(
        bbox.x0 - 2,
        bbox.y0 - (size - h["size"]) * 0.4 - 1,
        max(bbox.x1, bbox.x0 + approx_w) + 4,
        bbox.y1 + (size - h["size"]) * 0.6 + 2,
    )
    kw = dict(fontsize=size, color=rgb, align=fitz.TEXT_ALIGN_CENTER)
    if fontfile:
        rc = page.insert_textbox(rect, text, fontfile=fontfile, **kw)
    else:
        rc = page.insert_textbox(rect, text, fontname="times-roman", **kw)
    if rc >= 0:
        return True
    pt = fitz.Point(bbox.x0, bbox.y1 - 1)
    if fontfile:
        page.insert_text(pt, text, fontsize=size, fontfile=fontfile, color=rgb)
    else:
        page.insert_text(pt, text, fontsize=size, fontname="times-roman", color=rgb)
    return True


def enlarge_pdf(
    path: Path,
    titles: list[str],
    min_pt: float = 22.0,
    also_horizontal: bool = True,
    h_min_pt: float = 14.0,
) -> int:
    want = {_norm(t) for t in titles if t.strip()}
    if not want:
        return 0
    fontfile = _fontfile()
    doc = fitz.open(path)
    n = 0
    for page in doc:
        hits: list[dict] = []
        for block in page.get_text("dict").get("blocks", []):
            if block.get("type") != 0:
                continue
            for line in block.get("lines", []):
                direction = line.get("dir") or (1.0, 0.0)
                for span in line.get("spans", []):
                    raw = span.get("text") or ""
                    if not raw.strip():
                        continue
                    key = _norm(raw)
                    if key not in want and not any(w == key or w in key for w in want):
                        continue
                    hits.append(
                        {
                            "bbox": fitz.Rect(span["bbox"]),
                            "text": raw.replace("_", " ").replace("\xa0", " ").strip(),
                            "size": float(span.get("size") or 8),
                            "dir": direction,
                            "color": span.get("color") or 0,
                        }
                    )
        if not hits:
            continue
        for h in hits:
            # pad redact so residual serifs clear
            r = fitz.Rect(h["bbox"])
            r.x0 -= 1.0
            r.x1 += 1.0
            r.y0 -= 0.5
            r.y1 += 0.5
            page.add_redact_annot(r, fill=(1, 1, 1))
        page.apply_redactions(images=0, graphics=0)
        for h in hits:
            dx, dy = float(h["dir"][0]), float(h["dir"][1])
            vertical = abs(dx) < 0.25 and abs(dy) > 0.75
            size = max(float(h["size"]), float(min_pt if vertical else (h_min_pt if also_horizontal else h["size"])))
            if _insert_label(page, h, size, fontfile):
                n += 1
    if n:
        fd, tmp_s = tempfile.mkstemp(suffix=".axis.pdf")
        os.close(fd)
        tmp = Path(tmp_s)
        try:
            doc.save(tmp, garbage=4, deflate=True)
            doc.close()
            try:
                tmp.replace(path)
            except Exception:
                shutil.copy2(tmp, path)
                tmp.unlink(missing_ok=True)
        except Exception:
            doc.close()
            raise
        print(f"axis {path.name}: {n} spans (>= {min_pt}pt vertical)")
    else:
        doc.close()
        print(f"axis {path.name}: 0")
    return n


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pdf", action="append", default=[])
    ap.add_argument("--dir", action="append", default=[])
    ap.add_argument("--min-pt", type=float, default=14.0)
    ap.add_argument("--h-min-pt", type=float, default=11.0)
    ap.add_argument(
        "--titles",
        default="OAScore z,Sensitivity,Specificity,1 - Specificity,1 − Specificity,Disease Group",
    )
    args = ap.parse_args()
    titles = [t.strip() for t in args.titles.split(",") if t.strip()]
    paths: list[Path] = []
    for d0 in args.dir:
        d = Path(d0)
        if d.is_dir():
            paths.extend(sorted(d.glob("*.pdf")))
            if (d / "pdf").is_dir():
                paths.extend(sorted((d / "pdf").glob("*.pdf")))
    paths.extend(Path(p) for p in args.pdf)
    total = 0
    for p in paths:
        if not p.is_file():
            continue
        if args.dir and not re.search(r"Boxplot|ROC|boxplot|roc", p.name, re.I):
            continue
        total += enlarge_pdf(p, titles, min_pt=args.min_pt, h_min_pt=args.h_min_pt)
    print(f"DONE axis_spans={total}", flush=True)


if __name__ == "__main__":
    main()
