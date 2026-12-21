#!/usr/bin/env python3
"""SHAP / matplotlib 发表字体：Times New Roman；sans 与 mathtext 不得回落到 DejaVu。

Blocks/17_shap 共用。课题脚本禁止再复制一份 rcParams。
"""
from __future__ import annotations

TIMES_STACK = [
    "Times New Roman",
    "TimesNewRoman",
    "Liberation Serif",
    "Nimbus Roman",
    "Times",
]


def apply_times_rc(plt) -> None:
    """把 serif / sans / mathtext 全部钉到 Times 系。"""
    plt.rcParams.update(
        {
            "font.family": "serif",
            "font.serif": TIMES_STACK,
            "font.sans-serif": TIMES_STACK,
            "mathtext.fontset": "custom",
            "mathtext.rm": "Times New Roman",
            "mathtext.it": "Times New Roman:italic",
            "mathtext.bf": "Times New Roman:bold",
            "mathtext.default": "rm",
            "axes.unicode_minus": False,
            "pdf.fonttype": 42,
            "ps.fonttype": 42,
        }
    )


def force_times(fig=None, plt=None) -> None:
    """递归把图内 Text 改成 Times New Roman（含 italic 数值标注）。"""
    from matplotlib.font_manager import FontProperties

    if fig is None:
        if plt is None:
            import matplotlib.pyplot as plt  # noqa: WPS433
        fig = plt.gcf()
    name = "Times New Roman"
    fp_rm = FontProperties(family=name, style="normal")
    fp_it = FontProperties(family=name, style="italic")

    def _one(t):
        if t is None:
            return
        try:
            style = str(getattr(t, "get_fontstyle", lambda: "normal")() or "normal")
            fp = fp_it if ("italic" in style or "oblique" in style) else fp_rm
            t.set_fontproperties(fp)
            t.set_fontfamily(name)
            t.set_fontname(name)
        except Exception:
            try:
                t.set_fontfamily("serif")
                t.set_fontname(name)
            except Exception:
                pass

    def _walk(obj, depth=0):
        if obj is None or depth > 8:
            return
        if type(obj).__name__ == "Text":
            _one(obj)
        if hasattr(obj, "get_children"):
            for ch in obj.get_children():
                _walk(ch, depth + 1)

    for ax in fig.get_axes():
        _one(getattr(ax, "title", None))
        _one(getattr(ax.xaxis, "label", None))
        _one(getattr(ax.yaxis, "label", None))
        for lab in list(ax.get_xticklabels()) + list(ax.get_yticklabels()):
            _one(lab)
        _walk(ax)
    for t in list(fig.texts):
        _one(t)
    _walk(fig)


def display_label(name: str) -> str:
    """发表展示名：编程下划线改为空格。"""
    return str(name).replace("_", " ")
