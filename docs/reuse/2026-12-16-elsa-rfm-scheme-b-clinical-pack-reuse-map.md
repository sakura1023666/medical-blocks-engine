# 复用地图：ELSA RFM Scheme B + 故墙临床包（2026-12-16）

## 分析侧（Medical Blocks）

| 能力 | 落点 | 勿再 |
|---|---|---|
| BRI/RFM/LAP 双波写入宽表 | `R/literature_ckm_cum_egdr.R` → `ckm_elsa_append_dualwave_bri_rfm_lap`；`run/cum_egdr_kmeans_ckm/prepare_elsa_add_bri_rfm_lap.R` | `/tmp` 抄公式；LAP 女截距 85 |
| RFM 无 Gender 调整 | `configs/cum_egdr_kmeans/config_cum_kmeans_elsa_osteoporosis_batch.R` → `force_adjust_by_index$RFM` | 手改 Table2 脚注却不改 config |
| Methods 自动 Scheme B | `ckm_stroke_elsa_methods_statistical_lines`（Gender 不在 M2/M3 时写 Primary estimand） | 课题手写 Methods 段长期分叉 |
| 发表 rebuild | `rebuild_publication_elsa_osteoporosis.R --index RFM` | 结果目录 hotfix xlsx |
| Block 加载 | `Blocks/76/.../00common_ckm_helpers.R` | 各块自行 source 分叉 |

## 临床报告侧（34 Project）

| 能力 | 落点 | 勿再 |
|---|---|---|
| 客户号 | `项目信息.md`（故墙=400） | 串 407/802 |
| 包结构 | `客户名老师-交付-库名` 对齐 417；唯一一份 | `-1`/`-4` 多副本 |
| Fig1 锚点 | md2docx：Methods 内、前段含 `Figure 1` | 落 Title page |
| 资料05 | 仅本课题库基线+结局 | ELSA 包塞 HRS |
| 门控 | `check_clinical_report_p6_gate.py --project …` 退出 0 + 对开 417 实核 | gate PASS 却版式不对仍交 |
| 第2步 | wx04 + nature-statistics/figure | Flash 文本包速写 |

## 本对话已删临时件（模式）

- 本机 `/tmp/400_*`、`/tmp/rfm_*`、写作草稿 md
- 仓库根误放的中期 PDF
- 34 `/tmp/fix_docprops.py`、写作中间稿；ABORT/错包进 `_archive`

铁律文件：`cum_egdr_kmeans_pub_reuse.mdc`、`clinical_report_p6_gate.mdc`、`clinical_report_step2_wx04_nature_only.mdc`
