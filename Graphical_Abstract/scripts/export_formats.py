#!/usr/bin/env python3
"""Export SVG to editable PDF plus PNG/TIFF at >=600 dpi."""
from __future__ import annotations

import argparse
import shutil
import subprocess
from pathlib import Path

from PIL import Image


def svg_to_pdf(svg: Path, pdf: Path) -> None:
    pdf.parent.mkdir(parents=True, exist_ok=True)
    try:
        import cairosvg

        cairosvg.svg2pdf(url=str(svg), write_to=str(pdf))
        return
    except Exception:
        pass
    inkscape = shutil.which("inkscape")
    if inkscape:
        subprocess.check_call([inkscape, str(svg), "--export-filename", str(pdf)])
        return
    raise SystemExit("Need cairosvg or inkscape to write vector PDF.")


def pdf_to_rasters(pdf: Path, png: Path, tiff: Path, dpi: int = 600) -> None:
    pdftoppm = shutil.which("pdftoppm")
    if pdftoppm:
        tmp_prefix = png.with_suffix("")
        subprocess.check_call([pdftoppm, "-png", "-r", str(dpi), "-singlefile", str(pdf), str(tmp_prefix)])
        produced = Path(str(tmp_prefix) + ".png")
        if produced != png and produced.exists():
            produced.replace(png)
    else:
        import cairosvg

        cairosvg.svg2png(url=str(pdf.with_suffix(".svg")), write_to=str(png), dpi=dpi)
    im = Image.open(png).convert("RGB")
    im.save(png, dpi=(dpi, dpi))
    im.save(tiff, dpi=(dpi, dpi), compression="tiff_lzw")
    # verify
    with Image.open(png) as chk:
        got = chk.info.get("dpi") or (0, 0)
        if min(got) < 599:
            raise SystemExit(f"PNG DPI too low: {got}")
    with Image.open(tiff) as chk:
        got = chk.info.get("dpi") or (0, 0)
        if min(got) < 599:
            raise SystemExit(f"TIFF DPI too low: {got}")


def write_ai_compatible(pdf: Path, ai_path: Path) -> None:
    """Write a PDF-compatible Illustrator file. Native .ai is produced later if Illustrator is available."""
    shutil.copyfile(pdf, ai_path)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--svg", required=True)
    ap.add_argument("--outdir", required=True)
    ap.add_argument("--stem", default="graphical_abstract")
    ap.add_argument("--dpi", type=int, default=600)
    args = ap.parse_args()
    if args.dpi < 600:
        raise SystemExit("DPI must be >= 600")
    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    svg = Path(args.svg)
    stem = args.stem
    pdf = outdir / f"{stem}.pdf"
    png = outdir / f"{stem}.png"
    tiff = outdir / f"{stem}.tiff"
    ai = outdir / f"{stem}.ai"
    svg_out = outdir / f"{stem}.svg"
    if svg.resolve() != svg_out.resolve():
        shutil.copyfile(svg, svg_out)
    svg_to_pdf(svg_out, pdf)
    pdf_to_rasters(pdf, png, tiff, dpi=args.dpi)
    write_ai_compatible(pdf, ai)
    print(f"PDF {pdf}")
    print(f"PNG {png}")
    print(f"TIFF {tiff}")
    print(f"AI  {ai}")


if __name__ == "__main__":
    main()
