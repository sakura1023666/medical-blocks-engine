#!/usr/bin/env python3
"""Clinical report /p6/ exit gate (802 lessons). Exit 0 only if all hard checks PASS."""
from __future__ import annotations
import argparse, re, sys
from pathlib import Path

def die(msg: str) -> None:
    print(f"FAIL: {msg}")
    sys.exit(1)

def ok(msg: str) -> None:
    print(f"PASS: {msg}")

def expand_table_s(text: str, patterns) -> set[int]:
    nums: set[int] = set()
    for pat in patterns:
        for m in re.finditer(pat, text):
            g = m.groups()
            if len(g) >= 2 and g[1]:
                nums.update(range(int(g[0]), int(g[1]) + 1))
            else:
                nums.add(int(g[0]))
    return nums

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", required=True)
    args = ap.parse_args()
    P = Path(args.project)
    if not P.is_dir():
        die(f"project not found: {P}")

    # pack
    packs = [p for p in P.iterdir() if p.is_dir() and "老师-交付-" in p.name]
    if not packs:
        die("missing 客户名老师-交付-* pack")
    pack = packs[0]
    allowed = {
        "资料01-Report", "资料02-Figures", "资料03-Tables", "资料04-Endnote",
        "资料05-原始数据", "资料06-参考案例文献", "资料07-临床研究SCI写作模版.pptx",
        "TRIPOD_checklist.md", "STROBE_checklist.md",
    }
    # allow spaced pptx variant
    root = {p.name for p in pack.iterdir()}
    # normalize pptx name variants
    extra = []
    for name in root:
        if name in allowed:
            continue
        if re.match(r"资料07\s*-\s*临床研究SCI写作模版\.pptx$", name):
            continue
        if name.startswith("_"):
            continue
        extra.append(name)
    if extra:
        die(f"pack root extra (not template): {extra}")
    for d in ["资料01-Report", "资料02-Figures", "资料03-Tables", "资料04-Endnote", "资料05-原始数据", "资料06-参考案例文献"]:
        if not (pack / d).is_dir():
            die(f"missing {d}")
    raw05 = pack / "资料05-原始数据"
    bad_raw = [p.name for p in raw05.iterdir() if re.search(r"flowchart[_-]?attrition", p.name, re.I)]
    if bad_raw:
        die(f"资料05 must not contain attrition ledger: {bad_raw}")
    if (pack / "资料02-Figures" / "image_information").exists():
        die("资料02 must not contain image_information")
    for sub in ["pdf", "png", "tiff"]:
        if not (pack / "资料02-Figures" / sub).is_dir():
            die(f"missing 资料02/{sub}")
    if not list((pack / "资料04-Endnote").glob("*.nbib")):
        die("资料04-Endnote missing nbib")
    if not list((pack / "资料01-Report").glob("*.docx")):
        die("资料01 missing docx")
    # forbid duplicate wrong dirs
    for bad in ["资料04-参考文献", "资料06-案例文献"]:
        if (pack / bad).exists():
            die(f"forbidden dir {bad}")
    for bad in ["Methods_statistical_analysis.md", "Methods_software_versions.txt"]:
        if (pack / bad).exists():
            die(f"Methods_* must not sit at pack root: {bad}")
    ok(f"pack structure ({pack.name})")

    # TRIPOD/STROBE not shell
    checklists = list(pack.glob("TRIPOD*.md")) + list(pack.glob("STROBE*.md"))
    if not checklists:
        die("pack root missing TRIPOD/STROBE checklist")
    if max(p.stat().st_size for p in checklists) < 400:
        die("TRIPOD/STROBE checklist shell (<400B)")
    ok("checklist non-shell")

    # legends
    leg = pack / "资料02-Figures" / "Figure_Legends.txt"
    if not leg.exists() or leg.stat().st_size < 200:
        die("Figure_Legends.txt missing or too short")
    if not leg.read_text(encoding="utf-8", errors="ignore").lstrip().startswith("Figure Legends"):
        die("Figure_Legends first line must be 'Figure Legends'")
    ok("Figure_Legends")

    # tables continuous + no letter suffix
    tabs = list((pack / "资料03-Tables").glob("Table*.xlsx"))
    if any(re.search(r"Table S\d+[A-Za-z]|2B", p.name) for p in tabs):
        die("letter-suffix / 2B table filenames forbidden")
    snums = sorted({int(m.group(1)) for p in tabs for m in [re.search(r"Table S(\d+)", p.name)] if m})
    if snums:
        gaps = [i for i in range(1, max(snums) + 1) if i not in snums]
        if gaps:
            die(f"Table S gaps: {gaps}")
    ok(f"Table S continuous {snums[:3]}..{snums[-1:] if snums else []}")

    # step2 reaudit helper if present
    for cand in [
        P / ".." / ".." / "Project_files" / "check_step2_p0_reaudit.py",
        Path("/home/ps/Project/Report/Clinical/Project_files/check_step2_p0_reaudit.py"),
    ]:
        if cand.exists():
            import subprocess
            r = subprocess.run([sys.executable, str(cand), "--project", str(P)], capture_output=True, text=True)
            if r.returncode != 0:
                die("check_step2_p0_reaudit failed:\n" + (r.stdout or r.stderr)[-500:])
            ok("step2 reaudit gate")
            break

    # 10b must have A-G sections and size
    dr = P / "交付报告"
    b10 = dr / "第10b步_全面自检报告.md"
    if not b10.exists() or b10.stat().st_size < 800:
        die("第10b步_全面自检报告.md missing or thin (<800B)")
    t10 = b10.read_text(encoding="utf-8", errors="ignore")
    for layer in ["### A", "### B", "### C", "### D", "### E", "### F", "### G"]:
        if layer not in t10 and f"## {layer[-1]}" not in t10:
            # allow ### A · 
            if not re.search(rf"###\s*{layer[-1]}\b", t10):
                die(f"10b missing layer {layer[-1]}")
    if re.search(r"\bFAIL\b", t10) and "总评：PASS" not in t10 and "**总评：PASS**" not in t10:
        # soft: if any FAIL section and not overall PASS
        if "**总评：FAIL**" in t10 or "总评：FAIL" in t10:
            die("10b overall FAIL")
    ok("10b A–G present")

    # step13 substantial
    s13 = P / "第13步_客户交付包检查-修改方案.md"
    if not s13.exists():
        s13 = dr / "第13步_客户交付包检查-修改方案.md"
    if not s13.exists() or s13.stat().st_size < 800:
        die("第13步方案 missing or thin (<800B)")
    t13 = s13.read_text(encoding="utf-8", errors="ignore")
    if "P0" not in t13 or "建议" not in t13:
        die("第13步 must include P0/建议 structure")
    ok("step13 substantial")

    # EN/CN table S cite coverage vs files
    en = None
    en_path = None
    for cand in [P / "审校版_docx转换稿.md", dr / "第10步_审校版冻结.md"]:
        if cand.exists():
            en_path = cand
            en = cand.read_text(encoding="utf-8", errors="ignore")
            break
    zh = None
    for cand in [P / "审校版_docx转换稿_CN.md", dr / "第7步_中文全文稿.md"]:
        if cand.exists():
            zh = cand.read_text(encoding="utf-8", errors="ignore")
            break

    # Title Page must match 417 / 母本八要素（802 二次踩坑：gate PASS≠版式对齐）
    if en:
        head = en[:4000]
        if "Running title" in head and "Running head" not in head:
            die("Title Page uses Running title; must be Running head (417)")
        if "Running head" not in head:
            die("Title Page missing Running head")
        if not re.search(r"Running head:.*\(\s*\d+\s*characters?\s*\)", head, re.I):
            die("Running head must include (N characters) count")
        if "[[CONFIRM" in head or "AUTHOR_INPUT_NEEDED" in head:
            die("Title Page still has [[CONFIRM]] / AUTHOR_INPUT; use [to be inserted at submission]")
        if re.search(r"Corresponding author", head, re.I) and "Correspondence" not in head:
            die("Title Page: use Correspondence (not Corresponding author)")
        def has_field(label: str) -> bool:
            return bool(
                re.search(rf"\*\*{re.escape(label)}\*\*\s*:", head)
                or re.search(rf"(?m)^{re.escape(label)}\s*:", head)
                or f"{label}:" in head
            )

        for label in [
            "Authors",
            "Correspondence",
            "Trial registration",
            "Summary",
            "Tables and figures",
            "Word count",
        ]:
            if not has_field(label):
                die(f"Title Page missing 417 field: {label}")
        if "[to be inserted at submission]" not in head:
            die("Title Page Authors/Correspondence must use [to be inserted at submission]")
        ok("EN Title Page 417 fields")

    if en and snums:
        en_ts = expand_table_s(en, [r"Tables? S(\d+)[\u2013\-–]S?(\d+)", r"Table S(\d+)(?!\d)"])
        miss = sorted(set(snums) - en_ts)
        if miss:
            die(f"EN manuscript missing Table S cites for files: {miss}")
        ok("EN cites all Table S files")
    if zh and snums:
        zh_ts = expand_table_s(zh, [r"表S(\d+)[\u2013\-–]S?(\d+)", r"表S(\d+)(?!\d)"])
        miss = sorted(set(snums) - zh_ts)
        if miss:
            die(f"CN manuscript missing 表S cites for files: {miss}")
        ok("CN cites all Table S files")

    # thin step shells
    for name, minb in [
        ("第3步_文献检索与证据整理.md", 300),
        ("第8步_定稿配套.md", 200),
        ("待作者确认清单.md", 200),
    ]:
        f = dr / name
        if f.exists() and f.stat().st_size < minb:
            die(f"{name} too thin (<{minb}B)")
    ok("key step artifacts min size")

    # author list 4 fixed
    conf = dr / "待作者确认清单.md"
    if conf.exists():
        ct = conf.read_text(encoding="utf-8", errors="ignore")
        for tok in ["ORCID", "Funding", "Competing", "AI"]:
            if tok not in ct and tok.lower() not in ct.lower():
                die(f"待作者确认清单 missing {tok}")
        ok("author confirmation 4 fixed tokens")

    print("PASS: clinical report /p6/ gate all hard checks")

if __name__ == "__main__":
    main()
