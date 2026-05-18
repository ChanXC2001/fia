#!/usr/bin/env python3
"""Validate Phase 5F Swift-side PITLINE live API boundary."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / "PITLINE" / "Models" / "PitlineLiveAPIModels.swift"
REPOSITORY = ROOT / "PITLINE" / "Data" / "PitlineLiveAPIRepository.swift"
TESTS = ROOT / "PITLINETests" / "PitlineLiveAPITests.swift"
MANIFEST = ROOT / "DataSeeds" / "phase5f_openf1_manifest.json"
RUNBOOK = ROOT / "Docs" / "PITLINE_OpenF1_Phase5F_Runbook.md"
API_SAMPLE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveApi.current.sample.json"
PBXPROJ = ROOT / "PITLINE.xcodeproj" / "project.pbxproj"

FORBIDDEN_SWIFT_STRINGS = [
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


def has_file_system_sync_root(pbxproj: str, root_path: str) -> bool:
    """Accept Xcode's file-system synchronized group in pbxproj syntax."""
    return (
        "PBXFileSystemSynchronizedRootGroup" in pbxproj
        and f"path = {root_path};" in pbxproj
        and f"{root_path} */ = {{" in pbxproj
    )


def main() -> int:
    checks: list[dict[str, Any]] = []

    def add(name: str, ok: bool, detail: Any) -> None:
        checks.append({"name": name, "ok": ok, "detail": detail})

    add("model.exists", MODEL.is_file(), str(MODEL.relative_to(ROOT)))
    add("repository.exists", REPOSITORY.is_file(), str(REPOSITORY.relative_to(ROOT)))
    add("tests.exists", TESTS.is_file(), str(TESTS.relative_to(ROOT)))
    add("sample.exists", API_SAMPLE.is_file(), str(API_SAMPLE.relative_to(ROOT)))
    add("runbook.exists", RUNBOOK.is_file(), str(RUNBOOK.relative_to(ROOT)))
    add("manifest.exists", MANIFEST.is_file(), str(MANIFEST.relative_to(ROOT)))

    model = MODEL.read_text(encoding="utf-8") if MODEL.is_file() else ""
    repository = REPOSITORY.read_text(encoding="utf-8") if REPOSITORY.is_file() else ""
    tests = TESTS.read_text(encoding="utf-8") if TESTS.is_file() else ""
    pbxproj = PBXPROJ.read_text(encoding="utf-8") if PBXPROJ.is_file() else ""

    add("model.schema", "PitlineLiveAPIState" in model and "pitline-live-api-v0" not in model, "model decodes schema value instead of hardcoding behavior")
    add("model.typedClock", "enum PitlineLiveClockState" in model and "enum PitlineLiveFlagState" in model, "typed clock and flag enums")
    add("model.activitySummary", "ActivitySummary" in model and "activitySummary" in model, "ActivityKit-ready summary seam")
    add("repository.provider", "protocol PitlineLiveStateProviding" in repository, "provider protocol exists")
    add("repository.client", "PitlineLiveAPIClient" in repository and "/live/current" in repository, "client targets app-facing endpoint")
    add("repository.file", "PitlineLiveFileRepository" in repository, "file adapter exists")
    add("repository.devFlag", "PITLINE_LIVE_API_BASE_URL" in repository and "#if DEBUG" in repository, "dev URL is gated by DEBUG")
    add("tests.sample", "PitlineLiveApi.current.sample.json" in tests and "openF1Direct == false" in tests, "tests decode sample and security flag")
    add("project.fileSyncApp", has_file_system_sync_root(pbxproj, "PITLINE"), "app target uses file-system synchronized group")
    add("project.fileSyncTests", has_file_system_sync_root(pbxproj, "PITLINETests"), "test target uses file-system synchronized group")

    sample = read_json(API_SAMPLE) if API_SAMPLE.is_file() else {}
    add("sample.schema", sample.get("schemaVersion") == "pitline-live-api-v0", sample.get("schemaVersion"))
    add("sample.openF1Direct", sample.get("source", {}).get("openF1Direct") is False, sample.get("source"))

    manifest = read_json(MANIFEST) if MANIFEST.is_file() else {}
    add("manifest.phase", manifest.get("phase") == "5F-swift-live-api-adapter", manifest.get("phase"))
    add("manifest.files", str(MODEL.relative_to(ROOT)) in manifest.get("files", {}).get("swift", []), manifest.get("files"))
    add("manifest.security", manifest.get("securityPolicy", {}).get("swiftUICallsOpenF1Directly") is False, manifest.get("securityPolicy"))

    runbook = RUNBOOK.read_text(encoding="utf-8") if RUNBOOK.is_file() else ""
    add("runbook.boundary", "Phase 5F" in runbook and "PITLINE_LIVE_API_BASE_URL" in runbook, "documents Swift dev boundary")
    add("runbook.noUI", "No UI screen consumes the live API in this phase" in runbook, "documents no UI consumption")

    leaks: list[str] = []
    for path in [MODEL, REPOSITORY, TESTS]:
        if not path.is_file():
            continue
        body = path.read_text(encoding="utf-8")
        for needle in FORBIDDEN_SWIFT_STRINGS:
            if needle in body:
                leaks.append(f"{path.relative_to(ROOT)} contains {needle}")
    add("security.noOpenF1SecretsInSwift", not leaks, leaks if leaks else "swift surface is clean")
    add("security.envNotTracked", not git_output("ls-files", ".env.openf1"), ".env.openf1 must not be tracked")

    ok = all(item["ok"] for item in checks)
    print(json.dumps({
        "phase": "5F-swift-live-api-adapter",
        "ok": ok,
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
