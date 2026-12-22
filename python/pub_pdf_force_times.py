#!/usr/bin/env python3
"""Rewrite non-serif PDF text to Times New Roman (delivery figures).

Skips Figure 1 flowcharts (often laid out in Illustrator; do not reflow).
Vector drawings are kept. Text spans are redacted and rewritten in Times
New Roman at the original size, shrunk only if the string would exceed the box.
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

# Skip layout-fragile figures: subgroup forests, boxplots, ROC,
# LASSO paths/heatmaps, calibration panels.
# White-cover rewrite can wipe forest CI glyphs. Flowcharts are rewritten
# when Times New Roman is requested, because their labels are horizontal
# and sit inside padded boxes (AHF 2026-12 visual check).
SKIP_RE = re.compile(
    r"Subgroup(\s*Forest)?|Subgroup\s*analyses|"
    r"Boxplot|ROC(\s*curve)?|path\s*diagram|Mediation\s*path|"
    r"LASSO|calibration|SHAP",
    re.I,
)
# Windows cairo often embeds Arial on ML ROC/DCA/LASSO/SHAP/calib even when
# theme requests Times. These are safer to force-rewrite than Fig1 / forests.
ML_PERF_RE = re.compile(
    r"ROC(\s*and\s*DCA)?|LASSO|calibration|SHAP|ML performance",
    re.I,
)
HARD_SKIP_RE = re.compile(
    r"Subgroup(\s*Forest)?|Subgroup\s*analyses|"
    r"Boxplot|path\s*diagram|Mediation\s*path",
    re.I,
)
# Only Times New Roman counts as already compliant. Liberation/DejaVu are
# Linux fallbacks and must be rewritten when the Times file is present.
ALREADY = re.compile(
    r"TimesNewRoman|Times New Roman|TimesNewRomanPS",
    re.I,
)


def _should_skip(path: Path) -> bool:
    return bool(SKIP_RE.search(path.name))


def force_times(
    path: Path,
    *,
    include_skipped: bool = False,
    ml_perf_times: bool = False,
) -> int:
    import fitz

    if HARD_SKIP_RE.search(path.name) and not include_skipped:
        print(f"skip-fragile {path.name}")
        return 0
    if (not include_skipped) and _should_skip(path):
        if ml_perf_times and ML_PERF_RE.search(path.name):
            pass  # allow ROC/LASSO/SHAP/calib Times rewrite
        else:
            print(f"skip-fig1 {path.name}")
            return 0
    doc = fitz.open(path)
    n = 0
    fontfile = None
    for cand in (
        "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf",
    ):
        if Path(cand).is_file():
            fontfile = cand
            break
    # fc-list name "Times New Roman" may live elsewhere
    if fontfile is None:
        import subprocess

        try:
            out = subprocess.check_output(
                ["fc-list", "Times New Roman", "file"], text=True
            )
            for line in out.splitlines():
                fp = line.split(":", 1)[0].strip()
                if fp.lower().endswith((".ttf", ".otf")) and Path(fp).is_file():
                    fontfile = fp
                    break
        except Exception:
            fontfile = None
    if not fontfile:
        print(f"SKIP {path.name}: Times New Roman font file not found", file=sys.stderr)
        doc.close()
        return 0

    boldfile = None
    for cand in (
        "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman_Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf",
    ):
        if Path(cand).is_file():
            boldfile = cand
            break
    tfont = fitz.Font(fontfile=fontfile)
    tfont_bold = fitz.Font(fontfile=boldfile) if boldfile else tfont
    for page in doc:
        spans = []
        d = page.get_text("dict")
        for block in d.get("blocks", []):
            if block.get("type") != 0:
                continue
            for line in block.get("lines", []):
                direction = line.get("dir") or (1.0, 0.0)
                for s in line.get("spans", []):
                    font = s.get("font") or ""
                    text_raw = s.get("text") or ""
                    if not text_raw:
                        continue
                    if ALREADY.search(font) and "_" not in text_raw:
                        continue
                    s = dict(s)
                    s["text"] = text_raw.replace("_", " ")
                    s["dir"] = direction
                    spans.append(s)
        if not spans:
            continue
        # Delete old glyphs without a fill. A white redaction fill is drawn
        # with a 1 pt stroke that crosses the rewritten text and fails audit.
        for s in spans:
            page.add_redact_annot(
                fitz.Rect(s["bbox"]), fill=None, cross_out=False
            )
        page.apply_redactions(images=0, graphics=0)
        for s in spans:
            rect = fitz.Rect(s["bbox"])
            text = s.get("text") or ""
            size = float(s.get("size") or 8)
            color = s.get("color") or 0
            if isinstance(color, int):
                rgb = (
                    ((color >> 16) & 255) / 255,
                    ((color >> 8) & 255) / 255,
                    (color & 255) / 255,
                )
            else:
                rgb = (0, 0, 0)
            fontname_src = str(s.get("font") or "")
            use_bold = bool(re.search(r"Bold|bold", fontname_src))
            use_file = boldfile if use_bold and boldfile else fontfile
            use_font = tfont_bold if use_bold else tfont
            dx, dy = s.get("dir") or (1.0, 0.0)
            vertical = abs(float(dy)) > abs(float(dx))
            span_len = rect.height if vertical else rect.width
            tw = use_font.text_length(text, fontsize=size)
            if tw > span_len and tw > 0 and span_len > 1:
                size = max(5.0, size * (span_len / tw) * 0.98)
            src_origin = s.get("origin")
            if vertical:
                # dir (0, -1): baseline runs upward; origin is the lower end.
                rotate = 90 if float(dy) < 0 else 270
                if src_origin:
                    origin = (float(src_origin[0]), float(src_origin[1]))
                else:
                    origin = (rect.x1 - 0.4, rect.y1) if rotate == 90 else (rect.x0 + 0.4, rect.y0)
                face = "TNRB90" if use_bold else "TNR90"
            else:
                rotate = 0 if float(dx) >= 0 else 180
                if src_origin:
                    origin = (float(src_origin[0]), float(src_origin[1]))
                else:
                    origin = (rect.x0, rect.y1 - 0.5)
                face = "TNRB" if use_bold else "TNR"
            page.insert_font(fontname=face, fontfile=use_file)
            page.insert_text(
                origin,
                text,
                fontname=face,
                fontfile=use_file,
                fontsize=size,
                color=rgb,
                rotate=rotate,
            )
            n += 1
    if n:
        import os
        import tempfile

        fd, tmp_s = tempfile.mkstemp(suffix=".times.pdf")
        os.close(fd)
        tmp = Path(tmp_s)
        try:
            doc.save(tmp, garbage=4, deflate=True)
        finally:
            try:
                doc.close()
            except Exception:
                pass
        try:
            tmp.replace(path)
        except OSError:
            # Cross-device (e.g. /tmp → /mnt/g): copy then unlink
            import shutil

            shutil.copy2(tmp, path)
        try:
            tmp.unlink(missing_ok=True)
        except Exception:
            pass
        print(f"times {path.name}: {n} spans")
    else:
        doc.close()
        print(f"ok {path.name}: 0")
    return n


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--dir", default=None)
    ap.add_argument(
        "--include-skipped",
        action="store_true",
        help="Also rewrite Figure 1 / ROC / Subgroup forests to Times New Roman",
    )
    ap.add_argument(
        "--ml-perf-times",
        action="store_true",
        help="Also rewrite ML ROC/DCA, LASSO, SHAP, calibration (not Fig1/forest)",
    )
    args = ap.parse_args()
    files: list[Path] = []
    if args.dir:
        files.extend(sorted(Path(args.dir).glob("*.pdf")))
    files.extend(Path(p) for p in args.paths)
    if not files:
        print("no pdf", file=sys.stderr)
        return 1
    total = 0
    for f in files:
        if f.is_file():
            total += force_times(
                f,
                include_skipped=bool(args.include_skipped),
                ml_perf_times=bool(args.ml_perf_times),
            )
    print(f"TOTAL_SPANS\t{total}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
