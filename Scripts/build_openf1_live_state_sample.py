#!/usr/bin/env python3
"""Build a deterministic PITLINE live-state sample from local OpenF1 archive rows."""

from __future__ import annotations

import argparse
import json
import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DB = ROOT / "DataSeeds" / "build" / "PitlineArchive.seed.sqlite"
DEFAULT_OUTPUT = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.sample.json"


def row_dict(row: sqlite3.Row) -> dict[str, Any]:
    return {key: row[key] for key in row.keys()}


def relative(path: Path) -> str:
    resolved = path if path.is_absolute() else ROOT / path
    try:
        return str(resolved.relative_to(ROOT))
    except ValueError:
        return str(path)


def compact(value: Any) -> Any:
    if isinstance(value, float):
        return round(value, 3)
    return value


def latest_event(events: list[dict[str, Any]]) -> dict[str, Any] | None:
    return events[-1] if events else None


def event_tone(event: dict[str, Any]) -> str:
    flag = (event.get("flag") or "").upper()
    category = (event.get("category") or "").lower()
    message = (event.get("message") or "").lower()
    if flag == "RED":
        return "danger"
    if flag == "YELLOW":
        return "warning"
    if flag == "GREEN":
        return "success"
    if "safety" in message or "virtual" in message:
        return "warning"
    if "drs" in category or "drs" in message:
        return "info"
    return "neutral"


def event_type(event: dict[str, Any]) -> str:
    text = f"{event.get('category') or ''} {event.get('message') or ''} {event.get('flag') or ''}".lower()
    if "drs" in text or "overtake enabled" in text or "overtake disabled" in text:
        return "drs"
    if "yellow" in text:
        return "yellowFlag"
    if "green" in text:
        return "greenFlag"
    if "red" in text:
        return "redFlag"
    if "safety" in text:
        return "safetyCar"
    if "pit" in text:
        return "pit"
    if "chequer" in text or "checkered" in text:
        return "chequeredFlag"
    return "raceControl"


def normalize_event(event: dict[str, Any]) -> dict[str, Any]:
    return {
        "id": event["id"],
        "at": event["event_at"],
        "type": event_type(event),
        "category": event.get("category"),
        "message": event.get("message"),
        "flag": event.get("flag"),
        "scope": event.get("scope"),
        "driverNumber": event.get("driver_number"),
        "driverName": event.get("driver_name"),
        "lap": event.get("lap_number"),
        "sector": event.get("sector"),
        "tone": event_tone(event),
    }


def normalize_standing(row: dict[str, Any]) -> dict[str, Any]:
    status = "classified"
    if row.get("dsq"):
        status = "dsq"
    elif row.get("dns"):
        status = "dns"
    elif row.get("dnf"):
        status = "dnf"

    gap = row.get("gap_to_leader")
    if row.get("position") == 1:
        gap = None

    return {
        "position": row.get("position"),
        "driverNumber": row["driver_number"],
        "driverName": row.get("driver_name") or f"#{row['driver_number']}",
        "teamName": row.get("team_name"),
        "gapToLeader": gap,
        "interval": None,
        "lapsCompleted": row.get("laps_completed"),
        "status": status,
    }


def load_race(cursor: sqlite3.Cursor, year: int, race_id: str) -> dict[str, Any]:
    raw_race_id = race_id if race_id.startswith(f"{year}-") else f"{year}-{race_id}"
    row = cursor.execute(
        """
        SELECT rw.id,
               rw.year,
               rw.round,
               rw.grand_prix_name_zh,
               rw.circuit_id,
               rw.race_start_at,
               rs.id AS session_id,
               rs.session_key,
               COALESCE(
                   (SELECT meeting_key FROM openf1_session_results
                    WHERE race_session_id = rs.id AND meeting_key IS NOT NULL
                    LIMIT 1),
                   (SELECT meeting_key FROM openf1_race_control_events
                    WHERE race_session_id = rs.id AND meeting_key IS NOT NULL
                    LIMIT 1),
                   (SELECT meeting_key FROM openf1_weather_samples
                    WHERE race_session_id = rs.id AND meeting_key IS NOT NULL
                    LIMIT 1)
               ) AS meeting_key,
               rs.display_name_zh AS session_name,
               rs.start_at,
               rs.end_at
        FROM race_weekends rw
        JOIN race_sessions rs ON rs.race_weekend_id = rw.id
        WHERE rw.id = ?
          AND rs.session_type = 'RACE'
        LIMIT 1
        """,
        (raw_race_id,),
    ).fetchone()
    if not row:
        raise SystemExit(f"Missing race session for {raw_race_id}")
    return row_dict(row)


def load_standings(cursor: sqlite3.Cursor, session_id: str) -> list[dict[str, Any]]:
    rows = cursor.execute(
        """
        SELECT result.id,
               result.driver_number,
               result.position,
               result.duration,
               result.gap_to_leader,
               result.laps_completed,
               result.dnf,
               result.dns,
               result.dsq,
               roster.full_name AS driver_name,
               roster.team_name
        FROM openf1_session_results result
        LEFT JOIN openf1_session_driver_rosters roster
          ON roster.race_session_id = result.race_session_id
         AND roster.driver_number = result.driver_number
        WHERE result.race_session_id = ?
        ORDER BY result.position IS NULL ASC,
                 result.position ASC,
                 result.driver_number ASC
        """,
        (session_id,),
    ).fetchall()
    return [normalize_standing(row_dict(row)) for row in rows]


def load_events(cursor: sqlite3.Cursor, session_id: str) -> list[dict[str, Any]]:
    rows = cursor.execute(
        """
        SELECT event.id,
               event.event_at,
               event.category,
               event.message,
               event.flag,
               event.scope,
               event.driver_number,
               roster.full_name AS driver_name,
               event.lap_number,
               event.sector
        FROM openf1_race_control_events event
        LEFT JOIN openf1_session_driver_rosters roster
          ON roster.race_session_id = event.race_session_id
         AND roster.driver_number = event.driver_number
        WHERE event.race_session_id = ?
        ORDER BY event.event_at ASC,
                 event.id ASC
        """,
        (session_id,),
    ).fetchall()
    normalized = [normalize_event(row_dict(row)) for row in rows]
    important = [
        event for event in normalized
        if event.get("flag")
        or event.get("driverNumber")
        or event.get("lap")
        or "DRS" in (event.get("message") or "")
    ]
    return important[-16:] if important else normalized[-16:]


def load_weather(cursor: sqlite3.Cursor, session_id: str) -> dict[str, Any] | None:
    row = cursor.execute(
        """
        SELECT COUNT(*) AS sample_count,
               MIN(sample_at) AS first_sample_at,
               MAX(sample_at) AS last_sample_at,
               AVG(air_temperature) AS air_temperature_average,
               AVG(track_temperature) AS track_temperature_average,
               AVG(humidity) AS humidity_average,
               AVG(pressure) AS pressure_average,
               MAX(rainfall) AS rainfall,
               AVG(wind_speed) AS wind_speed_average
        FROM openf1_weather_samples
        WHERE race_session_id = ?
        """,
        (session_id,),
    ).fetchone()
    if not row or not row["sample_count"]:
        return None
    data = row_dict(row)
    return {
        "sampleCount": data["sample_count"],
        "firstSampleAt": data["first_sample_at"],
        "lastSampleAt": data["last_sample_at"],
        "airTemperatureAverage": compact(data["air_temperature_average"]),
        "trackTemperatureAverage": compact(data["track_temperature_average"]),
        "humidityAverage": compact(data["humidity_average"]),
        "pressureAverage": compact(data["pressure_average"]),
        "rainfallObserved": bool(data["rainfall"]),
        "windSpeedAverage": compact(data["wind_speed_average"]),
    }


def build_state(database: Path, year: int, race_id: str) -> dict[str, Any]:
    connection = sqlite3.connect(database)
    connection.row_factory = sqlite3.Row
    try:
        cursor = connection.cursor()
        race = load_race(cursor, year, race_id)
        standings = load_standings(cursor, race["session_id"])
        events = load_events(cursor, race["session_id"])
        weather = load_weather(cursor, race["session_id"])
    finally:
        connection.close()

    leader = standings[0] if standings else None
    total_laps = max((item.get("lapsCompleted") or 0 for item in standings), default=0)
    latest = latest_event(events)
    last_update = (
        latest.get("at")
        if latest
        else weather.get("lastSampleAt") if weather
        else race.get("end_at") or race.get("start_at")
    )

    return {
        "schemaVersion": "pitline-live-state-v0",
        "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "source": {
            "kind": "openf1-archive-replay",
            "transport": "archive-sample",
            "recommendedUpstreamTransport": "mqtt",
            "meetingKey": race.get("meeting_key"),
            "sessionKey": race.get("session_key"),
            "raceSessionId": race["session_id"],
            "topics": [
                "v1/sessions",
                "v1/position",
                "v1/intervals",
                "v1/laps",
                "v1/race_control",
                "v1/weather",
                "v1/pit",
                "v1/stints",
                "v1/overtakes",
            ],
        },
        "race": {
            "year": race["year"],
            "round": race["round"],
            "raceId": race["id"].removeprefix(f"{race['year']}-"),
            "rawRaceId": race["id"],
            "name": race["grand_prix_name_zh"],
            "circuitId": race["circuit_id"],
            "sessionName": race["session_name"],
            "status": "archiveReplay",
        },
        "clock": {
            "state": "chequered" if total_laps else "unknown",
            "lap": total_laps,
            "totalLaps": total_laps,
            "lastUpdatedAt": last_update,
            "freshnessSeconds": 0,
        },
        "leader": leader,
        "standings": standings,
        "raceControl": {
            "latestEvent": latest,
            "events": events,
        },
        "weather": weather,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Build a PITLINE live-state sample from bundled archive data.")
    parser.add_argument("--database", type=Path, default=DEFAULT_DB)
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--race-id", default="japan")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()

    state = build_state(args.database, args.year, args.race_id)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "output": relative(args.output),
        "race": state["race"],
        "standings": len(state["standings"]),
        "events": len(state["raceControl"]["events"]),
        "weatherSamples": state["weather"]["sampleCount"] if state.get("weather") else 0,
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
