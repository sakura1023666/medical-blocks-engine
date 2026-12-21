#!/usr/bin/env python3
"""Deliver a Graphical Abstract job to 34 Report path (not the local E: drive).

Canonical delivery root:
  /home/ps/Project/Report/Clinical/Graphical_Abstract/Output/<job>/
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
from pathlib import Path


DEFAULT_REMOTE = "/home/ps/Project/Report/Clinical/Graphical_Abstract"
SECRETS = Path("/mnt/e/01block/01Block-new-Final/.secrets/lab_servers.env")


def load_lab34_env(path: Path = SECRETS) -> dict[str, str]:
    env: dict[str, str] = {}
    if not path.exists():
        return env
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        env[k.strip()] = v.strip().strip('"').strip("'")
    return env


def deliver_job(
    job: Path,
    *,
    remote_base: str = DEFAULT_REMOTE,
    delete_local: bool = True,
    prune_others: bool = True,
    remote_name: str | None = None,
) -> str:
    job = job.resolve()
    if not job.is_dir():
        raise SystemExit(f"Job not found: {job}")
    cfg = load_lab34_env()
    host = cfg.get("LAB_34_HOST")
    user = cfg.get("LAB_34_USER")
    password = cfg.get("LAB_34_PASSWORD") or cfg.get("LAB_34_PASS")
    port = cfg.get("LAB_34_PORT") or "22"
    if not (host and user and password):
        raise SystemExit("LAB_34_* missing in .secrets/lab_servers.env")

    name = remote_name or job.name
    remote_out = f"{remote_base.rstrip('/')}/Output"
    remote_job = f"{remote_out}/{name}"
    env = {**os.environ, "SSHPASS": password}
    ssh = [
        "sshpass",
        "-e",
        "ssh",
        "-o",
        "StrictHostKeyChecking=no",
        "-p",
        str(port),
        f"{user}@{host}",
    ]
    subprocess.check_call(ssh + [f"mkdir -p '{remote_out}'"], env=env)
    rsync = [
        "sshpass",
        "-e",
        "rsync",
        "-az",
        "--delete",
        "--exclude",
        "report_figures",
        "-e",
        f"ssh -p {port} -o StrictHostKeyChecking=no",
        f"{job}/",
        f"{user}@{host}:{remote_job}/",
    ]
    subprocess.check_call(rsync, env=env)
    # Keep only this final job under Output/
    if prune_others:
        subprocess.check_call(
            ssh
            + [
                "python3 - <<'PY'\n"
                f"from pathlib import Path\n"
                f"root = Path({remote_out!r})\n"
                f"keep = {name!r}\n"
                "for p in root.iterdir():\n"
                "    if p.name in (keep, 'LATEST.txt'):\n"
                "        continue\n"
                "    if p.is_dir():\n"
                "        import shutil; shutil.rmtree(p)\n"
                "    else:\n"
                "        p.unlink(missing_ok=True)\n"
                "PY"
            ],
            env=env,
        )
    subprocess.check_call(
        ssh + [f"printf '%s\\n' '{remote_job}' > '{remote_out}/LATEST.txt'"],
        env=env,
    )
    if delete_local:
        shutil.rmtree(job, ignore_errors=True)
    return remote_job


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("job", help="Local Output/<job> directory")
    ap.add_argument("--remote-base", default=DEFAULT_REMOTE)
    ap.add_argument("--keep-local", action="store_true")
    args = ap.parse_args()
    remote = deliver_job(Path(args.job), remote_base=args.remote_base, delete_local=not args.keep_local)
    print(remote)


if __name__ == "__main__":
    main()
