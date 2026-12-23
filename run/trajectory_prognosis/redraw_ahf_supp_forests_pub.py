#!/usr/bin/env python3
"""AHF summary_all: redraw Figure S8–S10 as NEJM-style forest tables (match Figure 8).

Also surgically cleans Table S33 quartile rows (remove covariate-as-quartile pollution).
"""
from __future__ import annotations

import html
import math
import re
import subprocess
import textwrap
import warnings
from pathlib import Path

import matplotlib as mpl
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib.lines import Line2D

warnings.filterwarnings("ignore")

SR = Path(
    "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/summary_all"
)
TAB = SR / "Tables"
FIG_PDF = SR / "Figures" / "pdf"
FIG_MD = SR / "Figures" / "image_information"
WS = Path(
    "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/"
    "summary_all_delivery_workspace"
)
RATE_CSV = WS / "20261210_204709/_internal/sodium_correction_rate_mimic.csv"
CROSS_CSV = WS / "_cross_engine/cross_class_patient_level.csv"
ENGINE = Path("/mnt/e/01block/01Block-new-Final")

FIG_PDF.mkdir(parents=True, exist_ok=True)
FIG_MD.mkdir(parents=True, exist_ok=True)

FONT = "Times New Roman"
mpl.rcParams.update(
    {
        "font.family": FONT,
        "font.size": 9,
        "axes.labelsize": 9.5,
        "axes.titlesize": 10.5,
        "xtick.labelsize": 8.5,
        "ytick.labelsize": 8.5,
        "legend.fontsize": 8,
        "pdf.fonttype": 42,
        "ps.fonttype": 42,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.linewidth": 0.8,
    }
)
C_BLUE = "#0072B2"
C_ORANGE = "#D55E00"
C_MUTED = "#6B7280"
C_GRID = "#F8FAFC"


def clean(s) -> str:
    if s is None or (isinstance(s, float) and np.isnan(s)):
        return ""
    t = html.unescape(str(s))
    t = t.replace("\xa0", " ").replace("_", " ")
    t = re.sub(r"\s+", " ", t).strip()
    return t


def parse_hr(s: str):
    s = clean(s).replace("–", "-").replace("—", "-")
    if s in ("", "NE", "-", "—"):
        return None
    m = re.search(r"([0-9.]+)\s*\(\s*([0-9.]+)\s*[,，]\s*([0-9.]+)\s*\)", s)
    if not m:
        return None
    return float(m.group(1)), float(m.group(2)), float(m.group(3))


def parse_p(s: str) -> str:
    s = clean(s)
    if s in ("", "—", "-", "NE"):
        return "—"
    if s.startswith("<") or s.startswith(">"):
        return s
    try:
        v = float(s)
        if v < 0.001:
            return "<0.001"
        if v > 0.999:
            return ">0.999"
        return f"{v:.3f}"
    except Exception:
        return s


def fmt_hr(hr, lo, hi) -> str:
    return f"{hr:.3f} ({lo:.3f}–{hi:.3f})"


def save_pdf(fig, path: Path):
    fig.savefig(path, format="pdf", bbox_inches="tight", pad_inches=0.08)
    plt.close(fig)


def write_md(stem: str, face: str, ctx: str):
    (FIG_MD / f"{stem}.md").write_text(
        f"# {stem}\n\n## 图面说明\n\n{face}\n\n## 分析上下文\n\n{ctx}\n",
        encoding="utf-8",
    )


def read_table(name: str) -> pd.DataFrame:
    df = pd.read_excel(TAB / name, header=1, engine="openpyxl")
    c0 = df.columns[0]
    df = df[df[c0].notna()].copy()
    # drop footnote prose rows (long first cell, mostly NA elsewhere)
    mask = df.iloc[:, 1:].notna().any(axis=1)
    df = df[mask].copy()
    return df


def draw_nejm_forest(
    rows: list[dict],
    out_path: Path,
    *,
    hr_min: float,
    hr_max: float,
    ticks: list[float],
    footnote: str,
    legend_items: list[tuple[str, str]] | None = None,
    figsize_w: float = 10.8,
    show_n: bool = True,
    header_lab: str = "Subgroup / contrast",
):
    n_rows = len(rows)
    fig_h = 1.28 + n_rows * 0.34
    fig, ax = plt.subplots(figsize=(figsize_w, fig_h + 0.28))
    ax.set_xlim(0, 1)
    ax.set_ylim(-1.2, n_rows + 0.8)
    ax.invert_yaxis()
    ax.axis("off")

    if show_n:
        x_lab, x_n, x_hr, x_p, x_f0, x_f1 = 0.01, 0.40, 0.52, 0.68, 0.76, 0.985
    else:
        # match Figure 8 column anchors
        x_lab, x_n, x_hr, x_p, x_f0, x_f1 = 0.01, None, 0.46, 0.66, 0.74, 0.98

    ax.text(x_lab, -0.85, header_lab, fontsize=9, fontweight="bold", va="center")
    if show_n:
        ax.text(x_n, -0.85, "N (events)", fontsize=9, fontweight="bold", va="center", ha="center")
    ax.text(x_hr, -0.85, "HR (95% CI)", fontsize=9, fontweight="bold", va="center", ha="center")
    ax.text(x_p, -0.85, "P", fontsize=9, fontweight="bold", va="center", ha="center")
    ax.text(
        (x_f0 + x_f1) / 2,
        -0.85,
        "Hazard ratio",
        fontsize=9,
        fontweight="bold",
        va="center",
        ha="center",
    )
    ax.plot([0.01, 0.99], [-0.45, -0.45], color="#111827", lw=1.0, clip_on=False)

    def xmap(v: float) -> float:
        v = min(max(v, hr_min), hr_max)
        return x_f0 + (math.log(v) - math.log(hr_min)) / (math.log(hr_max) - math.log(hr_min)) * (
            x_f1 - x_f0
        )

    xref = xmap(1.0)
    ax.plot([xref, xref], [-0.2, n_rows - 0.55], color="#9CA3AF", lw=0.8, ls="--", clip_on=False)

    for i, r in enumerate(rows):
        y = i
        if (not r["is_header"]) and i % 2 == 0:
            ax.axhspan(y - 0.42, y + 0.42, color=C_GRID, zorder=0)
        if r["is_header"]:
            ax.text(x_lab, y, r["label"], fontsize=9, fontweight="bold", va="center", color="#111827")
            continue
        ax.text(x_lab, y, r["label"], fontsize=8.4, va="center", color="#1F2937")
        if show_n:
            ax.text(x_n, y, r.get("n_txt", ""), fontsize=8.2, va="center", ha="center", family=FONT)
        ax.text(x_hr, y, r["hr_txt"], fontsize=8.3, va="center", ha="center", family=FONT)
        ax.text(x_p, y, r["p_txt"], fontsize=8.3, va="center", ha="center", family=FONT)
        if r.get("HR") is not None and np.isfinite(r["HR"]):
            lo, hi, hr = r["LCL"], r["UCL"], r["HR"]
            lo_c, hi_c = max(lo, hr_min), min(hi, hr_max)
            col = r.get("color", C_BLUE)
            ax.plot([xmap(lo_c), xmap(hi_c)], [y, y], color=col, lw=1.35, solid_capstyle="round", zorder=3)
            ax.plot(
                xmap(hr),
                y,
                "o",
                color=col,
                ms=5.2,
                zorder=4,
                markeredgecolor="white",
                markeredgewidth=0.6,
            )
            if lo < hr_min:
                ax.annotate(
                    "",
                    xy=(x_f0, y),
                    xytext=(x_f0 + 0.015, y),
                    arrowprops=dict(arrowstyle="<-", color=col, lw=1.0),
                )
            if hi > hr_max:
                ax.annotate(
                    "",
                    xy=(x_f1, y),
                    xytext=(x_f1 - 0.015, y),
                    arrowprops=dict(arrowstyle="<-", color=col, lw=1.0),
                )

    ax.text(
        (x_f0 + x_f1) / 2,
        n_rows + 0.22,
        "Lower risk ←                    → Higher risk",
        ha="center",
        va="bottom",
        fontsize=7.4,
        color=C_MUTED,
    )
    for tv in ticks:
        if hr_min <= tv <= hr_max:
            ax.text(
                xmap(tv),
                n_rows + 0.72,
                f"{tv:g}",
                ha="center",
                va="top",
                fontsize=7.5,
                color="#4B5563",
            )

    if legend_items:
        handles = [
            Line2D([0], [0], marker="o", color=c, lw=1.3, markersize=5.5, label=lab)
            for lab, c in legend_items
        ]
        ax.legend(
            handles=handles,
            loc="lower left",
            bbox_to_anchor=(0.01, -0.02),
            frameon=False,
            ncol=len(handles),
            fontsize=8,
        )

    ax.set_ylim(n_rows + 0.92, -1.25)
    fig.tight_layout(rect=[0.01, 0.045, 0.99, 0.99])
    fig.text(0.01, 0.012, footnote, fontsize=7.2, color=C_MUTED, transform=fig.transFigure)
    save_pdf(fig, out_path)


# =============================================================================
# Figure S8 — subgroup forest from Table S29 (MIMIC)
# =============================================================================
s29 = read_table("Table S29. Subgroup associations of eGFR class among Sodium class 2.xlsx")
s29.columns = [clean(c) for c in s29.columns]
m = s29[s29["Cohort"].astype(str).str.fullmatch("MIMIC", na=False)].copy()

rows_s8: list[dict] = []



def _as_int(x):
    if x is None or (isinstance(x, float) and pd.isna(x)) or (isinstance(x, str) and not str(x).strip()):
        return None
    if pd.isna(x):
        return None
    return int(float(str(x).replace(",", "").strip()))

def add_est_row(label, n, events, hr_cell, p_cell, color=C_BLUE):
    hr = parse_hr(hr_cell)
    n_i = _as_int(n)
    e_i = _as_int(events)
    n_txt = f"{n_i:,} ({e_i:,})" if n_i is not None and e_i is not None else ""
    if hr is None:
        rows_s8.append(
            {
                "is_header": False,
                "label": label,
                "n_txt": n_txt,
                "hr_txt": "NE" if clean(hr_cell) in ("", "NE") else clean(hr_cell),
                "p_txt": parse_p(p_cell),
                "HR": None,
                "LCL": None,
                "UCL": None,
            }
        )
        return
    rows_s8.append(
        {
            "is_header": False,
            "label": label,
            "n_txt": n_txt,
            "hr_txt": fmt_hr(*hr),
            "p_txt": parse_p(p_cell),
            "HR": hr[0],
            "LCL": hr[1],
            "UCL": hr[2],
            "color": color,
        }
    )


rows_s8.append({"is_header": True, "label": "Overall"})
ov = m[m["Subgroup"].astype(str).str.contains("Overall", na=False)].iloc[0]
add_est_row("    eGFR class 1 vs 2 (Sodium class 2)", ov["N"], ov["Events"], ov["HR (95% CI)"], ov["P"])

for key, header in [
    ("CKD", "CKD"),
    ("Diabetes", "Diabetes"),
    ("CRRT", "CRRT"),
    ("Admission Sodium tertile", "Admission sodium tertile"),
]:
    sub = m[m["Subgroup"].astype(str) == key]
    if sub.empty:
        continue
    rows_s8.append({"is_header": True, "label": header})
    for _, r in sub.iterrows():
        lab = clean(r["Level"]).replace("Admission Sodium ", "")
        add_est_row(f"    {lab}", r["N"], r["Events"], r["HR (95% CI)"], r["P"])

adj = m[m["Subgroup"].astype(str).str.contains("CRRT-adjusted", na=False)]
if not adj.empty:
    r = adj.iloc[0]
    rows_s8.append({"is_header": True, "label": "CRRT-adjusted model"})
    add_est_row(
        "    eGFR class 1 vs 2 (adjusted for CRRT)",
        r["N"],
        r["Events"],
        r["HR (95% CI)"],
        r["P"],
    )

inter = m[m["Subgroup"].astype(str).str.contains("Interaction", na=False)]
if not inter.empty:
    rows_s8.append({"is_header": True, "label": "Interaction P (likelihood ratio)"})
    for _, r in inter.iterrows():
        lab = (
            clean(r["Level"])
            .replace("eGFR class × ", "")
            .replace("eGFR class x ", "")
        )
        rows_s8.append(
            {
                "is_header": False,
                "label": f"    {lab}",
                "n_txt": f"{_as_int(r['N']):,} ({_as_int(r['Events']):,})",
                "hr_txt": "—",
                "p_txt": parse_p(r["P"]),
                "HR": None,
                "LCL": None,
                "UCL": None,
            }
        )

lcls = [r["LCL"] for r in rows_s8 if r.get("LCL") is not None]
ucls = [r["UCL"] for r in rows_s8 if r.get("UCL") is not None]
hr_min = min(0.4, min(lcls) * 0.90) if lcls else 0.4
hr_max = max(6.0, max(ucls) * 1.05) if ucls else 6.0

draw_nejm_forest(
    rows_s8,
    FIG_PDF / "Figure S8. Subgroup associations of eGFR class.pdf",
    hr_min=hr_min,
    hr_max=hr_max,
    ticks=[0.5, 1, 1.5, 2, 3, 4, 5],
    footnote=(
        "Contrast: eGFR trajectory class 1 vs 2 among Sodium class 2 (MIMIC). "
        "Adjustment: APSIII, CHARLSON, Weight, HR (CRRT-adjusted row also includes CRRT). "
        "Interaction P from nested likelihood-ratio tests. See Table S29."
    ),
    legend_items=[("Adjusted Cox", C_BLUE)],
    header_lab="Subgroup / contrast",
)
write_md(
    "Figure S8. Subgroup associations of eGFR class",
    "表格式亚组森林图，版式对齐主文 Figure 8：左列为分层与水平，中列为 N（事件）、"
    "HR（95% CI）与 P，右列为对数尺度森林。对比为 Sodium class 2 内 eGFR class 1 vs 2；"
    "含 Overall、CKD、糖尿病、CRRT、入院钠三分位、CRRT 校正模型及交互 P。"
    "CRRT Yes 层 HR<1，已在表中如实列出。",
    "- 暴露：eGFR 轨迹类（限 Sodium class 2）\n"
    "- 结局：入院锚定 28 天院内死亡\n"
    "- 数据库：MIMIC；与 Table S29 同源\n"
    "- 调整：APSIII、CHARLSON、Weight、HR",
)


# =============================================================================
# Figure S9 — 7d / 28d / Fine-Gray
# =============================================================================
s30 = read_table("Table S30. Associations with 7-day in-hospital death.xlsx")
s30.columns = [clean(c) for c in s30.columns]
s31 = read_table(
    "Table S31. Fine-Gray sensitivity for in-hospital death with discharge competing.xlsx"
)
s31.columns = [clean(c) for c in s31.columns]

m30 = s30[s30["Cohort"].astype(str).str.fullmatch("MIMIC", na=False)].copy()
rows_s9: list[dict] = []


def add_s9(label, n, events, hr_cell, p_cell, color=C_BLUE):
    hr = parse_hr(hr_cell)
    n_txt = f"{_as_int(n):,} ({_as_int(events):,})"
    rows_s9.append(
        {
            "is_header": False,
            "label": label,
            "n_txt": n_txt,
            "hr_txt": fmt_hr(*hr) if hr else "NE",
            "p_txt": parse_p(p_cell),
            "HR": None if hr is None else hr[0],
            "LCL": None if hr is None else hr[1],
            "UCL": None if hr is None else hr[2],
            "color": color,
        }
    )


rows_s9.append({"is_header": True, "label": "Secondary endpoint"})
r7 = m30[
    m30["Endpoint"].astype(str).str.contains("7-day", na=False)
    & m30["Contrast"].astype(str).str.contains("eGFR class 1 vs 2", na=False)
].iloc[0]
add_s9("    7-day in-hospital death (Cox)", r7["N"], r7["Events"], r7["HR (95% CI)"], r7["P"])

rows_s9.append({"is_header": True, "label": "Primary endpoint"})
r28 = m30[
    m30["Endpoint"].astype(str).str.contains("28-day", na=False)
    & m30["Contrast"].astype(str).str.contains("eGFR class 1 vs 2", na=False)
].iloc[0]
add_s9("    28-day in-hospital mortality (Cox)", r28["N"], r28["Events"], r28["HR (95% CI)"], r28["P"])

rows_s9.append({"is_header": True, "label": "Competing-risk sensitivity"})
eff_col = [c for c in s31.columns if "Effect" in c or "HR" in c][0]
death_col = [c for c in s31.columns if "death" in c.lower()][0]
fg = s31[
    s31["Cohort"].astype(str).str.fullmatch("MIMIC", na=False)
    & s31["Model"].astype(str).str.contains("Fine-Gray", na=False)
].iloc[0]
add_s9(
    "    Fine-Gray sHR (discharge competing)",
    fg["N"],
    fg[death_col],
    fg[eff_col],
    fg["P"],
    color=C_ORANGE,
)

draw_nejm_forest(
    rows_s9,
    FIG_PDF / "Figure S9. Secondary endpoint and competing-risk sensitivity.pdf",
    hr_min=0.8,
    hr_max=8.0,
    ticks=[1, 1.5, 2, 3, 4, 5, 6, 8],
    footnote=(
        "Contrast: eGFR class 1 vs 2 among Sodium class 2 (MIMIC). "
        "Blue = Cox; orange = Fine-Gray subdistribution HR with live discharge as competing event. "
        "Adjustment: APSIII, CHARLSON, Weight, HR. See Tables S30–S31."
    ),
    legend_items=[("Cox", C_BLUE), ("Fine-Gray", C_ORANGE)],
    figsize_w=10.2,
    header_lab="Endpoint / contrast",
)
write_md(
    "Figure S9. Secondary endpoint and competing-risk sensitivity",
    "表格式森林图，版式对齐主文 Figure 8：左列表头为 Endpoint / contrast。同一 eGFR class 对比下，并列 7 天院内死亡 Cox、"
    "主终点 28 天院内死亡 Cox 与 Fine-Gray（院内死亡，出院竞争）亚分布 HR。蓝点为 Cox，橙点为 Fine-Gray。",
    "- 暴露：eGFR 轨迹类（限 Sodium class 2）\n"
    "- 结局：主终点为入院锚定 28 天院内死亡；副终点为 7 天院内死亡\n"
    "- 数据库：MIMIC；与 Table S30–S31 同源\n"
    "- 调整：APSIII、CHARLSON、Weight、HR",
)


# =============================================================================
# Figure S10 from locked Table S33 (do not refit; keep published HR strings)
# =============================================================================
s33 = read_table("Table S33. Sodium correction rate sensitivity in the derivation cohort.xlsx")
s33.columns = [clean(c) for c in s33.columns]
cox33 = s33[s33["Section"].astype(str).str.contains("Cox", na=False)].copy()


def _s33_row(substr: str):
    hit = cox33[cox33["Model"].astype(str).str.contains(substr, na=False, regex=False)]
    if hit.empty:
        raise SystemExit(f"Table S33 missing row: {substr}")
    return hit.iloc[0]


rows_s10: list[dict] = []
rows_s10.append({"is_header": True, "label": "Continuous rate"})
for lab, key in [
    ("    Per 1 mmol/L per day", "per 1 mmol/L/day"),
    ("    Per 1 mmol/L per day (+ Sodium class)", "Sodium class"),
]:
    r = _s33_row(key)
    hr = parse_hr(r["HR (95% CI)"])
    rows_s10.append(
        {
            "is_header": False,
            "label": lab,
            "n_txt": f"{_as_int(r['N']):,} ({_as_int(r['Events']):,})",
            "hr_txt": fmt_hr(*hr),
            "p_txt": parse_p(r["P"]),
            "HR": hr[0],
            "LCL": hr[1],
            "UCL": hr[2],
            "color": C_BLUE,
        }
    )
rows_s10.append({"is_header": True, "label": "Quartiles vs Q1 (lowest rate)"})
for lab, key in [("Q2", "Q2 vs Q1"), ("Q3", "Q3 vs Q1"), ("Q4 (highest)", "Q4 vs Q1")]:
    r = _s33_row(key)
    hr = parse_hr(r["HR (95% CI)"])
    rows_s10.append(
        {
            "is_header": False,
            "label": f"    {lab}",
            "n_txt": f"{_as_int(r['N']):,} ({_as_int(r['Events']):,})",
            "hr_txt": fmt_hr(*hr),
            "p_txt": parse_p(r["P"]),
            "HR": hr[0],
            "LCL": hr[1],
            "UCL": hr[2],
            "color": C_BLUE,
        }
    )

q_row = s33[s33["Model"].astype(str).str.contains("cutpoint", na=False)].iloc[0]
qtxt = clean(q_row["HR (95% CI)"])
draw_nejm_forest(
    rows_s10,
    FIG_PDF / "Figure S10. Sodium correction rate quartile associations.pdf",
    hr_min=0.7,
    hr_max=1.6,
    ticks=[0.8, 1, 1.2, 1.4, 1.6],
    footnote=(
        f"48-hour sodium correction rate; quartile cutpoints {qtxt} mmol/L per day. "
        "Sensitivity only; not in the primary adjustment set. "
        "Adjustment: APSIII, CHARLSON, Weight, HR. MIMIC derivation. See Table S33."
    ),
    legend_items=[("Adjusted Cox", C_BLUE)],
    figsize_w=10.2,
    header_lab="Exposure / contrast",
)
write_md(
    "Figure S10. Sodium correction rate quartile associations",
    "表格式森林图，版式对齐主文 Figure 8：连续纠钠速率（每 1 mmol/L/日；及额外校正 Sodium class）"
    "与 Q2–Q4 相对 Q1 的校正 HR。左列表头为 Exposure / contrast。敏感性分析，不进入主调整集。",
    "- 暴露：48 小时纠钠速率（日钠序列）\n"
    "- 结局：入院锚定 28 天院内死亡\n"
    "- 数据库：MIMIC；与 Table S33 同源\n"
    f"- 四分位切点：{qtxt} mmol/L per day",
)

# =============================================================================
# Figure S7 — two-panel exploratory forest, Figure 8 column grammar
# =============================================================================
t3 = read_table("Table 3. Primary joint and eGFR focused associations.xlsx")
t3.columns = [clean(c) for c in t3.columns]
s22 = read_table("Table S22. Exploratory sparse class Cox and Firth estimates.xlsx")
s22.columns = [clean(c) for c in s22.columns]


def _lookup(df, contrast_sub, estimator_sub=None):
    hit = df[df["Contrast"].astype(str).str.contains(contrast_sub, na=False, regex=False)]
    if estimator_sub:
        hit = hit[hit["Estimator"].astype(str).str.contains(estimator_sub, na=False, regex=False)]
    if hit.empty:
        raise SystemExit(f"missing contrast {contrast_sub} / {estimator_sub}")
    return hit.iloc[0]


def _panel_rows(specs):
    rows = []
    for spec in specs:
        if spec.get("header"):
            rows.append({"is_header": True, "label": spec["label"]})
            continue
        r = spec["row"]
        hr = parse_hr(r["HR (95% CI)"])
        rows.append(
            {
                "is_header": False,
                "label": spec["label"],
                "hr_txt": fmt_hr(*hr),
                "p_txt": parse_p(r["P"]),
                "HR": hr[0],
                "LCL": hr[1],
                "UCL": hr[2],
                "color": C_ORANGE if "Firth" in str(r["Estimator"]) else C_BLUE,
            }
        )
    return rows


left_rows = _panel_rows(
    [
        {"header": True, "label": "Collapsed joint (adjusted)"},
        {
            "label": "eGFR class 1 vs both class 2",
            "row": _lookup(t3, "eGFR class 1 (Sodium class 2) vs both class 2", "Adjusted"),
        },
        {
            "label": "Sodium class 1 vs both class 2",
            "row": _lookup(t3, "Sodium class 1 (any eGFR) vs both class 2", "Adjusted"),
        },
        {"header": True, "label": "Firth collapsed"},
        {
            "label": "eGFR class 1 vs both class 2",
            "row": _lookup(t3, "eGFR class 1 (Sodium class 2) vs both class 2", "Firth"),
        },
        {
            "label": "Sodium class 1 vs both class 2",
            "row": _lookup(t3, "Sodium class 1 (any eGFR) vs both class 2", "Firth"),
        },
    ]
)
# read_table drops section-only rows, so S22 estimate order is locked:
# mutual Sodium, mutual eGFR, Sodium alone, Firth Sodium, then collapsed rows.
if len(s22) < 4:
    raise SystemExit("Table S22 has fewer estimate rows than expected")
right_rows = _panel_rows(
    [
        {"label": "Sodium class 1 vs 2 (mutual)", "row": s22.iloc[0]},
        {"label": "eGFR class 1 vs 2 (mutual)", "row": s22.iloc[1]},
        {"label": "Sodium class 1 vs 2 (alone)", "row": s22.iloc[2]},
        {"label": "Firth Sodium class 1 vs 2", "row": s22.iloc[3]},
    ]
)
locked_right = ["8.912", "2.825", "11.300", "13.582"]
got_right = [f"{r['HR']:.3f}" for r in right_rows if not r["is_header"]]
if got_right != locked_right:
    raise SystemExit(f"S7 right panel drifted from Table S22: {got_right}")
locked_left = ["3.133", "16.870", "4.288", "22.253"]
got_left = [f"{r['HR']:.3f}" for r in left_rows if not r["is_header"]]
if got_left != locked_left:
    raise SystemExit(f"S7 left panel drifted from Table 3: {got_left}")


def draw_s7_panel(ax, rows, title, hr_min, hr_max, ticks):
    n_rows = len(rows)
    ax.set_xlim(0, 1)
    ax.set_ylim(n_rows + 0.85, -1.35)
    ax.axis("off")
    ax.set_title(title, loc="left", fontweight="bold", fontsize=10, pad=8)
    x_lab, x_hr, x_p, x_f0, x_f1 = 0.01, 0.46, 0.68, 0.76, 0.99
    ax.text(x_lab, -0.85, "Contrast", fontsize=8.5, fontweight="bold", va="center")
    ax.text(x_hr, -0.85, "HR (95% CI)", fontsize=8.5, fontweight="bold", va="center", ha="center")
    ax.text(x_p, -0.85, "P", fontsize=8.5, fontweight="bold", va="center", ha="center")
    ax.text((x_f0 + x_f1) / 2, -0.85, "Hazard ratio", fontsize=8.5, fontweight="bold", va="center", ha="center")
    ax.plot([0.01, 0.99], [-0.48, -0.48], color="#111827", lw=0.9, clip_on=False)

    def xmap(v):
        v = min(max(v, hr_min), hr_max)
        return x_f0 + (math.log(v) - math.log(hr_min)) / (math.log(hr_max) - math.log(hr_min)) * (x_f1 - x_f0)

    xref = xmap(1.0)
    ax.plot([xref, xref], [-0.25, n_rows - 0.55], color="#9CA3AF", lw=0.7, ls="--", clip_on=False)
    for i, r in enumerate(rows):
        y = i
        if r["is_header"]:
            ax.text(x_lab, y, r["label"], fontsize=8.2, fontweight="bold", va="center")
            continue
        if i % 2 == 0:
            ax.axhspan(y - 0.38, y + 0.38, color=C_GRID, zorder=0)
        ax.text(x_lab, y, r["label"], fontsize=7.6, va="center")
        ax.text(x_hr, y, r["hr_txt"], fontsize=7.4, va="center", ha="center", family=FONT)
        ax.text(x_p, y, r["p_txt"], fontsize=7.4, va="center", ha="center", family=FONT)
        col = r["color"]
        lo_c, hi_c = max(r["LCL"], hr_min), min(r["UCL"], hr_max)
        ax.plot([xmap(lo_c), xmap(hi_c)], [y, y], color=col, lw=1.25, solid_capstyle="round", zorder=3)
        ax.plot(xmap(r["HR"]), y, "o", color=col, ms=4.6, zorder=4, markeredgecolor="white", markeredgewidth=0.5)
    for tv in ticks:
        if hr_min <= tv <= hr_max:
            ax.text(xmap(tv), n_rows + 0.28, f"{tv:g}", ha="center", va="top", fontsize=7.0, color="#4B5563")


fig, axes = plt.subplots(1, 2, figsize=(10.8, 4.15))
draw_s7_panel(axes[0], left_rows, "A  Collapsed joint contrasts", 0.8, 36, [1, 2, 5, 10, 20, 30])
draw_s7_panel(axes[1], right_rows, "B  Sparse class contrasts", 0.8, 20, [1, 2, 5, 10, 20])
handles = [
    Line2D([0], [0], marker="o", color=C_BLUE, lw=1.2, markersize=5, label="Cox"),
    Line2D([0], [0], marker="o", color=C_ORANGE, lw=1.2, markersize=5, label="Firth"),
]
fig.legend(handles=handles, loc="lower left", bbox_to_anchor=(0.06, 0.045), frameon=False, ncol=2, fontsize=8)
fig.text(
    0.01,
    0.012,
    "Exploratory. Large HRs for Sodium class 1 reflect rarity; primary inference uses Figure 8. Values match Table 3 and Table S22.",
    fontsize=7.1,
    color=C_MUTED,
)
fig.tight_layout(rect=[0.01, 0.08, 0.99, 0.98])
save_pdf(fig, FIG_PDF / "Figure S7. Exploratory cross association forest including sparse contrasts.pdf")
write_md(
    "Figure S7. Exploratory cross association forest including sparse contrasts",
    "双面板表格式森林，列结构对齐主文 Figure 8：Contrast、HR（95% CI）、P、对数尺度 Hazard ratio。"
    "A 为合并组调整 Cox 与 Firth；B 为稀疏类别对比。蓝点 Cox，橙点 Firth。"
    "A 横轴上限覆盖 Firth 上限 30.239；B 横轴上限 20。",
    "- 暴露：Sodium 与 eGFR 轨迹类别\n"
    "- 结局：入院锚定 28 天院内死亡\n"
    "- 样本量：MIMIC 发现集 n=4,763\n"
    "- 与 Table 3、Table S22 同源",
)

print("OK: redrawn Figure S7, S8, S9, S10 from locked tables")
raise SystemExit(0)

# legacy refit block retained below but not executed
r_code = textwrap.dedent(
    f"""
    suppressPackageStartupMessages({{ library(survival) }})
    rate <- read.csv("{RATE_CSV}", stringsAsFactors=FALSE)
    cross <- read.csv("{CROSS_CSV}", stringsAsFactors=FALSE)
    rate$subject_id <- as.character(rate$subject_id)
    cross$subject_id <- as.character(cross$subject_id)
    d <- merge(cross, rate[, c("subject_id","corr_rate_48h")], by="subject_id", all.x=TRUE)
    keep <- is.finite(d$corr_rate_48h) & complete.cases(d[, c("surv_time","surv_event","APSIII","CHARLSON","Weight","HR")])
    d <- d[keep, , drop=FALSE]
    qs <- as.numeric(quantile(d$corr_rate_48h, c(0.25, 0.5, 0.75), na.rm=TRUE))
    d$rate_q <- cut(
      d$corr_rate_48h,
      breaks=c(-Inf, qs[1], qs[2], qs[3], Inf),
      labels=c("Q1","Q2","Q3","Q4"),
      include.lowest=TRUE
    )
    d$rate_q <- factor(d$rate_q, levels=c("Q1","Q2","Q3","Q4"))
    d$clsNa1 <- as.integer(as.character(d$class_Sodium) == "1")
    cov <- "APSIII + CHARLSON + Weight + HR"
    fmt <- function(fit, term) {{
      sm <- summary(fit)$coefficients
      rn <- rownames(sm)
      hit <- which(rn == term)
      if (!length(hit)) hit <- grep(term, rn, fixed=TRUE)
      if (!length(hit)) stop(paste("term not found:", term, "in", paste(rn, collapse=",")))
      b <- sm[hit[1], "coef"]; se <- sm[hit[1], "se(coef)"]; p <- sm[hit[1], "Pr(>|z|)"]
      sprintf("%.8f,%.8f,%.8f,%.8f", exp(b), exp(b - 1.96 * se), exp(b + 1.96 * se), p)
    }}
    f1 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ corr_rate_48h + ", cov)), data=d)
    f2 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ rate_q + ", cov)), data=d)
    f3 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ corr_rate_48h + clsNa1 + ", cov)), data=d)
    # also per 1 SD
    d$rate_sd <- as.numeric(scale(d$corr_rate_48h))
    f1sd <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ rate_sd + ", cov)), data=d)
    iq <- quantile(d$corr_rate_48h, c(0.25, 0.75), na.rm=TRUE)
    med <- median(d$corr_rate_48h, na.rm=TRUE)
    vals <- c(
      fmt(f1, "corr_rate_48h"),
      fmt(f1sd, "rate_sd"),
      fmt(f2, "rate_qQ2"),
      fmt(f2, "rate_qQ3"),
      fmt(f2, "rate_qQ4"),
      fmt(f3, "corr_rate_48h")
    )
    writeLines(vals, "/tmp/ahf_s10_hr.txt")
    writeLines(
      sprintf(
        "n=%d;events=%d;q=%.6f/%.6f/%.6f;med=%.6f;iqr_lo=%.6f;iqr_hi=%.6f;N_cross=%d",
        nrow(d), sum(d$surv_event), qs[1], qs[2], qs[3], med, iq[1], iq[2], nrow(cross)
      ),
      "/tmp/ahf_s10_meta.txt"
    )
    """
)
subprocess.check_call(["Rscript", "-e", r_code])
hr_lines = Path("/tmp/ahf_s10_hr.txt").read_text().strip().splitlines()
meta = Path("/tmp/ahf_s10_meta.txt").read_text().strip()
mn = re.search(
    r"n=(\d+);events=(\d+);q=([-\d.]+)/([-\d.]+)/([-\d.]+);med=([-\d.]+);iqr_lo=([-\d.]+);iqr_hi=([-\d.]+);N_cross=(\d+)",
    meta,
)
n_all, ev_all = int(mn.group(1)), int(mn.group(2))
qcuts = (float(mn.group(3)), float(mn.group(4)), float(mn.group(5)))
med, iqr_lo, iqr_hi = float(mn.group(6)), float(mn.group(7)), float(mn.group(8))
n_cross = int(mn.group(9))


def unpack(line: str):
    a, b, c, p = [float(x) for x in line.split(",")]
    return a, b, c, p


rows_s10: list[dict] = []
rows_s10.append({"is_header": True, "label": "Continuous rate"})
hr, lo, hi, p = unpack(hr_lines[0])
rows_s10.append(
    {
        "is_header": False,
        "label": "    Per 1 mmol/L per day",
        "n_txt": f"{n_all:,} ({ev_all:,})",
        "hr_txt": fmt_hr(hr, lo, hi),
        "p_txt": parse_p(str(p)),
        "HR": hr,
        "LCL": lo,
        "UCL": hi,
        "color": C_BLUE,
    }
)
hr, lo, hi, p = unpack(hr_lines[5])
rows_s10.append(
    {
        "is_header": False,
        "label": "    Per 1 mmol/L per day (+ Sodium class)",
        "n_txt": f"{n_all:,} ({ev_all:,})",
        "hr_txt": fmt_hr(hr, lo, hi),
        "p_txt": parse_p(str(p)),
        "HR": hr,
        "LCL": lo,
        "UCL": hi,
        "color": C_BLUE,
    }
)
rows_s10.append({"is_header": True, "label": "Quartiles vs Q1 (lowest rate)"})
for lab, line in zip(["Q2", "Q3", "Q4 (highest)"], hr_lines[2:5]):
    hr, lo, hi, p = unpack(line)
    rows_s10.append(
        {
            "is_header": False,
            "label": f"    {lab}",
            "n_txt": f"{n_all:,} ({ev_all:,})",
            "hr_txt": fmt_hr(hr, lo, hi),
            "p_txt": parse_p(str(p)),
            "HR": hr,
            "LCL": lo,
            "UCL": hi,
            "color": C_BLUE,
        }
    )

draw_nejm_forest(
    rows_s10,
    FIG_PDF / "Figure S10. Sodium correction rate quartile associations.pdf",
    hr_min=0.7,
    hr_max=1.6,
    ticks=[0.8, 1, 1.2, 1.4, 1.6],
    footnote=(
        f"48-hour sodium correction rate; quartile cutpoints "
        f"{qcuts[0]:.2f} / {qcuts[1]:.2f} / {qcuts[2]:.2f} mmol/L per day. "
        "Sensitivity only; not in the primary adjustment set. "
        "Adjustment: APSIII, CHARLSON, Weight, HR. MIMIC derivation. See Table S33."
    ),
    legend_items=[("Adjusted Cox", C_BLUE)],
    figsize_w=10.2,
)
write_md(
    "Figure S10. Sodium correction rate quartile associations",
    "NEJM 表格式森林图（与主文 Figure 8 同版式）：连续纠钠速率（每 1 mmol/L/日；及额外校正 Sodium class）"
    "与 Q2–Q4 相对 Q1 的校正 HR。敏感性分析，不进入主调整集。",
    "- 暴露：48 小时纠钠速率（日钠序列）\n"
    "- 结局：入院锚定 28 天院内死亡\n"
    "- 数据库：MIMIC；与 Table S33 同源\n"
    f"- 四分位切点：{qcuts[0]:.2f} / {qcuts[1]:.2f} / {qcuts[2]:.2f} mmol/L per day",
)

# Clean Table S33 (counts in N column — bare "3" in HR col becomes 3.000 via pub_digits)
s33_rows = [
    {
        "Section": "Distribution",
        "Model": "Analytic N with computable 48h rate",
        "N": f"{n_all:,}",
        "Events": "",
        "HR (95% CI)": "—",
        "P": "—",
    },
    {
        "Section": "Distribution",
        "Model": "Excluded (missing day-1 or follow-up Na)",
        "N": str(n_cross - n_all),
        "Events": "",
        "HR (95% CI)": "—",
        "P": "—",
    },
    {
        "Section": "Distribution",
        "Model": "Median rate (IQR), mmol/L per day",
        "N": "",
        "Events": "",
        "HR (95% CI)": f"{med:.3f} ({iqr_lo:.3f}, {iqr_hi:.3f})",
        "P": "—",
    },
    {
        "Section": "Distribution",
        "Model": "Q1 / Q2 / Q3 cutpoints",
        "N": "",
        "Events": "",
        "HR (95% CI)": f"{qcuts[0]:.3f} / {qcuts[1]:.3f} / {qcuts[2]:.3f}",
        "P": "—",
    },
]
labels = [
    ("Continuous correction rate (per 1 mmol/L/day)", hr_lines[0]),
    ("Continuous correction rate (per 1 SD)", hr_lines[1]),
    ("Quartile Q2 vs Q1", hr_lines[2]),
    ("Quartile Q3 vs Q1", hr_lines[3]),
    ("Quartile Q4 vs Q1", hr_lines[4]),
    ("Rate per 1 mmol/L/day + Sodium class 1 + covariates", hr_lines[5]),
]
for lab, line in labels:
    hr, lo, hi, p = unpack(line)
    s33_rows.append(
        {
            "Section": "Cox associations (28-day in-hospital mortality)",
            "Model": lab,
            "N": f"{n_all:,}",
            "Events": str(ev_all),
            "HR (95% CI)": f"{hr:.3f} ({lo:.3f}, {hi:.3f})",
            "P": parse_p(str(p)),
        }
    )

csv33 = Path("/tmp/ahf_s33_clean.csv")
pd.DataFrame(s33_rows).to_csv(csv33, index=False)

out_s33 = TAB / "Table S33. Sodium correction rate sensitivity in the derivation cohort.xlsx"
r_s33 = textwrap.dedent(
    f"""
    source("{ENGINE}/R/utils.R")
    d <- utils::read.csv("{csv33}", stringsAsFactors=FALSE, check.names=FALSE)
    d[] <- lapply(d, as.character)
    if (file.exists("{out_s33}")) file.remove("{out_s33}")
    sci_xlsx_single_header_booktabs(
      filepath = "{out_s33}",
      title = "Table S33. Sodium correction rate sensitivity in the derivation cohort",
      df_body = d,
      footnotes = c(
        "Sensitivity only; not part of the primary adjustment set.",
        "Correction rate (48h): maximum of (Sodium day2−day1)/1 and (Sodium day3−day1)/2 when available; requires day-1 Sodium.",
        "Covariates: APSIII, CHARLSON, Weight, HR. Endpoint: admission-anchored 28-day in-hospital mortality.",
        "Quartile rows are exposure quartiles only (not covariate coefficients).",
        "This sensitivity is limited to the MIMIC derivation cohort."
      )
    )
    """
)
subprocess.check_call(["Rscript", "-e", r_s33])
subprocess.check_call([
    "Rscript", "-e",
    f'source("{ENGINE}/R/pub_xlsx_force_times.R"); pub_xlsx_force_times_fonts("{out_s33}")'
])

print("OK: redrawn Figure S8, S9, S10 + cleaned Table S33")
print("meta:", meta)
