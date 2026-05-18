#!/usr/bin/env python3
"""Build a PITLINE SQLite seed archive from DataSeeds JSON files."""

from __future__ import annotations

import argparse
import json
import re
import sqlite3
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
SCHEMA = ROOT / "Docs" / "PITLINE_Archive_Schema_v0.sql"
DEFAULT_OUTPUT = DATA_SEEDS / "build" / "PitlineArchive.seed.sqlite"
PROFILE_ENRICHMENT = DATA_SEEDS / "catalog" / "profile_enrichment_2026.json"
OPENF1_NORMALIZED = DATA_SEEDS / "openf1" / "normalized"

RACE_POINTS_BY_POSITION = {
    1: 25,
    2: 18,
    3: 15,
    4: 12,
    5: 10,
    6: 8,
    7: 6,
    8: 4,
    9: 2,
    10: 1,
}

OPENF1_TEAM_ALIASES = {
    "alfa romeo": "alfa-romeo",
    "alphatauri": "alphatauri",
    "alpine": "alpine",
    "aston martin": "aston-martin",
    "audi": "audi",
    "cadillac": "cadillac",
    "ferrari": "ferrari",
    "haas": "haas",
    "haas f1 team": "haas",
    "mclaren": "mclaren",
    "mercedes": "mercedes",
    "rb": "racing-bulls",
    "racing bulls": "racing-bulls",
    "red bull": "red-bull",
    "red bull racing": "red-bull",
    "renault": "renault",
    "racing point": "racing-point",
    "williams": "williams",
}


TABLES_IN_REVERSE_ORDER = [
    "api_cache_entries",
    "pit_stops",
    "openf1_weather_samples",
    "openf1_race_control_events",
    "openf1_overtakes",
    "openf1_pit_stops",
    "openf1_starting_grids",
    "openf1_stints",
    "openf1_session_results",
    "openf1_session_driver_rosters",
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


def to_int(value: Any) -> int | None:
    if value in (None, ""):
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def lap_time_seconds(value: Any) -> float | None:
    if value in (None, ""):
        return None
    text = str(value).replace(",", ".").strip()
    parts = text.split(":")
    try:
        if len(parts) == 3:
            return int(parts[0]) * 3600 + int(parts[1]) * 60 + float(parts[2])
        if len(parts) == 2:
            return int(parts[0]) * 60 + float(parts[1])
        return float(text)
    except ValueError:
        return None


def session_ids_with_normalized_results() -> set[str]:
    return {
        str(item["raceSessionId"])
        for item in read_json(OPENF1_NORMALIZED / "session_results.json", [])
        if item.get("raceSessionId")
    }


def should_insert_race_session(item: dict[str, Any], result_session_ids: set[str]) -> bool:
    if item.get("sourceId") != "f1-official-session-details":
        return True
    return item.get("id") in result_session_ids


def normalize_text(value: Any) -> str:
    text = "" if value is None else str(value)
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


def openf1_driver_maps(year: int) -> tuple[dict[str, str], dict[str, str]]:
    active_driver_ids = {
        item["driverId"]
        for item in read_json(DATA_SEEDS / "seasons" / str(year) / "driver_team_seasons.json", [])
        if item.get("driverId")
    }
    by_code: dict[str, str] = {}
    by_name: dict[str, str] = {}
    for driver in read_json(DATA_SEEDS / "catalog" / "drivers.json", []):
        driver_id = driver.get("id")
        if not driver_id or driver_id not in active_driver_ids:
            continue
        if driver.get("code"):
            by_code[str(driver["code"]).upper()] = driver_id
        for key in ["displayNameEn", "givenName", "familyName"]:
            normalized = normalize_text(driver.get(key))
            if normalized:
                by_name[normalized] = driver_id
        given = driver.get("givenName")
        family = driver.get("familyName")
        if given and family:
            by_name[normalize_text(f"{given} {family}")] = driver_id
            by_name[normalize_text(f"{family} {given}")] = driver_id
    return by_code, by_name


def match_openf1_driver(roster: dict[str, Any], by_code: dict[str, str], by_name: dict[str, str]) -> str | None:
    acronym = roster.get("nameAcronym")
    if acronym and str(acronym).upper() in by_code:
        return by_code[str(acronym).upper()]
    for key in ["fullName", "broadcastName"]:
        normalized = normalize_text(roster.get(key))
        if normalized in by_name:
            return by_name[normalized]
        reversed_name = " ".join(reversed(normalized.split()))
        if reversed_name in by_name:
            return by_name[reversed_name]
    return None


def match_openf1_team(team_name: Any) -> str | None:
    normalized = normalize_text(team_name)
    if normalized in OPENF1_TEAM_ALIASES:
        return OPENF1_TEAM_ALIASES[normalized]
    for alias, team_id in OPENF1_TEAM_ALIASES.items():
        if alias in normalized or normalized in alias:
            return team_id
    return None


def openf1_missing_race_results(year: int, race_results: list[dict[str, Any]]) -> list[dict[str, Any]]:
    existing_weekend_ids = {
        item["raceWeekendId"]
        for item in race_results
        if item.get("raceWeekendId")
    }
    if not OPENF1_NORMALIZED.exists():
        return []

    session_results = read_json(OPENF1_NORMALIZED / "session_results.json", [])
    rosters = read_json(OPENF1_NORMALIZED / "session_driver_rosters.json", [])
    roster_by_session_number = {
        (item.get("raceSessionId"), item.get("driverNumber")): item
        for item in rosters
    }
    roster_by_weekend_number = {
        (item.get("raceWeekendId"), item.get("driverNumber")): item
        for item in rosters
    }
    by_code, by_name = openf1_driver_maps(year)
    backfilled: list[dict[str, Any]] = []

    for item in session_results:
        race_weekend_id = item.get("raceWeekendId")
        race_session_id = item.get("raceSessionId")
        if not race_weekend_id or not str(race_weekend_id).startswith(f"{year}-"):
            continue
        if race_weekend_id in existing_weekend_ids:
            continue
        if not str(race_session_id or "").endswith("-race"):
            continue

        driver_number = item.get("driverNumber")
        roster = (
            roster_by_session_number.get((race_session_id, driver_number))
            or roster_by_weekend_number.get((race_weekend_id, driver_number))
        )
        if not roster:
            continue
        driver_id = match_openf1_driver(roster, by_code, by_name)
        team_id = match_openf1_team(roster.get("teamName"))
        if not driver_id or not team_id:
            continue

        position = to_int(item.get("position"))
        status = "classified"
        if item.get("dns"):
            status = "DNS"
        elif item.get("dsq"):
            status = "DSQ"
        elif item.get("dnf"):
            status = "DNF"

        backfilled.append({
            "id": f"{race_weekend_id}-{driver_id}-openf1-result",
            "raceWeekendId": race_weekend_id,
            "driverId": driver_id,
            "teamId": team_id,
            "classifiedPosition": position,
            "gridPosition": None,
            "points": RACE_POINTS_BY_POSITION.get(position, 0),
            "lapsCompleted": to_int(item.get("lapsCompleted")),
            "status": status,
            "timeOrGap": item.get("gapToLeader") or item.get("duration"),
            "fastestLapRank": None,
            "fastestLapTime": None,
            "sourceId": item.get("sourceId"),
        })

    return backfilled


def empty_standing_metrics() -> dict[str, int]:
    return {
        "wins": 0,
        "podiums": 0,
        "poles": 0,
        "fastestLaps": 0,
        "dnfs": 0,
        "classifiedFinishes": 0,
    }


def season_standing_metrics(
    race_results: list[dict[str, Any]],
    qualifying_results: list[dict[str, Any]],
) -> tuple[dict[str, dict[str, int]], dict[str, dict[str, int]]]:
    driver_metrics: dict[str, dict[str, int]] = {}
    team_metrics: dict[str, dict[str, int]] = {}

    def driver_bucket(driver_id: str) -> dict[str, int]:
        return driver_metrics.setdefault(driver_id, empty_standing_metrics())

    def team_bucket(team_id: str) -> dict[str, int]:
        return team_metrics.setdefault(team_id, empty_standing_metrics())

    for item in race_results:
        driver_id = item.get("driverId")
        team_id = item.get("teamId")
        classified_position = to_int(item.get("classifiedPosition"))
        fastest_lap_rank = to_int(item.get("fastestLapRank"))
        status = str(item.get("status") or "").strip().lower()
        buckets: list[dict[str, int]] = []
        if driver_id:
            buckets.append(driver_bucket(driver_id))
        if team_id:
            buckets.append(team_bucket(team_id))

        for bucket in buckets:
            if classified_position == 1:
                bucket["wins"] += 1
            if classified_position is not None and 1 <= classified_position <= 3:
                bucket["podiums"] += 1
            if fastest_lap_rank == 1:
                bucket["fastestLaps"] += 1
            if classified_position is not None:
                bucket["classifiedFinishes"] += 1
            elif status in {"dnf", "nc", "retired", "not classified"}:
                bucket["dnfs"] += 1

    for item in qualifying_results:
        if to_int(item.get("position")) != 1:
            continue
        driver_id = item.get("driverId")
        team_id = item.get("teamId")
        if driver_id:
            driver_bucket(driver_id)["poles"] += 1
        if team_id:
            team_bucket(team_id)["poles"] += 1

    return driver_metrics, team_metrics


def standing_metric(item: dict[str, Any], metrics: dict[str, int], key: str, default: int = 0) -> int:
    if metrics:
        return metrics.get(key, default)
    return compact(item.get(key), default)


def load_profile_enrichment() -> dict[str, Any]:
    return read_json(PROFILE_ENRICHMENT, {})


def merge_enrichment(item: dict[str, Any], enrichment: dict[str, Any] | None, keys: list[str]) -> dict[str, Any]:
    if not enrichment:
        return item
    merged = dict(item)
    for key in keys:
        value = enrichment.get(key)
        if value is not None:
            merged[key] = value
    return merged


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
    enrichment = load_profile_enrichment()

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

    driver_enrichment = enrichment.get("drivers", {})
    drivers = [
        merge_enrichment(
            item,
            driver_enrichment.get(item["id"]),
            ["dateOfBirth", "birthPlace", "headshotUrl", "headshotAsset", "profileUrl", "wikipediaUrl"],
        )
        for item in read_json(DATA_SEEDS / "catalog" / "drivers.json", [])
    ]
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
            "birth_place",
            "headshot_url",
            "headshot_asset",
            "profile_url",
            "wikipedia_url",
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
                item.get("birthPlace"),
                item.get("headshotUrl"),
                item.get("headshotAsset"),
                item.get("profileUrl"),
                item.get("wikipediaUrl"),
                item.get("sourceId"),
            )
            for item in drivers
        ],
    )
    counts["drivers"] = len(drivers)

    team_enrichment = enrichment.get("teams", {})
    teams = [
        merge_enrichment(
            item,
            team_enrichment.get(item["id"]),
            ["fullName", "baseLocation", "logoUrl", "logoAsset", "profileUrl", "wikipediaUrl"],
        )
        for item in read_json(DATA_SEEDS / "catalog" / "teams.json", [])
    ]
    insert_many(
        connection,
        "teams",
        [
            "id",
            "display_name_zh",
            "display_name_en",
            "full_name",
            "short_name",
            "code",
            "country",
            "country_code",
            "base_location",
            "primary_color",
            "accent_color",
            "logo_url",
            "logo_asset",
            "profile_url",
            "wikipedia_url",
            "source_id",
        ],
        [
            (
                item["id"],
                item.get("displayNameZh") or item["displayNameEn"],
                item["displayNameEn"],
                item.get("fullName"),
                item.get("shortName"),
                item.get("code"),
                item.get("country"),
                item.get("countryCode"),
                item.get("baseLocation"),
                item.get("primaryColor"),
                item.get("accentColor"),
                item.get("logoUrl"),
                item.get("logoAsset"),
                item.get("profileUrl"),
                item.get("wikipediaUrl"),
                item.get("sourceId"),
            )
            for item in teams
        ],
    )
    counts["teams"] = len(teams)

    circuit_enrichment = enrichment.get("circuits", {})
    circuits = [
        merge_enrichment(
            item,
            circuit_enrichment.get(item["id"]),
            [
                "latitude",
                "longitude",
                "corners",
                "trackMapPath",
                "trackMapAsset",
                "trackMapViewBox",
                "wikipediaUrl",
            ],
        )
        for item in read_json(DATA_SEEDS / "catalog" / "circuits.json", [])
    ]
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
            "track_map_asset",
            "track_map_view_box",
            "wikipedia_url",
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
                item.get("trackMapAsset"),
                item.get("trackMapViewBox"),
                item.get("wikipediaUrl"),
                item.get("sourceId"),
            )
            for item in circuits
        ],
    )
    counts["circuits"] = len(circuits)

    return counts


def load_seasons(connection: sqlite3.Connection) -> dict[str, int]:
    enrichment = load_profile_enrichment()
    enriched_year = enrichment.get("year")
    team_enrichment = enrichment.get("teams", {})
    result_session_ids = session_ids_with_normalized_results()
    counts = {
        "seasons": 0,
        "team_season_identities": 0,
        "driver_team_seasons": 0,
        "race_weekends": 0,
        "race_sessions": 0,
        "race_results": 0,
        "openf1_race_results_backfill": 0,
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
        if season["year"] == enriched_year:
            team_identities = [
                merge_enrichment(
                    item,
                    team_enrichment.get(item["teamId"], {}).get("seasonIdentity"),
                    ["chassisName", "engineName", "teamPrincipal", "technicalChief", "firstTeamEntry"],
                )
                for item in team_identities
            ]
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
                "first_team_entry",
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
                    item.get("firstTeamEntry"),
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

        race_sessions = [
            item
            for item in read_json(season_dir / "race_sessions.json", [])
            if should_insert_race_session(item, result_session_ids)
        ]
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

        openf1_race_results = openf1_missing_race_results(season["year"], race_results)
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
                for item in openf1_race_results
            ],
        )
        counts["race_results"] += len(openf1_race_results)
        counts["openf1_race_results_backfill"] += len(openf1_race_results)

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
        driver_metrics, team_metrics = season_standing_metrics(race_results + openf1_race_results, qualifying_results)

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
                    standing_metric(item, driver_metrics.get(item["driverId"], {}), "wins"),
                    standing_metric(item, driver_metrics.get(item["driverId"], {}), "podiums"),
                    standing_metric(item, driver_metrics.get(item["driverId"], {}), "poles"),
                    standing_metric(item, driver_metrics.get(item["driverId"], {}), "fastestLaps"),
                    standing_metric(item, driver_metrics.get(item["driverId"], {}), "dnfs"),
                    standing_metric(item, driver_metrics.get(item["driverId"], {}), "classifiedFinishes"),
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
                    standing_metric(item, team_metrics.get(item["teamId"], {}), "wins"),
                    standing_metric(item, team_metrics.get(item["teamId"], {}), "podiums"),
                    standing_metric(item, team_metrics.get(item["teamId"], {}), "poles"),
                    standing_metric(item, team_metrics.get(item["teamId"], {}), "fastestLaps"),
                    standing_metric(item, team_metrics.get(item["teamId"], {}), "dnfs"),
                    item.get("sourceId"),
                )
                for item in constructor_standings
            ],
        )
        counts["constructor_season_standings"] += len(constructor_standings)

    return counts


def backfill_circuit_lap_records(connection: sqlite3.Connection) -> int:
    rows = connection.execute(
        """
        SELECT rw.circuit_id,
               rw.year,
               rr.fastest_lap_time,
               d.display_name_en
        FROM race_results rr
        JOIN race_weekends rw ON rw.id = rr.race_weekend_id
        JOIN drivers d ON d.id = rr.driver_id
        WHERE rr.fastest_lap_time IS NOT NULL
          AND TRIM(rr.fastest_lap_time) != ''
        """
    ).fetchall()
    best_by_circuit: dict[str, tuple[float, str, str, int]] = {}
    for circuit_id, year, raw_time, driver_name in rows:
        seconds = lap_time_seconds(raw_time)
        if seconds is None:
            continue
        current = best_by_circuit.get(circuit_id)
        if current is None or seconds < current[0]:
            best_by_circuit[circuit_id] = (seconds, str(raw_time), str(driver_name), int(year))

    updated = 0
    for circuit_id, (_, raw_time, driver_name, year) in best_by_circuit.items():
        cursor = connection.execute(
            """
            UPDATE circuits
            SET lap_record = ?
            WHERE id = ?
              AND (lap_record IS NULL OR TRIM(lap_record) = '')
            """,
            (f"{raw_time} · {driver_name} ({year})", circuit_id),
        )
        updated += cursor.rowcount
    return updated


def load_openf1_session_details(connection: sqlite3.Connection) -> dict[str, int]:
    counts = {
        "openf1_session_driver_rosters": 0,
        "openf1_session_results": 0,
        "openf1_stints": 0,
        "openf1_starting_grids": 0,
        "openf1_pit_stops": 0,
        "openf1_overtakes": 0,
        "openf1_race_control_events": 0,
        "openf1_weather_samples": 0,
    }

    driver_rosters = read_json(OPENF1_NORMALIZED / "session_driver_rosters.json", [])
    insert_many(
        connection,
        "openf1_session_driver_rosters",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "driver_number",
            "name_acronym",
            "full_name",
            "first_name",
            "last_name",
            "broadcast_name",
            "team_name",
            "team_colour",
            "headshot_url",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["driverNumber"],
                item.get("nameAcronym"),
                item.get("fullName"),
                item.get("firstName"),
                item.get("lastName"),
                item.get("broadcastName"),
                item.get("teamName"),
                item.get("teamColour"),
                item.get("headshotUrl"),
                item.get("sourceId"),
            )
            for item in driver_rosters
        ],
    )
    counts["openf1_session_driver_rosters"] = len(driver_rosters)

    session_results = read_json(OPENF1_NORMALIZED / "session_results.json", [])
    insert_many(
        connection,
        "openf1_session_results",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "driver_number",
            "position",
            "duration",
            "gap_to_leader",
            "laps_completed",
            "dnf",
            "dns",
            "dsq",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["driverNumber"],
                item.get("position"),
                item.get("duration"),
                item.get("gapToLeader"),
                item.get("lapsCompleted"),
                item.get("dnf", 0),
                item.get("dns", 0),
                item.get("dsq", 0),
                item.get("sourceId"),
            )
            for item in session_results
        ],
    )
    counts["openf1_session_results"] = len(session_results)

    stints = read_json(OPENF1_NORMALIZED / "stints.json", [])
    insert_many(
        connection,
        "openf1_stints",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "driver_number",
            "stint_number",
            "compound",
            "lap_start",
            "lap_end",
            "tyre_age_at_start",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["driverNumber"],
                item.get("stintNumber"),
                item.get("compound"),
                item.get("lapStart"),
                item.get("lapEnd"),
                item.get("tyreAgeAtStart"),
                item.get("sourceId"),
            )
            for item in stints
        ],
    )
    counts["openf1_stints"] = len(stints)

    starting_grids = read_json(OPENF1_NORMALIZED / "starting_grids.json", [])
    insert_many(
        connection,
        "openf1_starting_grids",
        ["id", "race_session_id", "race_weekend_id", "session_key", "meeting_key", "driver_number", "position", "source_id"],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["driverNumber"],
                item.get("position"),
                item.get("sourceId"),
            )
            for item in starting_grids
        ],
    )
    counts["openf1_starting_grids"] = len(starting_grids)

    pit_stops = read_json(OPENF1_NORMALIZED / "pit_stops.json", [])
    insert_many(
        connection,
        "openf1_pit_stops",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "event_at",
            "driver_number",
            "lap_number",
            "lane_duration",
            "stop_duration",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["eventAt"],
                item["driverNumber"],
                item.get("lapNumber"),
                item.get("laneDuration"),
                item.get("stopDuration"),
                item.get("sourceId"),
            )
            for item in pit_stops
        ],
    )
    counts["openf1_pit_stops"] = len(pit_stops)

    overtakes = read_json(OPENF1_NORMALIZED / "overtakes.json", [])
    insert_many(
        connection,
        "openf1_overtakes",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "event_at",
            "overtaking_driver_number",
            "overtaken_driver_number",
            "position",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["eventAt"],
                item["overtakingDriverNumber"],
                item["overtakenDriverNumber"],
                item.get("position"),
                item.get("sourceId"),
            )
            for item in overtakes
        ],
    )
    counts["openf1_overtakes"] = len(overtakes)

    race_control = read_json(OPENF1_NORMALIZED / "race_control_events.json", [])
    insert_many(
        connection,
        "openf1_race_control_events",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "event_at",
            "category",
            "message",
            "flag",
            "scope",
            "driver_number",
            "lap_number",
            "sector",
            "qualifying_phase",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["eventAt"],
                item.get("category"),
                item.get("message"),
                item.get("flag"),
                item.get("scope"),
                item.get("driverNumber"),
                item.get("lapNumber"),
                item.get("sector"),
                item.get("qualifyingPhase"),
                item.get("sourceId"),
            )
            for item in race_control
        ],
    )
    counts["openf1_race_control_events"] = len(race_control)

    weather = read_json(OPENF1_NORMALIZED / "weather_samples.json", [])
    insert_many(
        connection,
        "openf1_weather_samples",
        [
            "id",
            "race_session_id",
            "race_weekend_id",
            "session_key",
            "meeting_key",
            "sample_at",
            "air_temperature",
            "track_temperature",
            "humidity",
            "pressure",
            "rainfall",
            "wind_direction",
            "wind_speed",
            "source_id",
        ],
        [
            (
                item["id"],
                item["raceSessionId"],
                item["raceWeekendId"],
                item["sessionKey"],
                item.get("meetingKey"),
                item["sampleAt"],
                item.get("airTemperature"),
                item.get("trackTemperature"),
                item.get("humidity"),
                item.get("pressure"),
                item.get("rainfall", 0),
                item.get("windDirection"),
                item.get("windSpeed"),
                item.get("sourceId"),
            )
            for item in weather
        ],
    )
    counts["openf1_weather_samples"] = len(weather)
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
        season_counts = load_seasons(connection)
        season_counts["circuit_lap_records_backfilled"] = backfill_circuit_lap_records(connection)
        counts.update(season_counts)
        counts.update(load_openf1_session_details(connection))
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
