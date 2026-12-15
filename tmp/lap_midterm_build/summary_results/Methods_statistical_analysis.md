# Statistical analysis

## Study design and cohort

Cross-sectional analysis of diabetes mellitus (Yes/No) in NHANES with external validation in CHARLS. Adults aged ≥20 years were eligible. The analytic sample followed the study flowchart (Figure 1). For NHANES, descriptive tables and association models used the complex survey design (strata, PSU, and weight `new Weight`). Unweighted participant counts are reported with weighted percentages where labelled.

## Exposure

Lipid accumulation product (LAP) was calculated as:

- Men: LAP = (waist circumference [cm] − 65) × triglycerides [mg/dL] / 88.57
- Women: LAP = (waist circumference [cm] − 58) × triglycerides [mg/dL] / 88.57

LAP entered models as a continuous variable and as quartiles (lowest quartile = reference). Tests for trend used the numeric quartile score. Survey weights for NHANES used fasting-preferred `WTSAF2YR`/`WTSAF4YR` with MEC fallback when fasting weight was missing; explicit zero fasting weights were treated as non-positive (analytic N = 45,035 after weight alignment).

## Outcome

The binary outcome was diabetes status (Yes vs No) as defined in the study extraction table.

## Missing data

Missing covariates were handled with multiple imputation by chained equations (m = 5, CART/PMM as configured). Logistic regression estimates were pooled across imputations with Rubin’s rules. Operational steps (feature selection, RCS/SHAP plots, descriptive tables) used the first completed dataset.

## Association analyses

Survey-weighted logistic regression estimated odds ratios (ORs) with 95% confidence intervals. Model 1 and Model 2 covariates are those named in the main regression table footnotes. Restricted cubic splines described dose–response. Subgroup forests estimated the highest-versus-lowest quartile contrast within strata on the full analytic sample (forest N = stratum totals; Age cutoff 65 years).

## Machine learning

Participants were split into training and internal validation sets for supervised prediction of diabetes. Feature selection (LASSO) and candidate classifiers followed the study ML blocks. The primary reported model used the highest validation AUC; SHAP explanations followed the study SHAP rule. External validation used CHARLS. Discrimination, calibration, and related metrics are reported in the performance tables.

## Publication display and numeric formatting

Publication tables and figures omit programming underscores in display labels and use a Times New Roman (Times-family) serif typeface. Effect estimates (OR/HR and confidence intervals) are reported to three decimal places. P values use a fixed three-decimal style (with `<0.001` / `>0.999` as needed). Descriptive statistics use up to three decimals with trailing zeros trimmed. Large integers use thousands separators.

## Software

Analyses were performed in **R** (version recorded in `Methods_software_versions.txt`). Key packages included mice, survey, rms, glmnet, pROC, forestploter, ggplot2, patchwork, openxlsx, and car. Package versions at finalize are listed in `Methods_software_versions.txt`.
