#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""补充图号连续性门控（全项目；用户 2026-12-15）。

交付 Figures/pdf 中 Figure S* 必须从 S1 连续（禁止 S1+S3 无 S2）。
用法: python run/pub/check_supp_numbering.py --project <项目根或 summary_results>
退出码: 0=PASS；2=FAIL
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


def collect_s_figs(root: Path) -> list[int]:
    nums: set[int] = set()
    candidates = [
        root / "Figures" / "pdf",
        root / "summary_results" / "Figures" / "pdf",
        root / "绮红老师-交付-自有数据" / "资料02-Figures" / "pdf",
    ]
    # also any *交付*/资料02-Figures/pdf
    for p in root.glob("*交付*/资料02-Figures/pdf"):
        candidates.append(p)
    for d in candidates:
        if not d.is_dir():
            continue
        for f in d.glob("Figure S*.pdf"):
            m = re.match(r"Figure S(\d+)\b", f.name)
            if m:
                nums.add(int(m.group(1)))
    return sorted(nums)


def collect_s_tables(root: Path) -> list[int]:
    nums: set[int] = set()
    candidates = [
        root / "Tables",
        root / "summary_results" / "Tables",
    ]
    for p in root.glob("*交付*/资料03-Tables"):
        candidates.append(p)
    for d in candidates:
        if not d.is_dir():
            continue
        for f in d.glob("Table S*.xlsx"):
            m = re.match(r"Table S(\d+)\b", f.name)
            if m:
                nums.add(int(m.group(1)))
    return sorted(nums)


def gaps(nums: list[int]) -> list[int]:
    if not nums:
        return []
    return [i for i in range(1, max(nums) + 1) if i not in nums]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", required=True)
    args = ap.parse_args()
    root = Path(args.project).expanduser().resolve()
    nums = collect_s_figs(root)
    print(f"Figure S numbers found: {nums or '(none)'}")
    g = gaps(nums)
    if g:
        print(
            f"FAIL: supplementary figure numbering has gaps {g}. "
            "Renumber downward after deletions (e.g. former S3 → S2). P0.",
            file=sys.stderr,
        )
        return 2
    # also flag letter suffixes in S fig names
    bad = []
    for d in [root / "Figures" / "pdf", root / "summary_results" / "Figures" / "pdf"]:
        if not d.is_dir():
            continue
        for f in d.glob("Figure S*.pdf"):
            if re.search(r"Figure S\d+[A-Za-z]", f.name):
                bad.append(f.name)
    if bad:
        print("FAIL: letter-suffix S figures: " + ", ".join(bad), file=sys.stderr)
        return 2
    # Table S continuity (same rule)
    tnums = collect_s_tables(root)
    print(f"Table S numbers found: {tnums or '(none)'}")
    tg = gaps(tnums)
    if tnums and tg:
        print(
            f"FAIL: supplementary table numbering has gaps {tg}. "
            "Renumber downward; no skipped Table S numbers. P0.",
            file=sys.stderr,
        )
        return 2
    print("PASS: supplementary Figure S* and Table S* numbering continuous from S1")
    return 0


if __name__ == "__main__":
    sys.exit(main())
