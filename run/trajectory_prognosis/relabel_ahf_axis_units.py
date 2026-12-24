#!/usr/bin/env python3
"""Rewrite bare Sodium / eGFR axis titles on AHF delivery PDFs.

Only exact axis-title spans are replaced. Panel headers such as "A  Sodium"
and contour labels such as "Sodium = 133" are left unchanged.
Does not unlink or recombine figures.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import fitz

FONT_REG = "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman.ttf"
FONT_BOLD = "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman_Bold.ttf"
LABELS = {
    "Sodium": "Sodium (mEq/L)",
    "eGFR": "eGFR (mL/min/1.73 m\u00b2)",
}


def _jobs(page: fitz.Page) -> list[dict]:
    jobs = []
    for block in page.get_text("dict")["blocks"]:
        if block.get("type") != 0:
            continue
        for line in block["lines"]:
            text = "".join(span["text"] for span in line["spans"]).strip()
            if text not in LABELS:
                continue
            span = line["spans"][0]
            jobs.append(
                {
                    "text": text,
                    "bbox": tuple(line["bbox"]),
                    "dir": tuple(line["dir"]),
                    "size": float(span["size"]),
                    "bold": "Bold" in str(span.get("font", "")),
                }
            )
    return jobs


def relabel_pdf(path: Path) -> int:
    doc = fitz.open(path)
    changed = 0
    for page in doc:
        jobs = _jobs(page)
        if not jobs:
            continue
        for job in jobs:
            rect = fitz.Rect(job["bbox"])
            page.add_redact_annot(rect + (-0.35, -0.35, 0.35, 0.35), fill=(1, 1, 1))
        page.apply_redactions(images=fitz.PDF_REDACT_IMAGE_NONE)
        page.insert_font(fontname="tnr", fontfile=FONT_REG)
        page.insert_font(fontname="tnrb", fontfile=FONT_BOLD)
        for job in jobs:
            new = LABELS[job["text"]]
            size = job["size"]
            fontname = "tnrb" if job["bold"] else "tnr"
            fontfile = FONT_BOLD if job["bold"] else FONT_REG
            font = fitz.Font(fontfile=fontfile)
            width = font.text_length(new, fontsize=size)
            x0, y0, x1, y1 = job["bbox"]
            cx = (x0 + x1) / 2.0
            cy = (y0 + y1) / 2.0
            if abs(job["dir"][1]) > 0.5:
                origin = fitz.Point(cx + size * 0.35, cy + width / 2.0)
                page.insert_text(
                    origin,
                    new,
                    fontsize=size,
                    fontname=fontname,
                    rotate=90,
                    color=(0, 0, 0),
                )
            else:
                baseline = y1 - size * 0.18
                origin = fitz.Point(cx - width / 2.0, baseline)
                page.insert_text(
                    origin,
                    new,
                    fontsize=size,
                    fontname=fontname,
                    color=(0, 0, 0),
                )
            changed += 1
    if changed:
        tmp = path.with_suffix(".relabel.pdf")
        doc.save(tmp, garbage=4, deflate=True)
        doc.close()
        tmp.replace(path)
    else:
        doc.close()
    return changed


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pdf-dir", required=True)
    args = ap.parse_args()
    pdf_dir = Path(args.pdf_dir)
    if not pdf_dir.is_dir():
        print(f"missing pdf dir: {pdf_dir}", file=sys.stderr)
        return 2
    total = 0
    for pdf in sorted(pdf_dir.glob("*.pdf")):
        n = relabel_pdf(pdf)
        if n:
            print(f"{pdf.name}: {n} axis titles")
            total += n
    print(f"RELABEL_OK {total}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
