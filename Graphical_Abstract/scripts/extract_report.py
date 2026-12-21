#!/usr/bin/env python3
"""Extract plain text from docx / pdf / md / txt reports."""
from __future__ import annotations

import argparse
import re
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET


NS = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}


def extract_docx(path: Path) -> str:
    with zipfile.ZipFile(path) as z:
        xml = z.read("word/document.xml")
    root = ET.fromstring(xml)
    paras = []
    for p in root.iter("{http://schemas.openxmlformats.org/wordprocessingml/2006/main}p"):
        texts = [t.text or "" for t in p.iter("{http://schemas.openxmlformats.org/wordprocessingml/2006/main}t")]
        line = "".join(texts).strip()
        if line:
            paras.append(line)
    return "\n".join(paras)


def extract_pdf(path: Path) -> str:
    try:
        import subprocess

        out = subprocess.check_output(["pdftotext", "-layout", str(path), "-"], text=True, errors="replace")
        if out.strip():
            return out
    except Exception:
        pass
    try:
        from pypdf import PdfReader

        reader = PdfReader(str(path))
        return "\n".join((page.extract_text() or "") for page in reader.pages)
    except Exception as exc:
        raise SystemExit(f"Cannot extract PDF text: {exc}") from exc


def extract_text(path: Path) -> str:
    suf = path.suffix.lower()
    if suf == ".docx":
        return extract_docx(path)
    if suf == ".pdf":
        return extract_pdf(path)
    if suf in {".md", ".txt"}:
        return path.read_text(encoding="utf-8", errors="replace")
    raise SystemExit(f"Unsupported report type: {path.suffix}")


def guess_title(text: str, fallback: str) -> str:
    for line in text.splitlines():
        s = line.strip()
        if len(s) >= 8:
            return s[:180]
    return fallback


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("report")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    path = Path(args.report)
    text = extract_text(path)
    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(text, encoding="utf-8")
    print(guess_title(text, path.stem))
    print(f"chars={len(text)} lines={text.count(chr(10))+1}")


if __name__ == "__main__":
    main()
