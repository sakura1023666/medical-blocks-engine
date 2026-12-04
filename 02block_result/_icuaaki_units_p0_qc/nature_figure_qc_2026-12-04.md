# Nature figure QC — ICUAKI 4DB units TPC
Date: 2026-12-04
Input: summary_results_units/Figures

## Delivery layout
- pdf/: Figure 1–5 + Figure S1 (6 PDFs)
- image_information/: matching stems only (ghost External validation AUROC.md removed)
- Default PDF-only (no png/tiff required)

## Checks
| Check | Result |
|-------|--------|
| Fig1 hour-5 text | PASS (`Predict from hour 5` present) |
| Fig1 no predicted alive/survivors | PASS |
| Fig1 md structure 图面说明/分析上下文 | PASS (rewritten) |
| Panel A/B roles | PASS (pipeline vs four strategies) |
| Ghost image_information | PASS (removed) |
| Raster-only PDF | Not re-audited with pypdf this pass; Fig1 redrawn as vector matplotlib |

## Verdict
**PASS** for P0 figure issues tied to hour-5 / MAPE wording. Full collision audit of dense panels not re-run (no forestploter in this pack).
