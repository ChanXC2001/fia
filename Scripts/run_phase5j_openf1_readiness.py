#!/usr/bin/env python3
"""Run the Phase 5J-2 local OpenF1 readiness chain.

This is the operational gate before opening PITLINE for the next race
weekend. It keeps all OpenF1 work outside the iOS runtime:

1. Optionally refresh low-frequency OpenF1 metadata.
2. Reconcile local schedule seeds against OpenF1 session times.
3. Rebuild the local SQLite archive and app snapshot.
4. Copy generated resources into the app bundle.
5. Run the archive/live/readiness validators.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
BUILD_DIR = DATA_SEEDS / "build"
OPENF1_DIR = DATA_SEEDS / "openf1"
APP_RESOURCES = ROOT / "PITLINE" / "Resources"

DEFAULT_REPORT_DIR = OPENF1_DIR
DEFAULT_MANIFEST = DATA_SEEDS / "phase5j_openf1_manifest.json"


def now_utc() -> dt.datetime:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0)


def parse_instant(value: str | None) -> dt.datetime:
    if not value:
        return now_utc()
    text = value.replace("Z", "+00:00")
    parsed = dt.datetime.fromisoformat(text)
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=dt.timezone.utc)
    return parsed.astimezone(dt.timezone.utc).replace(microsecond=0)


def iso(value: dt.datetime) -> str:
    return value.astimezone(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def tail(text: str, limit: int = 5000) -> str:
    if len(text) <= limit:
        return text
    return text[-limit:]


def run_step(name: str, command: list[str]) -> dict[str, Any]:
    started = time.monotonic()
    completed = subprocess.run(
        command,
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return {
        "name": name,
        "command": command,
        "returncode": completed.returncode,
        "durationSeconds": round(time.monotonic() - started, 3),
        "stdoutTail": tail(completed.stdout),
        "stderrTail": tail(completed.stderr),
        "ok": completed.returncode == 0,
    }


def step_failed(steps: list[dict[str, Any]]) -> bool:
    return any(step.get("ok") is False for step in steps)


def copy_resource(source: Path, destination: Path) -> dict[str, Any]:
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
    return {
        "source": relative(source),
        "destination": relative(destination),
        "bytes": destination.stat().st_size,
    }


def validator_commands(year: int, completed_before: str, include_live: bool) -> list[tuple[str, list[str]]]:
    commands: list[tuple[str, list[str]]] = [
        (
            "schedule_drift_gate",
            [
                sys.executable,
                "Scripts/validate_openf1_schedule_drift.py",
                "--year",
                str(year),
                "--completed-before",
                completed_before,
                "--fail-on-drift",
            ],
        ),
        (
            "metadata_import",
            [sys.executable, "Scripts/validate_openf1_metadata_import.py"],
        ),
        (
            "session_details",
            [
                sys.executable,
                "Scripts/validate_openf1_session_details.py",
                "--years",
                f"2023-{year}",
                "--required-years",
                str(year),
                "--completed-before",
                completed_before,
            ],
        ),
    ]
    if year == 2026:
        commands.append((
            "completed_openf1_archive",
            [
                sys.executable,
                "Scripts/validate_2026_completed_openf1_archive.py",
                "--completed-before",
                completed_before,
            ],
        ))
    commands.extend([
        (
            "data_quality",
            [sys.executable, "Scripts/validate_pitline_data_quality.py", "--year", str(year)],
        ),
        (
            "sqlite_runtime",
            [sys.executable, "Scripts/validate_phase3b_sqlite_runtime.py"],
        ),
        (
            "ui_time_surface",
            [sys.executable, "Scripts/validate_phase2e_ui_time_surface.py"],
        ),
    ])
    if include_live:
        commands.extend([
            (
                "canada_live_readiness",
                [sys.executable, "Scripts/validate_canada_live_readiness.py"],
            ),
            (
                "live_accumulator",
                [sys.executable, "Scripts/validate_openf1_live_accumulator.py"],
            ),
            (
                "live_api_boundary",
                [sys.executable, "Scripts/validate_openf1_live_api_boundary.py"],
            ),
            (
                "phase5f_live_api_swift",
                [sys.executable, "Scripts/validate_phase5f_live_api_swift.py"],
            ),
            (
                "phase5g_live_ui",
                [sys.executable, "Scripts/validate_phase5g_live_ui.py"],
            ),
            (
                "phase5h_runtime_live_ui",
                [sys.executable, "Scripts/validate_phase5h_runtime_live_ui.py"],
            ),
        ])
    return commands


def main() -> int:
    parser = argparse.ArgumentParser(description="Run Phase 5J-2 local OpenF1 readiness chain.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--completed-before", help="UTC cutoff for status derivation. Default: now.")
    parser.add_argument("--fetch-metadata", action="store_true", help="Refresh OpenF1 meetings/sessions before gating.")
    parser.add_argument("--authenticated", action="store_true", help="Pass --authenticated to fetch_openf1_metadata.py.")
    parser.add_argument("--include-drivers", action="store_true", help="Fetch OpenF1 drivers too. Default fetches schedule metadata only.")
    parser.add_argument("--apply-schedule-drift", action="store_true", help="Apply OpenF1-derived schedule drift before rebuilding resources.")
    parser.add_argument("--no-copy-resources", action="store_true", help="Leave generated SQLite/snapshot in DataSeeds/build only.")
    parser.add_argument("--skip-live-validators", action="store_true", help="Run data/archive validators only.")
    parser.add_argument("--report", type=Path, help="Report path. Defaults to DataSeeds/openf1/phase5j_readiness.<year>.json.")
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    args = parser.parse_args()

    completed_before = iso(parse_instant(args.completed_before))
    report_path = args.report or (DEFAULT_REPORT_DIR / f"phase5j_readiness.{args.year}.json")
    started_at = now_utc()
    steps: list[dict[str, Any]] = []
    copied_resources: list[dict[str, Any]] = []

    if args.fetch_metadata:
        fetch_cmd = [
            sys.executable,
            "Scripts/fetch_openf1_metadata.py",
            "--years",
            str(args.year),
            "--min-interval",
            "0.4",
            "--timeout",
            "30",
        ]
        if args.authenticated:
            fetch_cmd.append("--authenticated")
        if not args.include_drivers:
            fetch_cmd.append("--skip-drivers")
        steps.append(run_step("fetch_openf1_metadata", fetch_cmd))

    if not step_failed(steps):
        schedule_cmd = [
            sys.executable,
            "Scripts/validate_openf1_schedule_drift.py",
            "--year",
            str(args.year),
            "--completed-before",
            completed_before,
        ]
        if args.apply_schedule_drift:
            schedule_cmd.append("--apply")
        else:
            schedule_cmd.append("--fail-on-drift")
        steps.append(run_step("schedule_drift_reconcile", schedule_cmd))

    if not step_failed(steps):
        steps.append(run_step("build_archive", [sys.executable, "Scripts/build_pitline_archive.py", "--overwrite"]))

    if not step_failed(steps):
        steps.append(run_step("assemble_snapshot", [sys.executable, "Scripts/assemble_pitline_snapshot.py", "--year", str(args.year)]))

    if not step_failed(steps) and not args.no_copy_resources:
        try:
            copied_resources.append(copy_resource(BUILD_DIR / "PitlineArchive.seed.sqlite", APP_RESOURCES / "PitlineArchive.sqlite"))
            copied_resources.append(copy_resource(BUILD_DIR / f"PitlineSnapshot.{args.year}.json", APP_RESOURCES / f"PitlineSnapshot.{args.year}.json"))
            steps.append({
                "name": "copy_app_resources",
                "command": ["copy", "DataSeeds/build resources", "PITLINE/Resources"],
                "returncode": 0,
                "durationSeconds": 0,
                "stdoutTail": json.dumps(copied_resources, ensure_ascii=False, indent=2),
                "stderrTail": "",
                "ok": True,
            })
        except OSError as error:
            steps.append({
                "name": "copy_app_resources",
                "command": ["copy", "DataSeeds/build resources", "PITLINE/Resources"],
                "returncode": 1,
                "durationSeconds": 0,
                "stdoutTail": "",
                "stderrTail": str(error),
                "ok": False,
            })

    if not step_failed(steps):
        for name, command in validator_commands(args.year, completed_before, include_live=not args.skip_live_validators):
            steps.append(run_step(name, command))
            if step_failed([steps[-1]]):
                break

    schedule_report = read_json(OPENF1_DIR / f"openf1_schedule_drift.{args.year}.json", {})
    fetch_manifest = read_json(OPENF1_DIR / "openf1_fetch_manifest.json", {})
    finished_at = now_utc()
    report = {
        "phase": "5J-2-openf1-local-readiness-chain",
        "generatedAt": iso(finished_at),
        "startedAt": iso(started_at),
        "durationSeconds": round((finished_at - started_at).total_seconds(), 3),
        "year": args.year,
        "completedBefore": completed_before,
        "overall": "pass" if not step_failed(steps) else "fail",
        "options": {
            "fetchMetadata": args.fetch_metadata,
            "authenticatedFetch": args.authenticated,
            "includeDrivers": args.include_drivers,
            "applyScheduleDrift": args.apply_schedule_drift,
            "copyResources": not args.no_copy_resources,
            "includeLiveValidators": not args.skip_live_validators,
        },
        "scheduleDrift": {
            "overall": schedule_report.get("overall"),
            "changeCounts": schedule_report.get("changeCounts"),
            "source": schedule_report.get("source"),
            "report": relative(OPENF1_DIR / f"openf1_schedule_drift.{args.year}.json"),
        },
        "openF1Fetch": {
            "generatedAt": fetch_manifest.get("generatedAt"),
            "authenticated": fetch_manifest.get("authenticated"),
            "years": fetch_manifest.get("years"),
        },
        "copiedResources": copied_resources,
        "steps": steps,
    }
    write_json(report_path, report)

    manifest = {
        "phase": "5J-2-openf1-local-readiness-chain",
        "generatedAt": report["generatedAt"],
        "year": args.year,
        "completedBefore": completed_before,
        "overall": report["overall"],
        "report": relative(report_path),
        "scheduleDriftReport": relative(OPENF1_DIR / f"openf1_schedule_drift.{args.year}.json"),
        "appResources": [item["destination"] for item in copied_resources],
    }
    write_json(args.manifest, manifest)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report["overall"] == "pass" else 1


if __name__ == "__main__":
    raise SystemExit(main())
