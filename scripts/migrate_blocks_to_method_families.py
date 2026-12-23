#!/usr/bin/env python3
"""
Build 01Block/Blocks method-family layout from 01Block-new-Final (read-only source).
Does not modify the source tree.
"""
from __future__ import annotations

import os
import re
import shutil
from pathlib import Path

SRC = Path("/mnt/e/01block/01Block-new-Final")
DST = Path("/mnt/e/01block/01Block")
SRC_BLOCKS = SRC / "Blocks"
DST_BLOCKS = DST / "Blocks"
DST_RUN = DST / "run"


def ensure_dir(p: Path) -> None:
    p.mkdir(parents=True, exist_ok=True)


def copy_file(src: Path, dst: Path) -> None:
    ensure_dir(dst.parent)
    shutil.copy2(src, dst)


def copy_tree_files(src_dir: Path, dst_dir: Path, names: list[str] | None = None) -> list[str]:
    """Copy R (and listed) files; return list of relative paths copied."""
    copied = []
    if not src_dir.is_dir():
        return copied
    ensure_dir(dst_dir)
    if names is None:
        for root, dirs, files in os.walk(src_dir):
            # skip phases/pilots/upstream heavy trees when copying whole method dirs selectively
            dirs[:] = [d for d in dirs if d not in ("__pycache__", ".Rproj.user")]
            for f in files:
                if f.endswith((".pyc", ".RData", ".rds")):
                    continue
                sp = Path(root) / f
                rel = sp.relative_to(src_dir)
                dp = dst_dir / rel
                copy_file(sp, dp)
                copied.append(str(rel))
    else:
        for name in names:
            sp = src_dir / name
            if sp.is_file():
                copy_file(sp, dst_dir / name)
                copied.append(name)
    return copied


def copy_method_dir(name: str, dst_name: str | None = None) -> None:
    src_dir = SRC_BLOCKS / name
    dst_dir = DST_BLOCKS / (dst_name or name)
    if not src_dir.is_dir():
        print(f"  SKIP missing {name}")
        return
    if dst_dir.exists():
        shutil.rmtree(dst_dir)
    shutil.copytree(
        src_dir,
        dst_dir,
        ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "*.RData", "*.rds"),
    )
    print(f"  OK {name} -> {dst_dir.name}")


# ---------------------------------------------------------------------------
# 1) Already method-family dirs (section 一), with renames
# ---------------------------------------------------------------------------
KEEP_AS_IS = [
    "00_attrition",
    "02_dual_db",
    "03_index",
    "04_column_mappings",
    "05_data_clean",
    "06_imputation",
    "07_baseline",
    "08_boxplot",
    "09_univariate",
    "10_multivariate",
    "11_vif",
    "12_correlation",
    "13_cox",
    "14_logistic",
    "15_obj",
    "16_roc",
    "17_cutoff",
    "18_rcs",
    "20_shap",
    "21_subgroup",
    "22_feature_selection",
    "23_mediation",
    "24_train_validation",
    "25_ml_models",
    "26_ml_performance",
    "29_shiny",
    "31_KM",
    "32_plot",
    "33_chord_diagram",
    "34_lca",
    "35_subtype_viz",
    "36_stepp",
    "38_IPTW",
    "41_dynamic_causal",
    "42_multimorbidity",
    "43_multimodal",
    "44_complex_network",
    "45_bayesian_comorbidity",
    "Figures_Blocks",
    "Tables_Blocks",
]

RENAMES = {
    "19_segmented_cox": "19_segmented_cox",
    "37_composite_risk": "37_composite_risk",
    "40_sensitivity": "40_sensitivity",
}


def build_keep_and_renames() -> None:
    print("== keep / rename method dirs ==")
    for name in KEEP_AS_IS:
        copy_method_dir(name)
    for src_name, dst_name in RENAMES.items():
        copy_method_dir(src_name, dst_name)


# ---------------------------------------------------------------------------
# 2) 27_ml_dual + supplementary merge
# ---------------------------------------------------------------------------
def build_ml_dual() -> None:
    print("== 27_ml_dual merge ==")
    dst = DST_BLOCKS / "27_ml_dual"
    if dst.exists():
        shutil.rmtree(dst)
    copy_method_dir("27_ml_dual")
    # merge supplementary into same folder
    src_sup = SRC_BLOCKS / "28_ml_supplementary" / "01block_supplementary_ml.R"
    if src_sup.is_file():
        copy_file(src_sup, dst / "10block_supplementary_ml.R")
        print("  merged supplementary_ml -> 10block_supplementary_ml.R")


# ---------------------------------------------------------------------------
# 3) Trajectory family 26
# ---------------------------------------------------------------------------
TRAJ_COPIES = [
    # (src_rel_under Blocks, dst_filename under 30_trajectory)
    ("30_trajectory/01block_trajectory_gbmt.R", "01block_trajectory_gbmt.R"),
    ("30_trajectory/02block_trajectory_jlcm.R", "02block_trajectory_jlcm.R"),
    ("30_trajectory/03block_trajectory_plot_gbmt.R", "03block_trajectory_plot_gbmt.R"),
    ("30_trajectory/04block_trajectory_plot_jlcm.R", "04block_trajectory_plot_jlcm.R"),
    ("30_trajectory/05block_trajectory_chisq.R", "05block_trajectory_chisq.R"),
    ("30_trajectory/06block_trajectory_dynpred.R", "06block_trajectory_dynpred.R"),
    ("30_trajectory/07block_trajectory_creatinine_pct.R", "07block_trajectory_creatinine_pct.R"),
    ("30_trajectory/08block_trajectory_wide_to_long.R", "08block_trajectory_wide_to_long.R"),
    ("30_trajectory/09block_trajectory_lcmm_fit.R", "09block_trajectory_lcmm_fit.R"),
    ("30_trajectory/10block_trajectory_outcome_models.R", "10block_trajectory_outcome_models.R"),
    ("30_trajectory/11block_trajectory_prepare_wide_rdata.R", "11block_trajectory_prepare_wide_rdata.R"),
    ("30_trajectory/12block_trajectory_lcmm_mpcmp_plot.R", "12block_trajectory_lcmm_mpcmp_plot.R"),
    ("30_trajectory/13block_trajectory_lcmm_external_validate.R", "13block_trajectory_lcmm_external_validate.R"),
    ("30_trajectory/14block_trajectory_outcome_adjusted.R", "14block_trajectory_outcome_adjusted.R"),
    ("30_trajectory/15block_trajectory_piecewise_cox.R", "15block_trajectory_piecewise_cox.R"),
    ("30_trajectory/16block_trajectory_weibull_compare.R", "16block_trajectory_weibull_compare.R"),
    ("30_trajectory/17block_trajectory_jlcm_discovery_validate.R", "17block_trajectory_jlcm_discovery_validate.R"),
    ("30_trajectory/18block_trajectory_km_class.R", "18block_trajectory_km_class.R"),
    ("30_trajectory/19block_trajectory_dynpred_individual.R", "19block_trajectory_dynpred_individual.R"),
    ("30_trajectory/20block_trajectory_subgroup_class.R", "20block_trajectory_subgroup_class.R"),
    ("30_trajectory/21block_trajectory_baseline_by_class.R", "21block_trajectory_baseline_by_class.R"),
    ("30_trajectory/22block_trajectory_calc_28d_index.R", "22block_trajectory_calc_28d_index.R"),
    ("78_kmeans/01block_kmeans_elbow_bivar.R", "23block_kmeans_elbow_bivar.R"),
    ("78_kmeans/02block_kmeans_trajectory_panels.R", "24block_kmeans_trajectory_panels.R"),
    ("57_causal_forest/03block_cftraj_lcmm_fit.R", "25block_cftraj_lcmm_fit.R"),
    ("57_causal_forest/08block_cftraj_lcmm_episodic.R", "26block_cftraj_lcmm_episodic.R"),
    ("42_multimorbidity/01block_multimorbidity_kml3d_trajectory.R", "27block_trajectory_kml3d.R"),
    ("47_competing_risk/02block_competing_lmm_trajectory.R", "28block_trajectory_lmm.R"),
    ("47_competing_risk/20block_competing_trajectory_cluster.R", "29block_trajectory_cluster.R"),
]


def build_trajectory() -> None:
    print("== 30_trajectory ==")
    dst = DST_BLOCKS / "30_trajectory"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    for src_rel, dst_name in TRAJ_COPIES:
        sp = SRC_BLOCKS / src_rel
        if not sp.is_file():
            print(f"  MISS {src_rel}")
            continue
        copy_file(sp, dst / dst_name)
        print(f"  + {dst_name}")


# ---------------------------------------------------------------------------
# 4) Environment family merge -> 39_environment
# ---------------------------------------------------------------------------
ENV_SOURCES = [
    "39_environment_function",
    "36_environment_glm",
    "37_environment_wqs",
    "38_environment_bkmr",
    "39_environment_qgcomp",
    "40_environment_descriptive",
    "41_environment_target",
    "42_environment_single",
    "46_environment_omics",
]


def build_environment() -> None:
    print("== 39_environment (merged) ==")
    dst = DST_BLOCKS / "39_environment"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    seq = 0
    for folder in ENV_SOURCES:
        src_dir = SRC_BLOCKS / folder
        if not src_dir.is_dir():
            print(f"  MISS {folder}")
            continue
        sub = dst / folder.split("_", 1)[-1] if folder.startswith("3") or folder.startswith("4") else dst / folder
        # flatter: put all R files with prefix from original folder short tag
        tag = folder  # keep readable subdirs by original short purpose
        subdir = dst / tag.replace("35_", "").replace("36_", "").replace("37_", "").replace("38_", "").replace("39_", "").replace("40_", "").replace("41_", "").replace("42_", "").replace("46_", "")
        # Actually use clear subdirs:
        mapping = {
            "39_environment_function": "prep",
            "36_environment_glm": "glm",
            "37_environment_wqs": "wqs",
            "38_environment_bkmr": "bkmr",
            "39_environment_qgcomp": "qgcomp",
            "40_environment_descriptive": "descriptive",
            "41_environment_target": "target",
            "42_environment_single": "single",
            "46_environment_omics": "omics",
        }
        subdir = dst / mapping[folder]
        copy_tree_files(src_dir, subdir)
        print(f"  + {folder} -> 39_environment/{mapping[folder]}/")


# ---------------------------------------------------------------------------
# 5) Expand method families from full packs (algorithms only)
# ---------------------------------------------------------------------------
def merge_into(dst_name: str, src_folder: str, files: list[str] | None = None, exclude_names: set[str] | None = None) -> None:
    dst = DST_BLOCKS / dst_name
    ensure_dir(dst)
    src_dir = SRC_BLOCKS / src_folder
    if not src_dir.is_dir():
        print(f"  MISS {src_folder}")
        return
    exclude_names = exclude_names or set()
    if files:
        for f in files:
            if f in exclude_names:
                continue
            sp = src_dir / f
            if sp.is_file():
                copy_file(sp, dst / f)
                print(f"  + {dst_name}/{f} <- {src_folder}")
    else:
        for sp in sorted(src_dir.glob("*.R")):
            if sp.name in exclude_names:
                continue
            # skip literature_validate / pub_finalize / flowchart shells at copy? plan says keep algorithms, shells to run
            copy_file(sp, dst / sp.name)
            print(f"  + {dst_name}/{sp.name} <- {src_folder}")


SHELL_NAME_RE = re.compile(
    r"(literature_validate|pub_finalize|pub_export|pub_deliverables|flowchart|data_ingest|study_phases|midterm)",
    re.I,
)


def is_shell_filename(name: str) -> bool:
    return bool(SHELL_NAME_RE.search(name))


def build_expanded_families() -> None:
    print("== expand families from full packs ==")

    # 43 dynamic_causal + 47
    merge_into(
        "41_dynamic_causal",
        "41_dynamic_causal",
        files=[
            "01block_dynamic_causal_analysis_filter.R",
            "02block_dynamic_causal_cox_baseline.R",
            "03block_dynamic_causal_meta_merge.R",
            "04block_dynamic_causal_rcs_change.R",
        ],
    )

    # 44 multimorbidity + 48 (kml3d already in trajectory)
    merge_into(
        "42_multimorbidity",
        "42_multimorbidity",
        files=[
            "02block_multimorbidity_gee_stratified.R",
            "03block_multimorbidity_gee_interaction.R",
            "04block_multimorbidity_sensitivity_suite.R",
        ],
    )

    # 45 multimodal + 49
    merge_into(
        "43_multimodal",
        "43_multimodal",
        files=[
            "01block_multimodal_omics_preprocess.R",
            "02block_multimodal_dl_shap.R",
        ],
    )

    # 54 cross_lagged — algorithm R only, no phases/pilots
    print("  -- 46_cross_lagged --")
    dst = DST_BLOCKS / "46_cross_lagged"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "46_cross_lagged"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name) or sp.name.startswith("21block"):
            continue
        copy_file(sp, dst / sp.name)
        print(f"  + 46_cross_lagged/{sp.name}")

    # 55 competing_risk — algorithms; shells later to run
    print("  -- 47_competing_risk --")
    dst = DST_BLOCKS / "47_competing_risk"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "47_competing_risk"
    for sp in sorted(src.glob("*.R")):
        # lmm/cluster already also copied into trajectory; keep in competing_risk too as method variants of Fine-Gray suite
        # exclude pure pub shells
        if sp.name in (
            "17block_competing_flowchart.R",
            "18block_competing_pub_export.R",
            "19block_competing_supp_tables.R",
        ):
            continue
        # skip trajectory ones that live in 26 (avoid dup register paths — pipeline will point to 26 for those)
        if sp.name in (
            "02block_competing_lmm_trajectory.R",
            "20block_competing_trajectory_cluster.R",
        ):
            continue
        copy_file(sp, dst / sp.name)
        print(f"  + 47_competing_risk/{sp.name}")

    # 56 ai_clinical_eval
    copy_method_dir("48_ai_clinical_eval", "48_ai_clinical_eval")

    # 57 -> split conceptually into mr + crm folders
    print("  -- 50_mr / 49_crm --")
    for d in ("50_mr", "49_crm"):
        p = DST_BLOCKS / d
        if p.exists():
            shutil.rmtree(p)
        ensure_dir(p)
    src = SRC_BLOCKS / "49_crm"
    for sp in sorted(src.glob("*.R")):
        if sp.name.startswith(("04", "05", "06", "07", "08")):
            copy_file(sp, DST_BLOCKS / "50_mr" / sp.name)
        else:
            copy_file(sp, DST_BLOCKS / "49_crm" / sp.name)
        print(f"  + split {sp.name}")

    # 58 medication — keep reusable; shells with literature_targets to run
    print("  -- 51_medication_regimen --")
    dst = DST_BLOCKS / "51_medication_regimen"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "51_medication_regimen"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 59 markov
    print("  -- 52_markov --")
    dst = DST_BLOCKS / "52_markov"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "52_markov"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 60 cits
    print("  -- 53_cits --")
    dst = DST_BLOCKS / "53_cits"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "53_cits"
    for sp in sorted(src.glob("*.R")):
        if "publication_tables" in sp.name:
            continue
        copy_file(sp, dst / sp.name)

    # 61 network_temperature
    print("  -- 54_network_temperature --")
    dst = DST_BLOCKS / "54_network_temperature"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "54_network_temperature"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 62 sem
    print("  -- 55_sem --")
    dst = DST_BLOCKS / "55_sem"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "55_sem"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 63 ai_medical_qa
    copy_method_dir("56_ai_medical_qa", "56_ai_medical_qa")

    # 64 causal_forest (non-lcmm)
    print("  -- 57_causal_forest --")
    dst = DST_BLOCKS / "57_causal_forest"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "57_causal_forest"
    for sp in sorted(src.glob("*.R")):
        if "lcmm" in sp.name:
            continue
        if is_shell_filename(sp.name) or "validate" in sp.name:
            continue
        copy_file(sp, dst / sp.name)

    # 65 prepost_lmm
    print("  -- 58_prepost_lmm --")
    dst = DST_BLOCKS / "58_prepost_lmm"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "58_prepost_lmm"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 66 target_trial
    print("  -- 59_target_trial --")
    dst = DST_BLOCKS / "59_target_trial"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "59_target_trial"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 67 transformer_shortseq + reusable from 71
    print("  -- 60_transformer --")
    dst = DST_BLOCKS / "60_transformer"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "60_transformer"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)
    src71 = SRC_BLOCKS / "65_two_stage_transformer_stroke"
    for sp in sorted(src71.glob("0*.R")):
        # keep reusable train/calib/landmark/shap; skip pub/literature/cohort-specific later via shells
        if any(x in sp.name for x in ("literature", "pub_export", "summary_results", "cohort")):
            continue
        copy_file(sp, dst / f"tst_{sp.name}")

    # 68 dual_change_score
    print("  -- 61_dual_change_score --")
    dst = DST_BLOCKS / "61_dual_change_score"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "61_dual_change_score"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            continue
        copy_file(sp, dst / sp.name)

    # 34 IPTW expand from 69
    print("  -- 38_IPTW expand from 69 --")
    src = SRC_BLOCKS / "62_ipw_diabetes_stroke"
    dst = DST_BLOCKS / "38_IPTW"
    for sp in sorted(src.glob("*.R")):
        if any(x in sp.name for x in ("flowchart", "literature", "pub_export", "jin_composite")):
            continue
        # exposure builders are study-ish but reusable IPW patterns — keep overlap/weights/km/calib
        if any(x in sp.name for x in ("overlap_weights", "weighted_km", "surv_calibration", "subgroup_km")):
            copy_file(sp, dst / sp.name)
            print(f"  + 38_IPTW/{sp.name}")

    # 49_crm expand from 70 (algorithmic)
    print("  -- 49_crm from 70 --")
    src = SRC_BLOCKS / "64_crm_nhanes_pub"
    dst = DST_BLOCKS / "49_crm"
    for sp in sorted(src.glob("*.R")):
        if any(x in sp.name for x in ("flowchart", "pub_deliverables", "pub_align", "literature", "table_builders")):
            continue
        copy_file(sp, dst / sp.name)
        print(f"  + 49_crm/{sp.name}")

    # 72 two_stage_cohort
    print("  -- 66_two_stage_cohort --")
    dst = DST_BLOCKS / "66_two_stage_cohort"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "66_two_stage_cohort"
    for sp in sorted(src.glob("*.R")):
        copy_file(sp, dst / sp.name)

    # 22/24 from 73 — copy nested cv etc as ml variants sidecar folder
    print("  -- 25_ml_models nafld variants --")
    dst = DST_BLOCKS / "25_ml_models"
    src = SRC_BLOCKS / "67_ml_nafld_cm"
    for sp in sorted(src.glob("*.R")):
        if any(x in sp.name for x in ("pub_finalize", "pub_polish", "external_bridge", "geo48452", "scheme_complements", "omics_display", "mr")):
            continue
        if sp.name.startswith("00"):
            copy_file(sp, dst / sp.name)
        elif "nested_cv" in sp.name or "feature_spaces" in sp.name or "score_compare" in sp.name:
            copy_file(sp, dst / sp.name)
            print(f"  + 25_ml_models/{sp.name}")

    # 75 dxa_qct
    copy_method_dir("70_dxa_qct", "70_dxa_qct")

    # 01_cumulative_exposure from 76
    print("  -- 01_cumulative_exposure --")
    dst = DST_BLOCKS / "01_cumulative_exposure"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    sp = SRC_BLOCKS / "01_cumulative_exposure" / "01block_cum_exposure_build.R"
    if sp.is_file():
        copy_file(sp, dst / "01block_cum_exposure_build.R")

    # 50 network + 81 symptom
    print("  -- 44_complex_network + symptom --")
    dst = DST_BLOCKS / "44_complex_network"
    src = SRC_BLOCKS / "44_complex_network"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name) or "ingest" in sp.name:
            continue
        copy_file(sp, dst / sp.name)
        print(f"  + 44_complex_network/{sp.name}")

    # 50_mr + easymr
    print("  -- 50_mr + easymr --")
    dst = DST_BLOCKS / "50_mr"
    src = SRC_BLOCKS / "50_mr"
    for sp in sorted(src.glob("*.R")):
        copy_file(sp, dst / sp.name)
        print(f"  + 50_mr/{sp.name}")

    # 74: LMM pieces into a method folder pa_mobility (reusable LMM)
    print("  -- 69_pa_lmm --")
    dst = DST_BLOCKS / "69_pa_lmm"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "69_pa_lmm"
    for sp in sorted(src.glob("*.R")):
        if any(x in sp.name for x in ("assemble", "flowchart", "concept_fig", "pub_export", "contextual", "feasibility")):
            continue
        if sp.name.startswith("00"):
            copy_file(sp, dst / sp.name)
            continue
        copy_file(sp, dst / sp.name)


# ---------------------------------------------------------------------------
# 6) Study shells -> run/<study>/blocks_shell/
# ---------------------------------------------------------------------------
SHELL_MAP = {
    "41_dynamic_causal": "dynamic_causal",
    "42_multimorbidity": "multimorbidity",
    "43_multimodal": "multimodal",
    "30_trajectory": "trajectory_incidence",
    "30_trajectory": "trajectory_prognosis",
    "46_cross_lagged": "cross_lagged",
    "47_competing_risk": "competing_risk",
    "48_ai_clinical_eval": "ai_clinical",
    "49_crm": "dual_incidence_mr",
    "51_medication_regimen": "medication_regimen",
    "52_markov": "markov_cognitive",
    "53_cits": "cdc_wonder",
    "54_network_temperature": "network_temperature",
    "55_sem": "sem_chain_mediation",
    "56_ai_medical_qa": "ai_medical_qa",
    "57_causal_forest": "causal_forest_trajectory",
    "58_prepost_lmm": "incidence_prepost",
    "59_target_trial": "target_trial",
    "60_transformer": "transformer_shortseq",
    "61_dual_change_score": "dual_change_score",
    "62_ipw_diabetes_stroke": "ipw_diabetes_stroke",
    "64_crm_nhanes_pub": "crm_nhanes_mr",
    "65_two_stage_transformer_stroke": "two_stage_transformer_stroke",
    "66_two_stage_cohort": "sle_aki_inc_prog",
    "67_ml_nafld_cm": "ml",
    "69_pa_lmm": "pa_mobility_cognitive",
    "71_gallstone_nomogram": "gallstone_nomogram",
    "72_database_pooling": "database_pooling",
    "73_sleep_dyslipid": "prognosis_v2",
    "50_mr": "dual_incidence_mr",
    "44_complex_network": "clhls_symptom_network",
}


def copy_shells_to_run() -> None:
    print("== study shells -> run/*/blocks_shell ==")
    for src_folder, study in SHELL_MAP.items():
        src_dir = SRC_BLOCKS / src_folder
        if not src_dir.is_dir():
            continue
        dst_dir = DST_RUN / study / "blocks_shell"
        ensure_dir(dst_dir)
        # copy phases/pilots for cross_lagged
        if src_folder == "46_cross_lagged":
            for sub in ("phases", "pilots"):
                sp = src_dir / sub
                if sp.is_dir():
                    target = dst_dir / sub
                    if target.exists():
                        shutil.rmtree(target)
                    shutil.copytree(
                        sp,
                        target,
                        ignore=shutil.ignore_patterns("__pycache__", "*.pyc", "*.RData"),
                    )
                    print(f"  + run/{study}/blocks_shell/{sub}/")
            # also copy study_phases R and any shell-named
            for sp in src_dir.glob("*.R"):
                if is_shell_filename(sp.name) or sp.name.startswith("21block"):
                    copy_file(sp, dst_dir / sp.name)
                    print(f"  + run/{study}/blocks_shell/{sp.name}")
            continue

        # generic: copy files matching shell patterns OR entire leftover study-only scripts
        # For trajectory incidence/prognosis: no leftover algorithm in Blocks — copy README only if any; shells empty?
        # Plan: ingest/flowchart/pub_finalize/literature_validate go to run
        for sp in sorted(src_dir.glob("*.R")):
            if is_shell_filename(sp.name) or "ingest" in sp.name or "attrition" in sp.name:
                copy_file(sp, dst_dir / sp.name)
                print(f"  + run/{study}/blocks_shell/{sp.name}")
        # 77 all as shells (algorithms already covered by generic families)
        if src_folder == "71_gallstone_nomogram":
            for sp in sorted(src_dir.glob("*")):
                if sp.is_file():
                    copy_file(sp, dst_dir / sp.name)
        # 78: copy R blocks as shells; upstream stays out or copy pointer
        if src_folder == "72_database_pooling":
            for sp in sorted(src_dir.glob("*.R")):
                copy_file(sp, dst_dir / sp.name)
            readme = src_dir / "README.md"
            if readme.is_file():
                copy_file(readme, dst_dir / "README.md")


# ---------------------------------------------------------------------------
# 7) Rewrite pipeline_runner.R paths in DST
# ---------------------------------------------------------------------------
PATH_REPLACEMENTS = [
    # renames
    ("19_segmented_cox/", "19_segmented_cox/"),
    ("37_composite_risk/", "37_composite_risk/"),
    ("40_sensitivity/", "40_sensitivity/"),
    ("70_dxa_qct/", "70_dxa_qct/"),
    # trajectory consolidation
    ("30_trajectory/07block_trajectory_creatinine_pct.R", "30_trajectory/07block_trajectory_creatinine_pct.R"),
    ("30_trajectory/08block_trajectory_wide_to_long.R", "30_trajectory/08block_trajectory_wide_to_long.R"),
    ("30_trajectory/09block_trajectory_lcmm_fit.R", "30_trajectory/09block_trajectory_lcmm_fit.R"),
    ("30_trajectory/10block_trajectory_outcome_models.R", "30_trajectory/10block_trajectory_outcome_models.R"),
    ("30_trajectory/11block_trajectory_prepare_wide_rdata.R", "30_trajectory/11block_trajectory_prepare_wide_rdata.R"),
    ("30_trajectory/12block_trajectory_lcmm_mpcmp_plot.R", "30_trajectory/12block_trajectory_lcmm_mpcmp_plot.R"),
    ("30_trajectory/13block_trajectory_lcmm_external_validate.R", "30_trajectory/13block_trajectory_lcmm_external_validate.R"),
    ("30_trajectory/14block_trajectory_outcome_adjusted.R", "30_trajectory/14block_trajectory_outcome_adjusted.R"),
    ("30_trajectory/15block_trajectory_piecewise_cox.R", "30_trajectory/15block_trajectory_piecewise_cox.R"),
    ("30_trajectory/16block_trajectory_weibull_compare.R", "30_trajectory/16block_trajectory_weibull_compare.R"),
    ("30_trajectory/17block_trajectory_jlcm_discovery_validate.R", "30_trajectory/17block_trajectory_jlcm_discovery_validate.R"),
    ("30_trajectory/18block_trajectory_km_class.R", "30_trajectory/18block_trajectory_km_class.R"),
    ("30_trajectory/19block_trajectory_dynpred_individual.R", "30_trajectory/19block_trajectory_dynpred_individual.R"),
    ("30_trajectory/20block_trajectory_subgroup_class.R", "30_trajectory/20block_trajectory_subgroup_class.R"),
    ("30_trajectory/21block_trajectory_baseline_by_class.R", "30_trajectory/21block_trajectory_baseline_by_class.R"),
    ("30_trajectory/22block_trajectory_calc_28d_index.R", "30_trajectory/22block_trajectory_calc_28d_index.R"),
    ("78_kmeans/01block_kmeans_elbow_bivar.R", "30_trajectory/23block_kmeans_elbow_bivar.R"),
    ("78_kmeans/02block_kmeans_trajectory_panels.R", "30_trajectory/24block_kmeans_trajectory_panels.R"),
    ("57_causal_forest/03block_cftraj_lcmm_fit.R", "30_trajectory/25block_cftraj_lcmm_fit.R"),
    ("57_causal_forest/08block_cftraj_lcmm_episodic.R", "30_trajectory/26block_cftraj_lcmm_episodic.R"),
    ("42_multimorbidity/01block_multimorbidity_kml3d_trajectory.R", "30_trajectory/27block_trajectory_kml3d.R"),
    ("47_competing_risk/02block_competing_lmm_trajectory.R", "30_trajectory/28block_trajectory_lmm.R"),
    ("47_competing_risk/20block_competing_trajectory_cluster.R", "30_trajectory/29block_trajectory_cluster.R"),
    # ck m shells stay referenced via run — but pipeline still needs paths; point remaining 76 to run shells
    ("00_attrition/02block_ckm_attrition_flowchart.R", "RUN_SHELL:cum_egdr_kmeans_ckm/00block_ckm_attrition_flowchart.R"),
    ("05_data_clean/09block_ckm_stroke_data_ingest.R", "RUN_SHELL:cum_egdr_kmeans_ckm/01block_ckm_stroke_data_ingest.R"),
    ("01_cumulative_exposure/01block_cum_exposure_build.R", "01_cumulative_exposure/01block_cum_exposure_build.R"),
    ("07_baseline/11block_table1_by_class_ckm.R", "RUN_SHELL:cum_egdr_kmeans_ckm/04b_block_table1_by_class_ckm.R"),
    ("14_logistic/23block_logistic_cum_index_bundle.R", "RUN_SHELL:cum_egdr_kmeans_ckm/05block_logistic_cum_index_bundle.R"),
    ("18_rcs/09block_rcs_ckm_strata_panels.R", "RUN_SHELL:cum_egdr_kmeans_ckm/06block_rcs_ckm_strata_panels.R"),
    ("40_sensitivity/07block_sensitivity_cox_mice_bundle.R", "RUN_SHELL:cum_egdr_kmeans_ckm/07block_sensitivity_cox_mice_bundle.R"),
    ("21_subgroup/18block_table3_class_subgroup_forests.R", "RUN_SHELL:cum_egdr_kmeans_ckm/08block_table3_class_subgroup_forests.R"),
    ("77_pub_export/03block_ckm_pub_finalize.R", "RUN_SHELL:cum_egdr_kmeans_ckm/09block_ckm_pub_finalize.R"),
    # environment merge — map old folders to 39_environment/sub
    ("39_environment_function/", "39_environment/prep/"),
    ("36_environment_glm/", "39_environment/glm/"),
    ("37_environment_wqs/", "39_environment/wqs/"),
    ("38_environment_bkmr/", "39_environment/bkmr/"),
    ("39_environment_qgcomp/", "39_environment/qgcomp/"),
    ("40_environment_descriptive/", "39_environment/descriptive/"),
    ("41_environment_target/", "39_environment/target/"),
    ("42_environment_single/", "39_environment/single/"),
    ("46_environment_omics/", "39_environment/omics/"),
    # full -> method family renames
    ("41_dynamic_causal/", "41_dynamic_causal/"),
    ("42_multimorbidity/", "42_multimorbidity/"),
    ("43_multimodal/", "43_multimodal/"),
    ("46_cross_lagged/", "46_cross_lagged/"),
    ("47_competing_risk/", "47_competing_risk/"),
    ("48_ai_clinical_eval/", "48_ai_clinical_eval/"),
    ("52_markov/", "52_markov/"),
    ("53_cits/", "53_cits/"),
    ("54_network_temperature/", "54_network_temperature/"),
    ("55_sem/", "55_sem/"),
    ("56_ai_medical_qa/", "56_ai_medical_qa/"),
    ("57_causal_forest/", "57_causal_forest/"),
    ("58_prepost_lmm/", "58_prepost_lmm/"),
    ("59_target_trial/", "59_target_trial/"),
    ("60_transformer/", "60_transformer/"),
    ("61_dual_change_score/", "61_dual_change_score/"),
    ("66_two_stage_cohort/", "66_two_stage_cohort/"),
    ("69_pa_lmm/", "69_pa_lmm/"),
    ("50_mr/", "50_mr/"),
    ("44_complex_network/", "44_complex_network/"),
    ("28_ml_supplementary/", "27_ml_dual/"),
]


def patch_pipeline_runner() -> None:
    print("== patch pipeline_runner.R ==")
    path = DST / "R" / "pipeline_runner.R"
    text = path.read_text(encoding="utf-8")
    # supplementary filename rename
    text = text.replace(
        "27_ml_dual/01block_supplementary_ml.R",
        "27_ml_dual/10block_supplementary_ml.R",
    )
    text = text.replace(
        'b("28_ml_supplementary/01block_supplementary_ml.R")',
        'b("27_ml_dual/10block_supplementary_ml.R")',
    )

    # RUN_SHELL: study/file -> file.path(root, "run", study, "blocks_shell", file)
    # First apply RUN_SHELL markers after replacements
    for old, new in PATH_REPLACEMENTS:
        if new.startswith("RUN_SHELL:"):
            continue
        if old in text:
            text = text.replace(old, new)
            print(f"  replace {old} -> {new}")

    # Handle RUN_SHELL entries specially in the list(...) body
    # Pattern: = b("RUN_SHELL:study/file.R")
    # We'll replace original paths that map to RUN_SHELL
    for old, new in PATH_REPLACEMENTS:
        if not new.startswith("RUN_SHELL:"):
            continue
        rel = new.split(":", 1)[1]  # study/file
        study, fname = rel.split("/", 1)
        # old still in file if not replaced
        if old not in text:
            # maybe already partially replaced
            continue
        replacement = (
            f'file.path(root, "run", "{study}", "blocks_shell", "{fname}")'
        )
        # replace b("76_.../file.R") with file.path(...)
        old_b = f'b("{old}")'
        if old_b in text:
            text = text.replace(old_b, replacement)
            print(f"  shell {old} -> run/{study}/blocks_shell/{fname}")
        else:
            text = text.replace(old, f"__SHELL__{study}/{fname}")
            print(f"  mark shell {old}")

    # fix any __SHELL__ leftovers inside b("...")
    def shell_sub(m: re.Match) -> str:
        inner = m.group(1)
        study, fname = inner.split("/", 1)
        return f'file.path(root, "run", "{study}", "blocks_shell", "{fname}")'

    text2 = re.sub(r'b\("__SHELL__([^"]+)"\)', shell_sub, text)
    text = text2

    # MR/CRM split: dual_incidence paths for mr_* files
    # After 57_dual -> need careful: we replaced folder with 43 etc already for other packs.
    # Fix 49_crm references:
    text = text.replace("49_crm/04", "50_mr/04")
    text = text.replace("49_crm/05", "50_mr/05")
    text = text.replace("49_crm/06", "50_mr/06")
    text = text.replace("49_crm/07", "50_mr/07")
    text = text.replace("49_crm/08", "50_mr/08")
    text = text.replace("49_crm/", "49_crm/")

    # 70 crm nhanes: algorithms in 49_crm; shells in run
    for shell_pat, study_file in [
        ("64_crm_nhanes_pub/02block_crm_nhanes_flowchart.R", ("crm_nhanes_mr", "02block_crm_nhanes_flowchart.R")),
        ("64_crm_nhanes_pub/08block_crm_nhanes_pub_align.R", ("crm_nhanes_mr", "08block_crm_nhanes_pub_align.R")),
        ("64_crm_nhanes_pub/11block_crm_mr_literature.R", ("crm_nhanes_mr", "11block_crm_mr_literature.R")),
        ("64_crm_nhanes_pub/12block_crm_nhanes_pub_deliverables.R", ("crm_nhanes_mr", "12block_crm_nhanes_pub_deliverables.R")),
        ("64_crm_nhanes_pub/14block_crm_nhanes_table_builders.R", ("crm_nhanes_mr", "14block_crm_nhanes_table_builders.R")),
    ]:
        old_b = f'b("{shell_pat}")'
        if old_b in text:
            st, fn = study_file
            text = text.replace(
                old_b,
                f'file.path(root, "run", "{st}", "blocks_shell", "{fn}")',
            )
    text = text.replace("64_crm_nhanes_pub/", "49_crm/")

    # 69 IPW: method files in 38_IPTW; shells in run
    for fname in (
        "01block_ipw_diabetes_exposure.R",
        "02block_ipw_flowchart.R",
        "06block_ipw_literature_targets.R",
        "07block_ipw_pub_export.R",
        "09block_ipw_jin_composite_risk.R",
        "10block_ipw_alteplase_exposure.R",
    ):
        old_b = f'b("62_ipw_diabetes_stroke/{fname}")'
        if old_b in text:
            text = text.replace(
                old_b,
                f'file.path(root, "run", "ipw_diabetes_stroke", "blocks_shell", "{fname}")',
            )
    text = text.replace("62_ipw_diabetes_stroke/", "38_IPTW/")

    # 71 transformer stroke leftovers
    text = text.replace("65_two_stage_transformer_stroke/", "60_transformer/")
    # fix tst_ prefix for files we renamed when copying from 71
    # Actually pipeline still has original filenames under 71 — we copied as tst_0N...
    # Better: also copy 71 files with original names into 67 for path stability
    # (handled below in ensure_transformer_aliases)

    # 73 nafld
    text = text.replace("67_ml_nafld_cm/", "25_ml_models/")

    # 77 gallstone -> run shells
    text = re.sub(
        r'b\("71_gallstone_nomogram/([^"]+)"\)',
        r'file.path(root, "run", "gallstone_nomogram", "blocks_shell", "\1")',
        text,
    )

    # 78 database pooling -> run shells
    text = re.sub(
        r'b\("72_database_pooling/([^"]+)"\)',
        r'file.path(root, "run", "database_pooling", "blocks_shell", "\1")',
        text,
    )

    # 79 sleep -> keep algorithms if any in Blocks; shells to run — most are method-ish; map folder
    text = text.replace("73_sleep_dyslipid/", "RUN79/")
    # For simplicity put sleep method files into a family folder
    # (created below)

    path.write_text(text, encoding="utf-8")
    print("  wrote", path)


def ensure_transformer_aliases() -> None:
    """Keep original 71 filenames inside 60_transformer for pipeline path stability."""
    dst = DST_BLOCKS / "60_transformer"
    src = SRC_BLOCKS / "65_two_stage_transformer_stroke"
    if not src.is_dir():
        return
    for sp in src.glob("*.R"):
        if any(x in sp.name for x in ("literature", "pub_export", "summary_results")):
            # shells
            shell = DST_RUN / "two_stage_transformer_stroke" / "blocks_shell"
            ensure_dir(shell)
            copy_file(sp, shell / sp.name)
            continue
        copy_file(sp, dst / sp.name)


def ensure_sleep_family_and_fix_runner() -> None:
    dst = DST_BLOCKS / "73_sleep_dyslipid"
    if dst.exists():
        shutil.rmtree(dst)
    ensure_dir(dst)
    src = SRC_BLOCKS / "73_sleep_dyslipid"
    for sp in sorted(src.glob("*.R")):
        if is_shell_filename(sp.name):
            shell = DST_RUN / "prognosis_v2" / "blocks_shell"
            ensure_dir(shell)
            copy_file(sp, shell / sp.name)
        else:
            copy_file(sp, dst / sp.name)
    path = DST / "R" / "pipeline_runner.R"
    text = path.read_text(encoding="utf-8")
    text = text.replace("RUN79/", "73_sleep_dyslipid/")
    path.write_text(text, encoding="utf-8")


def ensure_58_medication_shells() -> None:
    src = SRC_BLOCKS / "51_medication_regimen"
    shell = DST_RUN / "medication_regimen" / "blocks_shell"
    ensure_dir(shell)
    for sp in src.glob("*.R"):
        if is_shell_filename(sp.name):
            copy_file(sp, shell / sp.name)


def write_blocks_readme() -> None:
    readme = DST_BLOCKS / "README.md"
    readme.write_text(
        """# Blocks/（方法族布局）

本树由 `01Block-new-Final` **只读拷贝并重组** 生成，目标目录为仓库根 `01Block/`。

- **只放可复用方法族**；族目录下并列变体（对齐 `07_baseline`）。
- **文献/课题壳**（ingest / flowchart / pub_finalize / literature_validate / phases）在 `run/<study>/blocks_shell/`。
- `register_block` 名称尽量与 Final 保持一致；路径映射见 `R/pipeline_runner.R`。

重新生成：`python3 scripts/migrate_blocks_to_method_families.py`
""",
        encoding="utf-8",
    )


def main() -> None:
    ensure_dir(DST_BLOCKS)
    ensure_dir(DST_RUN)
    build_keep_and_renames()
    build_ml_dual()
    build_trajectory()
    build_environment()
    build_expanded_families()
    copy_shells_to_run()
    ensure_transformer_aliases()
    ensure_sleep_family_and_fix_runner()
    ensure_58_medication_shells()
    # copy 70 shells explicitly
    src70 = SRC_BLOCKS / "64_crm_nhanes_pub"
    shell70 = DST_RUN / "crm_nhanes_mr" / "blocks_shell"
    ensure_dir(shell70)
    for sp in src70.glob("*.R"):
        if is_shell_filename(sp.name) or "table_builders" in sp.name or "pub_align" in sp.name:
            copy_file(sp, shell70 / sp.name)
    # 69 shells
    src69 = SRC_BLOCKS / "62_ipw_diabetes_stroke"
    shell69 = DST_RUN / "ipw_diabetes_stroke" / "blocks_shell"
    ensure_dir(shell69)
    for sp in src69.glob("*.R"):
        if sp.name not in {p.name for p in (DST_BLOCKS / "38_IPTW").glob("*.R")}:
            # copy study-specific not already in 34
            if any(x in sp.name for x in ("flowchart", "literature", "pub_export", "exposure", "jin_composite")):
                copy_file(sp, shell69 / sp.name)

    patch_pipeline_runner()
    # re-apply sleep fix after patch (patch may have run before sleep folder)
    ensure_sleep_family_and_fix_runner()
    write_blocks_readme()

    # summary
    dirs = sorted([p.name for p in DST_BLOCKS.iterdir() if p.is_dir()])
    print("\n== DST Blocks dirs (%d) ==" % len(dirs))
    for d in dirs:
        n = len(list((DST_BLOCKS / d).rglob("*.R")))
        print(f"  {d}: {n} R")


if __name__ == "__main__":
    main()
