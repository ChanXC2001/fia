#!/usr/bin/env python3
"""Run the Phase 5J-4 strict runtime health gate.

Phase 5J-4 hardens the local runtime checks introduced in Phase 5J-3:
LaunchAgent must be installed/loaded, the orchestrator PID must be valid,
the app-facing Live API must be listening, and `/health` must be provable
or explicitly downgraded to a sandbox-aware listener/runtime fallback.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
OPENF1_DIR = DATA_SEEDS / "openf1"


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def tail(text: str, limit: int = 5000) -> str:
    return text if len(text) <= limit else text[-limit:]


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Phase 5J-4 strict runtime health.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--race-id")
    parser.add_argument("--session-type", default="RACE")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--run-network-probe", action="store_true")
    parser.add_argument("--report", type=Path)
    parser.add_argument("--manifest", type=Path, default=DATA_SEEDS / "phase5j_runtime_health_manifest.json")
    args = parser.parse_args()

    report_path = args.report or (OPENF1_DIR / f"phase5j_runtime_health.{args.year}.json")
    inner_report = report_path.with_suffix(".ops-inner.json")
    inner_manifest = report_path.with_suffix(".ops-inner.manifest.json")
    command = [
        sys.executable,
        "Scripts/validate_phase5j_race_weekend_ops.py",
        "--year",
        str(args.year),
        "--session-type",
        args.session_type,
        "--host",
        args.host,
        "--port",
        str(args.port),
        "--require-launch-agent",
        "--require-live-api",
        "--report",
        str(inner_report),
        "--manifest",
        str(inner_manifest),
    ]
    if args.race_id:
        command.extend(["--race-id", args.race_id])
    if args.run_network_probe:
        command.append("--run-network-probe")

    completed = subprocess.run(
        command,
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    try:
        report = json.loads(inner_report.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        report = {
            "phase": "5J-4-runtime-health-hardening",
            "overall": "fail",
            "issueCounts": {"blocker": 1, "warning": 0, "info": 0},
            "checks": [],
        }
    report["phase"] = "5J-4-runtime-health-hardening"
    report["derivedFrom"] = "5J-3-race-weekend-ops-readiness"
    report["strictRuntimeCommand"] = command
    report["strictRuntimeReturncode"] = completed.returncode
    report["strictRuntimeStdoutTail"] = tail(completed.stdout)
    report["strictRuntimeStderrTail"] = tail(completed.stderr)
    write_json(report_path, report)

    manifest = {
        "phase": "5J-4-runtime-health-hardening",
        "generatedAt": report.get("generatedAt"),
        "year": args.year,
        "overall": report.get("overall"),
        "target": report.get("target"),
        "issueCounts": report.get("issueCounts"),
        "report": relative(report_path),
        "strictRuntimeReturncode": completed.returncode,
    }
    write_json(args.manifest, manifest)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report.get("overall") == "pass" and completed.returncode == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
