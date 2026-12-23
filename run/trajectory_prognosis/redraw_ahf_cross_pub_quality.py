#!/usr/bin/env python3
"""AHF summary_all: publication-grade cross figures (Fig 12–13, S11–S12).

Uses patient-level + Cox CSVs under summary_all/_internal.
"""
from __future__ import annotations

import math
import os
from pathlib import Path

import matplotlib as mpl
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
from matplotlib.gridspec import GridSpec
from matplotlib.lines import Line2D
import numpy as np
import pandas as pd
from matplotlib.backends.backend_pdf import PdfPages

# ── paths ──────────────────────────────────────────────────────────────────
SR = Path(
    "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/summary_all"
)
# Prefer stable workspace copy (delivery prune removes summary_all/_internal)
# Prefer the current summary_all rebuild. The workspace copy is only a fallback
# after prune; an older workspace CSV must not override a fresh patient-level file.
INTERNAL = SR / "_internal"
if not (INTERNAL / "cross_cox_primary.csv").exists():
    INTERNAL = Path(
        "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/"
        "summary_all_delivery_workspace/_cross_engine"
    )
FIG_PDF = SR / "Figures" / "pdf"
FIG_MD = SR / "Figures" / "image_information"
FIG_PDF.mkdir(parents=True, exist_ok=True)
FIG_MD.mkdir(parents=True, exist_ok=True)

# ── style ──────────────────────────────────────────────────────────────────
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
        "xtick.major.width": 0.7,
        "ytick.major.width": 0.7,
    }
)

# restrained clinical palette
C_REF = "#2F5D8A"
C_EGFR = "#C47A2C"
C_NA = "#A33B3B"
C_MUTED = "#6B7280"
C_GRID = "#E5E7EB"
C_TILE_LO = "#F3F6FA"
C_TILE_HI = "#1F4E79"
JOINT_COLORS = {
    "Both class 2 (reference)": C_REF,
    "eGFR class 1 (Sodium class 2)": C_EGFR,
    "Sodium class 1 (any eGFR)": C_NA,
}
SHORT = {
    "Both class 2 (reference)": "Both class 2\n(reference)",
    "eGFR class 1 (Sodium class 2)": "eGFR class 1\n(Sodium class 2)",
    "Sodium class 1 (any eGFR)": "Sodium class 1\n(any eGFR)",
}
SHORT1 = {
    "Both class 2 (reference)": "Both class 2",
    "eGFR class 1 (Sodium class 2)": "eGFR class 1",
    "Sodium class 1 (any eGFR)": "Sodium class 1",
}


def wilson_ci(k: float, n: float, z: float = 1.96) -> tuple[float, float]:
    if n <= 0:
        return (float("nan"), float("nan"))
    p = k / n
    den = 1 + z**2 / n
    centre = p + z**2 / (2 * n)
    half = z * math.sqrt(p * (1 - p) / n + z**2 / (4 * n**2))
    return (100 * (centre - half) / den, 100 * (centre + half) / den)


def km_steps(time: np.ndarray, event: np.ndarray):
    """Return step times and survival S(t) (right-censored KM)."""
    time = np.asarray(time, dtype=float)
    event = np.asarray(event, dtype=int)
    m = np.isfinite(time) & np.isfinite(event) & (time >= 0)
    time, event = time[m], event[m]
    order = np.argsort(time, kind="mergesort")
    time, event = time[order], event[order]
    uniq = np.unique(time)
    n_risk = len(time)
    s = 1.0
    xs = [0.0]
    ys = [1.0]
    i = 0
    for t in uniq:
        d = 0
        c = 0
        while i < len(time) and time[i] == t:
            if event[i] == 1:
                d += 1
            else:
                c += 1
            i += 1
        if n_risk > 0 and d > 0:
            s *= 1.0 - d / n_risk
            xs.append(t)
            ys.append(s)
        n_risk -= d + c
    # extend to max follow-up
    if xs[-1] < time.max():
        xs.append(float(time.max()))
        ys.append(ys[-1])
    return np.array(xs), np.array(ys)


def risk_table(time: np.ndarray, event: np.ndarray, landmarks):
    out = []
    for lm in landmarks:
        out.append(int(np.sum(time >= lm)))
    return out


def save_pdf(fig, path: Path):
    fig.savefig(path, format="pdf", bbox_inches="tight", pad_inches=0.08)
    plt.close(fig)


def write_md(stem: str, face: str, ctx: str):
    p = FIG_MD / f"{stem}.md"
    p.write_text(
        f"# {stem}\n\n## 图面说明\n\n{face}\n\n## 分析上下文\n\n{ctx}\n",
        encoding="utf-8",
    )


# ── load ───────────────────────────────────────────────────────────────────
pat = pd.read_csv(INTERNAL / "cross_class_patient_level.csv")
prim = pd.read_csv(INTERNAL / "cross_cox_primary.csv")
expl = pd.read_csv(INTERNAL / "cross_cox_exploratory.csv")

pat["surv_event"] = pat["surv_event"].astype(int)
pat["surv_time"] = pat["surv_time"].astype(float)
pat["class_Sodium"] = pat["class_Sodium"].astype(int)
pat["class_eGFR"] = pat["class_eGFR"].astype(int)

# 2×2 cells
cells = (
    pat.groupby(["class_Sodium", "class_eGFR"], as_index=False)
    .agg(N=("surv_event", "size"), Deaths=("surv_event", "sum"))
    .assign(mort=lambda d: 100 * d["Deaths"] / d["N"])
)

joint_order = [
    "Both class 2 (reference)",
    "eGFR class 1 (Sodium class 2)",
    "Sodium class 1 (any eGFR)",
]
gsum = (
    pat.groupby("joint3", as_index=False)
    .agg(N=("surv_event", "size"), Deaths=("surv_event", "sum"))
    .assign(mort=lambda d: 100 * d["Deaths"] / d["N"])
)
gsum["joint3"] = pd.Categorical(gsum["joint3"], categories=joint_order, ordered=True)
gsum = gsum.sort_values("joint3").reset_index(drop=True)
gsum["lo"], gsum["hi"] = zip(
    *[wilson_ci(r.Deaths, r.N) for r in gsum.itertuples()]
)


# =============================================================================
# Figure 12 — collapse schematic + mortality + KM
# =============================================================================
fig = plt.figure(figsize=(11.0, 7.6))
gs = GridSpec(
    2,
    2,
    figure=fig,
    height_ratios=[1.05, 1.15],
    width_ratios=[1.05, 1.15],
    hspace=0.38,
    wspace=0.32,
)

# A: 2×2 annotated matrix with merge cue
ax_a = fig.add_subplot(gs[0, 0])
mort_mat = np.full((2, 2), np.nan)
n_mat = np.zeros((2, 2), dtype=int)
d_mat = np.zeros((2, 2), dtype=int)
for _, r in cells.iterrows():
    # display: y = Sodium class (1 top), x = eGFR class (1 left)
    yi = 0 if int(r.class_Sodium) == 1 else 1
    xi = 0 if int(r.class_eGFR) == 1 else 1
    mort_mat[yi, xi] = r.mort
    n_mat[yi, xi] = int(r.N)
    d_mat[yi, xi] = int(r.Deaths)

cmap_a = mpl.colors.LinearSegmentedColormap.from_list(
    "mort", ["#EEF3F8", "#9BB8D3", "#3A6EA5", "#1B3F6B"]
)
norm_a = mpl.colors.Normalize(vmin=0, vmax=100)
# 矢量色块：避免 PDF 把 imshow 栅格洗成四格同色
for yi in range(2):
    for xi in range(2):
        ax_a.add_patch(
            mpatches.Rectangle(
                (xi - 0.5, yi - 0.5),
                1.0,
                1.0,
                facecolor=cmap_a(norm_a(mort_mat[yi, xi])),
                edgecolor="white",
                lw=1.2,
                zorder=2,
            )
        )
        # 一律深字 + 浅底衬，避免浅格白字或深格对比不足
        ax_a.text(
            xi,
            yi,
            f"n = {n_mat[yi, xi]:,}\n{d_mat[yi, xi]} deaths\n{mort_mat[yi, xi]:.1f}%",
            ha="center",
            va="center",
            color="#111827",
            fontsize=8.0,
            linespacing=1.2,
            zorder=6,
            bbox={
                "boxstyle": "round,pad=0.18",
                "facecolor": "white",
                "edgecolor": "none",
                "alpha": 0.88,
            },
        )
# outline sparse Sodium class 1 row with axis lines, not a dashed rectangle
ax_a.plot([-0.5, 1.5], [-0.5, -0.5], color=C_NA, lw=1.6, ls=(0, (3.2, 1.8)), zorder=5)
ax_a.plot([-0.5, 1.5], [0.5, 0.5], color=C_NA, lw=1.6, ls=(0, (3.2, 1.8)), zorder=5)
ax_a.plot([-0.5, -0.5], [-0.5, 0.5], color=C_NA, lw=1.6, ls=(0, (3.2, 1.8)), zorder=5)
ax_a.plot([1.5, 1.5], [-0.5, 0.5], color=C_NA, lw=1.6, ls=(0, (3.2, 1.8)), zorder=5)
ax_a.set_xlim(-0.5, 1.5)
ax_a.set_ylim(1.5, -0.5)
ax_a.set_aspect("equal")

ax_a.set_xticks([0, 1])
ax_a.set_xticklabels(["eGFR class 1", "eGFR class 2"])
ax_a.set_yticks([0, 1])
ax_a.set_yticklabels(["Sodium class 1", "Sodium class 2"])
ax_a.set_xlabel("eGFR trajectory class")
ax_a.set_ylabel("Sodium trajectory class")
ax_a.set_title("A  Raw 2×2 cells (Sodium class 1 outlined)", loc="left", fontweight="bold", pad=6)
# Merge note only in figure footnote (avoids colliding with panel C title bbox)
sm_a = mpl.cm.ScalarMappable(norm=norm_a, cmap=cmap_a)
sm_a.set_array([])
cb = fig.colorbar(sm_a, ax=ax_a, fraction=0.046, pad=0.04)
cb.set_label("Mortality (%)", fontsize=7.5)
cb.ax.tick_params(labelsize=7)

# B: collapsed mortality with Wilson CI
ax_b = fig.add_subplot(gs[0, 1])
x = np.arange(len(gsum))
bars = ax_b.bar(
    x,
    gsum["mort"],
    width=0.62,
    color=[JOINT_COLORS[g] for g in gsum["joint3"]],
    edgecolor="white",
    linewidth=0.6,
    zorder=3,
)
ax_b.errorbar(
    x,
    gsum["mort"],
    yerr=[gsum["mort"] - gsum["lo"], gsum["hi"] - gsum["mort"]],
    fmt="none",
    ecolor="#1F2937",
    elinewidth=1.0,
    capsize=3.5,
    capthick=1.0,
    zorder=4,
)
# Mortality % above CI only (n goes in x tick labels — avoids whisker/stroke FAIL)
y_top = max(100.0, float(gsum["hi"].max()) + 12.0)
for i, r in gsum.iterrows():
    ax_b.text(
        float(i),
        float(r["hi"]) + 2.8,
        f"{r['mort']:.1f}%",
        ha="center",
        va="bottom",
        fontsize=8.0,
        color="#111827",
        clip_on=False,
    )
ax_b.set_xlim(-0.55, len(gsum) - 0.45)
ax_b.set_ylim(0, y_top)
ax_b.set_xticks(x)
ax_b.set_xticklabels(
    [f"{SHORT[g]}\n(n = {int(n):,})" for g, n in zip(gsum["joint3"], gsum["N"])],
    fontsize=7.4,
)
ax_b.set_ylabel("28-day in-hospital mortality (%)")
ax_b.set_title("B  Collapsed joint groups (Wilson 95% CI)", loc="left", fontweight="bold", pad=8)
# no y-grid: horizontal grid strokes cross bar % labels in collision audit
ax_b.set_axisbelow(True)

# C: KM + separate risk-table axis (avoid text–curve collision)
gs_c = gs[1, :].subgridspec(2, 1, height_ratios=[3.2, 1.05], hspace=0.08)
ax_c = fig.add_subplot(gs_c[0])
ax_risk = fig.add_subplot(gs_c[1], sharex=ax_c)
landmarks = [0, 7, 14, 21, 28]
risk_rows = []
for g in joint_order:
    sub = pat.loc[pat["joint3"] == g]
    xs, ys = km_steps(sub["surv_time"].to_numpy(), sub["surv_event"].to_numpy())
    ax_c.step(
        xs,
        100 * ys,
        where="post",
        color=JOINT_COLORS[g],
        lw=1.8,
        label=f"{SHORT1[g]} (n={len(sub):,})",
    )
    risk_rows.append((SHORT1[g], risk_table(sub["surv_time"].to_numpy(), sub["surv_event"].to_numpy(), landmarks)))

ax_c.set_xlim(0, 28)
ax_c.set_xticks(landmarks)
ax_c.set_ylim(0, 105)
ax_c.set_ylabel("Survival probability (%)")
ax_c.set_title(
    "C  Kaplan–Meier survival by collapsed joint group",
    loc="left",
    fontweight="bold",
    pad=8,
)
ax_c.legend(frameon=False, loc="lower left", ncol=3, handlelength=1.6, fontsize=8)
ax_c.yaxis.grid(True, color=C_GRID, linewidth=0.6)
ax_c.set_axisbelow(True)
ax_c.tick_params(labelbottom=False)

ax_risk.set_xlim(0, 28)
ax_risk.set_ylim(-0.5, len(risk_rows) + 0.8)
ax_risk.set_yticks([])
ax_risk.set_xlabel("Days after ICU admission")
for spine in ("left", "right", "top"):
    ax_risk.spines[spine].set_visible(False)
ax_risk.text(
    -0.02,
    len(risk_rows) + 0.35,
    "No. at risk",
    transform=ax_risk.get_yaxis_transform(),
    ha="right",
    va="center",
    fontsize=7.5,
    fontstyle="italic",
    color=C_MUTED,
    clip_on=False,
)
for i, (lab, ns) in enumerate(risk_rows):
    y = len(risk_rows) - 1 - i
    ax_risk.text(
        -0.02,
        y,
        lab,
        transform=ax_risk.get_yaxis_transform(),
        ha="right",
        va="center",
        fontsize=7.4,
        color=JOINT_COLORS[joint_order[i]],
        clip_on=False,
    )
    for j, lm in enumerate(landmarks):
        ax_risk.text(lm, y, f"{ns[j]:,}", ha="center", va="center", fontsize=7.3, color="#374151")


fig.text(
    0.01,
    0.01,
    "MIMIC derivation; primary endpoint = admission-anchored 28-day in-hospital mortality. "
    "Dashed outline in A: Sodium class 1 cells are sparse and merged into one joint group for primary reporting (B–C).",
    fontsize=7.2,
    color=C_MUTED,
)

save_pdf(fig, FIG_PDF / "Figure 12. Collapsed joint Sodium eGFR risk groups.pdf")
write_md(
    "Figure 12. Collapsed joint Sodium eGFR risk groups",
    "三面板。(A) 原始 Sodium×eGFR 2×2：填色为 28 天院内死亡率，格内 n/死亡数/%；Sodium 类1 虚线框标稀疏格并注明并入主文。"
    "(B) 合并三组院内死亡率柱 + Wilson 95% CI 与 n。"
    "(C) 合并三组 Kaplan–Meier，下方风险表（日 0/7/14/21/28）。",
    "- MIMIC 发现集；与 Table 2 同源；主终点为入院锚定 28 天院内死亡。",
)


# =============================================================================
# Figure 13 — NEJM-style forest table
# =============================================================================
def build_forest_rows(df: pd.DataFrame, specs: list[dict]) -> pd.DataFrame:
    rows = []
    for sp in specs:
        if sp.get("header"):
            rows.append(
                {
                    "is_header": True,
                    "label": sp["label"],
                    "hr_txt": "",
                    "p_txt": "",
                    "HR": np.nan,
                    "LCL": np.nan,
                    "UCL": np.nan,
                    "Method": "",
                }
            )
            continue
        m = df["Model"] == sp["model"]
        if "term_contains" in sp:
            m &= df["Term"].astype(str).str.contains(sp["term_contains"], regex=True)
        hit = df.loc[m]
        if hit.empty:
            continue
        r = hit.iloc[0]
        rows.append(
            {
                "is_header": False,
                "label": "    " + sp["label"],
                "hr_txt": f"{r['HR']:.3f} ({r['LCL']:.3f}–{r['UCL']:.3f})",
                "p_txt": r["P_fmt"] if "P_fmt" in r and isinstance(r["P_fmt"], str) else (
                    "<0.001" if r["P"] < 0.001 else f"{r['P']:.3f}"
                ),
                "HR": float(r["HR"]),
                "LCL": float(r["LCL"]),
                "UCL": float(r["UCL"]),
                "Method": str(r["Method"]),
            }
        )
    return pd.DataFrame(rows)


forest_specs = [
    {"header": True, "label": "Collapsed joint groups (adjusted)"},
    {
        "model": "Collapsed joint groups (adjusted)",
        "term_contains": r"eGFR class 1 \(Sodium",
        "label": "eGFR class 1 (Sodium class 2) vs both class 2",
    },
    {"header": True, "label": "Firth penalized contrast"},
    {
        "model": "Firth collapsed: eGFR-high vs both class 2",
        "term_contains": r".*",
        "label": "eGFR class 1 (Sodium class 2) vs both class 2",
    },
    {"header": True, "label": "eGFR class models"},
    {
        "model": "eGFR class (adjusted)",
        "term_contains": r"eGFR class 1 vs 2",
        "label": "eGFR class 1 vs 2",
    },
    {
        "model": "eGFR class + Sodium continuous (mutual)",
        "term_contains": r"eGFR class 1 vs 2",
        "label": "eGFR class 1 vs 2 (mutual + Sodium continuous)",
    },
    {
        "model": "eGFR class + Sodium continuous (mutual)",
        "term_contains": r"Sodium per 1 SD",
        "label": "Sodium per 1 SD (mutual)",
    },
    {"header": True, "label": "Continuous mutual (per 1 SD)"},
    {
        "model": "Continuous mutual (per 1 SD)",
        "term_contains": r"Sodium per 1 SD",
        "label": "Sodium per 1 SD",
    },
    {
        "model": "Continuous mutual (per 1 SD)",
        "term_contains": r"eGFR per 1 SD",
        "label": "eGFR per 1 SD",
    },
]
fdf = build_forest_rows(prim, forest_specs)
n_rows = len(fdf)
row_h = 0.42
fig_h = max(5.8, 1.6 + n_rows * row_h)
fig, ax = plt.subplots(figsize=(10.8, fig_h + 0.6))
ax.set_xlim(0, 1)
ax.set_ylim(-1.2, n_rows + 0.8)
ax.invert_yaxis()
ax.axis("off")

# column anchors (figure fraction within ax)
x_lab, x_hr, x_p, x_forest0, x_forest1 = 0.01, 0.46, 0.66, 0.74, 0.98
# header
ax.text(x_lab, -0.85, "Model / contrast", fontsize=9, fontweight="bold", va="center")
ax.text(x_hr, -0.85, "HR (95% CI)", fontsize=9, fontweight="bold", va="center", ha="center")
ax.text(x_p, -0.85, "P", fontsize=9, fontweight="bold", va="center", ha="center")
ax.text((x_forest0 + x_forest1) / 2, -0.85, "Hazard ratio", fontsize=9, fontweight="bold", va="center", ha="center")
ax.plot([0.01, 0.99], [-0.45, -0.45], color="#111827", lw=1.0, clip_on=False)

# log scale mapping for forest
hr_min, hr_max = 0.7, 6.0
all_lcl = fdf.loc[~fdf["is_header"], "LCL"].to_numpy()
all_ucl = fdf.loc[~fdf["is_header"], "UCL"].to_numpy()
if len(all_lcl):
    hr_min = min(0.7, float(np.nanmin(all_lcl)) * 0.92)
    hr_max = max(5.5, float(np.nanmax(all_ucl)) * 1.05)


def xmap(v):
    return x_forest0 + (math.log(v) - math.log(hr_min)) / (math.log(hr_max) - math.log(hr_min)) * (
        x_forest1 - x_forest0
    )


# ref line (stop above tick band)
xref = xmap(1.0)
ax.plot([xref, xref], [-0.2, n_rows - 0.55], color="#9CA3AF", lw=0.8, ls="--", clip_on=False)

for i, r in fdf.iterrows():
    y = i
    if i % 2 == 0 and not r["is_header"]:
        ax.axhspan(y - 0.42, y + 0.42, color="#F8FAFC", zorder=0)
    if r["is_header"]:
        ax.text(x_lab, y, r["label"], fontsize=9, fontweight="bold", va="center", color="#111827")
        continue
    ax.text(x_lab, y, r["label"], fontsize=8.4, va="center", color="#1F2937")
    ax.text(x_hr, y, r["hr_txt"], fontsize=8.3, va="center", ha="center", family=FONT)
    ax.text(x_p, y, r["p_txt"], fontsize=8.3, va="center", ha="center", family=FONT)
    lo, hi, hr = r["LCL"], r["UCL"], r["HR"]
    # clip display if outside
    lo_c, hi_c = max(lo, hr_min), min(hi, hr_max)
    col = "#D55E00" if r["Method"] == "Firth" else "#0072B2"
    ax.plot([xmap(lo_c), xmap(hi_c)], [y, y], color=col, lw=1.35, solid_capstyle="round", zorder=3)
    ax.plot(xmap(hr), y, "o", color=col, ms=5.2, zorder=4, markeredgecolor="white", markeredgewidth=0.6)
    if lo < hr_min:
        ax.annotate("", xy=(x_forest0, y), xytext=(x_forest0 + 0.015, y), arrowprops=dict(arrowstyle="<-", color=col, lw=1.0))
    if hi > hr_max:
        ax.annotate("", xy=(x_forest1, y), xytext=(x_forest1 - 0.015, y), arrowprops=dict(arrowstyle="<-", color=col, lw=1.0))

# Axis cue ABOVE ticks with clear gap (collision audit treats tick×cue as FAIL)
ax.text(
    (x_forest0 + x_forest1) / 2,
    n_rows + 0.22,
    "Lower risk ←                    → Higher risk",
    ha="center",
    va="bottom",
    fontsize=7.4,
    color=C_MUTED,
)
tick_vals = [0.8, 1, 1.5, 2, 3, 4, 5]
for tv in tick_vals:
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

leg = [
    Line2D([0], [0], marker="o", color="#0072B2", lw=1.3, markersize=5.5, label="Adjusted Cox"),
    Line2D([0], [0], marker="o", color="#D55E00", lw=1.3, markersize=5.5, label="Firth (unadjusted 1-d)"),
]
ax.legend(
    handles=leg,
    loc="lower left",
    bbox_to_anchor=(0.01, -0.08),
    frameon=False,
    ncol=2,
    fontsize=8,
)
ax.set_ylim(n_rows + 1.15, -1.35)
fig.text(
    0.01,
    0.01,
    "Primary forest excludes sparse unpenalized Sodium class 1 contrasts (see Figure S7 / Table S22). Adjustment: APSIII, CHARLSON, Weight, HR.",
    fontsize=7.2,
    color=C_MUTED,
    transform=fig.transFigure,
)

save_pdf(fig, FIG_PDF / "Figure 13. Primary joint and eGFR focused associations.pdf")
write_md(
    "Figure 13. Primary joint and eGFR focused associations",
    "表格式森林图：左列为模型块与对比；中列为 HR（95% CI）与 P；右列为对数尺度森林。"
    "含合并组 eGFR 高危调整 Cox、Firth、eGFR 类别与连续互调。橙点为 Firth，蓝点为调整 Cox。"
    "不含稀疏 2×2 下未惩罚 Sodium 类1 极端 HR。",
    "- 与 Table 3 同源；MIMIC 发现集；调整协变量 APSIII、CHARLSON、Weight、HR。",
)


# =============================================================================
# Figure S11 — exploratory 2×2 with marginals
# =============================================================================
fig = plt.figure(figsize=(8.6, 6.4))
gs = GridSpec(
    2,
    2,
    figure=fig,
    width_ratios=[4.0, 1.15],
    height_ratios=[1.15, 4.0],
    wspace=0.08,
    hspace=0.08,
)
ax_top = fig.add_subplot(gs[0, 0])
ax_main = fig.add_subplot(gs[1, 0])
ax_right = fig.add_subplot(gs[1, 1])
ax_cbar = fig.add_subplot(gs[0, 1])

# 矢量色块：imshow 写入 PDF 时会被压成 2-bit Indexed，93% 与 9% 会糊成同一浅色
cmap_s6 = mpl.colors.LinearSegmentedColormap.from_list(
    "mort2", ["#FFF7EC", "#FDBB84", "#E34A33", "#B30000"]
)
norm_s6 = mpl.colors.Normalize(vmin=0, vmax=100)
for yi in range(2):
    for xi in range(2):
        ax_main.add_patch(
            mpatches.Rectangle(
                (xi - 0.5, yi - 0.5),
                1.0,
                1.0,
                facecolor=cmap_s6(norm_s6(mort_mat[yi, xi])),
                edgecolor="white",
                lw=0.8,
                zorder=1,
            )
        )
ax_main.set_xlim(-0.5, 1.5)
ax_main.set_ylim(1.5, -0.5)
ax_main.set_aspect("equal")
for yi in range(2):
    for xi in range(2):
        # bubble sized by n
        n = n_mat[yi, xi]
        r = 0.12 + 0.28 * math.sqrt(n / n_mat.max())
        # 只留圈线表示 n，避免挡住死亡率填色
        circ = plt.Circle((xi, yi), r, facecolor="none", edgecolor="#111827", lw=0.9, alpha=0.95, zorder=2)
        ax_main.add_patch(circ)
        # 气泡是浅色半透明圆，高死亡率格也必须用深字，否则浅底白字不可读
        tc = "#111827"
        ax_main.text(
            xi,
            yi,
            f"{n:,}\n{mort_mat[yi, xi]:.1f}%",
            ha="center",
            va="center",
            fontsize=9,
            color=tc,
            fontweight="medium",
        )
        if yi == 0:  # Sodium class 1
            ax_main.add_patch(
                mpatches.Rectangle(
                    (xi - 0.48, yi - 0.48),
                    0.96,
                    0.96,
                    fill=False,
                    lw=1.8,
                    edgecolor=C_NA,
                    linestyle=(0, (3, 1.5)),
                )
            )

ax_main.set_xticks([0, 1])
ax_main.set_xticklabels(["eGFR class 1", "eGFR class 2"])
ax_main.set_yticks([0, 1])
ax_main.set_yticklabels(["Sodium class 1", "Sodium class 2"])
ax_main.set_xlabel("eGFR class")
ax_main.set_ylabel("Sodium class")

# top marginal: mortality by eGFR among Sodium class 2 only? Use column totals
col_n = n_mat.sum(axis=0)
col_d = d_mat.sum(axis=0)
col_m = 100 * col_d / np.maximum(col_n, 1)
ax_top.bar([0, 1], col_m, color=[C_EGFR, C_REF], width=0.55, edgecolor="white")
for i in range(2):
    ax_top.text(i, col_m[i] + 1.5, f"{col_m[i]:.1f}%\nn={col_n[i]:,}", ha="center", va="bottom", fontsize=7.5)
ax_top.set_xlim(-0.5, 1.5)
ax_top.set_ylim(0, max(col_m) * 1.45)
ax_top.set_xticks([])
ax_top.set_ylabel("Col.\nmort.%", fontsize=7.5)
ax_top.set_title("Exploratory 2×2 cross-classification", loc="left", fontweight="bold", fontsize=10)

row_n = n_mat.sum(axis=1)
row_d = d_mat.sum(axis=1)
row_m = 100 * row_d / np.maximum(row_n, 1)
ax_right.barh([0, 1], row_m, color=[C_NA, C_REF], height=0.55, edgecolor="white")
for i in range(2):
    ax_right.text(row_m[i] + 1.2, i, f"{row_m[i]:.1f}%\nn={row_n[i]:,}", ha="left", va="center", fontsize=7.5)
ax_right.set_ylim(1.5, -0.5)
ax_right.set_yticks([])
ax_right.set_xlabel("Row mort.%", fontsize=7.5)
ax_right.set_xlim(0, max(row_m) * 1.55)

ax_cbar.axis("off")
sm_s6 = mpl.cm.ScalarMappable(norm=norm_s6, cmap=cmap_s6)
sm_s6.set_array([])
cb = fig.colorbar(sm_s6, ax=ax_cbar, fraction=0.9, aspect=8)
cb.set_label("Cell mortality (%)", fontsize=8)

fig.text(
    0.02,
    0.02,
    "Exploratory only. Dashed cells (Sodium class 1) are sparse (n=31 and 39) and merged in primary Table 2 / Figure 7.",
    fontsize=7.5,
    color=C_MUTED,
)
save_pdf(fig, FIG_PDF / "Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf")
write_md(
    "Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap",
    "探索性 2×2：中心格填色为死亡率，圈线大小示意 n；上/右侧为列/行合计死亡率。"
    "Sodium 类1 虚线框标稀疏；主文合并后见表2/图7。",
    "- 对应 Table S21；MIMIC 发现集。",
)


# =============================================================================
# Figure S12 — two-panel exploratory forest (primary extremes + sparse)
# =============================================================================
supp_specs_left = [
    {"header": True, "label": "Collapsed joint (adjusted)"},
    {
        "model": "Collapsed joint groups (adjusted)",
        "term_contains": r"eGFR class 1 \(Sodium",
        "label": "eGFR class 1 vs both class 2",
    },
    {
        "model": "Collapsed joint groups (adjusted)",
        "term_contains": r"Sodium class 1 \(any",
        "label": "Sodium class 1 vs both class 2",
    },
    {"header": True, "label": "Firth collapsed"},
    {
        "model": "Firth collapsed: eGFR-high vs both class 2",
        "term_contains": r".*",
        "label": "eGFR class 1 vs both class 2",
    },
    {
        "model": "Firth collapsed: Sodium-high vs both class 2",
        "term_contains": r".*",
        "label": "Sodium class 1 vs both class 2",
    },
]
supp_specs_right = [
    {"header": True, "label": "Sparse unpenalized classes"},
    {
        "model": "Unpenalized mutual classes (sparse Sodium class 1)",
        "term_contains": r"Sodium class 1 vs 2",
        "label": "Sodium class 1 vs 2 (mutual)",
    },
    {
        "model": "Unpenalized mutual classes (sparse Sodium class 1)",
        "term_contains": r"eGFR class 1 vs 2",
        "label": "eGFR class 1 vs 2 (mutual)",
    },
    {
        "model": "Unpenalized Sodium class alone",
        "term_contains": r"Sodium",
        "label": "Sodium class 1 vs 2 (alone)",
    },
    {
        "model": "Firth Sodium class 1 vs 2 (unadjusted for eGFR class)",
        "term_contains": r".*",
        "label": "Firth Sodium class 1 vs 2",
    },
]

left = build_forest_rows(prim, supp_specs_left)
right = build_forest_rows(expl, supp_specs_right)


def draw_panel_forest(ax, fdf, title, hr_min, hr_max, show_legend=False):
    ax.set_xlim(0, 1)
    n = len(fdf)
    # Extra headroom so panel title does not collide with column headers
    ax.set_ylim(-1.45, n - 0.35)
    ax.invert_yaxis()
    ax.axis("off")
    ax.set_title(title, loc="left", fontweight="bold", fontsize=9.5, pad=10)
    ax.text(0.02, -1.05, "Contrast", fontsize=8, fontweight="bold")
    ax.text(0.52, -1.05, "HR (95% CI)", fontsize=8, fontweight="bold", ha="center")
    ax.plot([0.02, 0.98], [-0.72, -0.72], color="#111827", lw=0.9)

    def xm(v):
        v = min(max(v, hr_min), hr_max)
        return 0.62 + (math.log(v) - math.log(hr_min)) / (math.log(hr_max) - math.log(hr_min)) * 0.35

    ax.plot([xm(1), xm(1)], [-0.3, n - 0.4], color="#9CA3AF", lw=0.7, ls="--")
    for i, r in fdf.iterrows():
        y = i
        if r["is_header"]:
            ax.text(0.02, y, r["label"], fontsize=8.2, fontweight="bold")
            continue
        if i % 2 == 0:
            ax.axhspan(y - 0.4, y + 0.4, color="#F8FAFC", zorder=0)
        ax.text(0.02, y, r["label"].lstrip(), fontsize=7.6, va="center")
        ax.text(0.52, y, r["hr_txt"], fontsize=7.4, ha="center", va="center", family=FONT)
        col = "#D55E00" if r["Method"] == "Firth" else "#0072B2"
        lo, hi, hr = r["LCL"], r["UCL"], r["HR"]
        ax.plot([xm(lo), xm(hi)], [y, y], color=col, lw=1.2, zorder=3)
        ax.plot(xm(hr), y, "o", color=col, ms=4.5, zorder=4, markeredgecolor="white", markeredgewidth=0.5)
    for tv in [1, 2, 5, 10, 20, 30]:
        if hr_min <= tv <= hr_max:
            ax.text(xm(tv), n - 0.05, f"{tv:g}", ha="center", va="top", fontsize=6.8, color="#6B7280")
    if show_legend:
        leg = [
            Line2D([0], [0], marker="o", color="#0072B2", lw=1.1, markersize=4.5, label="Cox"),
            Line2D([0], [0], marker="o", color="#D55E00", lw=1.1, markersize=4.5, label="Firth"),
        ]
        ax.legend(handles=leg, loc="lower right", frameon=False, fontsize=7.5)


fig, axes = plt.subplots(1, 2, figsize=(10.6, 5.2))
draw_panel_forest(axes[0], left, "A  Collapsed joint contrasts (incl. rare Sodium group)", 0.8, 36, True)
draw_panel_forest(axes[1], right, "B  Sparse 2×2 class contrasts (exploratory)", 0.8, 20, False)
fig.text(
    0.01,
    0.02,
    "Exploratory. Large HRs for Sodium class 1 reflect rarity and near-uniform fatality; primary inference uses collapsed eGFR-focused models (Figure 8).",
    fontsize=7.3,
    color=C_MUTED,
)
fig.tight_layout(rect=[0, 0.05, 1, 1])
save_pdf(fig, FIG_PDF / "Figure S12. Exploratory cross association forest including sparse contrasts.pdf")
write_md(
    "Figure S12. Exploratory cross association forest including sparse contrasts",
    "双面板探索森林。(A) 合并组全对比含 Sodium 类1；(B) 稀疏 2×2 未惩罚/Firth 类别对比。"
    "极大 HR 仅作探索，主文稳健估计见图13。",
    "- 对应 Table S22；MIMIC 发现集。",
)

print("FIG_OK", FIG_PDF)
