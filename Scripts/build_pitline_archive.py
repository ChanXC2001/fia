#!/usr/bin/env python3
"""Build a PITLINE SQLite seed archive from DataSeeds JSON files."""

from __future__ import annotations

import argparse
import json
import sqlite3
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
SCHEMA = ROOT / "Docs" / "PITLINE_Archive_Schema_v0.sql"
DEFAULT_OUTPUT = DATA_SEEDS / "build" / "PitlineArchive.seed.sqlite"


TABLES_IN_REVERSE_ORDER = [
    "api_cache_entries",
    "pit_stops",
    "sprint_results",
    "qualifying_results",
    "race_results",
    "constructor_season_standings",
    "driver_season_standings",
    "race_sessions",
    "race_weekends",
    "circuits",
    "driver_team_seasons",
    "team_season_identities",
    "teams",
    "drivers",
    "seasons",
    "data_sources",
    "schema_migrations",
]


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def compact(value: Any, default: Any = None) -> Any:
    return default if value is None else value


def execute_schema(connection: sqlite3.Connection, overwrite: bool) -> None:
    connection.execute("PRAGMA foreign_keys = OFF")
    if overwrite:
        for table in TABLES_IN_REVERSE_ORDER:
            connection.execute(f"DROP TABLE IF EXISTS {table}")
    connection.executescript(SCHEMA.read_text(encoding="utf-8"))
    connection.execute("PRAGMA foreign_keys = ON")


def insert_many(connection: sqlite3.Connection, table: str, columns: list[str], rows: list[tuple[Any, ...]]) -> None:
    if not rows:
        return
    placeholders = ", ".join("?" for _ in columns)
    column_sql = ", ".join(columns)
    connection.executemany(
        f"INSERT OR REPLACE INTO {table} ({column_sql}) VALUES ({placeholders})",
        rows,
    )


def load_catalog(connection: sqlite3.Connection) -> dict[str, int]:
    counts: dict[str, int] = {}

    sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    insert_many(
        connection,
        "data_sources",
        ["id", "name", "url", "retrieved_at", "trust_level", "notes"],
        [
            (
                item["id"],
                item["name"],
                item.get("url"),
                item.get("retrievedAt"),
                item.get("trustLevel", "reference"),
                item.get("notes"),
            )
            for item in sources
        ],
    )
    counts["data_sources"] = len(sources)

    drivers = read_json(DATA_SEEDS / "catalog" / "drivers.json", [])
    insert_many(
        connection,
        "drivers",
        [
            "id",
            "permanent_number",
            "code",
            "display_name_zh",
            "display_name_en",
            "given_name",
            "family_name",
            "nationality",
            "country_code",
            "date_of_birth",
            "headshot_url",
            "profile_url",
            "source_id",
        ],
        [
            (
                item["id"],
                item.get("permanentNumber"),
                item.get("code"),
                item.get("displayNameZh") or item["displayNameEn"],
                item["displayNameEn"],
                item.get("givenName"),
                item.get("familyName"),
                item.get("nationality"),
                item.get("countryCode"),
                item.get("dateOfBirth"),
                item.get("headshotUrl"),
                item.get("profileUrl"),
                item.get("sourceId"),
            )
            for item in drivers
        ],
    )
    counts["drivers"] = len(drivers)

    teams = read_json(DATA_SEEDS / "catalog" / "teams.json", [])
    insert_many(
        connection,
        "teams",
        [
            "id",
            "display_name_zh",
            "display_name_en",
            "short_name",
            "code",
            "country",
            "country_code",
            "base_location",
            "primary_color",
            "accent_color",
            "logo_url",
            "profile_url",
            "source_id",
        ],
        [
            (
                item["id"],
                item.get("displayNameZh") or item["displayNameEn"],
                item["displayNameEn"],
                item.get("shortName"),
                item.get("code"),
                item.get("country"),
                item.get("countryCode"),
                item.get("baseLocation"),
                item.get("primaryColor"),
                item.get("accentColor"),
                item.get("logoUrl"),
                item.get("profileUrl"),
                item.get("sourceId"),
            )
            for item in teams
        ],
    )
    counts["teams"] = len(teams)

    circuits = read_json(DATA_SEEDS / "catalog" / "circuits.json", [])
    insert_many(
        connection,
        "circuits",
        [
            "id",
            "display_name_zh",
            "display_name_en",
            "city",
            "country",
            "country_code",
            "latitude",
            "longitude",
            "length_km",
            "corners",
            "first_grand_prix_year",
            "race_laps",
            "race_distance_km",
            "lap_record",
            "track_map_path",
            "track_map_view_box",
            "source_id",
        ],
        [
            (
                item["id"],
                item.get("displayNameZh") or item["displayNameEn"],
                item["displayNameEn"],
                item.get("city"),
                item.get("country"),
                item.get("countryCode"),
                item.get("latitude"),
                item.get("longitude"),
                item.get("lengthKm"),
                item.get("corners"),
                item.get("firstGrandPrixYear"),
                item.get("raceLaps"),
                item.get("raceDistanceKm"),
                item.get("lapRecord"),
                item.get("trackMapPath"),
                item.get("trackMapViewBox"),
                item.get("sourceId"),
            )
            for item in circuits
        ],
    )
    counts["circuits"] = len(circuits)

    return counts


def load_seasons(connection: sqlite3.Connection) -> dict[str, int]:
    counts = {
        "seasons": 0,
        "team_season_identities": 0,
        "driver_team_seasons": 0,
        "race_weekends": 0,
        "race_sessions": 0,
        "race_results": 0,
        "qualifying_results": 0,
        "sprint_results": 0,
        "driver_season_standings": 0,
        "constructor_season_standings": 0,
    }

    for season_dir in sorted((DATA_SEEDS / "seasons").glob("[0-9][0-9][0-9][0-9]")):
        season = read_json(season_dir / "season.json", None)
        if not season:
            continue
        insert_many(
            connection,
            "seasons",
            ["year", "name", "current_round", "completed_rounds", "total_rounds", "phase", "source_id"],
            [
                (
                    season["year"],
                    season["name"],
                    season.get("currentRound"),
                    season.get("completedRounds"),
                    season.get("totalRounds"),
                    season.get("phase", "unknown"),
                    season.get("sourceId"),
                )
            ],
        )
        counts["seasons"] += 1

        team_identities = read_json(season_dir / "team_season_identities.json", [])
        insert_many(
            connection,
            "team_season_identities",
            [
                "id",
                "team_id",
                "year",
                "entrant_name",
                "chassis_name",
                "engine_name",
                "team_principal",
                "technical_chief",
                "primary_color",
                "accent_color",
                "source_id",
            ],
            [
                (
                    item["id"],
                    item["teamId"],
                    item["year"],
                    item["entrantName"],
                    item.get("chassisName"),
                    item.get("engineName"),
                    item.get("teamPrincipal"),
                    item.get("technicalChief"),
                    item.get("primaryColor"),
                    item.get("accentColor"),
                    item.get("sourceId"),
                )
                for item in team_identities
            ],
        )
        counts["team_season_identities"] += len(team_identities)

        driver_team_seasons = read_json(season_dir / "driver_team_seasons.json", [])
        insert_many(
            connection,
            "driver_team_seasons",
            ["id", "driver_id", "team_id", "year", "round_start", "round_end", "role", "car_number", "source_id"],
            [
                (
                    item["id"],
                    item["driverId"],
                    item["teamId"],
                    item["year"],
                    item.get("roundStart"),
                    item.get("roundEnd"),
                    item.get("role", "race"),
                    item.get("carNumber"),
                    item.get("sourceId"),
                )
                for item in driver_team_seasons
            ],
        )
        counts["driver_team_seasons"] += len(driver_team_seasons)

        races = read_json(season_dir / "races.json", [])
        insert_many(
            connection,
            "race_weekends",
            [
                "id",
                "year",
                "round",
                "circuit_id",
                "meeting_key",
                "grand_prix_name_zh",
                "grand_prix_name_en",
                "country_code",
                "status",
                "weekend_start_at",
                "weekend_end_at",
                "race_start_at",
                "time_zone_identifier",
                "official_url",
                "source_id",
            ],
            [
                (
                    item["id"],
                    item["year"],
                    item["round"],
                    item["circuitId"],
                    item.get("meetingKey"),
                    item["grandPrixNameZh"],
                    item["grandPrixNameEn"],
                    item.get("countryCode"),
                    item.get("status", "unknown"),
                    item.get("weekendStartAt"),
                    item.get("weekendEndAt"),
                    item.get("raceStartAt"),
                    item.get("timeZoneIdentifier"),
                    item.get("officialUrl"),
                    item.get("sourceId"),
                )
                for item in races
            ],
        )
        counts["race_weekends"] += len(races)

        race_sessions = read_json(season_dir / "race_sessions.json", [])
        insert_many(
            connection,
            "race_sessions",
            [
                "id",
                "race_weekend_id",
                "session_key",
                "session_type",
                "display_name_zh",
                "display_name_en",
                "start_at",
                "end_at",
                "time_zone_identifier",
                "status",
                "source_id",
            ],
            [
                (
                    item["id"],
                    item["raceWeekendId"],
                    item.get("sessionKey"),
                    item["sessionType"],
                    item["displayNameZh"],
                    item["displayNameEn"],
                    item.get("startAt"),
                    item.get("endAt"),
                    item.get("timeZoneIdentifier"),
                    item.get("status", "idle"),
                    item.get("sourceId"),
                )
                for item in race_sessions
            ],
        )
        counts["race_sessions"] += len(race_sessions)

        race_results = read_json(season_dir / "race_results.json", [])
        insert_many(
            connection,
            "race_results",
            [
                "id",
                "race_weekend_id",
                "driver_id",
                "team_id",
                "classified_position",
                "grid_position",
                "points",
                "laps_completed",
                "status",
                "time_or_gap",
                "fastest_lap_rank",
                "fastest_lap_time",
                "source_id",
            ],
            [
                (
                    item["id"],
                    item["raceWeekendId"],
                    item["driverId"],
                    item["teamId"],
                    item.get("classifiedPosition"),
                    item.get("gridPosition"),
                    item.get("points", 0),
                    item.get("lapsCompleted"),
                    item.get("status"),
                    item.get("timeOrGap"),
                    item.get("fastestLapRank"),
                    item.get("fastestLapTime"),
                    item.get("sourceId"),
                )
                for item in race_results
            ],
        )
        counts["race_results"] += len(race_results)

        qualifying_results = read_json(season_dir / "qualifying_results.json", [])
        insert_many(
            connection,
            "qualifying_results",
            ["id", "race_weekend_id", "driver_id", "team_id", "position", "q1", "q2", "q3", "source_id"],
            [
                (
                    item["id"],
                    item["raceWeekendId"],
                    item["driverId"],
                    item["teamId"],
                    item.get("position"),
                    item.get("q1"),
                    item.get("q2"),
                    item.get("q3"),
                    item.get("sourceId"),
                )
                for item in qualifying_results
            ],
        )
        counts["qualifying_results"] += len(qualifying_results)

        sprint_results = read_json(season_dir / "sprint_results.json", [])
        insert_many(
            connection,
            "sprint_results",
            ["id", "race_weekend_id", "driver_id", "team_id", "position", "points", "laps_completed", "status", "time_or_gap", "source_id"],
            [
                (
                    item["id"],
                    item["raceWeekendId"],
                    item["driverId"],
                    item["teamId"],
                    item.get("position"),
                    item.get("points", 0),
                    item.get("lapsCompleted"),
                    item.get("status"),
                    item.get("timeOrGap"),
                    item.get("sourceId"),
                )
                for item in sprint_results
            ],
        )
        counts["sprint_results"] += len(sprint_results)

        driver_standings = read_json(season_dir / "driver_standings.json", [])
        insert_many(
            connection,
            "driver_season_standings",
            [
                "id",
                "year",
                "driver_id",
                "position",
                "points",
                "wins",
                "podiums",
                "poles",
                "fastest_laps",
                "dnfs",
                "classified_finishes",
                "source_id",
            ],
            [
                (
                    item["id"],
                    item["year"],
                    item["driverId"],
                    item["position"],
                    item.get("points", 0),
                    compact(item.get("wins"), 0),
                    compact(item.get("podiums"), 0),
                    compact(item.get("poles"), 0),
                    compact(item.get("fastestLaps"), 0),
                    compact(item.get("dnfs"), 0),
                    item.get("classifiedFinishes"),
                    item.get("sourceId"),
                )
                for item in driver_standings
            ],
        )
        counts["driver_season_standings"] += len(driver_standings)

        constructor_standings = read_json(season_dir / "constructor_standings.json", [])
        insert_many(
            connection,
            "constructor_season_standings",
            [
                "id",
                "year",
                "team_id",
                "position",
                "points",
                "wins",
                "podiums",
                "poles",
                "fastest_laps",
                "dnfs",
                "source_id",
            ],
            [
                (
                    item["id"],
                    item["year"],
                    item["teamId"],
                    item["position"],
                    item.get("points", 0),
                    compact(item.get("wins"), 0),
                    compact(item.get("podiums"), 0),
                    compact(item.get("poles"), 0),
                    compact(item.get("fastestLaps"), 0),
                    compact(item.get("dnfs"), 0),
                    item.get("sourceId"),
                )
                for item in constructor_standings
            ],
        )
        counts["constructor_season_standings"] += len(constructor_standings)

    return counts


def write_manifest(path: Path, counts: dict[str, int], foreign_key_errors: list[tuple[Any, ...]]) -> None:
    manifest = {
        "output": str(DEFAULT_OUTPUT.relative_to(ROOT)),
        "counts": counts,
        "foreignKeyErrors": foreign_key_errors,
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(manifest, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def main() -> int:
    parser = argparse.ArgumentParser(description="Build PITLINE SQLite archive from DataSeeds.")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--overwrite", action="store_true", help="Drop and recreate archive tables in the output database.")
    args = parser.parse_args()

    args.output.parent.mkdir(parents=True, exist_ok=True)
    connection = sqlite3.connect(args.output)
    try:
        execute_schema(connection, overwrite=args.overwrite)
        counts = {}
        counts.update(load_catalog(connection))
        counts.update(load_seasons(connection))
        foreign_key_errors = connection.execute("PRAGMA foreign_key_check").fetchall()
        if foreign_key_errors:
            connection.rollback()
            print("Foreign key errors:")
            for error in foreign_key_errors:
                print(error)
            return 1
        connection.commit()
    finally:
        connection.close()

    manifest_path = args.output.with_suffix(".manifest.json")
    write_manifest(manifest_path, counts, foreign_key_errors=[])
    print(f"Archive built: {args.output}")
    print(json.dumps(counts, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
