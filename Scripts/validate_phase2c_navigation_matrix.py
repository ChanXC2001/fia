#!/usr/bin/env python3
"""Validate PITLINE Phase 2C route/data assumptions for simulator sweep."""

from __future__ import annotations

import json
import pathlib
import sys
from datetime import datetime, timezone
from typing import Any


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_SNAPSHOT = ROOT / "PITLINE" / "Resources" / "PitlineSnapshot.2026.json"


def load_snapshot() -> dict[str, Any]:
    with APP_SNAPSHOT.open("r", encoding="utf-8") as handle:
        return json.load(handle)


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
        return datetime.fromisoformat(raw)
    except ValueError:
        return None


def main() -> int:
    snapshot = load_snapshot()
    teams = {team["id"]: team for team in snapshot.get("teams", [])}
    drivers = {driver["id"]: driver for driver in snapshot.get("drivers", [])}
    races = {race["id"]: race for race in snapshot.get("races", [])}
    live = snapshot.get("liveRace", {})
    user = snapshot.get("user", {})
    now = datetime.now(timezone.utc)

    checks: list[dict[str, Any]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    next_races = [race for race in races.values() if race.get("status") == "next"]
    next_race = next_races[0] if next_races else None
    add(
        "home.nextRaceHero",
        len(next_races) == 1,
        f"expected 1 next race, found {len(next_races)}",
    )
    if next_race:
        add(
            "home.nextRaceDetailRoute",
            next_race["id"] in races,
            f"next race route id={next_race['id']}",
        )
        target = parse_instant(next_race.get("countdown", {}).get("targetAt"))
        add(
            "home.nextRaceCountdownTarget",
            bool(target and target > now),
            f"targetAt={next_race.get('countdown', {}).get('targetAt')}",
            severity="warning",
        )

    status_counts = {
        status: sum(1 for race in races.values() if race.get("status") == status)
        for status in ("next", "upcoming", "done")
    }
    add(
        "schedule.filters",
        bool(races) and sum(status_counts.values()) == len(races),
        f"filters={status_counts}, total={len(races)}",
    )

    driver_leader = snapshot.get("drivers", [None])[0]
    add(
        "standings.driverLeaderTeam",
        bool(driver_leader and driver_leader.get("teamId") in teams),
        f"leader={driver_leader.get('id') if driver_leader else None}",
    )

    team_leader = snapshot.get("teams", [None])[0]
    team_driver_count = (
        sum(1 for driver in drivers.values() if driver.get("teamId") == team_leader.get("id"))
        if team_leader else 0
    )
    add(
        "standings.teamLeaderRoster",
        bool(team_leader and team_driver_count > 0),
        f"team={team_leader.get('id') if team_leader else None}, drivers={team_driver_count}",
    )

    favorite_driver = user.get("favoriteDriverId")
    visible_widget_drivers = [driver["id"] for driver in snapshot.get("drivers", [])[:8]]
    add(
        "widgets.defaultFavorite",
        favorite_driver in drivers,
        f"favoriteDriverId={favorite_driver}",
    )
    add(
        "widgets.favoriteVisibleInPicker",
        favorite_driver in visible_widget_drivers,
        f"visible={visible_widget_drivers}",
        severity="warning",
    )

    add("liveRace.raceRoute", live.get("raceId") in races, f"raceId={live.get('raceId')}")
    add("liveRace.leaderDriver", live.get("leaderDriverId") in drivers, f"leaderDriverId={live.get('leaderDriverId')}")
    add("liveRace.leaderTeam", live.get("leaderTeamId") in teams, f"leaderTeamId={live.get('leaderTeamId')}")
    missing_live_standings = [
        item.get("driverId")
        for item in live.get("standings", [])
        if item.get("driverId") not in drivers
    ]
    add(
        "liveRace.standingsRoutes",
        not missing_live_standings,
        f"missing={missing_live_standings}",
    )

    blockers = [check for check in checks if check["status"] == "fail" and check["severity"] == "blocker"]
    warnings = [check for check in checks if check["status"] == "fail" and check["severity"] == "warning"]
    output = {
        "phase": "2C",
        "overall": "fail" if blockers else "pass",
        "snapshot": str(APP_SNAPSHOT.relative_to(ROOT)),
        "checks": checks,
        "issueCounts": {
            "blocker": len(blockers),
            "warning": len(warnings),
        },
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
