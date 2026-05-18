#!/usr/bin/env python3
"""Validate Phase 5H runtime live UI smoke wiring."""

from __future__ import annotations

import json
import re
import subprocess
import sys
from fnmatch import fnmatch
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
TMP = Path("/private/tmp/pitline_phase5h")
REPORT = TMP / "Phase5HLiveUiSmoke.report.json"


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def read_path(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def has_local_git_repository() -> bool:
    return (ROOT / ".git").exists()


def gitignore_ignores(path: str) -> bool:
    gitignore = ROOT / ".gitignore"
    if not gitignore.is_file():
        return False

    candidate = path.strip().lstrip("/")
    candidate_name = Path(candidate).name
    for raw_line in gitignore.read_text(encoding="utf-8").splitlines():
        pattern = raw_line.strip()
        if not pattern or pattern.startswith("#") or pattern.startswith("!"):
            continue

        pattern = pattern.lstrip("/")
        is_directory_pattern = pattern.endswith("/")
        normalized = pattern.rstrip("/")

        if is_directory_pattern:
            if candidate == normalized or candidate.startswith(f"{normalized}/"):
                return True
            continue

        if "/" not in normalized and fnmatch(candidate_name, normalized):
            return True
        if fnmatch(candidate, normalized):
            return True

    return False


def git_output(*args: str) -> str:
    if not has_local_git_repository():
        return ""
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
    if not has_local_git_repository():
        return gitignore_ignores(path)
    result = subprocess.run(
        ["git", "check-ignore", path],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return result.returncode == 0


def run_smoke() -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [
            sys.executable,
            "Scripts/run_phase5h_live_ui_smoke.py",
            "--mode",
            "replay",
            "--runtime-dir",
            str(TMP),
            "--report",
            str(REPORT),
            "--generated-at",
            "2026-03-29T05:16:30Z",
            "--now",
            "2026-03-29T05:16:30Z",
        ],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )


def check(name: str, ok: bool, detail: Any) -> dict[str, Any]:
    return {"name": name, "ok": ok, "detail": detail}


def contains_text(text: str, *needles: str) -> bool:
    return all(needle in text for needle in needles)


def live_ui_files() -> list[Path]:
    return sorted((ROOT / "PITLINE/Features/LiveRace").glob("*.swift"))


def live_ui_surface() -> str:
    return "\n".join(read_path(path) for path in live_ui_files())


def main() -> int:
    checks: list[dict[str, Any]] = []
    required = [
        "Scripts/run_phase5h_live_ui_smoke.py",
        "Scripts/validate_phase5h_runtime_live_ui.py",
        "Scripts/openf1_live_gateway.py",
        "Scripts/accumulate_openf1_live_state.py",
        "Scripts/serve_pitline_live_state.py",
        "PITLINE/Data/PitlineLiveStore.swift",
        "PITLINE/Features/Dashboard/DashboardScreen.swift",
        "PITLINE/Features/LiveRace/LiveRaceSheet.swift",
        "PITLINE/Features/LiveRace/LiveRaceConnectionViews.swift",
        "PITLINE/Features/LiveRace/LiveRaceHeroViews.swift",
        "PITLINE/Features/LiveRace/LiveRaceTimelineViews.swift",
        "PITLINE/Features/LiveRace/LiveRacePreviewViews.swift",
        "PITLINE/Features/LiveRace/LiveRaceScopedState.swift",
        "Docs/PITLINE_OpenF1_Phase5H_Runbook.md",
        "DataSeeds/phase5h_live_ui_manifest.json",
    ]
    for path in required:
        checks.append(check(f"exists.{path}", (ROOT / path).is_file(), path))

    if all(item["ok"] for item in checks):
        result = run_smoke()
        checks.append(check("smoke.command", result.returncode == 0, {
            "stdout": result.stdout.strip(),
            "stderr": result.stderr.strip(),
        }))
        report = read_json(REPORT) if REPORT.is_file() else {}
        checks.extend([
            check("smoke.report.ok", report.get("ok") is True, report.get("ok")),
            check("smoke.runtime.statusLive", report.get("runtimeState", {}).get("race", {}).get("status") == "live", report.get("runtimeState", {}).get("race")),
            check("smoke.payload.statusLive", report.get("appPayload", {}).get("race", {}).get("status") == "live", report.get("appPayload", {}).get("race")),
            check("smoke.payload.openF1DirectFalse", report.get("appPayload", {}).get("source", {}).get("openF1Direct") is False, report.get("appPayload", {}).get("source")),
            check("smoke.ui.expected", report.get("uiExpected", {}).get("dashboardEntry") == "Live API 比赛中心", report.get("uiExpected")),
        ])

    manifest = json.loads(read("DataSeeds/phase5h_live_ui_manifest.json")) if (ROOT / "DataSeeds/phase5h_live_ui_manifest.json").is_file() else {}
    checks.extend([
        check("manifest.phase", manifest.get("phase") == "5H-runtime-live-ui-smoke", manifest.get("phase")),
        check("manifest.status", manifest.get("status") in {"implemented", "validated"}, manifest.get("status")),
        check("manifest.security", manifest.get("security", {}).get("swiftUICallsOpenF1Directly") is False, manifest.get("security")),
    ])

    runbook = read("Docs/PITLINE_OpenF1_Phase5H_Runbook.md") if (ROOT / "Docs/PITLINE_OpenF1_Phase5H_Runbook.md").is_file() else ""
    checks.append(check("runbook.commands", "run_phase5h_live_ui_smoke.py" in runbook and "PITLINE_LIVE_API_BASE_URL" in runbook, "documents runtime smoke and app env"))

    live_ui = live_ui_surface()
    checks.append(check(
        "liveScreen.raceScoped",
        contains_text(live_ui, "var raceId: String?", "state.race.raceId == raceId", "RaceScopedLiveUnavailableCard"),
        "LiveRaceScreen keeps requested-race pages scoped to matching Live API raceId",
    ))

    checks.append(check("security.envIgnored", git_check_ignore(".env.openf1"), ".env.openf1 must stay ignored"))
    checks.append(check("security.runtimeIgnored", git_check_ignore("DataSeeds/openf1/live/runtime/PitlineLiveState.current.json"), "runtime state must stay ignored"))
    checks.append(check("security.envNotTracked", not git_output("ls-files", ".env.openf1"), ".env.openf1 must not be tracked"))

    swift_surface = "\n".join(
        read(path)
        for path in [
            "PITLINE/Data/PitlineLiveAPIRepository.swift",
            "PITLINE/Data/PitlineLiveStore.swift",
            "PITLINE/Shell/RootShell.swift",
            "PITLINE/Features/Dashboard/DashboardScreen.swift",
        ]
    ) + "\n" + live_ui
    forbidden = [
        r"mqtt\.openf1\.org",
        r"wss://mqtt\.openf1\.org",
        r"api\.openf1\.org/token",
        r"OPENF1_PASSWORD",
        r"OPENF1_ACCESS_TOKEN",
    ]
    leaks = [pattern for pattern in forbidden if re.search(pattern, swift_surface)]
    checks.append(check("security.noOpenF1SecretsOrDirectHostsInSwift", not leaks, leaks))

    ok = all(item["ok"] for item in checks)
    print(json.dumps({
        "phase": "5H-runtime-live-ui-smoke",
        "ok": ok,
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
