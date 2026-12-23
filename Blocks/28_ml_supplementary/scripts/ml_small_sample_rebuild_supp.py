#!/usr/bin/env python3
"""小样本 ML 补充表：Log-Loss / NRI-IDI / 超参数。

DeLong 表由 R/ml_small_sample_delong.R（pROC::roc.test）写出，本脚本不写 DeLong。

Usage:
  python Blocks/28_ml_supplementary/scripts/ml_small_sample_rebuild_supp.py \\
    --root STUDY --tables-dir SUMMARY/Tables \\
    --models TabPFN,CatBoost,... \\
    --logloss "Table S7. Log-Loss.xlsx" \\
    --nri-train "Table S10. NRI and IDI (training set).xlsx" \\
    --nri-val "Table S11. NRI and IDI (validation set).xlsx" \\
    --hyper "Table S6. Hyperparameters for machine learning models.xlsx"
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import pandas as pd
from openpyxl import Workbook
from sklearn.metrics import log_loss

HP_DEFAULT = {
    "TabPFN": (
        "tabpfn 10.3.0",
        "model path=v2 finetuned ckpt; device=cpu; ignore pretraining limits=TRUE",
    ),
    "TabPFNv2": (
        "tabpfn 10.3.0",
        "model path=v2.5 default ckpt; device=cpu; ignore pretraining limits=TRUE",
    ),
    "CatBoost": ("catboost", "iterations=200; depth=4; learning rate=0.05"),
    "AdaBoost": ("sklearn", "n estimators=100"),
    "XGBoost": ("xgboost", "n estimators=200; max depth=3; learning rate=0.05"),
    "LightGBM": ("lightgbm", "n estimators=200; num leaves=15; learning rate=0.05"),
    "RF": ("sklearn", "n estimators=300; min samples leaf=2"),
    "Logistic": (
        "sklearn",
        "StandardScaler + LogisticRegression(penalty=l2, C=1.0, max iter=2000)",
    ),
}


def fmt_p(p: float) -> str:
    if not np.isfinite(p):
        return "\u2014"
    if p < 0.001:
        return "<0.001"
    if p > 0.999:
        return ">0.999"
    return f"{p:.3f}"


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


def nri_idi(y, p_new, p_ref):
    y = np.asarray(y)
    p_new = np.asarray(p_new)
    p_ref = np.asarray(p_ref)
    ev = y == 1
    ne = ~ev
    nri = (np.mean(p_new[ev] > p_ref[ev]) - np.mean(p_new[ev] < p_ref[ev])) - (
        np.mean(p_new[ne] > p_ref[ne]) - np.mean(p_new[ne] < p_ref[ne])
    )
    idi = (p_new[ev].mean() - p_ref[ev].mean()) - (p_new[ne].mean() - p_ref[ne].mean())
    return float(nri), float(idi)


def parse_args():
    p = argparse.ArgumentParser()
    p.add_argument("--root", required=True)
    p.add_argument("--tables-dir", required=True)
    p.add_argument("--models", required=True)
    p.add_argument("--features", default="")
    p.add_argument("--logloss", default="")
    p.add_argument("--nri-train", default="")
    p.add_argument("--nri-val", default="")
    p.add_argument("--hyper", default="")
    return p.parse_args()


def main() -> None:
    args = parse_args()
    models = [m.strip() for m in args.models.split(",") if m.strip()]
    df = pd.read_csv(Path(args.root) / "ml_python_results.csv")
    df = df[df["model"].isin(models)]
    tab = Path(args.tables_dir)
    cv, va = {}, {}
    y_tr = y_va = None
    ll_rows = []
    for m in models:
        so = df[(df.model == m) & (df.split == "oof")].sort_values("idx")
        sv = df[(df.model == m) & (df.split == "val")].sort_values("idx")
        yt, pt = so.y.to_numpy(int), so.p.to_numpy(float)
        yv, pv = sv.y.to_numpy(int), sv.p.to_numpy(float)
        if y_tr is None:
            y_tr, y_va = yt, yv
        cv[m], va[m] = pt, pv
        ll_rows.append(
            {
                "Model": m,
                "Log-Loss (training OOF)": f"{log_loss(yt, np.clip(pt, 1e-15, 1-1e-15)):.3f}",
                "Log-Loss (validation)": f"{log_loss(yv, np.clip(pv, 1e-15, 1-1e-15)):.3f}",
            }
        )
    feats = args.features.replace("_", " ")
    if args.logloss:
        write_xlsx(
            tab / args.logloss,
            Path(args.logloss).stem,
            ["Model", "Log-Loss (training OOF)", "Log-Loss (validation)"],
            ll_rows,
            footnotes=["Binary log-loss; published model set only."],
        )
    if args.hyper:
        rows = []
        for m in models:
            pkg, hp = HP_DEFAULT.get(m, ("", ""))
            rows.append({"Model": m, "Package": pkg, "Hyperparameter": hp})
        fn = [
            "Repeated stratified 5-fold CV x 10; seed = 42.",
            f"Final features: {feats}." if feats else "Final features as locked in config.",
            "Published model set only; omitted models are not listed.",
        ]
        write_xlsx(
            tab / args.hyper,
            Path(args.hyper).stem,
            ["Model", "Package", "Hyperparameter"],
            rows,
            footnotes=fn,
        )
    ## DeLong 表由 R 侧 pROC::roc.test 写出；禁止在此用 bootstrap P 冒充。
    ref = "Logistic" if "Logistic" in models else models[-1]
    for split_name, y, pdata, fname in [
        ("training", y_tr, cv, args.nri_train),
        ("validation", y_va, va, args.nri_val),
    ]:
        if not fname:
            continue
        rows = []
        for m in models:
            if m == ref:
                rows.append({"Model": m, "NRI": "Ref", "IDI": "Ref"})
            else:
                nri, idi = nri_idi(y, pdata[m], pdata[ref])
                rows.append({"Model": m, "NRI": f"{nri:.3f}", "IDI": f"{idi:.3f}"})
        write_xlsx(
            tab / fname,
            Path(fname).stem,
            ["Model", "NRI", "IDI"],
            rows,
            footnotes=[
                f"Category-free continuous NRI/IDI versus {ref}; {split_name} predictions.",
                "Published model set only.",
            ],
        )


if __name__ == "__main__":
    main()
