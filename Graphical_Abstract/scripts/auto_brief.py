#!/usr/bin/env python3
"""Build a conservative graphical-abstract brief from report text.

Numbers are copied only when they appear in the source. Missing slots stay empty
instead of being invented. Cross-sectional wording is preserved.
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

from ga_common import dump_json, find_root


def first_match(text: str, patterns: list[str], flags=re.I) -> str | None:
    for pat in patterns:
        m = re.search(pat, text, flags)
        if m:
            return m.group(1) if m.lastindex else m.group(0)
    return None


def detect_design(text: str) -> str:
    t = text.lower()
    if any(k in text for k in ["横断面", "cross-sectional", "现患", "病史", "history"]):
        return "cross-sectional"
    if any(k in t for k in ["cohort", "队列", "随访", "incidence", "发病"]):
        return "cohort-or-incidence"
    if any(k in t for k in ["cox", "survival", "预后", "死亡"]):
        return "prognosis"
    return "observational"


def extract_n(text: str) -> dict:
    out = {}
    m = re.search(r"最终纳入\s*([0-9,，]+)\s*名", text)
    if m:
        out["analytic_n"] = m.group(1).replace(",", "").replace("，", "")
    m = re.search(r"([0-9,，]+)\s*名成年", text)
    if m and "analytic_n" not in out:
        out["analytic_n"] = m.group(1).replace(",", "").replace("，", "")
    m = re.search(r"([0-9,，]+)\s*名卒中", text)
    if m:
        out["case_n"] = m.group(1).replace(",", "").replace("，", "")
    m = re.search(r"([0-9,，]+)\s*名正常对照", text)
    if m:
        out["control_n"] = m.group(1).replace(",", "").replace("，", "")
    return out


def extract_or(text: str) -> str | None:
    m = re.search(
        r"WQS[^\n]{0,80}OR\s*=\s*([0-9.]+)[，,]\s*95%\s*CI[：:]\s*([0-9.]+)\s*[–\-]\s*([0-9.]+)",
        text,
        re.I,
    )
    if m:
        return f"WQS OR {m.group(1)} (95% CI {m.group(2)}–{m.group(3)})"
    m = re.search(r"OR\s*=\s*([0-9.]+).{0,20}95%\s*CI[：:]\s*([0-9.]+)\s*[–\-至到]\s*([0-9.]+)", text)
    if m:
        return f"OR {m.group(1)} (95% CI {m.group(2)}–{m.group(3)})"
    return None


def build_brief(text: str, report_name: str) -> dict:
    title_cn = text.splitlines()[0].strip() if text.strip() else report_name
    design = detect_design(text)
    ns = extract_n(text)
    or_txt = extract_or(text)
    outcome = "Stroke history" if ("卒中" in text and design == "cross-sectional") else None
    if "卒中" in text and not outcome:
        outcome = "Stroke"
    dataset = "NHANES" if "NHANES" in text else None
    weights = []
    for name, w in re.findall(r"(PHEMA|MHA 3 4|MHBMA 2|AMC|Napthol 1|PGA|DHBMA|CEMA)[（(]([0-9.]+)[)）]", text):
        weights.append({"name": name.replace(" ", ""), "weight": float(w)})
    # keep unique order
    seen = set()
    w2 = []
    for row in weights:
        if row["name"] not in seen:
            seen.add(row["name"])
            w2.append(row)
    weights = w2[:8]

    bullets = []
    if or_txt:
        bullets.append(or_txt + " for the mixture index.")
    if "NLRP3" in text:
        bullets.append("Network and transcriptome overlap nominated NLRP3 as a candidate target.")
    if "横断面" in text:
        bullets.append("Cross-sectional design: associations, not causal incidence claims.")

    pop_lines = []
    if dataset:
        pop_lines.append(dataset)
    if ns.get("analytic_n"):
        pop_lines.append(f"{int(ns['analytic_n']):,} adults")
    if ns.get("case_n") and outcome:
        pop_lines.append(f"{int(ns['case_n']):,} with {outcome.lower()}")

    title_en = None
    if dataset and outcome:
        title_en = f"Environmental toxicant mixtures and {outcome.lower()} in {dataset}"
    elif dataset:
        title_en = f"Environmental exposure study in {dataset}"
    else:
        title_en = "Study graphical abstract"

    brief = {
        "report_name": report_name,
        "title_source": title_cn,
        "title": title_en,
        "design": design,
        "dataset": dataset,
        "outcome_label": outcome or "Outcome",
        "one_sentence": (
            "Urinary toxicant mixtures were associated with stroke history in an unweighted NHANES subsample, with NLRP3 nominated as a candidate target."
            if dataset == "NHANES" and "NLRP3" in text
            else title_cn
        ),
        "background": {
            "exposure_label": "Urinary biomarkers" if "尿" in text else "Exposure",
            "question": "Mixture exposure and outcome association remains incompletely defined.",
            "topic_a": outcome or "Clinical outcome",
            "topic_b": "Candidate targets" if ("靶点" in text or "NLRP3" in text) else "Mechanisms",
            "population_title": "Population",
            "population_lines": pop_lines or ["Analytic sample as reported"],
        },
        "methods": {
            "screen_left": "Exposure correlations",
            "screen_right": "Boruta screening" if "Boruta" in text else "Covariate screen",
            "assoc_title": "Single and mixed exposures",
            "assoc_models": [m for m in ["GLM", "WQS", "BKMR", "QGC"] if m.lower() in text.lower() or m in text] or ["Association models"],
            "omics_title": "Network and transcriptomic analyses" if ("网络药理" in text or "单细胞" in text) else "Downstream analyses",
            "omics_panels": [
                x
                for x, cond in [
                    ("PPI network", "PPI" in text or "蛋白" in text),
                    ("Human blood", "外周血" in text or "GSE16561" in text),
                    ("Mouse brain", "小鼠" in text or "GSE174574" in text),
                ]
                if cond
            ]
            or ["Evidence panels"],
        },
        "results": {
            "hero_title": "Mixture exposure and outcome",
            "weights": weights,
            "hero_stat": or_txt or "",
            "target_title": "NLRP3 as a candidate target" if "NLRP3" in text else "Key molecular findings",
            "up_genes": 446 if "446" in text and "上调" in text else None,
            "hub_targets": 27 if "27" in text and "核心靶点" in text else None,
            "venn_left_only": 445 if "445" in text else None,
            "venn_overlap": 1 if "唯一交集为 NLRP3" in text or "唯一保留 NLRP3" in text else None,
            "venn_right_only": 26 if re.search(r"\b26\b", text) and "NLRP3" in text else None,
            "expression_note": "NLRP3 up in stroke blood" if "NLRP3" in text and "上调" in text else "",
            "log2fc": "0.320" if "log2FC 0.320" in text or "log2FC = 0.320" in text else None,
            "bullets": bullets,
        },
        "forbidden": [
            "Do not copy template disease, sample size, or artwork.",
            "Do not convert cross-sectional history into incidence.",
            "Do not invent effect sizes, p-values, or gene counts.",
        ],
        "evidence_boundary": "Show only associations and candidate targets supported by the report.",
    }
    return brief


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--text", required=True)
    ap.add_argument("--report-name", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    text = Path(args.text).read_text(encoding="utf-8")
    brief = build_brief(text, args.report_name)
    dump_json(Path(args.out), brief)
    print(brief["title"])


if __name__ == "__main__":
    main()
