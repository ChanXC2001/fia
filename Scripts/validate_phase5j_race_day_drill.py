#!/usr/bin/env python3
"""Run the Phase 5J-5 race-day deterministic drill.

Phase 5J-5 is the last local proof before relying on PITLINE during a race:

* verify the target race/session window across IDLE, PRE_LIVE, LIVE,
  close-buffer, and post-close instants;
* reuse the Phase 5J-4 strict runtime health gate;
* materialize a race-scoped dynamic live seed;
* replay synthetic target-session messages plus one wrong-session message;
* prove the app-facing Live API payload remains race-scoped and hides
  OpenF1 internals from SwiftUI.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import subprocess
import sys
import time
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
BUILD_DIR = DATA_SEEDS / "build"
OPENF1_DIR = DATA_SEEDS / "openf1"
TMP = Path("/private/tmp/pitline_phase5j_race_day_drill")
DEFAULT_MANIFEST = DATA_SEEDS / "phase5j_race_day_drill_manifest.json"


def now_utc() -> dt.datetime:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0)


def parse_time(value: Any) -> dt.datetime | None:
    if not value:
        return None
    text = str(value).replace("Z", "+00:00")
    try:
        parsed = dt.datetime.fromisoformat(text)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=dt.timezone.utc)
    return parsed.astimezone(dt.timezone.utc).replace(microsecond=0)


def iso(value: dt.datetime) -> str:
    return value.astimezone(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def tail(text: str, limit: int = 4000) -> str:
    return text if len(text) <= limit else text[-limit:]


def run_step(name: str, command: list[str]) -> dict[str, Any]:
    started = time.monotonic()
    completed = subprocess.run(
        command,
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return {
        "name": name,
        "command": command,
        "returncode": completed.returncode,
        "durationSeconds": round(time.monotonic() - started, 3),
        "stdoutTail": tail(completed.stdout),
        "stderrTail": tail(completed.stderr),
        "ok": completed.returncode == 0,
    }


def check(name: str, ok: bool, detail: Any, *, severity: str = "blocker") -> dict[str, Any]:
    return {
        "name": name,
        "status": "pass" if ok else "fail",
        "severity": severity,
        "detail": detail,
    }


def info(name: str, detail: Any) -> dict[str, Any]:
    return {"name": name, "status": "pass", "severity": "info", "detail": detail}


def find_target_race(snapshot: dict[str, Any], race_id: str | None) -> dict[str, Any] | None:
    races = snapshot.get("races", [])
    if not isinstance(races, list):
        return None
    if race_id:
        season_year = str(snapshot.get("season", {}).get("year", ""))
        normalized = race_id.removeprefix(f"{season_year}-")
        return next((race for race in races if race.get("id") in {race_id, normalized}), None)
    next_race = next((race for race in races if race.get("status") == "next"), None)
    if next_race:
        return next_race
    upcoming = [
        race for race in races
        if race.get("status") in {"upcoming", "live"} and parse_time(race.get("raceStartAt")) is not None
    ]
    upcoming.sort(key=lambda race: parse_time(race.get("raceStartAt")) or dt.datetime.max.replace(tzinfo=dt.timezone.utc))
    return upcoming[0] if upcoming else None


def find_local_race_session(year: int, race: dict[str, Any], session_type: str) -> dict[str, Any] | None:
    race_id = str(race.get("rawId") or race.get("id") or "")
    if not race_id.startswith(f"{year}-"):
        race_id = f"{year}-{race_id}"
    sessions = read_json(DATA_SEEDS / "seasons" / str(year) / "race_sessions.json", [])
    if not isinstance(sessions, list):
        return None
    return next(
        (
            row for row in sessions
            if row.get("raceWeekendId") == race_id
            and str(row.get("sessionType") or "").upper() == session_type.upper()
        ),
        None,
    )


def find_openf1_session(year: int, session_key: Any) -> dict[str, Any] | None:
    sessions = read_json(OPENF1_DIR / "metadata" / f"sessions.{year}.json", [])
    if not isinstance(sessions, list):
        return None
    key_text = str(session_key)
    return next((row for row in sessions if str(row.get("session_key")) == key_text), None)


def extract_planned_state(report: dict[str, Any]) -> dict[str, Any] | None:
    for item in report.get("checks", []):
        if item.get("name") == "planned.liveWindow" and isinstance(item.get("detail"), dict):
            return item["detail"]
    return None


def write_synthetic_ndjson(path: Path,
                           *,
                           meeting_key: int,
                           session_key: int,
                           wrong_session_key: int,
                           start_at: dt.datetime) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    rows = [
        {
            "topic": "v1/sessions",
            "receivedAt": iso(start_at),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": session_key,
                "session_name": "Race",
                "session_status": "started",
                "date_start": iso(start_at),
            },
        },
        {
            "topic": "v1/position",
            "receivedAt": iso(start_at + dt.timedelta(seconds=60)),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": session_key,
                "driver_number": 12,
                "position": 1,
                "date": iso(start_at + dt.timedelta(seconds=60)),
            },
        },
        {
            "topic": "v1/intervals",
            "receivedAt": iso(start_at + dt.timedelta(seconds=80)),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": session_key,
                "driver_number": 12,
                "gap_to_leader": 0,
                "interval": None,
                "date": iso(start_at + dt.timedelta(seconds=80)),
            },
        },
        {
            "topic": "v1/race_control",
            "receivedAt": iso(start_at + dt.timedelta(seconds=90)),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": wrong_session_key,
                "_id": 999999,
                "category": "Flag",
                "message": "RED FLAG - WRONG SESSION",
                "flag": "RED",
                "date": iso(start_at + dt.timedelta(seconds=90)),
            },
        },
        {
            "topic": "v1/laps",
            "receivedAt": iso(start_at + dt.timedelta(seconds=120)),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": session_key,
                "driver_number": 12,
                "lap_number": 1,
                "date": iso(start_at + dt.timedelta(seconds=120)),
            },
        },
        {
            "topic": "v1/weather",
            "receivedAt": iso(start_at + dt.timedelta(seconds=130)),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": session_key,
                "air_temperature": 21.4,
                "track_temperature": 34.2,
                "humidity": 55,
                "rainfall": 0,
                "wind_speed": 2.1,
                "date": iso(start_at + dt.timedelta(seconds=130)),
            },
        },
        {
            "topic": "v1/race_control",
            "receivedAt": iso(start_at + dt.timedelta(seconds=150)),
            "payload": {
                "meeting_key": meeting_key,
                "session_key": session_key,
                "_id": 11291001,
                "category": "Flag",
                "message": "GREEN LIGHT - PIT EXIT OPEN",
                "flag": "GREEN",
                "date": iso(start_at + dt.timedelta(seconds=150)),
            },
        },
    ]
    path.write_text(
        "\n".join(json.dumps(row, ensure_ascii=False, separators=(",", ":")) for row in rows) + "\n",
        encoding="utf-8",
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Phase 5J-5 race-day deterministic drill.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--race-id", help="Target race id. Defaults to snapshot race with status=next.")
    parser.add_argument("--session-type", default="RACE")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--skip-runtime-health", action="store_true")
    parser.add_argument("--report", type=Path)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    args = parser.parse_args()

    TMP.mkdir(parents=True, exist_ok=True)
    report_path = args.report or (OPENF1_DIR / f"phase5j_race_day_drill.{args.year}.json")
    started_at = now_utc()
    checks: list[dict[str, Any]] = []
    steps: list[dict[str, Any]] = []

    snapshot_path = BUILD_DIR / f"PitlineSnapshot.{args.year}.json"
    snapshot = read_json(snapshot_path, {})
    race = find_target_race(snapshot, args.race_id)
    checks.append(check("snapshot.exists", snapshot_path.is_file(), relative(snapshot_path)))
    checks.append(check("snapshot.targetRace.exists", race is not None, args.race_id or "status=next"))

    race_session: dict[str, Any] | None = None
    openf1_session: dict[str, Any] | None = None
    session_key: Any = None
    meeting_key: Any = None
    start_at: dt.datetime | None = None
    end_at: dt.datetime | None = None
    if race:
        race_session = find_local_race_session(args.year, race, args.session_type)
        checks.append(info("target.race", {
            "id": race.get("id"),
            "rawId": race.get("rawId"),
            "name": race.get("name"),
            "status": race.get("status"),
            "raceStartAt": race.get("raceStartAt"),
        }))
        checks.append(check("localRaceSession.exists", race_session is not None, args.session_type))
    if race_session:
        session_key = race_session.get("sessionKey")
        start_at = parse_time(race_session.get("startAt"))
        end_at = parse_time(race_session.get("endAt"))
        checks.append(check("localRaceSession.sessionKey", bool(session_key), session_key))
        checks.append(check("localRaceSession.startAt", start_at is not None, race_session.get("startAt")))
        checks.append(check("localRaceSession.endAt", end_at is not None, race_session.get("endAt")))
        openf1_session = find_openf1_session(args.year, session_key)
        checks.append(check("openf1.session.exists", openf1_session is not None, session_key))
    if openf1_session:
        meeting_key = openf1_session.get("meeting_key")
        openf1_start = parse_time(openf1_session.get("date_start"))
        openf1_end = parse_time(openf1_session.get("date_end"))
        checks.append(check("openf1.session.startMatchesLocal", openf1_start == start_at, {
            "local": iso(start_at) if start_at else None,
            "openf1": iso(openf1_start) if openf1_start else None,
        }))
        checks.append(check("openf1.session.endMatchesLocal", openf1_end == end_at, {
            "local": iso(end_at) if end_at else None,
            "openf1": iso(openf1_end) if openf1_end else None,
        }))

    if start_at and end_at:
        pre_live_at = start_at - dt.timedelta(minutes=10)
        close_at = end_at + dt.timedelta(minutes=30)
        drill_instants = [
            ("idle_t_minus_11", pre_live_at - dt.timedelta(seconds=60), "IDLE"),
            ("pre_live_open_t_minus_10", pre_live_at, "PRE_LIVE"),
            ("pre_live_t_minus_5", start_at - dt.timedelta(minutes=5), "PRE_LIVE"),
            ("live_start_exact", start_at, "LIVE"),
            ("live_t_plus_3", start_at + dt.timedelta(minutes=3), "LIVE"),
            ("end_plus_30_close", close_at, "LIVE"),
            ("post_close", close_at + dt.timedelta(seconds=60), "IDLE"),
        ]
        checks.append(info("planned.raceDayWindow", {
            "preLiveAt": iso(pre_live_at),
            "startAt": iso(start_at),
            "endAt": iso(end_at),
            "closeAt": iso(close_at),
            "instants": [
                {"name": name, "now": iso(moment), "expectedState": expected}
                for name, moment, expected in drill_instants
            ],
        }))
        for name, moment, expected in drill_instants:
            ops_report = TMP / f"phase5j_ops_{name}.json"
            ops_manifest = TMP / f"phase5j_ops_{name}.manifest.json"
            command = [
                sys.executable,
                "Scripts/validate_phase5j_race_weekend_ops.py",
                "--year",
                str(args.year),
                "--session-type",
                args.session_type,
                "--host",
                args.host,
                "--port",
                str(args.port),
                "--now",
                iso(moment),
                "--report",
                str(ops_report),
                "--manifest",
                str(ops_manifest),
            ]
            if race:
                command.extend(["--race-id", str(race.get("id"))])
            step = run_step(f"ops_window_{name}", command)
            steps.append(step)
            checks.append(check(f"opsWindow.{name}.command", step["ok"], {
                "returncode": step["returncode"],
                "report": relative(ops_report),
                "stderrTail": step["stderrTail"],
            }))
            ops_payload = read_json(ops_report, {})
            planned = extract_planned_state(ops_payload) or {}
            checks.append(check(f"raceDayWindow.{name}", planned.get("state") == expected, {
                "expected": expected,
                "actual": planned.get("state"),
                "now": iso(moment),
                "report": relative(ops_report),
            }))

    orchestrator_source = (ROOT / "Scripts" / "pitline_live_auto.py").read_text(encoding="utf-8")
    checks.extend([
        check(
            "capturePolicy.localScheduleDefault",
            "return self.local_capture_session()" in orchestrator_source
            and "schedule_source=\"local-metadata\"" in orchestrator_source,
            "auto/probe default uses local metadata instead of OpenF1 network schedule",
        ),
        check(
            "capturePolicy.raceSessionNameOnly",
            "return session_name == \"race\"" in orchestrator_source,
            "default Race capture excludes Sprint rows whose OpenF1 session_type is also Race",
        ),
        check(
            "capturePolicy.preLivePulseEveryTwoMinutes",
            "PRE_LIVE_TICK_SECONDS = 120" in orchestrator_source
            and "mode=\"pre_live_pulse\"" in orchestrator_source
            and "PRE_LIVE_CAPTURE_SECONDS" in orchestrator_source,
            "PRE_LIVE starts short capture pulses every two minutes",
        ),
        check(
            "capturePolicy.liveContinuous",
            "mode=\"live\"" in orchestrator_source
            and "duration_seconds=PRE_LIVE_CAPTURE_SECONDS" in orchestrator_source,
            "LIVE replaces PRE_LIVE pulse mode with continuous gateway mode",
        ),
        check(
            "capturePolicy.networkScheduleManualOnly",
            "--network-schedule" in orchestrator_source
            and "openf1-network" in orchestrator_source,
            "OpenF1 network schedule probe is explicit, not the default auto path",
        ),
    ])

    if not args.skip_runtime_health:
        runtime_report = TMP / f"phase5j_runtime_health.{args.year}.json"
        runtime_manifest = TMP / f"phase5j_runtime_health.{args.year}.manifest.json"
        command = [
            sys.executable,
            "Scripts/validate_phase5j_runtime_health.py",
            "--year",
            str(args.year),
            "--session-type",
            args.session_type,
            "--host",
            args.host,
            "--port",
            str(args.port),
            "--report",
            str(runtime_report),
            "--manifest",
            str(runtime_manifest),
        ]
        if race:
            command.extend(["--race-id", str(race.get("id"))])
        step = run_step("strict_runtime_health", command)
        steps.append(step)
        runtime_payload = read_json(runtime_report, {})
        checks.append(check("phase5j4.runtimeHealthPass", runtime_payload.get("overall") == "pass" and step["ok"], {
            "overall": runtime_payload.get("overall"),
            "issueCounts": runtime_payload.get("issueCounts"),
            "report": relative(runtime_report),
        }))
    else:
        checks.append(info("phase5j4.runtimeHealthSkipped", "Run without --skip-runtime-health before race day."))

    if session_key and meeting_key and start_at:
        seed_path = TMP / f"PitlineLiveState.seed_{session_key}.json"
        ndjson_path = TMP / f"openf1_{race.get('id') if race else 'target'}_{session_key}.drill.ndjson"
        state_path = TMP / "PitlineLiveState.current.drill.json"
        app_payload_path = TMP / "PitlineLiveApi.current.drill.json"
        wrong_session_key = 11280 if str(session_key) != "11280" else 11291

        seed_step = run_step("seed_target_session", [
            sys.executable,
            "Scripts/pitline_live_auto.py",
            "--host",
            args.host,
            "--port",
            str(args.port),
            "seed",
            str(session_key),
            "--status",
            "live",
            "--output",
            str(seed_path),
        ])
        steps.append(seed_step)
        seed = read_json(seed_path, {})
        checks.append(check("seed.command", seed_step["ok"], seed_step))
        checks.append(check("seed.raceScoped", seed.get("race", {}).get("raceId") == (race or {}).get("id"), seed.get("race")))
        checks.append(check("seed.sessionKey", str(seed.get("source", {}).get("sessionKey")) == str(session_key), seed.get("source")))

        write_synthetic_ndjson(
            ndjson_path,
            meeting_key=int(meeting_key),
            session_key=int(session_key),
            wrong_session_key=wrong_session_key,
            start_at=start_at,
        )
        accumulate_step = run_step("accumulate_drill_ndjson", [
            sys.executable,
            "Scripts/accumulate_openf1_live_state.py",
            "--input",
            str(ndjson_path),
            "--seed-state",
            str(seed_path),
            "--output",
            str(state_path),
            "--generated-at",
            iso(start_at + dt.timedelta(minutes=3)),
            "--now",
            iso(start_at + dt.timedelta(minutes=3)),
        ])
        steps.append(accumulate_step)
        state = read_json(state_path, {})
        source = state.get("source", {})
        checks.append(check("drillState.command", accumulate_step["ok"], accumulate_step))
        checks.append(check("drillState.raceScoped", state.get("race", {}).get("raceId") == (race or {}).get("id"), state.get("race")))
        checks.append(check("drillState.acceptedMessages", source.get("acceptedMessages") == 6, source))
        checks.append(check("drillState.ignoredWrongSession", source.get("ignoredMessages") == 1, source))
        checks.append(check("drillState.sessionKey", str(source.get("sessionKey")) == str(session_key), source))
        checks.append(check("drillState.clock", state.get("clock", {}).get("lap") == 1 and state.get("clock", {}).get("flagState") == "GREEN", state.get("clock")))
        checks.append(check("drillState.wrongSessionDidNotWin", state.get("raceControl", {}).get("latestEvent", {}).get("id") != "999999", state.get("raceControl", {}).get("latestEvent")))

        api_step = run_step("emit_app_facing_payload", [
            sys.executable,
            "Scripts/serve_pitline_live_state.py",
            "--state",
            str(state_path),
            "--emit-sample",
            "--output",
            str(app_payload_path),
            "--generated-at",
            iso(start_at + dt.timedelta(minutes=3, seconds=10)),
        ])
        steps.append(api_step)
        payload = read_json(app_payload_path, {})
        payload_text = json.dumps(payload, ensure_ascii=False)
        checks.append(check("appPayload.command", api_step["ok"], api_step))
        checks.append(check("appPayload.schema", payload.get("schemaVersion") == "pitline-live-api-v0", payload.get("schemaVersion")))
        checks.append(check("appPayload.openF1DirectFalse", payload.get("source", {}).get("openF1Direct") is False, payload.get("source")))
        checks.append(check("appPayload.raceScoped", payload.get("race", {}).get("raceId") == (race or {}).get("id"), payload.get("race")))
        checks.append(check("appPayload.statusLive", payload.get("race", {}).get("status") == "live", payload.get("race")))
        checks.append(check("appPayload.topStandings", len(payload.get("topStandings", [])) >= 1, payload.get("topStandings")))
        checks.append(check("appPayload.latestEventGreen", payload.get("latestEvent", {}).get("flag") == "GREEN", payload.get("latestEvent")))
        checks.append(check("appPayload.noRawOpenF1Topics", "v1/" not in payload_text, "app payload hides OpenF1 MQTT topics"))
        checks.append(info("drill.artifacts", {
            "seed": str(seed_path),
            "ndjson": str(ndjson_path),
            "state": str(state_path),
            "appPayload": str(app_payload_path),
        }))

    blockers = [item for item in checks if item["status"] == "fail" and item["severity"] == "blocker"]
    warnings = [item for item in checks if item["status"] == "fail" and item["severity"] == "warning"]
    finished_at = now_utc()
    report = {
        "phase": "5J-5-race-day-drill",
        "generatedAt": iso(finished_at),
        "startedAt": iso(started_at),
        "durationSeconds": round((finished_at - started_at).total_seconds(), 3),
        "year": args.year,
        "target": {
            "raceId": race.get("id") if race else None,
            "sessionType": args.session_type,
            "sessionKey": session_key,
            "meetingKey": meeting_key,
            "host": args.host,
            "port": args.port,
        },
        "overall": "fail" if blockers else "pass",
        "issueCounts": {
            "blocker": len(blockers),
            "warning": len(warnings),
            "info": sum(1 for item in checks if item["severity"] == "info"),
        },
        "options": {
            "skipRuntimeHealth": args.skip_runtime_health,
        },
        "steps": steps,
        "checks": checks,
    }
    write_json(report_path, report)
    manifest = {
        "phase": report["phase"],
        "generatedAt": report["generatedAt"],
        "year": args.year,
        "overall": report["overall"],
        "target": report["target"],
        "issueCounts": report["issueCounts"],
        "report": relative(report_path),
    }
    write_json(args.manifest, manifest)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    raise SystemExit(main())
