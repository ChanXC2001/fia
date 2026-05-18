#!/usr/bin/env python3
"""Validate Phase 5E-B OpenF1 live accumulator outputs."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
ACCUMULATOR = ROOT / "Scripts" / "accumulate_openf1_live_state.py"
FIXTURE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "openf1_live_messages.sample.ndjson"
CURRENT_SAMPLE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.current.sample.json"
MANIFEST = ROOT / "DataSeeds" / "phase5e_openf1_manifest.json"
RUNBOOK = ROOT / "Docs" / "PITLINE_OpenF1_Phase5E_Runbook.md"
APP_SURFACE = ROOT / "PITLINE"

FORBIDDEN_APP_STRINGS = [
    "mqtt.openf1.org",
    "wss://mqtt.openf1.org",
    "api.openf1.org/token",
    "OPENF1_PASSWORD",
    "OPENF1_ACCESS_TOKEN",
]


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def git_output(*args: str) -> str:
    result = subprocess.run(
        ["git", *args],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return result.stdout.strip()


def git_check_ignore(path: str) -> bool:
    result = subprocess.run(
        ["git", "check-ignore", path],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return result.returncode == 0


def app_text_files() -> list[Path]:
    suffixes = {".swift", ".json", ".plist", ".entitlements", ".xcconfig"}
    return [
        path for path in APP_SURFACE.rglob("*")
        if path.is_file() and path.suffix in suffixes
    ]


def main() -> int:
    checks: list[dict[str, Any]] = []

    def add(name: str, ok: bool, detail: Any) -> None:
        checks.append({"name": name, "ok": ok, "detail": detail})

    add("accumulator.exists", ACCUMULATOR.is_file(), str(ACCUMULATOR.relative_to(ROOT)))
    add("fixture.exists", FIXTURE.is_file(), str(FIXTURE.relative_to(ROOT)))
    add("currentSample.exists", CURRENT_SAMPLE.is_file(), str(CURRENT_SAMPLE.relative_to(ROOT)))

    state: dict[str, Any] = read_json(CURRENT_SAMPLE) if CURRENT_SAMPLE.is_file() else {}
    source = state.get("source", {})
    race = state.get("race", {})
    clock = state.get("clock", {})
    standings = state.get("standings", [])
    latest_event = state.get("raceControl", {}).get("latestEvent") or {}

    add("state.schema", state.get("schemaVersion") == "pitline-live-state-v0", state.get("schemaVersion"))
    add("state.sourceKind", source.get("kind") == "openf1-live-accumulator", source)
    add("state.transport", source.get("transport") == "mqtt-ndjson-replay", source.get("transport"))
    add("state.sessionIdentity", source.get("meetingKey") == "1281" and source.get("sessionKey") == "11253", source)
    add("state.messagesAccepted", source.get("acceptedMessages", 0) >= 12, source.get("acceptedMessages"))
    add("state.raceIdentity", race.get("raceId") == "japan" and race.get("status") in {"archiveReplay", "liveReplay"}, race)
    add("state.clockLap", clock.get("state") == "running" and clock.get("lap") == 12 and clock.get("totalLaps") == 53, clock)
    add("state.flag", clock.get("flagState") == "YELLOW", clock)
    add("state.standings", len(standings) >= 5 and standings[0].get("driverNumber") == 12, standings[:5])
    add("state.tyreAndPit", any(
        row.get("driverNumber") == 16
        and row.get("pitStops") == 1
        and row.get("stintNumber") == 2
        and row.get("tyreAgeLaps") == 2
        and row.get("lastPitStopDuration") == 2.74
        and row.get("lastPitLaneDuration") == 22.41
        for row in standings
    ), standings)
    add("state.raceControl", latest_event.get("tone") == "warning" and latest_event.get("driverNumber") == 16, latest_event)
    weather = state.get("weather", {})
    add("state.weather", bool(weather.get("lastSampleAt")) and weather.get("pressure") == 1011.9 and weather.get("windDirection") == 126, weather)

    manifest = read_json(MANIFEST) if MANIFEST.is_file() else {}
    scripts = manifest.get("files", {}).get("scripts", [])
    outputs = manifest.get("outputs", {})
    add("manifest.accumulator", "Scripts/accumulate_openf1_live_state.py" in scripts, scripts)
    add("manifest.currentSample", outputs.get("currentStateSample") == "DataSeeds/openf1/live/samples/PitlineLiveState.current.sample.json", outputs)

    runbook = RUNBOOK.read_text(encoding="utf-8") if RUNBOOK.is_file() else ""
    add("runbook.phase5eb", "Phase 5E-B" in runbook and "accumulate_openf1_live_state.py" in runbook, "documents accumulator workflow")
    add("runbook.currentRuntime", "PitlineLiveState.current.json" in runbook, "documents runtime current state")

    add("security.runtimeIgnored", git_check_ignore("DataSeeds/openf1/live/runtime/PitlineLiveState.current.json"), "runtime current state must be ignored")
    add("security.envNotTracked", not git_output("ls-files", ".env.openf1"), ".env.openf1 must not be tracked")

    leaks: list[str] = []
    for path in app_text_files():
        body = path.read_text(encoding="utf-8", errors="ignore")
        for needle in FORBIDDEN_APP_STRINGS:
            if needle in body:
                leaks.append(f"{path.relative_to(ROOT)} contains {needle}")
    add("security.noOpenF1SecretsInApp", not leaks, leaks[:5] if leaks else "app surface is clean")

    ok = all(item["ok"] for item in checks)
    print(json.dumps({
        "phase": "5E-B-openf1-live-accumulator",
        "ok": ok,
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
