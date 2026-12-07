#!/usr/bin/env python3
"""Scrub internal outcome tokens from published PDF text layer (PyMuPDF).

Removes / redacts:
  - (DN) / (fustatus) / (Disease_Group) parentheticals
  - "stratum variable omitted when stratified"

Usage:
  python3 python/pub_pdf_scrub_display.py path.pdf [path2.pdf ...]
  python3 python/pub_pdf_scrub_display.py --dir Figures/pdf
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

PATTERNS = [
    re.compile(r"(?i)\(\s*stratum\s+variable\s+omitted\s+when\s+stratified\s*\)\.?"),
    re.compile(r"(?i)stratum\s+variable\s+omitted\s+when\s+stratified\.?"),
    re.compile(r"(?i)\(\s*stratify(?:ing)?\s+variable\s+omitted\s+within(?:\s+its\s+own)?\s+strata\s*\)\.?"),
    re.compile(r"(?i)\(\s*stratification\s+variable\s+omitted\s+within\s+each\s+stratum\s*\)\.?"),
    re.compile(r"(?i)\(\s*DN\s*\)"),
    re.compile(r"(?i)\(\s*fustatus\s*\)"),
    re.compile(r"(?i)\(\s*Disease[_ ]Group\s*\)"),
    re.compile(r"(?i)\(\s*analysis[_ ]group\s*\)"),
    re.compile(r"(?i)Feiler-aligned:"),
    re.compile(r"(?i)\(\s*Feiler\s*\)\.?"),
    re.compile(r"(?i)\bFeiler\b"),
]


def scrub_pdf(path: Path) -> int:
    try:
        import fitz  # PyMuPDF
    except Exception as e:
        print(f"SKIP {path}: no fitz ({e})", file=sys.stderr)
        return 0
    doc = fitz.open(path)
    n = 0
    for page in doc:
        text = page.get_text("text") or ""
        for rx in PATTERNS:
            for m in rx.finditer(text):
                needle = m.group(0)
                for rect in page.search_for(needle):
                    page.add_redact_annot(rect, fill=(1, 1, 1))
                    n += 1
        if n:
            page.apply_redactions()
    if n:
        doc.save(path, incremental=True, encryption=fitz.PDF_ENCRYPT_KEEP)
        print(f"scrubbed {path.name}: {n} redactions")
    else:
        # still rewrite clean if search found nothing but pattern in raw? already 0
        print(f"ok {path.name}: 0")
    doc.close()
    return n


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--dir", default=None)
    args = ap.parse_args()
    files: list[Path] = []
    if args.dir:
        d = Path(args.dir)
        files.extend(sorted(d.glob("*.pdf")))
    files.extend(Path(p) for p in args.paths)
    if not files:
        print("no pdf", file=sys.stderr)
        return 1
    total = 0
    for f in files:
        if f.is_file():
            total += scrub_pdf(f)
    print(f"TOTAL_REDACTIONS\t{total}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
