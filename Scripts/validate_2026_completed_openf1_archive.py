#!/usr/bin/env python3
"""Validate completed 2026 OpenF1 archives.

This gate is intentionally race-scoped. It checks the low-frequency
session-detail archive and the high-frequency live replay archive for every
2026 RACE session that has ended by the cutoff, even when the local status
field has not been refreshed from `soon` to `done` yet.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sqlite3
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
RAW_DIR = DATA_SEEDS / "openf1" / "session_details"
LIVE_ARCHIVE_DIR = DATA_SEEDS / "openf1" / "live" / "archive"
DEFAULT_DB = DATA_SEEDS / "build" / "PitlineArchive.seed.sqlite"


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def parse_instant(value: str | None) -> dt.datetime | None:
    if not value:
        return None
    try:
        parsed = dt.datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=dt.timezone.utc)
    return parsed.astimezone(dt.timezone.utc)


def completed_race_sessions(year: int, completed_before: dt.datetime) -> list[dict[str, Any]]:
    races = {
        race["id"]: race
        for race in read_json(DATA_SEEDS / "seasons" / str(year) / "races.json", [])
        if isinstance(race, dict) and race.get("id")
    }
    sessions = read_json(DATA_SEEDS / "seasons" / str(year) / "race_sessions.json", [])
    targets: list[dict[str, Any]] = []
    for session in sessions:
        if not isinstance(session, dict) or session.get("sessionType") != "RACE":
            continue
        session_key = session.get("sessionKey")
        if not session_key:
            continue
        end_at = parse_instant(session.get("endAt"))
        if session.get("status") != "done" and not (end_at and end_at <= completed_before):
            continue
        race = races.get(session.get("raceWeekendId"), {})
        targets.append({
            "raceWeekendId": session["raceWeekendId"],
            "raceId": str(session["raceWeekendId"]).removeprefix(f"{year}-"),
            "raceSessionId": session["id"],
            "sessionKey": str(session_key),
            "round": race.get("round"),
            "status": session.get("status"),
            "endAt": session.get("endAt"),
        })
    return sorted(targets, key=lambda item: (item.get("round") or 999, item["sessionKey"]))


def raw_keys(endpoint: str, year: int) -> set[str]:
    return {
        str(bundle.get("sessionKey"))
        for bundle in read_json(RAW_DIR / f"{endpoint}.{year}.json", [])
        if isinstance(bundle, dict) and bundle.get("sessionKey") is not None and bundle.get("rows")
    }


def sqlite_covered_sessions(database: Path, table: str, targets: list[dict[str, Any]]) -> set[str]:
    if not database.is_file():
        return set()
    ids = [target["raceSessionId"] for target in targets]
    if not ids:
        return set()
    placeholders = ",".join("?" for _ in ids)
    connection = sqlite3.connect(database)
    try:
        cursor = connection.cursor()
        if table == "openf1_starting_grids":
            rows = cursor.execute(
                f"""
                SELECT DISTINCT rs.id
                FROM race_sessions rs
                JOIN openf1_starting_grids grid ON grid.race_weekend_id = rs.race_weekend_id
                WHERE rs.id IN ({placeholders})
                """,
                tuple(ids),
            ).fetchall()
        else:
            rows = cursor.execute(
                f"""
                SELECT DISTINCT race_session_id
                FROM {table}
                WHERE race_session_id IN ({placeholders})
                """,
                tuple(ids),
            ).fetchall()
        return {str(row[0]) for row in rows}
    finally:
        connection.close()


def live_archive_status(target: dict[str, Any]) -> dict[str, Any]:
    session_key = target["sessionKey"]
    archive_dir = LIVE_ARCHIVE_DIR / session_key
    ndjson = archive_dir / f"openf1_session_{session_key}.ndjson"
    seed = archive_dir / f"PitlineLiveState.seed_{session_key}.json"
    summary = archive_dir / f"harvest_{session_key}.summary.json"
    seed_data = read_json(seed, {})
    summary_data = read_json(summary, {})
    return {
        "sessionKey": session_key,
        "raceId": seed_data.get("race", {}).get("raceId"),
        "raceSessionId": seed_data.get("source", {}).get("raceSessionId"),
        "seedStandings": len(seed_data.get("standings", [])) if isinstance(seed_data.get("standings"), list) else 0,
        "messageCount": summary_data.get("messageCount", 0),
        "ndjsonBytes": ndjson.stat().st_size if ndjson.is_file() else 0,
        "passed": (
            ndjson.is_file()
            and ndjson.stat().st_size > 0
            and seed_data.get("race", {}).get("raceId") == target["raceId"]
            and seed_data.get("source", {}).get("raceSessionId") == target["raceSessionId"]
            and isinstance(seed_data.get("standings"), list)
            and len(seed_data["standings"]) > 0
            and summary_data.get("messageCount", 0) > 0
        ),
    }


def validate(args: argparse.Namespace) -> dict[str, Any]:
    targets = completed_race_sessions(args.year, args.completed_before)
    checks: list[dict[str, Any]] = []

    def add(name: str, passed: bool, detail: str, **extra: Any) -> None:
        checks.append({"name": name, "status": "pass" if passed else "fail", "detail": detail, **extra})

    target_keys = {target["sessionKey"] for target in targets}
    add("targets.completedRaces", bool(targets), f"targets={len(targets)}", targets=targets)

    raw_endpoint_map = {
        "session_result": "sessionKey",
        "pit": "sessionKey",
        "overtakes": "sessionKey",
        "race_control": "sessionKey",
        "weather": "sessionKey",
    }
    for endpoint in raw_endpoint_map:
        covered = raw_keys(endpoint, args.year)
        missing = sorted(target_keys - covered)
        add(f"raw.{endpoint}", not missing, f"covered={len(target_keys) - len(missing)}/{len(target_keys)}", missing=missing)

    grid_targets = {
        str(session.get("sessionKey"))
        for session in read_json(DATA_SEEDS / "seasons" / str(args.year) / "race_sessions.json", [])
        if isinstance(session, dict)
        and session.get("sessionType") == "Q"
        and session.get("raceWeekendId") in {target["raceWeekendId"] for target in targets}
        and session.get("sessionKey")
    }
    grid_covered = raw_keys("starting_grid", args.year)
    add(
        "raw.starting_grid",
        not (grid_targets - grid_covered),
        f"covered={len(grid_targets & grid_covered)}/{len(grid_targets)}",
        missing=sorted(grid_targets - grid_covered),
    )

    sqlite_tables = {
        "sqlite.session_results": "openf1_session_results",
        "sqlite.starting_grids": "openf1_starting_grids",
        "sqlite.pit_stops": "openf1_pit_stops",
        "sqlite.overtakes": "openf1_overtakes",
        "sqlite.race_control": "openf1_race_control_events",
        "sqlite.weather": "openf1_weather_samples",
    }
    target_ids = {target["raceSessionId"] for target in targets}
    for name, table in sqlite_tables.items():
        covered = sqlite_covered_sessions(args.database, table, targets)
        missing = sorted(target_ids - covered)
        add(name, not missing, f"covered={len(target_ids) - len(missing)}/{len(target_ids)}", missing=missing)

    live_statuses = [live_archive_status(target) for target in targets]
    failed_live = [item for item in live_statuses if not item["passed"]]
    add("liveReplay.archive", not failed_live, f"covered={len(live_statuses) - len(failed_live)}/{len(live_statuses)}", archives=live_statuses)

    failed = [check for check in checks if check["status"] == "fail"]
    return {
        "phase": "2026-completed-openf1-archive",
        "overall": "fail" if failed else "pass",
        "year": args.year,
        "completedBefore": args.completed_before.replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "checks": checks,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate completed 2026 OpenF1 archive coverage.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--completed-before", default=None, help="UTC cutoff. Default: now.")
    parser.add_argument("--database", type=Path, default=DEFAULT_DB)
    args = parser.parse_args()
    args.completed_before = parse_instant(args.completed_before) or dt.datetime.now(dt.timezone.utc)
    result = validate(args)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0 if result["overall"] == "pass" else 1


if __name__ == "__main__":
    sys.exit(main())
