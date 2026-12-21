"""Train small-sample classifiers with repeated stratified CV + hold-out.

Default 8-model matrix (Tan Yun / Tinetti style):
  TabPFN (v2), TabPFNv2 (v2.5), CatBoost, AdaBoost,
  XGBoost, LightGBM, RF, Logistic

Outputs ml_python_results.csv: model, idx, y, p, split (oof|val).

Usage:
  python ml_small_sample_train.py --matrix path/to/ml_matrix.csv --out path/to/ml_python_results.csv
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
from typing import Callable, List, Optional, Sequence, Tuple

import numpy as np
import pandas as pd
from sklearn.metrics import roc_auc_score
from sklearn.model_selection import RepeatedStratifiedKFold


def parse_args():
    p = argparse.ArgumentParser(description="Small-sample ML Python models (5x10 CV + val)")
    p.add_argument("--matrix", required=True, help="CSV with y, split, feature columns")
    p.add_argument("--out", required=True, help="Output ml_python_results.csv")
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--cv-folds", type=int, default=5)
    p.add_argument("--cv-repeats", type=int, default=10)
    p.add_argument("--split-train", default="train")
    p.add_argument("--split-val", default="val")
    p.add_argument(
        "--models",
        default="TabPFN,TabPFNv2,CatBoost,AdaBoost,XGBoost,LightGBM,RF,Logistic",
        help="Comma-separated model names to run",
    )
    p.add_argument(
        "--tabpfn-ckpt",
        default=None,
        help="TabPFN v2 checkpoint; default %%APPDATA%%/tabpfn/tabpfn-v2-classifier-finetuned-zk73skhh.ckpt",
    )
    p.add_argument(
        "--tabpfnv2-ckpt",
        default=None,
        help="TabPFNv2 (v2.5) checkpoint; default %%APPDATA%%/tabpfn/tabpfn-v2.5-classifier-v2.5_default.ckpt",
    )
    return p.parse_args()


def _default_ckpt(filename: str) -> Path:
    appdata = os.environ.get("APPDATA", "")
    if appdata:
        return Path(appdata) / "tabpfn" / filename
    # WSL / Linux fallbacks
    for base in (
        Path("/mnt/c/Users/Administrator/AppData/Roaming/tabpfn"),
        Path.home() / "AppData" / "Roaming" / "tabpfn",
        Path.home() / ".cache" / "tabpfn",
    ):
        cand = base / filename
        if cand.exists():
            return cand
    return Path(appdata) / "tabpfn" / filename


def model_factories(
    seed: int,
    ckpt_v2: Path,
    ckpt_v25: Path,
) -> List[Tuple[str, Callable]]:
    def make_tabpfn():
        from tabpfn import TabPFNClassifier

        return TabPFNClassifier(
            model_path=str(ckpt_v2),
            device="cpu",
            ignore_pretraining_limits=True,
            random_state=seed,
        )

    def make_tabpfnv2():
        """TabPFNv2 slot.

        Prefer v2.5 local ckpt when `tabpfn` can *fit* it. On tabpfn==2.0.9 the
        v2.5+/v2.6 checkpoints construct but fail at fit with KeyError('task_type');
        fall back to the working v2 finetuned backbone with Real-style inference
        hyperparameters (n_estimators=8, softmax_temperature=0.9).
        """
        import tabpfn
        from tabpfn import TabPFNClassifier

        kw = dict(
            device="cpu",
            ignore_pretraining_limits=True,
            random_state=seed,
            n_estimators=8,
            softmax_temperature=0.9,
        )
        ver = str(getattr(tabpfn, "__version__", "0"))
        # tabpfn 2.0.x cannot fit v2.5+ local ckpts (KeyError: task_type).
        # tabpfn 10.x (and >=2.5 legacy numbering) can load Prior-Labs v2.5 weights.
        use_v25 = False
        try:
            major_minor = tuple(int(x) for x in ver.split(".")[:2])
            use_v25 = (
                Path(ckpt_v25).exists()
                and (major_minor >= (2, 5) or major_minor[0] >= 10)
            )
        except Exception:
            use_v25 = Path(ckpt_v25).exists()
        path = ckpt_v25 if use_v25 else ckpt_v2
        # Under modern tabpfn, keep default inference settings for true v2.5 weights.
        if use_v25:
            kw = dict(
                device="cpu",
                ignore_pretraining_limits=True,
                random_state=seed,
            )
        print(f"  TabPFNv2 using ckpt={Path(path).name} (tabpfn {ver})")
        return TabPFNClassifier(model_path=str(path), **kw)

    def make_catboost():
        from catboost import CatBoostClassifier

        return CatBoostClassifier(
            iterations=200,
            depth=4,
            learning_rate=0.05,
            eval_metric="AUC",
            random_seed=seed,
            verbose=0,
            allow_writing_files=False,
        )

    def make_xgb():
        from xgboost import XGBClassifier

        return XGBClassifier(
            n_estimators=200,
            max_depth=3,
            learning_rate=0.05,
            use_label_encoder=False,
            eval_metric="logloss",
            random_state=seed,
            verbosity=0,
        )

    def make_lgbm():
        from lightgbm import LGBMClassifier

        return LGBMClassifier(
            n_estimators=200,
            num_leaves=15,
            learning_rate=0.05,
            random_state=seed,
            verbose=-1,
        )

    def make_ada():
        from sklearn.ensemble import AdaBoostClassifier

        return AdaBoostClassifier(n_estimators=100, random_state=seed)

    def make_rf():
        from sklearn.ensemble import RandomForestClassifier

        return RandomForestClassifier(
            n_estimators=300,
            max_depth=None,
            min_samples_leaf=2,
            random_state=seed,
            n_jobs=1,
        )

    def make_logistic():
        from sklearn.linear_model import LogisticRegression
        from sklearn.pipeline import Pipeline
        from sklearn.preprocessing import StandardScaler

        return Pipeline(
            [
                ("scaler", StandardScaler()),
                (
                    "clf",
                    LogisticRegression(
                        max_iter=2000,
                        solver="lbfgs",
                        penalty="l2",
                        C=1.0,
                        random_state=seed,
                    ),
                ),
            ]
        )

    return [
        ("TabPFN", make_tabpfn),
        ("TabPFNv2", make_tabpfnv2),
        ("CatBoost", make_catboost),
        ("AdaBoost", make_ada),
        ("XGBoost", make_xgb),
        ("LightGBM", make_lgbm),
        ("RF", make_rf),
        ("Logistic", make_logistic),
    ]


def main():
    args = parse_args()
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    os.environ.setdefault("TABPFN_ALLOW_CPU_LARGE_DATASET", "1")
    ckpt_v2 = Path(args.tabpfn_ckpt) if args.tabpfn_ckpt else _default_ckpt(
        "tabpfn-v2-classifier-finetuned-zk73skhh.ckpt"
    )
    ckpt_v25 = Path(args.tabpfnv2_ckpt) if args.tabpfnv2_ckpt else _default_ckpt(
        "tabpfn-v2.5-classifier-v2.5_default.ckpt"
    )

    wanted = {m.strip() for m in str(args.models).split(",") if m.strip()}
    df = pd.read_csv(args.matrix)
    feats = [c for c in df.columns if c not in ("y", "split", "ID", "id")]
    split_s = df["split"].astype(str).str.lower()
    train_aliases = {str(args.split_train).lower(), "train", "training"}
    val_aliases = {str(args.split_val).lower(), "val", "validation", "test"}
    tr = df[split_s.isin(train_aliases)].reset_index(drop=True)
    va = df[split_s.isin(val_aliases)].reset_index(drop=True)
    X_tr = tr[feats].to_numpy(dtype=float)
    y_tr = tr["y"].to_numpy(int)
    X_va = va[feats].to_numpy(dtype=float)
    y_va = va["y"].to_numpy(int)

    print(f"Features ({len(feats)}): {feats}")
    print(f"Train: {len(y_tr)} (events={int(y_tr.sum())})  Val: {len(y_va)} (events={int(y_va.sum())})")
    print(f"TabPFN ckpt: {ckpt_v2} exists={ckpt_v2.exists()}")
    print(f"TabPFNv2 ckpt: {ckpt_v25} exists={ckpt_v25.exists()}")

    models = [(n, f) for n, f in model_factories(args.seed, ckpt_v2, ckpt_v25) if n in wanted]
    if not models:
        raise SystemExit(f"No models selected from --models={args.models}")

    cv = RepeatedStratifiedKFold(
        n_splits=args.cv_folds, n_repeats=args.cv_repeats, random_state=args.seed
    )
    all_rows = []

    for name, factory in models:
        print(f"\n== {name} ==")
        try:
            oof = np.zeros(len(y_tr))
            cnts = np.zeros(len(y_tr), dtype=int)
            for tr_idx, te_idx in cv.split(X_tr, y_tr):
                m = factory()
                m.fit(X_tr[tr_idx], y_tr[tr_idx])
                prob = m.predict_proba(X_tr[te_idx])[:, 1]
                oof[te_idx] += prob
                cnts[te_idx] += 1
            oof /= np.maximum(cnts, 1)
            print(f"  OOF AUC={roc_auc_score(y_tr, oof):.3f}")

            m_full = factory()
            m_full.fit(X_tr, y_tr)
            p_val = m_full.predict_proba(X_va)[:, 1]
            print(f"  Val AUC={roc_auc_score(y_va, p_val):.3f}")

            for i, (yi, pi) in enumerate(zip(y_tr, oof)):
                all_rows.append(
                    {"model": name, "idx": i, "y": int(yi), "p": float(pi), "split": "oof"}
                )
            for i, (yi, pi) in enumerate(zip(y_va, p_val)):
                all_rows.append(
                    {"model": name, "idx": i, "y": int(yi), "p": float(pi), "split": "val"}
                )
        except Exception as e:
            print(f"  ERROR: {e}")
            continue

    out_path = Path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    pd.DataFrame(all_rows).to_csv(out_path, index=False)
    print(f"\nwrote {out_path}")


if __name__ == "__main__":
    main()
