#!/usr/bin/env python3
"""Import manually transcribed official session result tables.

This keeps screenshot/manual backfills reproducible: the source rows live in
DataSeeds/manual_session_details.json, then this script merges them into the
same normalized OpenF1-compatible tables used by Race Detail.
"""

from __future__ import annotations

import datetime as dt
import json
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
MANUAL_INPUT = DATA_SEEDS / "manual_session_details.json"
NORMALIZED_DIR = DATA_SEEDS / "openf1" / "normalized"
MANIFEST_PATH = DATA_SEEDS / "manual_session_details_manifest.json"


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def merge_by_id(existing: list[dict[str, Any]], incoming: list[dict[str, Any]], *, replace: bool) -> list[dict[str, Any]]:
    merged = {item["id"]: item for item in existing if isinstance(item, dict) and item.get("id")}
    for item in incoming:
        if replace or item["id"] not in merged:
            merged[item["id"]] = item
    return sorted(merged.values(), key=lambda item: item["id"])


def source_record(session: dict[str, Any], retrieved_at: str) -> dict[str, Any]:
    return {
        "id": session["sourceId"],
        "name": session.get("sourceName") or f"Formula1.com {session['sessionId']} Session Result",
        "url": session.get("sourceUrl"),
        "retrievedAt": retrieved_at,
        "trustLevel": "official-reference",
        "notes": session.get("notes") or "Manual official session result backfill for PITLINE Race Detail.",
    }


def split_name(full_name: str) -> tuple[str | None, str | None]:
    pieces = full_name.split(" ", 1)
    if not pieces:
        return None, None
    if len(pieces) == 1:
        return pieces[0], pieces[0]
    return pieces[0], pieces[1]


def roster_row(session: dict[str, Any], row: dict[str, Any]) -> dict[str, Any]:
    first_name, last_name = split_name(row["driverName"])
    broadcast_name = row["driverName"].upper()
    if first_name and last_name:
        broadcast_name = f"{first_name[:1]} {last_name}".upper()
    return {
        "id": f"{session['sessionId']}-driver-{row['driverNumber']}",
        "raceSessionId": session["sessionId"],
        "raceWeekendId": session["raceWeekendId"],
        "sessionKey": session["sessionKey"],
        "meetingKey": session.get("meetingKey"),
        "driverNumber": row["driverNumber"],
        "nameAcronym": row.get("code"),
        "fullName": row["driverName"],
        "firstName": first_name,
        "lastName": last_name,
        "broadcastName": broadcast_name,
        "teamName": row.get("teamName"),
        "teamColour": None,
        "headshotUrl": None,
        "sourceId": session["sourceId"],
    }


def result_duration(row: dict[str, Any]) -> str | None:
    if "duration" in row:
        return row.get("duration")
    q_values = [row.get("q1"), row.get("q2"), row.get("q3")]
    if any(value for value in q_values):
        return json.dumps(q_values, ensure_ascii=False, separators=(",", ":"))
    return None


def result_row(session: dict[str, Any], row: dict[str, Any], index: int) -> dict[str, Any]:
    return {
        "id": f"{session['sessionId']}-result-{row['driverNumber']}-{index}",
        "raceSessionId": session["sessionId"],
        "raceWeekendId": session["raceWeekendId"],
        "sessionKey": session["sessionKey"],
        "meetingKey": session.get("meetingKey"),
        "driverNumber": row["driverNumber"],
        "position": row.get("position"),
        "duration": result_duration(row),
        "gapToLeader": row.get("gapToLeader"),
        "lapsCompleted": row.get("laps"),
        "dnf": 0,
        "dns": 0,
        "dsq": 0,
        "sourceId": session["sourceId"],
    }


def main() -> int:
    payload = read_json(MANUAL_INPUT, {})
    sessions = payload.get("sessions", [])
    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")

    incoming_results: list[dict[str, Any]] = []
    incoming_rosters: list[dict[str, Any]] = []
    incoming_sources: list[dict[str, Any]] = []

    for session in sessions:
        incoming_sources.append(source_record(session, retrieved_at))
        for index, row in enumerate(session.get("rows", [])):
            incoming_results.append(result_row(session, row, index))
            incoming_rosters.append(roster_row(session, row))

    sources_path = DATA_SEEDS / "catalog" / "data_sources.json"
    results_path = NORMALIZED_DIR / "session_results.json"
    rosters_path = NORMALIZED_DIR / "session_driver_rosters.json"

    write_json(sources_path, merge_by_id(read_json(sources_path, []), incoming_sources, replace=True))
    write_json(results_path, merge_by_id(read_json(results_path, []), incoming_results, replace=True))
    write_json(rosters_path, merge_by_id(read_json(rosters_path, []), incoming_rosters, replace=False))

    manifest = {
        "retrievedAt": retrieved_at,
        "source": str(MANUAL_INPUT.relative_to(ROOT)),
        "sessions": [
            {
                "sessionId": session["sessionId"],
                "sourceUrl": session.get("sourceUrl"),
                "rows": len(session.get("rows", [])),
            }
            for session in sessions
        ],
        "sessionResults": len(incoming_results),
        "driverRosters": len(incoming_rosters),
        "dataSources": len(incoming_sources),
    }
    write_json(MANIFEST_PATH, manifest)
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
