#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
export PYTHONPATH="$ROOT/scripts"
python3 "$ROOT/scripts/one_click.py" --root "$ROOT" "$@"
