#!/usr/bin/env python3
"""Reconstruct an OpenF1 session as MQTT-shaped NDJSON from REST endpoints.

Use this when:
  * a live capture missed because the orchestrator was down or auth-blocked
  * a user wants to replay a past session that we never captured locally

The output NDJSON matches what Scripts/openf1_live_gateway.py would have
produced if it had been online during the session, so the existing
Scripts/accumulate_openf1_live_state.py can consume it unchanged and
synthesize a PitlineLiveState.current.json with the correct race
identity, drivers, lap counts, and standings.

Also writes a per-session seed state JSON (drivers + race identity)
to feed the accumulator's --seed-state flag, so output is no longer
locked to the bundled Japan sample.

Stdlib + .env.openf1 only. paho-mqtt is not required (REST only).
"""

from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterable

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from openf1_client import (  # noqa: E402
    OpenF1Error,
    config_from_environment,
    obtain_access_token,
)


REST_TOPICS = [
    # (topic name in MQTT, REST path, default time-key field for sorting)
    ("v1/sessions", "v1/sessions", "date_start"),
    ("v1/drivers", "v1/drivers", None),
    ("v1/weather", "v1/weather", "date"),
    ("v1/laps", "v1/laps", "date_start"),
    ("v1/position", "v1/position", "date"),
    ("v1/intervals", "v1/intervals", "date"),
    ("v1/stints", "v1/stints", None),
    ("v1/pit", "v1/pit", "date"),
    ("v1/overtakes", "v1/overtakes", "date"),
    ("v1/race_control", "v1/race_control", "date"),
]


def fetch_json(path: str, params: dict[str, Any], token: str, timeout: int = 30) -> Any:
    query = "&".join(f"{k}={v}" for k, v in params.items())
    url = f"https://api.openf1.org/{path}?{query}"
    req = urllib.request.Request(
        url,
        headers={
            "Accept": "application/json",
            "Authorization": f"Bearer {token}",
            "User-Agent": "PITLINE-harvest/0.1",
        },
    )
    with urllib.request.urlopen(req, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


def harvest_topic(topic: str, path: str, time_key: str | None,
                  session_key: int, token: str,
                  request_delay: float, max_retries: int = 5) -> list[dict[str, Any]]:
    backoff = 1.0
    for attempt in range(1, max_retries + 1):
        try:
            rows = fetch_json(path, {"session_key": session_key}, token)
            break
        except urllib.error.HTTPError as error:
            if error.code in (429, 503) and attempt < max_retries:
                time.sleep(backoff)
                backoff *= 2
                continue
            raise OpenF1Error(f"{topic} fetch failed: HTTP {error.code}") from error
        except urllib.error.URLError as error:
            if attempt < max_retries:
                time.sleep(backoff)
                backoff *= 2
                continue
            raise OpenF1Error(f"{topic} fetch failed: {error}") from error
    if not isinstance(rows, list):
        return []
    if time_key:
        rows.sort(key=lambda row: row.get(time_key) or "")
    time.sleep(request_delay)
    return rows


def to_ndjson_row(topic: str, payload: dict[str, Any]) -> dict[str, Any]:
    received_at = (
        payload.get("date")
        or payload.get("date_start")
        or payload.get("date_end")
        or datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")
    )
    if isinstance(received_at, str) and received_at.endswith("+00:00"):
        received_at = received_at.replace("+00:00", "Z")
    return {"receivedAt": received_at, "topic": topic, "payload": payload}


def build_seed_state(session: dict[str, Any], drivers: list[dict[str, Any]]) -> dict[str, Any]:
    """Build a PitlineLiveState seed for the accumulator's --seed-state.

    Provides race identity (year, round, raceId, name, sessionName, status)
    and driver name lookup (driver_number → first/last/team).
    Standings start as a placeholder; the accumulator fills positions
    from v1/position messages.
    """
    country = (session.get("country_name") or "").strip()
    session_name = session.get("session_name") or "Race"
    year = session.get("year") or 2026
    location = (session.get("location") or "").strip()
    race_label = country or location or "Race"
    # Accumulator only reads driver identity from seed.standings[]
    # (driverNumber + driverName + teamName). Pre-populate one entry per
    # driver so v1/position messages get resolved to names. Position is
    # placeholder; the accumulator overwrites it from real messages.
    seed_standings: list[dict[str, Any]] = []
    for index, d in enumerate(drivers, start=1):
        number = d.get("driver_number")
        if number is None:
            continue
        seed_standings.append({
            "position": index,
            "driverNumber": number,
            "driverName": d.get("full_name") or d.get("broadcast_name") or f"#{number}",
            "teamName": d.get("team_name"),
            "tyreCompound": None,
            "lapsCompleted": None,
            "gapToLeader": None,
            "interval": None,
            "status": None,
            "pitStops": None,
        })
    return {
        "schemaVersion": "pitline-live-state-v0",
        "generatedAt": datetime.now(timezone.utc).isoformat().replace("+00:00", "Z"),
        "source": {
            "kind": "openf1-rest-harvest",
            "transport": "rest-historical",
            "meetingKey": session.get("meeting_key"),
            "sessionKey": session.get("session_key"),
            "raceSessionId": f"{year}-{slugify(country or location)}-{session_name.lower()}",
        },
        "race": {
            "year": year,
            "round": session.get("__round"),
            "raceId": slugify(country or location),
            "rawRaceId": f"{year}-{slugify(country or location)}",
            "name": race_label,
            "circuitId": slugify(session.get("circuit_short_name") or location),
            "sessionName": session_name,
            "status": "liveReplay",
        },
        "clock": {
            "state": "chequered",
            "lap": None,
            "totalLaps": session.get("__total_laps"),
            "flagState": None,
            "lastUpdatedAt": session.get("date_end"),
        },
        "standings": seed_standings,
    }


def slugify(value: str | None) -> str:
    if not value:
        return "unknown"
    out = []
    for ch in value.strip().lower():
        if ch.isalnum():
            out.append(ch)
        elif ch in (" ", "-", "_"):
            out.append("-")
    slug = "".join(out).strip("-") or "unknown"
    return slug


def harvest(session_key: int, output_dir: Path, request_delay: float) -> dict[str, Any]:
    cfg = config_from_environment()
    if cfg.access_token:
        token = cfg.access_token
    else:
        if not cfg.username or not cfg.password:
            raise OpenF1Error(
                "Missing OPENF1_USERNAME or OPENF1_PASSWORD; set them in .env.openf1.")
        token = obtain_access_token(cfg)["access_token"]

    output_dir.mkdir(parents=True, exist_ok=True)
    ndjson_path = output_dir / f"openf1_session_{session_key}.ndjson"
    seed_path = output_dir / f"PitlineLiveState.seed_{session_key}.json"
    summary_path = output_dir / f"harvest_{session_key}.summary.json"

    # 1. Fetch session metadata first so we can build the seed.
    sessions = harvest_topic("v1/sessions", "v1/sessions", "date_start",
                             session_key, token, request_delay)
    if not sessions:
        raise OpenF1Error(f"OpenF1 returned no session metadata for session_key={session_key}")
    session_info = sessions[0]

    # 1b. Best-effort: fetch the meeting record for the round number.
    # /v1/sessions doesn't expose round, but /v1/meetings might. If it
    # fails or returns nothing, leave round as null in the seed.
    try:
        meetings = fetch_json("v1/meetings",
                              {"meeting_key": session_info.get("meeting_key")}, token)
        if isinstance(meetings, list) and meetings:
            meeting_info = meetings[0]
            for key in ("meeting_round", "round_number", "round"):
                if meeting_info.get(key) is not None:
                    session_info["__round"] = meeting_info[key]
                    break
        time.sleep(request_delay)
    except (urllib.error.HTTPError, urllib.error.URLError, OSError):
        pass

    # 2. Fetch drivers (used for seed lookup; not normally streamed via MQTT
    #    but useful for accumulator name resolution).
    drivers = harvest_topic("v1/drivers", "v1/drivers", None,
                            session_key, token, request_delay)

    # 2b. Best-effort: pull the official session result so we know the
    # winner's `number_of_laps`. For a completed race this is the
    # canonical total-lap count and far more reliable than scanning the
    # streaming `v1/laps` rows.
    try:
        results = fetch_json("v1/session_result", {"session_key": session_key}, token)
        if isinstance(results, list) and results:
            winner = next((r for r in results if r.get("position") == 1), results[0])
            laps_total = winner.get("number_of_laps")
            if isinstance(laps_total, int) and laps_total > 0:
                session_info["__total_laps"] = laps_total
        time.sleep(request_delay)
    except (urllib.error.HTTPError, urllib.error.URLError, OSError):
        pass

    # 3. Fetch every other topic. Aggregate counts.
    counts: dict[str, int] = {"v1/sessions": len(sessions), "v1/drivers": len(drivers)}
    rows_by_topic: dict[str, list[dict[str, Any]]] = {
        "v1/sessions": sessions,
        "v1/drivers": drivers,
    }
    for topic, path, time_key in REST_TOPICS:
        if topic in rows_by_topic:
            continue
        rows = harvest_topic(topic, path, time_key, session_key, token, request_delay)
        rows_by_topic[topic] = rows
        counts[topic] = len(rows)

    # 4. Stream into NDJSON, sorted by best-effort timestamp.
    flat: list[tuple[str, str, dict[str, Any]]] = []
    for topic, rows in rows_by_topic.items():
        if topic == "v1/drivers":
            # Drivers list isn't an MQTT topic; the accumulator already
            # gets driver identity from the seed state. Skip writing them
            # as fake MQTT events.
            continue
        for row in rows:
            ts = (
                row.get("date")
                or row.get("date_start")
                or row.get("date_end")
                or session_info.get("date_start")
                or "1970-01-01T00:00:00Z"
            )
            flat.append((ts, topic, row))
    flat.sort(key=lambda r: r[0])

    with ndjson_path.open("w", encoding="utf-8") as f:
        # Synthetic gateway_started so accumulator/inspectors recognize this
        # as a fully-formed capture.
        f.write(json.dumps({
            "receivedAt": session_info.get("date_start") or "1970-01-01T00:00:00Z",
            "event": "gateway_started",
            "payload": {
                "topics": [t for t, _, _ in REST_TOPICS if t != "v1/drivers"],
                "startedAt": session_info.get("date_start"),
                "source": "rest-harvest",
                "sessionKey": session_key,
            },
        }, ensure_ascii=False) + "\n")
        for ts, topic, row in flat:
            f.write(json.dumps(to_ndjson_row(topic, row), ensure_ascii=False, separators=(",", ":")) + "\n")
        f.write(json.dumps({
            "receivedAt": session_info.get("date_end") or "1970-01-01T00:00:00Z",
            "event": "gateway_stopped",
            "payload": {"messageCount": len(flat), "source": "rest-harvest"},
        }, ensure_ascii=False) + "\n")

    seed_state = build_seed_state(session_info, drivers)
    seed_path.write_text(json.dumps(seed_state, ensure_ascii=False, indent=2), encoding="utf-8")

    summary = {
        "session_key": session_key,
        "session_name": session_info.get("session_name"),
        "country_name": session_info.get("country_name"),
        "date_start": session_info.get("date_start"),
        "date_end": session_info.get("date_end"),
        "messageCount": len(flat),
        "topicCounts": counts,
        "outputs": {
            "ndjson": str(ndjson_path.relative_to(ROOT)) if str(ndjson_path).startswith(str(ROOT)) else str(ndjson_path),
            "seed_state": str(seed_path.relative_to(ROOT)) if str(seed_path).startswith(str(ROOT)) else str(seed_path),
        },
    }
    summary_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    return summary


def main() -> int:
    parser = argparse.ArgumentParser(description="Harvest a completed OpenF1 session as MQTT-shaped NDJSON for replay.")
    parser.add_argument("session_key", type=int, help="OpenF1 session_key (e.g. 11280 for Miami 2026 Race).")
    parser.add_argument("--output-dir", type=Path,
                        default=ROOT / "DataSeeds" / "openf1" / "live" / "archive",
                        help="Directory under which to write <session_key> archive files.")
    parser.add_argument("--delay", type=float, default=0.2,
                        help="Seconds to sleep between REST calls (rate-limit defense). Default 0.2.")
    args = parser.parse_args()

    target_dir = args.output_dir / str(args.session_key)
    try:
        summary = harvest(args.session_key, target_dir, args.delay)
        print(json.dumps(summary, ensure_ascii=False, indent=2))
        return 0
    except OpenF1Error as error:
        print(f"harvest failed: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
