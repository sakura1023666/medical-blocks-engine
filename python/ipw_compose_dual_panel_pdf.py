#!/usr/bin/env python3
"""Vector dual-panel PDF compose for IPW Jin-style figures (preserve source vectors).

Usage:
  python ipw_compose_dual_panel_pdf.py --a left.pdf --b right.pdf --out dest.pdf \\
      [--label-a "A. MIMIC"] [--label-b "B. eICU"] [--stack] [--band 48]
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

import fitz  # PyMuPDF


def _page0(doc: fitz.Document) -> fitz.Page:
    if doc.page_count < 1:
        raise SystemExit(f"empty PDF: {doc.name}")
    return doc.load_page(0)


def compose(
    path_a: Path,
    path_b: Path,
    path_out: Path,
    label_a: str = "A. MIMIC",
    label_b: str = "B. eICU",
    stack: bool = False,
    band: float = 48.0,
    label_size: float = 14.0,
) -> None:
    da = fitz.open(path_a)
    db = fitz.open(path_b)
    pa, pb = _page0(da), _page0(db)
    ra, rb = pa.rect, pb.rect

    if stack:
        width = max(ra.width, rb.width)
        sa = width / ra.width
        sb = width / rb.width
        ha = ra.height * sa
        hb = rb.height * sb
        out_w = width
        out_h = band + ha + band + hb
        out = fitz.open()
        page = out.new_page(width=out_w, height=out_h)
        page.insert_textbox(
            fitz.Rect(12, 8, out_w - 12, band - 4),
            label_a,
            fontsize=label_size,
            fontname="Times-Bold",
            color=(0, 0, 0),
            align=fitz.TEXT_ALIGN_LEFT,
        )
        page.show_pdf_page(fitz.Rect(0, band, width, band + ha), da, 0)
        yb = band + ha
        page.insert_textbox(
            fitz.Rect(12, yb + 8, out_w - 12, yb + band - 4),
            label_b,
            fontsize=label_size,
            fontname="Times-Bold",
            color=(0, 0, 0),
            align=fitz.TEXT_ALIGN_LEFT,
        )
        page.show_pdf_page(fitz.Rect(0, yb + band, width, yb + band + hb), db, 0)
    else:
        # side-by-side, top-aligned at native size (do NOT vertically stretch
        # the shorter panel — that creates ugly empty gaps in CONSORT Fig1).
        # Optionally match widths by uniform scale so panels look comparable.
        target_w = max(ra.width, rb.width)
        sa = target_w / ra.width
        sb = target_w / rb.width
        wa, ha = ra.width * sa, ra.height * sa
        wb, hb = rb.width * sb, rb.height * sb
        gap = 12.0
        out_w = wa + gap + wb
        out_h = band + max(ha, hb)
        out = fitz.open()
        page = out.new_page(width=out_w, height=out_h)
        # A (top-aligned under band)
        page.insert_textbox(
            fitz.Rect(8, 6, wa - 8, band - 4),
            label_a,
            fontsize=label_size,
            fontname="Times-Bold",
            color=(0, 0, 0),
            align=fitz.TEXT_ALIGN_LEFT,
        )
        page.show_pdf_page(fitz.Rect(0, band, wa, band + ha), da, 0)
        # B
        x0 = wa + gap
        page.insert_textbox(
            fitz.Rect(x0 + 8, 6, x0 + wb - 8, band - 4),
            label_b,
            fontsize=label_size,
            fontname="Times-Bold",
            color=(0, 0, 0),
            align=fitz.TEXT_ALIGN_LEFT,
        )
        page.show_pdf_page(fitz.Rect(x0, band, x0 + wb, band + hb), db, 0)

    path_out.parent.mkdir(parents=True, exist_ok=True)
    out.save(path_out)
    out.close()
    da.close()
    db.close()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--a", required=True)
    ap.add_argument("--b", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--label-a", default="A. MIMIC")
    ap.add_argument("--label-b", default="B. eICU")
    ap.add_argument("--stack", action="store_true")
    ap.add_argument("--band", type=float, default=48.0)
    ap.add_argument("--label-size", type=float, default=14.0)
    args = ap.parse_args()
    compose(
        Path(args.a),
        Path(args.b),
        Path(args.out),
        label_a=args.label_a,
        label_b=args.label_b,
        stack=bool(args.stack),
        band=float(args.band),
        label_size=float(args.label_size),
    )
    print(f"OK {args.out}")


if __name__ == "__main__":
    main()
