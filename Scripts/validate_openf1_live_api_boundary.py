#!/usr/bin/env python3
"""Validate Phase 5E-C PITLINE app-facing live API boundary."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
API_SERVER = ROOT / "Scripts" / "serve_pitline_live_state.py"
API_SAMPLE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveApi.current.sample.json"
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

FORBIDDEN_API_SAMPLE_STRINGS = [
    "mqtt.openf1.org",
    "wss://mqtt.openf1.org",
    "OPENF1_PASSWORD",
    "OPENF1_ACCESS_TOKEN",
    "v1/position",
    "v1/intervals",
    "v1/race_control",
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

    add("server.exists", API_SERVER.is_file(), str(API_SERVER.relative_to(ROOT)))
    add("currentSample.exists", CURRENT_SAMPLE.is_file(), str(CURRENT_SAMPLE.relative_to(ROOT)))
    add("apiSample.exists", API_SAMPLE.is_file(), str(API_SAMPLE.relative_to(ROOT)))

    sample: dict[str, Any] = read_json(API_SAMPLE) if API_SAMPLE.is_file() else {}
    sample_body = API_SAMPLE.read_text(encoding="utf-8") if API_SAMPLE.is_file() else ""
    source = sample.get("source", {})
    capabilities = sample.get("capabilities", {})
    race = sample.get("race", {})
    clock = sample.get("clock", {})
    top = sample.get("topStandings", [])

    add("api.schema", sample.get("schemaVersion") == "pitline-live-api-v0", sample.get("schemaVersion"))
    add("api.sourceKind", source.get("kind") == "pitline-live-api-adapter", source)
    add("api.openF1DirectFalse", source.get("openF1Direct") is False, source)
    add("api.capabilities", capabilities.get("polling") is True and capabilities.get("serverSentEvents") is True, capabilities)
    add("api.noRawTopics", not any(needle in sample_body for needle in FORBIDDEN_API_SAMPLE_STRINGS), "app payload hides OpenF1 topics and credentials")
    add("api.race", race.get("raceId") == "japan" and race.get("status") in {"archiveReplay", "liveReplay"}, race)
    add("api.clock", clock.get("lap") == 12 and clock.get("flagState") == "YELLOW", clock)
    add("api.topStandings", 5 <= len(top) <= 20 and top[0].get("driverNumber") == 12, top)
    add("api.strategyFields", any(
        row.get("driverNumber") == 16
        and row.get("pitStops") == 1
        and row.get("stintNumber") == 2
        and row.get("tyreAgeLaps") == 2
        for row in top
    ), top)
    add("api.latestEvent", sample.get("latestEvent", {}).get("type") == "yellowFlag", sample.get("latestEvent"))
    add("api.recentEvents", len(sample.get("recentEvents", [])) >= 1, sample.get("recentEvents"))
    weather = sample.get("weather", {})
    add("api.weatherFields", weather.get("pressure") == 1011.9 and weather.get("windDirection") == 126, weather)

    manifest = read_json(MANIFEST) if MANIFEST.is_file() else {}
    scripts = manifest.get("files", {}).get("scripts", [])
    outputs = manifest.get("outputs", {})
    endpoints = manifest.get("appFacingBoundary", {}).get("endpoints", [])
    add("manifest.server", "Scripts/serve_pitline_live_state.py" in scripts, scripts)
    add("manifest.validator", "Scripts/validate_openf1_live_api_boundary.py" in scripts, scripts)
    add("manifest.apiSample", outputs.get("appFacingCurrentSample") == "DataSeeds/openf1/live/samples/PitlineLiveApi.current.sample.json", outputs)
    add("manifest.endpoints", "/live/current" in endpoints and "/live/stream" in endpoints, endpoints)

    runbook = RUNBOOK.read_text(encoding="utf-8") if RUNBOOK.is_file() else ""
    add("runbook.phase5ec", "Phase 5E-C" in runbook and "serve_pitline_live_state.py" in runbook, "documents API adapter workflow")
    add("runbook.noDirectOpenF1", "does not expose OpenF1 topics" in runbook, "documents app-facing boundary")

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
        "phase": "5E-C-live-api-boundary",
        "ok": ok,
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
