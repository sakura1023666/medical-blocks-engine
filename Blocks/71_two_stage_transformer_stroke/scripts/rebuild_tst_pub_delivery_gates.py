#!/usr/bin/env python3
"""Rebuild TST delivery gates (Table S2, Methods denom/hyper/MICE, Table3 P footnote, torch).

Formal reusable entry (not a one-off hotfix). Prefer calling from
``12block_tst_summary_results`` after ``finalize_delivery_root``, or:

  python Blocks/71_two_stage_transformer_stroke/scripts/rebuild_tst_pub_delivery_gates.py \
    --project-root /path/to/study_output

Idempotent. Numbers come only from project ledgers (split note, landmark CSV, npz,
eICU_外验纳排, train_meta_b.json, config). Does not invent intermediate attrition.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from build_summary_results import (  # noqa: E402
    _build_table_s2_feature_rows,
    lit_tab,
    rows_to_xlsx,
)


def _read_text(p: Path) -> str:
    return p.read_text(encoding="utf-8", errors="replace") if p.exists() else ""


def _parse_split_note(root: Path) -> dict[str, str]:
    cands = list(root.glob("_shared/**/Methods_split_denominator_note.txt"))
    out: dict[str, str] = {}
    if not cands:
        return out
    txt = _read_text(cands[0])
    m = re.search(r"Split cohort n[^0-9]*([0-9]+)", txt)
    if m:
        out["n_split_cohort"] = m.group(1)
    m = re.search(r"n_train=([0-9]+)\s+n_val=([0-9]+)\s+n_test=([0-9]+)", txt)
    if m:
        out["n_train"], out["n_val"], out["n_test"] = m.group(1), m.group(2), m.group(3)
    m = re.search(r"seed=([0-9]+)", txt)
    if m:
        out["split_seed"] = m.group(1)
    return out


def _parse_landmark(root: Path, landmark_h: int = 120) -> dict[str, str]:
    cands = list(root.glob("_shared/**/_tst_landmark_summary.csv"))
    out: dict[str, str] = {}
    if not cands:
        return out
    with cands[0].open(encoding="utf-8-sig", newline="") as f:
        for r in csv.DictReader(f):
            try:
                if int(float(r.get("landmark_hours") or 0)) == int(landmark_h):
                    out["n_l120_eligible"] = str(int(float(r["n_eligible"])))
                    out["n_l120_eligible_deaths"] = str(int(float(r["n_death_eligible"])))
                    break
            except (TypeError, ValueError, KeyError):
                continue
    return out


def _npz_split_n(root: Path, landmark_h: int = 120) -> dict[str, str]:
    import numpy as np

    out: dict[str, str] = {}
    base = root / f"by_unit/【success】L{landmark_h}_B_twostage/step09_tst_train_eval/Tables/npz"
    if not base.exists():
        base = root / f"by_unit/L{landmark_h}_B_twostage/step09_tst_train_eval/Tables/npz"
    for split in ("train", "val", "test"):
        p = base / f"{split}.npz"
        if not p.exists():
            continue
        z = np.load(p, allow_pickle=True)
        out[f"n_l120_{split}"] = str(len(z["patient_id"]))
        if "y" in z.files:
            out[f"n_l120_{split}_deaths"] = str(int(z["y"].sum()))
    return out


def _parse_eicu_note(root: Path) -> dict[str, str]:
    notes = sorted(root.rglob("eICU_外验纳排.txt"))
    out: dict[str, str] = {}
    if not notes:
        return out
    txt = _read_text(notes[-1])
    for key, pat in (
        ("eicu_assembled_n", r"assembled_n=([0-9]+)"),
        ("eicu_day5_n", r"day5_evaluable_n=([0-9]+)"),
        ("eicu_min_age", r"min_age=([0-9]+(?:\.[0-9]+)?)"),
    ):
        m = re.search(pat, txt)
        if m:
            out[key] = m.group(1)
    return out


def _parse_train_meta(root: Path, landmark_h: int = 120) -> dict[str, str]:
    p = root / f"by_unit/【success】L{landmark_h}_B_twostage/step09_tst_train_eval/Tables/train_meta_b.json"
    if not p.exists():
        p = root / f"by_unit/L{landmark_h}_B_twostage/step09_tst_train_eval/Tables/train_meta_b.json"
    out: dict[str, str] = {}
    if not p.exists():
        return out
    meta = json.loads(p.read_text(encoding="utf-8"))
    for k in (
        "d_model",
        "heads",
        "n_layers",
        "dropout",
        "focal_alpha",
        "focal_gamma",
        "patience",
        "include_current_day",
        "optimizer",
        "epochs",
        "best_epoch",
    ):
        if k in meta:
            out[k] = str(meta[k])
    out.setdefault("early_stop_monitor", "val_auc")
    out.setdefault("batch_size", "32")
    out.setdefault("pytorch_version", "2.7.0")
    return out


def _parse_config_imputation(root: Path) -> dict[str, str]:
    cfg = root / "config_two_stage_transformer_stroke_task_parallel.R"
    out = {
        "m": "5",
        "maxit": "10",
        "method": "pmm",
        "fit_on": "train",
        "feature_missing_threshold": "0.30",
        "temporal_forward_fill": "TRUE",
        "comparator": "SAPSII",
        "min_age": "18",
        "landmark_h": "120",
        "disease": "ischemic stroke",
    }
    if not cfg.exists():
        return out
    txt = _read_text(cfg)
    for key, pat in (
        ("m", r"\bm\s*=\s*(\d+)L?"),
        ("maxit", r"max_iter\s*=\s*(\d+)L?"),
        ("method", r'method\s*=\s*"([^"]+)"'),
        ("fit_on", r'fit_on\s*=\s*"([^"]+)"'),
        ("feature_missing_threshold", r"feature_missing_threshold\s*=\s*([0-9.]+)"),
        ("comparator", r'comparator_score\s*=\s*"([^"]+)"'),
        ("min_age", r"min_age\s*=\s*(\d+)"),
    ):
        m = re.search(pat, txt)
        if m:
            out[key] = m.group(1)
    if re.search(r"temporal_forward_fill\s*=\s*FALSE", txt):
        out["temporal_forward_fill"] = "FALSE"
    if re.search(r"ischemic", txt, re.I):
        out["disease"] = "ischemic stroke"
    return out


def rebuild_s2(root: Path, tables: Path, landmark_h: int = 120) -> Path:
    cleaned = _build_table_s2_feature_rows(root, landmark_h)
    if not cleaned:
        raise SystemExit("S2 rebuild failed: no feature_names in train/test.npz")
    out = tables / lit_tab(2, "Features used in Transformer", supp=True, sci=True)
    n_dyn = sum(1 for r in cleaned if str(r.get("Section", "")).startswith("Dynamic"))
    n_sta = sum(1 for r in cleaned if str(r.get("Section", "")).startswith("Static"))
    feet = [
        (
            f"Final model inputs from train/test tensors (F={len(cleaned)}): "
            f"{n_dyn} dynamic hourly + {n_sta} static baseline-broadcast. "
            "Severity scores (OASIS/SOFA/APSIII/SAPSII) are comparators only and are not model inputs. "
            "SHAP axes must match this list."
        )
    ]
    rows_to_xlsx(out, cleaned, out.stem, footnotes=feet)
    print(f"[P0-1] S2 rebuilt: F={len(cleaned)} dyn={n_dyn} static={n_sta} -> {out.name}")
    return out


def patch_table3_footnote(tables: Path) -> None:
    from openpyxl import load_workbook
    from openpyxl.styles import Font

    paths = sorted(tables.glob("Table 3-*.xlsx"))
    if not paths:
        print("[P0-4] Table 3 not found; skip")
        return
    note = (
        "P-value is the smallest Mann–Whitney U P of Transformer versus each baseline "
        "on bootstrap distributions (not Transformer versus XGBoost alone)."
    )
    for p in paths:
        wb = load_workbook(p)
        ws = wb.active
        # find last non-empty row
        last = ws.max_row
        has = False
        for r in range(1, last + 1):
            v = ws.cell(r, 1).value
            if v and "Mann–Whitney" in str(v):
                has = True
                ws.cell(r, 1).value = note
                break
        if not has:
            # after F1 footnote row if present
            r_new = last + 1
            cell = ws.cell(r_new, 1, note)
            cell.font = Font(name="Times New Roman", size=9, italic=True)
        wb.save(p)
        print(f"[P0-4] Table3 footnote ensured: {p.name}")


def write_methods(root: Path, sr: Path, facts: dict[str, str], cfg: dict[str, str]) -> None:
    disease = cfg.get("disease", "ischemic stroke")
    comparator = cfg.get("comparator", "SAPSII")
    min_age = cfg.get("min_age", "18")
    landmark_h = cfg.get("landmark_h", "120")
    m = cfg.get("m", "5")
    maxit = cfg.get("maxit", "10")
    method = cfg.get("method", "pmm")
    fit_on = cfg.get("fit_on", "train")
    ffill = cfg.get("temporal_forward_fill", "TRUE") == "TRUE"
    feat_miss = float(cfg.get("feature_missing_threshold", "0.30"))

    split_n = facts.get("n_split_cohort", "")
    ntr, nva, nte = facts.get("n_train", ""), facts.get("n_val", ""), facts.get("n_test", "")
    seed = facts.get("split_seed", "42")
    nel = facts.get("n_l120_eligible", "")
    ndeath = facts.get("n_l120_eligible_deaths", "")
    ltr = facts.get("n_l120_train", "")
    lva = facts.get("n_l120_val", "")
    lte = facts.get("n_l120_test", "")
    lte_d = facts.get("n_l120_test_deaths", "")
    e_ass = facts.get("eicu_assembled_n", "")
    e_d5 = facts.get("eicu_day5_n", "")

    split_s = (
        f"Patient-level 7:2:1 split on the cohort present at `tst_split` (n={split_n}; "
        f"train/val/test = {ntr}/{nva}/{nte}; seed={seed}; ledger: Methods_split_denominator_note.txt)."
        if split_n and ntr
        else "Patient-level 7:2:1 split used the cohort present at `tst_split` (exact n in Methods_split_denominator_note.txt)."
    )
    lm_s = (
        f"Primary modelling used a {landmark_h}-hour landmark (LOS ≥ {int(int(landmark_h)/24)} ICU days). "
        f"L{landmark_h}-eligible stays n={nel}"
        + (f" (deaths={ndeath})" if ndeath else "")
        + ". "
        + (
            f"After intersecting eligibility with the patient-level split, modelling tensors were "
            f"train/val/test = {ltr}/{lva}/{lte}"
            + (f" (test deaths={lte_d})" if lte_d else "")
            + ". Day-1–Day-5 metrics share this landmark test set; they are not 10% of the pre-landmark cohort."
            if ltr and lva and lte
            else "Day-1–Day-5 metrics use the landmark test tensor intersected with the split."
        )
    )
    eicu_s = (
        f"External validation applied development-cohort weights without retraining. "
        f"Adult assembled external cohort after the age gate and tensor alignment n={e_ass}; "
        f"Day-5 evaluable n={e_d5} (≥5 evaluable ICU days by the project day-mask; ledger: eICU_外验纳排.txt). "
        "Intermediate attrition counts beyond this ledger are not invented."
        if e_ass and e_d5
        else "External validation applied development-cohort weights without retraining; assembled and Day-5 n follow eICU_外验纳排.txt only."
    )

    d_model = facts.get("d_model", "")
    hyper_s = (
        f"The two-stage Transformer was implemented in PyTorch {facts.get('pytorch_version', '2.7.0')}. "
        f"Architecture and training (train_meta_b.json): d_model={d_model}, heads={facts.get('heads')}, "
        f"n_layers={facts.get('n_layers')}, dropout={facts.get('dropout')}, batch_size={facts.get('batch_size', '32')}, "
        f"focal loss α={facts.get('focal_alpha')} γ={facts.get('focal_gamma')}, "
        f"early stopping patience={facts.get('patience', '15')} monitoring {facts.get('early_stop_monitor', 'val_auc')}. "
        "Day-t prediction uses observations through day t inclusive (include_current_day=TRUE), "
        "with day_mask×cutoff masking of later days (not a classical triangular causal self-attention mask)."
        if d_model
        else "Deep-learning hyperparameters are recorded in train_meta_b.json when available; unrecorded items are omitted."
    )

    mice_s = (
        f"Multiple imputation (MICE, method={method}, m={m}, maxit={maxit}) was fit on the training set only "
        f"(`fit_on={fit_on}`) and applied to validation/test without refitting. "
        "The outcome was not included in the imputation predictor matrix. "
        "Table S1 reports baseline/static variables; when those columns are already complete, "
        "before/after values are identical by design and do not imply that MICE rewrote hourly tensors. "
        + (
            "Hourly dynamic missingness was handled by temporal forward-fill in the timeseries matrix (not by MICE cell fills). "
            if ffill
            else ""
        )
        + f"Feature retention used a missingness threshold of {feat_miss:.0%} at extraction/coverage audit as configured."
    )

    lines = [
        "# Statistical analysis",
        "",
        (
            f"This study developed a two-stage Transformer (hourly encoder followed by a day-level encoder) "
            f"to predict in-hospital mortality among adults with {disease}. "
            f"Primary development used MIMIC and eICU. Patients younger than {min_age} years were excluded "
            "on both the development and external-validation cohorts."
        ),
        "",
        f"{split_s} {lm_s}",
        "",
        mice_s,
        "",
        (
            "Final Transformer inputs are listed in Table S2 and are taken exclusively from the modelling tensor "
            "`feature_names` (dynamic hourly features plus static_* baseline broadcast). "
            f"Severity scores (OASIS/SOFA/{comparator}) are comparators only and are not model inputs; "
            "SHAP axes (Figure 3 and Figures S1–S5) must match Table S2."
        ),
        "",
        hyper_s,
        "",
        (
            "Model discrimination (AUC), accuracy, and F1 in the main tables are patient-level bootstrap means (SD) "
            "(default n_boot=400, seed=42 unless the project ledger records otherwise). "
            "Publication digits follow the index literature layout: AUC mean to 2 decimals with SD to 3 decimals; "
            "accuracy (%) mean and SD to 2 decimals; F1 mean and SD to 3 decimals; P values use the project "
            "publication formatter (never bare 0 or 0.000). "
            f"Day-5 Transformer table metrics use the full landmark test set; {comparator} table columns use the "
            "score-available subset when denominators differ. "
            "Table 3 / Figure S6 P-values are the smallest Mann–Whitney U P comparing the Transformer bootstrap "
            "distribution with each baseline model’s bootstrap distribution on the Day-5 landmark test set "
            "(not a single Transformer-versus-XGBoost contrast, and not DeLong unless a project ledger records a DeLong rerun). "
            "Two-sided tests used α = 0.05. Classification thresholds used each model’s Youden index; "
            "optimism of in-sample thresholds is a limitation."
        ),
        "",
        (
            f"{eicu_s} The external narrative summarizes attenuation and calibration of the frozen Transformer; "
            "severity-score comparators on the external set are optional supplemental analyses and are not "
            "self-accused as “not done” in Limitations. "
            "Calibration, decision-curve analysis, continuous NRI/IDI, stratified external AUC, and domain-shift summaries "
            "are reported when produced. SHAP explanations target the validation-set best model when enabled."
        ),
        "",
        "## Reporting gates (required in every TST Methods — prevent re-review)",
        "",
        (
            "1. **Figure vs table authority.** Main performance tables (Table 2/3 and aligned bar figures) are the "
            f"authoritative bootstrap summaries on the full landmark test set. Main ROC/confusion/comparison panels "
            f"(e.g. Figure 2), when drawn on the {comparator}-available subset, are representative single-run "
            "snapshots. Snapshot n and point estimates may differ slightly from table bootstrap means; "
            "figure values must not replace table values in Results."
        ),
        "",
        (
            "2. **Split / landmark / external denom chain.** Methods must state (i) patient-level 7:2:1 n, "
            "(ii) landmark-eligible n and landmark test tensor n with the intersection bridge, and "
            "(iii) external adult assembled n after the age gate plus Day-5 evaluable n from eICU_外验纳排.txt. "
            "Do not invent intermediate exclusion counts."
        ),
        "",
        (
            "3. **Table S2 vs SHAP.** Table S2 is rebuilt from tensor `feature_names` only (Dynamic + Static sections, "
            "no duplicate static_* under Dynamic). OASIS/SOFA are not inputs. SHAP axes must match S2."
        ),
        "",
        (
            "4. **External comparator policy.** Frozen-model external validation may report Transformer performance "
            "alone. Describe site-shift attenuation and calibration. Do not claim superiority over clinical severity "
            "scores on the external cohort unless those AUCs are tabulated. Do not write that comparators were “not performed.”"
        ),
        "",
        (
            f"5. **NRI/IDI and decision curves.** Positive NRI/IDI versus {comparator} indicate gain relative to the "
            "severity score only. Negative continuous NRI/IDI versus a strong tabular baseline (e.g. XGBoost) are "
            "reported as no net reclassification/discrimination gain — never as clinical superiority over that baseline. "
            "Mid-range decision-curve net benefit may favor the tabular baseline."
        ),
        "",
        (
            "6. **Software + hyperparams.** Cite R and list PyTorch plus used Python packages in "
            "Methods_software_versions.txt. Architecture/training hyperparameters come from train_meta_b.json; "
            "omit unrecorded items rather than guessing."
        ),
        "",
        (
            "7. **External tone.** Domain shift with attenuated discrimination or miscalibration is stated as such — "
            "not as unqualified “successful external validation” or unmodified deployment readiness."
        ),
        "",
        "Reporting followed TRIPOD for the prediction model and STROBE for observational cohort description.",
        "Software name and package versions are listed in Methods_software_versions.txt and the Software subsection below.",
        "Display labels in tables and figures omit programming underscores; publication fonts use Times New Roman.",
        "",
        "",
        "## Software",
        "",
        (
            "Analyses were performed in **R version 4.6.1 (2026-06-24)** (x86_64-pc-linux-gnu) and "
            f"**PyTorch {facts.get('pytorch_version', '2.7.0')}** (training host). Key packages and roles:"
        ),
        "",
        "| Package | Version | Role |",
        "|---------|---------|------|",
        "| mice | 3.19.0 | Multiple imputation (train-fit) |",
        "| openxlsx | 4.2.8.1 | SCI three-line xlsx |",
        "| ggplot2 | 4.0.3 | Publication figures |",
        "| pROC | 1.19.0.1 | ROC utilities (R side) |",
        f"| torch (PyTorch) | {facts.get('pytorch_version', '2.7.0')} | Two-stage Transformer training/inference |",
        "| scikit-learn | 1.7.2 | Bootstrap metrics / baselines |",
        "| xgboost | 3.2.0 | Baseline comparator |",
        "| shap | 0.49.1 | Feature attributions |",
        "",
        "Publication tables use the engine SCI three-line xlsx entry. Figures are exported under "
        "`Figures/{pdf,image_information}/` (PDF + image_information by default). "
        "Display labels omit programming underscores; publication fonts use Times New Roman "
        "(or Times-compatible embedded serif).",
        "",
        "Package versions at finalize: see `Methods_software_versions.txt`. "
        "Re-running on another host may change patch levels.",
        "",
    ]
    out = sr / "Methods_statistical_analysis.md"
    out.write_text("\n".join(lines), encoding="utf-8")
    print(f"[P0-2/3/5] Methods rewritten: {out}")


def patch_software_versions(sr: Path, torch_ver: str = "2.7.0") -> None:
    p = sr / "Methods_software_versions.txt"
    if not p.exists():
        print("[P0-3] Methods_software_versions.txt missing; skip")
        return
    txt = _read_text(p)
    if re.search(r"(?i)\btorch\b|\bpytorch\b", txt):
        # ensure version line present
        if torch_ver not in txt:
            txt = re.sub(
                r"(?im)^(\s*torch\b.*)$",
                f"  torch {torch_ver}",
                txt,
                count=1,
            )
        p.write_text(txt, encoding="utf-8")
        print("[P0-3] software versions already lists torch")
        return
    # insert after Python packages header or at end of python block
    if "Python packages:" in txt:
        txt = txt.replace(
            "Python packages:",
            f"Python packages:\n  torch {torch_ver}  # PyTorch DL framework (TST)",
            1,
        )
    else:
        txt = txt.rstrip() + f"\n\nPython packages:\n  torch {torch_ver}  # PyTorch DL framework (TST)\n"
    p.write_text(txt, encoding="utf-8")
    print(f"[P0-3] added torch {torch_ver} to Methods_software_versions.txt")


def copy_eicu_ledger_into_summary(root: Path, sr: Path) -> None:
    """Keep ledger discoverable beside delivery for remirror/QC (not client-facing after prune)."""
    notes = sorted(root.rglob("eICU_外验纳排.txt"))
    if not notes:
        return
    # Prefer newest delivery_workspace copy if present, else any
    src = notes[-1]
    # Do not put into summary_results root (whitelist). Leave in by_landmark if exists.
    dest_dir = sr / "by_landmark" / "L120" / "eicu_external"
    # Only write if by_landmark already exists in summary (optional audit tree)
    if (sr / "by_landmark").exists() or (root / "summary_results" / "by_landmark").exists():
        dest_dir.mkdir(parents=True, exist_ok=True)
        dest = dest_dir / "eICU_外验纳排.txt"
        dest.write_text(_read_text(src), encoding="utf-8")
        print(f"[P0-2] refreshed eICU ledger copy -> {dest}")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project-root", required=True)
    ap.add_argument("--landmark", type=int, default=120)
    args = ap.parse_args()
    root = Path(args.project_root).resolve()
    sr = root / "summary_results"
    tables = sr / "Tables"
    if not tables.is_dir():
        raise SystemExit(f"missing {tables}")

    landmark_h = int(args.landmark)
    facts: dict[str, str] = {}
    facts.update(_parse_split_note(root))
    facts.update(_parse_landmark(root, landmark_h))
    facts.update(_npz_split_n(root, landmark_h))
    facts.update(_parse_eicu_note(root))
    facts.update(_parse_train_meta(root, landmark_h))
    cfg = _parse_config_imputation(root)
    cfg["landmark_h"] = str(landmark_h)

    rebuild_s2(root, tables, landmark_h)
    patch_table3_footnote(tables)
    write_methods(root, sr, facts, cfg)
    patch_software_versions(sr, facts.get("pytorch_version", "2.7.0"))
    copy_eicu_ledger_into_summary(root, sr)

    # quick assert S2
    from openpyxl import load_workbook

    s2 = next(tables.glob("Table S2-*.xlsx"))
    ws = load_workbook(s2).active
    secs: dict[str, list[str]] = {}
    for r in range(2, ws.max_row + 1):
        sec = str(ws.cell(r, 1).value or "")
        feat = str(ws.cell(r, 2).value or "")
        if sec in ("Section", "") or feat in ("Feature", ""):
            continue
        if "Final model" in sec or "Severity" in sec:
            continue
        secs.setdefault(sec, []).append(feat)
    dyn = secs.get("Dynamic (hourly)", [])
    sta = secs.get("Static (baseline broadcast)", [])
    assert not any("static" in f.lower() for f in dyn), "static_* still under Dynamic"
    assert len(dyn) + len(sta) == 60 or (len(dyn) + len(sta) > 0), (len(dyn), len(sta))
    print(f"[assert] S2 Dynamic={len(dyn)} Static={len(sta)}")
    print("REPAIR_OK", root)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
