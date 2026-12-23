#!/usr/bin/env python3
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from plotcase_style_pick import (
    extract_hex_colors,
    family_match,
    tokens_from_case,
    first_visible_color,
    extract_layout,
    unify_master,
    apply_master_colors,
)
import random


def test_extract_skips_gray_keeps_accents():
    code = '''
      scale_fill_manual(values = c("FALSE" = "#D97706", "TRUE" = "#2563EB"))
      color = "grey35"
      color = "#FFFFFF"
    '''
    cols = extract_hex_colors(code)
    assert "#D97706" in cols
    assert "#2563EB" in cols
    assert "#FFFFFF" not in cols
    cols2 = extract_hex_colors('ci = "#F3F4F6"; accent = "#2563EB"')
    assert "#F3F4F6" not in cols2
    assert "#2563EB" in cols2


def test_family_match_forest_and_rejects_network_for_roc():
    assert family_match({"id": "亚组分析森林图", "category": ["森林图"], "chartFamily": "forest"}, "forest")
    assert not family_match({"id": "环形网络", "category": "network", "chartFamily": "network"}, "roc")
    assert family_match({"id": "Kaplan_Meier生存曲线", "category": ["曲线图", "生存分析"], "chartFamily": "survival"}, "km")
    assert not family_match({"id": "多指标基线图", "title": "多指标基线图", "category": ["柱状图"]}, "roc")
    assert family_match({"id": "ROC曲线示意", "title": "ROC curve", "category": ["曲线图"]}, "roc")
    assert first_visible_color(["#F3F4F6", "#D97706"]) == "#D97706"


def test_tokens_need_two_colors():
    tok = tokens_from_case("km", "Kaplan_Meier生存曲线", 'palette = c("#83b2d3", "#fbb463")')
    assert tok["km_palette"][0] == "#83B2D3"
    assert tok["km_palette"][1] == "#FBB463"


def test_extract_layout_and_unify_master_colors():
    lay = extract_layout('theme_bw() + theme(legend.position = "bottom") + geom_point(shape = 21)')
    assert lay["theme"] == "bw"
    assert lay["legend_position"] == "bottom"
    assert lay["point_shape"] == 21
    rng = random.Random(1)
    picked = {
        "forest": {"case_id": "亚组分析森林图", "colors": ["#D97706", "#2563EB"], "layout": lay},
        "km": {"case_id": "Kaplan_Meier生存曲线", "colors": ["#83B2D3", "#FBB463"], "layout": {}},
    }
    master = unify_master(picked, rng, history=[])
    assert master["palette_source_family"] == "forest"
    assert master["colors"][:2] == ["#D97706", "#2563EB"]
    km = apply_master_colors(dict(picked["km"]), master["colors"])
    forest = apply_master_colors(dict(picked["forest"]), master["colors"])
    assert km["km_palette"][:2] == forest["colors"][:2]
    assert master["layout"]["legend_position"] in {"right", "bottom", "top"}


if __name__ == "__main__":
    test_extract_skips_gray_keeps_accents()
    test_family_match_forest_and_rejects_network_for_roc()
    test_tokens_need_two_colors()
    test_extract_layout_and_unify_master_colors()
    print("OK: test_plotcase_style_tokens")
