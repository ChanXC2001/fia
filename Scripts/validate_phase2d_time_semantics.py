#!/usr/bin/env python3
"""Validate PITLINE Phase 2D time semantics.

Phase 2D treats generated ISO8601 values as absolute instants and legacy
display strings as fallback-only UI copy.
"""

from __future__ import annotations

import json
import pathlib
import sys
from datetime import datetime, timezone
from typing import Any


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_SNAPSHOT = ROOT / "PITLINE" / "Resources" / "PitlineSnapshot.2026.json"


def parse_instant(value: Any) -> datetime | None:
    if isinstance(value, str):
        raw = value
    elif isinstance(value, dict):
        raw = value.get("iso8601")
    else:
        return None

    if not raw:
        return None
    if raw.endswith("Z"):
        raw = raw[:-1] + "+00:00"
    try:
        parsed = datetime.fromisoformat(raw)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed.astimezone(timezone.utc)


def main() -> int:
    snapshot = json.loads(APP_SNAPSHOT.read_text(encoding="utf-8"))
    now = datetime.now(timezone.utc)
    checks: list[dict[str, str]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    races = snapshot.get("races", [])
    add("snapshot.hasRaces", bool(races), f"races={len(races)}")

    for race in races:
        race_id = race.get("id", "<missing>")
        race_start = parse_instant(race.get("raceStartAt"))
        target = parse_instant(race.get("countdown", {}).get("targetAt"))

        if race.get("status") in {"next", "upcoming", "live"}:
            add(f"{race_id}.raceStartAt.present", race_start is not None, f"raceStartAt={race.get('raceStartAt')}")
            add(f"{race_id}.targetAt.present", target is not None, f"targetAt={race.get('countdown', {}).get('targetAt')}")
            add(
                f"{race_id}.targetAt.matchesRaceStartAt",
                bool(race_start and target and race_start == target),
                f"raceStartAt={race.get('raceStartAt')}, targetAt={race.get('countdown', {}).get('targetAt')}",
            )

        if race.get("status") == "next":
            add(
                f"{race_id}.nextRaceFutureTarget",
                bool(target and target > now),
                f"targetAt={race.get('countdown', {}).get('targetAt')}, now={now.isoformat()}",
            )

        session_dates: list[datetime] = []
        for session in race.get("sessions", []):
            session_key = f"{race_id}.{session.get('type', 'session')}"
            start = parse_instant(session.get("startAt"))
            end = parse_instant(session.get("endAt"))
            add(
                f"{session_key}.startAt.present",
                start is not None,
                f"startAt={session.get('startAt')}",
                severity="warning" if race.get("status") == "done" else "blocker",
            )
            if start:
                session_dates.append(start)
            if start and end:
                add(
                    f"{session_key}.endAfterStart",
                    end >= start,
                    f"startAt={session.get('startAt')}, endAt={session.get('endAt')}",
                )

        if session_dates and race_start:
            add(
                f"{race_id}.raceStartInSessionWindow",
                min(session_dates) <= race_start,
                f"firstSession={min(session_dates).isoformat()}, raceStart={race_start.isoformat()}",
            )

    blockers = [check for check in checks if check["status"] == "fail" and check["severity"] == "blocker"]
    warnings = [check for check in checks if check["status"] == "fail" and check["severity"] == "warning"]
    output = {
        "phase": "2D",
        "overall": "fail" if blockers else "pass",
        "snapshot": str(APP_SNAPSHOT.relative_to(ROOT)),
        "semantics": {
            "structuredInstants": "ISO8601 absolute instants; Z values are UTC.",
            "displayPolicy": "SwiftUI formats structured instants in the device time zone; legacy display fields are fallback-only.",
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
