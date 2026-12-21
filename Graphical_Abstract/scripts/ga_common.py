#!/usr/bin/env python3
"""Shared helpers for graphical-abstract one-click generation."""
from __future__ import annotations

import json
import math
import os
import random
import re
import secrets
from pathlib import Path


ROOT_MARKERS = ("Image_Library", "Output")


def find_root(start: Path | None = None) -> Path:
    here = (start or Path(__file__).resolve()).parent
    for p in [here, *here.parents]:
        if all((p / m).exists() for m in ROOT_MARKERS):
            return p
    env = os.environ.get("GRAPHICAL_ABSTRACT_ROOT")
    if env:
        return Path(env)
    raise SystemExit("Cannot locate Graphical_Abstract root (need Image_Library/ and Output/).")


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def dump_json(path: Path, obj) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.strip().lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def rgb_to_hex(rgb: tuple[int, int, int]) -> str:
    return "#{:02X}{:02X}{:02X}".format(*[max(0, min(255, int(x))) for x in rgb])


def rel_luminance(h: str) -> float:
    def f(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = hex_to_rgb(h)
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def mix(h1: str, h2: str, t: float) -> str:
    a = hex_to_rgb(h1)
    b = hex_to_rgb(h2)
    return rgb_to_hex(tuple(a[i] * (1 - t) + b[i] * t for i in range(3)))


def lighten(h: str, t: float = 0.75) -> str:
    return mix(h, "#FFFFFF", t)


def darken(h: str, t: float = 0.35) -> str:
    return mix(h, "#000000", t)


def saturation(h: str) -> float:
    r, g, b = [x / 255.0 for x in hex_to_rgb(h)]
    mx, mn = max(r, g, b), min(r, g, b)
    if mx == 0:
        return 0.0
    return (mx - mn) / mx


def contrast_ratio(h1: str, h2: str) -> float:
    l1, l2 = rel_luminance(h1), rel_luminance(h2)
    lighter, darker = max(l1, l2), min(l1, l2)
    return (lighter + 0.05) / (darker + 0.05)


def derive_theme(colors: list[str]) -> dict:
    """Map AMFE palette hexes to GA chrome — keep journal colors, drop near-white/black."""
    cols = [c if c.startswith("#") else f"#{c}" for c in colors]
    cols = [c.upper() for c in cols]
    # Drop page chrome (#FAFAF9 / near-black) that pollutes journal palettes
    usable = [c for c in cols if 0.08 < rel_luminance(c) < 0.82] or [
        c for c in cols if 0.04 < rel_luminance(c) < 0.92
    ] or cols
    darkest = min(usable, key=rel_luminance)
    lightest = max(cols, key=rel_luminance)
    accent = max(usable, key=lambda c: (saturation(c), -rel_luminance(c)))
    ranked = sorted(usable, key=rel_luminance)
    mid = ranked[len(ranked) // 2]
    # Prefer the darkest journal color as header (not over-darkened gray)
    header = darkest
    if contrast_ratio(header, "#FFFFFF") < 4.5:
        header = darken(header, 0.25)
    # Band = soft tint of accent/mid so page feel matches AMFE swatches
    band = lighten(accent if saturation(accent) > 0.25 else mid, 0.82)
    if rel_luminance(band) < 0.78:
        band = lighten(band, 0.25)
    panel = "#FFFFFF"
    chip_a = lighten(accent, 0.82)
    chip_b = lighten(mid, 0.78)
    muted = darken(mid, 0.35) if rel_luminance(mid) > 0.35 else "#5B6570"
    series = []
    for c in usable:
        if c not in series:
            series.append(c)
    if len(series) < 4:
        for c in [accent, mid, darken(accent, 0.15), lighten(accent, 0.2)]:
            if c not in series:
                series.append(c)
    return {
        "colors": cols,
        "swatches": usable[:6],
        "header": header,
        "band": band,
        "panel": panel,
        "ink": "#1F2933",
        "muted": muted if contrast_ratio(muted, "#FFFFFF") > 3 else "#5B6570",
        "accent": accent,
        "mid": mid,
        "chip_a": chip_a,
        "chip_b": chip_b,
        "series": series[:8],
        "rule": lighten(header, 0.62),
        "lightest": lightest,
    }


def pick_rng(seed: int | None = None) -> tuple[random.Random, int]:
    if seed is None:
        seed = secrets.randbits(32)
    return random.Random(seed), seed


def slugify(text: str, maxlen: int = 24) -> str:
    """Short ASCII job folder slug for Output/ (avoid long Chinese report titles)."""
    raw = (text or "").strip()
    low = raw.lower()
    # Chinese / English disease tokens → short English tags
    cmap = [
        ("stroke", ("stroke", "卒中", "中风")),
        ("nlrp3", ("nlrp3", "NLRP3")),
        ("nhanes", ("nhanes", "NHANES")),
        ("aki", ("aki", "急性肾损伤")),
        ("sepsis", ("sepsis", "脓毒症")),
        ("copd", ("copd", "慢阻肺")),
        ("pfas", ("pfas", "PFAS")),
        ("wqs", ("wqs", "WQS")),
    ]
    keys = []
    for tag, alts in cmap:
        if any(a.lower() in low or a in raw for a in alts):
            keys.append(tag)
    if keys:
        base = "_".join(dict.fromkeys(keys))
    else:
        base = re.sub(r"[^A-Za-z0-9\-]+", "_", raw)
        base = re.sub(r"_+", "_", base).strip("_").lower() or "ga"
    return (base or "ga")[:maxlen]


def xml_escape(s: str) -> str:
    return (
        str(s)
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )


def wrap_text(text: str, width: int) -> list[str]:
    text = re.sub(r"\s+", " ", str(text)).strip()
    if not text:
        return []
    if len(text) <= width:
        return [text]
    words = text.split(" ")
    if len(words) == 1:
        return [text[i : i + width] for i in range(0, len(text), width)]
    lines, cur = [], ""
    for w in words:
        trial = w if not cur else cur + " " + w
        if len(trial) <= width:
            cur = trial
        else:
            if cur:
                lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines
