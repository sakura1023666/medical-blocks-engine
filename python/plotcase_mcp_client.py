#!/usr/bin/env python3
"""Call PlotCase MCP on Windows localhost from WSL or Windows.

PlotCase listens on Windows 127.0.0.1:17890. WSL cannot reach that
loopback, so this client shells out to powershell.exe.
Never send user datasets or private sample identifiers.
"""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
import uuid
from pathlib import Path
from typing import Any

DEFAULT_URL = "http://127.0.0.1:17890/mcp"

_PS = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$uri = $args[0]
$reqPath = $args[1]
$outPath = $args[2]
$headers = @{
  Accept = 'application/json, text/event-stream'
  'Content-Type' = 'application/json; charset=utf-8'
  'MCP-Protocol-Version' = '2025-11-25'
}
function Invoke-Mcp([int]$id, [string]$method, $params) {
  $payload = @{ jsonrpc = '2.0'; id = $id; method = $method }
  if ($null -ne $params) { $payload.params = $params }
  $json = $payload | ConvertTo-Json -Depth 40 -Compress
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $r = Invoke-WebRequest -Uri $uri -Method POST -Body $bytes -Headers $headers -UseBasicParsing -TimeoutSec 90
  return [System.Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
}
[void](Invoke-Mcp 1 'initialize' @{
  protocolVersion = '2024-11-05'
  capabilities = @{}
  clientInfo = @{ name = 'medical-blocks-plotcase'; version = '1.0' }
})
$n = [System.Text.Encoding]::UTF8.GetBytes('{"jsonrpc":"2.0","method":"notifications/initialized"}')
[void](Invoke-WebRequest -Uri $uri -Method POST -Body $n -Headers $headers -UseBasicParsing -TimeoutSec 10)
$req = Get-Content -Raw -Encoding UTF8 $reqPath | ConvertFrom-Json
$argHash = @{}
if ($null -ne $req.arguments) {
  $req.arguments.PSObject.Properties | ForEach-Object { $argHash[$_.Name] = $_.Value }
}
$resp = Invoke-Mcp 2 'tools/call' @{ name = [string]$req.name; arguments = $argHash }
[System.IO.File]::WriteAllText($outPath, $resp, [System.Text.UTF8Encoding]::new($false))
"""


def _to_win_path(path: Path) -> str:
    s = str(path.resolve())
    if os.name == "nt":
        return s
    if s.startswith("/mnt/") and len(s) > 6 and s[6] == "/":
        rest = s[6:].replace("/", "\\")
        return s[5].upper() + ":" + rest
    # Fall back: copy is handled by caller using /mnt/e when possible
    return s


def mcp_available(url: str = DEFAULT_URL, timeout_sec: int = 4) -> bool:
    try:
        mcp_call("plotcase_list_cases", {"limit": 1}, url=url, timeout_sec=timeout_sec)
        return True
    except Exception:
        return False


def mcp_call(
    name: str,
    arguments: dict[str, Any] | None = None,
    url: str = DEFAULT_URL,
    timeout_sec: int = 90,
) -> Any:
    arguments = arguments or {}
    work = Path(tempfile.mkdtemp(prefix="plotcase_mcp_"))
    # Prefer a Windows-visible temp under the engine tree when on WSL
    engine = Path("/mnt/e/01block/01Block-new-Final")
    if engine.is_dir():
        work = engine / ".cache" / "plotcase_mcp"
        work.mkdir(parents=True, exist_ok=True)
    stamp = f"{os.getpid()}_{uuid.uuid4().hex[:10]}"
    ps1 = work / f"call_{stamp}.ps1"
    req = work / f"req_{stamp}.json"
    out = work / f"resp_{stamp}.json"
    ps1.write_text(_PS, encoding="utf-8-sig")
    req.write_text(
        json.dumps({"name": name, "arguments": arguments}, ensure_ascii=False),
        encoding="utf-8",
    )
    cmd = [
        "powershell.exe",
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        _to_win_path(ps1),
        url,
        _to_win_path(req),
        _to_win_path(out),
    ]
    raw: dict[str, Any] | None = None
    try:
        subprocess.check_call(cmd, timeout=timeout_sec)
        raw = json.loads(out.read_text(encoding="utf-8"))
    finally:
        for p in (ps1, req, out):
            try:
                p.unlink(missing_ok=True)
            except TypeError:
                if p.exists():
                    p.unlink()
            except OSError:
                pass
    if raw is None:
        raise RuntimeError("plotcase mcp returned no payload")
    if raw.get("error"):
        raise RuntimeError(json.dumps(raw["error"], ensure_ascii=False))
    content = (((raw.get("result") or {}).get("content")) or [])
    if not content:
        return raw.get("result")
    text = content[0].get("text")
    if not isinstance(text, str):
        return raw.get("result")
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return {"_raw_text": text}
