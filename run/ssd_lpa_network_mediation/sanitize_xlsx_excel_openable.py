#!/usr/bin/env python3
"""Make openxlsx-exported xlsx openable in desktop Excel without recovery prompt.

Keeps styles / merges / sharedStrings intact. Only removes known poison:
  - dangling drawing relationships
  - printerSettings part + sheet rel + pageSetup r:id
"""
from __future__ import annotations

import re
import sys
import zipfile
from io import BytesIO
from pathlib import Path


def sanitize(path: Path) -> None:
    raw0 = path.read_bytes()
    zin = zipfile.ZipFile(BytesIO(raw0), "r")
    names = set(zin.namelist())

    drop_parts = {n for n in names if "printerSettings" in n}
    # also drop empty drawing stubs if present without file
    for n in list(names):
        if "drawings/drawing" in n and n not in names:
            drop_parts.add(n)

    buf = BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zout:
        for info in zin.infolist():
            name = info.filename
            if name in drop_parts:
                continue
            data = zin.read(name)

            if name.endswith(".rels"):
                data = re.sub(
                    rb'<Relationship[^>]*Target="[^"]*printerSettings[^"]*"[^>]*/>',
                    b"",
                    data,
                )
                data = re.sub(
                    rb'<Relationship[^>]*Target="[^"]*drawings/[^"]*"[^>]*/>',
                    b"",
                    data,
                )

            if name.endswith("sheet1.xml") or "/worksheets/sheet" in name:
                # remove r:id from pageSetup (orphaned printer link)
                data = re.sub(rb'(\<pageSetup\b[^>]*?)\s+r:id="[^"]*"', rb"\1", data)
                data = re.sub(rb"<drawing\b[^>]*/>", b"", data)
                data = re.sub(rb"<legacyDrawing\b[^>]*/>", b"", data)

            if name == "[Content_Types].xml":
                data = re.sub(
                    rb'<Default Extension="bin"[^>]*printerSettings[^/]*/>',
                    b"",
                    data,
                )
                data = re.sub(
                    rb'<Override PartName="/xl/printerSettings[^"]*"[^/]*/>',
                    b"",
                    data,
                )
                data = re.sub(
                    rb'<Override PartName="/xl/drawings/[^"]*"[^/]*/>',
                    b"",
                    data,
                )

            zout.writestr(info, data)

    zin.close()
    path.write_bytes(buf.getvalue())
    print(f"sanitized {path}")


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("usage: sanitize_xlsx_excel_openable.py a.xlsx [b.xlsx ...]", file=sys.stderr)
        return 2
    for a in argv[1:]:
        sanitize(Path(a))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
