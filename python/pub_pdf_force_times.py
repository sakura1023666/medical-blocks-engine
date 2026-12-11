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

# Skip layout-fragile figures: flowchart, subgroup forests, boxplots, ROC,
# LASSO paths/heatmaps, calibration panels.
# force_times redact/rewrite can wipe forest CI glyphs, punch white holes in
# flowchart boxes, and crush y-axis titles to ~2–3 pt (OAScore 2026-12;
# CRC ml_40395549 2026-12). Prefer source fonts / R re-render for these.
SKIP_RE = re.compile(
    r"^Figure\s+1\b|Subgroup(\s*Forest)?|Subgroup\s*analyses|"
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
    r"^Figure\s+1\b|Subgroup(\s*Forest)?|Subgroup\s*analyses|"
    r"Boxplot|path\s*diagram|Mediation\s*path",
    re.I,
)
ALREADY = re.compile(
    r"TimesNewRoman|Times New Roman|LiberationSerif|NimbusRom|DejaVuSerif|NimbusRoman",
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

    tfont = fitz.Font(fontfile=fontfile)
    for page in doc:
        spans = []
        d = page.get_text("dict")
        for block in d.get("blocks", []):
            if block.get("type") != 0:
                continue
            for line in block.get("lines", []):
                for s in line.get("spans", []):
                    font = s.get("font") or ""
                    text_raw = s.get("text") or ""
                    if not text_raw:
                        continue
                    if ALREADY.search(font) and "_" not in text_raw:
                        continue
                    s = dict(s)
                    s["text"] = text_raw.replace("_", " ")
                    spans.append(s)
        if not spans:
            continue
        for s in spans:
            page.add_redact_annot(fitz.Rect(s["bbox"]), fill=(1, 1, 1))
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
            # shrink to fit the original box, but never below readable floor
            tw = tfont.text_length(text, fontsize=size)
            if tw > rect.width and tw > 0 and rect.width > 1:
                size = max(8.0, size * (rect.width / tw) * 0.98)
            page.insert_font(fontname="TNR", fontfile=fontfile)
            page.insert_text(
                (rect.x0, rect.y1 - 0.5),
                text,
                fontname="TNR",
                fontfile=fontfile,
                fontsize=size,
                color=rgb,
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
