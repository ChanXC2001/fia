#!/usr/bin/env python3
"""Normalize OpenF1 Phase 5C session details for PITLINE SQLite import."""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_RAW_DIR = DATA_SEEDS / "openf1" / "session_details"
DEFAULT_METADATA_DIR = DATA_SEEDS / "openf1" / "metadata"
DEFAULT_OUTPUT_DIR = DATA_SEEDS / "openf1" / "normalized"
DEFAULT_MANIFEST = DATA_SEEDS / "openf1" / "openf1_session_details_import_manifest.json"

SOURCE_RECORDS = {
    "openf1-5c-session-results": {
        "name": "OpenF1 Phase 5C Session Results",
        "url": "https://api.openf1.org/v1/session_result",
        "notes": "OpenF1 session_result rows normalized for PITLINE session intelligence archive.",
    },
    "openf1-5c-stints": {
        "name": "OpenF1 Phase 5C Stints",
        "url": "https://api.openf1.org/v1/stints",
        "notes": "OpenF1 stint rows normalized for PITLINE session tyre compound display.",
    },
    "openf1-5c-starting-grids": {
        "name": "OpenF1 Phase 5C Starting Grids",
        "url": "https://api.openf1.org/v1/starting_grid",
        "notes": "OpenF1 starting_grid rows normalized for PITLINE session intelligence archive.",
    },
    "openf1-5c-pit": {
        "name": "OpenF1 Phase 5C Pit",
        "url": "https://api.openf1.org/v1/pit",
        "notes": "OpenF1 pit rows normalized with official lane_duration and stop_duration fields.",
    },
    "openf1-5c-overtakes": {
        "name": "OpenF1 Phase 5C Overtakes",
        "url": "https://api.openf1.org/v1/overtakes",
        "notes": "OpenF1 overtake rows normalized for race-scoped PITLINE event timelines.",
    },
    "openf1-5c-race-control": {
        "name": "OpenF1 Phase 5C Race Control",
        "url": "https://api.openf1.org/v1/race_control",
        "notes": "OpenF1 race_control rows normalized for PITLINE event timeline archive.",
    },
    "openf1-5c-weather": {
        "name": "OpenF1 Phase 5C Weather",
        "url": "https://api.openf1.org/v1/weather",
        "notes": "OpenF1 weather samples normalized for PITLINE session weather archive.",
    },
    "openf1-5c-driver-rosters": {
        "name": "OpenF1 Phase 5C Driver Rosters",
        "url": "https://api.openf1.org/v1/drivers",
        "notes": "OpenF1 race-session driver roster rows normalized for PITLINE session intelligence joins.",
    },
}


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def parse_years(values: list[str]) -> list[int]:
    years: set[int] = set()
    for value in values:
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


def value_text(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (dict, list)):
        return json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    return str(value)


def int_value(value: Any) -> int | None:
    if value is None or value == "":
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def float_value(value: Any) -> float | None:
    if value is None or value == "":
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def bool_int(value: Any) -> int:
    if isinstance(value, bool):
        return 1 if value else 0
    if isinstance(value, (int, float)):
        return 1 if value else 0
    if isinstance(value, str):
        return 1 if value.strip().lower() in {"1", "true", "yes"} else 0
    return 0


def iso_datetime(value: Any) -> str | None:
    text = value_text(value)
    if not text:
        return None
    try:
        parsed = dt.datetime.fromisoformat(text.replace("Z", "+00:00"))
        if parsed.tzinfo is None:
            parsed = parsed.replace(tzinfo=dt.timezone.utc)
        return parsed.astimezone(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    except ValueError:
        return text


def stable_id(*parts: Any) -> str:
    raw = "|".join(value_text(part) or "" for part in parts)
    return hashlib.sha1(raw.encode("utf-8")).hexdigest()[:12]


def flatten_bundles(path: Path) -> list[tuple[dict[str, Any], dict[str, Any], int]]:
    flattened: list[tuple[dict[str, Any], dict[str, Any], int]] = []
    for bundle in read_json(path, []):
        if not isinstance(bundle, dict):
            continue
        for index, row in enumerate(bundle.get("rows", [])):
            if isinstance(row, dict):
                flattened.append((bundle, row, index))
    return flattened


def normalize_session_results(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"session_result.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            driver_number = int_value(row.get("driver_number"))
            if not session_key or driver_number is None:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-result-{driver_number}-{stable_id(session_key, driver_number, index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "driverNumber": driver_number,
                "position": int_value(row.get("position")),
                "duration": value_text(row.get("duration")),
                "gapToLeader": value_text(row.get("gap_to_leader")),
                "lapsCompleted": int_value(row.get("number_of_laps")),
                "dnf": bool_int(row.get("dnf")),
                "dns": bool_int(row.get("dns")),
                "dsq": bool_int(row.get("dsq")),
                "sourceId": "openf1-5c-session-results",
            })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["position"] or 999, row["driverNumber"]))


def normalize_starting_grids(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"starting_grid.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            driver_number = int_value(row.get("driver_number"))
            if not session_key or driver_number is None:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-grid-{driver_number}-{stable_id(session_key, driver_number, index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "driverNumber": driver_number,
                "position": int_value(row.get("position")),
                "sourceId": "openf1-5c-starting-grids",
            })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["position"] or 999, row["driverNumber"]))


def normalize_stints(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"stints.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            driver_number = int_value(row.get("driver_number"))
            stint_number = int_value(row.get("stint_number"))
            if not session_key or driver_number is None:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-stint-{driver_number}-{stint_number or index}-{stable_id(session_key, driver_number, stint_number, index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "driverNumber": driver_number,
                "stintNumber": stint_number,
                "compound": value_text(row.get("compound")),
                "lapStart": int_value(row.get("lap_start")),
                "lapEnd": int_value(row.get("lap_end")),
                "tyreAgeAtStart": int_value(row.get("tyre_age_at_start")),
                "sourceId": "openf1-5c-stints",
            })
    return sorted(rows, key=lambda row: (
        row["raceSessionId"],
        row["driverNumber"],
        row["stintNumber"] if row["stintNumber"] is not None else 999,
        row["id"],
    ))


def normalize_pit(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"pit.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            event_at = iso_datetime(row.get("date"))
            driver_number = int_value(row.get("driver_number"))
            if not session_key or not event_at or driver_number is None:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-pit-{driver_number}-{stable_id(session_key, event_at, driver_number, index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "eventAt": event_at,
                "driverNumber": driver_number,
                "lapNumber": int_value(row.get("lap_number")),
                "laneDuration": float_value(row.get("lane_duration")),
                "stopDuration": float_value(row.get("stop_duration")),
                "sourceId": "openf1-5c-pit",
            })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["eventAt"], row["id"]))


def normalize_overtakes(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"overtakes.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            event_at = iso_datetime(row.get("date"))
            overtaking_driver_number = int_value(row.get("overtaking_driver_number"))
            overtaken_driver_number = int_value(row.get("overtaken_driver_number"))
            if not session_key or not event_at or overtaking_driver_number is None or overtaken_driver_number is None:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-overtake-{stable_id(session_key, event_at, overtaking_driver_number, overtaken_driver_number, index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "eventAt": event_at,
                "overtakingDriverNumber": overtaking_driver_number,
                "overtakenDriverNumber": overtaken_driver_number,
                "position": int_value(row.get("position")),
                "sourceId": "openf1-5c-overtakes",
            })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["eventAt"], row["id"]))


def normalize_race_control(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"race_control.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            event_at = iso_datetime(row.get("date"))
            if not session_key or not event_at:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-control-{stable_id(session_key, event_at, row.get('message'), index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "eventAt": event_at,
                "category": value_text(row.get("category")),
                "message": value_text(row.get("message")),
                "flag": value_text(row.get("flag")),
                "scope": value_text(row.get("scope")),
                "driverNumber": int_value(row.get("driver_number")),
                "lapNumber": int_value(row.get("lap_number")),
                "sector": int_value(row.get("sector")),
                "qualifyingPhase": value_text(row.get("qualifying_phase")),
                "sourceId": "openf1-5c-race-control",
            })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["eventAt"], row["id"]))


def normalize_weather(raw_dir: Path, years: list[int]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle, row, index in flatten_bundles(raw_dir / f"weather.{year}.json"):
            session_key = value_text(row.get("session_key") or bundle.get("sessionKey"))
            sample_at = iso_datetime(row.get("date"))
            if not session_key or not sample_at:
                continue
            rows.append({
                "id": f"{bundle['sessionId']}-weather-{stable_id(session_key, sample_at, index)}",
                "raceSessionId": bundle["sessionId"],
                "raceWeekendId": bundle["raceWeekendId"],
                "sessionKey": session_key,
                "meetingKey": value_text(row.get("meeting_key") or bundle.get("meetingKey")),
                "sampleAt": sample_at,
                "airTemperature": float_value(row.get("air_temperature")),
                "trackTemperature": float_value(row.get("track_temperature")),
                "humidity": float_value(row.get("humidity")),
                "pressure": float_value(row.get("pressure")),
                "rainfall": bool_int(row.get("rainfall")),
                "windDirection": int_value(row.get("wind_direction")),
                "windSpeed": float_value(row.get("wind_speed")),
                "sourceId": "openf1-5c-weather",
            })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["sampleAt"], row["id"]))


def normalize_driver_rosters(metadata_dir: Path, years: list[int], selected_session_keys: set[str]) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    for year in years:
        for bundle in read_json(metadata_dir / f"drivers.{year}.json", []):
            session_key = value_text(bundle.get("sessionKey"))
            if not session_key or session_key not in selected_session_keys:
                continue
            race_session_id = session_id_for_key(year, session_key)
            race_weekend_id = race_weekend_id_for_key(year, session_key)
            if not race_session_id or not race_weekend_id:
                continue
            for driver in bundle.get("drivers", []):
                if not isinstance(driver, dict):
                    continue
                driver_number = int_value(driver.get("driver_number"))
                if driver_number is None:
                    continue
                rows.append({
                    "id": f"{race_session_id}-driver-{driver_number}",
                    "raceSessionId": race_session_id,
                    "raceWeekendId": race_weekend_id,
                    "sessionKey": session_key,
                    "meetingKey": value_text(driver.get("meeting_key") or bundle.get("meetingKey")),
                    "driverNumber": driver_number,
                    "nameAcronym": value_text(driver.get("name_acronym")),
                    "fullName": value_text(driver.get("full_name")),
                    "firstName": value_text(driver.get("first_name")),
                    "lastName": value_text(driver.get("last_name")),
                    "broadcastName": value_text(driver.get("broadcast_name")),
                    "teamName": value_text(driver.get("team_name")),
                    "teamColour": value_text(driver.get("team_colour")),
                    "headshotUrl": value_text(driver.get("headshot_url")),
                    "sourceId": "openf1-5c-driver-rosters",
                })
    return sorted(rows, key=lambda row: (row["raceSessionId"], row["driverNumber"]))


SESSION_INDEX_BY_KEY: dict[tuple[int, str], dict[str, str]] = {}


def build_session_index(years: list[int]) -> None:
    SESSION_INDEX_BY_KEY.clear()
    for year in years:
        for session in read_json(DATA_SEEDS / "seasons" / str(year) / "race_sessions.json", []):
            session_key = value_text(session.get("sessionKey"))
            if session_key:
                SESSION_INDEX_BY_KEY[(year, session_key)] = {
                    "raceSessionId": session["id"],
                    "raceWeekendId": session["raceWeekendId"],
                }


def session_id_for_key(year: int, session_key: str) -> str | None:
    entry = SESSION_INDEX_BY_KEY.get((year, session_key))
    return entry["raceSessionId"] if entry else None


def race_weekend_id_for_key(year: int, session_key: str) -> str | None:
    entry = SESSION_INDEX_BY_KEY.get((year, session_key))
    return entry["raceWeekendId"] if entry else None


def selected_keys_from_raw(raw_dir: Path, years: list[int]) -> set[str]:
    keys: set[str] = set()
    for year in years:
        for endpoint_id in ["session_result", "stints", "starting_grid", "pit", "overtakes", "race_control", "weather"]:
            for bundle in read_json(raw_dir / f"{endpoint_id}.{year}.json", []):
                session_key = value_text(bundle.get("sessionKey"))
                if session_key:
                    keys.add(session_key)
    return keys


def ensure_source_records(retrieved_at: str) -> None:
    path = DATA_SEEDS / "catalog" / "data_sources.json"
    sources = read_json(path, [])
    by_id = {item["id"]: dict(item) for item in sources}
    for source_id, record in SOURCE_RECORDS.items():
        by_id[source_id] = {
            "id": source_id,
            "name": record["name"],
            "url": record["url"],
            "retrievedAt": retrieved_at,
            "trustLevel": "official-reference",
            "notes": record["notes"],
        }
    write_json(path, [by_id[key] for key in sorted(by_id)])


def main() -> int:
    parser = argparse.ArgumentParser(description="Normalize OpenF1 Phase 5C session details.")
    parser.add_argument("--years", nargs="+", default=["2023-2026"])
    parser.add_argument("--raw-dir", type=Path, default=DEFAULT_RAW_DIR)
    parser.add_argument("--metadata-dir", type=Path, default=DEFAULT_METADATA_DIR)
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT_DIR)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    args = parser.parse_args()

    years = parse_years(args.years)
    build_session_index(years)
    selected_session_keys = selected_keys_from_raw(args.raw_dir, years)

    normalized = {
        "session_results": normalize_session_results(args.raw_dir, years),
        "stints": normalize_stints(args.raw_dir, years),
        "starting_grids": normalize_starting_grids(args.raw_dir, years),
        "pit_stops": normalize_pit(args.raw_dir, years),
        "overtakes": normalize_overtakes(args.raw_dir, years),
        "race_control_events": normalize_race_control(args.raw_dir, years),
        "weather_samples": normalize_weather(args.raw_dir, years),
        "session_driver_rosters": normalize_driver_rosters(args.metadata_dir, years, selected_session_keys),
    }

    for name, rows in normalized.items():
        write_json(args.output_dir / f"{name}.json", rows)

    generated_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    ensure_source_records(generated_at)

    manifest = {
        "generatedAt": generated_at,
        "phase": "5C-openf1-session-intelligence-import",
        "years": years,
        "selectedSessionKeys": len(selected_session_keys),
        "outputs": {
            name: str((args.output_dir / f"{name}.json").relative_to(ROOT))
            for name in normalized
        },
        "counts": {name: len(rows) for name, rows in normalized.items()},
    }
    write_json(args.manifest, manifest)
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
