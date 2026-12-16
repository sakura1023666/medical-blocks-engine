# 357 魏魏魏神马 · HHR 脓毒症多时点死亡（MIMIC-IV + eICU）交付说明

## 包结构
- `资料01-Report/`：中英文稿 + `Methods_software_versions.txt`
- `资料02-Figures/`：Figure 1–4、S1–S3（pdf/png/tiff）+ `Figure_Legends.txt` + `image_information/`
- `资料03-Tables/`：Table 1–2、S1–S6（xlsx）
- `资料04-Endnote/`：参考文献库
- `资料05-原始数据/`：`D04_dabiao.RData`、`D04_dabiao_eICU.RData`、上游 baseline/survival
- `资料06-参考案例文献/`：模板文献
- `STROBE_checklist.md`：STROBE 条目位置

## 复现要点
1. 暴露：`HHR = Hematocrit(%) / Hemoglobin(g/dL)`；四分位 type-7 切点；Combined = Q1/Q4 × SOFA≥5（SOFA 缺失计 Low）。
2. 推断：MICE m=5 + Rubin；主文 Model III。
3. 引擎重绘入口（Medical Blocks）：`run/sepsis_jin_prognosis/redraw_jin_fig_s1_flowchart.R`；Fig4：`R/compose_jin_mediation_fig4.R`（须 mediation checkpoint）。
4. PhysioNet：患者级衍生表仅限持证接收方；见稿内 Data availability。

## 关键脚本（引擎仓库，按需提供）
- `run/sepsis_jin_prognosis/redraw_jin_fig_s1_flowchart.R`
- `R/compose_jin_mediation_fig4.R`
- `run/sepsis_jin_prognosis/finalize_jin_index_delivery.R`
