#!/usr/bin/env python3
"""Remap dual-db ML manuscript table citations to unique sequential numbers."""
from __future__ import annotations

import re
import sys
from pathlib import Path

WWI_LIKE = {"WWI", "Conicity"}
DUAL_LOGI = {"RFM", "BRI", "ePWV"}

# old untagged number -> new, applied high to low via placeholders
MAP_WWI_MAIN = {5: 6, 4: 5, 3: 4, 2: 3}  # Table 1 stays NHANES baseline
MAP_DUAL_MAIN = {5: 7, 4: 6, 3: 5, 2: 3}
MAP_S = {11: 12, 10: 11, 9: 10, 8: 9, 7: 8, 6: 7, 5: 6, 4: 5, 3: 4, 2: 3}

TAGGED = {
    "WWI": {
        "Table 1-CHARLS": "Table 2-CHARLS",
        "Table 2-NHANES": "Table 3-NHANES",
        "Table 3-NHANES": "Table 4-NHANES",
        "Table 4-NHANES": "Table 5-NHANES",
        "Table 5-CHARLS": "Table 6-CHARLS",
        "Table S1-CHARLS": "Table S2-CHARLS",
        "Table S2-NHANES": "Table S3-NHANES",
        "Table S3-CHARLS": "Table S4-CHARLS",
        "Table S4-NHANES": "Table S5-NHANES",
        "Table S5-NHANES": "Table S6-NHANES",
        "Table S6-NHANES": "Table S7-NHANES",
        "Table S7-NHANES": "Table S8-NHANES",
        "Table S8-NHANES": "Table S9-NHANES",
        "Table S9-NHANES": "Table S10-NHANES",
        "Table S10-NHANES": "Table S11-NHANES",
        "Table S11-NHANES": "Table S12-NHANES",
    },
}


def tagged_map(ix: str) -> dict[str, str]:
    if ix in WWI_LIKE:
        m = dict(TAGGED["WWI"])
        # Conicity filenames follow the same role shift as WWI
        return m
    return {
        "Table 1-CHARLS": "Table 2-CHARLS",
        "Table 2-NHANES": "Table 3-NHANES",
        "Table 2-CHARLS": "Table 4-CHARLS",
        "Table 3-NHANES": "Table 5-NHANES",
        "Table 4-NHANES": "Table 6-NHANES",
        "Table 5-CHARLS": "Table 7-CHARLS",
        "Table S1-CHARLS": "Table S2-CHARLS",
        "Table S2-NHANES": "Table S3-NHANES",
        "Table S3-CHARLS": "Table S4-CHARLS",
        "Table S4-NHANES": "Table S5-NHANES",
        "Table S5-NHANES": "Table S6-NHANES",
        "Table S6-NHANES": "Table S7-NHANES",
        "Table S7-NHANES": "Table S8-NHANES",
        "Table S8-NHANES": "Table S9-NHANES",
        "Table S9-NHANES": "Table S10-NHANES",
        "Table S10-NHANES": "Table S11-NHANES",
        "Table S11-NHANES": "Table S12-NHANES",
    }


PHRASES_WWI = [
    (
        "Table 1 presents baseline characteristics by cataract status in the two cohorts.",
        "Table 1 presents NHANES baseline characteristics and Table 2 presents CHARLS external-validation baseline characteristics, both by cataract status.",
    ),
    (
        "Table 1 呈现两个队列按白内障状态分组的基线特征。",
        "Table 1 呈现 NHANES 基线特征，Table 2 呈现 CHARLS 外验队列基线特征，均按白内障状态分组。",
    ),
    ("In CHARLS (Table 1)", "In CHARLS (Table 2)"),
    ("CHARLS 中(Table 1", "CHARLS 中(Table 2"),
    ("CHARLS中(Table 1", "CHARLS中(Table 2"),
    ("In NHANES (Table 2)", "In NHANES (Table 3)"),
    ("NHANES 中(Table 2", "NHANES 中(Table 3"),
    (
        "Table 3 reports the training set, Table 4 the internal validation set, and Table 5 the external validation cohort.",
        "Table 4 reports the training set, Table 5 the internal validation set, and Table 6 the external validation cohort.",
    ),
    (
        "Table S1 shows that baseline characteristics were consistent before and after multiple imputation in both the NHANES training set and the CHARLS external validation set.",
        "Table S1 shows that baseline characteristics were consistent before and after multiple imputation in the NHANES training set, and Table S2 shows the corresponding CHARLS external-validation comparison.",
    ),
    ("Table 3 报告训练集,Table 4 报告内部验证集,Table 5 报告外部验证队列。",
     "Table 4 报告训练集,Table 5 报告内部验证集,Table 6 报告外部验证队列。"),
    ("主文 Tables 1–5,补充 Tables S1–S11;Tables 1 与 S1 按两个数据库分别提供",
     "主文 Tables 1–6,补充 Tables S1–S12;主表与附表均按数据库顺延且表号全局唯一"),
    ("两数据库共用同一 S 编号的补充表代表同一分析角色在各自数据库中的实现,而非同一数据库内的重复编号。",
     "补充表按分析角色与数据库顺延编号,同一目录内不重复使用同一 S 号。"),
    ("Table S1 显示两库插补前后基线特征保持一致(NHANES 训练集与 CHARLS 外部验证集)。",
     "Table S1 显示 NHANES 训练集插补前后基线特征保持一致,Table S2 给出 CHARLS 外部验证集的对应比较。"),
    ("Tables S6–S8", "Tables S7–S9"),
    ("Tables S6-S8", "Tables S7-S9"),
    ("Tables S9–S11", "Tables S10–S12"),
    ("Tables S9-S11", "Tables S10-S12"),
    ("Tables 1–5", "Tables 1–6"),
    ("Table 1–Table 5", "Table 1–Table 6"),
    ("Tables S1–S11", "Tables S1–S12"),
    ("Tables S1-S11", "Tables S1-S12"),
]

PHRASES_DUAL = [
    (
        "Table 1 presents baseline characteristics by cataract status in the two cohorts.",
        "Table 1 presents NHANES baseline characteristics and Table 2 presents CHARLS external-validation baseline characteristics, both by cataract status.",
    ),
    ("In CHARLS (Table 1)", "In CHARLS (Table 2)"),
    ("CHARLS 中(Table 1", "CHARLS 中(Table 2"),
    ("In NHANES (Table 2)", "In NHANES (Table 3)"),
    ("In CHARLS (Table 2)", "In CHARLS (Table 4)"),
    (
        "Table 3 reports the training set, Table 4 the internal validation set, and Table 5 the external validation cohort.",
        "Table 5 reports the training set, Table 6 the internal validation set, and Table 7 the external validation cohort.",
    ),
    (
        "Table S1 shows that baseline characteristics were consistent before and after multiple imputation in both the NHANES training set and the CHARLS external validation set.",
        "Table S1 shows that baseline characteristics were consistent before and after multiple imputation in the NHANES training set, and Table S2 shows the corresponding CHARLS external-validation comparison.",
    ),
    ("**Tables and figures:** 7 main tables (Table 1–Table 5), 12 supplementary tables (Table S1–Table S11), and 8 figures",
     "**Tables and figures:** 7 main tables (Table 1–Table 7), 12 supplementary tables (Table S1–Table S12), and 8 figures"),
    ("两数据库共用同一 S 编号的补充表代表同一分析角色在各自数据库中的实现,而非同一数据库内的重复编号。",
     "补充表按分析角色与数据库顺延编号,同一目录内不重复使用同一 S 号。"),
    ("Tables S6–S8", "Tables S7–S9"),
    ("Tables S6-S8", "Tables S7-S9"),
    ("Tables S9–S11", "Tables S10–S12"),
    ("Tables S9-S11", "Tables S10-S12"),
    ("Tables 3–5", "Tables 5–7"),
    ("Tables 1–5", "Tables 1–7"),
    ("Table 1–Table 5", "Table 1–Table 7"),
    ("Tables S1–S11", "Tables S1–S12"),
    ("Tables S1-S11", "Tables S1-S12"),
]


def protect_replace_numbers(text: str, ix: str) -> str:
    main_map = MAP_WWI_MAIN if ix in WWI_LIKE else MAP_DUAL_MAIN
    # placeholders high to low
    for old, new in sorted(MAP_S.items(), reverse=True):
        text = re.sub(rf"\bTable S{old}\b", f"@@S{new}@@", text)
        text = re.sub(rf"\bTables S{old}\b", f"@@SS{new}@@", text)
        text = re.sub(rf"表 S{old}\b", f"@@CS{new}@@", text)
    for old, new in sorted(main_map.items(), reverse=True):
        text = re.sub(rf"\bTable {old}\b", f"@@T{new}@@", text)
        text = re.sub(rf"\bTables {old}\b", f"@@TT{new}@@", text)
        text = re.sub(rf"表 {old}\b", f"@@CT{new}@@", text)
    text = text.replace("@@", "")
    # restore by removing leftover marker letters? we used @@S12@@ -> after replace @@ becomes S12
    # Wait: "@@S12@@".replace("@@","") => "S12" missing "Table ". BUG
    return text


def remap_text(text: str, ix: str) -> str:
    # tagged names first, longest first
    items = sorted(tagged_map(ix).items(), key=lambda kv: -len(kv[0]))
    # two-phase tagged to avoid Table 2-NHANES -> Table 3 then Table 3-NHANES -> Table 4
    for i, (old, new) in enumerate(items):
        text = text.replace(old, f"@@TAG{i}@@")
    for i, (old, new) in enumerate(items):
        text = text.replace(f"@@TAG{i}@@", new)

    phrases = list(PHRASES_WWI if ix in WWI_LIKE else PHRASES_DUAL)
    # protect remaining S/main ranges before per-number remap
    if ix in WWI_LIKE:
        phrases.extend([
            ("Tables 3–5", "Tables 4–6"),
            ("Tables 3-5", "Tables 4-6"),
        ])
    phrases.sort(key=lambda kv: -len(kv[0]))
    holders = []
    for i, (old, new) in enumerate(phrases):
        if old in text:
            token = f"@@PH{i}@@"
            text = text.replace(old, token)
            holders.append((token, new))

    main_map = MAP_WWI_MAIN if ix in WWI_LIKE else MAP_DUAL_MAIN
    for old, new in sorted(MAP_S.items(), reverse=True):
        text = re.sub(rf"Tables S{old}(?![-\d])", f"@@SUPS{new}@@", text)
        text = re.sub(rf"Table S{old}(?![-\d])", f"@@SUP{new}@@", text)
        text = re.sub(rf"表 ?S{old}(?![-\d])", f"@@CSUP{new}@@", text)
    for old, new in sorted(main_map.items(), reverse=True):
        text = re.sub(rf"(?<!S)Table {old}(?![-\d])", f"@@MAIN{new}@@", text)
        text = re.sub(rf"表 ?{old}(?![-\d])", f"@@CMAIN{new}@@", text)
    for n in range(1, 20):
        text = text.replace(f"@@SUPS{n}@@", f"Tables S{n}")
        text = text.replace(f"@@SUP{n}@@", f"Table S{n}")
        text = text.replace(f"@@CSUP{n}@@", f"表 S{n}")
        text = text.replace(f"@@MAIN{n}@@", f"Table {n}")
        text = text.replace(f"@@CMAIN{n}@@", f"表 {n}")
    for token, new in holders:
        text = text.replace(token, new)
    return text


SKIP_NAMES = {
    "进度账本.md",
    "修改记录_changelog.md",
}


def iter_md(root: Path):
    for p in root.rglob("*.md"):
        if p.name in SKIP_NAMES or p.name == "Methods_statistical_analysis.md":
            continue
        if p.name.startswith("第2步_"):
            continue
        yield p


def main() -> int:
    jobs = [
        ("WWI", Path("/home/ps/Project/Report/Clinical/Project/46 白内障 张墩墩/WWI")),
        ("RFM", Path("/home/ps/Project/Report/Clinical/Project/40395549 张墩墩 白内障/RFM")),
        ("BRI", Path("/home/ps/Project/Report/Clinical/Project/40395549 张墩墩 白内障/BRI")),
        ("Conicity", Path("/home/ps/Project/Report/Clinical/Project/40395549 张墩墩 白内障/Conicity")),
        ("ePWV", Path("/home/ps/Project/Report/Clinical/Project/40395549 张墩墩 白内障/ePWV")),
    ]
    n = 0
    for ix, root in jobs:
        if not root.exists():
            print("MISSING", root)
            continue
        for fp in iter_md(root):
            old = fp.read_text(encoding="utf-8")
            new = remap_text(old, ix)
            if new != old:
                fp.write_text(new, encoding="utf-8")
                n += 1
                print("patched", ix, fp)
    print("patched_files", n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
