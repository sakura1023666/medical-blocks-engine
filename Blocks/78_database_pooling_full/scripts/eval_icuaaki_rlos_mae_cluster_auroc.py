#!/usr/bin/env python3
"""ICUAKI supplementary: RLoS absolute error + patient-cluster AUROC.

Formal Block 78 entry (not /tmp). Reads saved hourly predictions only — no retrain,
does not rewrite Table 1–4 or S1–S9.

Writes into an existing summary_results tree:
  - Table S10. Remaining length of stay error.xlsx
  - Table S11. Patient-cluster AUROC.xlsx
  - Figures/pdf/Figure S2. Remaining length of stay calibration.pdf
  - Figures/image_information/Figure S2….md

MAE / MAPE intervals: stay-level percentile bootstrap (2,000, seed 42), same unit as Table S3 MAPE.
Cluster AUROC: resample patient IDs and keep every stay of each drawn patient.
First-stay sensitivity uses DN=1 extract stay_seq.

Thin CLI: run/dbpool/run_icuaaki_rlos_cluster_supp.py
Finalize hook: finalize_icuaaki_paper_pub.py → _maybe_append_rlos_cluster_supp
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib import font_manager
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, Side
from openpyxl.utils import get_column_letter
from sklearn.metrics import roc_auc_score

N_BOOT = 2000
SEED = 42
FLOOR_DAYS = 4.0 / 24.0

ARMS = [
    ("Amsterdam only", "liver_expA_amsterdam_solo", "amsterdam_100/"),
    ("MIMIC-IV only", "liver_expB_mimic_solo", "mimic4_100/"),
    ("Transfer", "liver_expC_mimic2amsterdam_transfer", "amsterdam_100_retrain"),
    ("Pooling", "liver_expD_pooled_mimic_amsterdam", "amsterdam_mimic4_100/"),
]
DB_LAB = {
    "amsterdam": "AmsterdamUMC",
    "mimic4": "MIMIC-IV",
    "eicu": "eICU",
    "hirid": "HiRID",
}
DB_ORDER = ["amsterdam", "mimic4", "eicu", "hirid"]
# Published Table S3 point estimates (3 d.p. AUROC, 2 d.p. MAPE). Gate before writing.
EXPECT = {
    ("Amsterdam only", "eicu"): (0.778, 163.19),
    ("Amsterdam only", "hirid"): (0.775, 221.55),
    ("Amsterdam only", "mimic4"): (0.718, 144.84),
    ("Amsterdam only", "amsterdam"): (0.841, 151.79),
    ("MIMIC-IV only", "eicu"): (0.771, 291.92),
    ("MIMIC-IV only", "hirid"): (0.836, 177.77),
    ("MIMIC-IV only", "mimic4"): (0.897, 107.48),
    ("MIMIC-IV only", "amsterdam"): (0.739, 258.32),
    ("Transfer", "eicu"): (0.816, 173.94),
    ("Transfer", "hirid"): (0.757, 85.85),
    ("Transfer", "mimic4"): (0.816, 75.08),
    ("Transfer", "amsterdam"): (0.856, 149.62),
    ("Pooling", "eicu"): (0.811, 197.42),
    ("Pooling", "hirid"): (0.853, 162.64),
    ("Pooling", "mimic4"): (0.897, 102.85),
    ("Pooling", "amsterdam"): (0.851, 154.46),
}
HEADLINE = [("MIMIC-IV only", "eicu"), ("MIMIC-IV only", "hirid"), ("Pooling", "eicu"), ("Pooling", "hirid")]
BINS = [
    ("≤1 day", 0.0, 1.0, True),
    ("1–3 days", 1.0, 3.0, False),
    ("3–7 days", 3.0, 7.0, False),
    (">7 days", 7.0, 1e9, False),
]


def _font():
    for name in ("Liberation Serif", "Times New Roman", "DejaVu Serif", "Nimbus Roman"):
        try:
            font_manager.findfont(name, fallback_to_default=False)
            return name
        except Exception:
            continue
    return "DejaVu Serif"


def _pick(unit_dir: Path, prefer: str) -> Path | None:
    cands = list(unit_dir.glob("results/**/test_predictions_los.csv"))
    pref = [c for c in cands if prefer in str(c).replace("\\", "/")]
    use = pref or cands
    if not use:
        return None
    return sorted(use, key=lambda p: p.stat().st_mtime, reverse=True)[0]


def _fmt_n(n) -> str:
    return f"{int(n):,}"


def _ci_mae(est, lo, hi) -> str:
    if not np.isfinite(est):
        return "–"
    return f"{est:.1f} [{lo:.1f}–{hi:.1f}]"


def _ci_mape(est, lo, hi) -> str:
    if not np.isfinite(est):
        return "–"
    return f"{est:.2f} [{lo:.2f}–{hi:.2f}]"


def _ci_auc(est, lo, hi) -> str:
    if not np.isfinite(est):
        return "–"
    return f"{est:.3f} [{lo:.3f}–{hi:.3f}]"


def _compute_midrank(x: np.ndarray) -> np.ndarray:
    order = np.argsort(x)
    ranks = np.empty(len(x), dtype=float)
    n = len(x)
    i = 0
    while i < n:
        j = i
        while j < n and x[order[j]] == x[order[i]]:
            j += 1
        ranks[order[i:j]] = 0.5 * (i + j - 1) + 1
        i = j
    return ranks


def delong_auc_ci(y_true, y_score, alpha: float = 0.95):
    y_true = np.asarray(y_true).astype(int)
    y_score = np.asarray(y_score, dtype=float)
    pos = y_score[y_true == 1]
    neg = y_score[y_true == 0]
    m, n = len(pos), len(neg)
    if m < 1 or n < 1:
        return float("nan"), float("nan"), float("nan")
    tx = np.concatenate([pos, neg])
    tz = _compute_midrank(tx)
    v10 = (tz[:m] - _compute_midrank(pos)) / n
    v01 = 1.0 - (tz[m:] - _compute_midrank(neg)) / m
    auc = float(roc_auc_score(y_true, y_score))
    s10 = np.var(v10, ddof=1) if m > 1 else 0.0
    s01 = np.var(v01, ddof=1) if n > 1 else 0.0
    var = s10 / m + s01 / n
    if var <= 0:
        return auc, auc, auc
    from scipy.stats import norm

    z = norm.ppf(0.5 + alpha / 2.0)
    se = float(np.sqrt(var))
    return auc, max(0.0, auc - z * se), min(1.0, auc + z * se)


def auc_rank(y, s) -> float:
    y = np.asarray(y, dtype=np.int8)
    s = np.asarray(s, dtype=np.float64)
    n = y.size
    order = np.argsort(s, kind="mergesort")
    y_ord = y[order]
    s_ord = s[order]
    n_pos = int(y_ord.sum())
    n_neg = n - n_pos
    if n_pos == 0 or n_neg == 0:
        return float("nan")
    ranks = np.empty(n, dtype=np.float64)
    i = 0
    while i < n:
        j = i + 1
        while j < n and s_ord[j] == s_ord[i]:
            j += 1
        ranks[i:j] = 0.5 * (i + j - 1) + 1.0
        i = j
    sum_pos = float(ranks[y_ord == 1].sum())
    return (sum_pos - n_pos * (n_pos + 1) / 2.0) / (n_pos * n_neg)


def _boot_rows(values_list, n_boot=N_BOOT, seed=SEED):
    """Resample rows. values_list is a list of 1d arrays aligned by row. Returns list of (lo, hi) and unused."""
    n = len(values_list[0])
    rng = np.random.default_rng(seed)
    stats = [np.empty(n_boot, dtype=float) for _ in values_list]
    for b in range(n_boot):
        idx = rng.integers(0, n, size=n)
        for k, vals in enumerate(values_list):
            stats[k][b] = float(np.mean(vals[idx])) if k < len(values_list) - 1 or True else float("nan")
    # last caller may want median separately
    return [(float(np.percentile(s, 2.5)), float(np.percentile(s, 97.5))) for s in stats]


def boot_mean_and_median(mae, mape, n_boot=N_BOOT, seed=SEED):
    n = len(mae)
    rng = np.random.default_rng(seed)
    mean_mae = np.empty(n_boot)
    med_mae = np.empty(n_boot)
    mean_mape = np.empty(n_boot)
    for b in range(n_boot):
        idx = rng.integers(0, n, size=n)
        mean_mae[b] = float(np.mean(mae[idx]))
        med_mae[b] = float(np.median(mae[idx]))
        mean_mape[b] = float(np.mean(mape[idx]))
    def pct(a):
        lo, hi = np.percentile(a, [2.5, 97.5])
        return float(lo), float(hi)
    return pct(mean_mae), pct(med_mae), pct(mean_mape)


def boot_mean_pair(a, b, n_boot=N_BOOT, seed=SEED):
    n = len(a)
    rng = np.random.default_rng(seed)
    sa = np.empty(n_boot)
    sb = np.empty(n_boot)
    for b_i in range(n_boot):
        idx = rng.integers(0, n, size=n)
        sa[b_i] = float(np.mean(a[idx]))
        sb[b_i] = float(np.mean(b[idx]))
    def pct(x):
        lo, hi = np.percentile(x, [2.5, 97.5])
        return float(lo), float(hi)
    return pct(sa), pct(sb)


def cluster_auc_ci(y, p, person, n_boot=N_BOOT, seed=SEED):
    y = np.asarray(y, dtype=np.int8)
    p = np.asarray(p, dtype=np.float64)
    person = np.asarray(person)
    uniq, inv = np.unique(person, return_inverse=True)
    order = np.argsort(inv, kind="mergesort")
    inv_s = inv[order]
    cuts = np.flatnonzero(np.r_[True, inv_s[1:] != inv_s[:-1], True])
    groups = [order[cuts[i] : cuts[i + 1]] for i in range(len(uniq))]
    rng = np.random.default_rng(seed)
    stats = np.empty(n_boot, dtype=float)
    n = len(uniq)
    for b in range(n_boot):
        draw = rng.integers(0, n, size=n)
        idx = np.concatenate([groups[i] for i in draw])
        stats[b] = auc_rank(y[idx], p[idx])
    ok = stats[np.isfinite(stats)]
    lo, hi = np.percentile(ok, [2.5, 97.5])
    return float(lo), float(hi), int(len(uniq))


def cluster_diff_ci(y, p_a, p_b, person, n_boot=N_BOOT, seed=SEED):
    y = np.asarray(y, dtype=np.int8)
    p_a = np.asarray(p_a, dtype=np.float64)
    p_b = np.asarray(p_b, dtype=np.float64)
    person = np.asarray(person)
    uniq, inv = np.unique(person, return_inverse=True)
    order = np.argsort(inv, kind="mergesort")
    inv_s = inv[order]
    cuts = np.flatnonzero(np.r_[True, inv_s[1:] != inv_s[:-1], True])
    groups = [order[cuts[i] : cuts[i + 1]] for i in range(len(uniq))]
    rng = np.random.default_rng(seed)
    stats = np.empty(n_boot, dtype=float)
    n = len(uniq)
    for b in range(n_boot):
        draw = rng.integers(0, n, size=n)
        idx = np.concatenate([groups[i] for i in draw])
        stats[b] = auc_rank(y[idx], p_a[idx]) - auc_rank(y[idx], p_b[idx])
    ok = stats[np.isfinite(stats)]
    lo, hi = np.percentile(ok, [2.5, 97.5])
    return float(lo), float(hi)


def load_labels(blended: Path, cohort: Path) -> pd.DataFrame:
    lab = pd.read_parquet(blended / "preprocessed_labels.parquet")
    if "patient" not in lab.columns:
        if lab.index.name is None:
            lab.index.name = "patient"
        lab = lab.reset_index()
    stay = lab["patient"].astype(str)
    # predictions use db-rawid; labels may use the same in `patient` or the frame index
    if float(stay.str.contains("-").mean()) < 0.5:
        idx = lab.index.astype(str)
        if float(idx.str.contains("-").mean()) >= 0.5:
            stay = idx
        else:
            stay = (
                lab["source_dataset"].astype(str)
                + "-"
                + lab["original_uniquepid"].astype(str).str.replace(r"\.0$", "", regex=True)
            )
    lab = lab.copy()
    lab["stay"] = stay.map(lambda s: str(s).strip())
    lab["person"] = lab["uniquepid"].astype(str)

    seq_parts = []
    specs = [
        ("dn1_sample_mimic4.csv", "mimic4", "stay_id"),
        ("dn1_sample_amsterdam.csv", "amsterdam", "admissionid"),
        ("dn1_sample_eicu.csv", "eicu", "patientunitstayid"),
        ("dn1_sample_hirid.csv", "hirid", "patientid"),
    ]
    for fn, db, col in specs:
        raw = pd.read_csv(cohort / fn, usecols=[col, "stay_seq"])
        raw["stay"] = db + "-" + raw[col].astype(str).str.replace(r"\.0$", "", regex=True)
        seq_parts.append(raw[["stay", "stay_seq"]])
    seq = pd.concat(seq_parts, ignore_index=True)
    seq["stay_seq"] = pd.to_numeric(seq["stay_seq"], errors="coerce")
    seq = seq.dropna(subset=["stay_seq"]).drop_duplicates("stay")
    lab = lab.merge(seq, on="stay", how="left")
    # first analytic stay per patient
    lab["stay_seq"] = pd.to_numeric(lab["stay_seq"], errors="coerce")
    first = lab.dropna(subset=["stay_seq"]).groupby("person")["stay_seq"].transform("min")
    lab["is_first"] = lab["stay_seq"].eq(first)
    return lab[["stay", "person", "source_dataset", "stay_seq", "is_first"]]


def stay_tables(los: pd.DataFrame, mort: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Return (survivor stay RLoS summary, mortality stay summary)."""
    m = mort.copy()
    m["stay"] = m["patientids"].astype(str)
    m["eval_on"] = m["eval_on"].astype(str)
    mort_stay = m.groupby(["eval_on", "stay"], as_index=False).agg(
        y_mort=("label", "max"),
        pred_mort=("pred_mort", "mean"),
        n_hours_mort=("label", "size"),
    )
    l = los.copy()
    l["stay"] = l["patientids"].astype(str)
    l["eval_on"] = l["eval_on"].astype(str)
    l["y_mort"] = pd.to_numeric(l["y_mort"], errors="coerce")
    l["label"] = pd.to_numeric(l["label"], errors="coerce")
    l["pred_los"] = pd.to_numeric(l["pred_los"], errors="coerce")
    alive = l[(l["y_mort"] == 0) & l["label"].notna() & l["pred_los"].notna()].copy()
    alive["ae_h"] = (alive["pred_los"] - alive["label"]).abs() * 24.0
    alive["ape"] = (alive["pred_los"] - alive["label"]).abs() / alive["label"].clip(lower=FLOOR_DAYS)
    # bin on true remaining days (no floor)
    alive["bin"] = np.select(
        [
            alive["label"] <= 1.0,
            (alive["label"] > 1.0) & (alive["label"] <= 3.0),
            (alive["label"] > 3.0) & (alive["label"] <= 7.0),
            alive["label"] > 7.0,
        ],
        [b[0] for b in BINS],
        default="",
    )
    g = alive.groupby(["eval_on", "stay"], as_index=False).agg(
        mae_h=("ae_h", "mean"),
        mape=("ape", "mean"),
        pred_mean=("pred_los", "mean"),
        obs_mean=("label", "mean"),
        n_hours=("ae_h", "size"),
    )
    g["mape"] = g["mape"] * 100.0
    # stratum stay means
    gs = alive.groupby(["eval_on", "stay", "bin"], as_index=False).agg(
        mae_h=("ae_h", "mean"),
        mape=("ape", "mean"),
    )
    gs["mape"] = gs["mape"] * 100.0
    return g, gs, mort_stay


def save_table(df: pd.DataFrame, path: Path, title: str, footnote: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    wb = Workbook()
    ws = wb.active
    ws.title = "Table"
    ws.sheet_view.showGridLines = False
    nc = max(1, len(df.columns))
    thick = Side(style="medium", color="000000")
    thin = Side(style="thin", color="000000")
    font_title = Font(name="Times New Roman", bold=True, size=12)
    font_h = Font(name="Times New Roman", bold=True, size=11)
    font_b = Font(name="Times New Roman", size=11)
    font_fn = Font(name="Times New Roman", size=9)
    align_c = Alignment(horizontal="center", vertical="center", wrap_text=True)
    align_l = Alignment(horizontal="left", vertical="center", wrap_text=True)
    cell = ws.cell(1, 1, title)
    cell.font = font_title
    cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
    if nc > 1:
        ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=nc)
    ws.row_dimensions[1].height = 32
    for j, col in enumerate(df.columns, 1):
        c = ws.cell(2, j, col)
        c.font = font_h
        c.alignment = align_c
        c.border = Border(top=thick, bottom=thin)
    ws.row_dimensions[2].height = 30
    for i, row in enumerate(df.itertuples(index=False), 3):
        vals = list(row)
        is_section = bool(str(vals[0]).strip()) and all(
            v is None or str(v).strip() in ("", "–") for v in vals[1:]
        )
        last = i == 2 + len(df)
        for j, val in enumerate(vals, 1):
            c = ws.cell(i, j, None if val is None else val)
            c.font = Font(name="Times New Roman", bold=True, size=11) if is_section else font_b
            c.alignment = align_l if j == 1 else align_c
            if last:
                c.border = Border(bottom=thick)
        ws.row_dimensions[i].height = 18
    fr = 3 + len(df) + 1
    fn = ws.cell(fr, 1, footnote)
    fn.font = font_fn
    fn.alignment = Alignment(horizontal="left", vertical="center", wrap_text=True)
    if nc > 1:
        ws.merge_cells(start_row=fr, start_column=1, end_row=fr, end_column=nc)
    ws.row_dimensions[fr].height = 78
    for j in range(1, nc + 1):
        ws.column_dimensions[get_column_letter(j)].width = 22 if j > 1 else 28
    wb.save(path)


def blank_row(cols, label):
    row = {c: "" for c in cols}
    row[cols[0]] = label
    return row


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", required=True)
    ap.add_argument("--blended", required=True)
    ap.add_argument("--cohort", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    root = Path(args.root)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    print("labels", flush=True)
    lab = load_labels(Path(args.blended), Path(args.cohort))
    print("label stays", len(lab), "persons", lab.person.nunique(), "first", int(lab.is_first.fillna(False).sum()), flush=True)

    surv_rows = []
    bin_rows = []
    mort_rows = []
    for arm, unit, prefer in ARMS:
        los_p = _pick(root / unit, prefer)
        if los_p is None:
            raise SystemExit(f"missing predictions for {unit}")
        mort_p = los_p.parent / "test_predictions_mort.csv"
        print("load", arm, los_p, flush=True)
        los = pd.read_csv(los_p)
        mort = pd.read_csv(mort_p)
        g, gs, ms = stay_tables(los, mort)
        del los, mort
        g["arm"] = arm
        gs["arm"] = arm
        ms["arm"] = arm
        surv_rows.append(g)
        bin_rows.append(gs)
        mort_rows.append(ms)
    surv = pd.concat(surv_rows, ignore_index=True)
    bins = pd.concat(bin_rows, ignore_index=True)
    mort = pd.concat(mort_rows, ignore_index=True)
    surv = surv.merge(lab, on="stay", how="left")
    mort = mort.merge(lab, on="stay", how="left")
    miss_p = float(mort["person"].isna().mean())
    miss_seq = float(mort["stay_seq"].isna().mean())
    print(f"person join miss {miss_p:.4f} stay_seq miss {miss_seq:.4f}", flush=True)
    if miss_p > 0.01 or miss_seq > 0.01:
        raise SystemExit("join rate too low")

    # Gate: reproduce Table S3
    mismatches = []
    for (arm, db), (auc_exp, mape_exp) in EXPECT.items():
        sub_m = mort[(mort.arm == arm) & (mort.eval_on == db)]
        sub_s = surv[(surv.arm == arm) & (surv.eval_on == db)]
        auc = float(roc_auc_score(sub_m.y_mort, sub_m.pred_mort))
        mape = float(sub_s.mape.mean())
        print(f"CHECK {arm} {db} AUROC {auc:.4f} expect {auc_exp:.3f} MAPE {mape:.2f} expect {mape_exp:.2f}", flush=True)
        if abs(auc - auc_exp) > 0.0015 or abs(mape - mape_exp) > 0.05:
            mismatches.append((arm, db, auc, mape))
    if mismatches:
        raise SystemExit(f"S3 mismatch, refuse to write: {mismatches}")

    # rank-AUC must match sklearn on one cell before cluster CIs
    probe = mort[(mort.arm == "Pooling") & (mort.eval_on == "eicu")]
    a_sk = float(roc_auc_score(probe.y_mort, probe.pred_mort))
    a_rk = auc_rank(probe.y_mort.to_numpy(), probe.pred_mort.to_numpy())
    print(f"auc rank vs sklearn {a_rk:.6f} {a_sk:.6f}", flush=True)
    if abs(a_sk - a_rk) > 1e-6:
        raise SystemExit("fast AUC does not match sklearn")

    cols10 = [
        "Training strategy",
        "Evaluation database",
        "Slice",
        "N survivor stays",
        "MAE, hours (95% CI)",
        "Median AE, hours (95% CI)",
        "MAPE, % (95% CI)",
        "Mean predicted days",
        "Mean observed days",
    ]
    rows10 = [blank_row(cols10, "Overall, true ICU survivors")]
    overall_store = []
    for arm, _, _ in ARMS:
        for db in DB_ORDER:
            sub = surv[(surv.arm == arm) & (surv.eval_on == db)]
            if sub.empty:
                continue
            mae = sub.mae_h.to_numpy(dtype=float)
            mape = sub.mape.to_numpy(dtype=float)
            (mlo, mhi), (medlo, medhi), (plo, phi) = boot_mean_and_median(mae, mape, seed=SEED)
            est_mae = float(np.mean(mae))
            est_med = float(np.median(mae))
            est_mape = float(np.mean(mape))
            rows10.append(
                {
                    "Training strategy": arm,
                    "Evaluation database": DB_LAB[db],
                    "Slice": "Overall",
                    "N survivor stays": _fmt_n(len(sub)),
                    "MAE, hours (95% CI)": _ci_mae(est_mae, mlo, mhi),
                    "Median AE, hours (95% CI)": _ci_mae(est_med, medlo, medhi),
                    "MAPE, % (95% CI)": _ci_mape(est_mape, plo, phi),
                    "Mean predicted days": f"{float(sub.pred_mean.mean()):.2f}",
                    "Mean observed days": f"{float(sub.obs_mean.mean()):.2f}",
                }
            )
            overall_store.append((arm, db, est_mae, est_mape, len(sub)))
            print(f"R1 {arm} {db} MAE {est_mae:.2f} med {est_med:.2f} MAPE {est_mape:.2f}", flush=True)

    rows10.append(blank_row(cols10, "By true remaining ICU stay"))
    for arm, _, _ in ARMS:
        for db in DB_ORDER:
            for lab_bin, _, _, _ in BINS:
                sub = bins[(bins.arm == arm) & (bins.eval_on == db) & (bins.bin == lab_bin)]
                # bins frame has no arm filter wait it does
                if sub.empty:
                    continue
                mae = sub.mae_h.to_numpy(dtype=float)
                mape = sub.mape.to_numpy(dtype=float)
                (mlo, mhi), (plo, phi) = boot_mean_pair(mae, mape, seed=SEED)
                rows10.append(
                    {
                        "Training strategy": arm,
                        "Evaluation database": DB_LAB[db],
                        "Slice": lab_bin,
                        "N survivor stays": _fmt_n(len(sub)),
                        "MAE, hours (95% CI)": _ci_mae(float(np.mean(mae)), mlo, mhi),
                        "Median AE, hours (95% CI)": "–",
                        "MAPE, % (95% CI)": _ci_mape(float(np.mean(mape)), plo, phi),
                        "Mean predicted days": "–",
                        "Mean observed days": "–",
                    }
                )

    rows10.append(blank_row(cols10, "Calibration by decile of predicted remaining stay, eICU and HiRID"))
    decile_plot = {}
    for arm, db in HEADLINE:
        sub = surv[(surv.arm == arm) & (surv.eval_on == db)].copy()
        sub["decile"] = pd.qcut(sub["pred_mean"], 10, labels=False, duplicates="drop") + 1
        pts = []
        for d, g in sub.groupby("decile"):
            mp = float(g.pred_mean.mean())
            mo = float(g.obs_mean.mean())
            rows10.append(
                {
                    "Training strategy": arm,
                    "Evaluation database": DB_LAB[db],
                    "Slice": f"Decile {int(d)}",
                    "N survivor stays": _fmt_n(len(g)),
                    "MAE, hours (95% CI)": "–",
                    "Median AE, hours (95% CI)": "–",
                    "MAPE, % (95% CI)": "–",
                    "Mean predicted days": f"{mp:.2f}",
                    "Mean observed days": f"{mo:.2f}",
                }
            )
            pts.append((mp, mo, int(len(g))))
        decile_plot[(arm, db)] = pts
        print(f"decile {arm} {db} npts {len(pts)}", flush=True)

    fn10 = (
        "True ICU survivors are stays with mortality label = 0. "
        "Each stay contributes the mean of its eligible hours from hour 5 through discharge. "
        "MAE is the mean absolute error in hours. Median AE is the median across stays of that stay-level absolute error. "
        "MAPE uses the same definition as Table S3 (absolute percentage error; remaining-stay denominator floored at 4 hours) "
        "and the overall MAPE point estimates reproduce Table S3. "
        "Intervals are percentile bootstrap of stay-level summaries, 2,000 resamples, seed 42 "
        "(same unit as the MAPE intervals in Table 3 and Table S3, not a patient cluster). "
        "Strata use the true remaining ICU stay at that hour: ≤1, >1 to 3, >3 to 7, and >7 days. "
        "Deciles are deciles of the stay-mean predicted remaining stay for MIMIC-IV alone and Pooling on eICU and HiRID "
        "(Figure S2). Deaths are excluded. No model was retrained."
    )
    # Always write into delivery layout (Tables/ + Figures/{pdf,image_information}/).
    tables = out / "Tables"
    figures = out / "Figures"
    tables.mkdir(parents=True, exist_ok=True)
    s10 = tables / "Table S10. Remaining length of stay error.xlsx"
    save_table(pd.DataFrame(rows10), s10, "Table S10. Remaining ICU stay error among true ICU survivors", fn10)
    print("wrote", s10, flush=True)

    # R2
    print("R2 cluster bootstrap", flush=True)
    cols11 = [
        "Evaluation database",
        "Training strategy",
        "N stays",
        "N patients",
        "AUROC, DeLong 95% CI",
        "AUROC, patient-cluster 95% CI",
        "CI width change, %",
        "First-stay N",
        "First-stay AUROC, DeLong 95% CI",
    ]
    rows11 = [blank_row(cols11, "External generalization, pooling and MIMIC-IV alone")]
    width_notes = []
    frames = {}
    for arm, db in HEADLINE:
        sub = mort[(mort.arm == arm) & (mort.eval_on == db)].copy()
        y = sub.y_mort.to_numpy()
        p = sub.pred_mort.to_numpy()
        auc, lo, hi = delong_auc_ci(y, p)
        clo, chi, n_pat = cluster_auc_ci(y, p, sub.person.to_numpy(), seed=SEED)
        d_w = hi - lo
        c_w = chi - clo
        chg = (c_w - d_w) / d_w * 100.0 if d_w > 0 else float("nan")
        first = sub[sub.is_first.fillna(False)]
        fa, flo, fhi = delong_auc_ci(first.y_mort.to_numpy(), first.pred_mort.to_numpy())
        rows11.append(
            {
                "Evaluation database": DB_LAB[db],
                "Training strategy": arm,
                "N stays": _fmt_n(len(sub)),
                "N patients": _fmt_n(n_pat),
                "AUROC, DeLong 95% CI": _ci_auc(auc, lo, hi),
                "AUROC, patient-cluster 95% CI": _ci_auc(auc, clo, chi),
                "CI width change, %": f"{chg:+.1f}",
                "First-stay N": _fmt_n(len(first)),
                "First-stay AUROC, DeLong 95% CI": _ci_auc(fa, flo, fhi),
            }
        )
        width_notes.append((arm, db, chg, auc, clo, chi, fa, len(sub), n_pat, len(first)))
        frames[(arm, db)] = sub
        print(
            f"R2 {arm} {db} delong {lo:.4f}-{hi:.4f} cluster {clo:.4f}-{chi:.4f} width {chg:+.1f}% first {fa:.4f} n {len(first)}",
            flush=True,
        )

    rows11.append(blank_row(cols11, "Pooling minus MIMIC-IV alone, same patients"))
    for db in ("eicu", "hirid"):
        a = frames[("Pooling", db)].set_index("stay")
        b = frames[("MIMIC-IV only", db)].set_index("stay")
        common = a.index.intersection(b.index)
        y = a.loc[common, "y_mort"].to_numpy()
        pa = a.loc[common, "pred_mort"].to_numpy()
        pb = b.loc[common, "pred_mort"].to_numpy()
        person = a.loc[common, "person"].to_numpy()
        diff = float(roc_auc_score(y, pa) - roc_auc_score(y, pb))
        dlo, dhi = cluster_diff_ci(y, pa, pb, person, seed=SEED)
        # DeLong CI of each model already shown; width of the difference vs a stay bootstrap of the difference
        # Stay-level percentile bootstrap of the difference, for the width comparison only.
        rng = np.random.default_rng(SEED)
        n = len(common)
        stay_stats = np.empty(N_BOOT)
        yy = y.astype(np.int8)
        for i in range(N_BOOT):
            idx = rng.integers(0, n, size=n)
            stay_stats[i] = auc_rank(yy[idx], pa[idx]) - auc_rank(yy[idx], pb[idx])
        slo, shi = np.percentile(stay_stats, [2.5, 97.5])
        sw = float(shi - slo)
        cw = float(dhi - dlo)
        chg = (cw - sw) / sw * 100.0 if sw > 0 else float("nan")
        rows11.append(
            {
                "Evaluation database": DB_LAB[db],
                "Training strategy": "Pooling minus MIMIC-IV alone",
                "N stays": _fmt_n(n),
                "N patients": _fmt_n(pd.Series(person).nunique()),
                "AUROC, DeLong 95% CI": f"Difference {diff:.3f}; stay-bootstrap [{slo:.3f}–{shi:.3f}]",
                "AUROC, patient-cluster 95% CI": f"[{dlo:.3f}–{dhi:.3f}]",
                "CI width change, %": f"{chg:+.1f}",
                "First-stay N": "–",
                "First-stay AUROC, DeLong 95% CI": "–",
            }
        )
        width_notes.append(("diff", db, chg, diff, dlo, dhi, float("nan"), n, int(pd.Series(person).nunique()), 0))
        print(f"R2 diff {db} {diff:.4f} cluster [{dlo:.4f},{dhi:.4f}] stay [{slo:.4f},{shi:.4f}] width {chg:+.1f}%", flush=True)

    fn11 = (
        "Headline external cells only (MIMIC-IV alone and Pooling on eICU and HiRID), matching the generalization contrast in Table S3. "
        "DeLong intervals treat ICU stays as independent. "
        "Patient-cluster intervals resample the patient identifier with replacement (2,000 resamples, seed 42) and keep every scored stay of each drawn patient. "
        "CI width change is (cluster interval width − reference interval width) / reference interval width × 100. "
        "For a single model the reference is the DeLong interval; for the difference the reference is a stay-level percentile bootstrap of the same difference. "
        "First stay is the earliest analytic stay of that patient (minimum stay sequence in the DN=1 extract). "
        "HiRID has one stay per patient, so its cluster and DeLong intervals describe the same units. "
        "Point AUROC values reproduce Table S3. Width uses the unrounded limits, so two intervals that print the same at three decimals can still show a small width change. No model was retrained."
    )
    s11 = tables / "Table S11. Patient-cluster AUROC.xlsx"
    save_table(
        pd.DataFrame(rows11),
        s11,
        "Table S11. Patient-cluster confidence intervals for external AUROC",
        fn11,
    )
    print("wrote", s11, flush=True)

    # Figure S2
    font = _font()
    plt.rcParams.update(
        {
            "font.family": "serif",
            "font.serif": [font, "DejaVu Serif"],
            "pdf.fonttype": 42,
            "ps.fonttype": 42,
            "axes.unicode_minus": False,
        }
    )
    fig, axes = plt.subplots(1, 2, figsize=(7.4, 3.6), sharex=True, sharey=True)
    colors = {"MIMIC-IV only": "#c47b5b", "Pooling": "#3d7a5a"}
    labels = {"MIMIC-IV only": "MIMIC-IV alone", "Pooling": "Pooling"}
    all_x, all_y = [], []
    for arm, db in HEADLINE:
        for x, y, _n in decile_plot[(arm, db)]:
            all_x.append(x)
            all_y.append(y)
    lo = min(all_x + all_y)
    hi = max(all_x + all_y)
    pad = 0.08 * (hi - lo if hi > lo else 1)
    lim = (max(0, lo - pad), hi + pad)
    for ax, db, letter in ((axes[0], "eicu", "A"), (axes[1], "hirid", "B")):
        ax.plot(lim, lim, ls="--", color="#888888", lw=0.8, label="Identity", zorder=0)
        for arm in ("MIMIC-IV only", "Pooling"):
            pts = decile_plot[(arm, db)]
            ax.plot(
                [p[0] for p in pts],
                [p[1] for p in pts],
                marker="o",
                ms=4.5,
                lw=1.3,
                color=colors[arm],
                label=labels[arm],
            )
        ax.set_xlim(*lim)
        ax.set_ylim(*lim)
        ax.set_title(f"{letter}  {DB_LAB[db]}", loc="left", fontsize=11)
        ax.set_xlabel("Mean predicted remaining stay, days")
        ax.set_ylabel("Mean observed remaining stay, days")
        ax.legend(frameon=False, fontsize=8)
        for sp in ax.spines.values():
            sp.set_linewidth(0.6)
    fig.tight_layout()
    fig_dir = figures / "pdf"
    fig_dir.mkdir(parents=True, exist_ok=True)
    fig_path = fig_dir / "Figure S2. Remaining length of stay calibration.pdf"
    fig.savefig(fig_path, format="pdf")
    plt.close(fig)
    print("wrote", fig_path, "font", font, flush=True)

    # image information with harvested numbers
    def _pt(arm, db, which):
        pts = decile_plot[(arm, db)]
        return pts[0] if which == 0 else pts[-1]

    lines = []
    for db in ("eicu", "hirid"):
        for arm in ("MIMIC-IV only", "Pooling"):
            p0 = _pt(arm, db, 0)
            p1 = _pt(arm, db, -1)
            lines.append(
                f"{labels[arm]} on {DB_LAB[db]}: lowest decile mean predicted {p0[0]:.2f} vs observed {p0[1]:.2f} days "
                f"(n={p0[2]:,}); highest decile mean predicted {p1[0]:.2f} vs observed {p1[1]:.2f} days (n={p1[2]:,})."
            )
    md = (
        "# Figure S2. Remaining length of stay calibration\n\n"
        "## 图面说明\n\n"
        "双面板。A 为 eICU，B 为 HiRID。点是真实 ICU 存活者（mortality label = 0）的 stay 级剩余住院时间："
        "横轴为预测剩余天数的 stay 均值，纵轴为观察剩余天数的 stay 均值，按预测值十分位。 "
        "棕色为 MIMIC-IV alone，绿色为 Pooling，虚线为恒等线。这不是 Figure 3 的死亡概率校准。\n\n"
        "图上标注（端点十分位）：\n\n"
        + "\n".join(f"- {x}" for x in lines)
        + "\n\n## 分析上下文\n\n"
        "- 暴露：已保存的 TPC 小时级剩余 ICU 住院预测，未重训\n"
        "- 结局：真实剩余 ICU 住院（天），仅存活者\n"
        "- 数据库：eICU 与 HiRID 外验\n"
        "- 对照：MIMIC-IV alone 与 AmsterdamUMC+MIMIC-IV pooling\n"
        "- 是否拼图：单页双面板\n"
    )
    md_dir = figures / "image_information"
    md_dir.mkdir(parents=True, exist_ok=True)
    (md_dir / "Figure S2. Remaining length of stay calibration.md").write_text(md, encoding="utf-8")

    meta = {
        "n_boot": N_BOOT,
        "seed": SEED,
        "width_notes": [
            {
                "arm": a,
                "db": b,
                "width_change_pct": c,
                "est": e,
                "clo": clo,
                "chi": chi,
                "first_auc": fa,
                "n_stays": ns,
                "n_patients": npers,
                "n_first": nf,
            }
            for a, b, c, e, clo, chi, fa, ns, npers, nf in width_notes
        ],
        "overall": [
            {"arm": a, "db": b, "mae_h": m, "mape": p, "n": n} for a, b, m, p, n in overall_store
        ],
    }
    meta_dir = out / "_internal"
    meta_dir.mkdir(parents=True, exist_ok=True)
    (meta_dir / "rlos_mae_cluster_auroc_meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    print("DONE", out, flush=True)


if __name__ == "__main__":
    main()
