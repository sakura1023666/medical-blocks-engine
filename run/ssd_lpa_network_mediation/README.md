# SSD LPA × 心理网络 × 平行竞争中介

- 客户：王玉贤  
- 文献方法源：Ma 2026 *Acta Psychologica*（PMID 42214160）— 对抗阅读 `paper_060`  
- 决策树：`Decisiontree/decision_tree_ssd_lpa_network_mediation.md`  
- 数据：`G:/02block_result/63_SSD/LPA_Network_Mediaton_42214160/data/201804_complete.csv`（N=699）

## 方法块落点（禁止大杂烩目录）

| 步骤 | Block / 引擎 |
|---|---|
| 量表计分（李克特映射） | `Blocks/02_data_clean/03block_psychometrics_scale_score.R` |
| LPA / poLCA（DAS1–12） | `Blocks/83_latent_profile/01block_latent_profile_tidylpa.R` |
| WHO-DAS 六域剖面图 | `Blocks/83_latent_profile/02block_latent_profile_domain_profiles.R` |
| CFA 区分效度 | `Blocks/62_sem_chain_mediation_full/10block_sem_cfa_discriminant.R` |
| 多组路径 SEM | `Blocks/62_sem_chain_mediation_full/11block_sem_multigroup_path.R` |
| 分离单中介（Table 6） | `Blocks/20_mediation/14block_parallel_competing_mediation.R` |
| 真平行联合 SEM（S1A / S6） | `Blocks/20_mediation/20block_parallel_path_sem.R` |
| 按剖面分层网络估计 | `Blocks/50_complex_network/06block_complex_network_profile_batch.R` |
| LCA 三栏网络图 Fig2 | `Blocks/50_complex_network/10block_complex_network_lca_panels.R` |
| 中心性面板 Fig3 | `Blocks/50_complex_network/11block_complex_network_centrality_panels.R` |
| ROC + DCA | `Blocks/13_roc/03block_clinical_threshold_dca.R` |
| 中介路径图（matplotlib） | `python/mediation/draw_dual_path_diagram.py` |
| 发表收口 / 表 rebuild | `R/ssd_lpa_network_mediation_pub.R` + `R/ssd_lpa_network_mediation/` |
| xlsx Excel 可打开清洗 | `R/pub_xlsx_tools/xlsx_sanitize_excel_openable.py` |

`run/ssd_lpa_network_mediation/` **只保留**：主入口、finalize、以及指向 Blocks/R/python 的薄 CLI。

## 运行

```bash
"/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  run/ssd_lpa_network_mediation/run_ssd_lpa_network_mediation.R
```

冒烟（少 bootstrap）：

```bash
SSD_MED_SIMS=50 SSD_NET_BOOTS=20 SMOKE_NO_FEISHU=1 \
  "/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" \
  run/ssd_lpa_network_mediation/run_ssd_lpa_network_mediation.R
```

Config：`configs/study_ssd_lpa_network_mediation/config_ssd_lpa_network_mediation.R`

## 门控提醒

1. LPA 重扫 K；极小类 `min_class_n=80` / `min_class_prop=0.05`  
2. 剖面 n 过小 → 该层网络跳过  
3. 中介调整集预声明：age/sex/education/marriage/income/livingsite  
4. **主文中介 = 分离单中介**（`parallel_competing_mediation`）；**H3/S6 = 真平行 SEM**（`parallel_path_sem`）— 禁止混称  
5. 横断面：Methods 禁止写成已证因果  

## 发表收口

`run_ssd_lpa_network_mediation.R` 成功后调用 `ssd_finalize_summary_delivery()`（`R/ssd_lpa_network_mediation_pub.R`）。

手工：

```bash
Rscript run/ssd_lpa_network_mediation/finalize_ssd_summary_delivery.R
```

P0 返工入口（引擎逻辑在 `R/ssd_lpa_network_mediation/repair_p0_pub_consistency.R`）：

```bash
Rscript run/ssd_lpa_network_mediation/repair_p0_pub_consistency.R
```
