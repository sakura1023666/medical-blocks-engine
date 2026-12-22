#!/usr/bin/env python3
"""Lai 2-digit scrub must drop trailing-zero pads and keep genuine extra decimals."""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
import pub_xlsx_scrub_display as scrub  # noqa: E402


def test_lai_two_digit_unpads_and_keeps_extra() -> None:
    scrub.EST_DIGITS = 2
    assert scrub._scrub_effect_patterns("1.380(1.140-1.680)") == "1.38(1.14-1.68)"
    assert scrub._scrub_effect_patterns("0.970(0.740-1.270)") == "0.97(0.74-1.27)"
    assert scrub._scrub_effect_patterns("0.97873(0.95795-0.99997)") == "0.97873(0.95795-0.99997)"
    assert scrub._scrub_effect_patterns("1.00008(1.00005-1.00011)") == "1.00008(1.00005-1.00011)"
    # genuine 3rd decimal is not a pad
    assert scrub._scrub_effect_patterns("1.001(1.000-1.002)") == "1.001(1.000-1.002)"


def test_default_three_digit_still_pads() -> None:
    scrub.EST_DIGITS = 3
    assert scrub._scrub_effect_patterns("1.38(1.14-1.68)") == "1.380(1.140-1.680)"


if __name__ == "__main__":
    test_lai_two_digit_unpads_and_keeps_extra()
    test_default_three_digit_still_pads()
    print("ok")
