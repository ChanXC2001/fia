#!/usr/bin/env python3
"""Validate and optionally reconcile PITLINE schedule times against OpenF1.

Phase 5J-1 establishes OpenF1 `v1/sessions` as the source of truth for
session start/end instants once a PITLINE race weekend has an OpenF1
meeting/session bridge. The official F1 calendar remains the naming and
public-link source; this script owns time drift and clock-derived statuses.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_METADATA_DIR = DATA_SEEDS / "openf1" / "metadata"
DEFAULT_REPORT_DIR = DATA_SEEDS / "openf1"


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def latest_reconciliation_audit(report: Any) -> dict[str, Any] | None:
    if not isinstance(report, dict):
        return None
    existing = report.get("lastAppliedReconciliation")
    if isinstance(existing, dict):
        return existing
    if report.get("applied") is True and report.get("preApplyChanges"):
        return {
            "generatedAt": report.get("generatedAt"),
            "completedBefore": report.get("completedBefore"),
            "preApplyChangeCounts": report.get("preApplyChangeCounts"),
            "preApplyChanges": report.get("preApplyChanges"),
        }
    return None


def parse_instant(value: Any) -> dt.datetime | None:
    if not isinstance(value, str) or not value:
        return None
    try:
        parsed = dt.datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=dt.timezone.utc)
    return parsed.astimezone(dt.timezone.utc)


def utc_iso(value: Any) -> str | None:
    parsed = parse_instant(value)
    if parsed is None:
        return None
    return parsed.replace(microsecond=0).isoformat().replace("+00:00", "Z")


def drift_seconds(left: str | None, right: str | None) -> int | None:
    left_dt = parse_instant(left)
    right_dt = parse_instant(right)
    if left_dt is None or right_dt is None:
        return None
    return int(abs((left_dt - right_dt).total_seconds()))


def row_status(start_at: str | None, end_at: str | None, cutoff: dt.datetime) -> str:
    start = parse_instant(start_at)
    end = parse_instant(end_at)
    if end and end <= cutoff:
        return "done"
    if start and start <= cutoff and (end is None or cutoff <= end):
        return "live"
    return "soon"


def race_short_id(race_id: str, year: int) -> str:
    return race_id.removeprefix(f"{year}-")


def load_openf1_sessions(metadata_dir: Path, year: int) -> dict[str, dict[str, Any]]:
    sessions = read_json(metadata_dir / f"sessions.{year}.json", [])
    return {
        str(row["session_key"]): row
        for row in sessions
        if isinstance(row, dict) and row.get("session_key") is not None
    }


def expected_race_statuses(
    races: list[dict[str, Any]],
    race_sessions: list[dict[str, Any]],
    openf1_by_key: dict[str, dict[str, Any]],
    cutoff: dt.datetime,
) -> dict[str, str]:
    race_session_by_race = {
        session["raceWeekendId"]: session
        for session in race_sessions
        if isinstance(session, dict) and session.get("sessionType") == "RACE"
    }
    windows: list[dict[str, Any]] = []
    for race in races:
        session = race_session_by_race.get(race.get("id"))
        openf1 = openf1_by_key.get(str(session.get("sessionKey"))) if session else None
        start_at = utc_iso(openf1.get("date_start")) if openf1 else race.get("raceStartAt")
        end_at = utc_iso(openf1.get("date_end")) if openf1 else session.get("endAt") if session else None
        status = row_status(start_at, end_at, cutoff)
        start = parse_instant(start_at)
        windows.append({
            "raceId": race["id"],
            "round": race.get("round"),
            "start": start,
            "status": "done" if status == "done" else "live" if status == "live" else "upcoming",
        })

    future = [
        item for item in windows
        if item["status"] == "upcoming" and item["start"] is not None and item["start"] > cutoff
    ]
    next_race = min(future, key=lambda item: item["start"]) if future else None
    result: dict[str, str] = {}
    for item in windows:
        if item["status"] == "done":
            result[item["raceId"]] = "done"
        elif item["status"] == "live":
            result[item["raceId"]] = "live"
        elif next_race and item["raceId"] == next_race["raceId"]:
            result[item["raceId"]] = "next"
        else:
            result[item["raceId"]] = "upcoming"
    return result


def append_change(changes: list[dict[str, Any]], *, kind: str, row_id: str, field: str,
                  local: Any, expected: Any, severity: str = "drift",
                  extra: dict[str, Any] | None = None) -> None:
    if local == expected:
        return
    payload = {
        "kind": kind,
        "id": row_id,
        "field": field,
        "local": local,
        "expected": expected,
        "severity": severity,
    }
    if extra:
        payload.update(extra)
    changes.append(payload)


def analyze(args: argparse.Namespace) -> tuple[dict[str, Any], dict[str, Any]]:
    season_dir = DATA_SEEDS / "seasons" / str(args.year)
    races = read_json(season_dir / "races.json", [])
    calendar = read_json(season_dir / "calendar.json", [])
    race_sessions = read_json(season_dir / "race_sessions.json", [])
    season = read_json(season_dir / "season.json", {})
    openf1_by_key = load_openf1_sessions(args.metadata_dir, args.year)

    changes: list[dict[str, Any]] = []
    openf1_by_meeting_type: dict[tuple[str, str], dict[str, Any]] = {}
    for row in openf1_by_key.values():
        meeting_key = str(row.get("meeting_key") or "")
        session_type = str(row.get("session_type") or row.get("session_name") or "").upper()
        session_name = str(row.get("session_name") or "").upper()
        code = "RACE" if session_type == "RACE" or session_name == "RACE" else None
        if "QUALIFYING" in session_name and "SPRINT" not in session_name:
            code = "Q"
        elif "SPRINT QUALIFYING" in session_name or "SPRINT SHOOTOUT" in session_name:
            code = "SQ"
        elif session_name == "SPRINT":
            code = "SPR"
        elif "PRACTICE 1" in session_name:
            code = "FP1"
        elif "PRACTICE 2" in session_name:
            code = "FP2"
        elif "PRACTICE 3" in session_name:
            code = "FP3"
        if meeting_key and code:
            openf1_by_meeting_type[(meeting_key, code)] = row

    expected_session_values: dict[str, dict[str, Any]] = {}
    for session in race_sessions:
        key = str(session.get("sessionKey") or "")
        openf1 = openf1_by_key.get(key)
        if not openf1:
            meeting_key = next(
                (str(race.get("meetingKey") or "") for race in races if race.get("id") == session.get("raceWeekendId")),
                "",
            )
            openf1 = openf1_by_meeting_type.get((meeting_key, session.get("sessionType")))
        if not openf1:
            continue
        expected_start = utc_iso(openf1.get("date_start"))
        expected_end = utc_iso(openf1.get("date_end"))
        expected_key = str(openf1.get("session_key")) if openf1.get("session_key") is not None else session.get("sessionKey")
        expected_status = row_status(expected_start, expected_end, args.completed_before)
        expected_session_values[session["id"]] = {
            "sessionKey": expected_key,
            "startAt": expected_start,
            "endAt": expected_end,
            "status": expected_status,
        }
        append_change(changes, kind="race_session", row_id=session["id"], field="sessionKey",
                      local=str(session.get("sessionKey")) if session.get("sessionKey") is not None else None,
                      expected=expected_key)
        for field in ["startAt", "endAt"]:
            local = session.get(field)
            expected = expected_session_values[session["id"]][field]
            seconds = drift_seconds(local, expected)
            if local != expected and (seconds is None or seconds > args.tolerance_seconds):
                append_change(changes, kind="race_session", row_id=session["id"], field=field,
                              local=local, expected=expected, extra={"driftSeconds": seconds})
        append_change(changes, kind="race_session", row_id=session["id"], field="status",
                      local=session.get("status"), expected=expected_status, severity="status")

    expected_race_status = expected_race_statuses(races, race_sessions, openf1_by_key, args.completed_before)
    expected_race_start: dict[str, str | None] = {}
    for session in race_sessions:
        if session.get("sessionType") != "RACE":
            continue
        expected = expected_session_values.get(session["id"], {})
        expected_race_start[session["raceWeekendId"]] = expected.get("startAt") or session.get("startAt")

    for collection_name, rows in [("race", races), ("calendar", calendar)]:
        for race in rows:
            race_id = race.get("id")
            expected_start = expected_race_start.get(race_id)
            expected_status = expected_race_status.get(race_id)
            if expected_start:
                seconds = drift_seconds(race.get("raceStartAt"), expected_start)
                if race.get("raceStartAt") != expected_start and (seconds is None or seconds > args.tolerance_seconds):
                    append_change(changes, kind=collection_name, row_id=race_id, field="raceStartAt",
                                  local=race.get("raceStartAt"), expected=expected_start, extra={"driftSeconds": seconds})
            if expected_status:
                append_change(changes, kind=collection_name, row_id=race_id, field="status",
                              local=race.get("status"), expected=expected_status, severity="status")

    completed_rounds = sum(1 for status in expected_race_status.values() if status == "done")
    current_candidates = [
        race for race in races
        if expected_race_status.get(race.get("id")) in {"next", "live"}
    ]
    current_round = min((race.get("round") for race in current_candidates if race.get("round") is not None), default=completed_rounds)
    expected_season = {
        "completedRounds": completed_rounds,
        "currentRound": current_round,
        "phase": "complete" if completed_rounds == len(races) else "in-progress",
    }
    for field, expected in expected_season.items():
        append_change(changes, kind="season", row_id=str(args.year), field=field,
                      local=season.get(field), expected=expected, severity="status")

    targets = {
        "races": races,
        "calendar": calendar,
        "race_sessions": race_sessions,
        "season": season,
        "expected_session_values": expected_session_values,
        "expected_race_status": expected_race_status,
        "expected_race_start": expected_race_start,
        "expected_season": expected_season,
        "season_dir": season_dir,
    }
    report = {
        "phase": "5J-1-openf1-schedule-truth",
        "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "source": f"DataSeeds/openf1/metadata/sessions.{args.year}.json",
        "year": args.year,
        "completedBefore": args.completed_before.replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "toleranceSeconds": args.tolerance_seconds,
        "overall": "fail" if changes else "pass",
        "changeCounts": {
            "total": len(changes),
            "time": sum(1 for change in changes if change["severity"] == "drift"),
            "status": sum(1 for change in changes if change["severity"] == "status"),
        },
        "changes": changes,
    }
    return report, targets


def apply_targets(targets: dict[str, Any]) -> None:
    expected_session_values = targets["expected_session_values"]
    for session in targets["race_sessions"]:
        expected = expected_session_values.get(session.get("id"))
        if not expected:
            continue
        for field in ["sessionKey", "startAt", "endAt", "status"]:
            if expected.get(field) is not None:
                session[field] = expected[field]

    for collection_name in ["races", "calendar"]:
        for race in targets[collection_name]:
            race_id = race.get("id")
            expected_start = targets["expected_race_start"].get(race_id)
            expected_status = targets["expected_race_status"].get(race_id)
            if expected_start:
                race["raceStartAt"] = expected_start
            if expected_status:
                race["status"] = expected_status

    for field, expected in targets["expected_season"].items():
        targets["season"][field] = expected

    season_dir: Path = targets["season_dir"]
    write_json(season_dir / "race_sessions.json", targets["race_sessions"])
    write_json(season_dir / "races.json", sorted(targets["races"], key=lambda row: row.get("round", 999)))
    write_json(season_dir / "calendar.json", sorted(targets["calendar"], key=lambda row: row.get("round", 999)))
    write_json(season_dir / "season.json", targets["season"])


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate/reconcile PITLINE schedule times against OpenF1 sessions.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--metadata-dir", type=Path, default=DEFAULT_METADATA_DIR)
    parser.add_argument("--completed-before", default=None, help="UTC cutoff for status derivation. Default: now.")
    parser.add_argument("--tolerance-seconds", type=int, default=60)
    parser.add_argument("--apply", action="store_true", help="Write OpenF1-derived times/statuses into DataSeeds.")
    parser.add_argument("--report", type=Path, default=None)
    parser.add_argument("--fail-on-drift", action="store_true")
    args = parser.parse_args()
    args.completed_before = parse_instant(args.completed_before) or dt.datetime.now(dt.timezone.utc)
    args.report = args.report or (DEFAULT_REPORT_DIR / f"openf1_schedule_drift.{args.year}.json")

    before_report, targets = analyze(args)
    if args.apply and before_report["changes"]:
        apply_targets(targets)
        after_report, _ = analyze(args)
        after_report["applied"] = True
        after_report["preApplyChangeCounts"] = before_report["changeCounts"]
        after_report["preApplyChanges"] = before_report["changes"]
        after_report["lastAppliedReconciliation"] = {
            "generatedAt": after_report["generatedAt"],
            "completedBefore": after_report["completedBefore"],
            "preApplyChangeCounts": before_report["changeCounts"],
            "preApplyChanges": before_report["changes"],
        }
        report = after_report
    else:
        existing_audit = latest_reconciliation_audit(read_json(args.report, {}))
        before_report["applied"] = False
        if existing_audit:
            before_report["lastAppliedReconciliation"] = existing_audit
        report = before_report

    write_json(args.report, report)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    if args.fail_on_drift and report["overall"] != "pass":
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
