#!/usr/bin/env python3
"""Validate PITLINE Phase 5C OpenF1 session intelligence archive."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sqlite3
import subprocess
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_DB = DATA_SEEDS / "build" / "PitlineArchive.seed.sqlite"
RAW_DIR = DATA_SEEDS / "openf1" / "session_details"
NORMALIZED_DIR = DATA_SEEDS / "openf1" / "normalized"


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def scalar(cursor: sqlite3.Cursor, sql: str, params: tuple[Any, ...] = ()) -> int:
    value = cursor.execute(sql, params).fetchone()[0]
    return int(value or 0)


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


def git_ls_files(path: str) -> list[str]:
    try:
        result = subprocess.run(["git", "ls-files", path], cwd=ROOT, check=True, capture_output=True, text=True)
    except subprocess.CalledProcessError:
        return []
    return [line for line in result.stdout.splitlines() if line.strip()]


def validate(args: argparse.Namespace) -> dict[str, Any]:
    checks: list[dict[str, Any]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker", **extra: Any) -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
            **extra,
        })

    for year in args.years:
        for endpoint_id in ["session_result", "starting_grid", "pit", "overtakes", "race_control", "weather"]:
            path = RAW_DIR / f"{endpoint_id}.{year}.json"
            bundles = read_json(path, [])
            rows = sum(len(bundle.get("rows", [])) for bundle in bundles if isinstance(bundle, dict))
            add(f"raw.{endpoint_id}.{year}", path.is_file() and rows > 0, f"bundles={len(bundles)} rows={rows}", severity="blocker" if year in args.required_years else "warning")

    normalized_expected = {
        "session_results": "openf1_session_results",
        "starting_grids": "openf1_starting_grids",
        "pit_stops": "openf1_pit_stops",
        "overtakes": "openf1_overtakes",
        "race_control_events": "openf1_race_control_events",
        "weather_samples": "openf1_weather_samples",
        "session_driver_rosters": "openf1_session_driver_rosters",
    }
    for name in normalized_expected:
        rows = read_json(NORMALIZED_DIR / f"{name}.json", [])
        add(f"normalized.{name}", bool(rows), f"rows={len(rows)}")

    source_needles = {
        "PITLINE/Models/ArchiveGraphModels.swift": "ArchiveRaceSessionDetail",
        "PITLINE/Data/ArchiveGraphStore.swift": "raceSessionDetail",
        "PITLINE/Data/Repository.swift": "raceSessionDetail",
        "PITLINETests/ArchiveGraphTests.swift": "raceSessionDetail",
    }
    for path, needle in source_needles.items():
        body = (ROOT / path).read_text(encoding="utf-8")
        add(f"source.{path}.contains.{needle}", needle in body, f"{needle} must be wired")

    database_path = args.database if args.database.is_absolute() else ROOT / args.database
    add("sqlite.exists", database_path.is_file(), str(database_path.resolve().relative_to(ROOT)))

    if database_path.is_file():
        connection = sqlite3.connect(database_path)
        cursor = connection.cursor()
        for table in normalized_expected.values():
            total = scalar(cursor, f"SELECT COUNT(*) FROM {table}")
            add(f"sqlite.{table}.rows", total > 0, f"rows={total}")

        completed_before = args.completed_before.replace(microsecond=0).isoformat().replace("+00:00", "Z")
        completed_rows = cursor.execute(
            """
            SELECT rs.id
            FROM race_sessions rs
            JOIN race_weekends rw ON rw.id = rs.race_weekend_id
            WHERE rw.year IN ({})
              AND rs.session_type = 'RACE'
              AND (
                rs.status = 'done'
                OR (rs.end_at IS NOT NULL AND rs.end_at <= ?)
              )
            """.format(",".join("?" for _ in args.required_years)),
            tuple(args.required_years) + (completed_before,),
        ).fetchall()
        completed_race_ids = [row[0] for row in completed_rows]
        completed_races = len(completed_race_ids)
        coverage_queries = {
            "sessionResults": "openf1_session_results",
            "startingGrids": "openf1_starting_grids",
            "pitStops": "openf1_pit_stops",
            "overtakes": "openf1_overtakes",
            "raceControl": "openf1_race_control_events",
            "weather": "openf1_weather_samples",
        }
        for label, table in coverage_queries.items():
            placeholders = ",".join("?" for _ in completed_race_ids)
            if table == "openf1_starting_grids":
                if completed_race_ids:
                    covered = scalar(
                        cursor,
                        """
                        SELECT COUNT(DISTINCT grid.race_weekend_id)
                        FROM openf1_starting_grids grid
                        JOIN race_sessions rs ON rs.race_weekend_id = grid.race_weekend_id
                        WHERE rs.id IN ({})
                        """.format(placeholders),
                        tuple(completed_race_ids),
                    )
                else:
                    covered = 0
            else:
                if completed_race_ids:
                    covered = scalar(
                        cursor,
                        """
                        SELECT COUNT(DISTINCT rows.race_session_id)
                        FROM {table} rows
                        WHERE rows.race_session_id IN ({sessions})
                        """.format(table=table, sessions=placeholders),
                        tuple(completed_race_ids),
                    )
                else:
                    covered = 0
            add(
                f"coverage.{label}.requiredYears",
                completed_races > 0 and covered == completed_races,
                f"{covered}/{completed_races} completed race sessions covered",
            )

        sample = cursor.execute(
            """
            SELECT rs.session_key,
                   COUNT(DISTINCT result.id),
                   COUNT(DISTINCT grid.id),
                   COUNT(DISTINCT event.id),
                   COUNT(DISTINCT weather.id)
            FROM race_sessions rs
            LEFT JOIN openf1_session_results result ON result.race_session_id = rs.id
            LEFT JOIN openf1_starting_grids grid ON grid.race_weekend_id = rs.race_weekend_id
            LEFT JOIN openf1_race_control_events event ON event.race_session_id = rs.id
            LEFT JOIN openf1_weather_samples weather ON weather.race_session_id = rs.id
            WHERE rs.id = '2023-australia-race'
            GROUP BY rs.session_key
            """
        ).fetchone()
        add(
            "sample.2023AustraliaRace",
            bool(sample and sample[0] == "7787" and sample[1] > 0 and sample[2] > 0 and sample[3] > 0 and sample[4] > 0),
            f"row={tuple(sample) if sample else None}",
        )
        connection.close()

    add("security.envNotTracked", not git_ls_files(".env.openf1"), ".env.openf1 must not be tracked")

    blockers = [check for check in checks if check["status"] == "fail" and check["severity"] == "blocker"]
    return {
        "phase": "5C-openf1-session-intelligence",
        "overall": "fail" if blockers else "pass",
        "issueCounts": {
            "blocker": len(blockers),
            "warning": sum(1 for check in checks if check["status"] == "fail" and check["severity"] == "warning"),
        },
        "checks": checks,
    }


def parse_years(value: str) -> list[int]:
    years: set[int] = set()
    for part in value.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            start_text, end_text = part.split("-", 1)
            years.update(range(int(start_text), int(end_text) + 1))
        else:
            years.add(int(part))
    return sorted(years)


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Phase 5C OpenF1 session details.")
    parser.add_argument("--years", default="2023-2026")
    parser.add_argument("--required-years", default="2023-2025")
    parser.add_argument("--database", type=Path, default=DEFAULT_DB)
    parser.add_argument("--completed-before", default=None, help="UTC cutoff for completed session coverage. Default: now.")
    args = parser.parse_args()
    args.years = parse_years(args.years)
    args.required_years = parse_years(args.required_years)
    args.completed_before = parse_instant(args.completed_before) or dt.datetime.now(dt.timezone.utc)

    result = validate(args)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 1 if result["overall"] != "pass" else 0


if __name__ == "__main__":
    sys.exit(main())
