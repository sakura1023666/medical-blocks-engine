#!/usr/bin/env python3
"""Rebuild index summary_results to Jin Index×SOFA delivery set (aligned with polished WPR).

Usage:
  python3 run/sepsis_jin_prognosis/rebuild_jin_summary_delivery.py \
    --project /mnt/g/02block_result/36_sepsis/prediction_41194138 \
    --index HHR

Figures (Jin):
  Fig1 RCS | Fig2 Nomogram | Fig3 SHAP | Fig4 Mediation
  FigS1 Flowchart | FigS2 KM | FigS3 Calibration
Tables (Jin minimal):
  Table1 by quartile | Table2 multi-horizon Cox (Jin wide layout)
  Tables S1–S3 horizon-subgroup Index×SOFA (build via rebuild_jin_tables_s123.R)
"""
from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

import fitz  # PyMuPDF

ENGINE = Path("/mnt/e/01block/01Block-new-Final")


def _find(dirpath: Path, patterns: list[str]) -> Path | None:
    if not dirpath.exists():
        return None
    for pat in patterns:
        hits = sorted(dirpath.glob(pat))
        if hits:
            return hits[0]
    return None


def _stack_pair(
    primary: Path,
    secondary: Path,
    out: Path,
    label_a: str,
    label_b: str,
) -> None:
    """Vertical stack two single-page PDFs with A/B labels."""
    out.parent.mkdir(parents=True, exist_ok=True)
    da, db = fitz.open(primary), fitz.open(secondary)
    pa, pb = da[0], db[0]
    margin, gap, title_h, lab_h = 10.0, 8.0, 0.0, 14.0
    w = max(pa.rect.width, pb.rect.width) + 2 * margin
    h = title_h + lab_h + pa.rect.height + gap + lab_h + pb.rect.height + 2 * margin
    doc = fitz.open()
    page = doc.new_page(width=w, height=h)
    y = margin + title_h
    page.insert_text((margin, y + 10), f"A. {label_a}", fontsize=11, fontname="times-roman")
    y += lab_h
    page.show_pdf_page(
        fitz.Rect(margin, y, margin + pa.rect.width, y + pa.rect.height),
        da,
        0,
    )
    y += pa.rect.height + gap
    page.insert_text((margin, y + 10), f"B. {label_b}", fontsize=11, fontname="times-roman")
    y += lab_h
    page.show_pdf_page(
        fitz.Rect(margin, y, margin + pb.rect.width, y + pb.rect.height),
        db,
        0,
    )
    doc.save(out)
    doc.close()
    da.close()
    db.close()


def _compose_nomogram(root: Path, out: Path, primary_db: str, secondary_db: str) -> None:
    py = ENGINE / "R" / "dual_db_compose_nomogram_horizons.py"
    ep = _find(
        root / primary_db / "step25_logistic_nomogram" / "Figures",
        [
            "Figure. Nomogram for in-hospital, 30-day and 365-day mortality.pdf",
            "*Nomogram for in-hospital*",
        ],
    )
    sp = _find(
        root / secondary_db / "step25_logistic_nomogram" / "Figures",
        [
            "Figure. Nomogram for in-hospital, 30-day and 365-day mortality.pdf",
            "*Nomogram for in-hospital*",
        ],
    )
    if ep is None:
        ep = _find(root / primary_db / "Figures", ["*Nomogram for in-hospital*"])
    if sp is None:
        sp = _find(root / secondary_db / "Figures", ["*Nomogram for in-hospital*"])
    if ep is None or sp is None:
        raise FileNotFoundError(f"Nomogram missing: primary={ep} secondary={sp}")
    if py.exists():
        subprocess.check_call(
            [
                sys.executable,
                str(py),
                "--primary",
                str(ep),
                "--secondary",
                str(sp),
                "--primary-label",
                primary_db,
                "--secondary-label",
                secondary_db,
                "--out",
                str(out),
            ]
        )
    else:
        _stack_pair(ep, sp, out, primary_db, secondary_db)


def _compose_shap(root: Path, out: Path, primary_db: str, secondary_db: str) -> None:
    py = ENGINE / "R" / "compose_jin_shap_fig3_dual_onepage.py"
    ep = _find(
        root / primary_db / "Figures",
        [
            "Figure 3. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf",
            "*SHAP summary and dependence*",
        ],
    )
    if ep is None:
        ep = _find(
            root / primary_db / "step26_shap_glm" / "Figures",
            ["*SHAP summary*", "*SHAP beeswarm*"],
        )
    sp = _find(
        root / secondary_db / "Figures",
        [
            "Figure 3. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf",
            "*SHAP summary and dependence*",
        ],
    )
    if sp is None:
        sp = _find(
            root / secondary_db / "step26_shap_glm" / "Figures",
            ["*SHAP summary*", "*SHAP beeswarm*"],
        )
    if ep is None or sp is None:
        raise FileNotFoundError(f"SHAP missing: primary={ep} secondary={sp}")
    if py.exists():
        # script historically assumes MIMIC/eICU path args; stack fallback is safer for labels
        _stack_pair(ep, sp, out, primary_db, secondary_db)
    else:
        _stack_pair(ep, sp, out, primary_db, secondary_db)


def _write_md(info_dir: Path, stem: str, body: str) -> None:
    info_dir.mkdir(parents=True, exist_ok=True)
    (info_dir / f"{stem}.md").write_text(
        f"# {stem}\n\n{body.strip()}\n", encoding="utf-8"
    )


def _copy_rename(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)


def _curate_tables(root: Path, sr_tables: Path, index: str) -> list[str]:
    """Build Jin-minimal table set; archive the rest into sibling workspace."""
    import openpyxl

    sr_tables.mkdir(parents=True, exist_ok=True)
    kept: list[str] = []

    # Table 1 = baseline by quartile (engine S10)
    for db in ("MIMIC", "eICU"):
        src = _find(
            root / "Tables",
            [
                f"Table S10-{db}. Baseline characteristics by {index} quartile.xlsx",
                f"*{db}*by {index} quartile*",
            ],
        )
        if src is None:
            src = _find(
                root / db / "Tables",
                [f"Table S10-{db}. Baseline characteristics by {index} quartile.xlsx"],
            )
        if src is None:
            print(f"! missing Table1 source for {db}", flush=True)
            continue
        dst = sr_tables / f"Table 1-{db}. Baseline characteristics by {index} quartile.xlsx"
        _copy_rename(src, dst)
        # fix A1 title
        try:
            wb = openpyxl.load_workbook(dst)
            ws = wb.active
            ws.cell(1, 1).value = f"Table 1-{db}. Baseline characteristics by {index} quartile"
            wb.save(dst)
        except Exception as e:
            print(f"! title patch Table1-{db}: {e}", flush=True)
        kept.append(dst.name)

    # Table 2 = multi-horizon Cox
    for db in ("MIMIC", "eICU"):
        src = _find(
            root / db / "Tables",
            ["Table. Multi-horizon Cox Index SOFA Q.xlsx", "*Multi-horizon*"],
        )
        if src is None:
            src = _find(root / "Tables", ["Table. Multi-horizon Cox Index SOFA Q.xlsx"])
            # root file may be combined; prefer db-specific
        if src is None:
            print(f"! missing multi-horizon for {db}", flush=True)
            continue
        # If only root combined exists, still copy per-db from db folder when possible
        db_src = _find(root / db / "Tables", ["Table. Multi-horizon Cox Index SOFA Q.xlsx"])
        use = db_src or src
        dst = (
            sr_tables
            / f"Table 2-{db}. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality.xlsx"
        )
        _copy_rename(use, dst)
        try:
            wb = openpyxl.load_workbook(dst)
            ws = wb.active
            ws.cell(1, 1).value = (
                f"Table 2-{db}. Cox proportional hazard models for in-hospital, "
                "30-day, and 365-day all-cause mortality"
            )
            wb.save(dst)
        except Exception as e:
            print(f"! title patch Table2-{db}: {e}", flush=True)
        kept.append(dst.name)

    # Keep existing Jin S1–S3 if already present in summary or root
    for sn, lab in (
        ("S1", "in-hospital mortality"),
        ("S2", "30-day mortality"),
        ("S3", "365-day mortality"),
    ):
        for db in ("MIMIC", "eICU"):
            bn = f"Table {sn}-{db}. Subgroup analyses of cox proportional hazard models for {lab}.xlsx"
            src = _find(root / "summary_results" / "Tables", [bn]) or _find(
                root / "Tables", [bn]
            )
            if src is not None:
                dst = sr_tables / bn
                if src.resolve() != dst.resolve():
                    _copy_rename(src, dst)
                kept.append(bn)

    return kept


def rebuild(project: Path, index: str, primary_db: str = "MIMIC") -> None:
    root = project / "by_index" / f"【success】{index}"
    if not root.exists():
        raise SystemExit(f"missing {root}")
    secondary_db = "eICU" if primary_db == "MIMIC" else "MIMIC"
    sr = root / "summary_results"
    pdf_dir = sr / "Figures" / "pdf"
    info_dir = sr / "Figures" / "image_information"
    tab_dir = sr / "Tables"
    ws = root / "summary_results_delivery_workspace"
    ws.mkdir(parents=True, exist_ok=True)

    # archive old summary figures/tables
    for sub in ("Figures", "Tables"):
        old = sr / sub
        if old.exists():
            dest = ws / f"{sub}_pre_jin_rebuild"
            if dest.exists():
                shutil.rmtree(dest)
            shutil.move(str(old), str(dest))
    pdf_dir.mkdir(parents=True, exist_ok=True)
    info_dir.mkdir(parents=True, exist_ok=True)
    tab_dir.mkdir(parents=True, exist_ok=True)

    # --- Figures ---
    # Fig1 RCS
    rcs_p = _find(
        root / primary_db / "Figures",
        [f"Figure 1-{primary_db}. RCS of {index} by SOFA*", f"*RCS of {index} by SOFA*"],
    )
    rcs_s = _find(
        root / secondary_db / "Figures",
        [f"Figure 1-{secondary_db}. RCS of {index} by SOFA*", f"*RCS of {index} by SOFA*"],
    )
    # also check root already-combined
    rcs_root = _find(
        root / "Figures",
        [f"Figure 2. RCS of {index} by SOFA*", f"Figure 1. RCS of {index} by SOFA*"],
    ) or _find(
        root / "Figures" / "pdf",
        [f"Figure 2. RCS of {index} by SOFA*", f"Figure 1. RCS of {index} by SOFA*"],
    )
    fig1 = pdf_dir / f"Figure 1. RCS of {index} by SOFA and mortality horizon in Sepsis.pdf"
    if rcs_p and rcs_s:
        _stack_pair(rcs_p, rcs_s, fig1, primary_db, secondary_db)
    elif rcs_root:
        shutil.copy2(rcs_root, fig1)
    else:
        raise FileNotFoundError("Fig1 RCS sources missing")
    _write_md(
        info_dir,
        fig1.stem,
        f"## 图面说明\n\n双库拼图：上 A. {primary_db}、下 B. {secondary_db}。"
        f"每库为 SOFA×院内/30天/365天 RCS（2×3）。\n\n"
        f"## 分析上下文\n\n暴露：{index}。结局：院内/30天/365天全因死亡。"
        f"主库：{primary_db}；次库：{secondary_db}。",
    )
    print("OK", fig1.name, flush=True)

    # Fig2 Nomogram
    fig2 = pdf_dir / "Figure 2. Nomogram for in-hospital, 30-day and 365-day mortality.pdf"
    _compose_nomogram(root, fig2, primary_db, secondary_db)
    _write_md(
        info_dir,
        fig2.stem,
        f"## 图面说明\n\n双库诺模图：上 {primary_db}、下 {secondary_db}；"
        "列对应院内/30天/365天。\n\n"
        f"## 分析上下文\n\n暴露：{index}。主库：{primary_db}。",
    )
    print("OK", fig2.name, flush=True)

    # Fig3 SHAP
    fig3 = (
        pdf_dir
        / "Figure 3. SHAP summary and dependence for in-hospital, 30-day and 365-day mortality.pdf"
    )
    _compose_shap(root, fig3, primary_db, secondary_db)
    _write_md(
        info_dir,
        fig3.stem,
        f"## 图面说明\n\n双库拼图：上 A. {primary_db}、下 B. {secondary_db}。"
        "SHAP summary / dependence（与诺模图特征同源）。\n\n"
        f"## 分析上下文\n\n暴露：{index}。主库：{primary_db}。",
    )
    print("OK", fig3.name, flush=True)

    # Fig4 Mediation
    med_p = _find(
        root / primary_db / "Figures",
        [f"Figure 4-{primary_db}. Mediation*", "*Mediation path*"],
    )
    med_s = _find(
        root / secondary_db / "Figures",
        [f"Figure 4-{secondary_db}. Mediation*", "*Mediation path*"],
    )
    fig4 = pdf_dir / f"Figure 4. Mediation path diagram of {index} and In-hospital all-cause mortality.pdf"
    if med_p and med_s:
        _stack_pair(med_p, med_s, fig4, primary_db, secondary_db)
    elif med_p:
        shutil.copy2(med_p, fig4)
    else:
        raise FileNotFoundError("Fig4 mediation missing")
    _write_md(
        info_dir,
        fig4.stem,
        f"## 图面说明\n\n双库中介路径图：上 A. {primary_db}、下 B. {secondary_db}。\n\n"
        f"## 分析上下文\n\n暴露：{index}。结局：院内全因死亡。主库：{primary_db}。",
    )
    print("OK", fig4.name, flush=True)

    # FigS1 Flowchart
    s1 = pdf_dir / "Figure S1. Inclusion exclusion flowchart.pdf"
    src_s1 = (
        _find(root / "Figures" / "pdf", ["Figure S1. Inclusion exclusion flowchart.pdf"])
        or _find(root / "Figures", ["Figure S1. Inclusion exclusion flowchart.pdf"])
        or _find(root / "Figures" / "pdf", ["Figure 1. Flowchart.pdf", "*Flowchart*"])
        or _find(root / "Figures", ["Figure 1. Flowchart.pdf"])
    )
    if src_s1 is None:
        # build from db S1
        a = _find(root / primary_db / "Figures", ["Figure S1-*.Inclusion*", "*Inclusion exclusion*"])
        b = _find(root / secondary_db / "Figures", ["Figure S1-*.Inclusion*", "*Inclusion exclusion*"])
        if a and b:
            _stack_pair(a, b, s1, primary_db, secondary_db)
        else:
            raise FileNotFoundError("FigS1 flowchart missing")
    else:
        shutil.copy2(src_s1, s1)
    _write_md(
        info_dir,
        s1.stem,
        f"## 图面说明\n\n双库纳排流程图（CONSORT）。\n\n"
        f"## 分析上下文\n\n主库：{primary_db}；次库：{secondary_db}。",
    )
    print("OK", s1.name, flush=True)

    # FigS2 KM
    km_p = _find(
        root / primary_db / "Figures",
        [f"Figure S2-{primary_db}. Kaplan*", "*Kaplan-Meier*Index SOFA*"],
    )
    km_s = _find(
        root / secondary_db / "Figures",
        [f"Figure S2-{secondary_db}. Kaplan*", "*Kaplan-Meier*Index SOFA*"],
    )
    s2 = (
        pdf_dir
        / f"Figure S2. Kaplan-Meier curves of {index} Index SOFA Q and multi-horizon mortality.pdf"
    )
    if km_p and km_s:
        _stack_pair(km_p, km_s, s2, primary_db, secondary_db)
    elif km_p:
        shutil.copy2(km_p, s2)
    else:
        raise FileNotFoundError("FigS2 KM missing")
    _write_md(
        info_dir,
        s2.stem,
        f"## 图面说明\n\n双库 KM：{index}×SOFA 四组。\n\n"
        f"## 分析上下文\n\n主库：{primary_db}；次库：{secondary_db}。",
    )
    print("OK", s2.name, flush=True)

    # FigS3 Calibration
    cal_p = _find(
        root / primary_db / "Figures",
        ["Figure S3. Calibration*", "*Calibration bootstrap*"],
    )
    cal_s = _find(
        root / secondary_db / "Figures",
        ["Figure S3. Calibration*", "*Calibration bootstrap*"],
    )
    s3 = pdf_dir / "Figure S3. Calibration bootstrap in-hospital mortality.pdf"
    if cal_p and cal_s:
        _stack_pair(cal_p, cal_s, s3, primary_db, secondary_db)
    elif cal_p:
        shutil.copy2(cal_p, s3)
    else:
        # fallback nomogram calibration
        cal_p = _find(
            root / primary_db / "step25_logistic_nomogram" / "Figures",
            ["*Calibration*"],
        )
        cal_s = _find(
            root / secondary_db / "step25_logistic_nomogram" / "Figures",
            ["*Calibration*"],
        )
        if cal_p and cal_s:
            _stack_pair(cal_p, cal_s, s3, primary_db, secondary_db)
        else:
            raise FileNotFoundError("FigS3 calibration missing")
    _write_md(
        info_dir,
        s3.stem,
        f"## 图面说明\n\n双库诺模图校准（院内死亡）。\n\n"
        f"## 分析上下文\n\n主库：{primary_db}；次库：{secondary_db}。",
    )
    print("OK", s3.name, flush=True)

    # --- Tables ---
    kept = _curate_tables(root, tab_dir, index)
    print("Tables kept:", kept, flush=True)

    # restore Methods if moved
    for m in ("Methods_statistical_analysis.md", "Methods_software_versions.txt"):
        if not (sr / m).exists():
            cand = ws / "Figures_pre_jin_rebuild"  # wrong
            for base in (ws / "Figures_pre_jin_rebuild", ws / "Tables_pre_jin_rebuild", root):
                pass
            for src_dir in (root, ws):
                p = src_dir / m
                if p.exists():
                    shutil.copy2(p, sr / m)
                    break
            # methods often stay at summary root even if Figures moved
            pre = list(ws.glob(f"**/{m}"))
            # also check archived summary methods under workspace parent leftovers
            if (ws.parent / m).exists() and not (sr / m).exists():
                shutil.copy2(ws.parent / m, sr / m)

    # Methods often still in delivery_workspace from previous prune; search
    for m in ("Methods_statistical_analysis.md", "Methods_software_versions.txt"):
        if (sr / m).exists():
            continue
        hits = list(root.rglob(m))
        hits = [h for h in hits if "delivery_workspace" in str(h) or h.parent == root]
        if not hits:
            hits = list(root.rglob(m))
        if hits:
            shutil.copy2(hits[0], sr / m)
            print("restored", m, "from", hits[0], flush=True)

    print("DONE", sr, flush=True)

    # 引擎级收口：禁下划线/Times scrub + Data/项目信息 + Methods + prune
    fin = ENGINE / "run" / "sepsis_jin_prognosis" / "finalize_jin_index_delivery.R"
    if fin.exists():
        env = dict(**__import__("os").environ)
        env["MEDICAL_BLOCKS_ROOT"] = str(ENGINE)
        subprocess.check_call(
            [
                "Rscript",
                str(fin),
                "--project",
                str(project),
                "--index",
                index,
            ],
            env=env,
        )
        print("finalize_jin_index_delivery OK", flush=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", required=True)
    ap.add_argument("--index", required=True)
    ap.add_argument("--primary-db", default="MIMIC")
    args = ap.parse_args()
    rebuild(Path(args.project), args.index, primary_db=args.primary_db)


if __name__ == "__main__":
    main()
