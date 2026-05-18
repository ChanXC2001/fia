#!/usr/bin/env python3
"""Validate Phase 5G live API UI consumption wiring."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def rel(path: Path) -> str:
    return str(path.relative_to(ROOT))


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def read_path(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def check(name: str, ok: bool, detail: object) -> dict[str, object]:
    return {"name": name, "ok": ok, "detail": detail}


def contains(path: str, *needles: str) -> bool:
    text = read(path)
    return all(needle in text for needle in needles)


def contains_text(text: str, *needles: str) -> bool:
    return all(needle in text for needle in needles)


def live_ui_files() -> list[Path]:
    return sorted((ROOT / "PITLINE/Features/LiveRace").glob("*.swift"))


def live_ui_surface() -> str:
    return "\n".join(read_path(path) for path in live_ui_files())


def main() -> int:
    required = [
        "PITLINE/Data/PitlineLiveAPIRepository.swift",
        "PITLINE/Data/PitlineLiveStore.swift",
        "PITLINE/Shell/RootShell.swift",
        "PITLINE/Features/Dashboard/DashboardScreen.swift",
        "PITLINE/Features/LiveRace/LiveRaceSheet.swift",
        "PITLINE/Features/LiveRace/LiveRaceConnectionViews.swift",
        "PITLINE/Features/LiveRace/LiveRaceHeroViews.swift",
        "PITLINE/Features/LiveRace/LiveRaceTimelineViews.swift",
        "PITLINE/Features/LiveRace/LiveRacePreviewViews.swift",
        "PITLINE/Features/LiveRace/LiveRaceScopedState.swift",
        "PITLINETests/PitlineLiveAPITests.swift",
        "PITLINETests/ViewSmokeTests.swift",
        "Docs/PITLINE_OpenF1_Phase5G_Runbook.md",
        "DataSeeds/phase5g_live_ui_manifest.json",
    ]

    checks: list[dict[str, object]] = []
    for path in required:
        checks.append(check(f"exists.{path}", (ROOT / path).is_file(), path))

    if not all(item["ok"] for item in checks):
        print(json.dumps({"phase": "5G-live-ui-consumption", "ok": False, "checks": checks}, indent=2))
        return 1

    live_ui = live_ui_surface()
    checks.extend([
        check(
            "api.sse",
            contains("PITLINE/Data/PitlineLiveAPIRepository.swift", "func liveStateStream()", "/live/stream", "data:"),
            "PitlineLiveAPIClient consumes app-facing SSE stream",
        ),
        check(
            "store.transport",
            contains("PITLINE/Data/PitlineLiveStore.swift", "consumeServerSentEvents", "consumePolling", "PitlineLiveDisplayMapper"),
            "live store uses SSE first and polling fallback",
        ),
        check(
            "root.environment",
            contains("PITLINE/Shell/RootShell.swift", "@State private var liveStore = PitlineLiveStore()", ".environment(liveStore)", "liveStore.start()"),
            "RootShell owns and starts PitlineLiveStore",
        ),
        check(
            "dashboard.liveEntry",
            contains(
                "PITLINE/Features/Dashboard/DashboardScreen.swift",
                "@Environment(PitlineLiveStore.self)",
                "liveActionSubtitle",
                "openLive(nil)",
            ),
            "Dashboard live entry opens the global Live Center instead of a completed race archive",
        ),
        check(
            "liveScreen.connectionBanner",
            contains_text(live_ui, "LiveConnectionBanner", "LiveAPITelemetryGrid", "实时 Live", "displayContext"),
            "LiveRaceScreen renders live API connection and telemetry state across split files",
        ),
        check(
            "liveScreen.raceScoped",
            contains_text(live_ui, "var raceId: String?", "state.race.raceId == raceId", "RaceScopedLiveUnavailableCard"),
            "LiveRaceScreen keeps requested-race pages scoped to matching Live API raceId",
        ),
        check(
            "liveScreen.phase2Interaction",
            contains_text(
                live_ui,
                "LiveEventDigest",
                "EventFilterChip",
                "LiveEventEmptyState",
                "LiveStrategySummaryStrip",
                "connectionMetricValue",
            ),
            "LiveRaceScreen exposes event briefing, counted filters, empty timeline state, and strategy summary",
        ),
        check(
            "liveScreen.phase3NavigationAndImpact",
            contains_text(
                live_ui,
                "ScrollViewReader",
                "LiveRaceSectionRail",
                "LiveEventImpactCard",
                "LiveRaceSectionID.strategy",
                "proxy.scrollTo",
            ),
            "LiveRaceScreen exposes section jump navigation and event impact detail",
        ),
        check(
            "liveScreen.completedArchiveFullRaceControl",
            contains_text(
                live_ui,
                "LiveEventTimelineControls",
                "LiveEventTypeCatalog.makeTypes(for: events)",
                "detail?.raceControlEvents",
                "detail?.overtakes",
                "detail?.pitStops",
                "detail?.weatherSamples",
                "eventDisplayLimit",
            ) and "prefix(8)" not in read("PITLINE/Features/LiveRace/LiveRaceSheet.swift"),
            "Completed race Live replay renders full OpenF1 race-control, overtake, pit, and weather archives with progressive timeline expansion",
        ),
        check(
            "liveScreen.completedArchivePriority",
            contains_text(
                live_ui,
                "requestedRace.status == .done",
                "archiveReplayContext(for: requestedRace, fallback: fallback)",
            ),
            "Completed race Live pages prefer race-scoped archive replay over stale current live API state",
        ),
        check(
            "tests.mapper",
            contains("PITLINETests/PitlineLiveAPITests.swift", "mapsLiveStateIntoDisplayModel", "disabledLiveStore", "expectedRaceControlCounts"),
            "tests cover live API mapping, disabled fallback, and completed 2026 race-control archive counts",
        ),
        check(
            "tests.fullArchiveEvents",
            contains("PITLINETests/PitlineLiveAPITests.swift", "expectedArchiveEventCounts", "lastPitStopDuration", "lastPitLaneDuration"),
            "tests lock full completed-race event totals and official OpenF1 pit duration fields",
        ),
        check(
            "viewSmoke.environment",
            contains("PITLINETests/ViewSmokeTests.swift", ".environment(PitlineLiveStore(client: nil))"),
            "smoke tests inject live store for updated environment contract",
        ),
    ])

    manifest = json.loads(read("DataSeeds/phase5g_live_ui_manifest.json"))
    checks.extend([
        check("manifest.phase", manifest.get("phase") == "5G-live-ui-consumption", manifest.get("phase")),
        check("manifest.status", manifest.get("status") in {"implemented", "validated"}, manifest.get("status")),
        check("manifest.security", manifest.get("security", {}).get("swiftUICallsOpenF1Directly") is False, manifest.get("security")),
    ])

    swift_surface = "\n".join(
        read(path)
        for path in [
            "PITLINE/Data/PitlineLiveAPIRepository.swift",
            "PITLINE/Data/PitlineLiveStore.swift",
            "PITLINE/Shell/RootShell.swift",
            "PITLINE/Features/Dashboard/DashboardScreen.swift",
        ]
    ) + "\n" + live_ui
    forbidden_patterns = [
        r"mqtt\.openf1\.org",
        r"wss://mqtt\.openf1\.org",
        r"api\.openf1\.org/token",
        r"OPENF1_PASSWORD",
        r"OPENF1_ACCESS_TOKEN",
    ]
    leaks = [pattern for pattern in forbidden_patterns if re.search(pattern, swift_surface)]
    checks.append(check("security.noOpenF1SecretsOrDirectHostsInSwift", not leaks, leaks))

    ok = all(item["ok"] for item in checks)
    print(json.dumps({
        "phase": "5G-live-ui-consumption",
        "ok": ok,
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
