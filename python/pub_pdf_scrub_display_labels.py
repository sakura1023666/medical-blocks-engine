#!/usr/bin/env python3
"""Scrub programming underscores in delivery PDF text; redraw hits in Times-Roman.

Usage:
  python3 python/pub_pdf_scrub_display_labels.py --dir ".../Figures/pdf"
  python3 python/pub_pdf_scrub_display_labels.py --pdf path/to/fig.pdf
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

import fitz  # PyMuPDF

_TOKEN_RE = re.compile(r"\b([A-Za-z][A-Za-z0-9]*_[A-Za-z0-9_]+)\b")


def _display(tok: str) -> str:
    return tok.replace("_", " ")


def scrub_pdf(path: Path) -> int:
    doc = fitz.open(path)
    n = 0
    for page in doc:
        # search raw underscore tokens
        text = page.get_text("text") or ""
        toks = sorted(set(_TOKEN_RE.findall(text)), key=len, reverse=True)
        for tok in toks:
            if tok.startswith("http") or tok.endswith(".pdf"):
                continue
            # skip pure stats tokens sometimes kept
            if tok in {"P_linear", "P_nonlinear", "P_overall"}:
                continue
            hits = page.search_for(tok)
            if not hits:
                continue
            repl = _display(tok)
            for rect in hits:
                # slightly pad so residual glyphs clear
                r = fitz.Rect(rect)
                r.x0 -= 0.4
                r.x1 += 0.4
                r.y0 -= 0.2
                r.y1 += 0.2
                page.add_redact_annot(
                    r,
                    text=repl,
                    fontsize=max(6.0, min(11.0, r.height * 0.85)),
                    fontname="times-roman",
                    text_color=(0, 0, 0),
                    fill=(1, 1, 1),
                )
                n += 1
        if n:
            page.apply_redactions(images=fitz.PDF_REDACT_IMAGE_NONE)
    if n:
        tmp = path.with_suffix(".scrubtmp.pdf")
        doc.save(tmp, garbage=4, deflate=True)
        doc.close()
        tmp.replace(path)
    else:
        doc.close()
    return n


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", action="append", default=[])
    ap.add_argument("--pdf", action="append", default=[])
    args = ap.parse_args()
    paths: list[Path] = []
    for d0 in args.dir:
        d = Path(d0)
        if not d.exists():
            continue
        paths.extend(sorted(d.glob("*.pdf")))
        if (d / "pdf").is_dir():
            paths.extend(sorted((d / "pdf").glob("*.pdf")))
    paths.extend(Path(p) for p in args.pdf)
    # unique
    seen = set()
    uniq = []
    for p in paths:
        rp = p.resolve()
        if rp in seen or not p.is_file():
            continue
        seen.add(rp)
        uniq.append(p)
    total = 0
    for p in uniq:
        try:
            k = scrub_pdf(p)
        except Exception as e:
            print(f"! {p.name}: {e}", flush=True)
            continue
        if k:
            print(f"scrubbed {k} tokens -> {p}", flush=True)
        total += k
    print(f"DONE tokens={total} files={len(uniq)}", flush=True)


if __name__ == "__main__":
    main()
