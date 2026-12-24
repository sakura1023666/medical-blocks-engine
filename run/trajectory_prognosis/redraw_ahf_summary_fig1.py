#!/usr/bin/env python3
"""AHF dual-index Figure 1. Flowchart of patient selection.

Shows the shared baseline pool, the Sodium-or-eGFR trajectory exclusion,
the derivation set, the Sodium-eligible validation pool, and the eGFR
validation analytic subset. Counts are the locked intersect_ge3 values.
"""
from __future__ import annotations

import argparse
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib import font_manager
from matplotlib.patches import FancyBboxPatch

_TNR = "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman.ttf"
_TNR_BOLD = "/usr/share/fonts/truetype/msttcorefonts/Times_New_Roman_Bold.ttf"
for _fp in (_TNR, _TNR_BOLD):
    if Path(_fp).exists():
        font_manager.fontManager.addfont(_fp)
plt.rcParams["font.family"] = "Times New Roman"
plt.rcParams["pdf.fonttype"] = 42
plt.rcParams["ps.fonttype"] = 42

N_POOL = 6269
N_MIMIC_POOL = 4776
N_EICU_POOL = 1493
N_EX_MIMIC = 13
N_EX_EICU = 52
N_MIMIC = 4763
N_EICU_NA = 1441
N_EICU_EGFR = 1440
N_EGFR_EVENTS = 206
N_SODIUM_ONLY = 2
N_EGFR_ONLY = 1
N_BOTH = 1439


def _fmt(n: int) -> str:
    return f"{n:,}"


def _box(ax, x, y, w, h, text, fontsize=10.5, lw=1.6):
    patch = FancyBboxPatch(
        (x - w / 2, y - h / 2),
        w,
        h,
        boxstyle="round,pad=0.012,rounding_size=0.08",
        linewidth=lw,
        edgecolor="black",
        facecolor="white",
        mutation_aspect=0.45,
    )
    ax.add_patch(patch)
    ax.text(
        x,
        y,
        text,
        ha="center",
        va="center",
        fontsize=fontsize,
        fontweight="bold",
        fontfamily="Times New Roman",
        linespacing=1.28,
    )


def _hline(ax, x0, x1, y, lw=1.4):
    ax.plot([x0, x1], [y, y], color="black", lw=lw, solid_capstyle="butt")


def _vline(ax, x, y0, y1, lw=1.4):
    ax.plot([x, x], [y0, y1], color="black", lw=lw, solid_capstyle="butt")


def _arrow_down(ax, x, y0, y1, lw=1.4):
    ax.annotate(
        "",
        xy=(x, y1),
        xytext=(x, y0),
        arrowprops=dict(arrowstyle="-|>", color="black", lw=lw, mutation_scale=12),
    )


def draw(dest: Path) -> None:
    fig, ax = plt.subplots(figsize=(10.4, 8.6), dpi=150)
    ax.set_xlim(0, 12)
    ax.set_ylim(0, 12)
    ax.axis("off")
    fig.patch.set_facecolor("white")
    ax.set_facecolor("white")

    cx = 4.55
    _box(
        ax,
        cx,
        10.55,
        8.3,
        1.45,
        "Patients with acute heart failure identified from\n"
        "MIMIC-IV and eICU-CRD baseline analytic pools\n"
        f"(n={_fmt(N_POOL)}; MIMIC-IV n={_fmt(N_MIMIC_POOL)}; "
        f"eICU-CRD n={_fmt(N_EICU_POOL)})",
        fontsize=10.2,
    )

    y_ex = 8.35
    _vline(ax, cx, 9.80, y_ex)
    x_ex = 9.15
    _hline(ax, cx, x_ex - 2.45, y_ex)
    _box(
        ax,
        x_ex,
        y_ex,
        4.9,
        1.55,
        "Excluded:\n"
        "Insufficient Sodium or eGFR trajectory data\n"
        "(fewer than 3 observed days of either index)\n"
        f"MIMIC-IV (n={_fmt(N_EX_MIMIC)}); eICU-CRD (n={_fmt(N_EX_EICU)})",
        fontsize=9.2,
    )

    y_db = 6.15
    y_bar = 7.15
    x_m, x_e = 2.55, 6.55
    _vline(ax, cx, y_ex, y_bar)
    _hline(ax, x_m, x_e, y_bar)
    _vline(ax, x_m, y_bar, y_db + 0.48)
    _vline(ax, x_e, y_bar, y_db + 0.48)
    _box(ax, x_m, y_db, 2.7, 0.95, f"MIMIC-IV\nn={_fmt(N_MIMIC)}", fontsize=12)
    _box(
        ax,
        x_e,
        y_db,
        3.15,
        0.95,
        f"eICU-CRD Sodium-eligible\nn={_fmt(N_EICU_NA)}",
        fontsize=11,
    )

    _arrow_down(ax, x_m, y_db - 0.50, 4.55)
    _box(ax, x_m, 4.05, 2.85, 0.95, f"Derivation cohort\nn={_fmt(N_MIMIC)}", fontsize=11)

    _arrow_down(ax, x_e, y_db - 0.50, 4.55)
    _box(
        ax,
        x_e,
        4.05,
        3.35,
        0.95,
        f"Validation cohort\nSodium-eligible n={_fmt(N_EICU_NA)}",
        fontsize=10.5,
    )

    _arrow_down(ax, x_e, 3.55, 2.55)
    _box(
        ax,
        x_e,
        1.70,
        4.55,
        1.55,
        "eGFR validation analytic set\n"
        f"n={_fmt(N_EICU_EGFR)}; events={_fmt(N_EGFR_EVENTS)}\n"
        f"Sodium-only {_fmt(N_SODIUM_ONLY)}; eGFR-only {_fmt(N_EGFR_ONLY)}; "
        f"intersection {_fmt(N_BOTH)}",
        fontsize=9.4,
    )

    dest.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(
        dest,
        bbox_inches="tight",
        pad_inches=0.18,
        facecolor="white",
        metadata={"Creator": None, "Producer": None},
    )
    plt.close(fig)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "--out",
        default=(
            "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3/"
            "summary_all/Figures/pdf/Figure 1. Flowchart of patient selection.pdf"
        ),
    )
    args = ap.parse_args()
    dest = Path(args.out)
    draw(dest)
    print(f"OK {dest}")


if __name__ == "__main__":
    main()
