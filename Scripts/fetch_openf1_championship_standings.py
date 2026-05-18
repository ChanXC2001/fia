#!/usr/bin/env python3
"""Fetch OpenF1 championship standings into PITLINE season seeds.

OpenF1 exposes championship standings as beta endpoints. This script keeps the
network and source mapping in the ETL layer so SwiftUI continues reading the
bundled archive/snapshot resources through the repository boundary.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
import time
import urllib.parse
from pathlib import Path
from typing import Any

from openf1_client import OpenF1Error, config_from_environment, get_json, obtain_access_token


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_CHAMPIONSHIP_DIR = DATA_SEEDS / "openf1" / "championship"
DEFAULT_MANIFEST = DATA_SEEDS / "openf1" / "openf1_championship_standings_manifest.json"

TEAM_ALIASES = {
    "alpine": "alpine",
    "aston martin": "aston-martin",
    "audi": "audi",
    "cadillac": "cadillac",
    "ferrari": "ferrari",
    "haas": "haas",
    "haas f1 team": "haas",
    "mclaren": "mclaren",
    "mercedes": "mercedes",
    "racing bulls": "racing-bulls",
    "red bull": "red-bull",
    "red bull racing": "red-bull",
    "williams": "williams",
}


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def ensure_list(value: Any, endpoint: str) -> list[dict[str, Any]]:
    if not isinstance(value, list):
        raise OpenF1Error(f"{endpoint} returned {type(value).__name__}, expected list")
    return [item for item in value if isinstance(item, dict)]


def normalize_text(value: Any) -> str:
    text = "" if value is None else str(value)
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


def whole_or_decimal(value: Any) -> int | float:
    numeric = float(value or 0)
    rounded = round(numeric)
    return int(rounded) if abs(numeric - rounded) < 0.0001 else numeric


def source_url(endpoint: str, session_key: str) -> str:
    return f"https://api.openf1.org/v1/{endpoint}?{urllib.parse.urlencode({'session_key': session_key})}"


def to_int(value: Any) -> int | None:
    if value in (None, ""):
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def empty_metrics() -> dict[str, int]:
    return {
        "wins": 0,
        "podiums": 0,
        "poles": 0,
        "fastestLaps": 0,
        "dnfs": 0,
        "classifiedFinishes": 0,
    }


def season_result_metrics(year: int) -> tuple[dict[str, dict[str, int]], dict[str, dict[str, int]]]:
    driver_metrics: dict[str, dict[str, int]] = {}
    team_metrics: dict[str, dict[str, int]] = {}

    def driver_bucket(driver_id: str) -> dict[str, int]:
        return driver_metrics.setdefault(driver_id, empty_metrics())

    def team_bucket(team_id: str) -> dict[str, int]:
        return team_metrics.setdefault(team_id, empty_metrics())

    for result in read_json(DATA_SEEDS / "seasons" / str(year) / "race_results.json", []):
        driver_id = result.get("driverId")
        team_id = result.get("teamId")
        classified_position = to_int(result.get("classifiedPosition"))
        fastest_lap_rank = to_int(result.get("fastestLapRank"))
        status = normalize_text(result.get("status"))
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

    for result in read_json(DATA_SEEDS / "seasons" / str(year) / "qualifying_results.json", []):
        driver_id = result.get("driverId")
        team_id = result.get("teamId")
        if to_int(result.get("position")) != 1:
            continue
        if driver_id:
            driver_bucket(driver_id)["poles"] += 1
        if team_id:
            team_bucket(team_id)["poles"] += 1

    return driver_metrics, team_metrics


def request_rows(endpoint: str,
                 params: dict[str, Any],
                 *,
                 token: str | None,
                 timeout: int,
                 retries: int) -> list[dict[str, Any]]:
    last_error: OpenF1Error | None = None
    for attempt in range(retries + 1):
        try:
            return ensure_list(get_json(endpoint, params=params, token=token, timeout=timeout), endpoint)
        except OpenF1Error as error:
            last_error = error
            retryable = any(marker in str(error) for marker in ["HTTP 429", "HTTP 500", "HTTP 502", "HTTP 503", "HTTP 504", "network error"])
            if not retryable or attempt >= retries:
                raise
            time.sleep(min(20.0, 2.0 * (attempt + 1)))
    raise OpenF1Error(f"{endpoint} failed: {last_error}")


def latest_race_session(token: str | None, timeout: int, retries: int) -> dict[str, Any]:
    rows = request_rows("v1/sessions", {"session_key": "latest"}, token=token, timeout=timeout, retries=retries)
    if not rows:
        raise OpenF1Error("OpenF1 latest session returned no rows")
    session = rows[0]
    if normalize_text(session.get("session_type")) != "race" and normalize_text(session.get("session_name")) != "race":
        raise OpenF1Error(f"Latest OpenF1 session is not a race: {session}")
    return session


def driver_lookup() -> tuple[dict[str, str], dict[str, str]]:
    drivers = read_json(DATA_SEEDS / "catalog" / "drivers.json", [])
    by_code: dict[str, str] = {}
    by_name: dict[str, str] = {}
    active_driver_ids = {
        row.get("driverId")
        for row in read_json(DATA_SEEDS / "seasons" / "2026" / "driver_team_seasons.json", [])
        if row.get("year") == 2026
    }
    for driver in drivers:
        driver_id = driver.get("id")
        if not driver_id or driver_id not in active_driver_ids:
            continue
        code = driver.get("code")
        if code:
            by_code[str(code).upper()] = driver_id
        by_name[normalize_text(driver.get("displayNameEn"))] = driver_id
        given = driver.get("givenName")
        family = driver.get("familyName")
        if given and family:
            by_name[normalize_text(f"{given} {family}")] = driver_id
    return by_code, by_name


def match_driver(roster: dict[str, Any] | None,
                 by_code: dict[str, str],
                 by_name: dict[str, str],
                 driver_number: Any) -> str:
    if not roster:
        raise OpenF1Error(f"No driver roster row for OpenF1 driver_number={driver_number}")

    acronym = roster.get("name_acronym")
    if acronym and str(acronym).upper() in by_code:
        return by_code[str(acronym).upper()]

    for key in ["full_name", "broadcast_name"]:
        normalized = normalize_text(roster.get(key))
        if normalized in by_name:
            return by_name[normalized]
        reversed_name = " ".join(reversed(normalized.split()))
        if reversed_name in by_name:
            return by_name[reversed_name]

    raise OpenF1Error(f"Could not map OpenF1 driver {driver_number}: {roster}")


def match_team(team_name: Any) -> str:
    normalized = normalize_text(team_name)
    if normalized in TEAM_ALIASES:
        return TEAM_ALIASES[normalized]
    for alias, team_id in TEAM_ALIASES.items():
        if alias in normalized or normalized in alias:
            return team_id
    raise OpenF1Error(f"Could not map OpenF1 team name: {team_name}")


def upsert_data_sources(year: int,
                        session_key: str,
                        retrieved_at: str,
                        driver_source_id: str,
                        team_source_id: str) -> None:
    path = DATA_SEEDS / "catalog" / "data_sources.json"
    sources = read_json(path, [])
    rows = [
        row
        for row in sources
        if row.get("id") not in {driver_source_id, team_source_id}
    ]
    rows.extend([
        {
            "id": driver_source_id,
            "name": f"OpenF1 {year} Drivers Championship Standings",
            "url": source_url("championship_drivers", session_key),
            "retrievedAt": retrieved_at,
            "trustLevel": "unofficial-reference",
            "notes": "OpenF1 beta championship_drivers endpoint imported into PITLINE standings seed.",
        },
        {
            "id": team_source_id,
            "name": f"OpenF1 {year} Teams Championship Standings",
            "url": source_url("championship_teams", session_key),
            "retrievedAt": retrieved_at,
            "trustLevel": "unofficial-reference",
            "notes": "OpenF1 beta championship_teams endpoint imported into PITLINE standings seed.",
        },
    ])
    rows.sort(key=lambda row: str(row.get("id", "")))
    write_json(path, rows)


def import_standings(year: int,
                     session_key_arg: str,
                     *,
                     token: str | None,
                     timeout: int,
                     retries: int,
                     championship_dir: Path,
                     manifest_path: Path) -> dict[str, Any]:
    if session_key_arg == "latest":
        session = latest_race_session(token, timeout, retries)
        session_key = str(session["session_key"])
    else:
        session_key = str(session_key_arg)
        sessions = request_rows("v1/sessions", {"session_key": session_key}, token=token, timeout=timeout, retries=retries)
        if not sessions:
            raise OpenF1Error(f"OpenF1 session_key={session_key} returned no session rows")
        session = sessions[0]

    drivers = request_rows("v1/championship_drivers", {"session_key": session_key}, token=token, timeout=timeout, retries=retries)
    teams = request_rows("v1/championship_teams", {"session_key": session_key}, token=token, timeout=timeout, retries=retries)
    roster = request_rows("v1/drivers", {"session_key": session_key}, token=token, timeout=timeout, retries=retries)
    if not drivers or not teams or not roster:
        raise OpenF1Error("OpenF1 returned incomplete championship payload")

    by_code, by_name = driver_lookup()
    roster_by_number = {str(row.get("driver_number")): row for row in roster}
    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    driver_source_id = f"openf1-{year}-championship-drivers-{session_key}"
    team_source_id = f"openf1-{year}-championship-teams-{session_key}"
    driver_metrics, team_metrics = season_result_metrics(year)

    driver_seed = []
    for row in sorted(drivers, key=lambda item: (int(item.get("position_current") or 999), int(item.get("driver_number") or 999))):
        number = str(row.get("driver_number"))
        driver_roster = roster_by_number.get(number)
        driver_id = match_driver(driver_roster, by_code, by_name, number)
        metrics = driver_metrics.get(driver_id, empty_metrics())
        driver_seed.append({
            "id": f"{year}-driver-standings-{int(row['position_current'])}",
            "year": year,
            "driverId": driver_id,
            "position": int(row["position_current"]),
            "points": whole_or_decimal(row.get("points_current")),
            "wins": metrics["wins"],
            "podiums": metrics["podiums"],
            "poles": metrics["poles"],
            "fastestLaps": metrics["fastestLaps"],
            "dnfs": metrics["dnfs"],
            "classifiedFinishes": metrics["classifiedFinishes"],
            "sourceId": driver_source_id,
            "officialTeamName": driver_roster.get("team_name") if driver_roster else None,
            "openF1DriverNumber": int(row["driver_number"]),
            "openF1SessionKey": int(row["session_key"]),
            "openF1MeetingKey": int(row["meeting_key"]),
            "positionStart": int(row["position_start"]),
            "pointsStart": whole_or_decimal(row.get("points_start")),
        })

    team_seed = []
    for row in sorted(teams, key=lambda item: (int(item.get("position_current") or 999), str(item.get("team_name") or ""))):
        team_id = match_team(row.get("team_name"))
        metrics = team_metrics.get(team_id, empty_metrics())
        team_seed.append({
            "id": f"{year}-constructor-standings-{int(row['position_current'])}",
            "year": year,
            "teamId": team_id,
            "position": int(row["position_current"]),
            "points": whole_or_decimal(row.get("points_current")),
            "wins": metrics["wins"],
            "podiums": metrics["podiums"],
            "poles": metrics["poles"],
            "fastestLaps": metrics["fastestLaps"],
            "dnfs": metrics["dnfs"],
            "sourceId": team_source_id,
            "officialTeamName": row.get("team_name"),
            "openF1SessionKey": int(row["session_key"]),
            "openF1MeetingKey": int(row["meeting_key"]),
            "positionStart": int(row["position_start"]),
            "pointsStart": whole_or_decimal(row.get("points_start")),
        })

    upsert_data_sources(year, session_key, retrieved_at, driver_source_id, team_source_id)
    write_json(DATA_SEEDS / "seasons" / str(year) / "driver_standings.json", driver_seed)
    write_json(DATA_SEEDS / "seasons" / str(year) / "constructor_standings.json", team_seed)
    write_json(championship_dir / f"championship_standings.{year}.{session_key}.json", {
        "retrievedAt": retrieved_at,
        "session": session,
        "drivers": drivers,
        "teams": teams,
        "roster": roster,
    })

    manifest = {
        "retrievedAt": retrieved_at,
        "year": year,
        "sessionKey": session_key,
        "meetingKey": str(session.get("meeting_key")),
        "sessionName": session.get("session_name"),
        "sessionType": session.get("session_type"),
        "sessionStart": session.get("date_start"),
        "driverRows": len(driver_seed),
        "teamRows": len(team_seed),
        "driverSourceId": driver_source_id,
        "teamSourceId": team_source_id,
        "sourceUrls": [
            source_url("championship_drivers", session_key),
            source_url("championship_teams", session_key),
        ],
    }
    write_json(manifest_path, manifest)
    return manifest


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--session-key", default="latest")
    parser.add_argument("--authenticated", action="store_true")
    parser.add_argument("--timeout", type=int, default=45)
    parser.add_argument("--retries", type=int, default=2)
    parser.add_argument("--championship-dir", type=Path, default=DEFAULT_CHAMPIONSHIP_DIR)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    token = None
    if args.authenticated:
        config = config_from_environment()
        token = obtain_access_token(config, timeout=args.timeout).get("access_token")
        if not token:
            raise OpenF1Error("OpenF1 token response did not include access_token")

    manifest = import_standings(
        args.year,
        args.session_key,
        token=token,
        timeout=args.timeout,
        retries=args.retries,
        championship_dir=args.championship_dir,
        manifest_path=args.manifest,
    )
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except OpenF1Error as error:
        print(f"error: {error}", file=sys.stderr)
        raise SystemExit(1)
