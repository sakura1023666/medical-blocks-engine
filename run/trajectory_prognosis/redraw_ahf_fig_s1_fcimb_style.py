#!/usr/bin/env python3
"""Figure S1 flowchart (fcimb style) for AHF Sodium / eGFR intersect_ge3.

版式对齐 COPD WPR redraw_wpr_fig_s1_fcimb_style.py。
人数：D02 baseline analytic pool → JLCM analytic（轨迹不足剔除）。
"""
from __future__ import annotations

import argparse
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

# Harvested from D02 RData + Flowchart_attrition / Table 1 headers
# intersect_ge3: MIMIC 4776→4763; eICU 1493→1441(Sodium)/1440(eGFR)
DEFAULTS = {
    "Sodium": dict(
        n_mimic_start=4776,
        n_eicu_start=1493,
        n_mimic=4763,
        n_eicu=1441,
    ),
    "eGFR": dict(
        n_mimic_start=4776,
        n_eicu_start=1493,
        n_mimic=4763,
        n_eicu=1440,
    ),
}


def _fmt(n: int) -> str:
    return f"{n:,}"


def _box(ax, x, y, w, h, text, fontsize=11, lw=1.6, weight="bold"):
    patch = FancyBboxPatch(
        (x - w / 2, y - h / 2),
        w,
        h,
        boxstyle="round,pad=0.012,rounding_size=0.08",
        linewidth=lw,
        edgecolor="black",
        facecolor="white",
        mutation_aspect=0.5,
    )
    ax.add_patch(patch)
    ax.text(
        x,
        y,
        text,
        ha="center",
        va="center",
        fontsize=fontsize,
        fontweight=weight,
        fontfamily="serif",
        linespacing=1.35,
        wrap=True,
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


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--index", default="Sodium", choices=["Sodium", "eGFR"])
    ap.add_argument(
        "--proj",
        default="/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3",
    )
    args = ap.parse_args()
    ix = args.index
    nums = DEFAULTS[ix]
    n_m0, n_e0 = nums["n_mimic_start"], nums["n_eicu_start"]
    n_m, n_e = nums["n_mimic"], nums["n_eicu"]
    n_start = n_m0 + n_e0
    n_ex_m, n_ex_e = n_m0 - n_m, n_e0 - n_e
    n_ex = n_ex_m + n_ex_e

    out = (
        Path(args.proj)
        / f"by_index/【success】{ix}"
        / "summary_results"
        / "Figures"
    )
    pdf_dir = out / "pdf"
    md_dir = out / "image_information"
    pdf_dir.mkdir(parents=True, exist_ok=True)
    md_dir.mkdir(parents=True, exist_ok=True)

    fig, ax = plt.subplots(figsize=(9.2, 7.2), dpi=150)
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 10)
    ax.axis("off")
    fig.patch.set_facecolor("white")
    ax.set_facecolor("white")

    cx = 4.0
    y_top, y_ex, y_db, y_bot = 8.85, 6.95, 4.55, 2.15
    w_top, h_top = 7.4, 1.35
    w_ex, h_ex = 4.6, 1.35
    w_db, h_db = 2.55, 0.85
    w_bot, h_bot = 2.7, 0.9
    x_m, x_e = 2.55, 6.55

    _box(
        ax,
        cx,
        y_top,
        w_top,
        h_top,
        "Patients with acute heart failure identified from\n"
        "MIMIC-IV and eICU-CRD baseline analytic pools\n"
        f"(n={_fmt(n_start)}; MIMIC-IV n={_fmt(n_m0)}; "
        f"eICU-CRD n={_fmt(n_e0)})",
        fontsize=10,
    )

    y_junc = y_ex
    _vline(ax, cx, y_top - h_top / 2 - 0.02, y_junc)
    x_ex = 7.55
    _hline(ax, cx, x_ex - w_ex / 2, y_junc)
    _box(
        ax,
        x_ex,
        y_ex,
        w_ex,
        h_ex,
        "Excluded:\n"
        f"Insufficient {ix} trajectory data\n"
        f"(not retained for JLCM analysis)\n"
        f"MIMIC-IV (n={_fmt(n_ex_m)}); eICU-CRD (n={_fmt(n_ex_e)})",
        fontsize=9.5,
        weight="bold",
    )

    y_db_bar = y_db + h_db / 2 + 0.55
    _vline(ax, cx, y_junc, y_db_bar)
    _hline(ax, x_m, x_e, y_db_bar)
    _vline(ax, x_m, y_db_bar, y_db + h_db / 2)
    _vline(ax, x_e, y_db_bar, y_db + h_db / 2)
    _box(ax, x_m, y_db, w_db, h_db, f"MIMIC-IV\nn={_fmt(n_m)}", fontsize=12)
    _box(ax, x_e, y_db, w_db, h_db, f"eICU-CRD\nn={_fmt(n_e)}", fontsize=12)

    _arrow_down(ax, x_m, y_db - h_db / 2, y_bot + h_bot / 2)
    _arrow_down(ax, x_e, y_db - h_db / 2, y_bot + h_bot / 2)
    _box(
        ax,
        x_m,
        y_bot,
        w_bot,
        h_bot,
        f"Derivation cohort\nn={_fmt(n_m)}",
        fontsize=11,
    )
    _box(
        ax,
        x_e,
        y_bot,
        w_bot,
        h_bot,
        f"Validation cohort\nn={_fmt(n_e)}",
        fontsize=11,
    )

    dest = pdf_dir / "Figure S1. Flowchart of patient selection.pdf"
    fig.savefig(dest, bbox_inches="tight", pad_inches=0.15, facecolor="white")
    plt.close(fig)

    md = md_dir / "Figure S1. Flowchart of patient selection.md"
    md.write_text(
        "\n".join(
            [
                "# Figure S1. Flowchart of patient selection",
                "",
                "## 图面说明",
                "对齐文献 fcimb-16-1871653 Supplementary Figure 1 版式：",
                f"- 顶框：急性心衰 ICU 合计 n={_fmt(n_start)}；括注分库 baseline analytic pool "
                f"（MIMIC-IV {_fmt(n_m0)}；eICU-CRD {_fmt(n_e0)}；图面无内部层名）。",
                f"- 右侧 Exclude：{ix} 轨迹不可用于分析（MIMIC {_fmt(n_ex_m)}；eICU {_fmt(n_ex_e)}；合计 {_fmt(n_ex)}）。",
                f"- 中部分库：MIMIC-IV n={_fmt(n_m)}；eICU-CRD n={_fmt(n_e)}。",
                f"- 底部分叉：Derivation（MIMIC）n={_fmt(n_m)}；Validation（eICU）n={_fmt(n_e)}。",
                "",
                "## 分析上下文",
                f"暴露 {ix}；结局 28 天死亡（ICU 入院锚定）；发现集 MIMIC-IV / 外验 eICU-CRD。",
                "队列为双指标均 ≥3 个非空观测日的 intersect_ge3 分析集。"
                "Exclude = D02 进入 JLCM 前轨迹不足（引擎旧标签 After imputation 为误标，MICE 未再删行）。",
                "",
            ]
        ),
        encoding="utf-8",
    )
    print(f"OK → {dest}")


if __name__ == "__main__":
    main()
