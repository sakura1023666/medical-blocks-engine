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



def scale_pdf_to_max_edge(path: Path, max_edge: float = 11.0) -> None:
    try:
        import fitz
    except ImportError:
        import pymupdf as fitz  # type: ignore
    doc = fitz.open(path)
    page = doc[0]
    w_in = page.rect.width / 72.0
    h_in = page.rect.height / 72.0
    edge = max(w_in, h_in)
    if edge <= max_edge + 1e-6:
        doc.close()
        return
    scale = max_edge / edge
    new_w = page.rect.width * scale
    new_h = page.rect.height * scale
    out = fitz.open()
    npage = out.new_page(width=new_w, height=new_h)
    npage.show_pdf_page(npage.rect, doc, 0)
    tmp = path.with_suffix(".scaled.pdf")
    out.save(tmp)
    out.close()
    doc.close()
    tmp.replace(path)
    print(f"  scaled {path.name}: {w_in:.2f}x{h_in:.2f}in → {new_w/72:.2f}x{new_h/72:.2f}in")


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
        label_band=48.0,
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


def compose_figure2_grid(sod_pdf: Path, egfr_pdf: Path, dest: Path) -> Path:
    """Figure 2: top row Sodium a|b, bottom row eGFR a|b. Vector embed, then scale to 11 in."""
    try:
        import fitz
    except ImportError:
        import pymupdf as fitz  # type: ignore

    font_reg = "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman.ttf"
    font_bold = "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman_Bold.ttf"
    split_y = 296.0
    gap = 10.0
    band = 22.0
    row_gap = 16.0
    panel_w = 576.0
    panel_h = 294.0
    pad = 6.0

    sod = fitz.open(sod_pdf)
    egfr = fitz.open(egfr_pdf)
    page_w = panel_w * 2 + gap
    page_h = band + panel_h + pad + row_gap + band + panel_h + pad
    out = fitz.open()
    page = out.new_page(width=page_w, height=page_h)
    page.insert_font(fontname="tnr", fontfile=font_reg)
    page.insert_font(fontname="tnrb", fontfile=font_bold)

    def place(src, clip, x, y):
        dest_rect = fitz.Rect(x, y, x + panel_w, y + panel_h)
        page.show_pdf_page(dest_rect, src, 0, clip=clip)

    page.insert_text((36, 14), "A  Sodium", fontname="tnrb", fontsize=12, color=(0.07, 0.09, 0.15))
    y1 = band
    place(sod, fitz.Rect(0, 0, panel_w, split_y), 0, y1)
    place(sod, fitz.Rect(0, split_y, panel_w, 590), panel_w + gap, y1)

    y_lab2 = band + panel_h + pad + row_gap
    page.insert_text((36, y_lab2 + 14), "B  eGFR", fontname="tnrb", fontsize=12, color=(0.07, 0.09, 0.15))
    y2 = y_lab2 + band
    place(egfr, fitz.Rect(0, 0, panel_w, split_y), 0, y2)
    place(egfr, fitz.Rect(0, split_y, panel_w, 590), panel_w + gap, y2)

    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(".grid.pdf")
    out.save(tmp)
    out.close()
    sod.close()
    egfr.close()
    tmp.replace(dest)
    scale_pdf_to_max_edge(dest, 11.0)
    return dest


def _pdf_text(path: Path) -> str:
    try:
        out = subprocess.check_output(
            ["pdftotext", "-layout", str(path), "-"],
            text=True,
            stderr=subprocess.DEVNULL,
        )
    except Exception:
        return ""
    return out


def _outcome_ctx(dest_name: str) -> str:
    if dest_name.startswith("Figure S3.") or dest_name.startswith("Figure S4.") or dest_name.startswith("Figure S5."):
        outcome = "完整随访 28 天死亡（含出院后 28 天内死亡；敏感性）"
    else:
        outcome = "入院锚定 28 天院内死亡"
    ctx = (
        "- 暴露：Sodium 与 eGFR 分指标 JLCM 轨迹类。\n"
        f"- 结局：{outcome}。\n"
        "- 数据库：MIMIC-IV 发现集 / eICU-CRD 外验（按面板）。"
    )
    if "Kaplan Meier" in dest_name:
        ctx += (
            "\n- 红色数字为 piecewise 分段日：Sodium 第 10 天，eGFR 第 4 天。"
            "\n- 左侧 P 为入科后 0 至分段日、全分析集的 log-rank；"
            "右侧 P 为分段日仍在险者的条件生存 log-rank，曲线从 100% 重启至第 28 天。"
            "\n- 面板 a 为 MIMIC-IV 发现集，面板 b 为 eICU-CRD 外验。"
        )
    if dest_name.startswith("Figure 2."):
        ctx += (
            "\n- Sodium 发现集 Class 1 预测均值在第 28 天升至 200.7 mmol/L；"
            "这是稀有类（n = 70）的模型预测均值，不是单例观测钠值。"
        )
    return ctx


def write_md(stem: str, face: str, ctx: str, pdf: Path | None = None) -> None:
    extra = ""
    if pdf is not None and pdf.exists():
        txt = _pdf_text(pdf).strip()
        if txt:
            # 只收录图面可见行，避免空话；过长则截前 40 行
            lines = [ln.rstrip() for ln in txt.splitlines() if ln.strip()]
            extra = "\n\n图上标注（pdftotext）：\n" + "\n".join(f"- {ln.strip()}" for ln in lines[:40])
    (MD / f"{stem}.md").write_text(
        f"# {stem}\n\n## 图面说明\n\n{face}{extra}\n\n## 分析上下文\n\n{ctx}\n",
        encoding="utf-8",
    )


def restore_pair_sources() -> None:
    """从 by_index 成功目录回补拼图源面板（交付根在上次拼图后会删掉单指标底稿）。"""
    proj = SR.parent
    sod = proj / "by_index" / "【success】Sodium" / "summary_results" / "Figures" / "pdf"
    egfr = proj / "by_index" / "【success】eGFR" / "summary_results" / "Figures" / "pdf"
    mapping = [
        (sod, "Figure 1. Trajectory of Sodium latent classes.pdf",
         "Figure 2. Trajectory of Sodium latent classes.pdf"),
        (egfr, "Figure 1. Trajectory of eGFR latent classes.pdf",
         "Figure 3. Trajectory of eGFR latent classes.pdf"),
        (sod, "Figure 2. Kaplan Meier survival by trajectory class.pdf",
         "Figure 4. Kaplan Meier survival by Sodium trajectory class.pdf"),
        (egfr, "Figure 2. Kaplan Meier survival by trajectory class.pdf",
         "Figure 5. Kaplan Meier survival by eGFR trajectory class.pdf"),
        (sod, "Figure 3. Dynamic prediction of Sodium trajectory.pdf",
         "Figure 6. Dynamic prediction of Sodium trajectory (derivation).pdf"),
        (sod, "Figure 4. Dynamic prediction of Sodium trajectory.pdf",
         "Figure 7. Dynamic prediction of Sodium trajectory (validation).pdf"),
        (egfr, "Figure 3. Dynamic prediction of eGFR trajectory.pdf",
         "Figure 8. Dynamic prediction of eGFR trajectory (derivation).pdf"),
        (egfr, "Figure 4. Dynamic prediction of eGFR trajectory.pdf",
         "Figure 9. Dynamic prediction of eGFR trajectory (validation).pdf"),
        (sod, "Figure 5. PAMM time-varying association.pdf",
         "Figure 10. PAMM time-varying association for Sodium.pdf"),
        (egfr, "Figure 5. PAMM time-varying association.pdf",
         "Figure 11. PAMM time-varying association for eGFR.pdf"),
        (sod, "Figure S2. Dynamic versus static prediction discrimination.pdf",
         "Figure S1. Dynamic versus static prediction discrimination Sodium.pdf"),
        (sod, "Figure S3. PAMM time-varying Log HR surface.pdf",
         "Figure S3. PAMM time-varying Log HR surface Sodium.pdf"),
        (egfr, "Figure S3. PAMM time-varying Log HR surface.pdf",
         "Figure S4. PAMM time-varying Log HR surface eGFR.pdf"),
        (sod, "Figure S4. Sensitivity trajectory 28d complete follow-up.pdf",
         "Figure S5. Sensitivity trajectory 28d complete follow-up Sodium.pdf"),
        (egfr, "Figure S4. Sensitivity trajectory 28d complete follow-up.pdf",
         "Figure S8. Sensitivity trajectory 28d complete follow-up eGFR.pdf"),
        (sod, "Figure S5. Sensitivity dynamic prediction by landmark.pdf",
         "Figure S6. Sensitivity dynamic prediction by landmark Sodium.pdf"),
        (egfr, "Figure S5. Sensitivity dynamic prediction by landmark.pdf",
         "Figure S9. Sensitivity dynamic prediction by landmark eGFR.pdf"),
        (sod, "Figure S6. Sensitivity PAMM time-varying association.pdf",
         "Figure S7. Sensitivity PAMM time-varying association Sodium.pdf"),
        (egfr, "Figure S6. Sensitivity PAMM time-varying association.pdf",
         "Figure S10. Sensitivity PAMM time-varying association eGFR.pdf"),
        (sod, "Figure S1. Flowchart of patient selection.pdf",
         "Figure 1. Flowchart of patient selection.pdf"),
    ]
    FIG.mkdir(parents=True, exist_ok=True)
    for src_dir, src_name, dst_name in mapping:
        src = src_dir / src_name
        dst = FIG / dst_name
        if src.exists():
            shutil.copy2(src, dst)
            print(f"restore {dst_name}")
        elif not dst.exists():
            print(f"MISSING source {src}")
    # eGFR S2 derivation crop if missing
    s2 = FIG / "Figure S2. Dynamic versus static prediction discrimination eGFR derivation.pdf"
    src_s2 = egfr / "Figure S2. Dynamic versus static prediction discrimination.pdf"
    if src_s2.exists():
        try:
            import fitz
        except ImportError:
            import pymupdf as fitz  # type: ignore
        doc = fitz.open(src_s2)
        page = doc[0]
        r = page.rect
        # panel b 标题约在 y=329；先涂掉验证面板再裁切，避免裁切后仍留下页外 texttrace
        b_top = None
        for blk in page.get_text("dict")["blocks"]:
            if blk.get("type") != 0:
                continue
            for ln in blk.get("lines", []):
                txt = "".join(sp.get("text", "") for sp in ln.get("spans", [])).strip()
                if txt == "b":
                    b_top = ln["bbox"][1]
                    break
            if b_top is not None:
                break
        cut = (b_top - 6.0) if b_top else (r.y0 + r.height * 0.48)
        page.add_redact_annot(fitz.Rect(r.x0 - 2, cut, r.x1 + 2, r.y1 + 2), fill=(1, 1, 1))
        page.apply_redactions()
        clip = fitz.Rect(r.x0, r.y0, r.x1, cut)
        new = fitz.open()
        npage = new.new_page(width=r.width, height=clip.height)
        npage.show_pdf_page(npage.rect, doc, 0, clip=clip)
        new.save(s2, garbage=4, deflate=True)
        new.close()
        doc.close()
        print("restore eGFR S2 derivation crop")


def main() -> int:
    # 先备份当前交付图，再回补单指标底稿（回补会覆盖 Fig1 等同名文件）
    bak = SR / "_internal" / "_figs_before_pair_combine"
    if bak.exists():
        shutil.rmtree(bak)
    bak.mkdir(parents=True, exist_ok=True)
    bak_md = SR / "_internal" / "_md_before_pair_combine"
    if bak_md.exists():
        shutil.rmtree(bak_md)
    bak_md.mkdir(parents=True, exist_ok=True)
    for p in FIG.glob("*.pdf"):
        shutil.copy2(p, bak / p.name)
    for p in MD.glob("*.md"):
        shutil.copy2(p, bak_md / p.name)
    print(f"backup → {bak}")
    restore_pair_sources()

    pairs = [
        # dest_name, a, b, label_a, label_b, md_face
        (
            "Figure 2. Trajectory of Sodium and eGFR latent classes.pdf",
            "Figure 2. Trajectory of Sodium latent classes.pdf",
            "Figure 3. Trajectory of eGFR latent classes.pdf",
            "A  Sodium",
            "B  eGFR",
            "各含发现集与外验子面板。",
        ),
        (
            "Figure 3. Kaplan Meier survival by Sodium and eGFR trajectory class.pdf",
            "Figure 4. Kaplan Meier survival by Sodium trajectory class.pdf",
            "Figure 5. Kaplan Meier survival by eGFR trajectory class.pdf",
            "A  Sodium",
            "B  eGFR",
            "A Sodium、B eGFR 轨迹类别 Kaplan–Meier。",
        ),
        (
            "Figure 4. Dynamic prediction of Sodium and eGFR trajectory (derivation).pdf",
            "Figure 6. Dynamic prediction of Sodium trajectory (derivation).pdf",
            "Figure 8. Dynamic prediction of eGFR trajectory (derivation).pdf",
            "A  Sodium",
            "B  eGFR",
            "发现集动态预测，A Sodium、B eGFR。",
        ),
        (
            "Figure 5. Dynamic prediction of Sodium and eGFR trajectory (validation).pdf",
            "Figure 7. Dynamic prediction of Sodium trajectory (validation).pdf",
            "Figure 9. Dynamic prediction of eGFR trajectory (validation).pdf",
            "A  Sodium",
            "B  eGFR",
            "外验集动态预测，A Sodium、B eGFR。",
        ),
        (
            "Figure 6. PAMM time-varying association for Sodium and eGFR.pdf",
            "Figure 10. PAMM time-varying association for Sodium.pdf",
            "Figure 11. PAMM time-varying association for eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "PAMM 时变关联，A Sodium、B eGFR。",
        ),
        (
            "Figure S1. Dynamic versus static prediction discrimination Sodium and eGFR.pdf",
            "Figure S1. Dynamic versus static prediction discrimination Sodium.pdf",
            "Figure S2. Dynamic versus static prediction discrimination eGFR derivation.pdf",
            "A  Sodium",
            "B  eGFR (derivation)",
            "动态 vs 静态判别。点上方数字为配对置换 P，不是 AUC。B 为 eGFR 发现集（外验 landmark 不可估故未拼外验）。",
        ),
        (
            "Figure S2. PAMM time-varying Log HR surface Sodium and eGFR.pdf",
            "Figure S3. PAMM time-varying Log HR surface Sodium.pdf",
            "Figure S4. PAMM time-varying Log HR surface eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "PAMM 时变 log-HR 曲面，A Sodium、B eGFR。",
        ),
        (
            "Figure S3. Sensitivity trajectory 28d complete follow-up Sodium and eGFR.pdf",
            "Figure S5. Sensitivity trajectory 28d complete follow-up Sodium.pdf",
            "Figure S8. Sensitivity trajectory 28d complete follow-up eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "敏感性完整随访 28 天全因死亡轨迹，A Sodium、B eGFR。敏感性分析重新拟合 JLCM，类别人数可与主分析 Figure 2 不同。",
        ),
        (
            "Figure S4. Sensitivity dynamic prediction by landmark Sodium and eGFR.pdf",
            "Figure S6. Sensitivity dynamic prediction by landmark Sodium.pdf",
            "Figure S9. Sensitivity dynamic prediction by landmark eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "敏感性 landmark 动态预测，A Sodium、B eGFR。",
        ),
        (
            "Figure S5. Sensitivity PAMM time-varying association Sodium and eGFR.pdf",
            "Figure S7. Sensitivity PAMM time-varying association Sodium.pdf",
            "Figure S10. Sensitivity PAMM time-varying association eGFR.pdf",
            "A  Sodium",
            "B  eGFR",
            "敏感性 PAMM 时变关联，A Sodium、B eGFR。",
        ),
    ]

    produced: list[Path] = []
    for dest_name, a, b, la, lb, face in pairs:
        print(f"combine → {dest_name}")
        # 源图已接近 11 in 宽：左右拼再缩到 11 in 会把轴标压到 5 pt 以下
        stack_tall = dest_name.startswith((
            "Figure 4.", "Figure 5.", "Figure 6.",
            "Figure S1.", "Figure S4.", "Figure S5.",
        ))
        if dest_name.startswith("Figure 2."):
            out = compose_figure2_grid(_p(a), _p(b), TMP / dest_name)
            layout = "两行两列（上行 Sodium 发现集与外验，下行 eGFR 发现集与外验）"
        else:
            out = combine_pair(a, b, dest_name, la, lb, side=not stack_tall)
            layout = "上下拼图（A Sodium 在上，B eGFR 在下）" if stack_tall else "左右拼图（A Sodium | B eGFR）"
        produced.append(out)
        stem = dest_name.replace(".pdf", "")
        write_md(
            stem,
            f"{layout}。{face}",
            _outcome_ctx(dest_name),
            pdf=out,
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
        stack_tall = dest_name.startswith((
            "Figure 4.", "Figure 5.", "Figure 6.",
            "Figure S1.", "Figure S4.", "Figure S5.",
        ))
        if dest_name.startswith("Figure 2."):
            layout = "两行两列（上行 Sodium 发现集与外验，下行 eGFR 发现集与外验）"
        else:
            layout = "上下拼图（A Sodium 在上，B eGFR 在下）" if stack_tall else "左右拼图（A Sodium | B eGFR）"
        write_md(
            stem,
            f"{layout}。{face}",
            _outcome_ctx(dest_name),
            pdf=FIG / dest_name,
        )

    def _first_existing(*names: str) -> Path | None:
        for nm in names:
            for folder in (FIG, bak, TMP):
                hit = folder / nm
                if hit.exists():
                    return hit
        return None

    # copy renames: 优先新交叉重画的 Fig12，否则保留已编号的 Fig7
    rename_sources = [
        (
            ("Figure 12. Collapsed joint Sodium eGFR risk groups.pdf",
             "Figure 7. Collapsed joint Sodium eGFR risk groups.pdf"),
            "Figure 7. Collapsed joint Sodium eGFR risk groups.pdf",
            "三面板：原始 2×2 稀疏行标注、合并三组死亡率（Wilson 95% CI）、合并组 Kaplan–Meier 与风险表。",
            "- MIMIC 发现集；与 Table 2 同源；主终点为入院锚定 28 天院内死亡。",
        ),
        (
            ("Figure 13. Primary joint and eGFR focused associations.pdf",
             "Figure 8. Primary joint and eGFR focused associations.pdf"),
            "Figure 8. Primary joint and eGFR focused associations.pdf",
            "表格式森林图：合并组 eGFR 高危、Firth、eGFR 类别与连续互调；橙点 Firth，蓝点调整 Cox。",
            "- 与 Table 3 同源；稀疏未惩罚估计见图 S7。",
        ),
        (
            ("Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf",
             "Figure S6. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf"),
            "Figure S6. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf",
            "探索性 2×2 交叉热图（含行列边际死亡率）；Sodium 类1 虚线标稀疏。",
            "- 对应 Table S21。",
        ),
        (
            ("Figure S12. Exploratory cross association forest including sparse contrasts.pdf",
             "Figure S7. Exploratory cross association forest including sparse contrasts.pdf"),
            "Figure S7. Exploratory cross association forest including sparse contrasts.pdf",
            "探索性双面板森林：合并组全对比与稀疏 2×2 类别对比。",
            "- 对应 Table S22；主文见图 8。",
        ),
    ]
    for aliases, new, face, ctx in rename_sources:
        src = _first_existing(*aliases)
        if src is None:
            raise FileNotFoundError(f"missing cross figure for {new}: {aliases}")
        shutil.copy2(src, FIG / new)
        scale_pdf_to_max_edge(FIG / new)
        write_md(new.replace(".pdf", ""), face, ctx, pdf=FIG / new)

    keep_delivery = [
        "Figure 1. Flowchart of patient selection.pdf",
        "Figure S8. Subgroup associations of eGFR class.pdf",
        "Figure S9. Secondary endpoint and competing-risk sensitivity.pdf",
        "Figure S10. Sodium correction rate quartile associations.pdf",
    ]
    for name in keep_delivery:
        src = bak / name
        if src.exists():
            shutil.copy2(src, FIG / name)
        md_src = bak_md / name.replace(".pdf", ".md")
        if md_src.exists():
            shutil.copy2(md_src, MD / md_src.name)
        md_now = MD / name.replace(".pdf", ".md")
        if md_now.exists():
            txt = md_now.read_text(encoding="utf-8")
            txt = txt.replace(
                "入院锚定 28 天死亡（含出院后 28 天内死亡）",
                "入院锚定 28 天院内死亡",
            )
            txt = txt.replace("主终点 28 天死亡 Cox", "主终点 28 天院内死亡 Cox")
            md_now.write_text(txt, encoding="utf-8")

    relabel = Path(__file__).with_name("relabel_ahf_axis_units.py")
    if relabel.exists():
        import subprocess
        subprocess.check_call([sys.executable, str(relabel), "--pdf-dir", str(FIG)])

    print("FIGS now:")
    for p in sorted(FIG.glob("*.pdf")):
        print(" ", p.name)

    print("COMBINE_OK")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
