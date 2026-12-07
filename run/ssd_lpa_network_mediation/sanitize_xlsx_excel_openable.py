#!/usr/bin/env python3
"""Compat shim → R/pub_xlsx_tools/xlsx_sanitize_excel_openable.py"""
from pathlib import Path
import runpy
import sys

target = Path(__file__).resolve().parents[2] / "R/pub_xlsx_tools/xlsx_sanitize_excel_openable.py"
sys.argv[0] = str(target)
runpy.run_path(str(target), run_name="__main__")
