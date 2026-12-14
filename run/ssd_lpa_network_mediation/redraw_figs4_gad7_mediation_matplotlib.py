#!/usr/bin/env python3
"""Figure S4 — GAD-7 comorbidity mediation path (not CSM cognitive main text)."""
from __future__ import annotations

import importlib.util
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPEC = HERE / "redraw_fig4_mediation_matplotlib.py"

# Load fig4 module as template then override paths/SPECS
spec = importlib.util.spec_from_file_location("fig4mod", SPEC)
mod = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(mod)

mod.OUT_PDF = mod.PROJ / "summary_results/Figures/pdf/Figure S4. GAD-7 comorbidity mediation path.pdf"
mod.OUT_MD = mod.PROJ / "summary_results/Figures/image_information/Figure S4. GAD-7 comorbidity mediation path.md"
mod.SPECS = [{"panel": "A", "m": "GAD7", "mlab": "GAD-7", "spot": "C3"}]

# Patch md title after main()
_old_main = mod.main


def main():
    _old_main()
    md = mod.OUT_MD
    if md.exists():
        text = md.read_text(encoding="utf-8")
        text = text.replace("# Figure 4. Mediation path diagram", "# Figure S4. GAD-7 comorbidity mediation path")
        text = text.replace("主文两面板", "补充图（GAD-7 共病路径，非主文 CSM 认知路径）。主文两面板")
        md.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
