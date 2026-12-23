# CHARLS 新发 CMM × METS-IR / FI × 两波 k-means

文献：Liu 2026 Cardiovasc Diabetol，DOI 10.1186/s12933-026-03467-8。

地基：发病 + 方法目录后缀（入库 `05_data_clean`，k-means `78_kmeans`，Cox `13_cox`，ROC `16_roc`，收口 `77_pub_export`）。旧 CKM 卒中课题入口仍是 `run/cum_egdr_kmeans_ckm/`。

## 入口

```text
"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  run/cum_kmeans_cmm_metsir_fi/run_cum_kmeans_cmm_metsir_fi_batch.R \
  --config "G:/02block_result/71_CMM/cum_egdr_kmeans_v2/configs/config_cum_kmeans_cmm_metsir_fi_batch.R" \
  --shared-only

"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  run/cum_kmeans_cmm_metsir_fi/run_cum_kmeans_cmm_metsir_fi_batch.R \
  --config "G:/02block_result/71_CMM/cum_egdr_kmeans_v2/configs/config_cum_kmeans_cmm_metsir_fi_batch.R" \
  --workers auto --no-skip
```

Windows R 读 `G:/` 与 `E:/`。决策树：`Decisiontree/decision_tree_cum_kmeans_cmm_metsir_fi.md`。
