#!/usr/bin/env python3
"""小样本 ML：按保留模型集从 ml_python_results.csv 重写训练/内验宽表。

Blocks/26_ml_performance。禁止课题目录再写一套 bootstrap/Youden。

Usage:
  python Blocks/26_ml_performance/scripts/ml_small_sample_rebuild_tables.py \\
    --root STUDY --tables-dir SUMMARY/Tables \\
    --models TabPFN,CatBoost,AdaBoost,XGBoost,LightGBM,Logistic \\
    --primary TabPFN --bootstrap 800 \\
    --features "RAI, Amotivation, Age, Fall score, IADL, MMSE"
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import pandas as pd
from openpyxl import Workbook
from sklearn.metrics import (
    accuracy_score,
    cohen_kappa_score,
    f1_score,
    log_loss,
    matthews_corrcoef,
    roc_auc_score,
    roc_curve,
)


def fmt_p_unused():
    return None


def youden_thr(y, p) -> float:
    fpr, tpr, thr = roc_curve(y, p)
    i = int(np.argmax(tpr - fpr))
    return float(thr[i])


def metrics_at(y, p, thr):
    pred = (p > thr).astype(int)
    return {
        "AUC": float(roc_auc_score(y, p)),
        "Accuracy": float(accuracy_score(y, pred)),
        "Sensitivity": float(((pred == 1) & (y == 1)).sum() / max((y == 1).sum(), 1)),
        "Specificity": float(((pred == 0) & (y == 0)).sum() / max((y == 0).sum(), 1)),
        "F1": float(f1_score(y, pred, zero_division=0)),
        "Kappa": float(cohen_kappa_score(y, pred)),
        "MCC": float(matthews_corrcoef(y, pred)) if len(np.unique(pred)) > 1 else 0.0,
        "LogLoss": float(log_loss(y, np.clip(p, 1e-15, 1 - 1e-15))),
    }


def boot_auc_ci(y, p, B=800, seed=42):
    rng = np.random.default_rng(seed)
    y = np.asarray(y)
    p = np.asarray(p)
    vals = []
    n = len(y)
    for _ in range(B):
        idx = rng.integers(0, n, n)
        if len(np.unique(y[idx])) < 2:
            continue
        try:
            vals.append(roc_auc_score(y[idx], p[idx]))
        except Exception:
            continue
    if len(vals) < 50:
        return float("nan"), float("nan")
    lo, hi = np.percentile(vals, [2.5, 97.5])
    return float(lo), float(hi)


def write_xlsx(path: Path, title: str, columns, rows, footnotes=None):
    wb = Workbook()
    ws = wb.active
    ws.title = "Sheet1"
    ws.append([title])
    ws.append(list(columns))
    for r in rows:
        ws.append([r.get(c, "") for c in columns])
    if footnotes:
        ws.append([])
        for fn in footnotes:
            ws.append([fn])
    path.parent.mkdir(parents=True, exist_ok=True)
    wb.save(path)
    print("wrote", path)


def parse_args():
    p = argparse.ArgumentParser()
    p.add_argument("--root", required=True)
    p.add_argument("--tables-dir", required=True)
    p.add_argument("--models", required=True, help="Comma-separated published model set")
    p.add_argument("--primary", default="")
    p.add_argument("--bootstrap", type=int, default=800)
    p.add_argument("--features", default="")
    p.add_argument(
        "--table-train",
        default="Table 3. ML performance wide training.xlsx",
    )
    p.add_argument(
        "--table-val",
        default="Table 4. ML performance wide internal validation.xlsx",
    )
    p.add_argument(
        "--filter-csv",
        action="store_true",
        help="Rewrite ml_python_results.csv to the published model set; keep a full backup once",
    )
    return p.parse_args()


def load_filtered(root: Path, models: list[str], do_filter: bool) -> pd.DataFrame:
    src = root / "ml_python_results.csv"
    bak = root / "ml_python_results_full.csv"
    if do_filter:
        if not bak.exists():
            import shutil

            alt = root / "ml_python_results_all8_backup.csv"
            shutil.copy2(alt if alt.exists() else src, bak)
            print("backup ->", bak.name)
        df = pd.read_csv(bak if bak.exists() else src)
        keep = df[df["model"].isin(models)].copy()
        keep.to_csv(src, index=False)
        print("filtered models=", sorted(keep["model"].unique()))
        return keep
    df = pd.read_csv(src)
    return df[df["model"].isin(models)].copy()


def main() -> None:
    args = parse_args()
    models = [m.strip() for m in args.models.split(",") if m.strip()]
    root = Path(args.root)
    tab = Path(args.tables_dir)
    df = load_filtered(root, models, args.filter_csv)
    feats = args.features.replace("_", " ")
    cols = [
        "Model",
        "AUC (95% CI)",
        "Accuracy",
        "Sensitivity",
        "Specificity",
        "F1",
        "Kappa",
        "MCC",
        "Threshold",
    ]
    rows_tr, rows_va = [], []
    for i, m in enumerate(models):
        so = df[(df.model == m) & (df.split == "oof")].sort_values("idx")
        sv = df[(df.model == m) & (df.split == "val")].sort_values("idx")
        if so.empty or sv.empty:
            raise SystemExit(f"missing predictions for {m}")
        yt, pt = so.y.to_numpy(int), so.p.to_numpy(float)
        yv, pv = sv.y.to_numpy(int), sv.p.to_numpy(float)
        t = youden_thr(yt, pt)
        mt, mv = metrics_at(yt, pt, t), metrics_at(yv, pv, t)
        lo_t, hi_t = boot_auc_ci(yt, pt, B=args.bootstrap, seed=1000 + i)
        lo_v, hi_v = boot_auc_ci(yv, pv, B=args.bootstrap, seed=2000 + i)
        rows_tr.append(
            {
                "Model": m,
                "AUC (95% CI)": f"{mt['AUC']:.3f} ({lo_t:.3f}-{hi_t:.3f})",
                "Accuracy": f"{mt['Accuracy']:.3f}",
                "Sensitivity": f"{mt['Sensitivity']:.3f}",
                "Specificity": f"{mt['Specificity']:.3f}",
                "F1": f"{mt['F1']:.3f}",
                "Kappa": f"{mt['Kappa']:.3f}",
                "MCC": f"{mt['MCC']:.3f}",
                "Threshold": f"{t:.3f}",
            }
        )
        rows_va.append(
            {
                "Model": m,
                "AUC (95% CI)": f"{mv['AUC']:.3f} ({lo_v:.3f}-{hi_v:.3f})",
                "Accuracy": f"{mv['Accuracy']:.3f}",
                "Sensitivity": f"{mv['Sensitivity']:.3f}",
                "Specificity": f"{mv['Specificity']:.3f}",
                "F1": f"{mv['F1']:.3f}",
                "Kappa": f"{mv['Kappa']:.3f}",
                "MCC": f"{mv['MCC']:.3f}",
                "Threshold": f"{t:.3f}",
                "_auc": mv["AUC"],
            }
        )
    primary = args.primary.strip() or max(rows_va, key=lambda r: r["_auc"])["Model"]
    feat_fn = f"Features: {feats}." if feats else None
    write_xlsx(
        tab / args.table_train,
        Path(args.table_train).stem,
        cols,
        rows_tr,
        footnotes=[
            x
            for x in [
                "Youden threshold estimated on the training out-of-fold predictions.",
                f"AUC 95% CI: bootstrap percentile (B = {args.bootstrap}).",
                feat_fn,
                f"Primary reported model = {primary} (highest hold-out AUC among retained models).",
            ]
            if x
        ],
    )
    write_xlsx(
        tab / args.table_val,
        Path(args.table_val).stem,
        cols,
        [{k: r[k] for k in cols} for r in rows_va],
        footnotes=[
            x
            for x in [
                "Same Youden thresholds as the training table (training out-of-fold).",
                "Single-centre hold-out validation; no external validation table.",
                feat_fn,
                f"Primary reported model = {primary} (hold-out AUC).",
            ]
            if x
        ],
    )
    print("PRIMARY", primary)


if __name__ == "__main__":
    main()
