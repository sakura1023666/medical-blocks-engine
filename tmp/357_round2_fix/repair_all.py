#!/usr/bin/env python3
"""357 round-2 remaining B/D fixes — surgical edits on local pack mirror."""
from __future__ import annotations

import re
import shutil
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

import openpyxl
from openpyxl.styles import Font, Alignment

ROOT = Path("/mnt/e/01block/01Block-new-Final/tmp/357_round2_fix")
TAB = ROOT / "资料03-Tables"
REP = ROOT / "资料01-Report"
W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
TIMES = Font(name="Times New Roman", size=10, italic=True)


def append_footnote(ws, text: str) -> None:
    r = ws.max_row + 1
    cell = ws.cell(r, 1, text)
    cell.font = TIMES
    cell.alignment = Alignment(wrap_text=True, vertical="top")


def fix_b3_eicu_subgroup() -> None:
    note = (
        "‡ Diabetes = YES Combined-group estimates are numerically unstable due to sparse strata "
        "(quasi-complete separation); interpret with caution. Cells marked NE‡ were replaced for "
        "publication readability (raw Cox point estimates exceeded 1e7)."
    )
    for p in sorted(TAB.glob("Table S*-eICU. Subgroup*.xlsx")):
        wb = openpyxl.load_workbook(p)
        ws = wb.active
        # Diabetes YES row typically row 13
        for r in range(1, ws.max_row + 1):
            a = ws.cell(r, 1).value
            if a is None:
                continue
            if str(a).strip().upper() == "YES" and r > 1:
                prev = ws.cell(r - 1, 1).value
                if prev and "Diabetes" in str(prev):
                    for c in range(2, ws.max_column + 1):
                        v = ws.cell(r, c).value
                        if v is None:
                            continue
                        s = str(v)
                        # huge HR cells
                        m = re.match(r"^([\d.]+)", s.replace(",", ""))
                        if m and float(m.group(1)) > 1000:
                            ws.cell(r, c).value = "NE‡"
                    break
        # avoid duplicate footnote
        blob = " ".join(str(ws.cell(i, 1).value or "") for i in range(1, ws.max_row + 1))
        if "numerically unstable" not in blob:
            append_footnote(ws, note)
        wb.save(p)
        print("B3", p.name)


def fix_b7_table1() -> None:
    note = (
        "Type 1 and Type 2 diabetes subtype counts may sum above total Diabetes mellitus because "
        "coding definitions can overlap (patients meeting both subtype flags are counted in each subtype row)."
    )
    for p in [TAB / "Table 1-MIMIC. Patients' characteristics.xlsx",
              TAB / "Table 1-eICU. Patients' characteristics.xlsx"]:
        wb = openpyxl.load_workbook(p)
        ws = wb.active
        blob = " ".join(str(ws.cell(i, 1).value or "") for i in range(1, ws.max_row + 1))
        if "subtype counts may sum" not in blob:
            append_footnote(ws, note)
        wb.save(p)
        print("B7", p.name)


def fix_d6_sheet_names() -> None:
    for p in TAB.glob("*.xlsx"):
        wb = openpyxl.load_workbook(p)
        changed = False
        for name in list(wb.sheetnames):
            if name != "Table":
                ws = wb[name]
                ws.title = "Table"
                changed = True
        if changed:
            wb.save(p)
            print("D6 renamed", p.name, "-> Table")


def replace_in_docx(path: Path, mapping: dict[str, str]) -> int:
    bak = path.with_suffix(path.suffix + ".bak_round2fix")
    if not bak.exists():
        shutil.copy2(path, bak)
    with zipfile.ZipFile(path) as z:
        xml = z.read("word/document.xml")
        other = {n: z.read(n) for n in z.namelist() if n != "word/document.xml"}
    root = ET.fromstring(xml)
    nchg = 0
    for para in root.iter(W + "p"):
        nodes = list(para.iter(W + "t"))
        if not nodes:
            continue
        full = "".join([(n.text or "") for n in nodes])
        new = full
        for a, b in mapping.items():
            if a in new:
                c = new.count(a)
                new = new.replace(a, b)
                nchg += c
        if new != full:
            nodes[0].text = new
            for n in nodes[1:]:
                n.text = ""
    new_xml = ET.tostring(root, encoding="utf-8", xml_declaration=True)
    tmp = path.with_suffix(".tmp.docx")
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED) as z:
        z.writestr("word/document.xml", new_xml)
        for n, data in other.items():
            z.writestr(n, data)
    tmp.replace(path)
    return nchg


def word_count_body(path: Path) -> tuple[int, int]:
    with zipfile.ZipFile(path) as z:
        root = ET.fromstring(z.read("word/document.xml"))
    paras = []
    for para in root.iter(W + "p"):
        s = "".join([(t.text or "") for t in para.iter(W + "t")]).strip()
        if s:
            paras.append(s)
    # EN structure
    if "Introduction" in paras and "Declarations" in paras:
        i0 = paras.index("Introduction")
        i1 = paras.index("Declarations")
        body = "\n".join(paras[i0:i1])
        ia = paras.index("Abstract")
        ik = next(i for i, s in enumerate(paras) if s.startswith("Keywords"))
        ab = "\n".join(paras[ia + 1 : ik])
        return len(body.split()), len(ab.split())
    return 0, 0


def fix_docx() -> None:
    en = REP / "Association of the hematocrit-to-hemoglobin ratio with multi-horizon all-cause mortality in adults with sepsis.docx"
    zh = REP / "红细胞压积与血红蛋白比值与脓毒症成人多时点全因死亡的关联.docx"
    bw, aw = word_count_body(en)
    # round to reported style
    en_map = {
        "Word count: 4,724 words (Introduction–Discussion); 348 words (Abstract)":
            f"Word count: {bw:,} words (Introduction–Discussion); {aw:,} words (Abstract)",
        "Missing-data guidance [7],[9].":
            "Missing-data handling followed MICE guidance for multiply imputed analyses [7],[9].",
        "Keywords: sepsis; hematocrit-to-hemoglobin ratio; HHR; SOFA; mortality; intensive care unit; dual-database cohort":
            "Keywords: sepsis; hematocrit-to-hemoglobin ratio; HHR; SOFA; mortality; intensive care unit",
        "Data availability: MIMIC-IV and eICU-CRD are available to credentialed researchers via PhysioNet. Derived analytic tables and code are available from the corresponding author upon reasonable request.":
            "Data availability: MIMIC-IV and eICU-CRD are available to credentialed researchers via PhysioNet (credentialed access and Data Use Agreement required). This delivery package also includes derived analytic tables (including D04_dabiao / D04_dabiao_eICU) for the contracted analysis; recipients must hold valid PhysioNet credentials before retaining patient-level derivatives, and should destroy them when the project ends unless separately authorized.",
        "SUPPLEMENTARY MATERIAL\nTable 1-MIMIC. Patients' characteristics":
            "SUPPLEMENTARY MATERIAL",  # handled below via multi-step
    }
    # Fix supplementary list: remove main Table1/2 lines by rewriting block via sequential replaces
    n = replace_in_docx(en, en_map)
    # Remove main tables from SUPPLEMENTARY list
    n += replace_in_docx(
        en,
        {
            "Table 1-MIMIC. Patients' characteristics\n": "",
            "Table 1-eICU. Patients' characteristics\n": "",
            "Table 2-MIMIC. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality\n": "",
            "Table 2-eICU. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality\n": "",
        },
    )
    print("EN docx replacements", n, "wordcount", bw, aw)

    zh_map = {
        f"字数: 4,724 词(引言–讨论);摘要 348 词":
            f"字数: {bw:,} 词(引言–讨论);摘要 {aw:,} 词",
        "可支持脓毒症患者的床旁风险分层。 ---":
            "可支持脓毒症患者的床旁风险分层。",
        "Missing-data guidance [7],[9].":
            "缺失数据处理遵循多重插补（MICE）相关指导原则 [7],[9]。",
        "红细胞比容与血红蛋白比值":
            "红细胞压积与血红蛋白比值",
        "较高的HHR——红细胞比容相对血红蛋白升高":
            "较高的HHR——红细胞压积相对血红蛋白升高",
        "红细胞比容相对血红蛋白浓度偏高":
            "红细胞压积相对血红蛋白浓度偏高",
        "我们的设计遵循方法学模板[1]，并与其他危重症 HHR/血常规比值报告方向一致 [14],[15],[16]的比值暴露×SOFA分层框架，该模板将常规血液比值暴露与器官功能障碍分层及预测展示相结合。":
            "我们的设计遵循方法学模板[1]中的比值暴露×SOFA分层框架，并与其他危重症 HHR/血常规比值报告方向一致[14],[15],[16]；该模板将常规血液比值暴露与器官功能障碍分层及预测展示相结合。",
        "数据可用性(Data availability): MIMIC-IV 与 eICU-CRD 可向具备 PhysioNet 凭证的研究者开放。衍生分析表与代码可应通讯作者合理请求提供。":
            "数据可用性(Data availability): MIMIC-IV 与 eICU-CRD 可向具备 PhysioNet 凭证的研究者开放（须持有效凭证并签署数据使用协议）。本交付包另含课题约定的衍生分析表（含 D04_dabiao / D04_dabiao_eICU）；接收方须具备 PhysioNet 资质方可留存患者级衍生数据，项目结束后应销毁，除非另有授权。",
        "关键词: 脓毒症；红细胞压积与血红蛋白比值；HHR；SOFA；死亡率；重症监护病房；双数据库队列":
            "关键词: 脓毒症；红细胞压积与血红蛋白比值；HHR；SOFA；死亡率；重症监护病房",
    }
    n2 = replace_in_docx(zh, zh_map)
    print("ZH docx replacements", n2)

    # Expand ZH supplementary section if too short — append after 补充材料 header content via replace of next short line if needed
    with zipfile.ZipFile(zh) as z:
        root = ET.fromstring(z.read("word/document.xml"))
    paras = ["".join([(t.text or "") for t in para.iter(W + "t")]) for para in root.iter(W + "p")]
    paras = [p for p in paras if p.strip()]
    if "补充材料" in paras:
        i = paras.index("补充材料")
        nxt = paras[i + 1] if i + 1 < len(paras) else ""
        if "Table S1" not in nxt and len(nxt) < 80:
            # replace that short overview with full list
            old = nxt
            new = (
                "Table S1–S3：HHR×SOFA 联合分组亚组分析（院内/30 天/365 天；分库）；"
                "Table S4：Model III 进一步调整连续 SOFA 的敏感性分析（分库）；"
                "Table S5：列线图各时点最终特征；Table S6：HHR 经血 pH 中介的 bootstrap 汇总；"
                "Figure S1：纳入排除流程图；Figure S2：按 HHR 四分位的 Kaplan–Meier 曲线（分时点）；"
                "Figure S3：列线图校准曲线。"
            )
            n3 = replace_in_docx(zh, {old: new})
            print("ZH supp expand", n3, "old", old[:60])


def write_readme_and_versions() -> None:
    readme = ROOT / "README_delivery.md"
    readme.write_text(
        """# 357 魏魏魏神马 · HHR 脓毒症多时点死亡（MIMIC-IV + eICU）交付说明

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
""",
        encoding="utf-8",
    )
    ver = ROOT / "Methods_software_versions.txt"
    ver.write_text(
        """Methods software versions
Project: 357 Wei (HHR sepsis multi-horizon mortality; MIMIC-IV + eICU)
Updated: 2026-12-16

R version 4.6.1 (2026-06-24) — as cited in manuscript Methods.

Key packages (manuscript Methods):
survival 3.8.6
survminer 0.5.2
mice 3.19.0
rms 8.1.1
ggplot2 4.0.4
dplyr 1.2.1
shapviz 0.10.3
fastshap 0.1.1
mediation 4.5.1   # NOTE: CRAN stable public tag commonly listed as 4.5.0 (2019); 4.5.1 is the version string reported by the analysis environment / manuscript. If re-running, replace this file with sessionInfo() and sync Methods.
openxlsx 4.2.8.1

Also used for figures/tables delivery tooling (as applicable):
grid / gridExtra (base/recommended)
""",
        encoding="utf-8",
    )
    shutil.copy2(ver, REP / "Methods_software_versions.txt")
    print("wrote README + versions")


def fix_strobe_legends() -> None:
    strobe = ROOT / "STROBE_checklist.md"
    text = strobe.read_text(encoding="utf-8")
    text = text.replace(
        "第7步_润色稿_全稿 Title+Abstract",
        "资料01-Report/*.docx（Title + Abstract）",
    )
    strobe.write_text(text, encoding="utf-8")
    leg = ROOT / "资料02-Figures" / "Figure_Legends.txt"
    t = leg.read_text(encoding="utf-8")
    # D4/D8 clarifications
    if "Figure S2." in t and "landmark" not in t.lower():
        t = t.replace(
            "Figure S2. Kaplan–Meier curves by HHR quartile (per mortality horizon).",
            "Figure S2. Kaplan–Meier curves by HHR quartile (per mortality horizon). "
            "eICU 30-/365-day panels use hospital-stay landmark censoring (see Methods).",
        )
    if "Figure S3." in t and "panel labels" not in t.lower():
        t = t.replace(
            "Figure S3. Calibration curves of the logistic nomograms.",
            "Figure S3. Calibration curves of the logistic nomograms "
            "(database sections A–C; within each section, panels are In-hospital / 30-day / 365-day).",
        )
    leg.write_text(t, encoding="utf-8")
    print("STROBE + legends updated")


def main() -> None:
    fix_b3_eicu_subgroup()
    fix_b7_table1()
    fix_d6_sheet_names()
    fix_docx()
    write_readme_and_versions()
    fix_strobe_legends()
    print("DONE local repairs")


if __name__ == "__main__":
    main()
