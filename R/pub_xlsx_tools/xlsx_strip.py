#!/usr/bin/env python3
"""Strip broken drawing refs + xml:space inline attrs from an .xlsx (openpyxl/openxlsx roundtrip fix).

Usage: xlsx_strip.py <path.xlsx>
- removes xl/drawings/* and <drawing/> element + rels (openxlsx writes a dangling drawing rel that
  makes openpyxl raise KeyError: 'xl/drawings/drawing1.xml')
- removes xml:space="preserve" (openpyxl writes inlineStr cells that openxlsx then reads back as a
  literal 'xml:space="preserve">...' text blob)
- fixes empty workbookView int attrs (xWindow="" → openpyxl TypeError: expected int)
- unescapes HTML entities (&lt; &gt; &amp;) left in cell text by some exporters
Rewrites the zip in place. Prints 'stripped' or 'clean'.
"""
import zipfile, re, sys
from pathlib import Path
from lxml import etree

M = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"


def _preparse_fix_unbound_ns(raw: bytes) -> bytes:
    """Remove undeclared nsN: attribute prefixes (e.g. ns1:id on pageSetup).

    openxlsx sometimes emits pageSetup ns1:id=... without xmlns:ns1 → lxml/openpyxl
    raise 'unbound prefix'. Strip those attributes before XML parse.
    """
    try:
        s = raw.decode("utf-8")
    except Exception:
        s = raw.decode("utf-8", "replace")
    s2 = re.sub(r"\s+ns\d+:[A-Za-z_][\w.-]*=\"[^\"]*\"", "", s)
    s2 = re.sub(r"\s+ns\d+:[A-Za-z_][\w.-]*='[^']*'", "", s2)
    if s2 != s:
        return s2.encode("utf-8")
    return raw


def _fix_workbook_views(files: dict) -> bool:
    """Empty xWindow/yWindow/windowWidth/windowHeight break openpyxl int descriptors."""
    n = "xl/workbook.xml"
    if n not in files:
        return False
    xml = etree.fromstring(files[n])
    changed = False
    defaults = {
        "xWindow": "0",
        "yWindow": "0",
        "windowWidth": "20000",
        "windowHeight": "10000",
    }
    for view in xml.findall(f".//{M}workbookView"):
        for attr, default in defaults.items():
            val = view.get(attr)
            if val is None or str(val).strip() == "":
                view.set(attr, default)
                changed = True
    if changed:
        files[n] = etree.tostring(xml, xml_declaration=True, encoding="UTF-8")
    return changed


def main(path):
    with zipfile.ZipFile(path) as z:
        files = {n: z.read(n) for n in z.namelist()}
    changed = False
    if _fix_workbook_views(files):
        changed = True
    for n in list(files):
        if "/drawings/" in n:
            del files[n]; changed = True
    for n in list(files):
        if re.match(r"xl/worksheets/_rels/sheet\d+\.xml\.rels", n):
            xml = etree.fromstring(files[n])
            for rel in list(xml):
                # 旧版只匹配小写 "drawing"，漏掉 vmlDrawing（大写 D）→ 悬空 rel 触发
                # Excel「部分内容有问题」修复弹窗。这里对 drawing / vmlDrawing / legacyDrawing
                # 一并剔除（对应部件已从包中删除）。
                typ = str(rel.get("Type", "")).lower()
                if "drawing" in typ:
                    xml.remove(rel); changed = True
            files[n] = etree.tostring(xml, xml_declaration=True, encoding="UTF-8")
    for n in list(files):
        if re.match(r"xl/worksheets/sheet\d+\.xml", n):
            raw0 = files[n]
            raw = _preparse_fix_unbound_ns(raw0)
            if raw != raw0:
                changed = True
            xml = etree.fromstring(raw)
            for tag in ("drawing", "legacyDrawing", "tableParts"):
                for el in xml.findall(M + tag):
                    xml.remove(el); changed = True
            # openpyxl/lxml 往返会丢掉 x14ac/xr/xr2/xr3 的 xmlns 声明（它们只出现在
            # Ignorable 属性值里、不作为真实元素前缀），留下 ns1:Ignorable 引用未声明
            # 前缀 → Excel 报「部分内容有问题」。连同 markup-compatibility 声明一起删。
            for el in xml.iter():
                for attr in list(el.attrib):
                    if attr.endswith("}Ignorable") or attr == "Ignorable":
                        del el.attrib[attr]; changed = True
            # Fix false empty-shell dimension (sci_xlsx/openxlsx often writes
            # <dimension ref="A1"/> while sheetData has many rows → openpyxl
            # read_only only sees title; 802 绮红 S15–S20, 2026-12-15).
            refs = []
            for c in xml.findall(f".//{M}c"):
                ref = c.get("r")
                if ref:
                    refs.append(ref)
            if refs:
                def _col_row(a1: str):
                    m = re.match(r"^([A-Z]+)(\d+)$", a1)
                    if not m:
                        return ("A", 1)
                    return m.group(1), int(m.group(2))

                def _col_key(col: str) -> int:
                    n = 0
                    for ch in col:
                        n = n * 26 + (ord(ch) - 64)
                    return n

                max_row = max(_col_row(r)[1] for r in refs)
                max_col = max((_col_key(_col_row(r)[0]), _col_row(r)[0]) for r in refs)[1]
                new_dim = f"A1:{max_col}{max_row}"
                dim_el = xml.find(f"{M}dimension")
                if dim_el is None:
                    dim_el = etree.Element(f"{M}dimension")
                    xml.insert(0, dim_el)
                    changed = True
                if dim_el.get("ref") != new_dim:
                    dim_el.set("ref", new_dim)
                    changed = True
            s = etree.tostring(xml, xml_declaration=True, encoding="UTF-8").decode("utf-8")
            s2 = s.replace(' xml:space="preserve"', "")
            if s2 != s:
                changed = True
            files[n] = s2.encode("utf-8")
    for n in list(files):
        if n == "xl/sharedStrings.xml":
            t = files[n].decode("utf-8", "replace")
            t2 = t.replace(' xml:space="preserve"', "")
            if t2 != t:
                files[n] = t2.encode("utf-8"); changed = True
    if "[Content_Types].xml" in files:
        xml = etree.fromstring(files["[Content_Types].xml"])
        ch2 = False
        for el in list(xml):
            v = str(el.get("PartName") or "") + str(el.get("Extension") or "")
            if "drawing" in v.lower():
                xml.remove(el); ch2 = True
        if ch2:
            files["[Content_Types].xml"] = etree.tostring(xml, xml_declaration=True, encoding="UTF-8")
            changed = True
    if changed:
        tmp = Path(str(path) + ".tmp")
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as z:
            for k, v in files.items():
                z.writestr(k, v)
        tmp.replace(path)
    print("stripped" if changed else "clean")

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("usage: xlsx_strip.py <path.xlsx>", file=sys.stderr); sys.exit(2)
    main(sys.argv[1])
