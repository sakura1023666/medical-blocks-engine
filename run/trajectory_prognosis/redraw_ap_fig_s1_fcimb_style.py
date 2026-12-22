#!/usr/bin/env python3
"""Figure S1 flowchart (fcimb style) for AP MIMIC-only (e.g. FIB4).

CONSORT：顶框 → 右侧 Exclude → 分析集 → Expired / Alive 分叉。
字体：Times New Roman / Liberation Serif，TrueType 嵌入（pdf.fonttype=42）。
"""
from __future__ import annotations

import argparse
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib import font_manager
from matplotlib.patches import FancyBboxPatch


def _pick_serif() -> str:
    candidates = [
        "Times New Roman",
        "Liberation Serif",
        "Nimbus Roman",
        "DejaVu Serif",
    ]
    available = {f.name for f in font_manager.fontManager.ttflist}
    for name in candidates:
        if name in available:
            return name
    return "DejaVu Serif"


FONT = _pick_serif()
plt.rcParams.update(
    {
        "font.family": "serif",
        "font.serif": [FONT, "Times New Roman", "Liberation Serif", "DejaVu Serif"],
        "pdf.fonttype": 42,
        "ps.fonttype": 42,
        "axes.unicode_minus": False,
    }
)


def _fmt(n: int) -> str:
    return f"{n:,}"


def _box(ax, x, y, w, h, text, fontsize=11, lw=1.6, weight="bold", fc="white"):
    patch = FancyBboxPatch(
        (x - w / 2, y - h / 2),
        w,
        h,
        boxstyle="round,pad=0.012,rounding_size=0.08",
        linewidth=lw,
        edgecolor="black",
        facecolor=fc,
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
        fontfamily=FONT,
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
    ap.add_argument("--n-dead", type=int, default=105)
    ap.add_argument("--n-alive", type=int, default=669)
    ap.add_argument("--disease", default="acute pancreatitis")
    args = ap.parse_args()

    ix = args.index.replace("_", " ")
    n0 = int(args.n_start)
    n = int(args.n_analytic)
    n_dead = int(args.n_dead)
    n_alive = int(args.n_alive)
    n_ex = n0 - n
    if n_ex < 0:
        raise SystemExit(f"n_start={n0} < n_analytic={n}")
    if n_dead + n_alive != n:
        raise SystemExit(f"Expired {n_dead} + Alive {n_alive} != analytic {n}")

    out = (
        Path(args.proj)
        / f"by_index/\u3010success\u3011{args.index}"
        / "summary_results"
        / "Figures"
    )
    pdf_dir = out / "pdf"
    md_dir = out / "image_information"
    pdf_dir.mkdir(parents=True, exist_ok=True)
    md_dir.mkdir(parents=True, exist_ok=True)

    fig, ax = plt.subplots(figsize=(8.6, 9.2), dpi=150)
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 12)
    ax.axis("off")
    fig.patch.set_facecolor("white")
    ax.set_facecolor("white")

    cx = 4.0
    y_top, y_ex, y_db, y_bot, y_fork = 10.85, 8.95, 6.55, 4.35, 1.85
    w_top, h_top = 7.0, 1.25
    w_ex, h_ex = 4.4, 1.25
    w_db, h_db = 3.0, 0.9
    w_bot, h_bot = 3.4, 0.95
    w_fk, h_fk = 2.6, 0.95

    _box(
        ax, cx, y_top, w_top, h_top,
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
        ax, x_ex, y_ex, w_ex, h_ex,
        "Excluded:\n"
        f"Insufficient {ix} trajectory data\n"
        f"This step excluded n={_fmt(n_ex)}\n"
        f"MIMIC-IV (n={_fmt(n_ex)})",
        fontsize=10,
    )

    y_db_top = y_db + h_db / 2
    _vline(ax, cx, y_junc, y_db_top)
    _box(ax, cx, y_db, w_db, h_db, f"MIMIC-IV\nn={_fmt(n)}", fontsize=12)
    _arrow_down(ax, cx, y_db - h_db / 2, y_bot + h_bot / 2)
    _box(ax, cx, y_bot, w_bot, h_bot, f"Study cohort\nn={_fmt(n)}", fontsize=12)

    # CONSORT 底部分叉：Expired / Alive
    y_fork_top = y_fork + h_fk / 2
    _vline(ax, cx, y_bot - h_bot / 2, y_fork_top + 0.35)
    x_dead, x_alive = 2.35, 5.65
    _hline(ax, x_dead, x_alive, y_fork_top + 0.35)
    _vline(ax, x_dead, y_fork_top + 0.35, y_fork_top)
    _vline(ax, x_alive, y_fork_top + 0.35, y_fork_top)
    _box(
        ax, x_dead, y_fork, w_fk, h_fk,
        f"Expired\nn={_fmt(n_dead)}",
        fontsize=12, fc="#F4C7C3",
    )
    _box(
        ax, x_alive, y_fork, w_fk, h_fk,
        f"Alive\nn={_fmt(n_alive)}",
        fontsize=12, fc="#CDE8D0",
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
                "CONSORT 纳排流程图（单库 MIMIC-IV）：",
                f"- 顶框：{args.disease} ICU MIMIC-IV baseline analytic pool n={_fmt(n0)}。",
                f"- 右侧 Exclude：本步排除 {ix} 轨迹不足 n={_fmt(n_ex)}（{n0} − {n}）。",
                f"- 中栏：MIMIC-IV n={_fmt(n)}。",
                f"- 底栏：Study cohort n={_fmt(n)}。",
                f"- 底部分叉：Expired n={_fmt(n_dead)}；Alive n={_fmt(n_alive)}（{n_dead}+{n_alive}={n}）。",
                "",
                "### 图上标注",
                f"- 起点 n={_fmt(n0)}；排除 n={_fmt(n_ex)}；分析集 n={_fmt(n)}；Expired n={_fmt(n_dead)}；Alive n={_fmt(n_alive)}。",
                "",
                "## 分析上下文",
                f"暴露 {ix}；结局入院锚定 28 天死亡；单库 MIMIC-IV。",
                "Exclude = 进入 JLCM 前轨迹不足。",
                "",
            ]
        ),
        encoding="utf-8",
    )
    print(f"OK → {dest}")


if __name__ == "__main__":
    main()
