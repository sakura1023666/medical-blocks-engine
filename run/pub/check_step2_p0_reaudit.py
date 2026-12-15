#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""第2步 P0 修回后独立复审硬门控（全项目；用户 2026-12-15）。

修完分析/报告侧 P0 后，必须有 34 独立 GLM 增量复审落盘，且最新一轮写明 P0=0，
才允许进 2B / 第3步 / md2docx。禁止只用「本侧闭环记录」冒充复审清零。

踩坑加固（357 魏魏魏神马 2026-12-14）：
- 不得用「第2步_独立复审_GLM.md」短 stub（仅 P0_CLEAR=YES）放行
- 不得用「第2步_P0裁决_闭环写作侧.md」冒充独立复审
- 必须有 `第2步_R*增量复审*.md`（或等价 R 轮次名）且达到最低证据篇幅

用法:
  python run/pub/check_step2_p0_reaudit.py --project "/path/to/802 绮红"
退出码: 0=PASS；2=FAIL（无复审或仍有 P0）
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


REAUDIT_GLOBS = (
    "第2步_R*增量复审*.md",
    "第2步_R*.md",
    "work/第2步_R*增量复审*.md",
    "work/第2步_R*.md",
    "交付报告/第2步_R*增量复审*.md",
    "交付报告/第2步_R*.md",
)

# Never treat these as independent re-audit pass tokens
BANNED_NAME_SUBSTR = (
    "闭环写作侧",
    "P0裁决_闭环",
    "P0闭环记录",
    "写作侧",
)

P0_CLEAR = re.compile(
    r"(P0\s*=\s*0|P0=0|无\s*P0|仍存\s*P0[^\n]{0,40}\n\s*无\b|P0\s*清零|P0_CLEAR\s*=\s*YES)",
    re.I,
)
P0_OPEN = re.compile(
    r"(P0\s*>\s*0|P0=\s*[1-9]|仍存\s*P0[^\n]{0,80}P0-\d|终点[^\n]{0,40}停)",
    re.I,
)

# Minimum substance: stub like 357 (~700B / <25 lines / only CLEAR flag) must FAIL
MIN_BYTES = 2500
MIN_LINES = 40
MIN_EVIDENCE_HITS = 2
EVIDENCE_PAT = re.compile(
    r"(证据|实测|pdftotext|openpyxl|Table|Figure|xlsx|Methods|Numbers_Master|md5|逐格|对照)",
    re.I,
)


def find_reaudits(root: Path) -> list[Path]:
    hits: list[Path] = []
    for pat in REAUDIT_GLOBS:
        hits.extend(root.glob(pat))
    uniq = {p.resolve(): p for p in hits if p.is_file()}
    # drop banned names even if they somehow match R*
    out = []
    for p in uniq.values():
        name = p.name
        if any(b in name for b in BANNED_NAME_SUBSTR):
            continue
        # require R + digit somewhere (R6 / R7 / R06)
        if not re.search(r"R\d+", name, re.I):
            continue
        out.append(p)
    return sorted(out, key=lambda p: p.stat().st_mtime, reverse=True)


def latest_closure_ok(text: str) -> tuple[bool, str]:
    """Return (ok, reason). Prefer explicit P0=0 / 仍存P0=无 over stale open wording."""
    m = re.search(r"##\s*仍存\s*P0.*?(?=##|\Z)", text, re.S | re.I)
    if m:
        sec = m.group(0)
        if re.search(r"^\s*无\s*$", sec, re.M) or re.search(
            r"仍存\s*P0[^\n]*无", sec
        ):
            return True, "仍存P0节=无"
        if re.search(r"P0-\d", sec):
            return False, "仍存P0节仍有 P0-ID"
    if P0_CLEAR.search(text) and not re.search(
        r"P0=\s*[1-9].{0,30}停", text
    ):
        ends = list(re.finditer(r"##\s*终点.*", text, re.S | re.I))
        if ends:
            tail = ends[-1].group(0)[:500]
            if re.search(r"P0\s*=\s*0|可续|P0_CLEAR\s*=\s*YES", tail, re.I) and not re.search(
                r"P0=\s*[1-9]|停\s*$", tail, re.M
            ):
                return True, "终点节 P0=0"
            if re.search(r"停", tail) and re.search(r"P0", tail):
                return False, "终点节仍停"
        return True, "文中含 P0=0/清零"
    if P0_OPEN.search(text):
        return False, "文中仍有未清 P0/停点"
    return False, "未找到 P0=0 明确结论"


def substance_ok(path: Path, text: str) -> tuple[bool, str]:
    n_bytes = path.stat().st_size
    n_lines = text.count("\n") + (1 if text and not text.endswith("\n") else 0)
    hits = len(EVIDENCE_PAT.findall(text))
    if n_bytes < MIN_BYTES:
        return False, f"复审过短({n_bytes}B<{MIN_BYTES}B)，疑短 stub 冒充清零"
    if n_lines < MIN_LINES:
        return False, f"复审行数过少({n_lines}<{MIN_LINES})，须含证据级复核"
    if hits < MIN_EVIDENCE_HITS:
        return False, f"复审证据词过少({hits}<{MIN_EVIDENCE_HITS})，禁止只写 P0_CLEAR=YES"
    return True, f"substance ok bytes={n_bytes} lines={n_lines} evidence_hits={hits}"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--project", required=True, help="34 临床报告项目根")
    args = ap.parse_args()
    root = Path(args.project).expanduser().resolve()
    if not root.is_dir():
        print(f"FAIL: project not a directory: {root}", file=sys.stderr)
        return 2

    # Hard reject: writing-side closure alone
    banned_present = []
    for pat in ("第2步_P0裁决_闭环*.md", "第2步_P0闭环记录*.md", "*闭环写作侧*.md"):
        banned_present.extend(root.glob(pat))
    files = find_reaudits(root)
    if not files:
        extra = ""
        stub = list(root.glob("第2步_*复审*.md")) + list(root.glob("第2步_独立复审*.md"))
        if stub:
            extra = (
                f" 发现非门控命名复审件 {[p.name for p in stub]}——"
                "须落盘为「第2步_R6增量复审_YYYYMMDD.md」等 R 轮次名，且含证据正文。"
            )
        if banned_present:
            extra += (
                f" 仅有写作侧闭环 {[p.name for p in banned_present]} 不能放行。"
            )
        print(
            "FAIL: 未找到合格第2步独立复审落盘（第2步_R*增量复审*.md）。"
            "修 P0 后必须再调 34 GLM 复审直至 P0=0，禁止只用闭环记录/短 stub 放行。"
            + extra,
            file=sys.stderr,
        )
        return 2

    latest = files[0]
    text = latest.read_text(encoding="utf-8", errors="replace")
    sub_ok, sub_reason = substance_ok(latest, text)
    print(f"latest_reaudit: {latest}")
    print(f"mtime: {latest.stat().st_mtime}")
    print(f"substance: ok={sub_ok} reason={sub_reason}")
    if not sub_ok:
        print(
            f"FAIL: {sub_reason}。357 类短 stub（仅 P0_CLEAR=YES）一律不放行。",
            file=sys.stderr,
        )
        return 2

    ok, reason = latest_closure_ok(text)
    print(f"parse: ok={ok} reason={reason}")
    if not ok:
        print(
            "FAIL: 最新复审未达 P0=0。修回后必须继续 R(n+1) 直到清零，不得进 2B/第3步/md2docx。",
            file=sys.stderr,
        )
        return 2

    if banned_present:
        print(
            f"NOTE: 写作侧闭环存在 {[p.name for p in banned_present]}；"
            "放行仅依据最新 R* 增量复审，不以闭环记录为准。"
        )

    print("PASS: step2 independent re-audit P0=0")
    return 0


if __name__ == "__main__":
    sys.exit(main())
