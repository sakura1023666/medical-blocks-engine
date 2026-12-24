#!/usr/bin/env python3
"""Surgical display scrub for published xlsx (全项目交付收口).

- underscores -> spaces; strip/replace CJK
- force Times New Roman on all cell/style fonts (pub_times_new_roman)
- publication digits (same contract as R/utils.R pub_format_* / pub_digits_consistency):
  OR/HR/beta/VIF and their CIs: EST_DIGITS decimal places (default 3; Lai competing-risk 2)
  P: 3 decimal places; P<0.001 -> <0.001; P>0.999 -> >0.999; bare 0 is not a P
  percentages in n (%): 1 decimal place
  integer counts stored as N.0 / N.00: integer with thousands separator

Preserves styles via openpyxl after stripping dangling drawings.
Usage:
  python3 python/pub_xlsx_scrub_display.py path.xlsx [path2.xlsx ...]
  python3 python/pub_xlsx_scrub_display.py --dir Tables/
  python3 python/pub_xlsx_scrub_display.py --dir Tables/ --times-only
"""
from __future__ import annotations

import argparse
import html
import os
import re
import sys
from pathlib import Path

CJK_RE = re.compile(r"[\u4e00-\u9fff]")
# Literal HTML entities dumped into cells (e.g. "&lt;0.001") → real "<0.001"
ENTITY_RE = re.compile(r"&(?:lt|gt|amp|quot|apos|#\d{1,7}|#x[0-9a-fA-F]{1,6});", re.I)

# Longest-first phrase map (Chinese -> English)
DICT = [
    (
        "无 Acute Renal Failure 列；eICU 队列依赖上游 D02 预筛（用户确认全部为 AKI），但上游 ICD/KDIGO 提取代码未随数据提供，无法在数据层复核 → 证据不足，不编造 ICD",
        "No Acute Renal Failure column; eICU cohort depends on upstream D02 pre-screen (user-confirmed AKI). Upstream ICD/KDIGO extraction code was not shipped with the data, so cohort definition cannot be re-verified at the data layer (insufficient evidence; no ICD codes invented).",
    ),
    (
        "主库含 Acute Renal Failure 旗标列（取值 Yes/No），据此识别 AKI 队列",
        "Primary database includes Acute Renal Failure flag (Yes/No) used to identify the AKI cohort",
    ),
    (
        "结局=28 天全因死亡（Survivor / Non-survivor）；随访上限 28 天，不存在任何更长随访窗",
        "Outcome = 28-day all-cause mortality (Survivor / Non-survivor); follow-up censored at 28 days",
    ),
    (
        "两库 fustatus 0/1 经 pipeline outcome as 01 正确映射死亡=1（Non-survivor）",
        "Both databases: fustatus 0/1 mapped via pipeline outcome as 01 (death=1, Non-survivor)",
    ),
    (
        "eICU 与 MIMIC-IV 同用 28 天口径；外验冻结主库资产、不重训",
        "eICU uses the same 28-day horizon as MIMIC-IV; external validation freezes primary-database assets without refitting",
    ),
    (
        "eICU 无 Acute Renal Failure 列；依赖上游 D02 预筛队列",
        "eICU has no Acute Renal Failure column; cohort relies on upstream D02 pre-screen",
    ),
    (
        "Acute Renal Failure 旗标（Yes/No）；已核实存在，n=26,055",
        "Acute Renal Failure flag (Yes/No); verified present, n=26,055",
    ),
    ("AKI 队列识别", "AKI cohort identification"),
    ("随访/结局", "Follow-up / outcome"),
    ("证据不足", "Insufficient evidence"),
    ("已证实", "Verified"),
    ("继承自 MIMIC-IV 冻结资产", "Inherited from MIMIC-IV frozen assets"),
    ("D02 result MIMIC.RData（实测）", "D02 result MIMIC.RData (verified)"),
    ("D02 result eICU.RData（实测）", "D02 result eICU.RData (verified)"),
    ("config 结局列 fustatus / 引擎 0-1 映射", "Config outcome column fustatus / engine 0-1 mapping"),
]

# Whole-cell CJK-only labels (exact match after strip) → English; never emit meta placeholders
CJK_ONLY_LABELS = {
    "无": "None",
    "未知": "Unknown",
    "缺失": "Missing",
}


def scrub_integer_dot_zero(s: str, *, skip_median_iqr: bool = False) -> str:
    """Strip fake decimals on integer *counts* only; keep percentage one decimal.

    pub_digits: percentages are fixed 1 decimal (incl. trailing 0) → ``48 (100.0)``.
    Never strip ``(57.0)`` / ``(0.0)`` — that was a P0 regression vs step04 §4.

    Examples:
      11879.0 (58.1) → 11,879 (58.1)
      2922.0 (57.0)  → 2,922 (57.0)   # pct keeps .0
      48 (100)       → 48 (100.0)      # restore bare integer pct
      67.0 [56.0, 79.0] → 67 [56, 79]
    Leaves true decimals (1.380, 58.1, 0.008) untouched.

    ``skip_median_iqr=True`` for OR/HR/CI columns: the ``a (b, c)`` median-IQR
    trim must not rewrite ``1.700 (0.697, 4.147)`` into ``1.7 (0.697, 4.147)``.
    """

    def _comma_int(num: str) -> str:
        try:
            return f"{int(num):,}"
        except Exception:
            return num

    def _big_int(m: re.Match) -> str:
        # Leave OR/HR values such as 1.000 untouched; strip only count-scale *.00
        if int(m.group(1)) < 10:
            return m.group(0)
        return _comma_int(m.group(1))

    out = s
    # CRITICAL: lookbehind must exclude comma. American thousands "14,030.00 (" would
    # otherwise match the trailing group "030.00 (" → "30 (" → mangled "14,30 (…)"
    # (OAScore Table1 P0, 2026-12). Same for 2,027 → 2,27 / 17,069 → 17,69.
    _not_num = r"(?<![\d.,])"

    # n (%) counts: N.0 (  → N (  ; also accept already-comma'd integers
    out = re.sub(
        _not_num + r"(\d{1,3}(?:,\d{3})+|\d+)\.0+(\s*\()",
        lambda m: (
            m.group(0)
            if int(m.group(1).replace(",", "")) < 10
            else f"{_comma_int(m.group(1).replace(',', ''))}{m.group(2)}"
        ),
        out,
    )
    # Restore bare integer percentages: "48 (100)" / "4 (8)" → one decimal
    # Only when BOTH outer count and inner pct are integers (not OR/HR 1.189 (...))
    out = re.sub(
        _not_num + r"(\d{1,7}(?:,\d{3})*)\s*\((\d{1,3})\)(?!\s*\.\d)",
        lambda m: f"{m.group(1)} ({m.group(2)}.0)",
        out,
    )
    # median [IQR] integers as *.0 — before [ , ] ; NEVER before ) (that is n (%) pct)
    out = re.sub(
        _not_num + r"(\d+)\.0+(?=\s*[\[\],])",
        lambda m: m.group(0) if int(m.group(1)) < 10 else _big_int(m),
        out,
    )

    def _trim_desc(num: str) -> str:
        """Table1 descriptive: max 3 dp, strip trailing zeros (pub_digits desc_trim)."""
        try:
            v = float(num.replace(",", ""))
        except Exception:
            return num
        if abs(v - round(v)) < 1e-12 and abs(v) >= 10:
            return _comma_int(str(int(round(v))))
        if abs(v - round(v)) < 1e-12:
            return str(int(round(v)))
        s = f"{v:.3f}".rstrip("0").rstrip(".")
        return s

    # median (Q1, Q3): 69 (61, 75.00) → 69 (61, 75); 27.50 (24.40, 31.40) → 27.5 (24.4, 31.4)
    # NEVER run on HR/OR packed cells (skip_median_iqr) — same shape as median IQR.
    if not skip_median_iqr:
        out = re.sub(
            r"(?<![\d.])(\d+(?:\.\d+)?)\s*\(\s*(\d+(?:\.\d+)?)\s*,\s*(\d+(?:\.\d+)?)\s*\)",
            lambda m: (
                f"{_trim_desc(m.group(1))} ({_trim_desc(m.group(2))}, {_trim_desc(m.group(3))})"
            ),
            out,
        )
    # 7985(25.0%) / 2812 (39.1) -> thousands separator when the count has none
    out = re.sub(
        r"(?<![\d.,])(\d{4,})(\s*\()",
        lambda m: f"{int(m.group(1)):,}{m.group(2)}",
        out,
    )
    # percentages: one decimal (60.21% -> 60.2%; bare (51.71%) too)
    def _pct1(m: re.Match) -> str:
        try:
            return f"{float(m.group(1)):.1f}%"
        except Exception:
            return m.group(0)

    out = re.sub(r"(?<![\d.])(\d+\.\d+)%", _pct1, out)
    # 1,342(25%) -> 1,342(25.0%). Do not touch 95% CI headings.
    out = re.sub(
        r"(?<![\d.])(\d{1,3}(?:,\d{3})*)\((\d{1,3})%\)",
        lambda m: f"{m.group(1)}({int(m.group(2))}.0%)",
        out,
    )
    out = out.replace("95.0%CI", "95% CI").replace("95.0% CI", "95% CI")
    return out


# 展示层禁内部结局码 / 分层模板句（与 R pipeline_scrub_pub_internal_tokens 同口径）
INTERNAL_TOKEN_RES = [
    re.compile(r"(?i)\s*\(\s*stratum\s+variable\s+omitted\s+when\s+stratified\s*\)\.?\s*"),
    re.compile(r"(?i)\s*stratum\s+variable\s+omitted\s+when\s+stratified\.?\s*"),
    re.compile(r"(?i)\s*\(\s*stratify(?:ing)?\s+variable\s+omitted\s+within(?:\s+its\s+own)?\s+strata\s*\)\.?\s*"),
    re.compile(r"(?i)\s*\(\s*stratification\s+variable\s+omitted\s+within\s+each\s+stratum\s*\)\.?\s*"),
    re.compile(r"(?i)\s*\(\s*(DN|fustatus|Disease[_ ]Group|analysis[_ ]group|Group)\s*\)"),
    re.compile(r"(?i)\s*[–—\-]\s*(DN|fustatus)\b"),
    re.compile(r"(?i)\s*Feiler-aligned:\s*"),
    re.compile(r"(?i)\s*\(\s*Feiler\s*\)\.?"),
    re.compile(r"(?i)\s*（\s*Feiler\s*）\.?"),
    re.compile(r"(?i)\s*\(\s*Feiler\s+Table\s+S?[0-9A-Za-z.]*\s*role\s*\)\.?"),
    re.compile(r"(?i)\bFeiler\b"),
    re.compile(r"(?i)参考\s*Feiler"),
    re.compile(r"(?i)对齐\s*Feiler"),
]


def scrub_internal_tokens(s: str) -> str:
    out = s
    for rx in INTERNAL_TOKEN_RES:
        out = rx.sub(" ", out)
    out = re.sub(r"\s{2,}", " ", out).strip()
    return out


def scrub_text(s: str, *, skip_desc_trim: bool = False) -> str:
    out = s
    # Midterm / Excel: cells sometimes store literal "&lt;0.001" (double-escaped XML)
    if "&" in out and ENTITY_RE.search(out):
        out = html.unescape(out)
        # 双重转义 &amp;#215; 一次 unescape 仍留下字面 &#215;
        if "&" in out and ENTITY_RE.search(out):
            out = html.unescape(out)
    for zh, en in DICT:
        if zh in out:
            out = out.replace(zh, en)
    if "_" in out:
        out = out.replace("_", " ")
    if CJK_RE.search(out):
        # Strip residual CJK after DICT mapping. Never emit meta placeholders
        # like "[Chinese text removed]" into client-facing Tables (CRC T Stage
        # level「无」was scrubbed to that and looked broken in Table 1).
        cell = out.strip()
        if cell in CJK_ONLY_LABELS:
            out = CJK_ONLY_LABELS[cell]
        else:
            out = CJK_RE.sub("", out)
            out = re.sub(r"\s{2,}", " ", out).strip()
            if not out:
                out = "Unknown"
    out = scrub_internal_tokens(out)
    out2 = scrub_integer_dot_zero(out, skip_median_iqr=bool(skip_desc_trim))
    if out2 != out:
        out = out2
    # 单因素表偶发把 p<0.001 写成 p<<0.001
    out = out.replace("p<<0.001", "p<0.001").replace("P<<0.001", "P<0.001")
    # 零计数不得写成连续变量式 0.00 (0.0%)
    out = re.sub(r"(?<![0-9.])0\.00 \(0\.0%\)", "0 (0.0%)", out)
    return out


def strip_drawings(path: Path) -> None:
    """Best-effort: remove dangling drawing rels via zip rewrite if needed."""
    try:
        import zipfile
        from io import BytesIO

        data = path.read_bytes()
        zin = zipfile.ZipFile(BytesIO(data), "r")
        names = set(zin.namelist())
        bad_rels = []
        for n in names:
            if not n.endswith(".rels"):
                continue
            txt = zin.read(n).decode("utf-8", "ignore")
            if "drawings/drawing" in txt and not any(
                x.startswith("xl/drawings/") for x in names
            ):
                bad_rels.append(n)
        if not bad_rels:
            zin.close()
            return
        buf = BytesIO()
        with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zout:
            for item in zin.infolist():
                raw = zin.read(item.filename)
                if item.filename in bad_rels:
                    raw = re.sub(
                        rb'<Relationship[^>]*Target="[^"]*drawings/[^"]*"[^>]*/>',
                        b"",
                        raw,
                    )
                zout.writestr(item, raw)
        zin.close()
        path.write_bytes(buf.getvalue())
    except Exception as e:
        print(f"strip_drawings warn {path}: {e}", file=sys.stderr)


def force_times_fonts(wb) -> int:
    """Force Times New Roman on cell fonts and workbook style fonts (pub_times_new_roman)."""
    from copy import copy

    changed = 0
    for ws in wb.worksheets:
        for row in ws.iter_rows():
            for cell in row:
                f = cell.font
                if f is None:
                    continue
                name = f.name or ""
                if name != "Times New Roman":
                    nf = copy(f)
                    nf.name = "Times New Roman"
                    cell.font = nf
                    changed += 1
                elif not name:
                    nf = copy(f)
                    nf.name = "Times New Roman"
                    cell.font = nf
                    changed += 1
    fonts = getattr(wb, "_fonts", None)
    if fonts is not None:
        for style in list(fonts):
            if style is None:
                continue
            name = getattr(style, "name", None) or ""
            if name and name != "Times New Roman":
                try:
                    style.name = "Times New Roman"
                    changed += 1
                except Exception:
                    pass
    # 工作簿默认字体（空单元格常落在 Calibri）
    try:
        normal = wb._named_styles["Normal"] if hasattr(wb, "_named_styles") else None
    except Exception:
        normal = None
    try:
        styles = getattr(wb, "_named_styles", None)
        if styles is not None:
            for st in list(styles):
                f = getattr(st, "font", None)
                if f is not None and (f.name or "") != "Times New Roman":
                    f.name = "Times New Roman"
                    changed += 1
    except Exception:
        pass
    return changed


EST_DIGITS = 3


def _fmt_est(x: float, digits: int | None = None) -> str:
    d = EST_DIGITS if digits is None else int(digits)
    return f"{x:.{d}f}"


def _token_decimals(tok: str) -> int:
    s = str(tok).strip()
    if "." not in s:
        return 0
    return len(s.split(".", 1)[1])


def _token_sig_decimals(tok: str, floor: int | None = None) -> int:
    """Ignore trailing-zero padding beyond the study EST_DIGITS floor.

    `1.380` at floor=2 counts as 2; `1.001` stays 3; `0.97873` stays 5.
    """
    d = _token_decimals(tok)
    fl = EST_DIGITS if floor is None else int(floor)
    s = str(tok).strip()
    while d > fl and s.endswith("0"):
        d -= 1
        s = s[:-1]
    return d


def _est_digits_adaptive(lo: float, hi: float, base: int | None = None) -> int:
    dig = EST_DIGITS if base is None else int(base)
    while dig < 8 and hi > lo and round(lo, dig) == round(hi, dig):
        dig += 1
    return dig


def _fmt_hr_ci_adaptive(hr: float, lo: float, hi: float, base: int | None = None) -> str:
    """Keep CI bounds distinguishable after rounding (LD-scale HRs near 1)."""
    dig = _est_digits_adaptive(lo, hi, base)
    return f"{hr:.{dig}f}({lo:.{dig}f}-{hi:.{dig}f})"


def _fmt_p(token: str) -> str:
    s = token.strip()
    # Keep inequality before stripping "P =" / "P <" prefixes
    # (old xlsx often stores "P < 0.001"; stripping "<" then rounding yields fake "0.001")
    if re.search(r"<\s*0\.001\b", s, flags=re.I) or re.fullmatch(
        r"(?:[Pp]\s*)?<\s*0\.001", s, flags=re.I
    ):
        return "<0.001"
    if re.search(r">\s*0\.999\b", s, flags=re.I) or re.fullmatch(
        r"(?:[Pp]\s*)?>\s*0\.999", s, flags=re.I
    ):
        return ">0.999"
    s2 = re.sub(r"^[Pp]\s*[<=>]\s*", "", s).strip()
    s2 = re.sub(r"^[<>]\s*", "", s2).strip()
    try:
        v = float(s2)
    except Exception:
        return token
    if v < 0.001:
        return "<0.001"
    if v > 0.999:
        return ">0.999"
    # 真值四舍五入到 0.001 仍写 0.001；仅当数值本身 <0.001 才写 <0.001
    # 已写出的额外小数（四舍五入会跨过 0.05）予以保留
    dec = _token_decimals(s2)
    if dec > 3:
        return f"{v:.{min(dec, 6)}f}"
    return f"{v:.3f}"


_P_TOKEN_RE = re.compile(
    r"[<>]?\s*\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|"
    r"[Pp]\s*[<=>]?\s*[<>]?\s*\d+(?:\.\d+)?(?:[eE][+-]?\d+)?"
)


def _fmt_num_token(token: str, kind: str) -> str:
    t = token.strip()
    if kind == "p" or re.fullmatch(r"[Pp]?\s*[<=>]?\s*0(?:\.0+)?", t):
        if kind == "p" or re.fullmatch(r"0(?:\.0+)?", t):
            return _fmt_p(t)
    try:
        v = float(t.replace(",", ""))
    except Exception:
        return token
    if kind == "p":
        return _fmt_p(t)
    if kind in {"est", "vif", "ci"}:
        return _fmt_est(v)
    return token


def _column_kind(header_blob: str) -> str:
    h = header_blob.lower()
    if re.search(r"\bvif\b", h):
        return "vif"
    # Prefer explicit P-value header over accidental "95" digits in later cells
    if re.search(r"\bp[- ]?value\b|\bp\s*value\b", h):
        return "p"
    if re.search(r"(?<![0-9])\bp\b(?![0-9])", h) and not re.search(
        r"\b(or|hr|rr)\b|95\s*%?\s*ci", h
    ):
        return "p"
    # Packed HR/OR (95% CI) cells are effect sizes — keep 3dp trailing zeros
    if re.search(r"\b(hr|or|rr)\b", h) and re.search(r"95\s*%?\s*ci|confidence", h):
        return "est"
    if re.search(r"95\s*%?\s*ci|confidence", h):
        return "ci"
    if re.search(r"\b(or|hr|rr)\b|beta|β|estimate|indirect|direct|proportion", h):
        return "est"
    return ""


def _header_map(ws) -> dict[int, str]:
    kinds: dict[int, str] = {}
    # Only title/header rows — never mix data cells (P=0.24395… falsely hits "95")
    max_r = min(4, ws.max_row or 1)
    for col in range(1, (ws.max_column or 1) + 1):
        bits = []
        for row in range(1, max_r + 1):
            v = ws.cell(row, col).value
            if isinstance(v, str) and v.strip():
                # skip pure numeric / scientific tokens in header scan
                if re.fullmatch(r"[<>]?\s*-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?", v.strip()):
                    continue
                if re.fullmatch(r"\([^)]*\)", v.strip()) and re.search(r"\d", v):
                    continue
                bits.append(v)
        kinds[col] = _column_kind(" ".join(bits))
    return kinds


def _scrub_effect_patterns(s: str) -> str:
    """Packed effect cells: OR (lo, hi), lo-hi, and mediation 'est [lo-hi] p'."""

    def _lead(m: re.Match) -> str:
        try:
            return _fmt_est(float(m.group(1)))
        except Exception:
            return m.group(0)

    s = re.sub(r"^(-?\d+(?:\.\d+)?)(?=\s)", _lead, s)

    def _ci_pair(a: str, b: str) -> str:
        try:
            lo = float(a)
            hi = float(b)
            dig = _est_digits_adaptive(lo, hi)
            return f"{lo:.{dig}f}, {hi:.{dig}f}"
        except Exception:
            return f"{a}, {b}"

    def _paren_ci(m: re.Match) -> str:
        return "(" + _ci_pair(m.group(1), m.group(2)) + ")"

    out = re.sub(
        r"\(\s*(-?\d+(?:\.\d+)?)\s*[,，]\s*(-?\d+(?:\.\d+)?)\s*\)",
        _paren_ci,
        s,
    )

    def _dash_ci(m: re.Match) -> str:
        try:
            lo = float(m.group(1))
            hi = float(m.group(2))
            # Keep extra decimals already written (Handle/No-handle separation);
            # trailing-zero pads (1.380) may drop back to EST_DIGITS.
            base = max(
                EST_DIGITS,
                _token_sig_decimals(m.group(1)),
                _token_sig_decimals(m.group(2)),
            )
            txt = _fmt_hr_ci_adaptive(lo, lo, hi, base=base)
            return txt[txt.find("(") + 1 : -1]
        except Exception:
            return m.group(0)

    out = re.sub(
        r"(?<![\d.])(-?\d+(?:\.\d+)?)\s*-\s*(-?\d+(?:\.\d+)?)(?![\d.])",
        _dash_ci,
        out,
    )

    def _packed_hr(m: re.Match) -> str:
        try:
            base = max(
                EST_DIGITS,
                _token_sig_decimals(m.group(1)),
                _token_sig_decimals(m.group(2)),
                _token_sig_decimals(m.group(3)),
            )
            return _fmt_hr_ci_adaptive(
                float(m.group(1)), float(m.group(2)), float(m.group(3)), base=base
            )
        except Exception:
            return m.group(0)

    out = re.sub(
        r"(?<![\d.])(-?\d+(?:\.\d+)?)\s*\(\s*(-?\d+(?:\.\d+)?)\s*-\s*(-?\d+(?:\.\d+)?)\s*\)",
        _packed_hr,
        out,
    )

    def _brack(m: re.Match) -> str:
        try:
            return (
                f"{_fmt_est(float(m.group(1)))} "
                f"[{_fmt_est(float(m.group(2)))}, {_fmt_est(float(m.group(3)))}] "
                f"{_fmt_p(m.group(4))}"
            )
        except Exception:
            return m.group(0)

    out = re.sub(
        r"(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\s*\[\s*(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\s*(?:[-–—,，]|\s+to\s+)\s*(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\s*\]\s+([<>]?\s*(?:\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|0\.001))",
        _brack,
        out,
    )

    def _p_inline(m: re.Match) -> str:
        return m.group(1) + _fmt_p(m.group(2))

    # Require =/< /> so "p 0.1 screen" / "p 0.05" thresholds are not rewritten as 0.100
    out = re.sub(r"([Pp]\s*[<=>]\s*)([<>]?\d+(?:\.\d+)?)", _p_inline, out)
    return out


def reconcile_false_quartile_percents(ws) -> int:
    """If a column prints the same 25% beside unequal counts, use the count share.

    Equal counts (true quartile n) are left at 25.0%. Unequal counts with a
    copied 25% are not a weighted percentage; they are rewritten from the counts.
    """
    pat = re.compile(r"^([\d,]+)\((25(?:\.0)?)%\)$")
    by_col: dict[int, list] = {}
    for row in ws.iter_rows():
        for cell in row:
            if not isinstance(cell.value, str):
                continue
            m = pat.match(cell.value.strip())
            if not m:
                continue
            by_col.setdefault(cell.column, []).append(
                (cell, int(m.group(1).replace(",", "")))
            )
    n = 0
    changed = False
    for items in by_col.values():
        counts = [c for _, c in items]
        if len(counts) < 3 or len(set(counts)) == 1:
            continue
        total = sum(counts)
        if total <= 0:
            continue
        for cell, c in items:
            cell.value = f"{c:,}({100.0 * c / total:.1f}%)"
            n += 1
            changed = True
    if changed:
        for row in range(ws.max_row or 1, 0, -1):
            v = ws.cell(row, 1).value
            if isinstance(v, str) and v.strip():
                note = " Quartile percentages are the unweighted share of the counts shown in that cell."
                if "unweighted share" not in v:
                    ws.cell(row, 1).value = v.rstrip() + note
                    n += 1
                break
    return n


def _format_cell_value(v, kind: str):
    if isinstance(v, bool) or v is None:
        return v
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        if kind == "p":
            return _fmt_p(str(v))
        if kind in {"est", "vif", "ci"}:
            return _fmt_est(float(v), 3)
        return v
    if not isinstance(v, str):
        return v
    s = v.strip()
    if not s or kind not in {"est", "vif", "ci", "p"}:
        if re.search(r"[Pp]\s*[<=>]|\[\s*-?\d", s):
            return _scrub_effect_patterns(s)
        return v
    if kind == "p":
        if _P_TOKEN_RE.fullmatch(s):
            return _fmt_p(s)
        # Bare scientific P left in association tables
        if re.fullmatch(r"-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?", s):
            return _fmt_p(s)
        return _scrub_effect_patterns(s)
    if re.fullmatch(r"-?\d+(?:\.\d+)?", s):
        return _fmt_num_token(s, kind)
    return _scrub_effect_patterns(s)


def scrub_file(path: Path, *, times_only: bool = False) -> tuple[int, int]:
    from openpyxl import load_workbook

    strip_drawings(path)
    wb = load_workbook(path)
    n_text = 0
    if not times_only:
        for ws in wb.worksheets:
            kinds = _header_map(ws)
            for row in ws.iter_rows():
                for cell in row:
                    v = cell.value
                    kind = kinds.get(cell.column, "")
                    v2 = _format_cell_value(v, kind)
                    if not isinstance(v2, str):
                        if v2 != v:
                            cell.value = v2
                            n_text += 1
                        continue
                    # est/ci/vif/p: skip median-IQR desc trim (protects HR 1.700)
                    skip_desc = kind in {"est", "vif", "ci", "p"}
                    s1 = scrub_text(v2, skip_desc_trim=skip_desc)
                    if skip_desc and isinstance(s1, str):
                        s1 = _format_cell_value(s1, kind)
                        if not isinstance(s1, str):
                            s1 = v2
                    if s1 != v:
                        cell.value = s1
                        n_text += 1
            n_text += reconcile_false_quartile_percents(ws)
            # sheet title
            if "_" in (ws.title or "") or CJK_RE.search(ws.title or ""):
                ws.title = scrub_text(ws.title)[:31]
                n_text += 1
    n_font = force_times_fonts(wb)
    if n_text or n_font:
        wb.save(path)
        strip_drawings(path)
    return n_text, n_font


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--dir", default="")
    ap.add_argument(
        "--times-only",
        action="store_true",
        help="Only force Times New Roman fonts (no underscore/CJK scrub)",
    )
    ap.add_argument(
        "--est-digits",
        type=int,
        default=int(os.environ.get("PUB_EST_DIGITS", "3")),
        help="OR/HR/CI decimal places (competing-risk Lai default may pass 2)",
    )
    args = ap.parse_args()
    global EST_DIGITS
    EST_DIGITS = max(2, min(6, int(args.est_digits)))
    files: list[Path] = []
    if args.dir:
        files.extend(sorted(Path(args.dir).glob("*.xlsx")))
    files.extend(Path(p) for p in args.paths)
    if not files:
        print("no files", file=sys.stderr)
        return 1
    total_text = 0
    total_font = 0
    for f in files:
        if not f.exists():
            print(f"missing {f}", file=sys.stderr)
            continue
        n_text, n_font = scrub_file(f, times_only=bool(args.times_only))
        print(f"{f.name}\tedits={n_text}\tfonts={n_font}")
        total_text += n_text
        total_font += n_font
    print(f"TOTAL_EDITS\t{total_text}")
    print(f"TIMES_FONT_EDITS\t{total_font}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
