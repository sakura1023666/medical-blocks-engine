#!/usr/bin/env python3
"""Detect empty-shell publication xlsx (title-only / no data rows).

Exit 0 always when used as library; CLI prints JSON and exits 1 if any shell.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import re
import zipfile

try:
    from openpyxl import load_workbook
except ImportError:  # pragma: no cover
    load_workbook = None  # type: ignore


def _nonempty_rows_from_zip(path: Path) -> int | None:
    """Count <row> blocks that contain a cell value — ignores broken <dimension ref="A1"/>.

    sci_xlsx / openxlsx sometimes writes full sheetData but dimension=A1 only;
    openpyxl read_only then reports a false empty shell (802 绮红 S15–S20).
    """
    try:
        with zipfile.ZipFile(path) as z:
            sheets = [
                n
                for n in z.namelist()
                if re.match(r"xl/worksheets/sheet\d+\.xml$", n)
            ]
            if not sheets:
                return None
            n_rows = 0
            for sn in sheets:
                xml = z.read(sn).decode("utf-8", errors="ignore")
                # rows that have at least one <v> or inlineStr
                for m in re.finditer(r"<row\b[^>]*>(.*?)</row>", xml, flags=re.DOTALL):
                    body = m.group(1)
                    if "<v>" in body or "inlineStr" in body or "<t" in body:
                        n_rows += 1
            return n_rows
    except Exception:  # noqa: BLE001
        return None


def _nonempty_rows(path: Path) -> int:
    n_zip = _nonempty_rows_from_zip(path)
    if n_zip is not None:
        return int(n_zip)
    if load_workbook is None:
        raise RuntimeError("openpyxl required")
    # Prefer non-read_only so a wrong dimension cannot hide sheetData
    try:
        wb = load_workbook(path, data_only=True, read_only=False)
    except Exception:
        wb = load_workbook(path, data_only=True, read_only=True)
    try:
        n = 0
        for ws in wb.worksheets:
            for row in ws.iter_rows(values_only=True):
                if any(c is not None and str(c).strip() != "" for c in row):
                    n += 1
        return n
    finally:
        wb.close()


def scan_tables_dir(tables_dir: Path, min_nonempty_rows: int = 2) -> list[dict]:
    """Return list of shell hits. A shell has < min_nonempty_rows nonempty rows."""
    hits: list[dict] = []
    if not tables_dir.is_dir():
        return hits
    for p in sorted(tables_dir.glob("*.xlsx")):
        if p.name.startswith("~$"):
            continue
        try:
            n = _nonempty_rows(p)
        except Exception as e:  # noqa: BLE001
            hits.append(
                {
                    "file": p.name,
                    "path": str(p),
                    "nonempty_rows": -1,
                    "bytes": p.stat().st_size,
                    "reason": f"read_error: {e}",
                }
            )
            continue
        if n < min_nonempty_rows:
            hits.append(
                {
                    "file": p.name,
                    "path": str(p),
                    "nonempty_rows": n,
                    "bytes": p.stat().st_size,
                    "reason": "title_only_or_empty_shell",
                }
            )
    return hits


def scan_project(project_root: Path, min_nonempty_rows: int = 2) -> dict:
    roots: list[Path] = []
    for rel in (
        "Tables",
        "summary_results/Tables",
        "summary_result/Tables",
    ):
        d = project_root / rel
        if d.is_dir():
            roots.append(d)
    by_index = project_root / "by_index"
    if by_index.is_dir():
        for hit in by_index.iterdir():
            if hit.name.startswith("【success】") or hit.name.startswith("["):
                for rel in ("Tables", "summary_results/Tables"):
                    d = hit / rel
                    if d.is_dir():
                        roots.append(d)
    # de-dup
    seen = set()
    uniq = []
    for d in roots:
        key = str(d.resolve())
        if key not in seen:
            seen.add(key)
            uniq.append(d)

    all_hits = []
    for d in uniq:
        for h in scan_tables_dir(d, min_nonempty_rows=min_nonempty_rows):
            h["tables_dir"] = str(d)
            all_hits.append(h)
    return {
        "ok": len(all_hits) == 0,
        "n_bad": len(all_hits),
        "min_nonempty_rows": min_nonempty_rows,
        "hits": all_hits,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Scan publication Tables for empty-shell xlsx")
    ap.add_argument("--project", required=True, help="Project root")
    ap.add_argument("--min-rows", type=int, default=2, help="Min nonempty rows (default 2)")
    ap.add_argument("--json-out", default="", help="Optional JSON path")
    args = ap.parse_args()
    res = scan_project(Path(args.project), min_nonempty_rows=args.min_rows)
    text = json.dumps(res, ensure_ascii=False, indent=2)
    if args.json_out:
        Path(args.json_out).write_text(text, encoding="utf-8")
    print(text)
    return 0 if res["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
