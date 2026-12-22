#!/usr/bin/env python3
"""Figure S2: Dynamic vs Static AUC (fcimb-16-1871653 style).

Literature layout (image 2.tif): stacked panels a/b, both Time-dependent AUC vs Days,
orange Dynamic + blue Static, error bars, per-day p labels, classic axes.

WPR:
  a = MIMIC-IV derivation
  b = eICU-CRD external validation
"""
from __future__ import annotations

from pathlib import Path

import argparse
_ap = argparse.ArgumentParser()
_ap.add_argument("--index", default="WPR")
_ap.add_argument("--proj", default="/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177")
_args = _ap.parse_args()

import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

PROJ = Path(_args.proj)
IX_ROOT = PROJ / f"by_index/【success】{_args.index}"
# 优先库级 Tables（完整 1–14）；summary CSV 可被 prune，勿排第一
MIMIC_CSV = [
    IX_ROOT / f"mimic/Tables/Table_Weibull_Dynamic_Compare_{_args.index}.csv",
    IX_ROOT / f"mimic/Tables/_archive/Table_Weibull_Dynamic_Compare_{_args.index}.csv",
    IX_ROOT / f"mimic/step21_trajectory_weibull_compare/Tables/Table_Weibull_Dynamic_Compare_{_args.index}.csv",
    IX_ROOT / f"summary_results/Tables/Table_Weibull_Dynamic_Compare_{_args.index}_MIMIC.csv",
]
EICU_CSV = [
    IX_ROOT / f"eicu/Tables/Table_Weibull_Dynamic_Compare_{_args.index}.csv",
    IX_ROOT / f"eicu/Tables/_archive/Table_Weibull_Dynamic_Compare_{_args.index}.csv",
    IX_ROOT / f"eicu/step21_trajectory_weibull_compare/Tables/Table_Weibull_Dynamic_Compare_{_args.index}.csv",
    IX_ROOT / f"summary_results/Tables/Table_Weibull_Dynamic_Compare_{_args.index}_eICU.csv",
]
OUT_PDF = (
    IX_ROOT
    / "summary_results/Figures/pdf"
    / "Figure S2. Dynamic versus static prediction discrimination.pdf"
)
OUT_MD = (
    IX_ROOT
    / "summary_results/Figures/image_information"
    / "Figure S2. Dynamic versus static prediction discrimination.md"
)

COL_DYN = "#D55E00"
COL_STAT = "#0072B2"


def _fmt_p(p: float) -> str:
    if not np.isfinite(p):
        return ""
    if p < 0.001:
        return "<0.001"
    return f"{p:.3f}"


def _load_first(cands: list[Path]) -> tuple[pd.DataFrame, Path]:
    for p in cands:
        if p.is_file():
            df = pd.read_csv(p)
            df = df.sort_values("landmark").reset_index(drop=True)
            # require non-null AUC for at least one landmark
            if "auc_dyn" in df.columns and df["auc_dyn"].notna().any():
                return df, p
    raise FileNotFoundError(f"no usable CSV among: {[str(x) for x in cands]}")


def _panel(ax, df: pd.DataFrame, *, letter: str, title_note: str = "") -> None:
    ok = np.isfinite(df["auc_dyn"].to_numpy(float)) & np.isfinite(df["auc_weib"].to_numpy(float))
    d = df.loc[ok].reset_index(drop=True)
    x = d["landmark"].to_numpy(float)
    dyn = d["auc_dyn"].to_numpy(float)
    dyn_lo = d["auc_dyn_low"].to_numpy(float)
    dyn_hi = d["auc_dyn_high"].to_numpy(float)
    st = d["auc_weib"].to_numpy(float)
    st_lo = d["auc_weib_low"].to_numpy(float)
    st_hi = d["auc_weib_high"].to_numpy(float)
    pvals = d["p_auc"].to_numpy(float)

    # 防 CI 缺失导致负误差
    dyn_lo = np.where(np.isfinite(dyn_lo), dyn_lo, dyn)
    dyn_hi = np.where(np.isfinite(dyn_hi), dyn_hi, dyn)
    st_lo = np.where(np.isfinite(st_lo), st_lo, st)
    st_hi = np.where(np.isfinite(st_hi), st_hi, st)

    ax.errorbar(
        x,
        dyn,
        yerr=[np.maximum(dyn - dyn_lo, 0), np.maximum(dyn_hi - dyn, 0)],
        fmt="o-",
        color=COL_DYN,
        ecolor=COL_DYN,
        elinewidth=1.0,
        capsize=2.5,
        markersize=5.5,
        linewidth=1.6,
        label="Dynamic prediction model",
        zorder=3,
    )
    ax.errorbar(
        x,
        st,
        yerr=[np.maximum(st - st_lo, 0), np.maximum(st_hi - st, 0)],
        fmt="o-",
        color=COL_STAT,
        ecolor=COL_STAT,
        elinewidth=1.0,
        capsize=2.5,
        markersize=5.5,
        linewidth=1.6,
        label="Static prediction model",
        zorder=2,
    )

    y_top = np.nanmax(np.vstack([dyn_hi, st_hi]), axis=0)
    for xi, yi, pv in zip(x, y_top, pvals):
        lab = _fmt_p(float(pv))
        if not lab:
            continue
        ax.text(
            xi,
            min(yi + 0.035, 0.98),
            lab,
            ha="center",
            va="bottom",
            fontsize=7.5,
            color="black",
            fontfamily="serif",
        )

    # 只画可估 landmark。未补点时 Day 1–2 的 ns(df=2) dynpred 不可估，横轴从首个可估日起。
    x_min = int(np.nanmin(x)) if len(x) else 1
    x_max = int(np.nanmax(x)) if len(x) else 14
    ax.set_xlim(x_min - 0.5, x_max + 0.5)
    ax.set_xticks(list(range(x_min, x_max + 1)))
    ax.set_ylim(0.4, 1.0)
    ax.set_yticks([0.4, 0.6, 0.8, 1.0])
    ax.set_ylabel("Time-dependent AUC", fontweight="bold", fontsize=11, fontfamily="serif")
    ax.set_xlabel("Days", fontweight="bold", fontsize=11, fontfamily="serif")
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    ax.spines["left"].set_linewidth(1.1)
    ax.spines["bottom"].set_linewidth(1.1)
    ax.tick_params(labelsize=9)
    for lab in ax.get_xticklabels() + ax.get_yticklabels():
        lab.set_fontfamily("serif")
    ax.grid(False)
    ax.text(
        -0.08,
        1.02,
        letter,
        transform=ax.transAxes,
        fontsize=14,
        fontweight="bold",
        fontfamily="serif",
        va="bottom",
        ha="left",
    )
    if title_note:
        ax.set_title(title_note, loc="left", fontsize=9, fontfamily="serif", pad=8)
    leg = ax.legend(
        loc="upper right",
        frameon=False,
        fontsize=9,
        handlelength=1.8,
        borderaxespad=0.2,
    )
    for t in leg.get_texts():
        t.set_fontfamily("serif")


def _finite_auc(df: pd.DataFrame) -> pd.DataFrame:
    ok = np.isfinite(df["auc_dyn"].to_numpy(float)) & np.isfinite(df["auc_weib"].to_numpy(float))
    return df.loc[ok].reset_index(drop=True)


def _row_line(df: pd.DataFrame) -> str:
    bits = []
    for _, r in _finite_auc(df).iterrows():
        bits.append(
            f"D{int(r['landmark'])}: dyn={r['auc_dyn']:.3f}, "
            f"static={r['auc_weib']:.3f}, p={_fmt_p(float(r['p_auc']))}"
        )
    return "; ".join(bits)


def _axis_note(df: pd.DataFrame) -> str:
    d = _finite_auc(df)
    if d.empty:
        return "- X 轴 Days；Y 轴 AUC。"
    lo, hi = int(d["landmark"].min()), int(d["landmark"].max())
    if lo > 1:
        return (
            f"- X 轴 Days {lo}–{hi}（首个可估 landmark 起画；"
            f"Day 1–{lo - 1} 上 JLCM dynpred 历史时点不足，未做历史补点）；Y 轴 AUC。"
        )
    return f"- X 轴 Days {lo}–{hi}；Y 轴 AUC。"


def main() -> None:
    df_m, path_m = _load_first(MIMIC_CSV)
    try:
        df_e, path_e = _load_first(EICU_CSV)
        has_e = True
    except FileNotFoundError:
        df_e, path_e = df_m, path_m
        has_e = False
        print("WARN: eICU Weibull CSV missing; Figure S2 panel b omitted (derivation-only)")

    OUT_PDF.parent.mkdir(parents=True, exist_ok=True)
    OUT_MD.parent.mkdir(parents=True, exist_ok=True)

    old = OUT_PDF.parent / "Figure S2. Piecewise Cox cut point search.pdf"
    old_md = OUT_MD.parent / "Figure S2. Piecewise Cox cut point search.md"
    if old.is_file():
        old.unlink()
    if old_md.is_file():
        old_md.unlink()

    plt.rcParams.update(
        {
            "font.family": "serif",
            "font.serif": ["Times New Roman", "Liberation Serif", "Nimbus Roman", "DejaVu Serif"],
            "pdf.fonttype": 42,
            "ps.fonttype": 42,
            "axes.unicode_minus": False,
        }
    )
    if has_e:
        fig, axes = plt.subplots(2, 1, figsize=(7.2, 9.0), dpi=150, sharex=False)
        fig.patch.set_facecolor("white")
        _panel(axes[0], df_m, letter="a")
        _panel(axes[1], df_e, letter="b")
        fig.tight_layout(h_pad=2.2)
        panel_b_line = f"- **面板 b（eICU-CRD validation）**：{_row_line(df_e)}"
        n_b = int(df_e.loc[df_e["auc_dyn"].notna(), "n_landmark"].iloc[0])
        data_line = "- 数据：MIMIC 与 eICU 动态对比 AUC 表"
        db_line = "- 数据库：MIMIC-IV（derivation）+ eICU-CRD（external validation）"
    else:
        fig, ax = plt.subplots(1, 1, figsize=(7.2, 4.6), dpi=150)
        fig.patch.set_facecolor("white")
        _panel(ax, df_m, letter="a")
        fig.tight_layout()
        panel_b_line = "- 单库交付：无 eICU 面板。"
        n_b = "NA"
        data_line = "- 数据：MIMIC 动态对比 AUC 表"
        db_line = "- 数据库：MIMIC-IV（single-database）"
    fig.savefig(OUT_PDF, bbox_inches="tight", facecolor="white")
    plt.close(fig)

    md = "\n".join(
        [
            "# Figure S2. Dynamic versus static prediction discrimination",
            "",
            "## 图面说明",
            "",
            "折线图（对齐 fcimb 文献 Supplementary Figure 2）：Time-dependent AUC；",
            "橙线=动态预测（JLCM landmark dynpred），蓝线=静态预测（Weibull）。",
            "误差棒=95% bootstrap CI；点上方=配对 permutation P（Dynamic vs Static）。",
            "",
            "### 图上标注",
            "",
            f"- **面板 a（MIMIC-IV derivation）**：{_row_line(df_m)}",
            panel_b_line,
            _axis_note(df_m),
            "",
            "## 分析上下文",
            "",
            (
                f"- 暴露：{_args.index} 轨迹（JLCM；单库 MIMIC-IV 分析集）"
                if not has_e
                else f"- 暴露：{_args.index} 轨迹（JLCM；外验固定发现集参数）"
            ),
            "- 结局：入院锚定 28 天院内死亡",
            (
                f"- 样本量：分析集见 Table 1；首个可估 landmark（Day 3）评估 n={int(df_m.loc[df_m['auc_dyn'].notna(), 'n_landmark'].iloc[0])}"
                if not has_e
                else (
                    f"- 样本量：面板 a 首个可估 landmark n={int(df_m.loc[df_m['auc_dyn'].notna(), 'n_landmark'].iloc[0]):,}；"
                    f"面板 b n={n_b if isinstance(n_b, str) else format(int(n_b), ',')}"
                )
            ),
            data_line,
            db_line,
            "- 是否拼图：否（上下双面板或仅 derivation）",
            "",
        ]
    )
    OUT_MD.write_text(md, encoding="utf-8")
    print(f"OK → {OUT_PDF}")
    print(f"  a MIMIC: {path_m}")
    print(f"  b eICU:  {path_e if has_e else 'MISSING'}")


if __name__ == "__main__":
    main()
