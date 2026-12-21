#!/usr/bin/env python3
"""Randomly draw one palette from https://color.amfe.space/."""
from __future__ import annotations

import argparse
import json
import random
import re
import urllib.request
from pathlib import Path

from ga_common import derive_theme, dump_json, find_root, load_json, pick_rng


HEX_RE = re.compile(r"#([0-9A-Fa-f]{6})")


def fetch(url: str, timeout: int = 20) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 GraphicalAbstractSkill"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read().decode("utf-8", "replace")


def parse_palette_page(html: str, pid: int) -> dict | None:
    chunk = html
    m = re.search(r"颜色清单([\s\S]{0,8000})导出配色", html)
    if m:
        chunk = m.group(1)
    colors, seen = [], set()
    for h in HEX_RE.findall(chunk):
        c = "#" + h.upper()
        # Skip page chrome common on color.amfe.space
        if c in {"#FAFAF9", "#FFFFFF", "#0B0B0D", "#000000", "#111111"}:
            continue
        if c not in seen:
            seen.add(c)
            colors.append(c)
    title = ""
    hm = re.search(r"<h1[^>]*>(.*?)</h1>", html, re.I | re.S)
    if hm:
        title = re.sub("<[^>]+>", "", hm.group(1)).strip()
    if len(colors) < 3:
        return None
    return {
        "id": pid,
        "url": f"https://color.amfe.space/palette/{pid}",
        "title": title or str(pid),
        "colors": colors,
        "source": "https://color.amfe.space/",
        "live": True,
    }


def load_cache(root: Path) -> list[dict]:
    path = root / "palettes" / "amfe_palettes.json"
    if not path.exists():
        return []
    data = load_json(path)
    return data.get("palettes") or []


def live_ids() -> list[int]:
    xml = fetch("https://color.amfe.space/sitemap.xml")
    return sorted({int(x) for x in re.findall(r"/palette/(\d+)", xml)})


def _hue(hex_color: str) -> float:
    r, g, b = [x / 255.0 for x in __import__("ga_common").hex_to_rgb(hex_color)]
    mx, mn = max(r, g, b), min(r, g, b)
    if mx == mn:
        return 0.0
    d = mx - mn
    if mx == r:
        h = (g - b) / d % 6
    elif mx == g:
        h = (b - r) / d + 2
    else:
        h = (r - g) / d + 4
    return h * 60.0


def choose_palette(root: Path, rng: random.Random, avoid_ids: set[int] | None = None, avoid_teal: bool = False) -> dict:
    avoid_ids = avoid_ids or set()
    cache = load_cache(root)
    ids = []
    live = False
    try:
        ids = live_ids()
        live = True
    except Exception:
        ids = [int(p["id"]) for p in cache]
    ids = [i for i in ids if i not in avoid_ids] or ids
    if not ids:
        raise SystemExit("No palettes available from color.amfe.space or local cache.")
    candidates = ids[:]
    rng.shuffle(candidates)
    last = None
    scored: list[tuple[float, dict]] = []
    for pid in candidates[:36]:
        palette = None
        if live:
            try:
                palette = parse_palette_page(fetch(f"https://color.amfe.space/palette/{pid}"), pid)
            except Exception:
                palette = None
        if palette is None:
            for p in cache:
                if int(p["id"]) == pid:
                    palette = dict(p)
                    palette["live"] = False
                    palette["source"] = "https://color.amfe.space/"
                    break
        if palette is None:
            continue
        from ga_common import saturation as _sat

        # Prefer palettes with at least one punchy journal color (not all pastel gray-blue)
        sat_max = max((_sat(c) for c in palette["colors"]), default=0.0)
        if sat_max < 0.18:
            continue
        palette["theme"] = derive_theme(palette["colors"])
        last = palette
        if avoid_teal:
            header = palette["theme"]["header"]
            hue = _hue(header)
            if 150 <= hue <= 200:
                continue
        scored.append((sat_max, palette))
        if len(scored) >= 8:
            break
    if scored:
        # Random among the punchier half
        scored.sort(key=lambda t: t[0], reverse=True)
        pool = [p for _, p in scored[: max(3, len(scored) // 2)]]
        return rng.choice(pool)
    if last is None and cache:
        last = dict(rng.choice(cache))
        last["live"] = False
        last["source"] = "https://color.amfe.space/"
        last["theme"] = derive_theme(last["colors"])
    if last is None:
        raise SystemExit("Failed to resolve a palette.")
    return last


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=None)
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--out", required=True)
    ap.add_argument("--avoid-teal", action="store_true")
    args = ap.parse_args()
    root = Path(args.root) if args.root else find_root()
    rng, seed = pick_rng(args.seed)
    pal = choose_palette(root, rng, avoid_teal=args.avoid_teal)
    pal["seed"] = seed
    dump_json(Path(args.out), pal)
    print(json.dumps({"id": pal["id"], "title": pal["title"], "colors": pal["colors"], "seed": seed}, ensure_ascii=False))


if __name__ == "__main__":
    main()
