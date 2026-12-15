# Statistical analysis

## Study design and cohort

This was a prognostic survival analysis of colorectal cancer overall survival (OS) in a single-centre cohort (CRC Single). Follow-up time was OS Months with event indicator Death (Dead vs Alive).

The analytic cohort comprised **n = 611** participants drawn from the study extract plus **98 real supplemental cases** from the same centre that were retained for analysis (audit list in `Data/_supplement98_exclusions.csv`; none dropped). No laboratory extreme-value exclusions were applied in this analysis round (zero rows dropped; Figure 1 therefore shows starting n = analytic n = 611). Figure 1 forks by 60-month vital status (Expired n = 206; Alive n = 405).

**Primary analysis used the 60-month OS horizon.** The 36-month OS horizon was a **pre-specified sensitivity analysis** on the **same 611 persons**, using the **same training/validation membership** and the **same multiple-imputation fit** as the primary analysis; only survival truncation at 36 months (and the feature set selected under that truncated outcome) differed. Baseline Table 1 stratifies by 60-month vital status (Alive n = 405; Dead n = 206); Table S10 repeats baseline stratified by 36-month vital status (Alive n = 441; Dead n = 170). Table S4 reports training/validation balance under the **primary (60-month–locked) split**.

## Exposure and outcome

This study is a multivariable prediction model without a single causal exposure. All eligible clinical candidates entered screening.

Variables retained after selection for the **primary 60-month** analysis were: Age, CA199, LYM, M Stage, T Stage, TNM Stage. Continuous selected predictors were summarised with Cox models (continuous and quartile forms; lowest quartile as reference; Table 2), Kaplan–Meier curves (Figure 3), restricted cubic splines (Figure 2), and an Age subgroup forest (Figure 6) as descriptive association displays (not causal exposure effects).

Primary machine-learning **discrimination** used bootstrap time-dependent AUC and C-index at the 60-month horizon (Tables 3–4, S7; Figures 4–5, S2). The validation-preferred learner for SHAP was chosen by **validation bootstrap C-index only** (XGBoost-Cox). Calibration (Brier score; calibration intercept/slope; Platt-calibrated curves in Figures S2/S9) is reported separately and was **not** used to choose the preferred model; see Limitations.

For the **36-month sensitivity** analysis, retained features were: Age, CA199, LYM, M Stage, NLR, TNM Stage, Tumor Size cm (Tables S11–S13; Figures S3–S7). SHAP explains the validation-preferred model for 36-month OS by the same C-index rule (Ridge-Cox).

## Missing data

Missing covariates were handled with multiple imputation by chained equations (method = cart; m = 5; maxit = 5; seed = 1234). The outcome column was held out of the imputation data and reattached afterwards, so it was not imputed and did not enter the predictor matrix. The imputation model was fit on the training set and applied to the held-out validation set. The **primary 60-month split and MICE fit were locked and reused** for the 36-month sensitivity run so that covariate completed datasets remain aligned across horizons. Cox regression estimates were pooled across imputations with Rubin's rules. Operational steps (feature selection, KM/RCS/SHAP plots, descriptive tables) used the first completed dataset. Imputation diagnostics for the locked split are reported in Tables S1–S2.

## Feature screening

Feature screening on the training set used, in order: (1) univariate Cox with P < 0.05 on reported coefficients/levels; (2) correlation/VIF filtering; (3) LASSO-Cox; (4) a hard Kaplan–Meier Log-rank gate (P < 0.05; continuous variables by quartiles, categorical variables by observed levels). Age was not force-included. CRP was excluded a priori from the candidate pool.

Under this chain, variables that were univariate-significant at any reported level entered the VIF pool; **N Stage was univariate-significant but was removed at the VIF/LASSO stage** (collinearity with TNM Stage). **T Stage entered the univariate pool** because at least one level coefficient met P < 0.05 in the training UV table (including a residual coded level later treated as missing in Table 1 display scrubbing) and subsequently passed VIF, LASSO, and the KM Log-rank gate (KM P for T Stage < 0.05). Final 60-month removals at the KM gate were Hypertension, ALB, and PLR; 36-month KM-gate removals were ALB and PLR.

## Association analyses

Cox models reported hazard ratios (HRs) with 95% confidence intervals among selected predictors. Across all continuous-feature sections, Model 1 used the fixed covariate set Age + Sex and Model 2 used Age + Sex + TNM Stage (**most-adjusted** clinical set for this table; not a claim of a fully adjusted causal model). The section predictor was omitted from covariates (Age sections therefore adjust for Sex [± TNM Stage] only). Continuous ML predictors were not entered as mutual covariates. The same fixed covariate rule was applied in both the 60-month primary Table 2 and the 36-month sensitivity Table S11.

For Age continuous and CA199 continuous in Table 2, Crude and Model 1 HR, 95% CI, and P are identical at three decimal places because Model 1 adds only Sex and the Sex adjustment is negligible at the reported precision.

## Machine learning

Participants (n = 611) were randomly split into training and validation sets (validation n = 154; seed = 42; stratified on the **primary 60-month** event indicator). That membership was **locked for the 36-month sensitivity analysis** so that sensitivity differs only by outcome truncation and re-selection under the truncated endpoint—not by an independent split or a second MICE fit.

Six survival learners were trained at each horizon. Primary comparative **discrimination** used validation bootstrap C-index at 60 months. Bootstrap time-dependent AUC, C-index, and Brier score are in Tables S7/S16; calibration intercept/slope on the validation set are in Tables S9/S18; Platt-calibrated curves are in Figures S2/S9 (curves are drawn after Platt scaling of predicted risk for display—intercept/slope tables remain the numeric calibration summary).

XGBoost-Cox showed high training discrimination with **markedly higher Brier scores (~0.81–0.87)** than other learners and validation calibration slopes far from 1 (Tables S7/S9). These calibration results are reported in full; the “validation-preferred” label for SHAP refers to **discrimination (C-index) only** and does not imply acceptable calibration.

SHAP explains the C-index–preferred model on the validation set. Staging factors (M/T/TNM Stage) may show near-zero mean |SHAP| or NA on waterfall panels when the learner assigns negligible contribution after encoding; SHAP panels are interpreted alongside the discrimination-preferred model statement and do not redefine the selected feature list.

## Reporting digits

Hazard ratios with 95% confidence intervals and time-dependent AUC/C-index are reported to three decimal places. P values use a fixed three-decimal display in association tables (values < 0.001 shown as < 0.001). Counts use thousands separators where applicable. Display labels omit programming underscores; publication fonts use Times New Roman (or Times-compatible embedded serif).

## Limitations

Single-centre prediction modelling; estimates are for risk stratification and feature interpretation, not causal inference. The analytic file includes 98 real supplemental cases from the same centre; follow-up definitions for that block are documented in the data audit files. Preferred ML models were selected by validation discrimination; **calibration for tree-based learners (especially XGBoost-Cox) was poor** and should not be over-interpreted. SHAP staging contributions near zero/NA reflect model usage after encoding, not a change in the screening list. 36-month results are sensitivity analyses under locked split/imputation; absolute performance is expected to be lower with fewer events.

## Software

Analyses were performed in **R version 4.5.1 (2025-06-13 ucrt)** (x86_64-w64-mingw32). Key packages and roles:

| Package | Version | Role |
|---------|---------|------|
| mice | 3.18.0 | Multiple imputation (m=5; Rubin pool for Cox) |
| survival | 3.8.9 | Cox proportional hazards / Kaplan-Meier |
| glmnet | 5.0 | LASSO-Cox / penalized Cox |
| xgboost | 1.7.11.1 | XGBoost-Cox |
| randomForestSRC | 3.4.1 | Random survival forest |
| rms | 8.0.0 | Restricted cubic splines |
| pROC | 1.18.5 | Time-dependent ROC / AUC |
| forestploter | 1.1.3 | Subgroup forest plots |
| ggplot2 | 4.0.3 | Publication figures |
| patchwork | 1.3.1 | Multi-panel layout |
| openxlsx | 4.2.8 | SCI three-line tables |
| car | 3.1.3 | Variance inflation factors |

Publication tables use the engine SCI three-line xlsx entry. Figures are exported under Figures/pdf and Figures/image_information.

Package versions at finalize: see Methods_software_versions.txt.

