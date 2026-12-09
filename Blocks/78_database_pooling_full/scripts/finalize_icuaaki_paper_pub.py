#!/usr/bin/env python3
"""Finalize ICUAKI 4DB pack into summary_results (cirrhosis layout + extras).

Base (aligned with 50_Cirrhosis/summary_results):
  Table 1–4, Table S1–S2, Figure 1–2, Methods_*

Extras (appended after base numbering):
  Table S3  DeLong / bootstrap CI + Pooling vs MIMIC-IV DeLong p
  Table S4  Stronger baseline (Age+Sex logistic) vs TPC B/D
  Table S5  Clinical risk strata / deployment thresholds
  Table S6  CSA-AKI frozen-weight domain-shift (optional append)
  Table S7  CSA-AKI eICU DeLong pooling vs MIMIC-IV
  Figure 3   Calibration (B vs D on eICU / HiRID)
  Figure 4   Decision curves (B vs D)
  Figure 5   Risk-strata mortality
  Figure S1  CSA-AKI ROC (with S6)

Env:
  ICUAKI_ROOT, ICUAKI_PUB_OUT, ICUAKI_N_BOOT (default 2000; match CI pack)
"""
from __future__ import annotations

import importlib.util
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib.patches import FancyBboxPatch
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, Side
from openpyxl.utils import get_column_letter
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import (
    average_precision_score,
    brier_score_loss,
    roc_auc_score,
    roc_curve,
)

ROOT = Path(
    os.environ.get(
        "ICUAKI_ROOT",
        "/mnt/sda/BlendedICU/data/icuaaki_4db_20261106",
    )
)
MAIN_OUT = Path(
    os.environ.get("ICUAKI_MAIN_OUT", str(ROOT / "Output_database_pooling"))
)
EXTRA = Path(os.environ.get("ICUAKI_EXTRA_OUT", str(ROOT / "Output_paper_extras")))
PUB = Path(
    os.environ.get(
        "ICUAKI_PUB_OUT",
        str(ROOT / "summary_results"),
    )
)
BLENDED = ROOT / os.environ.get(
    "LIVER_BLENDED_SUBDIR",
    os.environ.get("ICUAKI_BLENDED_SUBDIR", "blendedlos_icuaaki"),
).strip()
N_BOOT = int(os.environ.get("ICUAKI_N_BOOT", "2000"))
ENGINE_SCRIPTS = Path(__file__).resolve().parent

ARM = {
    "Amsterdam only": ("liver_expA_amsterdam_solo", "amsterdam_100/"),
    "MIMIC-IV only": ("liver_expB_mimic_solo", "mimic4_100/"),
    "Transfer": ("liver_expC_mimic2amsterdam_transfer", "amsterdam_100_retrain"),
    "Pooling": ("liver_expD_pooled_mimic_amsterdam", "amsterdam_mimic4_100/"),
}
DB_LAB = {
    "amsterdam": "AmsterdamUMC",
    "mimic4": "MIMIC-IV",
    "eicu": "eICU",
    "hirid": "HiRID",
}
DB_ORDER = ["amsterdam", "mimic4", "eicu", "hirid"]
INK = "#1b2430"
MUTED = "#3d4a5c"
EDGE = "#243040"
DB_FACE = {
    "AmsterdamUMC": "#d7e6f5",
    "MIMIC-IV": "#f6dfd4",
    "eICU": "#dceee4",
    "HiRID": "#efe6c9",
}

plt.rcParams.update(
    {
        "font.family": "serif",
        "font.serif": [
            "Times New Roman",
            "Times",
            "Nimbus Roman",
            "Liberation Serif",
            "DejaVu Serif",
        ],
        "font.size": 9,
        "axes.labelsize": 10,
        "axes.titlesize": 11,
        "axes.linewidth": 0.8,
        "legend.fontsize": 9,
        "pdf.fonttype": 42,
        "ps.fonttype": 42,
    }
)


def _disp(s: str) -> str:
    return re.sub(r"_+", " ", str(s)).strip()


# Publication digit policy (engine): dbpool_pub_digits.py
sys.path.insert(0, str(Path(__file__).resolve().parent))
try:
    from dbpool_pub_digits import (  # type: ignore
        DIGITS as DBPOOL_DIGITS,
        fmt_ci as _fmt_ci_en,
        fmt_est as _fmt_est,
        fmt_n as _fmt_n,
        fmt_p as _fmt_p,
        scrub_display_underscore,
    )
except Exception:  # pragma: no cover
    DBPOOL_DIGITS = {"auroc_supp": 3, "mape_supp": 2, "auroc_table3": 2}

    def _fmt_n(n):
        try:
            return f"{int(n):,}"
        except Exception:
            return "–"

    def _fmt_est(x, digits=3):
        if x is None or (isinstance(x, float) and not np.isfinite(x)):
            return "–"
        return f"{float(x):.{digits}f}"

    def _fmt_ci_en(est, lo, hi, digits=3, sep="–"):
        if est is None or (isinstance(est, float) and not np.isfinite(est)):
            return "–"
        if lo is None or hi is None or not (np.isfinite(lo) and np.isfinite(hi)):
            return _fmt_est(est, digits)
        return f"{float(est):.{digits}f} [{float(lo):.{digits}f}{sep}{float(hi):.{digits}f}]"

    def _fmt_p(p):
        if p is None or (isinstance(p, float) and not np.isfinite(p)):
            return "–"
        p = float(p)
        if p < 0.001:
            return "<0.001"
        if p > 0.999:
            return ">0.999"
        return f"{p:.3f}"

    def scrub_display_underscore(text: str) -> str:
        return str(text).replace("_", " ") if text else text


def _fmt_ci(est, lo, hi, digits=3) -> str:
    """S3-style CI with comma (legacy cells); prefer en-dash via _fmt_ci_en for new tables."""
    return _fmt_ci_en(est, lo, hi, digits=digits, sep=", ")


def _xlsx_cell_value(val):
    if val is None or (isinstance(val, float) and not np.isfinite(val)):
        return "–"
    if isinstance(val, (np.floating,)):
        return float(val)
    if isinstance(val, (np.integer,)):
        return int(val)
    return val


def _save_table(df: pd.DataFrame, path: Path, *, title: str, footnote: str | None = None):
    path.parent.mkdir(parents=True, exist_ok=True)
    title = scrub_display_underscore(_disp(title))
    if footnote:
        footnote = scrub_display_underscore(_disp(footnote))
    out = df.copy()
    out.columns = [scrub_display_underscore(_disp(c)) for c in out.columns]
    for c in out.columns:
        if out[c].dtype == object:
            out[c] = out[c].map(
                lambda v: scrub_display_underscore(_disp(v))
                if isinstance(v, str)
                else _xlsx_cell_value(v)
            )
    xlsx_p = Path(str(path) + ".xlsx")
    wb = Workbook()
    ws = wb.active
    ws.title = "Table"
    ws.sheet_view.showGridLines = False
    nc = max(1, len(out.columns))
    thick = Side(style="medium", color="000000")
    thin = Side(style="thin", color="000000")
    font_title = Font(name="Times New Roman", bold=True, size=12)
    font_h = Font(name="Times New Roman", bold=True, size=12)
    font_b = Font(name="Times New Roman", size=12)
    font_fn = Font(name="Times New Roman", size=10)
    align_c = Alignment(horizontal="center", vertical="center", wrap_text=True)
    align_l = Alignment(horizontal="left", vertical="center", wrap_text=True)
    r0 = 1
    if title:
        cell = ws.cell(1, 1, title)
        cell.font = font_title
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        if nc > 1:
            ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=nc)
        r0 = 2
    for j, col in enumerate(out.columns, 1):
        cell = ws.cell(r0, j, col)
        cell.font = font_h
        cell.alignment = align_c
        cell.border = Border(top=thick, bottom=thin)
    n = len(out)
    for i, row in enumerate(out.itertuples(index=False), r0 + 1):
        last = i == r0 + n
        vals = [_xlsx_cell_value(v) for v in row]
        is_section = len(vals) >= 2 and any(str(vals[0]).strip()) and all(
            (v is None or str(v).strip() in ("", "–", "-")) for v in vals[1:]
        )
        n_lines = 1
        for j, val in enumerate(vals, 1):
            cell = ws.cell(i, j, val)
            cell.font = (
                Font(name="Times New Roman", bold=True, size=12) if is_section else font_b
            )
            cell.alignment = align_l if j == 1 else align_c
            if isinstance(val, str) and "\n" in val:
                n_lines = max(n_lines, val.count("\n") + 1)
            if last:
                cell.border = Border(bottom=thick)
        if n_lines > 1:
            ws.row_dimensions[i].height = max(36, 14 * n_lines + (18 if last else 8))
    if footnote:
        fr = r0 + n + 2
        cell = ws.cell(fr, 1, footnote)
        cell.font = font_fn
        cell.alignment = align_l
        if nc > 1:
            ws.merge_cells(start_row=fr, start_column=1, end_row=fr, end_column=nc)
        cell.border = Border(top=thin)
    for j in range(1, nc + 1):
        header = str(out.columns[j - 1]) if j <= len(out.columns) else ""
        ws.column_dimensions[get_column_letter(j)].width = min(40, max(14, len(header) + 2))
    wb.save(xlsx_p)


def _png_save_dpi(dpi: int = 600):
    ppm = int(int(dpi) / 0.0254) + 1
    d = ppm * 0.0254
    return (d, d)


def _write_fig(fig, out_root: Path, name: str):
    from PIL import Image

    for kind, ext in (("pdf", "pdf"), ("png", "png"), ("tiff", "tiff")):
        d = out_root / "Figures" / kind
        d.mkdir(parents=True, exist_ok=True)
        target = d / f"{name}.{ext}"
        if ext == "pdf":
            fig.savefig(target, bbox_inches="tight")
        else:
            fig.savefig(target, dpi=600, bbox_inches="tight")
            if ext == "png":
                with Image.open(target) as im:
                    rgba = im.convert("RGBA")
                    rgba.save(target, format="PNG", dpi=_png_save_dpi(600))
    plt.close(fig)


def _load_ci_mod():
    p = ENGINE_SCRIPTS / "eval_liver_paper_ci.py"
    spec = importlib.util.spec_from_file_location("eval_liver_paper_ci", p)
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    return mod


def _pick_metrics(unit_dir: Path, prefer: str | None) -> Path | None:
    cands = list(unit_dir.glob("results/**/metrics_multitask.csv"))
    if prefer:
        pref = [c for c in cands if prefer in str(c)]
        if pref:
            cands = pref
    if not cands:
        return None
    return sorted(cands, key=lambda p: p.stat().st_mtime, reverse=True)[0]


def _last_test(mpath: Path) -> dict:
    df = pd.read_csv(mpath)
    te = df[df["set"].astype(str).str.lower() == "test"].copy()
    te = te[te["epoch"] == te["epoch"].max()]
    out = {"n_train": int(df["n_train"].iloc[0])}
    for _, r in te.iterrows():
        task = str(r["task"]).lower()
        db = str(r["source_dataset"])
        if "mort" in task:
            out.setdefault(db, {})["auc"] = (
                float(r["auc"]) if pd.notna(r.get("auc")) else float("nan")
            )
        if "los" in task:
            out.setdefault(db, {})["mape"] = (
                float(r["mape"]) if pd.notna(r.get("mape")) else float("nan")
            )
    return out


def _auprc_from_preds(unit_dir: Path, prefer: str, db: str) -> float:
    cands = list(unit_dir.glob("results/**/test_predictions_mort.csv"))
    pref = [c for c in cands if prefer in str(c)] or cands
    if not pref:
        return float("nan")
    mort = pd.read_csv(sorted(pref, key=lambda p: p.stat().st_mtime, reverse=True)[0])
    g = mort[mort["eval_on"] == db]
    if g.empty or g["label"].nunique() < 2:
        return float("nan")
    stay = g.groupby("patientids").agg(y=("label", "max"), p=("pred_mort", "mean"))
    return float(average_precision_score(stay["y"], stay["p"]))


def mcomposite(auc, mape, auc0, mape0) -> float:
    if not all(np.isfinite([auc, mape, auc0, mape0])) or auc0 >= 1 or mape0 == 0:
        return float("nan")
    return float(0.5 * ((mape / mape0) + ((1 - auc) / (1 - auc0))))


def collect_main() -> dict:
    store = {}
    for arm, (unit, prefer) in ARM.items():
        mpath = _pick_metrics(MAIN_OUT / unit, prefer)
        if mpath is None:
            continue
        store[arm] = _last_test(mpath)
        store[arm]["auprc"] = {}
        for db in DB_ORDER:
            store[arm]["auprc"][db] = _auprc_from_preds(MAIN_OUT / unit, prefer, db)
    return store


def ensure_ci(ci_mod) -> tuple[pd.DataFrame, pd.DataFrame]:
    out = EXTRA / "ci_main_four_arms"
    out.mkdir(parents=True, exist_ok=True)
    ci_csv = out / "Table_CI_DeLong_bootstrap10k.csv"
    pw_csv = out / "Table_DeLong_Pooling_vs_MIMIC.csv"
    if ci_csv.exists() and pw_csv.exists():
        print("[ci] reuse", ci_csv, flush=True)
        return pd.read_csv(ci_csv), pd.read_csv(pw_csv)
    units = ",".join(u for u, _ in ARM.values())
    cmd = [
        sys.executable,
        str(ENGINE_SCRIPTS / "eval_liver_paper_ci.py"),
        "--root",
        str(MAIN_OUT),
        "--units",
        units,
        "--dbs",
        "amsterdam,mimic4,eicu,hirid",
        "--n-boot",
        str(N_BOOT),
        "--out",
        str(out),
    ]
    print("[ci] running", " ".join(cmd), flush=True)
    subprocess.run(cmd, check=True)
    return pd.read_csv(ci_csv), pd.read_csv(pw_csv) if pw_csv.exists() else pd.DataFrame()


def _ci_lookup(ci: pd.DataFrame, unit: str, db: str) -> dict:
    hit = ci[(ci["unit"] == unit) & (ci["eval_on"] == db)]
    if hit.empty:
        return {}
    return hit.iloc[0].to_dict()


def table1_labels() -> pd.DataFrame:
    """Fast Table 1 from labels (demographics + mortality + LoS); no TS scan."""
    lab = pd.read_parquet(BLENDED / "preprocessed_labels.parquet")
    rows = []
    metrics = [
        ("N stays", "n"),
        ("Age, years", "age"),
        ("Male, n (%)", "male"),
        ("ICU mortality, n (%)", "mort"),
        ("ICU length of stay, days", "los"),
    ]
    for label, key in metrics:
        row = {"Characteristic": label}
        for db in DB_ORDER:
            g = lab[lab["source_dataset"] == db]
            n = len(g)
            if key == "n":
                row[DB_LAB[db]] = _fmt_n(n)
            elif key == "age":
                x = pd.to_numeric(g["age"], errors="coerce").dropna()
                row[DB_LAB[db]] = (
                    f"{x.mean():.1f} [{x.std():.1f}]" if len(x) else "–"
                )
            elif key == "male":
                sex = pd.to_numeric(g["sex"], errors="coerce")
                # BlendedICU: often 1=male
                n_m = int((sex == 1).sum())
                row[DB_LAB[db]] = f"{n_m:,} ({100.0 * n_m / n:.1f}%)" if n else "–"
            elif key == "mort":
                y = pd.to_numeric(g["mortality"], errors="coerce").fillna(0).astype(int)
                n_d = int(y.sum())
                row[DB_LAB[db]] = f"{n_d:,} ({100.0 * n_d / n:.1f}%)" if n else "–"
            else:
                x = pd.to_numeric(g["lengthofstay"], errors="coerce").dropna()
                row[DB_LAB[db]] = (
                    f"{x.mean():.1f} [{x.std():.1f}]" if len(x) else "–"
                )
        rows.append(row)
    # unit type top categories
    rows.append({"Characteristic": "ICU unit type", **{DB_LAB[d]: "" for d in DB_ORDER}})
    units = sorted(set(lab["unit_type"].dropna().astype(str)))[:8]
    for u in units:
        row = {"Characteristic": f"   {u}"}
        for db in DB_ORDER:
            g = lab[lab["source_dataset"] == db]
            n = len(g)
            k = int((g["unit_type"].astype(str) == u).sum())
            row[DB_LAB[db]] = f"{k:,} ({100.0 * k / n:.1f}%)" if n else "–"
        rows.append(row)
    return pd.DataFrame(rows)


def table2_from_ab(ci_mod, ci: pd.DataFrame) -> pd.DataFrame:
    """Internal vs external for Amsterdam-alone and MIMIC-IV-alone (no 4-solo benchmark)."""
    col_task = "Task and training dataset"
    col_int = "Internal validation"
    col_ext = "External validation"
    col_var = "Variation between internal and external validation"
    rows = []
    rows.append({col_task: "Mortality prediction, AUROC [CI 95%]", col_int: "", col_ext: "", col_var: ""})
    for arm_name, train_db in (("Amsterdam only", "amsterdam"), ("MIMIC-IV only", "mimic4")):
        unit, prefer = ARM[arm_name]
        mort_p = ci_mod._pick_run(MAIN_OUT / unit, prefer)
        if mort_p is None:
            continue
        mort = pd.read_csv(mort_p)
        stay, _ = ci_mod._stay_frame(mort, None)
        st_int = stay[stay["eval_on"] == train_db]
        st_ext = stay[stay["eval_on"].isin(["eicu", "hirid"])]
        auc_i, lo_i, hi_i = ci_mod.delong_auc_ci(
            st_int["y_mort"].to_numpy(), st_int["pred_mort"].to_numpy()
        )
        auc_e, lo_e, hi_e = ci_mod.delong_auc_ci(
            st_ext["y_mort"].to_numpy(), st_ext["pred_mort"].to_numpy()
        )
        rel = (auc_e - auc_i) / auc_i * 100 if auc_i and np.isfinite(auc_i) else float("nan")
        rows.append(
            {
                col_task: DB_LAB[train_db],
                col_int: _fmt_ci(auc_i, lo_i, hi_i, 3),
                col_ext: _fmt_ci(auc_e, lo_e, hi_e, 3),
                col_var: f"{rel:+.1f}%" if np.isfinite(rel) else "–",
            }
        )
    # also AUPRC
    rows.append({col_task: "Mortality prediction, AUPRC [CI 95%]", col_int: "", col_ext: "", col_var: ""})
    for arm_name, train_db in (("Amsterdam only", "amsterdam"), ("MIMIC-IV only", "mimic4")):
        unit, prefer = ARM[arm_name]
        mort_p = ci_mod._pick_run(MAIN_OUT / unit, prefer)
        if mort_p is None:
            continue
        mort = pd.read_csv(mort_p)
        stay, _ = ci_mod._stay_frame(mort, None)
        st_int = stay[stay["eval_on"] == train_db]
        st_ext = stay[stay["eval_on"].isin(["eicu", "hirid"])]
        a_i = float(average_precision_score(st_int["y_mort"], st_int["pred_mort"]))
        a_e = float(average_precision_score(st_ext["y_mort"], st_ext["pred_mort"]))
        lo_i, hi_i = ci_mod._boot_ci_auprc(st_int, n_boot=min(N_BOOT, 2000), seed=42)
        lo_e, hi_e = ci_mod._boot_ci_auprc(st_ext, n_boot=min(N_BOOT, 2000), seed=42)
        rel = (a_e - a_i) / a_i * 100 if a_i else float("nan")
        rows.append(
            {
                col_task: DB_LAB[train_db],
                col_int: _fmt_ci(a_i, lo_i, hi_i, 3),
                col_ext: _fmt_ci(a_e, lo_e, hi_e, 3),
                col_var: f"{rel:+.1f}%" if np.isfinite(rel) else "–",
            }
        )
    return pd.DataFrame(rows, columns=[col_task, col_int, col_ext, col_var])


def table3_wide(store: dict, ci: pd.DataFrame) -> pd.DataFrame:
    arms = ["Amsterdam only", "MIMIC-IV only", "Transfer", "Pooling"]
    col0 = "Evaluation set and metric [CI 95%]"

    def col_header(arm):
        n = store.get(arm, {}).get("n_train")
        ns = _fmt_n(n)
        if arm == "Amsterdam only":
            return f"Training on AmsterdamUMC\nN = {ns}"
        if arm == "MIMIC-IV only":
            return f"Training on MIMIC-IV\nN = {ns}"
        if arm == "Transfer":
            return f"Training by Transfer Learning¹\nN = {ns}"
        return f"Training by Data Pooling²\nN = {ns}"

    col_map = {a: col_header(a) for a in arms}
    base_h = _ci_lookup(ci, ARM["Amsterdam only"][0], "amsterdam")
    base_auc = float(base_h.get("auroc_stay", float("nan"))) if base_h else float("nan")
    base_mape = float(base_h.get("mape_stay_mean", float("nan"))) if base_h else float("nan")
    if not np.isfinite(base_auc):
        base_auc = store.get("Amsterdam only", {}).get("amsterdam", {}).get("auc", float("nan"))
        base_mape = store.get("Amsterdam only", {}).get("amsterdam", {}).get("mape", float("nan"))

    def met(unit, db):
        h = _ci_lookup(ci, unit, db)
        out = {
            "auc": float(h.get("auroc_stay", np.nan)) if h else np.nan,
            "auc_lo": float(h.get("auroc_stay_lo_delong", np.nan)) if h else np.nan,
            "auc_hi": float(h.get("auroc_stay_hi_delong", np.nan)) if h else np.nan,
            "mape": float(h.get("mape_stay_mean", np.nan)) if h else np.nan,
            "mape_lo": float(h.get("mape_lo_boot10k", np.nan)) if h else np.nan,
            "mape_hi": float(h.get("mape_hi_boot10k", np.nan)) if h else np.nan,
        }
        out["mcomp"] = mcomposite(out["auc"], out["mape"], base_auc, base_mape)
        return out

    def gen(unit):
        parts = [met(unit, db) for db in ("eicu", "hirid")]
        out = {k: float("nan") for k in ("auc", "auc_lo", "auc_hi", "mape", "mape_lo", "mape_hi", "mcomp")}
        for key in ("auc", "auc_lo", "auc_hi", "mape", "mape_lo", "mape_hi"):
            vals = [p[key] for p in parts if np.isfinite(p[key])]
            if vals:
                out[key] = float(np.mean(vals))
        out["mcomp"] = mcomposite(out["auc"], out["mape"], base_auc, base_mape)
        return out

    rows = []
    for sect, key, is_gen in (
        ("Specialization on AmsterdamUMC", "amsterdam", False),
        ("Specialization on MIMIC-IV", "mimic4", False),
        ("Generalization", "gen", True),
    ):
        rows.append({col0: sect, **{col_map[a]: "" for a in arms}})
        for mlab, mkey, digits in (
            ("Mortality, AUROC", "auc", 3),
            ("RLoS, MAPE", "mape", 2),
            ("Mcomposite", "mcomp", 2),
        ):
            row = {col0: mlab}
            for arm in arms:
                if arm == "Transfer" and key != "amsterdam":
                    row[col_map[arm]] = "–"
                    continue
                unit = ARM[arm][0]
                m = gen(unit) if is_gen else met(unit, key)
                if mkey == "mcomp":
                    row[col_map[arm]] = _fmt_est(m["mcomp"], digits) if np.isfinite(m["mcomp"]) else "–"
                elif mkey == "auc":
                    row[col_map[arm]] = (
                        _fmt_ci(m["auc"], m["auc_lo"], m["auc_hi"], digits)
                        if np.isfinite(m["auc"])
                        else "–"
                    )
                else:
                    row[col_map[arm]] = (
                        _fmt_ci(m["mape"], m["mape_lo"], m["mape_hi"], digits)
                        if np.isfinite(m["mape"])
                        else "–"
                    )
            rows.append(row)
    return pd.DataFrame(rows, columns=[col0] + [col_map[a] for a in arms])


def table4_literature(store: dict | None = None, ci: pd.DataFrame | None = None) -> pd.DataFrame:
    """Table 4: key-studies matrix (Crit Care layout) with AKI-focused comparators.

    Columns match the published multi-DB ICU comparison table. Prior rows are
    ICU-AKI / AKI-endpoint studies with cross-database validation; last row is
    the present pack with Yes + detail lines (newline), same structure as the
    published "This study" row.
    """
    cols = [
        "Study (year)",
        "Databases",
        "Endpoints",
        "External validation",
        "Transfer learning",
        "Temporal validation",
        "Performance cost quantified",
        "Composite metric",
        "Training sample size impact assessed",
    ]
    # Newlines = multi-line cells (paper last-row style); Excel wrap_text shows them.
    rows = [
        {
            "Study (year)": "Vagliano et al.\n2022",
            "Databases": "MIMIC, eICU",
            "Endpoints": "AKI",
            "External validation": "Yes\nMIMIC→eICU",
            "Transfer learning": "No",
            "Temporal validation": "No",
            "Performance cost quantified": "Indirectly\n(transportability)",
            "Composite metric": "No",
            "Training sample size impact assessed": "No",
        },
        {
            "Study (year)": "Alfieri et al.\n2023",
            "Databases": "MIMIC-III, Amsterdam,\neICU, MargheritaTre",
            "Endpoints": "AKI\n(stage 2/3)",
            "External validation": "Yes\nmulti-national",
            "Transfer learning": "No",
            "Temporal validation": "No",
            "Performance cost quantified": "Indirectly",
            "Composite metric": "No",
            "Training sample size impact assessed": "No",
        },
        {
            "Study (year)": "Rockenschaub et al.\n2024",
            "Databases": "MIMIC-IV, eICU,\nHiRID, Amsterdam",
            "Endpoints": "Mortality,\nAKI, sepsis",
            "External validation": "Yes",
            "Transfer learning": "No",
            "Temporal validation": "No",
            "Performance cost quantified": "Indirectly",
            "Composite metric": "No",
            "Training sample size impact assessed": "Partial\n(center)",
        },
        {
            "Study (year)": "van de Water et al.\n2024",
            "Databases": "MIMIC-IV, eICU,\nHiRID, Amsterdam",
            "Endpoints": "Mortality, LOS,\nsepsis, AKI",
            "External validation": "Yes",
            "Transfer learning": "Yes",
            "Temporal validation": "No",
            "Performance cost quantified": "Indirectly",
            "Composite metric": "No",
            "Training sample size impact assessed": "No",
        },
        {
            "Study (year)": "Zappalà et al.\n2024",
            "Databases": "MIMIC-III, Amsterdam,\neICU, MargheritaTre",
            "Endpoints": "Persistent AKI\nstage 3",
            "External validation": "Yes\nmulti-national",
            "Transfer learning": "No",
            "Temporal validation": "No",
            "Performance cost quantified": "Indirectly",
            "Composite metric": "No",
            "Training sample size impact assessed": "No",
        },
        {
            "Study (year)": "Hourani et al.\n2026",
            "Databases": "MIMIC-IV, eICU",
            "Endpoints": "AKI\n(KDIGO 1–3)",
            "External validation": "Yes,\ngeographic",
            "Transfer learning": "No",
            "Temporal validation": "Yes",
            "Performance cost quantified": "Indirectly",
            "Composite metric": "No",
            "Training sample size impact assessed": "No",
        },
        {
            "Study (year)": "Present study\nThis study, 2026",
            "Databases": "MIMIC-IV, eICU,\nHiRID, Amsterdam\n(units-harmonized\nKDIGO ICU-AKI)",
            "Endpoints": "Mortality,\nRLoS",
            "External validation": "Yes\nAll 4 DBs",
            "Transfer learning": "Yes\n+ data pooling",
            "Temporal validation": "No",
            "Performance cost quantified": "Yes, Primary metric\nAUROC, AUPRC &\nMAPE gap quantified",
            "Composite metric": "Yes\nGeneralization–\nSpecialization\ntrade-off",
            "Training sample size impact assessed": "Yes,\nMIMIC size sweep\n(Figure 2)",
        },
    ]
    return pd.DataFrame(rows, columns=cols)


def table_s1_scaling() -> pd.DataFrame:
    q = list((MAIN_OUT / "liver_expD_pooled_mimic_amsterdam").rglob("train_q5q95.json"))
    if not q:
        return pd.DataFrame()
    payload = json.loads(q[0].read_text())
    clip = payload.get("clip", [-4, 4])
    clip_s = f"{clip[0]} to {clip[1]}" if isinstance(clip, (list, tuple)) else str(clip)
    rows = []
    for block, prefix in (("q5", "Time series"), ("flat_q5", "Static")):
        for name, lo in payload.get(block, {}).items():
            hi_key = "q95" if block == "q5" else "flat_q95"
            rows.append(
                {
                    "Variable": _disp(name),
                    "Block": prefix,
                    "Train q5": lo,
                    "Train q95": payload.get(hi_key, {}).get(name),
                    "Clip after scale": clip_s,
                    "Fit sample": payload.get("n_sample"),
                }
            )
    return pd.DataFrame(rows)


def table_s2_architecture() -> pd.DataFrame:
    """No equal-n LSTM/Transformer run for ICUAKI — document TPC protocol instead."""
    return pd.DataFrame(
        [
            {
                "Item": "Architecture",
                "Specification": "Temporal Pointwise Convolution (TPC), multitask",
            },
            {
                "Item": "Tasks",
                "Specification": "Hourly ICU mortality + remaining ICU LoS (cap 10 days)",
            },
            {
                "Item": "Prediction start",
                "Specification": "From ICU hour 5 (time_before_pred)",
            },
            {
                "Item": "Split",
                "Specification": "Patient-level 70/15/15; seed 974; eICU/HiRID held out from training",
            },
            {
                "Item": "Feature exclusion",
                "Specification": "Creatinine and urine output dropped (AKI definition leakage)",
            },
            {
                "Item": "Equal-n LSTM/Transformer benchmark",
                "Specification": "Not run in this delivery (TPC-only four-strategy pack)",
            },
        ]
    )


def table_s3_ci(ci: pd.DataFrame, pw: pd.DataFrame) -> pd.DataFrame:
    rows = []
    name_map = {v[0]: k for k, v in ARM.items()}
    for _, r in ci.iterrows():
        rows.append(
            {
                "Training strategy": name_map.get(r["unit"], r["unit"]),
                "Evaluation database": DB_LAB.get(r["eval_on"], r["eval_on"]),
                "N stays": _fmt_n(r.get("n_stays")),
                "AUROC (DeLong 95% CI)": _fmt_ci_en(
                    r.get("auroc_stay"),
                    r.get("auroc_stay_lo_delong"),
                    r.get("auroc_stay_hi_delong"),
                    DBPOOL_DIGITS.get("auroc_supp", 3),
                ),
                "AUPRC (bootstrap 95% CI)": _fmt_ci_en(
                    r.get("auprc_stay"),
                    r.get("auprc_lo_boot10k"),
                    r.get("auprc_hi_boot10k"),
                    DBPOOL_DIGITS.get("auprc", 3),
                ),
                "MAPE (bootstrap 95% CI)": _fmt_ci_en(
                    r.get("mape_stay_mean"),
                    r.get("mape_lo_boot10k"),
                    r.get("mape_hi_boot10k"),
                    DBPOOL_DIGITS.get("mape_supp", 2),
                ),
            }
        )
    if len(pw):
        rows.append(
            {
                "Training strategy": "Statistical comparison",
                "Evaluation database": "",
                "N stays": "",
                "AUROC (DeLong 95% CI)": "",
                "AUPRC (bootstrap 95% CI)": "",
                "MAPE (bootstrap 95% CI)": "",
            }
        )
        for _, r in pw.iterrows():
            rows.append(
                {
                    "Training strategy": "Pooling vs MIMIC-IV alone",
                    "Evaluation database": DB_LAB.get(r["eval_on"], r["eval_on"]),
                    "N stays": _fmt_n(r.get("n_stays")),
                    "AUROC (DeLong 95% CI)": (
                        f"Pooling {_fmt_est(r.get('auroc_pooling'), 3)} vs "
                        f"MIMIC {_fmt_est(r.get('auroc_mimic_solo'), 3)}; "
                        f"DeLong P = {_fmt_p(r.get('delong_pvalue'))}"
                    ),
                    "AUPRC (bootstrap 95% CI)": "–",
                    "MAPE (bootstrap 95% CI)": "–",
                }
            )
    return pd.DataFrame(rows)


def _norm_stay_id(x) -> str:
    """Align BlendedICU label ids (db:raw) with prediction patientids (db-raw)."""
    s = str(x).strip()
    m = re.match(r"^([A-Za-z0-9_]+):(.+)$", s)
    if m:
        return f"{m.group(1)}-{m.group(2)}"
    return s


def _stay_preds(ci_mod, arm_key: str, db: str) -> pd.DataFrame:
    unit, prefer = ARM[arm_key]
    mort_p = ci_mod._pick_run(MAIN_OUT / unit, prefer)
    if mort_p is None:
        return pd.DataFrame()
    stay, _ = ci_mod._stay_frame(pd.read_csv(mort_p), None)
    out = stay[stay["eval_on"] == db].copy()
    if len(out):
        out["stay"] = out["stay"].map(_norm_stay_id)
    return out


def _labels_by_stay() -> pd.DataFrame:
    lab = pd.read_parquet(BLENDED / "preprocessed_labels.parquet")
    lab = lab.copy()
    # Index is usually already "db-id"; uniquepid may still be "db:id".
    idx = lab.index.astype(str)
    if float(idx.str.contains("-").mean()) >= 0.5:
        lab["stay"] = idx.map(_norm_stay_id)
    else:
        lab["stay"] = lab["uniquepid"].astype(str).map(_norm_stay_id)
    return lab


def table_s4_baseline(ci_mod) -> pd.DataFrame:
    """Age+Sex logistic fit on MIMIC-IV train stays; compare AUROC on eICU/HiRID vs TPC B/D."""
    lab = _labels_by_stay()
    mim = lab[lab["source_dataset"] == "mimic4"].copy()
    mim["age"] = pd.to_numeric(mim["age"], errors="coerce")
    mim["sex"] = pd.to_numeric(mim["sex"], errors="coerce")
    mim["y"] = pd.to_numeric(mim["mortality"], errors="coerce").fillna(0).astype(int)
    mim = mim.dropna(subset=["age", "sex"])
    rng = np.random.default_rng(974)
    idx = np.arange(len(mim))
    rng.shuffle(idx)
    n_tr = int(0.7 * len(idx))
    tr = mim.iloc[idx[:n_tr]]
    clf = LogisticRegression(max_iter=1000)
    clf.fit(tr[["age", "sex"]].to_numpy(), tr["y"].to_numpy())

    rows = []
    for db in ("eicu", "hirid"):
        ext = lab[lab["source_dataset"] == db].copy()
        ext["age"] = pd.to_numeric(ext["age"], errors="coerce")
        ext["sex"] = pd.to_numeric(ext["sex"], errors="coerce")
        ext["y"] = pd.to_numeric(ext["mortality"], errors="coerce").fillna(0).astype(int)
        ext = ext.dropna(subset=["age", "sex"])
        p_base = clf.predict_proba(ext[["age", "sex"]].to_numpy())[:, 1]
        auc_base = float(roc_auc_score(ext["y"], p_base))
        rows.append(
            {
                "Evaluation database": DB_LAB[db],
                "Model": "Age+Sex logistic (all labelled stays)",
                "N stays": _fmt_n(len(ext)),
                "AUROC": _fmt_est(auc_base, 3),
                "Δ vs Age+Sex": "–",
            }
        )

        st_b = _stay_preds(ci_mod, "MIMIC-IV only", db)
        st_d = _stay_preds(ci_mod, "Pooling", db)
        if st_b.empty or st_d.empty:
            print(f"[S4] WARN missing TPC preds for {db}", flush=True)
            continue
        # Fair block: Age+Sex Ref + both TPC arms on the intersection of B/D stays
        common = sorted(set(st_b["stay"]) & set(st_d["stay"]))
        if not common:
            print(f"[S4] WARN no shared stays after id-norm for {db}", flush=True)
            continue
        base_m = (
            ext[["stay", "age", "sex"]]
            .drop_duplicates("stay")
            .merge(pd.DataFrame({"stay": common}), on="stay", how="inner")
        )
        if base_m.empty:
            print(f"[S4] WARN label merge empty for {db}", flush=True)
            continue
        # attach outcomes/preds from B for Ref y (same labels on shared stays)
        y_join = st_b[["stay", "y_mort"]].drop_duplicates("stay")
        base_m = base_m.merge(y_join, on="stay", how="inner")
        if base_m.empty or base_m["y_mort"].nunique() < 2:
            print(f"[S4] WARN aligned y degenerate for {db}", flush=True)
            continue
        p_ref = clf.predict_proba(base_m[["age", "sex"]].to_numpy())[:, 1]
        auc_ref = float(roc_auc_score(base_m["y_mort"], p_ref))
        rows.append(
            {
                "Evaluation database": DB_LAB[db],
                "Model": "Age+Sex logistic (aligned stays)",
                "N stays": _fmt_n(len(base_m)),
                "AUROC": _fmt_est(auc_ref, 3),
                "Δ vs Age+Sex": "Ref",
            }
        )
        for arm, st in (("MIMIC-IV only", st_b), ("Pooling", st_d)):
            m = (
                st[["stay", "y_mort", "pred_mort"]]
                .drop_duplicates("stay")
                .merge(base_m[["stay"]], on="stay", how="inner")
            )
            if m.empty or m["y_mort"].nunique() < 2:
                continue
            auc_tpc = float(roc_auc_score(m["y_mort"], m["pred_mort"]))
            rows.append(
                {
                    "Evaluation database": DB_LAB[db],
                    "Model": f"TPC — {arm}",
                    "N stays": _fmt_n(len(m)),
                    "AUROC": _fmt_est(auc_tpc, 3),
                    "Δ vs Age+Sex": _fmt_est(auc_tpc - auc_ref, 3),
                }
            )
    return pd.DataFrame(rows)


def table_s5_risk_strata(ci_mod) -> pd.DataFrame:
    rows = []
    for db in ("eicu", "hirid"):
        st = _stay_preds(ci_mod, "Pooling", db)
        if st.empty or st["y_mort"].nunique() < 2:
            continue
        y = st["y_mort"].to_numpy()
        p = st["pred_mort"].to_numpy()
        # tertiles
        qs = np.quantile(p, [1 / 3, 2 / 3])
        bins = np.digitize(p, qs, right=True)
        for b, lab in enumerate(["Low", "Middle", "High"]):
            m = bins == b
            n = int(m.sum())
            ev = int(y[m].sum()) if n else 0
            rows.append(
                {
                    "Evaluation database": DB_LAB[db],
                    "Stratum (Pooling risk tertile)": lab,
                    "N stays": _fmt_n(n),
                    "Deaths, n (%)": f"{ev:,} ({100.0 * ev / n:.1f}%)" if n else "–",
                    "Mean predicted risk": _fmt_est(p[m].mean(), 3) if n else "–",
                }
            )
        # Youden threshold
        fpr, tpr, thr = roc_curve(y, p)
        j = tpr - fpr
        k = int(np.argmax(j))
        t_star = float(thr[k]) if k < len(thr) else 0.5
        pred = (p >= t_star).astype(int)
        tp = int(((pred == 1) & (y == 1)).sum())
        fp = int(((pred == 1) & (y == 0)).sum())
        tn = int(((pred == 0) & (y == 0)).sum())
        fn = int(((pred == 0) & (y == 1)).sum())
        sens = tp / (tp + fn) if (tp + fn) else float("nan")
        spec = tn / (tn + fp) if (tn + fp) else float("nan")
        ppv = tp / (tp + fp) if (tp + fp) else float("nan")
        npv = tn / (tn + fn) if (tn + fn) else float("nan")
        rows.append(
            {
                "Evaluation database": DB_LAB[db],
                "Stratum (Pooling risk tertile)": f"Youden threshold ≥ {t_star:.3f}",
                "N stays": _fmt_n(len(st)),
                "Deaths, n (%)": (
                    f"Sens {_fmt_est(sens, 3)}; Spec {_fmt_est(spec, 3)}; "
                    f"PPV {_fmt_est(ppv, 3)}; NPV {_fmt_est(npv, 3)}"
                ),
                "Mean predicted risk": _fmt_est(p.mean(), 3),
            }
        )
        for t_fix in (0.10, 0.20):
            pred = (p >= t_fix).astype(int)
            tp = int(((pred == 1) & (y == 1)).sum())
            fp = int(((pred == 1) & (y == 0)).sum())
            tn = int(((pred == 0) & (y == 0)).sum())
            fn = int(((pred == 0) & (y == 1)).sum())
            sens = tp / (tp + fn) if (tp + fn) else float("nan")
            spec = tn / (tn + fp) if (tn + fp) else float("nan")
            ppv = tp / (tp + fp) if (tp + fp) else float("nan")
            rows.append(
                {
                    "Evaluation database": DB_LAB[db],
                    "Stratum (Pooling risk tertile)": f"Fixed threshold ≥ {t_fix:.2f}",
                    "N stays": _fmt_n(int(pred.sum())),
                    "Deaths, n (%)": (
                        f"Sens {_fmt_est(sens, 3)}; Spec {_fmt_est(spec, 3)}; "
                        f"PPV {_fmt_est(ppv, 3)}"
                    ),
                    "Mean predicted risk": _fmt_est(p[pred == 1].mean(), 3) if pred.any() else "–",
                }
            )
    return pd.DataFrame(rows)


def make_fig1(out: Path, store: dict):
    fig, axes = plt.subplots(1, 2, figsize=(11.6, 7.0), gridspec_kw={"width_ratios": [1.05, 1.18]})
    ax = axes[0]
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 11.0)
    ax.axis("off")
    ax.text(0.12, 10.55, "A", fontsize=14, fontweight="bold", color=INK)
    ax.text(0.65, 10.55, "Study pipeline", fontsize=12, color=INK)

    def box(ax, x, y, w, h, title, subtitle, face):
        ax.add_patch(
            FancyBboxPatch(
                (x, y),
                w,
                h,
                boxstyle="round,pad=0.012,rounding_size=0.08",
                facecolor=face,
                edgecolor=EDGE,
                linewidth=0.75,
            )
        )
        ax.text(x + w / 2, y + h * 0.62, title, ha="center", va="center", fontsize=8.0, color=INK)
        ax.text(x + w / 2, y + h * 0.28, subtitle, ha="center", va="center", fontsize=6.3, color=MUTED)

    steps = [
        ("1  ICU-AKI cohort (KDIGO DN=1)", "Creatinine / urine output dropped from features", "#d7e6f5"),
        ("2  Four ICU databases", "AmsterdamUMC, MIMIC-IV, eICU, HiRID (units-harmonized)", "#dceee4"),
        ("3  Time zero t0 = ICU admission", "Predict from hour 5 through ICU discharge", "#efe6c9"),
        ("4  Preprocess + patient split", "Phys clip, MNAR ffill+mask, q5–q95; 70/15/15 seed 974", "#f6dfd4"),
        ("5  TPC multitask model", "Hourly ICU mortality + remaining ICU LoS (RLoS)", "#e8dff5"),
        ("6  Internal then external test", "AUROC / AUPRC / MAPE; four strategies in panel B", "#e6e4f4"),
        ("7  Clinical outputs", "Risk strata, calibration, decision curves (Figs 3–5)", "#f7f3ea"),
    ]
    box_w, box_h, x0, top, gap = 8.75, 0.86, 0.6, 8.25, 0.16
    for i, (title, sub, face) in enumerate(steps):
        y = top - i * (box_h + gap)
        box(ax, x0, y, box_w, box_h, title, sub, face)
        if i < len(steps) - 1:
            ax.annotate(
                "",
                xy=(x0 + box_w / 2, y - gap + 0.02),
                xytext=(x0 + box_w / 2, y),
                arrowprops=dict(arrowstyle="-|>", color=EDGE, lw=0.85, mutation_scale=9),
            )

    ax = axes[1]
    ax.set_xlim(0, 10)
    ax.set_ylim(0, 11.0)
    ax.axis("off")
    ax.text(0.12, 10.55, "B", fontsize=14, fontweight="bold", color=INK)
    ax.text(0.65, 10.55, "Four training strategies", fontsize=12, color=INK)

    def chip(ax, x, y, w, h, text, face):
        ax.add_patch(
            FancyBboxPatch(
                (x, y),
                w,
                h,
                boxstyle="round,pad=0.01,rounding_size=0.06",
                facecolor=face,
                edgecolor=EDGE,
                linewidth=0.6,
            )
        )
        ax.text(x + w / 2, y + h / 2, text, ha="center", va="center", fontsize=7.0, color=INK)

    rows = [
        (7.15, "1", "AmsterdamUMC alone", [("AmsterdamUMC", 1.1, 2.2)], store.get("Amsterdam only", {}).get("n_train")),
        (5.20, "2", "MIMIC-IV alone", [("MIMIC-IV", 1.1, 1.75)], store.get("MIMIC-IV only", {}).get("n_train")),
        (
            3.25,
            "3",
            "Transfer: MIMIC-IV → AmsterdamUMC",
            [("MIMIC-IV", 1.1, 1.75), ("AmsterdamUMC", 3.55, 2.2)],
            store.get("Transfer", {}).get("n_train"),
        ),
        (
            1.15,
            "4",
            "Pooling (single training run)",
            [("AmsterdamUMC", 1.1, 2.2), ("MIMIC-IV", 3.5, 1.75)],
            store.get("Pooling", {}).get("n_train"),
        ),
    ]
    for y, num, name, chips, ntr in rows:
        ax.add_patch(plt.Circle((0.45, y + 0.78), 0.28, facecolor=EDGE, edgecolor="none"))
        ax.text(0.45, y + 0.78, num, ha="center", va="center", fontsize=9, color="white", fontweight="bold")
        ax.text(0.95, y + 1.32, name, ha="left", va="center", fontsize=9.0, color=INK)
        for src, cx, cw in chips:
            chip(ax, cx, y + 0.48, cw, 0.42, src, DB_FACE[src])
        if num == "3":
            ax.annotate(
                "",
                xy=(3.48, y + 0.69),
                xytext=(2.95, y + 0.69),
                arrowprops=dict(arrowstyle="-|>", color=EDGE, lw=0.85, mutation_scale=8),
            )
        ax.text(9.75, y + 0.78, f"N = {_fmt_n(ntr)}", ha="right", va="center", fontsize=8.0, color=MUTED)
    fig.subplots_adjust(left=0.03, right=0.99, top=0.97, bottom=0.03, wspace=0.08)
    _write_fig(fig, out, "Figure 1. Study pipeline")


def make_fig2(out: Path, store: dict, ci: pd.DataFrame):
    """Generalization AUROC (eICU / HiRID) by strategy — replaces size-study Fig2."""
    arms = ["Amsterdam only", "MIMIC-IV only", "Transfer", "Pooling"]
    fig, axes = plt.subplots(1, 2, figsize=(10.5, 4.2))
    x = np.arange(len(arms))
    width = 0.35
    for ax, db, title in (
        (axes[0], "eicu", "eICU external AUROC"),
        (axes[1], "hirid", "HiRID external AUROC"),
    ):
        est, lo, hi = [], [], []
        for arm in arms:
            h = _ci_lookup(ci, ARM[arm][0], db)
            if not h and arm == "Transfer":
                # transfer may lack external — use store point if any
                v = store.get(arm, {}).get(db, {}).get("auc", np.nan)
                est.append(v)
                lo.append(v)
                hi.append(v)
                continue
            est.append(float(h.get("auroc_stay", np.nan)) if h else np.nan)
            lo.append(float(h.get("auroc_stay_lo_delong", np.nan)) if h else np.nan)
            hi.append(float(h.get("auroc_stay_hi_delong", np.nan)) if h else np.nan)
        est = np.array(est, dtype=float)
        yerr = np.vstack([est - np.array(lo), np.array(hi) - est])
        yerr = np.where(np.isfinite(yerr), yerr, 0.0)
        ax.bar(x, est, width=0.55, color=["#d7e6f5", "#f6dfd4", "#e8dff5", "#dceee4"], edgecolor=EDGE)
        ax.errorbar(x, est, yerr=yerr, fmt="none", ecolor=EDGE, capsize=3, lw=0.9)
        ax.set_ylim(0.5, 1.0)
        ax.set_xticks(x)
        ax.set_xticklabels(["Ams", "MIMIC", "Transfer", "Pooling"], rotation=0)
        ax.set_ylabel("AUROC")
        ax.set_title(title)
        ax.axhline(0.5, color="#bbbbbb", lw=0.6, ls="--")
    fig.tight_layout()
    _write_fig(fig, out, "Figure 2. External validation AUROC")


def make_fig3_calibration(out: Path, ci_mod):
    fig, axes = plt.subplots(1, 2, figsize=(9.5, 4.3))
    for ax, db in zip(axes, ("eicu", "hirid")):
        for arm, color in (("MIMIC-IV only", "#c47b5b"), ("Pooling", "#3d7a5a")):
            st = _stay_preds(ci_mod, arm, db)
            if st.empty:
                continue
            y = st["y_mort"].to_numpy()
            p = st["pred_mort"].to_numpy()
            # 10 equal-frequency bins
            qs = np.quantile(p, np.linspace(0, 1, 11))
            qs[0], qs[-1] = -np.inf, np.inf
            bins = pd.cut(p, bins=np.unique(qs), include_lowest=True)
            df = pd.DataFrame({"y": y, "p": p, "bin": bins}).dropna()
            g = df.groupby("bin", observed=True).agg(obs=("y", "mean"), pred=("p", "mean"), n=("y", "size"))
            g = g[g["n"] >= 20]
            ax.plot(g["pred"], g["obs"], "o-", color=color, label=arm, markersize=4, lw=1.2)
            brier = brier_score_loss(y, p)
            ax.text(
                0.05,
                0.95 - 0.08 * (0 if arm.startswith("M") else 1),
                f"{arm.split()[0]} Brier={brier:.3f}",
                transform=ax.transAxes,
                fontsize=7.5,
                color=color,
                va="top",
            )
        ax.plot([0, 1], [0, 1], "--", color="#999999", lw=0.8)
        ax.set_xlim(0, 1)
        ax.set_ylim(0, 1)
        ax.set_xlabel("Predicted risk")
        ax.set_ylabel("Observed mortality")
        ax.set_title(DB_LAB[db])
        ax.legend(frameon=False, fontsize=8)
    fig.tight_layout()
    _write_fig(fig, out, "Figure 3. Calibration")


def _net_benefit(y, p, thresholds):
    n = len(y)
    out = []
    prevalence = y.mean()
    for t in thresholds:
        if t <= 0 or t >= 1:
            out.append(np.nan)
            continue
        pred = p >= t
        tp = ((pred == 1) & (y == 1)).sum()
        fp = ((pred == 1) & (y == 0)).sum()
        out.append((tp / n) - (fp / n) * (t / (1 - t)))
    treat_all = [prevalence - (1 - prevalence) * (t / (1 - t)) if 0 < t < 1 else np.nan for t in thresholds]
    return np.array(out), np.array(treat_all)


def make_fig4_dca(out: Path, ci_mod):
    """Decision curves with y-axis starting at 0 (negative NB clipped from view)."""
    thresholds = np.linspace(0.01, 0.50, 50)
    fig, axes = plt.subplots(1, 2, figsize=(9.5, 4.3))
    for ax, db in zip(axes, ("eicu", "hirid")):
        plotted_all = False
        y_max = 0.05
        for arm, color in (("MIMIC-IV only", "#c47b5b"), ("Pooling", "#3d7a5a")):
            st = _stay_preds(ci_mod, arm, db)
            if st.empty:
                continue
            y = st["y_mort"].to_numpy().astype(int)
            p = st["pred_mort"].to_numpy()
            nb, ta = _net_benefit(y, p, thresholds)
            # Clip to ≥0 for display: only the clinically relevant region
            # (model / treat-all still better than treat-none).
            nb_plot = np.clip(nb, 0, None)
            ta_plot = np.clip(ta, 0, None)
            ax.plot(thresholds, nb_plot, color=color, lw=1.4, label=arm)
            y_max = max(y_max, float(np.nanmax(nb_plot)) if np.isfinite(nb_plot).any() else 0.0)
            if not plotted_all:
                ax.plot(thresholds, ta_plot, "--", color="#888888", lw=0.9, label="Treat all")
                ax.axhline(0, color="#444444", lw=0.8, label="Treat none")
                y_max = max(
                    y_max,
                    float(np.nanmax(ta_plot)) if np.isfinite(ta_plot).any() else 0.0,
                )
                plotted_all = True
        ax.set_xlabel("Threshold probability")
        ax.set_ylabel("Net benefit")
        ax.set_title(DB_LAB[db])
        ax.set_xlim(0.01, 0.50)
        ax.set_ylim(0.0, y_max * 1.12 if y_max > 0 else 0.1)
        ax.legend(frameon=False, fontsize=8)
    fig.tight_layout()
    _write_fig(fig, out, "Figure 4. Decision curve analysis")


def make_fig5_risk_strata(out: Path, ci_mod):
    fig, axes = plt.subplots(1, 2, figsize=(9.0, 4.0))
    for ax, db in zip(axes, ("eicu", "hirid")):
        st = _stay_preds(ci_mod, "Pooling", db)
        if st.empty:
            continue
        y = st["y_mort"].to_numpy()
        p = st["pred_mort"].to_numpy()
        qs = np.quantile(p, [1 / 3, 2 / 3])
        bins = np.digitize(p, qs, right=True)
        rates = []
        ns = []
        for b in range(3):
            m = bins == b
            ns.append(int(m.sum()))
            rates.append(float(y[m].mean()) if m.any() else 0.0)
        ax.bar(["Low", "Middle", "High"], rates, color=["#dceee4", "#efe6c9", "#f6dfd4"], edgecolor=EDGE)
        for i, (r, n) in enumerate(zip(rates, ns)):
            ax.text(i, r + 0.01, f"{100*r:.1f}%\nn={n:,}", ha="center", va="bottom", fontsize=8)
        ax.set_ylim(0, max(rates) * 1.35 if rates else 1)
        ax.set_ylabel("Observed mortality")
        ax.set_title(f"{DB_LAB[db]} — Pooling risk tertiles")
    fig.tight_layout()
    _write_fig(fig, out, "Figure 5. Risk strata")


def write_image_information(out: Path, store: dict, ci: pd.DataFrame, pw: pd.DataFrame):
    d = out / "Figures" / "image_information"
    d.mkdir(parents=True, exist_ok=True)
    split = json.loads((BLENDED / "split_summary.json").read_text())
    n_by = {db: int(split[db]["stays"].get("test", 0) + split[db]["stays"].get("train", 0) + split[db]["stays"].get("val", 0)) for db in DB_ORDER}
    figs = {
        "Figure 1. Study pipeline.md": (
            "# Figure 1. Study pipeline\n\n"
            "## 图面说明\n\n"
            "A 面板为 ICU-AKI（KDIGO DN=1）四库池化研究流水线；B 面板为四策略（Amsterdam 单库、MIMIC-IV 单库、迁移、池化）及训练 N。\n\n"
            "## 分析上下文\n\n"
            f"- 暴露/模型：TPC multitask；结局：ICU 死亡 + RLoS\n"
            f"- 样本量（stays）：Amsterdam {_fmt_n(n_by['amsterdam'])}; MIMIC-IV {_fmt_n(n_by['mimic4'])}; "
            f"eICU {_fmt_n(n_by['eicu'])}; HiRID {_fmt_n(n_by['hirid'])}\n"
            "- 数据库：AmsterdamUMC / MIMIC-IV / eICU / HiRID\n"
        ),
        "Figure 2. External validation AUROC.md": (
            "# Figure 2. External validation AUROC\n\n"
            "## 图面说明\n\n"
            "左右分别为 eICU、HiRID 外验 AUROC（四策略）；误差线为 stay-level DeLong 95% CI。\n\n"
            "## 分析上下文\n\n"
            "- Grouping：四训练策略 × 外验库\n"
            "- 是否拼图：单图双面板\n"
        ),
        "Figure 3. Calibration.md": (
            "# Figure 3. Calibration\n\n"
            "## 图面说明\n\n"
            "MIMIC-IV alone 与 Pooling 在 eICU/HiRID 的十分位校准曲线；标注 Brier score。\n\n"
            "## 分析上下文\n\n"
            "- 预测：stay 聚合死亡率概率\n"
        ),
        "Figure 4. Decision curve analysis.md": (
            "# Figure 4. Decision curve analysis\n\n"
            "## 图面说明\n\n"
            "阈值概率 1%–50% 的净获益；对照 Treat-all / Treat-none；比较 MIMIC-IV alone 与 Pooling。"
            "纵轴从 0 起，负净获益（劣于 Treat none）不展示。\n\n"
            "## 分析上下文\n\n"
            "- 用途：临床部署阈值选择\n"
        ),
        "Figure 5. Risk strata.md": (
            "# Figure 5. Risk strata\n\n"
            "## 图面说明\n\n"
            "Pooling 模型预测风险三分位的观察死亡率（eICU / HiRID）。\n\n"
            "## 分析上下文\n\n"
            "- 用途：风险分层 / 床旁分层展示\n"
        ),
    }
    for name, text in figs.items():
        (d / name).write_text(text, encoding="utf-8")


def write_methods(out: Path):
    """Placeholder only. Canonical Methods + software versions come from
    run/dbpool/finalize_summary_delivery.R → R/pub_dbpool_methods.R after
    Table S9 / CSA append. Do not write a short competing Methods here.
    """
    marker = out / "_internal" / "methods_deferred_to_dbpool_finalize.flag"
    marker.parent.mkdir(parents=True, exist_ok=True)
    marker.write_text(
        "Methods_statistical_analysis.md and Methods_software_versions.txt "
        "are written by _finalize_delivery_root_icuaaki (pub_dbpool_methods).\n",
        encoding="utf-8",
    )


def _write_clinical_extras(ci_mod, store: dict, ci: pd.DataFrame, pw: pd.DataFrame, tables: Path):
    """S3–S5 + Fig3–5 (appended after cirrhosis-aligned base pack)."""
    _save_table(
        table_s3_ci(ci, pw),
        tables / "Table S3. Confidence intervals and DeLong comparisons",
        title="Table S3. Stay-level DeLong AUROC confidence intervals, bootstrap AUPRC/MAPE intervals, and Pooling versus MIMIC-IV alone",
        footnote=f"AUROC CI: DeLong (Sun & Xu midrank). AUPRC/MAPE CI: patient-level percentile bootstrap ({N_BOOT:,}). "
        "Pooling vs MIMIC-IV alone: paired DeLong p on shared external stays.",
    )
    s4 = table_s4_baseline(ci_mod)
    if len(s4):
        _save_table(
            s4,
            tables / "Table S4. Age-Sex baseline versus TPC",
            title="Table S4. Stronger baseline (Age+Sex logistic) versus TPC on external databases",
            footnote="Age+Sex logistic regression fitted on a 70% random split of MIMIC-IV labelled stays (seed 974). "
            "Aligned-stay rows use the intersection of MIMIC-IV-only and Pooling TPC evaluation stays "
            "(stay ids harmonised from label uniquepid db:id to prediction db-id). "
            "Δ vs Age+Sex is relative to the aligned Age+Sex AUROC on that intersection.",
        )
    s5 = table_s5_risk_strata(ci_mod)
    if len(s5):
        _save_table(
            s5,
            tables / "Table S5. Risk stratification and operating points",
            title="Table S5. Clinical risk strata and deployment thresholds for the pooling model",
            footnote="Tertiles of stay-level predicted ICU mortality from the pooling TPC. "
            "Youden threshold maximises sensitivity+specificity−1 on the same external set (optimistic for that set). "
            "Fixed 10%/20% thresholds are pre-specified clinical operating points.",
        )
    make_fig3_calibration(PUB, ci_mod)
    make_fig4_dca(PUB, ci_mod)
    make_fig5_risk_strata(PUB, ci_mod)
    # Keep cirrhosis Fig1/Fig2 if present; only refresh extras image md
    write_image_information(PUB, store, ci, pw)
    write_methods(PUB)


def main():
    import argparse

    ap = argparse.ArgumentParser()
    ap.add_argument(
        "--extras-only",
        action="store_true",
        help="Only write S3–S5 / Fig3–5; keep cirrhosis-aligned Table1–4/S1–S2/Fig1–2",
    )
    args = ap.parse_args()

    tables = PUB / "Tables"
    internal = PUB / "_internal"
    tables.mkdir(parents=True, exist_ok=True)
    internal.mkdir(parents=True, exist_ok=True)
    EXTRA.mkdir(parents=True, exist_ok=True)

    ci_mod = _load_ci_mod()
    store = collect_main()
    print("[finalize] arms:", list(store.keys()), "extras_only=", args.extras_only, flush=True)
    ci, pw = ensure_ci(ci_mod)
    ci.to_csv(internal / "Table_CI_DeLong_bootstrap10k.csv", index=False)
    if len(pw):
        pw.to_csv(internal / "Table_DeLong_Pooling_vs_MIMIC.csv", index=False)

    if not args.extras_only:
        # Prefer full Table1 if already rebuilt; else labels fallback
        t1_path = tables / "Table 1. Cohort characteristics.xlsx"
        if not t1_path.exists():
            _save_table(
                table1_labels(),
                tables / "Table 1. Cohort characteristics",
                title="Table 1. Characteristics of ICU-AKI stays included in the study, according to the original database",
                footnote="KDIGO ICU-AKI cohort (DN=1). Labels-based fallback; prefer rebuild_icuaaki_table1_full.py.",
            )

        # Prefer dataset_benchmark Table2 via finalize_easl if present; else A/B fallback
        if not (EXTRA / "liver_dataset_benchmark").exists():
            _save_table(
                table2_from_ab(ci_mod, ci),
                tables / "Table 2. Internal and external",
                title="Table 2. Internal and external validation of the TPC model when training on AmsterdamUMC or MIMIC-IV alone",
                footnote="Fallback without four-DB dataset benchmark. External = pooled eICU+HiRID.",
            )

        _save_table(
            table3_wide(store, ci),
            tables / "Table 3. Four training strategies",
            title="Table 3. Model performance on specialization and generalization in four separate training methods",
            footnote=(
                "Endpoints: ICU mortality and remaining ICU LoS (RLoS; MAPE among true ICU survivors, "
                "mortality label = 0). t0 = ICU admission; predictions from hour 5 through discharge; "
                "stay-level mortality risk = mean of eligible hourly probabilities. "
                "AUROC 95% CI: DeLong (stay-level). "
                f"MAPE 95% CI: patient-level bootstrap ({N_BOOT:,}). "
                "Mcomposite uses Amsterdam-alone on Amsterdam as baseline. "
                "¹Transfer: pretrain MIMIC-IV then fine-tune AmsterdamUMC. ²Pooling: AmsterdamUMC + MIMIC-IV. "
                "Generalization = mean of eICU and HiRID."
            ),
        )
        _save_table(
            table4_literature(store, ci),
            tables / "Table 4. Comparison of key studies",
            title="Table 4. Comparison of key studies on ICU AKI / clinical outcome prediction and cross-database generalization",
            footnote="AKI = acute kidney injury; AUROC = area under the receiver operating characteristic curve; "
            "AUPRC = area under the precision–recall curve; LOS = length of stay; MAPE = mean absolute percentage error; "
            "RLoS = remaining length of stay. Yes = feature present; No = not addressed. "
            "Comparator rows are ICU-AKI or AKI-endpoint multi-database studies; "
            "Present-study row is this units-harmonized KDIGO ICU-AKI pack (Cr/UO excluded from features).",
        )
        if not (tables / "Table S1. Physio clip and outliers.xlsx").exists():
            s1 = table_s1_scaling()
            if len(s1):
                _save_table(
                    s1,
                    tables / "Table S1. Physio clip and outliers",
                    title="Table S1. Training-set scaling quantiles (q5–q95) and post-scale clip",
                    footnote="Quantiles fitted on the pooling training split.",
                )
        if not (EXTRA / "liver_model_benchmark_equaln").exists():
            _save_table(
                table_s2_architecture(),
                tables / "Table S2. Model architectures",
                title="Table S2. Model architecture and protocol (TPC primary analysis)",
                footnote="Equal-n LSTM/Transformer bake-off pending Output_paper_extras.",
            )
        make_fig1(PUB, store)
        if not (EXTRA / "liver_training_size_study").exists():
            make_fig2(PUB, store, ci)

    # Table 4 always refreshed (including --extras-only) so units packs are not missing it
    _save_table(
        table4_literature(store, ci),
        tables / "Table 4. Comparison of key studies",
        title="Table 4. Comparison of key studies on ICU AKI / clinical outcome prediction and cross-database generalization",
        footnote="AKI = acute kidney injury; AUROC = area under the receiver operating characteristic curve; "
        "AUPRC = area under the precision–recall curve; LOS = length of stay; MAPE = mean absolute percentage error; "
        "RLoS = remaining length of stay. Yes = feature present; No = not addressed. "
        "Comparator rows are ICU-AKI or AKI-endpoint multi-database studies; "
        "Present-study row is this units-harmonized KDIGO ICU-AKI pack (Cr/UO excluded from features).",
    )
    # drop superseded Table 4 filenames
    for legacy_name in (
        "Table 4. Literature comparison.xlsx",
        "Table 4. External validation summary.xlsx",
    ):
        legacy_t4 = tables / legacy_name
        if legacy_t4.exists():
            try:
                legacy_t4.unlink()
            except Exception:
                pass

    _write_clinical_extras(ci_mod, store, ci, pw, tables)

    (PUB / "PUBLISH_READY.time").write_text(
        pd.Timestamp.now("UTC").isoformat() + "\n", encoding="utf-8"
    )
    print("wrote", PUB)
    print("tables:", sorted(p.name for p in tables.glob("*.xlsx")))
    print("figs:", sorted(p.name for p in (PUB / "Figures" / "pdf").glob("*.pdf")))

    # Table S9 feature inventory before Methods (DBPOOL_FEATURE_SET picks up snip)
    try:
        os.environ.setdefault("DBPOOL_DROP_TS", "creatinine,urine_output")
        os.environ.setdefault("DBPOOL_USE_RESP", "0")
        from dbpool_feature_inventory import write_table_s9

        ts_csv = MAIN_OUT / "liver_expD_pooled_mimic_amsterdam" / "ts_variables.csv"
        if not ts_csv.exists():
            hits = list(MAIN_OUT.rglob("ts_variables.csv"))
            ts_csv = hits[0] if hits else None
        s9_meta = write_table_s9(
            tables,
            ts_csv=ts_csv,
            drop_vars=["creatinine", "urine_output"],
            use_resp=False,
        )
        if s9_meta.get("methods_snip"):
            os.environ["DBPOOL_FEATURE_SET"] = s9_meta["methods_snip"]
        print(
            "[finalize] Table S9 feature inventory:",
            s9_meta.get("n_dynamic"),
            "+",
            s9_meta.get("n_static"),
            flush=True,
        )
    except Exception as e:
        print(f"[finalize] WARN Table S9 skipped: {e}", flush=True)

    # Engine delivery FIRST: Methods (dbpool) + Times/underscore scrub + whitelist prune + QC
    skip_delivery = os.environ.get("LIVER_SKIP_DELIVERY", "").strip().lower() in (
        "1",
        "true",
        "yes",
    )
    if skip_delivery:
        print("[finalize] LIVER_SKIP_DELIVERY=1 — skip delivery root finalize", flush=True)
    else:
        _finalize_delivery_root_icuaaki(PUB)

    # CSA-AKI supplementary AFTER Methods so domain-shift paragraph is not wiped
    _maybe_append_csaaki_external()

    # RLoS MAE + patient-cluster AUROC (Table S10/S11 + Figure S2); saved predictions only
    _maybe_append_rlos_cluster_supp()

    # Prevent-recurrence P0 gate (chain N / equal-n / clip / hour-5 / MAPE / versions / S9)
    try:
        from dbpool_pub_p0_assert import assert_delivery

        _fails = assert_delivery(PUB, kind="icuaaki")
        if _fails:
            print("[finalize] DBPOOL_PUB_P0_FAIL:", flush=True)
            for f in _fails:
                print(" -", f, flush=True)
        else:
            print("[finalize] DBPOOL_PUB_P0_PASS", flush=True)
    except Exception as e:
        print(f"[finalize] WARN P0 assert skipped: {e}", flush=True)


def _maybe_append_rlos_cluster_supp() -> None:
    """Append Table S10/S11 + Figure S2 from saved predictions (no retrain).

    Skip with ICUAKI_SKIP_RLOS_CLUSTER=1.
    Standalone: run/dbpool/run_icuaaki_rlos_cluster_supp.py
    → Blocks/78…/scripts/eval_icuaaki_rlos_mae_cluster_auroc.py
    """
    if os.environ.get("ICUAKI_SKIP_RLOS_CLUSTER", "").strip().lower() in (
        "1",
        "true",
        "yes",
    ):
        print("[finalize] ICUAKI_SKIP_RLOS_CLUSTER=1 — skip RLoS/cluster supp", flush=True)
        return
    script = ENGINE_SCRIPTS / "eval_icuaaki_rlos_mae_cluster_auroc.py"
    if not script.is_file():
        print(f"[finalize] WARN missing {script}", flush=True)
        return
    cohort = Path(
        os.environ.get("ICUAKI_COHORT_SOURCE", str(ROOT / "cohort_source"))
    )
    if not BLENDED.is_dir():
        print(f"[finalize] blended missing ({BLENDED}) — skip RLoS/cluster supp", flush=True)
        return
    if not cohort.is_dir():
        print(f"[finalize] cohort_source missing ({cohort}) — skip RLoS/cluster supp", flush=True)
        return
    if not MAIN_OUT.is_dir():
        print(f"[finalize] MAIN_OUT missing ({MAIN_OUT}) — skip RLoS/cluster supp", flush=True)
        return
    print("[finalize] appending RLoS MAE + patient-cluster AUROC …", flush=True)
    try:
        subprocess.run(
            [
                sys.executable,
                str(script),
                "--root",
                str(MAIN_OUT),
                "--blended",
                str(BLENDED),
                "--cohort",
                str(cohort),
                "--out",
                str(PUB),
            ],
            check=False,
        )
    except Exception as e:
        print(f"[finalize] WARN RLoS/cluster append failed: {e}", flush=True)


def _maybe_append_csaaki_external() -> None:
    """Append CSA-AKI frozen-weight external tables/figs when labels exist.

    Skip with ICUAKI_SKIP_CSA=1. Standalone: eval_icuaaki_csaaki_external.py.
    """
    if os.environ.get("ICUAKI_SKIP_CSA", "").strip().lower() in ("1", "true", "yes"):
        print("[finalize] ICUAKI_SKIP_CSA=1 — skip CSA-AKI appendix", flush=True)
        return
    labels = Path(
        os.environ.get(
            "CSAAKI_LABELS",
            "/mnt/sda/BlendedICU/data/csaaki_gongqian_42151996/blendedlos_csaaki/preprocessed_labels.parquet",
        )
    )
    if not labels.is_file():
        print(f"[finalize] CSA-AKI labels missing ({labels}) — skip append", flush=True)
        return
    script = ENGINE_SCRIPTS / "eval_icuaaki_csaaki_external.py"
    if not script.is_file():
        print(f"[finalize] WARN missing {script}", flush=True)
        return
    env = os.environ.copy()
    env.setdefault("ICUAKI_ROOT", str(ROOT))
    env.setdefault("ICUAKI_MAIN_OUT", str(MAIN_OUT))
    env.setdefault("ICUAKI_PUB_OUT", str(PUB))
    print("[finalize] appending CSA-AKI supplementary …", flush=True)
    try:
        subprocess.run(
            [sys.executable, str(script)],
            check=False,
            env=env,
        )
    except Exception as e:
        print(f"[finalize] WARN CSA-AKI append failed: {e}", flush=True)


def _finalize_delivery_root_icuaaki(pub: Path) -> None:
    """Same hook as finalize_easl: run/dbpool/finalize_summary_delivery.R."""
    engine = Path(__file__).resolve().parents[3]
    if not (engine / "R").exists():
        engine = Path("/mnt/e/01block/01Block-new-Final")
    thin = engine / "run" / "dbpool" / "finalize_summary_delivery.R"
    if not thin.exists():
        print(f"[finalize] WARN missing {thin}", flush=True)
        return
    env = os.environ.copy()
    env["MEDICAL_BLOCKS_ROOT"] = str(engine)
    env.setdefault(
        "DBPOOL_COHORT",
        os.environ.get(
            "LIVER_COHORT_TITLE",
            "ICU-AKI (KDIGO DN=1; units harmonized)",
        ),
    )
    env.setdefault(
        "DBPOOL_FEATURE_SET",
        os.environ.get(
            "LIVER_FEATURE_DROP_EN",
            "Creatinine and urine output excluded from model features; "
            "blood glucose in mmol/L and hemoglobin in g/dL after units harmonisation.",
        ),
    )
    env.setdefault("DBPOOL_KIND", "icuaaki")
    # Training-host versions observed on 192.168.68.29 torch env (2026-12)
    env.setdefault("DBPOOL_TRAINING_HOST", "192.168.68.29")
    env.setdefault("DBPOOL_TORCH_VERSION", "2.8.0+cu128")
    env.setdefault(
        "DBPOOL_TORCH_ENV",
        "conda env torch; CUDA 12.8; NVIDIA GPU; TPC multitask training",
    )
    env.setdefault("DBPOOL_TRAIN_STAYS_PER_DB", "1540")
    cmd = [
        "Rscript",
        str(thin),
        "--dir",
        str(pub),
        "--cohort",
        env["DBPOOL_COHORT"],
        "--feature-set",
        env["DBPOOL_FEATURE_SET"],
    ]
    print("[finalize] delivery root finalize …", flush=True)
    try:
        subprocess.run(cmd, check=False, env=env)
    except Exception as e:
        print(f"[finalize] WARN delivery finalize failed: {e}", flush=True)


if __name__ == "__main__":
    main()
