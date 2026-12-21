#!/usr/bin/env python3
"""按主模型画 SHAP 四联面板（A–D）。字体走 00shap_pub_font。

- 树模型（RF / XGBoost / LightGBM）：TreeSHAP
- TabPFN 等非树：置换重要性 + ExactExplainer（模型无关）

Usage:
  python Blocks/17_shap/scripts/shap_kernel_model_panels.py \\
    --data data_all_vars_complete.csv \\
    --features ml_final_features.csv \\
    --model TabPFN \\
    --out-panels _shap_panels
"""
from __future__ import annotations

import argparse
import os
import sys
import warnings
from pathlib import Path

import numpy as np
import pandas as pd

_SHAP_DIR = Path(__file__).resolve().parents[1]
if str(_SHAP_DIR) not in sys.path:
    sys.path.insert(0, str(_SHAP_DIR))

from importlib.machinery import SourceFileLoader

_font = SourceFileLoader(
    "shap_pub_font", str(_SHAP_DIR / "00shap_pub_font.py")
).load_module()


TREE_MODELS = {"RF", "XGBoost", "LightGBM", "CatBoost", "AdaBoost"}


def parse_args():
    p = argparse.ArgumentParser(description="SHAP panels for the primary ML model")
    p.add_argument("--data", required=True, help="CSV with split, event, features")
    p.add_argument("--features", required=True, help="ml_final_features.csv")
    p.add_argument("--model", required=True, help="Primary model display name")
    p.add_argument("--out-panels", required=True)
    p.add_argument("--split-col", default="split")
    p.add_argument("--event-col", default="event")
    p.add_argument("--tabpfn-ckpt", default="")
    return p.parse_args()


def _read_features(path: Path) -> list[str]:
    df = pd.read_csv(path)
    if "feature" in df.columns:
        return df["feature"].astype(str).tolist()
    return df.iloc[:, 0].astype(str).tolist()


def _fit_tabpfn(Xtr, ytr, ckpt: str):
    from tabpfn import TabPFNClassifier

    appdata = os.environ.get("APPDATA") or str(Path.home() / "AppData/Roaming")
    path = Path(ckpt) if ckpt else Path(appdata) / "tabpfn" / "tabpfn-v2-classifier-finetuned-zk73skhh.ckpt"
    if not path.exists():
        alt = Path("/mnt/c/Users/Administrator/AppData/Roaming/tabpfn/tabpfn-v2-classifier-finetuned-zk73skhh.ckpt")
        if alt.exists():
            path = alt
    clf = TabPFNClassifier(
        model_path=str(path) if path.exists() else "auto",
        device="cpu",
        ignore_pretraining_limits=True,
    )
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        clf.fit(np.asarray(Xtr, dtype=float), np.asarray(ytr, dtype=int))
    return clf


def _fit_tree(model: str, Xtr, ytr):
    if model == "RF":
        from sklearn.ensemble import RandomForestClassifier

        clf = RandomForestClassifier(
            n_estimators=500, random_state=42, min_samples_leaf=2, n_jobs=1
        )
    elif model == "XGBoost":
        from xgboost import XGBClassifier

        clf = XGBClassifier(
            n_estimators=200, max_depth=3, learning_rate=0.05,
            eval_metric="logloss", random_state=42, n_jobs=1,
        )
    elif model == "LightGBM":
        from lightgbm import LGBMClassifier

        clf = LGBMClassifier(
            n_estimators=200, num_leaves=15, learning_rate=0.05,
            random_state=42, n_jobs=1, verbose=-1,
        )
    else:
        raise SystemExit(f"TreeSHAP not wired for {model}; use TabPFN kernel path")
    clf.fit(np.asarray(Xtr, dtype=float), np.asarray(ytr, dtype=int))
    return clf


def main() -> None:
    args = parse_args()
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    import shap
    from sklearn.inspection import permutation_importance

    _font.apply_times_rc(plt)

    d = pd.read_csv(args.data)
    feats = _read_features(Path(args.features))
    labels = [_font.display_label(f) for f in feats]
    tr = d[d[args.split_col] == "train"]
    va = d[d[args.split_col] == "val"]
    Xtr = tr[feats].astype(float)
    Xva = va[feats].astype(float)
    ytr = tr[args.event_col].astype(int).to_numpy()
    yva = va[args.event_col].astype(int).to_numpy()
    model = args.model.strip()

    out = Path(args.out_panels)
    if out.exists():
        import shutil

        shutil.rmtree(out)
    out.mkdir(parents=True, exist_ok=True)

    if model in TREE_MODELS and model in {"RF", "XGBoost", "LightGBM"}:
        clf = _fit_tree(model, Xtr, ytr)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            explainer = shap.TreeExplainer(clf)
            sv = explainer.shap_values(Xva)
        if isinstance(sv, list):
            shap_pos = np.asarray(sv[1])
            base = float(explainer.expected_value[1])
        else:
            shap_pos = np.asarray(sv)
            if shap_pos.ndim == 3:
                shap_pos = shap_pos[:, :, 1]
            ev = explainer.expected_value
            base = float(ev[1] if isinstance(ev, (list, np.ndarray)) else ev)
        mean_abs = np.abs(shap_pos).mean(axis=0)
        order = np.argsort(mean_abs)
        a_vals, a_xlab, a_title = mean_abs, "mean(|SHAP value|)", f"A  SHAP importance – {model}"
    else:
        if model not in {"TabPFN", "TabPFNv2"}:
            raise SystemExit(
                f"Primary model {model} needs a wired explainer "
                "(TabPFN ExactExplainer or tree TreeSHAP)."
            )
        clf = _fit_tabpfn(Xtr.to_numpy(), ytr, args.tabpfn_ckpt)

        def predict_proba_pos(X):
            pr = clf.predict_proba(np.asarray(X, dtype=float))
            return pr[:, 1]

        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            pi = permutation_importance(
                clf,
                Xva.to_numpy(),
                yva,
                n_repeats=30,
                random_state=42,
                scoring="roc_auc",
                n_jobs=1,
            )
        mean_abs = pi.importances_mean
        order = np.argsort(mean_abs)
        a_vals, a_xlab, a_title = (
            mean_abs,
            "Permutation importance (\u0394AUC)",
            f"A  Permutation importance – {model}",
        )
        bg = shap.sample(Xtr.to_numpy(), min(40, len(Xtr)), random_state=42)
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            explainer = shap.Explainer(predict_proba_pos, bg)
            sv = explainer(Xva.to_numpy())
        shap_pos = np.asarray(sv.values)
        if shap_pos.ndim == 3:
            shap_pos = shap_pos[:, :, 1] if shap_pos.shape[-1] == 2 else shap_pos[:, :, 0]
        base = (
            float(np.mean(sv.base_values))
            if hasattr(sv, "base_values")
            else float(np.mean(predict_proba_pos(bg)))
        )

    fig, ax = plt.subplots(figsize=(6.8, 4.6))
    ax.barh([labels[i] for i in order], a_vals[order], color="#E6550D")
    ax.set_xlabel(a_xlab)
    ax.set_title(a_title)
    ax.spines["top"].set_visible(False)
    ax.spines["right"].set_visible(False)
    fig.tight_layout()
    _font.force_times(fig, plt)
    fig.savefig(out / "A.pdf")
    plt.close(fig)

    _font.apply_times_rc(plt)
    fig = plt.figure(figsize=(6.8, 4.6))
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        shap.summary_plot(
            shap_pos,
            Xva.to_numpy(),
            feature_names=labels,
            show=False,
            color_bar=True,
            max_display=len(feats),
            plot_size=(6.8, 4.6),
        )
    fig = plt.gcf()
    plt.title(f"B  SHAP bee swarm – {model}")
    plt.tight_layout()
    _font.force_times(fig, plt)
    fig.savefig(out / "B.pdf", bbox_inches="tight")
    plt.close("all")

    _font.apply_times_rc(plt)
    pos_idx = np.where(yva == 1)[0]
    row_i = int(pos_idx[min(3, len(pos_idx) - 1)]) if len(pos_idx) else 0
    exp_row = shap.Explanation(
        values=shap_pos[row_i],
        base_values=base,
        data=Xva.iloc[row_i].to_numpy(),
        feature_names=labels,
    )
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        shap.plots.waterfall(exp_row, max_display=len(feats), show=False)
    fig = plt.gcf()
    plt.title(f"C  SHAP waterfall, validation row {row_i} – {model} (y={int(yva[row_i])})")
    _font.force_times(fig, plt)
    _font.force_times(fig, plt)
    fig.savefig(out / "C.pdf", bbox_inches="tight")
    plt.close("all")

    _font.apply_times_rc(plt)
    top4 = list(reversed(np.argsort(np.abs(shap_pos).mean(0))))[:4]
    fig, axes = plt.subplots(2, 2, figsize=(6.8, 5.0))
    for k, fi in enumerate(top4):
        ax = axes[k // 2, k % 2]
        ax.scatter(
            Xva.iloc[:, fi].to_numpy(),
            shap_pos[:, fi],
            s=16,
            c="#3182BD",
            alpha=0.8,
            edgecolors="none",
        )
        ax.axhline(0, color="0.6", lw=0.7)
        ax.set_xlabel(labels[fi])
        ax.set_ylabel("SHAP")
        ax.spines["top"].set_visible(False)
        ax.spines["right"].set_visible(False)
    fig.suptitle(f"D  SHAP dependence – {model}", y=1.01, fontsize=12)
    fig.tight_layout()
    _font.force_times(fig, plt)
    fig.savefig(out / "D.pdf", bbox_inches="tight")
    plt.close(fig)

    (out / "READY.txt").write_text(
        f"model={model}\nlabels={','.join(labels)}\nn_val={len(yva)}\n",
        encoding="utf-8",
    )
    print("panels ready in", out)


if __name__ == "__main__":
    main()
