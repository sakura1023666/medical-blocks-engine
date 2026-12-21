#!/usr/bin/env python3
"""Regression: scrub must not eat 0 inside American thousands groups (14,030 → 14,30)."""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from pub_xlsx_scrub_display import scrub_integer_dot_zero  # noqa: E402


def test_thousands_group_leading_zero_preserved() -> None:
    cases = {
        "14,030.00 (42.16%)": "14,030 (42.2%)",
        "2,027.00 (57.86%)": "2,027 (57.9%)",
        "17,069.00 (54.94%)": "17,069 (54.9%)",
        "10,037.00 (27.30%)": "10,037 (27.3%)",
        "15,878.00 (50.17%)": "15,878 (50.2%)",
        "11879.0 (58.1%)": "11,879 (58.1%)",
        "2812 (39.1)": "2,812 (39.1)",
        "1704 (23.7)": "1,704 (23.7)",
    }
    for inp, expect in cases.items():
        out = scrub_integer_dot_zero(inp)
        assert out == expect, (inp, out, expect)
        assert not any(
            bad in out for bad in ("14,30 ", "2,27 ", "17,69 ", "10,37 ")
        ), out


if __name__ == "__main__":
    test_thousands_group_leading_zero_preserved()
    print("ok")
