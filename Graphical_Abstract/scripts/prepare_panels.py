#!/usr/bin/env python3
"""Crop report figures into graphical-abstract panels.

Stroke-report crops are keyed to the extracted docx media names. Other reports
fall back to whole figures until an agent writes a panel map.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image
import numpy as np


# Boxes tuned against visual QA: full panel + labels, no neighbor bleed.
# image3 = Figure 2: A WQS | B mixture overall | C indiv | D interactions | E BKMR PIP | F QGC
# Third value: trim_white; fourth: white margin (px) after crop.
# Spec: (file, box, trim_white, margin_px, center_on_square)
STROKE_CROPS = {
    # Figure 1 — full flowchart; do NOT centroid-center (avoids black-edge artifacts)
    "flowchart": ("image1.png", (4, 4, 987, 691), False, 10, False),
    # image2: B exposure correlations | C Boruta
    "corr": ("image2.png", (530, 8, 1055, 520), False, 10, False),
    "boruta": ("image2.png", (12, 555, 1050, 1052), False, 10, False),
    # image3 — A only; stop before panel B "Mean difference" axis (~460)
    "wqs": ("image3.png", (2, 0, 458, 318), False, 16, False),
    "mixture": ("image3.png", (536, 0, 1055, 320), False, 20, False),
    "interactions": ("image3.png", (560, 335, 1052, 645), False, 14, False),
    "bkmr": ("image3.png", (4, 648, 530, 1055), False, 14, False),
    "qgc": ("image3.png", (528, 648, 1055, 1055), False, 14, False),
    # image4 F: full PPI cell (left of Upset G). Post: wipe GeneRatio, ink-trim, shrink+square pad
    "ppi": ("image4.png", (10, 2100, 1760, 3188), False, 72, False),
    "volcano": ("image5.png", (2400, 40, 4770, 1820), False, 16, False),
    "venn": ("image5.png", (40, 2050, 2420, 3880), False, 28, False),
    "nlrp3": ("image5.png", (2480, 4200, 4760, 5720), False, 24, False),
    # image7 Panel D only — keep label tails in the D/E gap; stop before E bars (~1100)
    "umap": ("image7.png", (8, 1488, 820, 2324), False, 24, False),
    # image8 Panel A — Nlrp3 feature UMAP; stop before panel B
    "nlrp3_umap": ("image8.png", (0, 8, 1048, 948), False, 18, False),
}


def trim_white(im: Image.Image, thr: int = 250, pad: int = 18) -> Image.Image:
    arr = np.asarray(im.convert("RGB"))
    mask = (arr < thr).any(axis=2)
    if not mask.any():
        return im
    ys, xs = np.where(mask)
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(im.width, int(xs.max()) + pad + 1)
    y1 = min(im.height, int(ys.max()) + pad + 1)
    return im.crop((x0, y0, x1, y1))


def add_margin(im: Image.Image, margin: int = 16) -> Image.Image:
    if margin <= 0:
        return im
    out = Image.new("RGB", (im.width + 2 * margin, im.height + 2 * margin), (255, 255, 255))
    out.paste(im, (margin, margin))
    return out


def ink_bbox(im: Image.Image, thr: float = 235.0, pad: int = 6) -> tuple[int, int, int, int]:
    arr = np.asarray(im.convert("RGB"))
    mask = arr.mean(axis=2) < float(thr)
    if not mask.any():
        return 0, 0, im.width, im.height
    ys, xs = np.where(mask)
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(im.width, int(xs.max()) + pad + 1)
    y1 = min(im.height, int(ys.max()) + pad + 1)
    return x0, y0, x1, y1


def shrink_center_pad(
    im: Image.Image,
    scale: float = 0.88,
    pad: int = 48,
    *,
    square: bool = False,
) -> Image.Image:
    """Scale content down and center on a larger white canvas so edge nodes are not clipped."""
    scale = max(0.5, min(1.0, float(scale)))
    nw = max(1, int(im.width * scale))
    nh = max(1, int(im.height * scale))
    small = im.resize((nw, nh), Image.Resampling.LANCZOS)
    if square:
        side = max(nw, nh) + 2 * pad
        cw = ch = side
    else:
        cw, ch = nw + 2 * pad, nh + 2 * pad
    out = Image.new("RGB", (cw, ch), (255, 255, 255))
    out.paste(small, ((cw - nw) // 2, (ch - nh) // 2))
    return out


def strip_black_edges(im: Image.Image, thr: int = 35, max_strip: int = 40) -> Image.Image:
    """Remove solid black bars left by neighboring panel frames."""
    arr = np.asarray(im.convert("RGB"))
    h, w = arr.shape[:2]
    y0, y1, x0, x1 = 0, h, 0, w

    def row_black(y: int) -> bool:
        return float(arr[y].mean()) < thr

    def col_black(x: int) -> bool:
        return float(arr[:, x].mean()) < thr

    while y0 < h - 1 and y0 < max_strip and row_black(y0):
        y0 += 1
    while y1 > y0 + 1 and (h - y1) < max_strip and row_black(y1 - 1):
        y1 -= 1
    while x0 < w - 1 and x0 < max_strip and col_black(x0):
        x0 += 1
    while x1 > x0 + 1 and (w - x1) < max_strip and col_black(x1 - 1):
        x1 -= 1
    if (x0, y0, x1, y1) != (0, 0, w, h):
        return im.crop((x0, y0, x1, y1))
    return im


def center_on_square(im: Image.Image, pad: int = 20, thr: int = 248, ink_thr: int = 195) -> Image.Image:
    """Square-crop around dark-ink centroid so left-heavy PPI sits in the middle."""
    im = strip_black_edges(im)
    arr = np.asarray(im.convert("RGB"))
    mask = arr.mean(axis=2) < float(ink_thr)
    if mask.any():
        ys, xs = np.where(mask)
        cy, cx = float(ys.mean()), float(xs.mean())
        rad = float(np.percentile(np.sqrt((ys - cy) ** 2 + (xs - cx) ** 2), 96)) + 24
        side0 = int(max(rad * 2, 200))
        x0 = int(max(0, min(im.width - side0, cx - side0 / 2)))
        y0 = int(max(0, min(im.height - side0, cy - side0 / 2)))
        # If image shorter than side0, fall back to full width/height centered
        side0 = min(side0, im.width, im.height)
        x0 = int(max(0, min(im.width - side0, cx - side0 / 2)))
        y0 = int(max(0, min(im.height - side0, cy - side0 / 2)))
        core = im.crop((x0, y0, x0 + side0, y0 + side0))
    else:
        core = trim_white(im, thr=thr, pad=8)
    core = strip_black_edges(core)
    side = max(core.width, core.height) + 2 * max(16, pad)
    out = Image.new("RGB", (side, side), (255, 255, 255))
    out.paste(core, ((side - core.width) // 2, (side - core.height) // 2))
    return out


def extract_docx_media(docx: Path, dest: Path) -> list[Path]:
    import zipfile

    dest.mkdir(parents=True, exist_ok=True)
    written = []
    with zipfile.ZipFile(docx) as z:
        media = [n for n in z.namelist() if n.startswith("word/media/")]
        media.sort()
        for i, name in enumerate(media, start=1):
            suf = Path(name).suffix.lower() or ".png"
            out = dest / f"image{i}{suf}"
            out.write_bytes(z.read(name))
            written.append(out)
    return written


def prepare_stroke_panels(fig_dir: Path, out_dir: Path) -> dict:
    out_dir.mkdir(parents=True, exist_ok=True)
    panels = {}
    for key, spec in STROKE_CROPS.items():
        fname, box, do_trim = spec[0], spec[1], spec[2]
        margin = int(spec[3]) if len(spec) > 3 else 12
        do_center = bool(spec[4]) if len(spec) > 4 else False
        src = fig_dir / fname
        if not src.exists() or src.stat().st_size < 64:
            continue
        try:
            im = Image.open(src).convert("RGB")
        except Exception:
            continue
        # Clamp box to image bounds
        x0, y0, x1, y1 = box
        x0 = max(0, min(x0, im.width - 1))
        y0 = max(0, min(y0, im.height - 1))
        x1 = max(x0 + 1, min(x1, im.width))
        y1 = max(y0 + 1, min(y1, im.height))
        crop = im.crop((x0, y0, x1, y1))
        if key == "ppi":
            from PIL import ImageDraw

            draw = ImageDraw.Draw(crop)
            # Wipe GeneRatio axis bleed from panel above + panel letter F corner
            draw.rectangle([0, 0, crop.width, 72], fill=(255, 255, 255))
            draw.rectangle([0, 0, 48, 120], fill=(255, 255, 255))
            bx0, by0, bx1, by1 = ink_bbox(crop, thr=232, pad=10)
            crop = crop.crop((bx0, by0, bx1, by1))
            # Source F already hugs its frame; shrink + square pad so GA thumb shows full ring
            crop = shrink_center_pad(crop, scale=0.78, pad=max(64, margin), square=True)
        elif key in {"umap", "nlrp3_umap"}:
            # Panel-only crops. Tight ink + modest margin so labels are not clipped.
            bx0, by0, bx1, by1 = ink_bbox(crop, thr=248, pad=8)
            crop = crop.crop((bx0, by0, bx1, by1))
            crop = add_margin(crop, margin)
        elif do_trim:
            crop = trim_white(crop)
            if do_center:
                crop = center_on_square(crop, pad=max(12, margin))
            else:
                crop = add_margin(crop, margin)
        elif do_center:
            crop = center_on_square(crop, pad=max(12, margin))
        else:
            crop = add_margin(crop, margin)
        dest = out_dir / f"{key}.png"
        crop.save(dest, dpi=(300, 300))
        panels[key] = str(dest)
    return panels


def prepare_panels(fig_dir: Path, out_dir: Path) -> dict:
    needed = ["image2.png", "image3.png", "image4.png", "image5.png", "image7.png"]
    if all((fig_dir / n).exists() for n in needed):
        return prepare_stroke_panels(fig_dir, out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    panels = {}
    for p in sorted(fig_dir.glob("image*.*")):
        if p.suffix.lower() not in {".png", ".jpg", ".jpeg", ".tif", ".tiff", ".webp"}:
            continue
        dest = out_dir / p.name
        Image.open(p).convert("RGB").save(dest)
        panels[p.stem] = str(dest)
    return panels


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--figures", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--docx", default=None)
    args = ap.parse_args()
    fig_dir = Path(args.figures)
    if args.docx:
        extract_docx_media(Path(args.docx), fig_dir)
    panels = prepare_panels(fig_dir, Path(args.out))
    print(json.dumps(panels, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
