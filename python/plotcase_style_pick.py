#!/usr/bin/env python3
"""After project figures exist, randomly lock one PlotCase palette and layout.

Figure type and numbers stay unchanged. Same-family PlotCase cases supply the
project-wide color tone and layout tokens. Same project keeps the lock unless --force.
"""
from __future__ import annotations

import argparse
import fcntl
import json
import os
import random
import re
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from plotcase_mcp_client import mcp_available, mcp_call  # noqa: E402

HEX_RE = re.compile(r"#(?:[0-9A-Fa-f]{6}|[0-9A-Fa-f]{3})\b")
SKIP_HEX = {
    "#FFFFFF", "#FFFFFE", "#000000", "#111111", "#FAFAFA", "#F8F8F8",
    "#F5F5F5", "#EEEEEE", "#E5E5E5", "#DDDDDD", "#CCCCCC", "#BBBBBB",
    "#AAAAAA", "#999999", "#888888", "#777777", "#666666", "#333333",
    "#222222", "#4B5563", "#6B7280", "#9CA3AF", "#D1D5DB", "#F3F4F6",
}

FAMILY_SPEC = {
    "forest": {
        "queries": ["forest plot subgroup Cox", "forest plot effect size"],
        "chart_family": "forest",
        "categories": {"森林图"},
        "filename": re.compile(r"forest|subgroup|亚组", re.I),
    },
    "km": {
        "queries": ["Kaplan Meier survival", "Kaplan_Meier", "survival curve"],
        "chart_family": "survival",
        "categories": {"生存分析", "曲线图"},
        "filename": re.compile(r"kaplan|meier|\bkm\b|survival curve", re.I),
    },
    "rcs": {
        "queries": ["restricted cubic spline", "smooth curve"],
        "chart_family": None,
        "categories": {"point"},
        "filename": re.compile(r"\brcs\b|restricted cubic|spline", re.I),
    },
    "roc": {
        "queries": ["ROC curve", "ROC", "smooth curve"],
        "chart_family": None,
        "categories": {"曲线图"},
        "filename": re.compile(r"\broc\b|auc", re.I),
    },
    "boxplot": {
        "queries": ["boxplot violin grouped", "boxplot"],
        "chart_family": "boxplot",
        "categories": {"boxplot", "violin", "云雨图"},
        "filename": re.compile(r"box\s*plot|violin|boxplot", re.I),
    },
    "heatmap": {
        "queries": ["correlation heatmap", "heatmap"],
        "chart_family": None,
        "categories": {"heatmap"},
        "filename": re.compile(r"heatmap|correlation", re.I),
    },
    "flowchart": {
        "queries": ["flowchart"],
        "chart_family": None,
        "categories": {"流程图"},
        "filename": re.compile(r"flow\s*chart|consort|纳排|participant selection", re.I),
    },
}

DEFAULT_COLORS = ["#CE4844", "#2A73BA", "#63C6A1", "#9E96DC", "#E09F3E", "#1B4F72"]
LEAD_FAMILY_ORDER = ("forest", "km", "boxplot", "rcs", "roc", "heatmap", "flowchart")
LAYOUT_THEMES = ("classic", "bw")
LAYOUT_LEGENDS = ("right", "bottom", "top")
LAYOUT_LINETYPES = ("solid", "dashed")
LAYOUT_SHAPES = (15, 16, 18, 21, 22)
THEME_RE = re.compile(r"theme_(classic|bw|minimal|linedraw|light)\b")
LEGEND_RE = re.compile(
    r"legend\.position\s*=\s*['\"]?(none|right|left|bottom|top)",
    re.I,
)
LINETYPE_RE = re.compile(
    r"linetype\s*=\s*['\"]?(solid|dashed|dotted|dotdash|longdash|[0-9]+)",
    re.I,
)
SHAPE_RE = re.compile(r"(?:shape|pch|ci_pch)\s*=\s*c?\(?\s*([0-9]+)", re.I)


def engine_root() -> Path:
    env = os.environ.get("MEDICAL_BLOCKS_ROOT", "").strip()
    if env and Path(env).is_dir():
        return Path(env)
    return HERE.parent


def _norm_hex(h: str) -> str:
    h = h.strip().upper()
    if len(h) == 4:
        h = "#" + "".join(ch * 2 for ch in h[1:])
    return h


def _rgb(h: str) -> tuple[int, int, int]:
    h = _norm_hex(h)
    return int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)


def _too_light_or_gray(h: str) -> bool:
    r, g, b = _rgb(h)
    mx, mn = max(r, g, b), min(r, g, b)
    lum = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
    sat = 0.0 if mx == 0 else (mx - mn) / mx
    if lum >= 0.82:
        return True
    if sat < 0.12 and lum >= 0.55:
        return True
    return False


def extract_hex_colors(code: str) -> list[str]:
    out: list[str] = []
    seen: set[str] = set()
    for m in HEX_RE.findall(code or ""):
        c = _norm_hex(m)
        if c in SKIP_HEX or c in seen or _too_light_or_gray(c):
            continue
        seen.add(c)
        out.append(c)
    return out


def first_visible_color(colors: list[str], default: str = "#2A73BA") -> str:
    for c in colors:
        if not _too_light_or_gray(c):
            return c
    return colors[0] if colors else default


def _as_cat_set(cat: Any) -> set[str]:
    if cat is None:
        return set()
    if isinstance(cat, list):
        return {str(x) for x in cat}
    return {str(cat)}


def family_match(item: dict[str, Any], family: str) -> bool:
    spec = FAMILY_SPEC[family]
    cf = item.get("chartFamily")
    if spec["chart_family"] and cf == spec["chart_family"]:
        return True
    cats = _as_cat_set(item.get("category"))
    if cats & spec["categories"] and family in {"forest", "km", "boxplot", "heatmap", "flowchart"}:
        if family == "km":
            title = str(item.get("title") or item.get("id") or "")
            return "kaplan" in title.lower() or "生存" in title or cf == "survival"
        return True
    if family == "rcs":
        blob = " ".join(
            [
                str(item.get("id") or ""),
                str(item.get("title") or ""),
                " ".join(item.get("tags") or []),
            ]
        ).lower()
        return "spline" in blob or "smooth" in blob or "平滑" in blob
    if family == "roc":
        # PlotCase has no dedicated ROC case; keep curve/line near-matches only.
        blob = " ".join(
            [
                str(item.get("id") or ""),
                str(item.get("title") or ""),
                " ".join(item.get("tags") or []),
                str(cf or ""),
            ]
        ).lower()
        if cf in {"network", "heatmap", "forest", "boxplot"}:
            return False
        if any(tok in blob for tok in ("柱", "bar", "基线", "环形", "heatmap", "网络")):
            return False
        return any(tok in blob for tok in ("roc", "auc", "curve", "曲线", "smooth", "line"))
    return False


def collect_candidates(family: str) -> list[dict[str, Any]]:
    spec = FAMILY_SPEC[family]
    seen: dict[str, dict[str, Any]] = {}
    for q in spec["queries"]:
        data = mcp_call(
            "plotcase_search_cases",
            {"query": q, "type": "plot-case", "limit": 10, "scope": "meta"},
        )
        for it in data.get("results") or []:
            cid = str(it.get("id") or "")
            if not cid or cid in seen:
                continue
            if family_match(it, family):
                seen[cid] = it
    return list(seen.values())


def load_history(path: Path) -> list[dict[str, Any]]:
    if not path.exists():
        return []
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return list(data.get("runs") or [])
    except Exception:
        return []


def recent_case_ids(history: list[dict[str, Any]], family: str, n: int = 1) -> set[str]:
    ids: list[str] = []
    for run in reversed(history):
        fam = ((run.get("families") or {}).get(family) or {})
        cid = fam.get("case_id")
        if cid:
            ids.append(str(cid))
        if len(ids) >= n:
            break
    return set(ids)


def pick_case(cands: list[dict[str, Any]], avoid: set[str], rng: random.Random) -> dict[str, Any] | None:
    if not cands:
        return None
    pool = [c for c in cands if str(c.get("id")) not in avoid] or list(cands)
    return rng.choice(pool)


def tokens_from_case(
    family: str,
    case_id: str,
    code: str,
    rng: random.Random | None = None,
) -> dict[str, Any]:
    colors = extract_hex_colors(code)
    if len(colors) < 2:
        colors = (colors + DEFAULT_COLORS)[:6]
    vis = first_visible_color(colors)
    vis2 = first_visible_color(colors[1:] + colors, default=vis)
    tok: dict[str, Any] = {
        "case_id": case_id,
        "colors": colors[:8],
        "ci_col": vis,
        "curve_col": vis,
        "youden_col": vis2,
        "rcs_color1": colors[0],
        "rcs_color2": vis2,
        "rcs_color3": vis,
        "km_palette": colors[:4],
        "box_palette": colors[:6],
    }
    if family == "flowchart":
        # CONSORT structure stays; only optional accent colors
        tok["keep_consort"] = True
    if family == "roc":
        tok["keep_roc_geometry"] = True
    tok["layout"] = extract_layout(code)
    return tok


def extract_layout(code: str) -> dict[str, Any]:
    text = code or ""
    layout: dict[str, Any] = {}
    m = THEME_RE.search(text)
    if m:
        theme = m.group(1).lower()
        layout["theme"] = theme if theme in LAYOUT_THEMES else "classic"
    m = LEGEND_RE.search(text)
    if m:
        pos = m.group(1).lower()
        if pos in LAYOUT_LEGENDS:
            layout["legend_position"] = pos
    m = LINETYPE_RE.search(text)
    if m:
        raw = m.group(1).lower()
        layout["linetype"] = "dashed" if raw in {"dashed", "dotted", "2", "3"} else "solid"
    m = SHAPE_RE.search(text)
    if m:
        shape = int(m.group(1))
        if shape in LAYOUT_SHAPES:
            layout["point_shape"] = shape
    if "panel.grid" in text and "element_blank" in text:
        layout["panel_grid"] = False
    elif "panel.grid.major" in text:
        layout["panel_grid"] = True
    return layout


def complete_layout(extracted: dict[str, Any], rng: random.Random) -> dict[str, Any]:
    layout = {
        "theme": extracted.get("theme") if extracted.get("theme") in LAYOUT_THEMES else rng.choice(LAYOUT_THEMES),
        "legend_position": extracted.get("legend_position")
        if extracted.get("legend_position") in LAYOUT_LEGENDS
        else rng.choice(LAYOUT_LEGENDS),
        "linetype": extracted.get("linetype")
        if extracted.get("linetype") in LAYOUT_LINETYPES
        else rng.choice(LAYOUT_LINETYPES),
        "point_shape": extracted.get("point_shape")
        if extracted.get("point_shape") in LAYOUT_SHAPES
        else rng.choice(LAYOUT_SHAPES),
        "panel_grid": bool(extracted["panel_grid"]) if "panel_grid" in extracted else False,
    }
    return layout


def layout_signature(layout: dict[str, Any]) -> str:
    return "|".join(
        [
            str(layout.get("theme") or ""),
            str(layout.get("legend_position") or ""),
            str(layout.get("linetype") or ""),
            str(layout.get("point_shape") or ""),
            str(int(bool(layout.get("panel_grid")))),
        ]
    )


def unify_master(
    picked: dict[str, Any],
    rng: random.Random,
    history: list[dict[str, Any]],
) -> dict[str, Any]:
    lead_fam = next((f for f in LEAD_FAMILY_ORDER if f in picked and picked[f].get("colors")), None)
    lead = picked.get(lead_fam) or {}
    colors = [c for c in (lead.get("colors") or []) if c]
    if len(colors) < 2:
        colors = list(DEFAULT_COLORS)
    extracted = dict(lead.get("layout") or {})
    layout = complete_layout(extracted, rng)
    last_sig = None
    for run in reversed(history):
        last_sig = ((run.get("master") or {}).get("layout_signature"))
        if last_sig:
            break
    if last_sig and layout_signature(layout) == last_sig:
        layout["legend_position"] = LAYOUT_LEGENDS[
            (LAYOUT_LEGENDS.index(layout["legend_position"]) + 1) % len(LAYOUT_LEGENDS)
        ]
        if layout_signature(layout) == last_sig:
            layout["theme"] = "bw" if layout["theme"] == "classic" else "classic"
    return {
        "palette_source_family": lead_fam,
        "palette_source_case": lead.get("case_id"),
        "colors": colors[:8],
        "layout": layout,
        "layout_signature": layout_signature(layout),
    }


def apply_master_colors(tok: dict[str, Any], colors: list[str]) -> dict[str, Any]:
    vis = first_visible_color(colors)
    vis2 = first_visible_color(colors[1:] + colors, default=vis)
    tok["colors"] = colors[:8]
    tok["ci_col"] = vis
    tok["curve_col"] = vis
    tok["youden_col"] = vis2
    tok["rcs_color1"] = colors[0]
    tok["rcs_color2"] = vis2
    tok["rcs_color3"] = colors[2] if len(colors) > 2 else vis
    tok["km_palette"] = colors[:4]
    tok["box_palette"] = colors[:6]
    return tok


def detect_families(project: Path) -> list[str]:
    names: list[str] = []
    for pat in ("**/Figures/pdf/*.pdf", "**/Figures/*.pdf", "**/summary_results/Figures/pdf/*.pdf"):
        for p in project.glob(pat):
            names.append(p.name)
    found = []
    for fam, spec in FAMILY_SPEC.items():
        if any(spec["filename"].search(n) for n in names):
            found.append(fam)
    if not found:
        # Filenames may be nonstandard; still lock the common clinical families.
        found = ["forest", "km", "rcs", "roc", "boxplot", "flowchart"]
    return found


def pick_project_styles(project: Path, force: bool = False, seed: int | None = None) -> dict[str, Any]:
    project = project.resolve()
    reports = project / "reports"
    reports.mkdir(parents=True, exist_ok=True)
    lock_path = reports / "plotcase_style_lock.json"
    gate = reports / "plotcase_style_pick.lock"
    with gate.open("a+", encoding="utf-8") as lf:
        fcntl.flock(lf.fileno(), fcntl.LOCK_EX)
        if lock_path.exists() and not force:
            old = json.loads(lock_path.read_text(encoding="utf-8"))
            master = old.get("master") or {}
            if master.get("colors") and master.get("layout"):
                return old
            # 旧锁只有配色、没有全文版式时重抽

        if os.environ.get("MEDICAL_BLOCKS_PLOTCASE_STYLE", "1") == "0":
            return {"enable": False, "reason": "env_disabled"}

        if not mcp_available():
            err = {
                "enable": False,
                "reason": "plotcase_mcp_unavailable",
                "mcp": "http://127.0.0.1:17890/mcp",
                "picked_at": datetime.now(timezone.utc).isoformat(),
            }
            (reports / "plotcase_style_error.json").write_text(
                json.dumps(err, ensure_ascii=False, indent=2), encoding="utf-8"
            )
            return err

        rng = random.Random(seed if seed is not None else random.SystemRandom().randint(1, 10**9))
        hist_path = engine_root() / ".cache" / "plotcase_style_history.json"
        history = load_history(hist_path)
        families = detect_families(project)
        picked: dict[str, Any] = {}
        union_colors: list[str] = []

        for fam in families:
            cands = collect_candidates(fam)
            avoid = recent_case_ids(history, fam)
            chosen = pick_case(cands, avoid, rng)
            if not chosen:
                fallback = list(DEFAULT_COLORS)
                rng.shuffle(fallback)
                picked[fam] = {
                    "case_id": None,
                    "reason": "no_compatible_case",
                    "colors": fallback,
                    "ci_col": fallback[0],
                    "curve_col": fallback[0],
                    "youden_col": fallback[1],
                    "km_palette": fallback[:4],
                    "box_palette": fallback[:6],
                    "rcs_color1": fallback[0],
                    "rcs_color2": fallback[1],
                    "rcs_color3": fallback[2],
                }
                for c in fallback:
                    if c not in union_colors:
                        union_colors.append(c)
                continue
            cid = str(chosen["id"])
            got = mcp_call("plotcase_get_case", {"id": cid, "preset": "code"})
            code = ""
            if isinstance(got, dict):
                code = str(got.get("code") or "")
            tok = tokens_from_case(fam, cid, code, rng=rng)
            tok["title"] = chosen.get("title") or cid
            tok["n_candidates"] = len(cands)
            picked[fam] = tok

        master = unify_master(picked, rng, history)
        union_colors = list(master["colors"])
        for fam, tok in list(picked.items()):
            picked[fam] = apply_master_colors(tok, union_colors)

        lock = {
            "enable": True,
            "mcp": "http://127.0.0.1:17890/mcp",
            "project": str(project),
            "seed": seed,
            "picked_at": datetime.now(timezone.utc).isoformat(),
            "plot_colors": union_colors[:8],
            "master": master,
            "families": picked,
            "note": "Figure type and statistics unchanged; one project-wide palette and layout from PlotCase.",
        }
        lock_path.write_text(json.dumps(lock, ensure_ascii=False, indent=2), encoding="utf-8")

        history.append(
            {
                "project": str(project),
                "picked_at": lock["picked_at"],
                "master": {
                    "layout_signature": master.get("layout_signature"),
                    "palette_source_case": master.get("palette_source_case"),
                },
                "families": {
                    k: {"case_id": v.get("case_id")}
                    for k, v in picked.items()
                },
            }
        )
        hist_path.parent.mkdir(parents=True, exist_ok=True)
        hist_path.write_text(
            json.dumps({"runs": history[-40:]}, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        return lock


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", required=True)
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--seed", type=int, default=None)
    args = ap.parse_args()
    lock = pick_project_styles(Path(args.project), force=args.force, seed=args.seed)
    print(json.dumps(lock, ensure_ascii=False, indent=2))
    if not lock.get("enable"):
        sys.exit(0 if lock.get("reason") == "env_disabled" else 2)


if __name__ == "__main__":
    main()
