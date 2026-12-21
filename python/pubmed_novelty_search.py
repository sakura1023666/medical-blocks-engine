#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""批跑收口后自动 PubMed 四维查新，写出 reports CSV/MD，供 prune 删除未过指标。

四维默认：疾病 × 暴露(指标) × 结局 × 方法。数据集不参与去重。
命中数 > keep_max（默认 0）= 查重未过。

用法:
  python3 python/pubmed_novelty_search.py --project /mnt/g/02block_result/<病>/<课题>
  python3 python/pubmed_novelty_search.py --project ... --no-prune
  python3 python/pubmed_novelty_search.py --project ... --fixture tests/fixtures/pubmed_novelty_offline.json
"""
from __future__ import annotations

import argparse
import csv
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import date
from pathlib import Path
from typing import Any

ENGINE_ROOT = Path(__file__).resolve().parents[1]
EUTILS = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi"
ESUMMARY = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi"
SUCCESS_RE = re.compile(r"^【success】\s*(.+)$")
FAILED_RE = re.compile(r"^【failed】\s*(.+)$")

DISEASE_SYNONYMS: dict[str, list[str]] = {
    "cataract": ["cataract", "cataracts"],
    "copd": ["COPD", "chronic obstructive pulmonary disease"],
    "depression": ["depression", "depressive"],
    "diabetes": ["diabetes", "diabetic", "T2DM", "type 2 diabetes"],
    "sepsis": ["sepsis", "septic"],
    "aki": ["acute kidney injury", "AKI"],
    "stroke": ["stroke", "ischemic stroke"],
    "osteoporosis": ["osteoporosis"],
    "masld": ["MASLD", "NAFLD", "fatty liver"],
    "nafld": ["NAFLD", "MASLD", "fatty liver"],
    "heart failure": ["heart failure", "HF"],
    "hf": ["heart failure"],
    "asthma": ["asthma"],
    "hypertension": ["hypertension", "high blood pressure"],
    "ckd": ["chronic kidney disease", "CKD"],
    "pneumonia": ["pneumonia"],
    "ards": ["ARDS", "acute respiratory distress"],
    "pancreatitis": ["pancreatitis", "acute pancreatitis"],
    "ap": ["acute pancreatitis", "pancreatitis"],
}

INDEX_SYNONYMS: dict[str, list[str]] = {
    "NLR": ["NLR", "neutrophil to lymphocyte ratio", "neutrophil-to-lymphocyte"],
    "PLR": ["PLR", "platelet to lymphocyte ratio", "platelet-to-lymphocyte"],
    "SII": ["SII", "systemic immune-inflammation index", "systemic immune inflammation"],
    "SIRI": ["SIRI", "systemic inflammation response index"],
    "AISI": ["AISI", "aggregate index of systemic inflammation"],
    "HALP": ["HALP"],
    "PNI": ["PNI", "prognostic nutritional index"],
    "TyG": ["TyG", "triglyceride-glucose", "triglyceride glucose index"],
    "AIP": ["AIP", "atherogenic index of plasma"],
    "WWI": ["WWI", "weight-adjusted waist index", "weight adjusted waist"],
    "WHtR": ["WHtR", "waist-to-height ratio", "waist to height"],
    "BRI": ["BRI", "body roundness index"],
    "RFM": ["RFM", "relative fat mass"],
    "ABSI": ["ABSI", "a body shape index"],
    "Conicity": ["Conicity", "conicity index"],
    "ePWV": ["ePWV", "estimated pulse wave velocity"],
    "VAI": ["VAI", "visceral adiposity index"],
    "LAP": ["LAP", "lipid accumulation product"],
    "CVAI": ["CVAI", "Chinese visceral adiposity index"],
    "CMI": ["CMI", "cardiometabolic index"],
    "TyG_WWI": ["TyG-WWI", "TyG WWI"],
    "TyG_WHtR": ["TyG-WHtR", "TyG WHtR"],
    "TyG_BMI": ["TyG-BMI", "TyG BMI"],
    "TyG_WC": ["TyG-WC", "TyG WC"],
    "HHR": ["HHR", "hematocrit to hemoglobin", "hematocrit/hemoglobin"],
    "MCHC": ["MCHC", "mean corpuscular hemoglobin concentration"],
    "BUN_Cr": ["BUN/Cr", "BUN to creatinine", "blood urea nitrogen to creatinine"],
    "RAR": ["RAR", "RDW to albumin", "red cell distribution width to albumin"],
    "HRR": ["HRR", "hemoglobin to RDW"],
    "FIB4": ["FIB-4", "FIB4", "fibrosis-4"],
    "APRI": ["APRI"],
    "ALBI": ["ALBI"],
    "SHR": ["SHR", "stress hyperglycemia ratio"],
    "eGDR": ["eGDR", "estimated glucose disposal rate"],
    "ANLR": ["ANLR"],
    "NLPR": ["NLPR"],
    "CALLY": ["CALLY"],
    "METSIR": ["METS-IR", "METSIR"],
    "HOMA_IR": ["HOMA-IR", "HOMA IR"],
    "De_Ritis": ["De Ritis", "AST/ALT", "AST to ALT"],
    "BAR": ["BAR", "BUN to albumin"],
    "LAR": ["LAR", "lactate to albumin"],
    "CAR": ["CAR", "creatinine to albumin", "creatinine-to-albumin"],
    "UACR": ["UACR", "urine albumin to creatinine"],
}

METHOD_TERMS: dict[str, list[str]] = {
    "ml": [
        "machine learning",
        "random forest",
        "XGBoost",
        "prediction model",
        "predictive model",
    ],
    "incidence": ["incidence", "association", "logistic", "cross-sectional", "prevalence"],
    "survival": ["prognosis", "mortality", "Cox", "survival"],
    "prognosis": ["prognosis", "mortality", "Cox", "survival"],
    "trajectory": ["trajectory", "latent class", "JLCM", "k-means", "kmeans"],
    "cum_egdr_kmeans": ["cumulative", "k-means", "trajectory", "longitudinal"],
    "tst": ["transformer", "two-stage", "deep learning"],
    "ipw": ["inverse probability", "IPTW", "propensity"],
    "competing": ["competing risk", "Fine-Gray", "Fine Gray"],
    "tcf": ["machine learning", "ensemble", "prediction model"],
}

OUTCOME_INCIDENCE = ["incidence", "prevalence", "risk", "association", "diagnosis"]
OUTCOME_PROGNOSIS = [
    "mortality",
    "death",
    "prognosis",
    "survival",
    "in-hospital",
    "28-day",
]


def _read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return ""


def find_config(project: Path, explicit: str | None) -> Path | None:
    if explicit:
        p = Path(explicit)
        return p if p.is_file() else None
    for cand in (
        project / "config.R",
        project / "Data" / "config.R",
    ):
        if cand.is_file():
            return cand
    data = project / "Data"
    if data.is_dir():
        hits = sorted(data.glob("config*.R"))
        if hits:
            return hits[0]
    hits = sorted(project.glob("config*.R"))
    return hits[0] if hits else None


def parse_config_fields(cfg_text: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for key in (
        "disease",
        "analysis_group",
        "reference_group",
        "outcome_column",
        "literature_pmid",
        "index_mode",
    ):
        m = re.search(rf"""{key}\s*=\s*["']([^"']+)["']""", cfg_text)
        if m:
            out[key] = m.group(1).strip()
    return out


def infer_disease(project: Path, cfg: dict[str, str]) -> str:
    if cfg.get("disease"):
        return cfg["disease"]
    name = project.parent.name if project.parent.name[:1].isdigit() or "_" in project.parent.name else project.name
    # 40_Cataract / Cataract
    folder = project.parent.name
    m = re.match(r"^\d+_(.+)$", folder)
    if m:
        return m.group(1).replace("_", " ")
    return folder.replace("_", " ")


def infer_routine(project: Path) -> str:
    blob = f"{project.name} {project.as_posix()}".lower()
    for key in (
        "cum_egdr_kmeans",
        "trajectory",
        "competing",
        "prognosis",
        "survival",
        "incidence",
        "tcf",
        "tst",
        "ipw",
        "ml",
    ):
        if key in blob:
            return key
    return "incidence"


def disease_terms(disease: str) -> list[str]:
    raw = disease.strip()
    key = raw.lower().replace("_", " ")
    terms = [raw]
    if key in DISEASE_SYNONYMS:
        terms.extend(DISEASE_SYNONYMS[key])
    # Cataract -> cataract
    terms.append(raw.replace("_", " "))
    # unique preserve order
    seen: set[str] = set()
    out: list[str] = []
    for t in terms:
        tl = t.strip()
        if tl and tl.lower() not in seen:
            seen.add(tl.lower())
            out.append(tl)
    return out


def load_clpn_labels() -> dict[str, str]:
    path = ENGINE_ROOT / "configs" / "clpn_node_label_db.csv"
    labels: dict[str, str] = {}
    if not path.is_file():
        return labels
    with path.open(encoding="utf-8", newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            stem = (row.get("stem") or "").strip()
            disp = (row.get("display_name") or "").strip()
            if stem and disp:
                labels[stem] = disp
    return labels


def index_terms(index: str, labels: dict[str, str]) -> list[str]:
    terms: list[str] = []
    if index in INDEX_SYNONYMS:
        terms.extend(INDEX_SYNONYMS[index])
    if index in labels:
        terms.append(labels[index])
    terms.append(index)
    terms.append(index.replace("_", " "))
    terms.append(index.replace("_", "-"))
    seen: set[str] = set()
    out: list[str] = []
    for t in terms:
        tl = t.strip()
        if tl and tl.lower() not in seen:
            seen.add(tl.lower())
            out.append(tl)
    return out


def pubmed_or(terms: list[str], field: str = "Title/Abstract") -> str:
    parts = []
    for t in terms:
        t = t.replace('"', "")
        if re.search(r"[\s\-/]", t):
            parts.append(f'"{t}"[{field}]')
        else:
            parts.append(f"{t}[{field}]")
    return "(" + " OR ".join(parts) + ")"


def _is_phrase(term: str) -> bool:
    return bool(re.search(r"[\s\-/]", term))


def index_pubmed_clause(index: str, labels: dict[str, str], field: str = "Title/Abstract") -> str:
    """Short acronyms must not stand alone (RFM = random forest model 假阳性)."""
    terms = index_terms(index, labels)
    phrases = [t for t in terms if _is_phrase(t)]
    shorts = [t for t in terms if not _is_phrase(t)]
    parts: list[str] = []
    for p in phrases:
        parts.append(f'"{p.replace(chr(34), "")}"[{field}]')
    for s in shorts:
        token = s.replace('"', "")
        if phrases and len(token) <= 4:
            anchors = []
            for p in phrases:
                for w in re.split(r"[\s\-/]+", p):
                    if len(w) >= 4 and w.lower() not in {"index", "ratio", "score"}:
                        anchors.append(w)
            anchors = list(dict.fromkeys(anchors))[:6]
            if anchors:
                and_bits = " OR ".join(
                    (f'"{a}"[{field}]' if _is_phrase(a) else f"{a}[{field}]") for a in anchors
                )
                parts.append(f"({token}[{field}] AND ({and_bits}))")
                continue
        parts.append(f"{token}[{field}]" if not _is_phrase(token) else f'"{token}"[{field}]')
    if not parts:
        parts.append(f"{index}[{field}]")
    return "(" + " OR ".join(parts) + ")"


def pubmed_or_plain(terms: list[str]) -> str:
    parts = []
    for t in terms:
        t = t.replace('"', "")
        if re.search(r"[\s\-/]", t):
            parts.append(f'"{t}"')
        else:
            parts.append(t)
    return "(" + " OR ".join(parts) + ")"


def split_combo(index: str, labels: dict[str, str]) -> list[str] | None:
    if "_" not in index:
        return None
    parts = index.split("_")
    known = set(INDEX_SYNONYMS) | set(labels)
    if len(parts) >= 2 and all(p in known or p in INDEX_SYNONYMS for p in parts):
        return parts
    # TyG_WWI already in synonyms as a whole; keep as single unless both halves known
    if len(parts) == 2 and parts[0] in known and parts[1] in known:
        return parts
    return None


def build_query(
    disease: str,
    index: str,
    routine: str,
    years: int,
    labels: dict[str, str],
    incidence_like: bool,
) -> str:
    d = pubmed_or(disease_terms(disease))
    combo = split_combo(index, labels)
    if combo:
        ix = " AND ".join(index_pubmed_clause(p, labels) for p in combo)
        ix = f"({ix})"
    else:
        ix = index_pubmed_clause(index, labels)
    method = pubmed_or_plain(METHOD_TERMS.get(routine, METHOD_TERMS["incidence"]))
    if incidence_like:
        outcome = pubmed_or_plain(OUTCOME_INCIDENCE)
    else:
        outcome = pubmed_or_plain(OUTCOME_PROGNOSIS)
    year_from = date.today().year - max(int(years), 1)
    year_clause = f'("{year_from}"[Date - Publication] : "3000"[Date - Publication])'
    return f"{d} AND {ix} AND {outcome} AND {method} AND {year_clause}"


def list_success_indices(project: Path) -> list[str]:
    found: list[str] = []
    for sub in ("by_index", "by_unit"):
        parent = project / sub
        if not parent.is_dir():
            continue
        for child in sorted(parent.iterdir()):
            if not child.is_dir():
                continue
            m = SUCCESS_RE.match(child.name)
            if m:
                found.append(m.group(1).strip())
    # unique
    out: list[str] = []
    seen: set[str] = set()
    for x in found:
        if x not in seen:
            seen.add(x)
            out.append(x)
    return out


def http_json(url: str, retries: int = 4, sleep_s: float = 0.4) -> dict[str, Any]:
    last_err: Exception | None = None
    for i in range(retries):
        try:
            req = urllib.request.Request(
                url,
                headers={"User-Agent": "MedicalBlocksNovelty/1.0 (research)"},
            )
            with urllib.request.urlopen(req, timeout=45) as resp:
                raw = resp.read().decode("utf-8", errors="replace")
            time.sleep(sleep_s)
            return json.loads(raw)
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as e:
            last_err = e
            time.sleep(sleep_s * (i + 2))
    raise RuntimeError(f"PubMed request failed: {last_err}")


def esearch(term: str, retmax: int = 5) -> tuple[int, list[str]]:
    q = urllib.parse.urlencode(
        {
            "db": "pubmed",
            "retmode": "json",
            "retmax": str(retmax),
            "sort": "pub_date",
            "tool": "medical_blocks_novelty",
            "term": term,
        }
    )
    data = http_json(f"{EUTILS}?{q}")
    res = data.get("esearchresult") or {}
    count = int(res.get("count") or 0)
    ids = [str(x) for x in (res.get("idlist") or [])]
    return count, ids


def esummary_titles(pmids: list[str]) -> list[str]:
    if not pmids:
        return []
    q = urllib.parse.urlencode(
        {
            "db": "pubmed",
            "retmode": "json",
            "id": ",".join(pmids),
            "tool": "medical_blocks_novelty",
        }
    )
    data = http_json(f"{ESUMMARY}?{q}")
    result = data.get("result") or {}
    titles = []
    for pid in pmids:
        rec = result.get(pid) or {}
        titles.append(str(rec.get("title") or "").rstrip("."))
    return titles


def write_outputs(
    project: Path,
    rows: list[dict[str, Any]],
    meta: dict[str, Any],
) -> Path:
    reports = project / "reports"
    reports.mkdir(parents=True, exist_ok=True)
    stamp = date.today().isoformat()
    csv_path = reports / f"pubmed_novelty_method_{stamp}.csv"
    md_path = reports / f"pubmed_novelty_method_{stamp}.md"
    fields = [
        "index",
        "pubmed_4d",
        "n_method",
        "pass",
        "query",
        "top_pmids",
        "top_titles",
    ]
    with csv_path.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        for row in rows:
            w.writerow({k: row.get(k, "") for k in fields})
    # stable alias for prune glob *pubmed*method*.csv
    alias = reports / "pubmed_novelty_method_latest.csv"
    alias.write_text(csv_path.read_text(encoding="utf-8"), encoding="utf-8")

    lines = [
        f"# PubMed 自动查新 {stamp}",
        "",
        f"- 课题：`{project}`",
        f"- 疾病：{meta.get('disease')}",
        f"- 套路：{meta.get('routine')}",
        f"- 窗口：近 {meta.get('years')} 年",
        f"- 判定：四维命中 > {meta.get('keep_max')} 为未过（数据集不参与去重）",
        f"- 成功指标：{len(rows)}；未过：{sum(1 for r in rows if r.get('pass') == 'NO')}",
        "",
        "| 指标 | 四维命中 | 是否通过 | PMID |",
        "|---|---:|---|---|",
    ]
    for r in rows:
        lines.append(
            f"| {r['index']} | {r['pubmed_4d']} | {r['pass']} | {r.get('top_pmids') or '—'} |"
        )
    lines.append("")
    md_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return csv_path


def run_search(args: argparse.Namespace) -> int:
    project = Path(args.project).resolve()
    if not project.is_dir():
        print(f"ERROR: project not found: {project}", file=sys.stderr)
        return 2

    cfg_path = find_config(project, args.config)
    cfg = parse_config_fields(_read_text(cfg_path) if cfg_path else "")
    disease = args.disease or infer_disease(project, cfg)
    routine = args.routine or infer_routine(project)
    incidence_like = routine in {"ml", "incidence", "tcf"}
    labels = load_clpn_labels()
    indices = list_success_indices(project)
    if args.indices:
        want = [x.strip() for x in args.indices.split(",") if x.strip()]
        indices = [x for x in indices if x in want] or want

    reports = project / "reports"
    reports.mkdir(parents=True, exist_ok=True)
    err_path = reports / "pubmed_novelty_auto_error.txt"

    if not indices:
        msg = "no 【success】 indices on disk; skip novelty search"
        print(msg)
        (reports / "pubmed_novelty_method_latest.csv").write_text(
            "index,pubmed_4d,n_method,pass,query,top_pmids,top_titles\n",
            encoding="utf-8",
        )
        return 0

    fixture: dict[str, Any] = {}
    if args.fixture:
        fixture = json.loads(Path(args.fixture).read_text(encoding="utf-8"))

    rows: list[dict[str, Any]] = []
    try:
        for ix in indices:
            query = build_query(
                disease, ix, routine, args.years, labels, incidence_like
            )
            if fixture:
                hit = fixture.get(ix) or fixture.get(query) or {"count": 0, "ids": [], "titles": []}
                count = int(hit.get("count") or 0)
                ids = [str(x) for x in (hit.get("ids") or [])]
                titles = [str(x) for x in (hit.get("titles") or [])]
            else:
                count, ids = esearch(query, retmax=5)
                titles = esummary_titles(ids) if ids else []
            passed = count <= int(args.keep_max)
            rows.append(
                {
                    "index": ix,
                    "pubmed_4d": count,
                    "n_method": count,
                    "pass": "YES" if passed else "NO",
                    "query": query,
                    "top_pmids": ";".join(ids),
                    "top_titles": " || ".join(titles),
                }
            )
            print(f"{ix}\tpubmed_4d={count}\t{'PASS' if passed else 'FAIL'}")
    except Exception as e:
        err_path.write_text(f"{type(e).__name__}: {e}\n", encoding="utf-8")
        print(f"ERROR: novelty search failed: {e}", file=sys.stderr)
        return 3

    if err_path.exists():
        err_path.unlink()

    csv_path = write_outputs(
        project,
        rows,
        {
            "disease": disease,
            "routine": routine,
            "years": args.years,
            "keep_max": args.keep_max,
        },
    )
    print(f"CSV={csv_path}")
    fail_n = sum(1 for r in rows if r["pass"] == "NO")
    print(f"FAIL_N={fail_n}")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="Auto PubMed novelty search after batch")
    ap.add_argument("--project", required=True, help="课题产出根（含 by_index）")
    ap.add_argument("--config", default=None)
    ap.add_argument("--disease", default=None)
    ap.add_argument("--routine", default=None)
    ap.add_argument("--indices", default=None, help="comma-separated subset")
    ap.add_argument("--years", type=int, default=15)
    ap.add_argument("--keep-max", type=int, default=0)
    ap.add_argument("--fixture", default=None, help="offline JSON fixture")
    ap.add_argument("--no-prune", action="store_true", help="ignored; prune is R-side")
    args = ap.parse_args()
    return run_search(args)


if __name__ == "__main__":
    sys.exit(main())
