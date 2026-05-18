#!/usr/bin/env python3
"""Validate Canada 2026 race-scoped live readiness without network access."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
TMP = Path("/private/tmp/pitline_canada_live_readiness")
SEED = TMP / "PitlineLiveState.seed_11291.json"
NDJSON = TMP / "openf1_canada_11291.synthetic.ndjson"
STATE = TMP / "PitlineLiveState.current.json"
APP_PAYLOAD = TMP / "PitlineLiveApi.current.json"

CANADA_SESSION_KEY = 11291
CANADA_MEETING_KEY = 1285
CANADA_RACE_ID = "canada"
CANADA_RACE_SESSION_ID = "2026-canada-race"


def read_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def run(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [sys.executable, *args],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )


def check(name: str, ok: bool, detail: Any) -> dict[str, Any]:
    return {"name": name, "ok": ok, "detail": detail}


def write_synthetic_ndjson() -> None:
    TMP.mkdir(parents=True, exist_ok=True)
    rows = [
        {
            "topic": "v1/sessions",
            "receivedAt": "2026-05-24T20:00:00Z",
            "payload": {
                "meeting_key": CANADA_MEETING_KEY,
                "session_key": CANADA_SESSION_KEY,
                "session_name": "Race",
                "session_status": "started",
                "date_start": "2026-05-24T20:00:00Z",
            },
        },
        {
            "topic": "v1/position",
            "receivedAt": "2026-05-24T20:01:00Z",
            "payload": {
                "meeting_key": CANADA_MEETING_KEY,
                "session_key": CANADA_SESSION_KEY,
                "driver_number": 12,
                "position": 1,
                "date": "2026-05-24T20:01:00Z",
            },
        },
        {
            "topic": "v1/intervals",
            "receivedAt": "2026-05-24T20:01:20Z",
            "payload": {
                "meeting_key": CANADA_MEETING_KEY,
                "session_key": CANADA_SESSION_KEY,
                "driver_number": 12,
                "gap_to_leader": 0,
                "interval": None,
                "date": "2026-05-24T20:01:20Z",
            },
        },
        {
            "topic": "v1/laps",
            "receivedAt": "2026-05-24T20:02:00Z",
            "payload": {
                "meeting_key": CANADA_MEETING_KEY,
                "session_key": CANADA_SESSION_KEY,
                "driver_number": 12,
                "lap_number": 1,
                "date": "2026-05-24T20:02:00Z",
            },
        },
        {
            "topic": "v1/weather",
            "receivedAt": "2026-05-24T20:02:10Z",
            "payload": {
                "meeting_key": CANADA_MEETING_KEY,
                "session_key": CANADA_SESSION_KEY,
                "air_temperature": 21.4,
                "track_temperature": 34.2,
                "humidity": 55,
                "rainfall": 0,
                "wind_speed": 2.1,
                "date": "2026-05-24T20:02:10Z",
            },
        },
        {
            "topic": "v1/race_control",
            "receivedAt": "2026-05-24T20:02:30Z",
            "payload": {
                "meeting_key": CANADA_MEETING_KEY,
                "session_key": CANADA_SESSION_KEY,
                "_id": 11291001,
                "category": "Flag",
                "message": "GREEN LIGHT - PIT EXIT OPEN",
                "flag": "GREEN",
                "date": "2026-05-24T20:02:30Z",
            },
        },
    ]
    NDJSON.write_text(
        "\n".join(json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in rows) + "\n",
        encoding="utf-8",
    )


def main() -> int:
    checks: list[dict[str, Any]] = []
    snapshot = read_json(ROOT / "DataSeeds/build/PitlineSnapshot.2026.json")
    races = snapshot.get("races", [])
    canada = next((race for race in races if race.get("id") == CANADA_RACE_ID), None)
    checks.extend([
        check("snapshot.canada.exists", canada is not None, canada),
        check("snapshot.canada.raceStartAt", canada and canada.get("raceStartAt") == "2026-05-24T20:00:00Z", canada.get("raceStartAt") if canada else None),
        check("snapshot.canada.totalLaps", canada and any(stat.get("label") == "比赛圈数" and stat.get("value") == "70" for stat in canada.get("stats", [])), canada.get("stats") if canada else None),
    ])

    sessions = read_json(ROOT / "DataSeeds/openf1/metadata/sessions.2026.json")
    session = next((row for row in sessions if row.get("session_key") == CANADA_SESSION_KEY), None)
    checks.extend([
        check("openf1.session.11291.exists", session is not None, session),
        check("openf1.session.11291.meeting", session and session.get("meeting_key") == CANADA_MEETING_KEY, session.get("meeting_key") if session else None),
        check("openf1.session.11291.start", session and session.get("date_start") == "2026-05-24T20:00:00+00:00", session.get("date_start") if session else None),
    ])

    seed_result = run(
        "Scripts/pitline_live_auto.py",
        "seed",
        str(CANADA_SESSION_KEY),
        "--status",
        "live",
        "--output",
        str(SEED),
    )
    checks.append(check("seed.command", seed_result.returncode == 0, {
        "stdout": seed_result.stdout.strip(),
        "stderr": seed_result.stderr.strip(),
    }))

    seed = read_json(SEED) if SEED.is_file() else {}
    checks.extend([
        check("seed.raceId", seed.get("race", {}).get("raceId") == CANADA_RACE_ID, seed.get("race")),
        check("seed.source.sessionKey", seed.get("source", {}).get("sessionKey") == CANADA_SESSION_KEY, seed.get("source")),
        check("seed.source.meetingKey", seed.get("source", {}).get("meetingKey") == CANADA_MEETING_KEY, seed.get("source")),
        check("seed.source.raceSessionId", seed.get("source", {}).get("raceSessionId") == CANADA_RACE_SESSION_ID, seed.get("source")),
        check("seed.clock.totalLaps", seed.get("clock", {}).get("totalLaps") == 70, seed.get("clock")),
        check("seed.identity.notJapanSample", "PitlineLiveState.sample.json" not in seed.get("source", {}).get("identitySeed", ""), seed.get("source")),
    ])

    write_synthetic_ndjson()
    accumulate_result = run(
        "Scripts/accumulate_openf1_live_state.py",
        "--input",
        str(NDJSON),
        "--seed-state",
        str(SEED),
        "--output",
        str(STATE),
        "--generated-at",
        "2026-05-24T20:03:00Z",
        "--now",
        "2026-05-24T20:03:00Z",
    )
    checks.append(check("accumulator.command", accumulate_result.returncode == 0, {
        "stdout": accumulate_result.stdout.strip(),
        "stderr": accumulate_result.stderr.strip(),
    }))

    state = read_json(STATE) if STATE.is_file() else {}
    checks.extend([
        check("state.raceId", state.get("race", {}).get("raceId") == CANADA_RACE_ID, state.get("race")),
        check("state.source.sessionKey", state.get("source", {}).get("sessionKey") == str(CANADA_SESSION_KEY), state.get("source")),
        check("state.source.accepted", state.get("source", {}).get("acceptedMessages") == 6, state.get("source")),
        check("state.source.ignored", state.get("source", {}).get("ignoredMessages") == 0, state.get("source")),
        check("state.clock.lap", state.get("clock", {}).get("lap") == 1, state.get("clock")),
        check("state.clock.totalLaps", state.get("clock", {}).get("totalLaps") == 70, state.get("clock")),
        check("state.flag", state.get("clock", {}).get("flagState") == "GREEN", state.get("clock")),
    ])

    emit_result = run(
        "Scripts/serve_pitline_live_state.py",
        "--state",
        str(STATE),
        "--emit-sample",
        "--output",
        str(APP_PAYLOAD),
        "--generated-at",
        "2026-05-24T20:03:10Z",
    )
    checks.append(check("api.emitSample.command", emit_result.returncode == 0, {
        "stdout": emit_result.stdout.strip(),
        "stderr": emit_result.stderr.strip(),
    }))

    payload = read_json(APP_PAYLOAD) if APP_PAYLOAD.is_file() else {}
    checks.extend([
        check("api.schema", payload.get("schemaVersion") == "pitline-live-api-v0", payload.get("schemaVersion")),
        check("api.openF1DirectFalse", payload.get("source", {}).get("openF1Direct") is False, payload.get("source")),
        check("api.raceId", payload.get("race", {}).get("raceId") == CANADA_RACE_ID, payload.get("race")),
        check("api.statusLive", payload.get("race", {}).get("status") == "live", payload.get("race")),
        check("api.topStandings", len(payload.get("topStandings", [])) >= 1, payload.get("topStandings")),
        check("api.latestEvent.green", payload.get("latestEvent", {}).get("flag") == "GREEN", payload.get("latestEvent")),
    ])

    ok = all(item["ok"] for item in checks)
    print(json.dumps({
        "phase": "canada-live-readiness",
        "ok": ok,
        "artifacts": {
            "seed": str(SEED),
            "state": str(STATE),
            "appPayload": str(APP_PAYLOAD),
        },
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
