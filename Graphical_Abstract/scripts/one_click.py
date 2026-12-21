#!/usr/bin/env python3
"""One-click graphical abstract: random template + random AMFE palette + vector export."""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

from auto_brief import build_brief
from extract_report import extract_text, guess_title
from ga_common import dump_json, find_root, pick_rng, slugify
from pick_palette import choose_palette
from pick_template import list_templates
from prepare_panels import extract_docx_media, prepare_panels
from render_ga import render


def load_lock(root: Path, slug: str, report_name: str) -> dict | None:
    path = root / "layouts" / "locked_reports.json"
    if not path.exists():
        return None
    data = json.loads(path.read_text(encoding="utf-8"))
    lock = (data.get("locks") or {}).get(slug)
    if not lock:
        return None
    tokens = lock.get("report_tokens") or []
    if tokens and not all(t in report_name or t.lower() in report_name.lower() for t in tokens):
        return None
    return lock


def newest_report(inbox: Path) -> Path | None:
    files = [
        p
        for p in inbox.iterdir()
        if p.suffix.lower() in {".docx", ".pdf", ".md", ".txt"} and p.is_file()
    ]
    if not files:
        return None
    return max(files, key=lambda p: p.stat().st_mtime)


def try_illustrator(pdf: Path, ai: Path, png: Path, tiff: Path) -> str:
    ps1 = Path(__file__).resolve().parent / "illustrator_export.ps1"
    powershell = shutil.which("powershell.exe") or shutil.which("powershell")
    if not powershell or not ps1.exists():
        return "ILLUSTRATOR_SKIPPED_NO_POWERSHELL"
    # Convert WSL paths when needed
    def win(p: Path) -> str:
        s = str(p)
        if s.startswith("/mnt/") and len(s) > 6:
            drive = s[5].upper()
            return drive + ":" + s[6:].replace("/", "\\")
        return s

    cmd = [
        powershell,
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        win(ps1) if str(ps1).startswith("/mnt/") else str(ps1),
        "-PdfPath",
        win(pdf),
        "-AiPath",
        win(ai),
        "-PngPath",
        win(png),
        "-TiffPath",
        win(tiff),
    ]
    try:
        out = subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT, timeout=180)
        return out.strip()
    except Exception as exc:
        return f"ILLUSTRATOR_FAIL {exc}"


def main() -> None:
    ap = argparse.ArgumentParser(description="One-click graphical abstract")
    ap.add_argument("--report", default=None, help="Report path; default = newest file in Inbox/")
    ap.add_argument("--root", default=None)
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--brief", default=None, help="Optional curated brief.json")
    ap.add_argument("--dpi", type=int, default=600)
    ap.add_argument("--skip-illustrator", action="store_true")
    ap.add_argument("--avoid-teal", action="store_true", help="Redraw palette until header is not teal/cyan")
    ap.add_argument(
        "--keep-local",
        action="store_true",
        help="Keep a local Output copy; default delivers to 34 Report path and removes local job",
    )
    ap.add_argument(
        "--no-deliver",
        action="store_true",
        help="Skip sync to /home/ps/Project/Report/Clinical/Graphical_Abstract",
    )
    ap.add_argument(
        "--redraw",
        action="store_true",
        help="Ignore locked template/palette and draw a new pair (new reports always redraw)",
    )
    args = ap.parse_args()

    root = Path(args.root) if args.root else find_root()
    inbox = root / "Inbox"
    inbox.mkdir(exist_ok=True)
    report = Path(args.report) if args.report else newest_report(inbox)
    if report is None or not report.exists():
        raise SystemExit("Put a .docx/.pdf/.md/.txt report in Inbox/ or pass --report.")

    rng, seed = pick_rng(args.seed)
    templates = list_templates(root)
    slug = slugify(report.stem)
    lock = None if args.redraw else load_lock(root, slug, report.name)
    if lock:
        template = dict(lock["template"])
        tpath = root / "Image_Library" / template["file"]
        template["path"] = str(tpath)
        palette = dict(lock["palette"])
        from ga_common import derive_theme

        palette["theme"] = derive_theme(palette["colors"])
    else:
        template = dict(rng.choice(templates))
        palette = choose_palette(root, rng, avoid_teal=args.avoid_teal)

    stamp = datetime.now().strftime("%Y%m%d_%H%M")
    job = root / "Output" / f"{stamp}_{slug}"
    job.mkdir(parents=True, exist_ok=True)

    text = extract_text(report)
    (job / "report_extracted.txt").write_text(text, encoding="utf-8")
    fig_dir = job / "report_figures"
    inbox_figs = root / "Inbox" / "report_figures"
    if report.suffix.lower() == ".docx":
        extract_docx_media(report, fig_dir)
        # Prefer durable Inbox figures when docx media extract is empty/corrupt
        needed = ["image1.png", "image2.png", "image3.png", "image5.png"]
        bad = any(
            (not (fig_dir / n).exists()) or (fig_dir / n).stat().st_size < 64 for n in needed
        )
        if bad and inbox_figs.exists():
            fig_dir = inbox_figs
    elif inbox_figs.exists():
        fig_dir = inbox_figs
    panels = {}
    if fig_dir.exists():
        panels = prepare_panels(fig_dir, job / "panels")
        prepare_panels(fig_dir, inbox_figs / "panels")
    if args.brief:
        brief = json.loads(Path(args.brief).read_text(encoding="utf-8"))
    else:
        curated = root / "scripts" / f"{slug}_brief.json"
        if not curated.exists() and slug == "stroke_nlrp3":
            curated = root / "scripts" / "stroke_brief.json"
        if curated.exists():
            brief = json.loads(curated.read_text(encoding="utf-8"))
        else:
            brief = build_brief(text, report.name)
    if panels:
        brief["panels"] = panels
    dump_json(job / "brief.json", brief)
    dump_json(job / "template.json", {**template, "seed": seed, "n_library": len(templates)})
    dump_json(job / "palette.json", {**palette, "seed": seed})

    svg = job / "graphical_abstract.svg"
    render(brief, template, palette, svg, root=root)

    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from export_formats import pdf_to_rasters, svg_to_pdf, write_ai_compatible

    pdf = job / "graphical_abstract.pdf"
    png = job / "graphical_abstract.png"
    tiff = job / "graphical_abstract.tiff"
    ai = job / "graphical_abstract.ai"
    svg_to_pdf(svg, pdf)
    pdf_to_rasters(pdf, png, tiff, dpi=max(600, args.dpi))
    write_ai_compatible(pdf, ai)

    ai_status = "SKIPPED"
    if not args.skip_illustrator:
        ai_status = try_illustrator(pdf, ai, png, tiff)

    provenance = {
        "report": str(report),
        "title_guess": guess_title(text, report.stem),
        "seed": seed,
        "template": template,
        "palette_id": palette.get("id"),
        "palette_url": palette.get("url"),
        "palette_title": palette.get("title"),
        "dpi": max(600, args.dpi),
        "illustrator": ai_status,
        "outputs": {
            "svg": str(svg),
            "pdf": str(pdf),
            "png": str(png),
            "tiff": str(tiff),
            "ai": str(ai),
        },
        "note": "Internal design draft. Template supplies layout grammar only. Palette from color.amfe.space.",
    }
    dump_json(job / "provenance.json", provenance)

    from qc_ga import run_qc

    qc = run_qc(job)
    provenance["qc"] = {"pass": qc["pass"], "fails": qc["fails"], "warns": qc["warns"]}
    dump_json(job / "provenance.json", provenance)
    if not qc["pass"]:
        print(json.dumps(provenance, ensure_ascii=False, indent=2))
        raise SystemExit("QC FAIL: " + "; ".join(qc["fails"]))

    delivery = None
    if not args.no_deliver:
        try:
            from deliver_to_34 import deliver_job

            delivery = deliver_job(
                job,
                delete_local=not args.keep_local,
                remote_name=slug,
            )
            provenance["delivery"] = delivery
            provenance["outputs"] = {
                k: f"{delivery}/{Path(v).name}" for k, v in provenance["outputs"].items()
            }
        except Exception as exc:
            provenance["delivery_error"] = str(exc)

    print(json.dumps(provenance, ensure_ascii=False, indent=2))
    if delivery:
        print(f"\nDELIVERY: {delivery}")


if __name__ == "__main__":
    main()
