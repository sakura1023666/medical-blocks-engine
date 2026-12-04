#!/usr/bin/env python3
"""Hard gate: dbpool / ICUAKI delivery P0 checks (prevent recurrence).

Exit 0 = PASS; exit 2 = FAIL with printed checklist.
Call from finalize after Methods/tables are written.

Checks:
  - Methods: hour-5, clip pipeline order, true ICU survivors MAPE, feature Table S9
  - Methods: no 'predicted survivors' / bare package-only software
  - Table S2: title must not imply n_train is per-database
  - Table S9 exists
  - Software versions contain at least one digit version for torch or numpy
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def _read(p: Path) -> str:
    return p.read_text(encoding="utf-8") if p.exists() else ""


def _a1(xlsx: Path) -> str:
    try:
        from openpyxl import load_workbook

        wb = load_workbook(xlsx, data_only=True)
        return str(wb.active["A1"].value or "")
    except Exception:
        return ""


def assert_delivery(pub: Path, *, kind: str = "icuaaki") -> list[str]:
    pub = Path(pub)
    fails: list[str] = []
    md = _read(pub / "Methods_statistical_analysis.md")
    soft = _read(pub / "Methods_software_versions.txt")
    tables = pub / "Tables"

    if not md.strip():
        fails.append("Methods_statistical_analysis.md missing/empty")
    if not soft.strip():
        fails.append("Methods_software_versions.txt missing/empty")

    if "predicted survivors" in md.lower():
        fails.append("Methods still contains 'predicted survivors' (use true ICU survivors)")

    if "hour 5" not in md.lower() and "hour-5" not in md.lower():
        fails.append("Methods missing hour-5 prediction start")

    if "pipeline order" not in md.lower() and "clipped to a priori" in md.lower():
        # allow either full pipeline order or legacy phrase only for non-icuaaki
        if kind == "icuaaki":
            fails.append("Methods missing explicit Pipeline order (physio → q5/q95 → scale clip)")

    if kind == "icuaaki":
        if "true icu survivors" not in md.lower():
            fails.append("Methods missing MAPE among true ICU survivors")
        if "65,449" not in md or "65,346" not in md:
            fails.append("Methods missing DN=1 extract→analytic chain (65,449 → 65,346)")
        if not (tables / "Table S9. Model feature inventory.xlsx").exists():
            fails.append("Table S9. Model feature inventory.xlsx missing")
        if "table s9" not in md.lower():
            fails.append("Methods does not reference Table S9")

    s2 = tables / "Table S2. Model architectures.xlsx"
    if s2.exists():
        a1 = _a1(s2)
        if re.search(r"training on [\d,]+ patients from", a1, flags=re.I) and "per-database" not in a1.lower():
            fails.append(
                "Table S2 title still reads like per-database N "
                "(must say total training N + per-database cap)"
            )
        if "6,087" in a1 and "per database" in a1.lower() and "not 6,087 per" not in a1.lower():
            fails.append("Table S2 title implies 6,087 per database")

    # software: must have a digit version somewhere (not package names only)
    if soft and not re.search(r"\d+\.\d+", soft):
        fails.append("Methods_software_versions.txt has no numeric versions")
    if soft and "torch" in soft.lower() and not re.search(r"torch\s+\d", soft, flags=re.I):
        if "2." not in soft:
            fails.append("torch listed without version number")

    if kind == "icuaaki":
        # CI packs used n_boot=2000; forbid leftover 10,000 footnotes on T3/S2
        for name in (
            "Table 3. Four training strategies.xlsx",
            "Table S2. Model architectures.xlsx",
        ):
            a1_or_fn = _a1(tables / name)
            # scan footnote cells
            try:
                from openpyxl import load_workbook

                wb = load_workbook(tables / name, data_only=True)
                blob = " ".join(
                    str(c.value)
                    for row in wb.active.iter_rows(min_row=1, max_col=1)
                    for c in row
                    if c.value
                )
            except Exception:
                blob = a1_or_fn
            if "10,000" in blob or "10000" in blob:
                fails.append(f"{name} still claims bootstrap 10,000 (ICUAKI CI packs used 2,000)")
        if "## TPC training hyperparameters" not in md and "n_layers" not in md:
            fails.append("Methods missing TPC hyperparameter paragraph (n_layers/kernels/lr/…)")

    return fails


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pub", required=True, type=Path)
    ap.add_argument("--kind", default="icuaaki")
    args = ap.parse_args()
    fails = assert_delivery(args.pub, kind=args.kind)
    if fails:
        print("DBPOOL_PUB_P0_FAIL")
        for f in fails:
            print(" -", f)
        return 2
    print("DBPOOL_PUB_P0_PASS", args.pub)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
