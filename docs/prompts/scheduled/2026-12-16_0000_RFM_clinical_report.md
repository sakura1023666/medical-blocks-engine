# 预约开跑：RFM 临床出厂报告（2026-12-16 00:00）

严格按 `docs/prompts/aiya_clinical_report_v2_entry.txt` + `Aiya-clinical-report-v2` + `aiya-report-after-midterm` 全链，**禁止跳步**。

## 本项目参数（尖括号已填）

- **指标**：仅 RFM（Relative Fat Mass）；一指标一包
- **133 分析源**：`/mnt/g/02block_result/10_osteoporosis/cum_egdr_kmeans_41654871/by_index/【success】RFM/summary_results/`
- **客户**：vivili（项目信息.md）；中期封面曾用故墙时以项目信息为准同步
- **案例 PMID**：`41654871`（config `literature_pmid`；必引 C5）
- **34 报告工程**：**禁止写入既有 `426 vivili`（那是 HbA1c_HDL_C 已出厂包）**。开跑时在 `Clinical/Project/` 新建下一编号目录，例如 `<新号> vivili-RFM/` 或按门户编号规则取号，一指标一工程
- **开跑时刻**：2026-12-16 00:00
- **Cursor Goal**：已创建，目标含本全链；到点从本文件 + `docs/prompts/aiya_clinical_report_v2_entry.txt` 开干

## 硬顺序

0 API 探测（7010/p6 + GLM）→ 失败即停  
1 同步 summary_results 白名单到 34  
2 第1步 01方法与纳排  
3 第2步审计环至 P0=0 + `check_step2_p0_reaudit.py`  
4 第2B 600dpi  
5 第3–14 + `check_clinical_report_p6_gate.py`  
6 fix-doc-properties + WPS 提醒
