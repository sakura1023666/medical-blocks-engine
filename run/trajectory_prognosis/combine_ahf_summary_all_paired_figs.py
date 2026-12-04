#!/usr/bin/env python3
"""AHF summary_all：把 Sodium / eGFR 内容一致的图左右拼成 A|B，并顺延重编号。

配对规则（主文）：
  2+3 轨迹 → Fig2；4+5 KM → Fig3；6+8 动态预测发现 → Fig4；
  7+9 动态预测外验 → Fig5；10+11 PAMM → Fig6；原12/13 → Fig7/8。
补充：S1+S2；S3+S4；S5+S8；S6+S9；S7+S10；原 S11/S12 → S6/S7。
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path("/mnt/e/01block/01Block-new-Final")
SR = Path(
    "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/summary_all"
)
FIG = SR / "Figures" / "pdf"
MD = SR / "Figures" / "image_information"
COMBINE = ROOT / "python" / "pub_figure_combine_ab.py"
TMP = SR / "_internal" / "_pair_combine_staging"
TMP.mkdir(parents=True, exist_ok=True)

sys.path.insert(0, str(ROOT / "python"))
from pub_figure_combine_ab import combine  # noqa: E402


def _p(name: str) -> Path:
    return FIG / name


def combine_pair(
    a: str,
    b: str,
    dest_name: str,
    label_a: str,
    label_b: str,
    side: bool = True,
) -> Path:
    pa, pb = _p(a), _p(b)
    if not pa.exists() or not pb.exists():
        raise FileNotFoundError(f"missing panels:\n  {pa}\n  {pb}")
    dest = TMP / dest_name
    combine(
        str(pa),
        str(pb),
        str(dest),
        (label_a, label_b),
        stack=not side,
        label_band=26.0,
        as_images=False,
        auto_raster_if_black=True,
    )
    # scale if too wide/tall (>11 in)
    try:
        import fitz
    except ImportError:
        import pymupdf as fitz  # type: ignore
    doc = fitz.open(dest)
    page = doc[0]
    w_in = page.rect.width / 72.0
    h_in = page.rect.height / 72.0
    doc.close()
    max_edge = 11.0
    edge = max(w_in, h_in)
    if edge > max_edge + 1e-6:
        scale = max_edge / edge
        doc = fitz.open(dest)
        page = doc[0]
        new_w = page.rect.width * scale
        new_h = page.rect.height * scale
        out = fitz.open()
        npage = out.new_page(width=new_w, height=new_h)
        npage.show_pdf_page(npage.rect, doc, 0)
        tmp2 = dest.with_suffix(".scaled.pdf")
        out.save(tmp2)
        out.close()
        doc.close()
        tmp2.replace(dest)
        print(f"  scaled {dest_name}: {w_in:.1f}x{h_in:.1f}in → {new_w/72:.1f}x{new_h/72:.1f}in")
    return dest


def write_md(stem: str, face: str, ctx: str) -> None:
    (MD / f"{stem}.md").write_text(
        f"# {stem}\n\n## 图面说明\n\n{face}\n\n## 分析上下文\n\n{ctx}\n",
        encoding="utf-8",
    )


def main() -> int:
    # backup current pdfs once
    bak = SR / "_internal" / "_figs_before_pair_combine"
    if not bak.exists():
        bak.mkdir(parents=True, exist_ok=True)
        for p in FIG.glob("*.pdf"):
            shutil.copy2(p, bak / p.name)
        print(f"backup → {bak}")

    pairs = [
        # dest_name, a, b, label_a, label_b, md_face
        (
            "Figure 2. Trajectory of Sodium and eGFR latent classes.pdf",
            "Figure 2. Trajectory of Sodium latent classes.pdf",
            "Figure 3. Trajectory of eGFR latent classes.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：A Sodium、B eGFR 潜类别轨迹（各含发现/外验子面板，若源图已有）。",
        ),
        (
            "Figure 3. Kaplan Meier survival by Sodium and eGFR trajectory class.pdf",
            "Figure 4. Kaplan Meier survival by Sodium trajectory class.pdf",
            "Figure 5. Kaplan Meier survival by eGFR trajectory class.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：A Sodium、B eGFR 轨迹类别 Kaplan–Meier。",
        ),
        (
            "Figure 4. Dynamic prediction of Sodium and eGFR trajectory (derivation).pdf",
            "Figure 6. Dynamic prediction of Sodium trajectory (derivation).pdf",
            "Figure 8. Dynamic prediction of eGFR trajectory (derivation).pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：发现集动态预测，A Sodium、B eGFR。",
        ),
        (
            "Figure 5. Dynamic prediction of Sodium and eGFR trajectory (validation).pdf",
            "Figure 7. Dynamic prediction of Sodium trajectory (validation).pdf",
            "Figure 9. Dynamic prediction of eGFR trajectory (validation).pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：外验集动态预测，A Sodium、B eGFR。",
        ),
        (
            "Figure 6. PAMM time-varying association for Sodium and eGFR.pdf",
            "Figure 10. PAMM time-varying association for Sodium.pdf",
            "Figure 11. PAMM time-varying association for eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：PAMM 时变关联，A Sodium、B eGFR。",
        ),
        (
            "Figure S1. Dynamic versus static prediction discrimination Sodium and eGFR.pdf",
            "Figure S1. Dynamic versus static prediction discrimination Sodium.pdf",
            "Figure S2. Dynamic versus static prediction discrimination eGFR derivation.pdf",
            "A  Sodium",
            "B  eGFR (derivation)",
            "左右拼图：动态 vs 静态判别。B 为 eGFR 发现集（外验 landmark 不可估故未拼外验）。",
        ),
        (
            "Figure S2. PAMM time-varying Log HR surface Sodium and eGFR.pdf",
            "Figure S3. PAMM time-varying Log HR surface Sodium.pdf",
            "Figure S4. PAMM time-varying Log HR surface eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：PAMM 时变 log-HR 曲面，A Sodium、B eGFR。",
        ),
        (
            "Figure S3. Sensitivity trajectory 28d complete follow-up Sodium and eGFR.pdf",
            "Figure S5. Sensitivity trajectory 28d complete follow-up Sodium.pdf",
            "Figure S8. Sensitivity trajectory 28d complete follow-up eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：敏感性（完整随访 28 天全因死亡）轨迹，A Sodium、B eGFR。",
        ),
        (
            "Figure S4. Sensitivity dynamic prediction by landmark Sodium and eGFR.pdf",
            "Figure S6. Sensitivity dynamic prediction by landmark Sodium.pdf",
            "Figure S9. Sensitivity dynamic prediction by landmark eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：敏感性 landmark 动态预测，A Sodium、B eGFR。",
        ),
        (
            "Figure S5. Sensitivity PAMM time-varying association Sodium and eGFR.pdf",
            "Figure S7. Sensitivity PAMM time-varying association Sodium.pdf",
            "Figure S10. Sensitivity PAMM time-varying association eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "左右拼图：敏感性 PAMM 时变关联，A Sodium、B eGFR。",
        ),
    ]

    produced: list[Path] = []
    for dest_name, a, b, la, lb, face in pairs:
        print(f"combine → {dest_name}")
        out = combine_pair(a, b, dest_name, la, lb, side=True)
        produced.append(out)
        stem = dest_name.replace(".pdf", "")
        write_md(
            stem,
            face,
            "- MIMIC 发现集 / eICU 外验（按面板）；Sodium 与 eGFR 左右对照。",
        )

    # rename cross figures 12→7, 13→8, S11→S6, S12→S7
    renames = [
        (
            "Figure 12. Collapsed joint Sodium eGFR risk groups.pdf",
            "Figure 7. Collapsed joint Sodium eGFR risk groups.pdf",
        ),
        (
            "Figure 13. Primary joint and eGFR focused associations.pdf",
            "Figure 8. Primary joint and eGFR focused associations.pdf",
        ),
        (
            "Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf",
            "Figure S6. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf",
        ),
        (
            "Figure S12. Exploratory cross association forest including sparse contrasts.pdf",
            "Figure S7. Exploratory cross association forest including sparse contrasts.pdf",
        ),
    ]

    # clear old delivery pdfs (keep backup), then install new set
    for p in list(FIG.glob("*.pdf")):
        p.unlink()
    for p in list(MD.glob("*.md")):
        # will rewrite; remove stale
        p.unlink()

    for src in produced:
        shutil.copy2(src, FIG / src.name)
        # md already written to MD with dest stem — rewrite after clear
    # re-write mds for produced (were deleted)
    for dest_name, a, b, la, lb, face in pairs:
        stem = dest_name.replace(".pdf", "")
        write_md(
            stem,
            face,
            "- MIMIC 发现集 / eICU 外验（按面板）；Sodium 与 eGFR 左右对照。",
        )

    # copy renames from backup
    for old, new in renames:
        src = bak / old
        if not src.exists():
            # try staging from earlier run in bak of previous names via TMP parent
            alt = list(bak.glob(old))
            if not alt:
                raise FileNotFoundError(old)
            src = alt[0]
        shutil.copy2(src, FIG / new)
        # md
        old_md = bak.parent.parent / "Figures" / "image_information"  # may not exist
        # craft md from known text
        stem = new.replace(".pdf", "")
        if "Figure 7." in new:
            write_md(
                stem,
                "三面板：原始 2×2 稀疏行标注、合并三组死亡率（Wilson 95% CI）、合并组 Kaplan–Meier 与风险表。",
                "- MIMIC 发现集；与 Table 2 同源。",
            )
        elif "Figure 8." in new:
            write_md(
                stem,
                "表格式森林图：合并组 eGFR 高危、Firth、eGFR 类别与连续互调；橙点 Firth，蓝点调整 Cox。",
                "- 与 Table 3 同源；稀疏未惩罚估计见图 S7。",
            )
        elif "Figure S6." in new:
            write_md(
                stem,
                "探索性 2×2 交叉热图（含行列边际死亡率）；Sodium 类1 虚线标稀疏。",
                "- 对应 Table S21。",
            )
        elif "Figure S7." in new:
            write_md(
                stem,
                "探索性双面板森林：合并组全对比与稀疏 2×2 类别对比。",
                "- 对应 Table S22；主文见图 8。",
            )

    # also need Fig 1 from backup
    shutil.copy2(bak / "Figure 1. Flowchart of patient selection.pdf", FIG / "Figure 1. Flowchart of patient selection.pdf")
    write_md(
        "Figure 1. Flowchart of patient selection",
        "课题级共用纳排流程图（Sodium 与 eGFR 同一分析队列）。",
        "- MIMIC / eICU；终点 28 天院内死亡。",
    )

    print("FIGS now:")
    for p in sorted(FIG.glob("*.pdf")):
        print(" ", p.name)

    # update Methods cross figure numbers
    md_path = SR / "Methods_statistical_analysis.md"
    if md_path.exists():
        txt = md_path.read_text(encoding="utf-8")
        txt = txt.replace("Figures 12–13", "Figures 7–8")
        txt = txt.replace("Tables 2–3; S21–S22", "Tables 2–3; S21–S22")
        txt = txt.replace("Table 2; Figure 12", "Table 2; Figure 7")
        txt = txt.replace("Table 3 / Figure 13", "Table 3 / Figure 8")
        txt = txt.replace("Tables S22 / Figure S12", "Tables S22 / Figure S7")
        txt = txt.replace("(Table S21; Figure S11)", "(Table S21; Figure S6)")
        # add paired-figures sentence if missing
        if "side-by-side" not in txt and "左右" not in txt:
            txt = txt.replace(
                "## Shared versus index-specific deliverables\n",
                "## Shared versus index-specific deliverables\n"
                "Index-specific trajectory, KM, dynamic prediction, PAMM, and sensitivity figures "
                "are presented as Sodium|eGFR side-by-side panels (A/B) under a single figure number.\n\n",
            )
        md_path.write_text(txt, encoding="utf-8")
        print("Methods updated")

    # patch Table 3 / S22 footnotes if they mention Figure 13 / S12
    try:
        import zipfile
        import re

        def patch_xlsx_shared(path: Path, replacements: list[tuple[str, str]]) -> None:
            if not path.exists():
                return
            tmp = path.with_suffix(".tmp.xlsx")
            with zipfile.ZipFile(path, "r") as zin, zipfile.ZipFile(tmp, "w") as zout:
                for item in zin.infolist():
                    data = zin.read(item.filename)
                    if item.filename == "xl/sharedStrings.xml":
                        s = data.decode("utf-8")
                        for a, b in replacements:
                            s = s.replace(a, b)
                        data = s.encode("utf-8")
                    zout.writestr(item, data)
            tmp.replace(path)
            print("patched", path.name)

        patch_xlsx_shared(
            SR / "Tables" / "Table 3. Primary joint and eGFR focused associations.xlsx",
            [("Figure 13", "Figure 8"), ("Figure S11", "Figure S6"), ("Tables S21–S22, Figure S11", "Tables S21–S22, Figure S6")],
        )
        patch_xlsx_shared(
            SR / "Tables" / "Table 2. Collapsed joint Sodium eGFR risk groups.xlsx",
            [("Figure S11", "Figure S6"), ("Figure 12", "Figure 7")],
        )
        patch_xlsx_shared(
            SR / "Tables" / "Table S21. Exploratory 2 by 2 Sodium eGFR class cross tabulation.xlsx",
            [("Figure S11", "Figure S6")],
        )
        patch_xlsx_shared(
            SR / "Tables" / "Table S22. Exploratory sparse class Cox and Firth estimates.xlsx",
            [("Figure S12", "Figure S7"), ("Figure 13", "Figure 8")],
        )
    except Exception as e:
        print("xlsx footnote patch warn:", e)

    print("COMBINE_OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
