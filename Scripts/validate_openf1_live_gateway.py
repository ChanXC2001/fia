#!/usr/bin/env python3
"""Validate the Phase 5E OpenF1 live gateway boundary and live-state sample."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
LIVE_SAMPLE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.sample.json"
GATEWAY = ROOT / "Scripts" / "openf1_live_gateway.py"
BUILDER = ROOT / "Scripts" / "build_openf1_live_state_sample.py"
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

    add("builder.exists", BUILDER.is_file(), str(BUILDER.relative_to(ROOT)))
    add("gateway.exists", GATEWAY.is_file(), str(GATEWAY.relative_to(ROOT)))
    add("runbook.exists", RUNBOOK.is_file(), str(RUNBOOK.relative_to(ROOT)))
    add("manifest.exists", MANIFEST.is_file(), str(MANIFEST.relative_to(ROOT)))

    sample: dict[str, Any] = {}
    if LIVE_SAMPLE.is_file():
        sample = read_json(LIVE_SAMPLE)
    add("sample.exists", LIVE_SAMPLE.is_file(), str(LIVE_SAMPLE.relative_to(ROOT)))
    add("sample.schema", sample.get("schemaVersion") == "pitline-live-state-v0", sample.get("schemaVersion"))
    add("sample.source", sample.get("source", {}).get("recommendedUpstreamTransport") == "mqtt", sample.get("source"))
    add("sample.topics", "v1/laps" in sample.get("source", {}).get("topics", []), sample.get("source", {}).get("topics"))
    add("sample.race", bool(sample.get("race", {}).get("raceId")), sample.get("race"))
    add("sample.clock", bool(sample.get("clock", {}).get("lastUpdatedAt")), sample.get("clock"))
    add("sample.standings", len(sample.get("standings", [])) >= 10, f"{len(sample.get('standings', []))} standings")
    add(
        "sample.raceControl",
        len(sample.get("raceControl", {}).get("events", [])) > 0,
        f"{len(sample.get('raceControl', {}).get('events', []))} events",
    )
    add("sample.weather", bool(sample.get("weather", {}).get("sampleCount")), sample.get("weather"))

    if RUNBOOK.is_file():
        runbook = RUNBOOK.read_text(encoding="utf-8")
    else:
        runbook = ""
    add("runbook.mqttBoundary", "OpenF1 MQTT" in runbook and "PITLINE backend" in runbook, "documents backend MQTT boundary")
    add("runbook.noDirectSwiftUI", "SwiftUI must not call OpenF1 directly" in runbook, "documents no direct app connection")
    add("runbook.validationCommand", "validate_openf1_live_gateway.py" in runbook, "documents validation command")

    if MANIFEST.is_file():
        manifest = read_json(MANIFEST)
    else:
        manifest = {}
    add("manifest.phase", manifest.get("phase") == "5E-openf1-live-gateway", manifest.get("phase"))
    add("manifest.status", manifest.get("status") in {"implemented", "validated"}, manifest.get("status"))
    add("manifest.security", manifest.get("securityPolicy", {}).get("swiftUICallsOpenF1Directly") is False, manifest.get("securityPolicy"))

    add("security.envIgnored", git_check_ignore(".env.openf1"), ".env.openf1 must be ignored by git")
    add("security.runtimeIgnored", git_check_ignore("DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson"), "runtime live captures must be ignored")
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
        "phase": "5E-openf1-live-gateway",
        "ok": ok,
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
