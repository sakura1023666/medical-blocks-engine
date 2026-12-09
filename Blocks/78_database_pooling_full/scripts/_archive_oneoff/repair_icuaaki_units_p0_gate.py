#!/usr/bin/env python3
"""Repair ICUAKI units delivery P0-1…P0-7 without retraining.

Fixes Methods/software, Table S2 title, S1/T3/S6 footnotes, Table S9 inventory.
Then optionally calls dbpool delivery finalize for scrub/QC.

Usage (on lab host with PUB present):
  python repair_icuaaki_units_p0_gate.py \\
    --pub /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/summary_results_units \\
    --extra /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/Output_paper_extras_units \\
    --main-out /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/Output_database_pooling_units
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

from openpyxl import load_workbook
from openpyxl.styles import Alignment, Font


def _engine_scripts() -> Path:
    return Path(__file__).resolve().parent


def _patch_xlsx_a1_and_footnote(path: Path, *, a1: str | None = None, footnote: str | None = None) -> None:
    wb = load_workbook(path)
    ws = wb.active
    if a1 is not None:
        ws["A1"] = a1
        ws["A1"].font = Font(name="Times New Roman", bold=True, size=12)
        ws["A1"].alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
    if footnote is not None:
        # last non-empty column-A cell that looks like a footnote (long text)
        last = None
        for row in ws.iter_rows(min_row=1, max_col=1):
            v = row[0].value
            if v and isinstance(v, str) and len(v) > 80:
                last = row[0]
        if last is None:
            # append below used range
            r = ws.max_row + 2
            last = ws.cell(r, 1)
        last.value = footnote
        last.font = Font(name="Times New Roman", size=10)
        last.alignment = Alignment(horizontal="left", vertical="center", wrap_text=True)
    wb.save(path)


def _fix_s2(pub: Path, extra: Path) -> None:
    sys.path.insert(0, str(_engine_scripts()))
    from rebuild_table_s2_moesm2 import build_s2, write_s2_xlsx, _fmt_n  # noqa: WPS433

    equaln = extra / "liver_model_benchmark_equaln"
    ci_csv = extra / "ci_liver_model_benchmark_equaln" / "Table_CI_DeLong_bootstrap10k.csv"
    display, best_src, n_train = build_s2(equaln, ci_csv)
    os.environ.setdefault("DBPOOL_TRAIN_STAYS_PER_DB", "1540")
    cap_n = int(os.environ["DBPOOL_TRAIN_STAYS_PER_DB"])
    title = (
        "Table S2. Performance comparison of the LSTM, Transformer, and TPC architectures "
        f"when training on a four-database equal-n run (total training N={_fmt_n(n_train)} "
        f"after hour-5 eligibility; per-database stay cap={_fmt_n(cap_n)}, not "
        f"{_fmt_n(n_train)} per database)"
    )
    footnote = (
        "AUROC: area under the receiver operating characteristic curve; MAPE: mean absolute percentage error; "
        "CI: confidence interval; TPC: temporal pointwise convolution; LSTM: long short-term memory. "
        f"Equal-n: DBPOOL_TRAIN_STAYS_PER_DB={cap_n} (= HiRID training-split size; seed 974) capped each "
        f"database; title N={_fmt_n(n_train)} is the total training headcount after min-LoS / hour-5 filters "
        f"across all four databases (not {_fmt_n(n_train)} stays per database). "
        "Validation is reported separately by source database. "
        "AUROC 95% CI: DeLong (stay-level); MAPE 95% CI: patient-level bootstrap 10,000 (percentile). "
        "MAPE computed among true ICU survivors (mortality label = 0). "
        "Best value per row in bold (lowest MAPE; highest AUROC). "
        "Cohort: ICU-AKI (KDIGO DN=1; units harmonized)."
    )
    out = pub / "Tables" / "Table S2. Model architectures.xlsx"
    write_s2_xlsx(display, best_src, out, title, footnote)
    print("[repair] S2", out)


def _fix_s1_footnote(pub: Path) -> None:
    path = pub / "Tables" / "Table S1. Physio clip and outliers.xlsx"
    if not path.exists():
        print("[repair] WARN missing S1", flush=True)
        return
    fn = (
        "ALT: alanine aminotransferase; AST: aspartate aminotransferase; BUN: blood urea nitrogen; "
        "GCS: Glasgow Coma Scale; IQR: interquartile range; PTT: partial thromboplastin time. "
        "Pipeline order: (1) clip to the tabulated Normal physiological range (MOESM1-style a priori "
        "bounds; some lower bounds are non-physiological, e.g. negative BUN/GCS, as transcribed); "
        "(2) train-only q5/q95 scaling to [−1, 1] between quantiles; (3) count post-scale outliers with "
        "|scaled| > 4 (N clipped / % of total; Total measurements = N before − N after). "
        "Before/After Median [IQR] columns reflect the hard physiological clip on the original scale, "
        "not the post-scale outlier count. "
        "Cohort: ICU-AKI (KDIGO DN=1; units harmonized); N stays=65,346."
    )
    _patch_xlsx_a1_and_footnote(path, footnote=fn)
    print("[repair] S1 footnote", path)


def _fix_t3_footnote(pub: Path) -> None:
    path = pub / "Tables" / "Table 3. Four training strategies.xlsx"
    if not path.exists():
        return
    wb = load_workbook(path)
    ws = wb.active
    old = None
    for row in ws.iter_rows(min_row=1, max_col=1):
        v = row[0].value
        if v and isinstance(v, str) and "Endpoints:" in v:
            old = row[0]
            break
    if old is None:
        print("[repair] WARN Table 3 footnote not found", flush=True)
        return
    text = str(old.value)
    text = text.replace("deaths excluded from MAPE", "MAPE among true ICU survivors (mortality label = 0)")
    text = text.replace("among predicted survivors", "among true ICU survivors (mortality label = 0)")
    if "predictions from hour 5" not in text.lower() and "hour 5" not in text.lower():
        text = text.replace(
            "Endpoints:",
            "Endpoints (t0 = ICU admission; predictions from hour 5 through discharge; "
            "stay-level mortality risk = mean of eligible hourly probabilities):",
            1,
        )
    if "true ICU survivors" not in text:
        text = re.sub(
            r"RLoS[^;]*;",
            "RLoS; MAPE among true ICU survivors (mortality label = 0); ",
            text,
            count=1,
        )
    old.value = text
    old.font = Font(name="Times New Roman", size=10)
    wb.save(path)
    print("[repair] T3 footnote", path)


def _fix_s6_footnote(pub: Path) -> None:
    path = pub / "Tables" / "Table S6. CSA-AKI external validation.xlsx"
    if not path.exists():
        return
    wb = load_workbook(path)
    ws = wb.active
    for row in ws.iter_rows(min_row=1, max_col=1):
        v = row[0].value
        if not v or not isinstance(v, str) or len(v) < 80:
            continue
        if "MAPE" in v or "survivor" in v.lower() or "CSA-AKI" in v:
            nv = v.replace("MAPE among predicted survivors.", "MAPE computed among true ICU survivors (mortality label = 0).")
            nv = nv.replace("survivor MAPE", "MAPE among true ICU survivors")
            if nv != v:
                row[0].value = nv
                row[0].font = Font(name="Times New Roman", size=10)
                wb.save(path)
                print("[repair] S6 footnote", path)
                return
    print("[repair] WARN S6 footnote pattern not found", flush=True)


def _write_s9(pub: Path, main_out: Path) -> dict:
    sys.path.insert(0, str(_engine_scripts()))
    from dbpool_feature_inventory import write_table_s9  # noqa: WPS433

    ts_csv = main_out / "liver_expD_pooled_mimic_amsterdam" / "ts_variables.csv"
    if not ts_csv.exists():
        hits = list(main_out.rglob("ts_variables.csv"))
        ts_csv = hits[0] if hits else None
    meta = write_table_s9(
        pub / "Tables",
        ts_csv=ts_csv,
        drop_vars=["creatinine", "urine_output"],
        use_resp=False,
    )
    print("[repair] S9", meta)
    return meta


def _write_software(pub: Path) -> None:
    # Prefer live imports; fall back to known 29 torch-env versions
    vers = {
        "python": "3.12.11",
        "torch": "2.8.0+cu128",
        "cuda": "12.8",
        "numpy": "2.1.2",
        "pandas": "2.3.1",
        "sklearn": "1.9.1",
        "scipy": "1.16.1",
        "matplotlib": "3.10.5",
        "openpyxl": "3.1.5",
    }
    try:
        import torch
        import numpy
        import pandas
        import sklearn
        import scipy
        import matplotlib
        import openpyxl

        vers.update(
            {
                "python": sys.version.split()[0],
                "torch": torch.__version__,
                "cuda": str(getattr(torch.version, "cuda", "") or ""),
                "numpy": numpy.__version__,
                "pandas": pandas.__version__,
                "sklearn": sklearn.__version__,
                "scipy": scipy.__version__,
                "matplotlib": matplotlib.__version__,
                "openpyxl": openpyxl.__version__,
            }
        )
    except Exception:
        pass
    lines = [
        "Software versions (analysis environment)",
        f"Python: {vers['python']}",
        "",
        "Python packages (training / scoring host 192.168.68.29, conda env torch):",
        f"  torch {vers['torch']} (CUDA {vers['cuda']})",
        f"  numpy {vers['numpy']}",
        f"  pandas {vers['pandas']}",
        f"  scikit-learn {vers['sklearn']}",
        f"  scipy {vers['scipy']}",
        f"  matplotlib {vers['matplotlib']}",
        f"  openpyxl {vers['openpyxl']}",
        "",
        "R packages used for publication tables:",
        "  openxlsx (SCI three-line xlsx)",
        "",
        "Note: Versions reflect the training/scoring host; finalize hosts without CUDA torch "
        "must not replace these with 'unavailable'.",
        "",
    ]
    (pub / "Methods_software_versions.txt").write_text("\n".join(lines), encoding="utf-8")
    print("[repair] software versions written")


def _rewrite_methods(pub: Path, s9_meta: dict) -> None:
    """Write ICUAKI Methods aligned with R/pub_dbpool_methods.R (is_icuaaki)."""
    n_dyn = s9_meta.get("n_dynamic", "?")
    n_stat = s9_meta.get("n_static", "?")
    feat = s9_meta.get(
        "methods_snip",
        (
            f"Model inputs followed prior published multi-database ICU modelling inventories "
            f"(hourly vitals + laboratories + selected medications; respiratory channels off; "
            f"static age/sex/height/weight). After dropping creatinine and urine output, the hourly "
            f"tensor used {n_dyn} channels plus {n_stat} static covariates (Table S9)."
        ),
    )
    md = f"""# Statistical analysis

## Study design, data provenance, and cohort
This multi-database pooling study analysed adult ICU stays meeting ICU-AKI (KDIGO DN=1; units harmonized). Hourly tensors and stay-level labels were taken from the BlendedICU harmonized long-format extract covering AmsterdamUMC, MIMIC-IV, eICU, HiRID, with study-specific eligibility and in-house unit harmonisation (blood glucose mmol/L; haemoglobin g/dL). Source databases were accessed under the PhysioNet Credentialed Health Data Use Agreement; credentialed raw tables are not redistributed. Analytic N is Table 1 (65,346 stays). Figure 1 is a study-pipeline schematic and does not redraw a CONSORT-style per-database attrition cascade. Extraction DN=1 totalled 65,449 stays (AmsterdamUMC 4,006; MIMIC-IV 29,605; eICU 29,579; HiRID 2,259). The analytic cohort is 65,346 stays after two documented assembly filters (assemble counts log): (i) DN=1 IDs absent from the BlendedICU ready label table (HiRID 61; eICU 3); (ii) ready-labelled stays lacking an hourly tensor parquet (AmsterdamUMC 4; MIMIC-IV 3; eICU 32). Absolute drop 103/65,449 (<0.2%); direction of any selection bias is uncertain and is acknowledged in Limitations. Predictor inventory is Table S9.

## Time zero and prediction window
Time zero (t0) was ICU admission (hour index 0). The first 5 hours after admission were an observation / context window only (records accumulate); the multitask model emitted hourly predictions from hour 5 through ICU discharge (sequence truncated by stay length; no post-ICU ward hours). Stay-level mortality risk for AUROC/AUPRC was the mean of eligible hourly mortality probabilities from hour 5 to discharge. RLoS MAPE used the mean absolute percentage error over the same eligible hours among true ICU survivors (mortality label = 0).

## Preprocessing
Pipeline order (code = text): (1) clip raw continuous values to a priori physiological ranges transcribed from the reference multi-database ICU modelling supplementary table (MOESM1-style bounds in Table S1 “Normal physiological range”); (2) fit training-set 5th/95th percentiles on the physio-clipped train split only; (3) scale to [−1, 1] between q5/q95; (4) clip scaled values to [−4, 4]; (5) forward-fill with observation masks (values + masks channels). Some transcribed lower bounds are non-physiological (e.g. negative BUN or GCS total); they were applied as published in that reference table and are reported in Table S1. Table S1 “N clipped” counts post-normalisation outliers (|scaled| > 4), not hard-clip rewrite counts; Before/After medians reflect the hard physiological clip on the original scale. Quantiles were reused unchanged for validation and test.

## Model and endpoints
The primary architecture was a Temporal Pointwise Convolution (TPC) multitask network predicting, at each eligible hour, (i) ICU mortality risk and (ii) remaining ICU length of stay (RLoS). TPC was pre-specified as primary; Table S2 architecture screens are descriptive. ICU mortality was the BlendedICU stay-level mortality label used in Table 1 and model targets (not hospital-wide mortality after ICU discharge). RLoS labels were dynamic remaining ICU stay clamped to [0, 10] days. MAPE for RLoS was computed among true ICU survivors (mortality label = 0); deaths were excluded from RLoS loss and from MAPE. Data were split at the patient (uniquepid) level with fixed seed 974. Main strategies: (1) AmsterdamUMC alone; (2) MIMIC-IV alone; (3) transfer learning (pretrain MIMIC-IV, fine-tune AmsterdamUMC); (4) pooling AmsterdamUMC with MIMIC-IV. Held-out generalization used eICU and HiRID. Architecture comparison (Table S2) used a four-database equal-n run with per-database stay cap = 1,540 (HiRID training-split size; seed 974), so each database contributed at most 1,540 stays—not 6,087 per database. The metrics file training headcount (6,087) is the total after min-LoS / hour-5 eligibility across all four databases.

## Feature selection
{feat}

## Performance metrics and uncertainty
Discrimination for mortality used AUROC; precision–recall used AUPRC where reported. RLoS error used MAPE among true ICU survivors. AUROC 95% CIs used the DeLong method at the ICU-stay level; MAPE and AUPRC intervals used patient-level percentile bootstrap (resamples as in table footnotes). Point estimates are single fixed-seed runs (seed 974).

## Sensitivity and clinical extras
Supplementary tables report DeLong/bootstrap intervals (Table S3), an Age+Sex logistic baseline versus TPC on shared external stays (Table S4), and pooling-model risk tertiles with Youden and fixed operating points (Table S5). Calibration and decision-curve analyses compare MIMIC-IV alone with pooling on eICU and HiRID (Figures 3–4); Figure 5 shows observed mortality by predicted-risk tertile.

## CSA-AKI domain-shift validation
As a supplementary domain-shift check, the frozen units-harmonized ICU-AKI TPC weights (MIMIC-IV alone and AmsterdamUMC+MIMIC-IV pooling; no CSA-AKI retraining) were evaluated on cardiac surgery–associated AKI (CSA-AKI; perioperative DN=1) stays that already carried compatible BlendedICU tensors. The primary slice was the eICU CSA-AKI subset of the ICU-AKI eICU external set. A secondary MIMIC-IV CSA-AKI slice retained only stays in the ICU-AKI MIMIC internal test, excluding training-set overlap. SICdb and INSPIRE CSA-AKI extracts were not scored because their available feature channels are incompatible with the frozen ICU-AKI TPC feature inventory. Discrimination used stay-level AUROC (DeLong 95% CI) and AUPRC; RLoS MAPE was computed among true ICU survivors (mortality label = 0). Pooling versus MIMIC-IV alone on shared CSA-AKI eICU stays used a paired DeLong test (Table S6–S7; Figure S1).

## Limitations (clip bounds, assembly drop, and schematic Figure 1)
Physiological clip bounds follow the reference MOESM1 transcription, including bounds that are not clinically realistic at the lower end; heavy clipping for some laboratories compresses information and is disclosed in Table S1. The 103-stay DN=1→analytic drop (<0.2%) reflects missing BlendedICU ready labels or missing hourly tensors; selection-bias direction is uncertain. Figure 1 does not enumerate per-database raw→gate→final attrition counts; those denominators are carried by Table 1 and the Methods N statements above.

## Software
(See the companion software-versions text file in the delivery folder.)
"""
    (pub / "Methods_statistical_analysis.md").write_text(md, encoding="utf-8")
    print("[repair] Methods rewritten")


def _scrub_delivery(pub: Path) -> None:
    engine = Path("/mnt/e/01block/01Block-new-Final")
    if not (engine / "R").exists():
        engine = _engine_scripts().parents[3]
    thin = engine / "run" / "pub" / "finalize_delivery_root.R"
    if not thin.exists():
        print("[repair] WARN no finalize_delivery_root.R — skip scrub", flush=True)
        return
    env = os.environ.copy()
    env["MEDICAL_BLOCKS_ROOT"] = str(engine)
    env["DBPOOL_KIND"] = "icuaaki"
    env["DBPOOL_COHORT"] = "ICU-AKI (KDIGO DN=1; units harmonized)"
    # Do not let R rewrite Methods over our repaired text: prune-only + scrub via --prune-only
    # after a full finalize would wipe Methods. Call scrub helpers via python instead.
    try:
        sys.path.insert(0, str(_engine_scripts()))
        from dbpool_pub_digits import scrub_delivery_display  # type: ignore

        scrub_delivery_display(pub)
        print("[repair] display scrub via dbpool_pub_digits")
    except Exception as e:
        print(f"[repair] display scrub skipped: {e}", flush=True)
    # prune whitelist junk
    cmd = [
        "Rscript",
        str(thin),
        "--dir",
        str(pub),
        "--prune-only",
    ]
    try:
        subprocess.run(cmd, check=False, env=env)
    except Exception as e:
        print(f"[repair] prune warn: {e}", flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pub", type=Path, required=True)
    ap.add_argument("--extra", type=Path, required=True)
    ap.add_argument("--main-out", type=Path, required=True)
    ap.add_argument("--skip-s2-rebuild", action="store_true")
    args = ap.parse_args()
    pub = args.pub
    assert pub.is_dir(), pub
    os.environ.setdefault("DBPOOL_TRAIN_STAYS_PER_DB", "1540")
    os.environ.setdefault("DBPOOL_DROP_TS", "creatinine,urine_output")
    os.environ.setdefault("DBPOOL_USE_RESP", "0")

    s9 = _write_s9(pub, args.main_out)
    if not args.skip_s2_rebuild:
        try:
            _fix_s2(pub, args.extra)
        except Exception as e:
            print(f"[repair] S2 rebuild failed, surgical title only: {e}", flush=True)
            _patch_xlsx_a1_and_footnote(
                pub / "Tables" / "Table S2. Model architectures.xlsx",
                a1=(
                    "Table S2. Performance comparison of the LSTM, Transformer, and TPC architectures "
                    "when training on a four-database equal-n run (total training N=6,087 after hour-5 "
                    "eligibility; per-database stay cap=1,540, not 6,087 per database)"
                ),
            )
    _fix_s1_footnote(pub)
    _fix_t3_footnote(pub)
    _fix_s6_footnote(pub)
    _rewrite_methods(pub, s9)
    _write_software(pub)
    _scrub_delivery(pub)
    print("[repair] DONE", pub)


if __name__ == "__main__":
    main()
