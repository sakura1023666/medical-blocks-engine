# Nature statistics QC — ICUAKI 4DB units TPC
Date: 2026-12-04
Input: /mnt/sda/BlendedICU/data/icuaaki_4db_20261106/summary_results_units

## Scope
Re-audit after P0-1…P0-7 repair (chain N, equal-n S2, clip pipeline, hour-5, MAPE survivors, software versions, Table S9).

## Study design readout
- Multi-DB pooling TPC multitask (ICU mortality + RLoS) on KDIGO DN=1 ICU-AKI, units-harmonized BlendedICU extract (AmsterdamUMC / MIMIC-IV / eICU / HiRID).
- Analytic N = 65,346 stays (Table 1); extract DN=1 = 65,449 with documented assembly drop 103 (<0.2%).
- Independent unit for AUROC CI: ICU stay; MAPE: true ICU survivors (mortality=0).

## P0 checklist (this round)
| ID | Issue | Status | Evidence |
|----|-------|--------|----------|
| P0-1 | Extract→analytic chain undocumented | PASS | Methods states 65,449→65,346 with ready-label + missing-hourly counts |
| P0-2 | S2 equal-n 6,087 vs HiRID 2,198 | PASS | S2 title: total training N=6,087; per-database cap=1,540 (not 6,087/DB) |
| P0-3 | Clip vs q5/q95 contradiction | PASS | Methods + S1 footnote: physio clip → train q5/q95 → scale → \|scaled\|>4 |
| P0-4 | hour-5 missing from Methods | PASS | Methods Time zero section + Fig1 step 3 |
| P0-5 | MAPE predicted vs true survivors | PASS | Methods/T3/S6: true ICU survivors (mortality label=0); no predicted survivors |
| P0-6 | Software versions empty | PASS | torch 2.8.0+cu128 / CUDA 12.8 + numpy/pandas/sklearn/scipy/matplotlib/openpyxl versions |
| P0-7 | Feature inventory missing | PASS | Table S9 (53 dynamic + 4 static); Cr/UO excluded; Methods cites S9 |

## Residual notes (not P0)
- P1: Table 3 MAPE bootstrap footnote says 10,000 while CSA S6 uses 2,000 — both disclosed in-table; Methods now defers to table footnotes.
- P1: Midterm PDF predates this Methods rewrite; rebuild midterm after this pass if delivering Chinese midterm today.
- Fig1 box 7 rewritten away from “predicted alive” (was clinical-output gating language).

## Verdict
**PASS** — listed P0-1…P0-7 cleared on delivery root. Engine prevent-recurrence: `dbpool_pub_p0_assert.py` + finalize hook + `repair_icuaaki_units_p0_gate.py`.
