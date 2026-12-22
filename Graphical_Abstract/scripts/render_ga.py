#!/usr/bin/env python3
"""Render an editable vector graphical abstract from brief + template family + palette."""
from __future__ import annotations

import argparse
import base64
import re
from pathlib import Path

from PIL import Image

from ga_common import dump_json, find_root, load_json, wrap_text, xml_escape


FONT = "Times New Roman, Times, Liberation Serif, serif"
ICON_DIR_NAME = "assets/iconfont"


class SVG:
    def __init__(self, w: int, h: int):
        self.w = w
        self.h = h
        self.parts = [
            f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
            "<defs></defs>",
            f'<rect width="{w}" height="{h}" fill="#FFFFFF"/>',
        ]

    def add(self, s: str) -> None:
        self.parts.append(s)

    def rect(self, x, y, w, h, fill, stroke="none", sw=1, rx=0, opacity=1):
        self.add(
            f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{rx}" '
            f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"/>'
        )

    def line(self, x1, y1, x2, y2, stroke, sw=1.5, dash=None):
        d = f' stroke-dasharray="{dash}"' if dash else ""
        self.add(
            f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
            f'stroke="{stroke}" stroke-width="{sw}"{d}/>'
        )

    def polygon(self, points, fill, stroke="none", sw=1):
        pts = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
        self.add(
            f'<polygon points="{pts}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'
        )

    def circle(self, cx, cy, r, fill, stroke="none", sw=1, opacity=1):
        self.add(
            f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r:.1f}" fill="{fill}" '
            f'stroke="{stroke}" stroke-width="{sw}" opacity="{opacity}"/>'
        )

    def text(self, x, y, s, size=16, fill="#1F2933", anchor="start", weight="normal"):
        self.add(
            f'<text x="{x:.1f}" y="{y:.1f}" font-family="{FONT}" font-size="{size}" '
            f'fill="{fill}" text-anchor="{anchor}" font-weight="{weight}">{xml_escape(s)}</text>'
        )

    def text_block(self, x, y, lines, size=15, fill="#1F2933", anchor="middle", leading=None, weight="normal"):
        leading = leading or size + 4
        for i, line in enumerate(lines):
            self.text(x, y + i * leading, line, size=size, fill=fill, anchor=anchor, weight=weight)

    def image_fit(self, path: Path, x, y, w, h) -> None:
        path = Path(path)
        with Image.open(path) as im:
            iw, ih = im.size
        scale = min(w / max(iw, 1), h / max(ih, 1))
        dw, dh = iw * scale, ih * scale
        dx = x + (w - dw) / 2
        dy = y + (h - dh) / 2
        raw = path.read_bytes()
        mime = "image/png" if path.suffix.lower() == ".png" else "image/jpeg"
        b64 = base64.b64encode(raw).decode("ascii")
        href = f"data:{mime};base64,{b64}"
        self.add(
            f'<image href="{href}" xlink:href="{href}" x="{dx:.1f}" y="{dy:.1f}" '
            f'width="{dw:.1f}" height="{dh:.1f}" preserveAspectRatio="xMidYMid meet"/>'
        )

    def icon(self, path: Path, x, y, size, color) -> None:
        raw = Path(path).read_text(encoding="utf-8")
        inner = re.sub(r"^.*?<svg[^>]*>", "", raw, flags=re.S)
        inner = re.sub(r"</svg>\s*$", "", inner)
        inner = re.sub(r'\s(?:class|style|p-id)="[^"]*"', "", inner)
        inner = re.sub(r'fill="[^"]*"', f'fill="{color}"', inner)
        if 'fill="' not in inner:
            inner = inner.replace("<path ", f'<path fill="{color}" ')
        vb = 1024.0
        m = re.search(r'viewBox="0 0 ([0-9.]+) ([0-9.]+)"', raw)
        if m:
            vb = float(m.group(1))
        scale = size / vb
        self.add(
            f'<g transform="translate({x:.1f},{y:.1f}) scale({scale:.5f})">{inner}</g>'
        )

    def save(self, path: Path) -> None:
        path.write_text("\n".join(self.parts + ["</svg>\n"]), encoding="utf-8")


def icon_paths(root: Path) -> dict[str, Path]:
    d = root / ICON_DIR_NAME
    return {
        "molecule": d / "molecule.svg",
        "tube": d / "test_tube_line.svg",
        "people": d / "people.svg",
    }


def panel_path(brief: dict, key: str) -> Path | None:
    panels = brief.get("panels") or {}
    raw = panels.get(key)
    if not raw:
        return None
    p = Path(raw)
    return p if p.exists() else None


def thumb(svg: SVG, brief: dict, key: str, x, y, w, h, theme, label: str | None = None) -> bool:
    path = panel_path(brief, key)
    svg.rect(x, y, w, h, "#FFFFFF", "#D5DCE0", 0.8, rx=4)
    if path is None:
        svg.text(x + w / 2, y + h / 2, label or key, 12, theme["muted"], anchor="middle")
        return False
    pad = 6
    svg.image_fit(path, x + pad, y + pad, w - 2 * pad, h - 2 * pad)
    return True


def _col_accent(theme: dict, i: int) -> str:
    series = theme.get("series") or ["#394F55", "#0CA0D5", "#79AF97", "#DE8F42"]
    return series[i % len(series)]


def _forest_rows(svg: SVG, rows: list[tuple], x, y, w, h, accent: str) -> None:
    """Draw Model 2 Q4 ORs from the report. Not a substitute for a missing figure."""
    n = max(len(rows), 1)
    row_h = h / n
    lab_w = 72
    val_w = 118
    plot_x = x + lab_w
    plot_w = max(40, w - lab_w - val_w)
    xmin, xmax = 0.8, 5.2

    def xpos(v: float) -> float:
        t = (min(max(v, xmin), xmax) - xmin) / (xmax - xmin)
        return plot_x + t * plot_w

    svg.line(xpos(1.0), y + 2, xpos(1.0), y + h - 2, "#C5CED3", 1.0)
    for i, (name, est, lo, hi) in enumerate(rows):
        cy = y + (i + 0.5) * row_h
        svg.text(x, cy + 4, name, 13, "#1A1F24")
        svg.line(xpos(lo), cy, xpos(hi), cy, accent, 1.8)
        svg.circle(xpos(est), cy, 3.6, accent)
        svg.text(x + w, cy + 4, f"{est:.3f} ({lo:.3f}–{hi:.3f})", 12, "#1A1F24", anchor="end")


def _plain_fig(svg: SVG, brief: dict, key: str, x, y, w, h, label: str | None = None) -> bool:
    path = panel_path(brief, key)
    if path is None:
        svg.text(x + w / 2, y + h / 2, label or key, 12, "#5C676C", anchor="middle")
        return False
    svg.image_fit(path, x, y, w, h)
    return True


def layout_four_stage(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    """A–D path with one library tint per section. No rounded cards or badges."""
    w, h = svg.w, svg.h
    from ga_common import contrast_ratio, darken, hex_to_rgb, lighten, rel_luminance, rgb_to_hex

    palette_cols = [c.upper() if str(c).startswith("#") else f"#{c}".upper() for c in (theme.get("colors") or [])]
    ink = "#1A1F24"
    accents = palette_cols[:4] or ["#E05104", "#16A303", "#09949B", "#5A7FF2"]
    while len(accents) < 4:
        accents.append(accents[-1])
    darks = [c for c in palette_cols if contrast_ratio(c, "#FFFFFF") >= 4.5]
    footer_raw = darks[-1] if darks else (min(palette_cols, key=rel_luminance) if palette_cols else "#B40D57")
    footer = lighten(footer_raw, 0.10)
    rule = "#D5DCE0"
    muted = "#3D474E"
    # Pale paper is the mean of locked AMFE colors; section washes stay lighter so columns do not read as blocks.
    wash_src = palette_cols or (accents + [footer_raw])
    acc = [0, 0, 0]
    for c in wash_src:
        r, g, b = hex_to_rgb(lighten(c, 0.955))
        acc[0] += r
        acc[1] += g
        acc[2] += b
    n_wash = max(len(wash_src), 1)
    page = rgb_to_hex((acc[0] / n_wash, acc[1] / n_wash, acc[2] / n_wash))
    section_bg = [lighten(c, 0.91) for c in accents]
    labels = [darken(c, 0.34) for c in accents]

    svg.rect(0, 0, w, h, page)
    svg.text(w / 2, 46, brief.get("title") or "", 23, footer_raw, anchor="middle", weight="bold")
    svg.text(
        w / 2,
        70,
        brief.get("subtitle")
        or "NHANES  ·  mixture models  ·  network pharmacology  ·  transcriptomics",
        13,
        muted,
        anchor="middle",
    )
    svg.line(40, 86, w - 40, 86, footer_raw, 1.2)

    col_y = 104
    col_w = 400
    gap = 40
    xs = [40 + i * (col_w + gap) for i in range(4)]
    titles = [
        ("A", "Cohort and exposome"),
        ("B", "Mixture epidemiology"),
        ("C", "Candidate targets"),
        ("D", "Single-cell locus"),
    ]
    for i, x in enumerate(xs):
        svg.rect(x - 16, 92, col_w + 32, 812, section_bg[i])
        svg.text(x, col_y + 18, titles[i][0], 19, labels[i], weight="bold")
        svg.text(x + 24, col_y + 18, titles[i][1], 16, ink, weight="bold")
        svg.line(x, col_y + 28, x + col_w, col_y + 28, accents[i], 1.8)

    # ----- A -----
    ax = xs[0]
    _plain_fig(svg, brief, "flowchart", ax, col_y + 36, col_w, 338, "Cohort")
    svg.text(ax, col_y + 396, "3,840 adults: 140 with stroke history, 3,700 controls", 13, labels[0], weight="bold")
    svg.text(ax, col_y + 422, "39 urinary toxicants in 8 classes", 14, labels[0], weight="bold")
    svg.text(ax, col_y + 446, "Acrylamides, aromatic amines, PAHs,", 13, ink)
    svg.text(ax, col_y + 466, "VOC metabolites, nicotine metabolites,", 13, ink)
    svg.text(ax, col_y + 486, "metals, arsenic, nitrosamines", 13, ink)
    svg.text(ax, col_y + 512, "Creatinine-adjusted, then log-transformed", 13, muted)
    svg.text(ax, col_y + 538, "Boruta screened covariates for adjustment", 13, ink)
    svg.text(ax, col_y + 564, "Univariable screen kept 8 toxicants", 13, ink)
    svg.text(ax, col_y + 586, "DHBMA, PGA, CEMA, PHEMA, AMC,", 13, ink)
    svg.text(ax, col_y + 606, "Napthol 1, MHA 3 4, MHBMA 2", 13, ink)
    svg.text(ax, col_y + 634, "Then GLM, WQS, BKMR and QGC", 13, ink, weight="bold")
    svg.text(ax, col_y + 660, "NHANES 2001–2018 and 2021–2023", 13, muted)

    # ----- B -----
    bx = xs[1]
    svg.text(bx, col_y + 50, "Single toxicants, GLM Model 2, Q4 vs Q1", 13, labels[1], weight="bold")
    _forest_rows(
        svg,
        [
            ("Napthol 1", 2.611, 1.531, 4.651),
            ("DHBMA", 2.153, 1.324, 3.612),
            ("CEMA", 2.084, 1.252, 3.588),
        ],
        bx,
        col_y + 60,
        col_w,
        100,
        accents[1],
    )
    svg.text(bx, col_y + 172, "All 8 continuous Model 2 associations were positive", 12, muted)
    _plain_fig(svg, brief, "wqs", bx, col_y + 184, col_w, 248, "WQS weights")
    svg.text(bx, col_y + 452, "Mixture models", 13, labels[1], weight="bold")
    svg.text(bx, col_y + 474, "WQS index OR 1.42 (95% CI 1.05–1.93), P = 0.023", 13, labels[1], weight="bold")
    svg.text(bx, col_y + 496, "Top 4 WQS weights sum to 76.6%", 13, ink)
    svg.text(bx, col_y + 516, "These weights are not single-toxicant ORs", 12, muted)
    svg.text(bx, col_y + 538, "BKMR mixture effect positive; CEMA PIP 0.9375", 13, ink)
    svg.text(bx, col_y + 558, "QGC also gave a positive mixture association", 13, ink)
    svg.line(bx, col_y + 572, bx + col_w, col_y + 572, rule, 1.0)
    svg.text(bx, col_y + 594, "Subgroups", 13, labels[1], weight="bold")
    notes = [
        "Age ≤65 y: WQS OR 2.089; interaction P = 0.009",
        "Men: continuous DHBMA OR 3.232; interaction P = 0.014",
        "Current smokers: WQS OR 3.007; interaction P = 0.028",
    ]
    for i, line in enumerate(notes):
        svg.text(bx, col_y + 618 + i * 24, line, 12, ink)

    # ----- C: network first, then bulk DEG, then Venn of 446 up genes and 27 hubs -----
    cx = xs[2]
    _plain_fig(svg, brief, "ppi", cx + 16, col_y + 36, col_w - 32, 214, "PPI")
    svg.text(cx, col_y + 268, "Toxicant and stroke targets share 309 genes", 13, labels[2], weight="bold")
    svg.text(cx, col_y + 290, "PPI: 305 nodes, 2,107 edges, 27 hub targets", 13, ink)
    _plain_fig(svg, brief, "volcano", cx, col_y + 306, 196, 158, "Volcano")
    _plain_fig(svg, brief, "nlrp3", cx + 204, col_y + 306, 196, 158, "NLRP3")
    svg.text(cx + 98, col_y + 476, "700 DEGs", 12, muted, anchor="middle")
    svg.text(cx + 302, col_y + 476, "Blood NLRP3", 12, muted, anchor="middle")
    svg.text(cx, col_y + 498, "Human blood GSE16561, n = 63", 12, ink)
    svg.text(cx, col_y + 516, "NLRP3 log2FC 0.320, P = 5.23e-4", 12, ink)
    _plain_fig(svg, brief, "venn", cx, col_y + 530, 188, 164, "Overlap")
    svg.text(cx + 200, col_y + 562, "A separate overlap:", 12, labels[2], weight="bold")
    svg.text(cx + 200, col_y + 582, "446 upregulated genes", 12, ink)
    svg.text(cx + 200, col_y + 600, "and 27 hub targets", 12, ink)
    svg.text(cx + 200, col_y + 622, "Left 445, shared 1, right 26", 12, ink)
    svg.text(cx + 200, col_y + 644, "Only NLRP3 is shared", 13, footer_raw, weight="bold")

    # ----- D -----
    dx = xs[3]
    _plain_fig(svg, brief, "nlrp3_umap", dx, col_y + 40, col_w, 392, "Nlrp3 UMAP")
    svg.text(dx, col_y + 454, "Mouse MCAO atlas GSE174574", 13, labels[3], weight="bold")
    svg.text(dx, col_y + 476, "50,401 cells, 14 types", 13, ink)
    svg.text(dx, col_y + 500, "1,880 cells express Nlrp3", 14, labels[3], weight="bold")
    svg.text(dx, col_y + 524, "Of all cells: monocyte-derived 3.74%", 13, ink)
    svg.text(dx, col_y + 544, "CNS-associated macrophages 3.49%", 13, ink)
    svg.text(dx, col_y + 568, "Nlrp3 is concentrated in these", 13, ink)
    svg.text(dx, col_y + 588, "monocyte and macrophage populations", 13, ink)
    svg.text(dx, col_y + 614, "Virtual knockout of Nlrp3 perturbed 97 genes", 13, ink)
    svg.text(dx, col_y + 634, "Top perturbed gene: S100a8", 13, ink)
    svg.text(dx, col_y + 658, "MIF–(CD74+CD44) to monocyte-derived cells", 13, ink)
    svg.text(dx, col_y + 684, "These are candidate findings;", 12, muted)
    svg.text(dx, col_y + 704, "causation is not established", 12, muted)
    svg.text(dx, col_y + 728, "Mouse data; human extrapolation needs care", 12, muted)

    svg.line(40, 918, w - 40, 918, footer_raw, 1.2)
    svg.text(
        w / 2,
        946,
        "WQS mixture OR 1.42.  NLRP3 is the only shared candidate target.  In mouse brain, Nlrp3 is highest in monocyte and macrophage cells.",
        14,
        ink,
        anchor="middle",
    )
    svg.text(
        w / 2,
        970,
        "NHANES stroke history. Computational findings need experimental confirmation.",
        13,
        muted,
        anchor="middle",
    )


def header(svg: SVG, theme, title, w):
    svg.rect(0, 0, w, 62, theme["header"])
    svg.rect(0, 62, w, 14, theme["band"])
    svg.text(w / 2, 40, title, 26, "#FFFFFF", anchor="middle", weight="bold")


def layout_three_column(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    """Report reading order: Background → Methods → Results (WQS once in Results)."""
    w, h = svg.w, svg.h
    svg.rect(0, 0, w, h, theme["band"])
    header(svg, theme, brief["title"], w)
    svg.rect(18, 86, w - 36, h - 100, "#FFFFFF", rx=8)

    left_x, mid_x, right_x = 34, 548, 1088
    left_w, mid_w, right_w = 490, 516, 478
    svg.line(534, 108, 534, h - 28, theme["rule"], 1.4, dash="5 6")
    svg.line(1074, 108, 1074, h - 28, theme["rule"], 1.4, dash="5 6")

    # ----- Background: compact question + full Figure 1 -----
    svg.text(left_x + left_w / 2, 114, "Background", 22, theme["header"], anchor="middle", weight="bold")
    b = brief["background"]
    svg.text(left_x + left_w / 2, 140, b.get("exposure_label") or "Exposure", 15, theme["ink"], anchor="middle", weight="bold")
    svg.text(left_x + left_w / 2, 164, "?", 22, theme["accent"], anchor="middle", weight="bold")
    svg.rect(left_x + 56, 176, left_w - 112, 28, theme["chip_b"], rx=3)
    svg.text(left_x + left_w / 2, 195, b.get("topic_a") or "Outcome", 14, theme["ink"], anchor="middle", weight="bold")
    svg.rect(left_x + 56, 210, left_w - 112, 28, theme["chip_a"], rx=3)
    svg.text(left_x + left_w / 2, 229, b.get("topic_b") or "Mechanism", 14, theme["ink"], anchor="middle", weight="bold")
    svg.line(left_x + 40, 250, left_x + left_w - 40, 250, theme["rule"], 1.1, dash="4 5")
    svg.text(left_x + left_w / 2, 272, b.get("population_title") or "Population", 16, theme["header"], anchor="middle", weight="bold")
    # Larger slot so bottom Stroke/Normal boxes are fully visible
    thumb(svg, brief, "flowchart", left_x + 28, 286, left_w - 56, 470, theme, "Cohort selection")
    pop = b.get("population_lines") or []
    yy = 778
    for i, line in enumerate(pop[:3]):
        svg.text(left_x + left_w / 2, yy + i * 24, line, 15, theme["ink"], anchor="middle", weight="bold")
    # design_notes / "not incidence" / Unweighted stay off the figure (Methods only)

    # ----- Methods: screen → mixture models (no WQS; WQS only in Results) → omics -----
    m = brief["methods"]
    svg.text(mid_x + mid_w / 2, 114, "Methods", 22, theme["header"], anchor="middle", weight="bold")
    thumb(svg, brief, "corr", mid_x + 8, 128, 242, 168, theme, m.get("screen_left"))
    thumb(svg, brief, "boruta", mid_x + 262, 128, 242, 168, theme, m.get("screen_right"))
    svg.text(mid_x + 129, 312, m.get("screen_left") or "Exposure correlations", 13, theme["ink"], anchor="middle")
    svg.text(mid_x + 383, 312, m.get("screen_right") or "Boruta screening", 13, theme["ink"], anchor="middle")

    svg.rect(mid_x + 8, 326, mid_w - 16, 26, theme["chip_b"], rx=3)
    assoc_lab = m.get("assoc_title") or "Mixture models"
    for tok in ("(Figure 2)", "(figure 2)", "(Figure2)", "（Figure 2）", "（figure 2）", "Figure 2", "figure 2"):
        assoc_lab = assoc_lab.replace(tok, "")
    assoc_lab = " ".join(assoc_lab.split()).strip() or "Mixture models"
    svg.text(mid_x + mid_w / 2, 344, assoc_lab, 13, theme["ink"], anchor="middle", weight="bold")
    # Mixture / Interactions / BKMR / QGC — WQS reserved for Results only
    model_keys = [
        ("mixture", "Mixture"),
        ("interactions", "Interactions"),
        ("bkmr", "BKMR"),
        ("qgc", "QGC"),
    ]
    tw = 120
    for i, (key, name) in enumerate(model_keys):
        x = mid_x + 10 + i * 126
        thumb(svg, brief, key, x, 362, tw, 128, theme, name)
        svg.text(x + tw / 2, 508, name, 13, theme["ink"], anchor="middle", weight="bold")

    svg.rect(mid_x + 8, 522, mid_w - 16, 26, theme["chip_a"], rx=3)
    svg.text(mid_x + mid_w / 2, 540, m.get("omics_title") or "Network and transcriptomic analyses", 13, theme["ink"], anchor="middle", weight="bold")
    omics = [("ppi", "PPI network"), ("volcano", "Human blood"), ("umap", "Mouse brain")]
    ow = 162
    for i, (key, name) in enumerate(omics):
        x = mid_x + 10 + i * 170
        thumb(svg, brief, key, x, 556, ow, 270, theme, name)
        svg.text(x + ow / 2, 846, name, 13, theme["ink"], anchor="middle")

    # ----- Results: WQS once → NLRP3 -----
    r = brief["results"]
    svg.text(right_x + right_w / 2, 114, "Results", 22, theme["header"], anchor="middle", weight="bold")
    svg.text(right_x + right_w / 2, 140, r.get("hero_title") or "Main association", 14, theme["ink"], anchor="middle", weight="bold")
    thumb(svg, brief, "wqs", right_x + 12, 152, right_w - 24, 300, theme, "WQS weights")
    if r.get("hero_stat"):
        svg.text(right_x + right_w / 2, 472, r["hero_stat"], 16, theme["header"], anchor="middle", weight="bold")

    svg.line(right_x + 24, 490, right_x + right_w - 24, 490, theme["rule"], 1.0, dash="4 5")
    svg.text(right_x + right_w / 2, 514, r.get("target_title") or "Molecular findings", 14, theme["ink"], anchor="middle", weight="bold")
    up = r.get("up_genes")
    hub = r.get("hub_targets")
    bits = []
    if up:
        bits.append(f"{up} upregulated genes")
    if hub:
        bits.append(f"{hub} hub targets")
    if bits:
        svg.text(right_x + right_w / 2, 536, " · ".join(bits), 12, theme["muted"], anchor="middle")
    thumb(svg, brief, "venn", right_x + 12, 548, 228, 268, theme, "Target overlap")
    thumb(svg, brief, "nlrp3", right_x + 248, 548, 218, 268, theme, "NLRP3")
    svg.text(right_x + 126, 836, "Target overlap", 13, theme["ink"], anchor="middle")
    svg.text(right_x + 357, 836, "Blood NLRP3 expression", 13, theme["ink"], anchor="middle")
    note_bits = []
    if r.get("expression_note"):
        note_bits.append(r["expression_note"])
    if r.get("log2fc"):
        note_bits.append(f"log2FC {r['log2fc']}")
    if note_bits:
        svg.text(right_x + right_w / 2, 856, "; ".join(note_bits), 12, theme["muted"], anchor="middle")


def layout_four_quadrant(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    # Keep the same evidence panels; use a 2x2 reading order.
    layout_three_column(svg, brief, theme, root)


def layout_linear_flow(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    layout_three_column(svg, brief, theme, root)


def layout_three_chevron(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    layout_three_column(svg, brief, theme, root)


def layout_stacked(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    layout_three_column(svg, brief, theme, root)


def layout_two_column(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    layout_three_column(svg, brief, theme, root)


def layout_u_flow(svg: SVG, brief: dict, theme: dict, root: Path) -> None:
    layout_three_column(svg, brief, theme, root)


FAMILIES = {
    "four_stage_abcd": (1800, 1000, layout_four_stage),
    "three_column_bmr": (1600, 900, layout_three_column),
    "three_part_columns": (1600, 900, layout_three_column),
    "four_quadrant": (1600, 900, layout_four_quadrant),
    "linear_flow": (1600, 900, layout_linear_flow),
    "three_chevron": (1600, 900, layout_three_chevron),
    "stacked_pipeline": (1600, 900, layout_stacked),
    "two_column_compare": (1600, 900, layout_two_column),
    "u_flow": (1600, 900, layout_u_flow),
    "mechanism_center": (1600, 900, layout_two_column),
    "poster_three_col": (1600, 900, layout_three_column),
    "multipanel_quant": (1600, 900, layout_four_quadrant),
}


def attach_panels(brief: dict, root: Path) -> dict:
    if brief.get("panels"):
        return brief
    panel_dir = root / "Inbox" / "report_figures" / "panels"
    if panel_dir.exists():
        brief = dict(brief)
        brief["panels"] = {p.stem: str(p) for p in panel_dir.glob("*.png")}
    return brief


def render(brief: dict, template: dict, palette: dict, out_svg: Path, root: Path | None = None) -> dict:
    root = root or find_root(out_svg)
    brief = attach_panels(brief, root)
    family = template.get("family") or "four_stage_abcd"
    # Locked stroke report uses the A–D editorial grammar. Other families keep
    # their own canvas and still embed report figures rather than schematic fakes.
    w, h, fn = FAMILIES.get(family, FAMILIES["four_stage_abcd"])
    theme = palette.get("theme") or {}
    svg = SVG(w, h)
    fn(svg, brief, theme, root)
    out_svg.parent.mkdir(parents=True, exist_ok=True)
    svg.save(out_svg)
    meta = {
        "family": family,
        "width": w,
        "height": h,
        "svg": str(out_svg),
        "font": "Times New Roman",
        "panels": brief.get("panels") or {},
        "icons": "iconfont.cn",
    }
    dump_json(out_svg.with_suffix(".layout.json"), meta)
    return meta


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--brief", required=True)
    ap.add_argument("--template", required=True)
    ap.add_argument("--palette", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--root", default=None)
    args = ap.parse_args()
    root = Path(args.root) if args.root else find_root()
    meta = render(
        load_json(Path(args.brief)),
        load_json(Path(args.template)),
        load_json(Path(args.palette)),
        Path(args.out),
        root=root,
    )
    print(meta)


if __name__ == "__main__":
    main()
