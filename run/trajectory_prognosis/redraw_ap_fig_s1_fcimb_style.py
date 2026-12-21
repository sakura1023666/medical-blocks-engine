#!/usr/bin/env python3
"""Figure S1 flowchart (fcimb style) for AP MIMIC-only (e.g. FIB4).

版式对齐 COPD WPR redraw_wpr_fig_s1_fcimb_style.py，单库压缩为：
  顶框 → 右侧 Exclude → 中栏 MIMIC → 底栏 Study cohort（无外验分叉）。
人数：baseline analytic pool → JLCM analytic（轨迹不足剔除）。
"""
from __future__ import annotations

import argparse
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch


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
    ap.add_argument("--index", default="FIB4")
    ap.add_argument(
        "--proj",
        default="/mnt/g/02block_result/41_AP/Prognosis_Trajectory_v2_38882552",
    )
    ap.add_argument("--n-start", type=int, default=932)
    ap.add_argument("--n-analytic", type=int, default=774)
    ap.add_argument("--disease", default="acute pancreatitis")
    args = ap.parse_args()

    ix = args.index
    n0 = int(args.n_start)
    n = int(args.n_analytic)
    n_ex = n0 - n
    if n_ex < 0:
        raise SystemExit(f"n_start={n0} < n_analytic={n}")

    out = (
        Path(args.proj)
        / f"by_index/\u3010success\u3011{ix}"
        / "summary_results"
        / "Figures"
    )
    pdf_dir = out / "pdf"
    md_dir = out / "image_information"
    pdf_dir.mkdir(parents=True, exist_ok=True)
    md_dir.mkdir(parents=True, exist_ok=True)

    # 单库：略窄画布，保留案例圆角框 + 右侧 Exclude 版式
    fig, ax = plt.subplots(figsize=(8.4, 7.0), dpi=150)
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 10)
    ax.axis("off")
    fig.patch.set_facecolor("white")
    ax.set_facecolor("white")

    cx = 4.0
    y_top, y_ex, y_db, y_bot = 8.85, 6.95, 4.55, 2.15
    w_top, h_top = 7.0, 1.25
    w_ex, h_ex = 4.4, 1.25
    w_db, h_db = 3.0, 0.9
    w_bot, h_bot = 3.2, 0.95

    _box(
        ax,
        cx,
        y_top,
        w_top,
        h_top,
        f"Patients with {args.disease} identified from\n"
        f"MIMIC-IV baseline analytic pool\n"
        f"(n={_fmt(n0)})",
        fontsize=11,
    )

    y_junc = y_ex
    _vline(ax, cx, y_top - h_top / 2 - 0.02, y_junc)
    x_ex = 7.45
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
        f"MIMIC-IV (n={_fmt(n_ex)})",
        fontsize=10,
        weight="bold",
    )

    # 单库：中栏仅 MIMIC，底栏 Study cohort
    y_db_top = y_db + h_db / 2
    _vline(ax, cx, y_junc, y_db_top)
    _box(ax, cx, y_db, w_db, h_db, f"MIMIC-IV\nn={_fmt(n)}", fontsize=12)
    _arrow_down(ax, cx, y_db - h_db / 2, y_bot + h_bot / 2)
    _box(
        ax,
        cx,
        y_bot,
        w_bot,
        h_bot,
        f"Study cohort\nn={_fmt(n)}",
        fontsize=12,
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
                "对齐案例 fcimb Supplementary Figure 1 版式（单库压缩）：",
                f"- 顶框：{args.disease} ICU MIMIC-IV baseline analytic pool n={_fmt(n0)}。",
                f"- 右侧 Exclude：{ix} 轨迹不可用于 JLCM（n={_fmt(n_ex)}）。",
                f"- 中栏：MIMIC-IV n={_fmt(n)}。",
                f"- 底栏：Study cohort n={_fmt(n)}（单库无外验分叉）。",
                "",
                "## 分析上下文",
                f"暴露 {ix}；结局入院锚定 28 天死亡；单库 MIMIC-IV。",
                "Exclude = 进入 JLCM 前轨迹不足（旧引擎标签 After imputation / Missing key variables 为误标口径，"
                "本图按案例文案写 Insufficient trajectory data）。",
                "",
            ]
        ),
        encoding="utf-8",
    )
    print(f"OK → {dest}")


if __name__ == "__main__":
    main()
