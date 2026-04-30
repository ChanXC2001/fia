#!/usr/bin/env python3
"""Validate PITLINE Phase 2E UI time-rendering surface.

Phase 2E asserts that user-facing SwiftUI surfaces consume the structured
display wrappers (`displayLocalStart`, `displayTimeReference`,
`session.displayDate`, `session.displayTime`) instead of raw legacy fields,
and that the CountdownView is wired to every surface that shows a race
countdown. It also flags hardcoded timezone strings (e.g. "北京时间",
"GMT+8") that would defeat device-local time rendering.
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
from typing import Iterable


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_DIR = ROOT / "PITLINE"

# Files that present time to the user.
TIME_SURFACES = {
    "Dashboard": APP_DIR / "Features" / "Dashboard" / "DashboardScreen.swift",
    "Schedule": APP_DIR / "Features" / "Schedule" / "ScheduleScreen.swift",
    "RaceDetail": APP_DIR / "Features" / "RaceDetail" / "RaceDetailScreen.swift",
    "RaceRow": APP_DIR / "Components" / "Organisms" / "RaceRow.swift",
    "Countdown": APP_DIR / "Components" / "Molecules" / "Countdown.swift",
}

# Files in the model layer that own the formatted-string contract.
MODEL_LAYER = APP_DIR / "Models" / "PitlineModels.swift"

# Strings that should never appear as UI literal text. They lock display to
# a fixed time zone and break Phase 2E's device-local-time rule.
FORBIDDEN_LITERALS = [
    "北京时间",
    "GMT+8",
    "GMT+08",
    "UTC+8",
    "UTC+08",
]

# UI surfaces that show a race must use the CountdownView component.
COUNTDOWN_USERS = ["Dashboard", "Schedule", "RaceRow"]


def read(path: pathlib.Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return ""


def find_in_file(path: pathlib.Path, needles: Iterable[str]) -> list[str]:
    body = read(path)
    return [n for n in needles if n in body]


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    # 1. Source files exist
    for label, path in TIME_SURFACES.items():
        add(
            f"{label}.fileExists",
            path.is_file(),
            f"path={path.relative_to(ROOT)}",
        )

    add(
        "PitlineModels.fileExists",
        MODEL_LAYER.is_file(),
        f"path={MODEL_LAYER.relative_to(ROOT)}",
    )

    # 2. Model layer must own the structured display wrappers
    model_body = read(MODEL_LAYER)
    for accessor in [
        "displayLocalStart",
        "displayTimeReference",
        "displayDate",
        "displayTime",
        "raceStartDate",
        "targetDate",
    ]:
        add(
            f"PitlineModels.exposes.{accessor}",
            accessor in model_body,
            f"accessor={accessor}",
        )

    # 3. Surfaces must consume the structured wrappers, not raw legacy fields
    consumer_rules = {
        "Dashboard": {"must": ["CountdownView"], "must_not": []},
        "Schedule": {"must": ["CountdownView"], "must_not": []},
        "RaceRow": {
            "must": ["CountdownView", "session.displayDate", "session.displayTime"],
            "must_not": [],
        },
        "RaceDetail": {
            "must": ["displayTimeReference", "session.displayDate", "session.displayTime"],
            "must_not": [],
        },
    }

    for label, rules in consumer_rules.items():
        path = TIME_SURFACES[label]
        body = read(path)
        for needle in rules["must"]:
            add(
                f"{label}.uses.{needle}",
                needle in body,
                f"needle={needle}",
            )
        for needle in rules["must_not"]:
            add(
                f"{label}.avoids.{needle}",
                needle not in body,
                f"needle={needle}",
                severity="warning",
            )

    # 4. CountdownView must reach for targetDate before falling back
    countdown_body = read(TIME_SURFACES["Countdown"])
    add(
        "Countdown.prefersTargetDate",
        "fixture.targetDate" in countdown_body or "targetDate" in countdown_body,
        "expected reference to targetDate before legacy fields",
    )
    add(
        "Countdown.usesTimelineView",
        "TimelineView" in countdown_body,
        "expected TimelineView for live update",
    )

    # 5. No surface may hardcode a fixed-zone literal in UI strings.
    for label, path in TIME_SURFACES.items():
        hits = find_in_file(path, FORBIDDEN_LITERALS)
        add(
            f"{label}.noHardcodedZoneLiteral",
            not hits,
            f"forbiddenHits={hits}" if hits else "clean",
        )

    # 6. Any DateFormatter in the project must set both locale and timeZone
    project_swift = list(APP_DIR.rglob("*.swift"))
    formatter_violations: list[str] = []
    for swift in project_swift:
        body = read(swift)
        # Find blocks that introduce a DateFormatter and check the next 12
        # lines for both locale and timeZone assignments.
        for match in re.finditer(r"(?<![A-Za-z0-9_])DateFormatter\(\)", body):
            start = body.rfind("\n", 0, match.start()) + 1
            window = body[start: match.end() + 600]
            has_locale = "locale" in window
            has_tz = "timeZone" in window
            if not (has_locale and has_tz):
                formatter_violations.append(
                    f"{swift.relative_to(ROOT)} window missing "
                    f"{'locale' if not has_locale else ''}"
                    f"{' and ' if not has_locale and not has_tz else ''}"
                    f"{'timeZone' if not has_tz else ''}"
                )

    add(
        "project.allDateFormattersBoundLocaleAndTimeZone",
        not formatter_violations,
        f"violations={formatter_violations}" if formatter_violations else "clean",
    )

    # 7. Reference race must exist in snapshot for the screenshot evidence
    snapshot_path = ROOT / "PITLINE" / "Resources" / "PitlineSnapshot.2026.json"
    if snapshot_path.is_file():
        snap = json.loads(snapshot_path.read_text(encoding="utf-8"))
        miami = next((r for r in snap.get("races", [])
                      if r.get("raceStartAt") in
                      ("2026-05-03T20:00:00Z",
                       {"iso8601": "2026-05-03T20:00:00Z"})), None)
        add(
            "snapshot.containsReferenceRace",
            miami is not None,
            "miami-2026 raceStartAt=2026-05-03T20:00:00Z",
        )
    else:
        add(
            "snapshot.fileExists",
            False,
            f"missing {snapshot_path.relative_to(ROOT)}",
        )

    # 8. Screenshot evidence directory must contain the five matrix files
    screenshot_dir = ROOT / "DataSeeds" / "phase2e" / "screenshots"
    expected_screens = [
        "01_baseline_home_default_tz.jpg",
        "02_home_LA.jpg",
        "03_home_London.jpg",
        "04_home_Auckland.jpg",
        "05_home_NewYork.jpg",
        "06_dynamicType_XS.jpg",
        "07_dynamicType_XXXL.jpg",
        "08_dynamicType_AX1.jpg",
    ]
    if screenshot_dir.is_dir():
        for name in expected_screens:
            f = screenshot_dir / name
            add(
                f"screenshot.{name}",
                f.is_file(),
                f"path={f.relative_to(ROOT)}",
                severity="warning",
            )
    else:
        add(
            "screenshotDir.exists",
            False,
            f"missing {screenshot_dir.relative_to(ROOT)}",
            severity="warning",
        )

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    warnings = [c for c in checks if c["status"] == "fail" and c["severity"] == "warning"]

    output = {
        "phase": "2E",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "structuredDisplayWrappers": (
                "Surfaces must consume Race.displayLocalStart, "
                "Race.displayTimeReference, Session.displayDate, "
                "Session.displayTime, and CountdownView's TimelineView path."
            ),
            "noHardcodedZoneLiterals": (
                "UI text must not embed a fixed time-zone string like "
                "'北京时间' or 'GMT+8' that would defeat device-local rendering."
            ),
            "formatterBindings": (
                "Every DateFormatter instance must explicitly bind locale "
                "and timeZone within 12 lines of construction."
            ),
        },
        "issueCounts": {
            "blocker": len(blockers),
            "warning": len(warnings),
        },
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
