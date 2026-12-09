#!/usr/bin/env python3
"""Thin CLI → Blocks/78…/scripts/eval_icuaaki_rlos_mae_cluster_auroc.py

ICUAKI units pack: Table S10 (RLoS MAE/strata/deciles) + Table S11 (patient-cluster AUROC)
+ Figure S2. Does not retrain. Does not rewrite Table 1–4 / S1–S9 cells.

Example (29 server paths):

  python run/dbpool/run_icuaaki_rlos_cluster_supp.py \\
    --root /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/Output_database_pooling_units \\
    --blended /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/blendedlos_icuaaki_units \\
    --cohort /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/cohort_source \\
    --out /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/summary_results_units
"""
from __future__ import annotations

import runpy
import sys
from pathlib import Path


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    script = (
        root
        / "Blocks"
        / "78_database_pooling_full"
        / "scripts"
        / "eval_icuaaki_rlos_mae_cluster_auroc.py"
    )
    if not script.is_file():
        print(f"missing {script}", file=sys.stderr)
        return 2
    # Forward argv after this wrapper's name so argparse in the block script works.
    sys.argv = [str(script), *sys.argv[1:]]
    runpy.run_path(str(script), run_name="__main__")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
