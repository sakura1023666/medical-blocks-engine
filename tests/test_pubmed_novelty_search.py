#!/usr/bin/env python3
"""Offline tests for pubmed_novelty_search.py (no network)."""
from __future__ import annotations

import csv
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "python" / "pubmed_novelty_search.py"
FIX = ROOT / "tests" / "fixtures" / "pubmed_novelty_offline.json"


def main() -> int:
    sys.path.insert(0, str(ROOT / "python"))
    import pubmed_novelty_search as pn  # noqa: E402

    q = pn.build_query("Cataract", "WWI", "ml", 15, {"WWI": "Weight-adjusted waist index"}, True)
    assert "cataract" in q.lower()
    assert "WWI" in q
    assert "machine learning" in q.lower()
    assert "NHANES" not in q and "CHARLS" not in q
    q_rfm = pn.build_query("Cataract", "RFM", "ml", 15, {}, True)
    assert "relative fat mass" in q_rfm.lower()
    # 禁止裸 RFM 单独成词，避免 random forest model 假阳性
    assert "RFM[Title/Abstract] AND" in q_rfm

    q2 = pn.build_query("Cataract", "TyG_WWI", "ml", 15, {}, True)
    assert "TyG" in q2 and "WWI" in q2

    with tempfile.TemporaryDirectory() as td:
        proj = Path(td)
        (proj / "by_index" / "【success】KEEP").mkdir(parents=True)
        (proj / "by_index" / "【success】DROP").mkdir(parents=True)
        (proj / "config.R").write_text(
            '.study <- list(\n  disease = "Cataract",\n  analysis_group = "Cataract"\n)\n',
            encoding="utf-8",
        )
        rc = subprocess.run(
            [
                sys.executable,
                str(SCRIPT),
                "--project",
                str(proj),
                "--fixture",
                str(FIX),
                "--routine",
                "ml",
            ],
            check=False,
            capture_output=True,
            text=True,
        )
        assert rc.returncode == 0, rc.stderr + rc.stdout
        csv_path = proj / "reports" / "pubmed_novelty_method_latest.csv"
        assert csv_path.is_file()
        with csv_path.open(encoding="utf-8") as f:
            rows = list(csv.DictReader(f))
        by = {r["index"]: r for r in rows}
        assert by["KEEP"]["pubmed_4d"] == "0"
        assert by["KEEP"]["pass"] == "YES"
        assert by["DROP"]["pubmed_4d"] == "2"
        assert by["DROP"]["pass"] == "NO"
        md = list((proj / "reports").glob("pubmed_novelty_method_*.md"))
        assert md, "markdown report missing"
    print("OK test_pubmed_novelty_search")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
