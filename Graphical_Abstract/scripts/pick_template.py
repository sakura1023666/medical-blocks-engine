#!/usr/bin/env python3
"""Randomly draw one graphical-abstract template from Image_Library."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from ga_common import dump_json, find_root, load_json, pick_rng

IMAGE_EXT = {".png", ".jpg", ".jpeg", ".webp", ".tif", ".tiff"}


def list_templates(root: Path) -> list[dict]:
    lib = root / "Image_Library"
    catalog = {}
    cat_path = root / "layouts" / "catalog.json"
    if cat_path.exists():
        for row in load_json(cat_path).get("templates", []):
            catalog[row["file"]] = row
    items = []
    for p in sorted(lib.iterdir()):
        if p.suffix.lower() not in IMAGE_EXT:
            continue
        meta = catalog.get(p.name, {})
        items.append(
            {
                "file": p.name,
                "path": str(p),
                "family": meta.get("family") or infer_family(p),
                "aspect": meta.get("aspect") or "landscape",
            }
        )
    return items


def infer_family(path: Path) -> str:
    try:
        from PIL import Image

        w, h = Image.open(path).size
        ratio = w / max(h, 1)
    except Exception:
        return "three_column_bmr"
    if ratio < 0.95:
        return "stacked_pipeline"
    if ratio > 2.2:
        return "linear_flow"
    if ratio > 1.55:
        return "three_column_bmr"
    return "four_quadrant"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", default=None)
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    root = Path(args.root) if args.root else find_root()
    items = list_templates(root)
    if not items:
        raise SystemExit("Image_Library has no template images.")
    rng, seed = pick_rng(args.seed)
    chosen = dict(rng.choice(items))
    chosen["seed"] = seed
    chosen["n_library"] = len(items)
    dump_json(Path(args.out), chosen)
    print(json.dumps(chosen, ensure_ascii=False))


if __name__ == "__main__":
    main()
