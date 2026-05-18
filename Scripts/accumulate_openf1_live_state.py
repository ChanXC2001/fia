#!/usr/bin/env python3
"""Accumulate OpenF1 MQTT NDJSON messages into PITLINE current live state."""

from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_INPUT = ROOT / "DataSeeds" / "openf1" / "live" / "runtime" / "openf1_live_messages.ndjson"
DEFAULT_OUTPUT = ROOT / "DataSeeds" / "openf1" / "live" / "runtime" / "PitlineLiveState.current.json"
SAMPLE_SEED = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.sample.json"


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def parse_time(value: Any) -> datetime | None:
    if not value:
        return None
    raw = str(value)
    if raw.endswith("Z"):
        raw = f"{raw[:-1]}+00:00"
    try:
        parsed = datetime.fromisoformat(raw)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed.astimezone(timezone.utc)


def canonical_time(value: Any) -> str | None:
    parsed = parse_time(value)
    if parsed is None:
        return str(value) if value else None
    return parsed.isoformat().replace("+00:00", "Z")


def freshness_seconds(now_value: str, last_updated_at: str | None) -> int | None:
    now = parse_time(now_value)
    last = parse_time(last_updated_at)
    if now is None or last is None:
        return None
    return max(0, int((now - last).total_seconds()))


def as_key(value: Any) -> str | None:
    if value is None or value == "":
        return None
    return str(value)


def as_int(value: Any) -> int | None:
    if value is None or value == "":
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def compact_float(value: Any) -> float | None:
    if value is None or value == "":
        return None
    try:
        return round(float(value), 3)
    except (TypeError, ValueError):
        return None


def _coerce_gap(value: Any) -> str | None:
    """Normalize OpenF1 gap/interval values to a string the app can render.
    Strings pass through (already formatted like '+1.234' or '+1 LAP').
    Numbers are formatted with 3 decimals and a leading sign. None stays None.
    """
    if value is None or value == "":
        return None
    if isinstance(value, str):
        return value
    try:
        f = float(value)
    except (TypeError, ValueError):
        return str(value)
    if f == 0:
        return "0.000"
    return f"{f:+.3f}"


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def driver_display(number: int, identity: dict[str, Any]) -> str:
    return str(identity.get("driverName") or f"#{number}")


def overtake_message(overtaking_number: int,
                     overtaken_number: int,
                     position: int | None,
                     overtaking: dict[str, Any],
                     overtaken: dict[str, Any]) -> str:
    position_label = f"P{position}" if position is not None else "position change"
    return (
        f"{driver_display(overtaking_number, overtaking)} overtook "
        f"{driver_display(overtaken_number, overtaken)} for {position_label}"
    )


def pit_message(payload: dict[str, Any], driver: dict[str, Any]) -> str:
    parts = [str(driver.get("driverName") or f"#{driver.get('driverNumber')}"), "pit lane"]
    stop_duration = compact_float(payload.get("stop_duration"))
    lane_duration = compact_float(payload.get("lane_duration"))
    if stop_duration is not None:
        parts.append(f"stop {stop_duration:.2f}s")
    if lane_duration is not None:
        parts.append(f"lane {lane_duration:.2f}s")
    return " · ".join(parts)


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def event_tone(flag: str | None, category: str | None, message: str | None) -> str:
    normalized_flag = (flag or "").upper()
    normalized_category = (category or "").lower()
    normalized_message = (message or "").lower()
    if normalized_flag == "RED":
        return "danger"
    if normalized_flag == "YELLOW":
        return "warning"
    if normalized_flag == "GREEN":
        return "success"
    if "safety" in normalized_message or "virtual" in normalized_message:
        return "warning"
    if "drs" in normalized_category or "drs" in normalized_message:
        return "info"
    return "neutral"


def event_type(category: str | None, message: str | None) -> str:
    text = f"{category or ''} {message or ''}".lower()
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


class LiveStateAccumulator:
    def __init__(self,
                 *,
                 seed: dict[str, Any] | None,
                 meeting_key: str | None,
                 session_key: str | None,
                 max_events: int) -> None:
        source = (seed or {}).get("source", {})
        self.meeting_key = meeting_key or as_key(source.get("meetingKey"))
        self.session_key = session_key or as_key(source.get("sessionKey"))
        self.race_session_id = source.get("raceSessionId")
        self.race = dict((seed or {}).get("race", {}))
        self.total_laps = as_int((seed or {}).get("clock", {}).get("totalLaps"))
        self.max_events = max_events

        self.driver_identity: dict[int, dict[str, Any]] = {}
        for row in (seed or {}).get("standings", []):
            number = as_int(row.get("driverNumber"))
            if number is None:
                continue
            self.driver_identity[number] = {
                "driverName": row.get("driverName") or f"#{number}",
                "teamName": row.get("teamName"),
            }

        self.driver_state: dict[int, dict[str, Any]] = {}
        self.events: list[dict[str, Any]] = []
        self.weather: dict[str, Any] | None = None
        self.current_lap: int | None = None
        self.last_updated_at: str | None = None
        self.last_message_id: Any = None
        self.session_status: str | None = None
        self.processed_messages = 0
        self.accepted_messages = 0
        self.ignored_messages = 0
        self.topics_seen: list[str] = []

    def process_row(self, row: dict[str, Any]) -> None:
        self.processed_messages += 1
        topic = row.get("topic")
        payload = row.get("payload")
        if not topic or payload is None:
            return

        payloads = payload if isinstance(payload, list) else [payload]
        for item in payloads:
            if not isinstance(item, dict):
                self.ignored_messages += 1
                continue
            self.process_payload(topic, item, row)

    def process_payload(self, topic: str, payload: dict[str, Any], row: dict[str, Any]) -> None:
        if not self.accepts(payload):
            self.ignored_messages += 1
            return

        self.accepted_messages += 1
        if topic not in self.topics_seen:
            self.topics_seen.append(topic)

        payload_time = canonical_time(payload.get("date") or payload.get("date_start") or row.get("receivedAt"))
        if payload_time:
            self.last_updated_at = max(self.last_updated_at or payload_time, payload_time)

        message_id = payload.get("_id")
        if message_id is not None:
            self.last_message_id = message_id

        if topic == "v1/sessions":
            self.handle_session(payload)
        elif topic == "v1/position":
            self.handle_position(payload, payload_time)
        elif topic == "v1/intervals":
            self.handle_intervals(payload, payload_time)
        elif topic == "v1/laps":
            self.handle_lap(payload, payload_time)
        elif topic == "v1/race_control":
            self.handle_race_control(payload, payload_time)
        elif topic == "v1/weather":
            self.handle_weather(payload, payload_time)
        elif topic == "v1/pit":
            self.handle_pit(payload, payload_time)
        elif topic == "v1/stints":
            self.handle_stint(payload, payload_time)
        elif topic == "v1/overtakes":
            self.handle_overtake(payload, payload_time)

    def accepts(self, payload: dict[str, Any]) -> bool:
        meeting_key = as_key(payload.get("meeting_key"))
        session_key = as_key(payload.get("session_key"))

        if self.meeting_key and meeting_key and meeting_key != self.meeting_key:
            return False
        if self.session_key and session_key and session_key != self.session_key:
            return False

        if not self.meeting_key and meeting_key:
            self.meeting_key = meeting_key
        if not self.session_key and session_key:
            self.session_key = session_key
        return True

    def driver(self, payload: dict[str, Any]) -> dict[str, Any] | None:
        number = as_int(payload.get("driver_number"))
        if number is None:
            return None
        if number not in self.driver_state:
            identity = self.driver_identity.get(number, {})
            self.driver_state[number] = {
                "driverNumber": number,
                "driverName": identity.get("driverName") or f"#{number}",
                "teamName": identity.get("teamName"),
                "position": None,
                "gapToLeader": None,
                "interval": None,
                "lapsCompleted": None,
                "status": "running",
            }
        return self.driver_state[number]

    def handle_session(self, payload: dict[str, Any]) -> None:
        self.session_status = payload.get("session_status") or payload.get("status") or self.session_status
        if payload.get("session_name") and not self.race.get("sessionName"):
            self.race["sessionName"] = payload.get("session_name")

    def handle_position(self, payload: dict[str, Any], at: str | None) -> None:
        driver = self.driver(payload)
        if driver is None:
            return
        driver["position"] = as_int(payload.get("position"))
        driver["lastUpdatedAt"] = at

    def handle_intervals(self, payload: dict[str, Any], at: str | None) -> None:
        driver = self.driver(payload)
        if driver is None:
            return
        # OpenF1 publishes gap_to_leader / interval as either a string
        # ("+1.234"), a number (1.234, or 0.0 for the leader), or null
        # depending on session phase. The PITLINE app-facing schema and
        # Swift Codable expect String?, so coerce numbers to strings to
        # avoid type-mismatch decode failures downstream.
        driver["gapToLeader"] = _coerce_gap(payload.get("gap_to_leader"))
        driver["interval"] = _coerce_gap(payload.get("interval"))
        driver["lastUpdatedAt"] = at

    def handle_lap(self, payload: dict[str, Any], at: str | None) -> None:
        lap = as_int(payload.get("lap_number"))
        if lap is not None:
            self.current_lap = max(self.current_lap or lap, lap)
        driver = self.driver(payload)
        if driver is not None and lap is not None:
            driver["lapsCompleted"] = max(driver.get("lapsCompleted") or lap, lap)
            driver["lastUpdatedAt"] = at

    def handle_race_control(self, payload: dict[str, Any], at: str | None) -> None:
        flag = payload.get("flag")
        category = payload.get("category")
        message = payload.get("message")
        event = {
            "id": str(payload.get("_id") or payload.get("_key") or f"race-control-{len(self.events) + 1}"),
            "at": at,
            "type": event_type(category, message),
            "category": category,
            "message": message,
            "flag": flag,
            "scope": payload.get("scope"),
            "driverNumber": as_int(payload.get("driver_number")),
            "lap": as_int(payload.get("lap_number")),
            "sector": as_int(payload.get("sector")),
            "tone": event_tone(flag, category, message),
        }
        number = event["driverNumber"]
        if number is not None and number in self.driver_identity:
            event["driverName"] = self.driver_identity[number].get("driverName")
            event["teamName"] = self.driver_identity[number].get("teamName")
        self.events.append(event)
        self.events = self.events[-self.max_events:]

    def handle_weather(self, payload: dict[str, Any], at: str | None) -> None:
        previous = self.weather or {}
        self.weather = {
            "sampleCount": previous.get("sampleCount", 0) + 1,
            "firstSampleAt": previous.get("firstSampleAt") or at,
            "lastSampleAt": at,
            "airTemperature": compact_float(payload.get("air_temperature")),
            "trackTemperature": compact_float(payload.get("track_temperature")),
            "humidity": compact_float(payload.get("humidity")),
            "pressure": compact_float(payload.get("pressure")),
            "rainfallObserved": bool(payload.get("rainfall")),
            "windDirection": as_int(payload.get("wind_direction")),
            "windSpeed": compact_float(payload.get("wind_speed")),
        }

    def handle_pit(self, payload: dict[str, Any], at: str | None) -> None:
        driver = self.driver(payload)
        if driver is None:
            return
        driver["pitStops"] = (driver.get("pitStops") or 0) + 1
        driver["lastPitLap"] = as_int(payload.get("lap_number"))
        driver["lastPitLaneDuration"] = compact_float(payload.get("lane_duration"))
        driver["lastPitStopDuration"] = compact_float(payload.get("stop_duration"))
        driver["lastUpdatedAt"] = at
        self.events.append({
            "id": str(payload.get("_id") or payload.get("_key") or f"pit-{len(self.events) + 1}"),
            "at": at,
            "type": "pit",
            "category": "Pit",
            "message": pit_message(payload, driver),
            "driverNumber": driver.get("driverNumber"),
            "driverName": driver.get("driverName"),
            "teamName": driver.get("teamName"),
            "lap": as_int(payload.get("lap_number")),
            "sector": None,
            "tone": "info",
        })
        self.events = self.events[-self.max_events:]

    def handle_stint(self, payload: dict[str, Any], at: str | None) -> None:
        driver = self.driver(payload)
        if driver is None:
            return
        driver["tyreCompound"] = payload.get("compound")
        driver["stintNumber"] = as_int(payload.get("stint_number"))
        driver["stintLapStart"] = as_int(payload.get("lap_start"))
        driver["stintLapEnd"] = as_int(payload.get("lap_end"))
        driver["tyreAgeAtStart"] = as_int(payload.get("tyre_age_at_start"))
        driver["lastUpdatedAt"] = at

    def handle_overtake(self, payload: dict[str, Any], at: str | None) -> None:
        overtaking_number = as_int(payload.get("overtaking_driver_number"))
        overtaken_number = as_int(payload.get("overtaken_driver_number"))
        if overtaking_number is None or overtaken_number is None:
            return
        overtaking = self.driver_identity.get(overtaking_number, {})
        overtaken = self.driver_identity.get(overtaken_number, {})
        position = as_int(payload.get("position"))
        self.events.append({
            "id": str(payload.get("_id") or payload.get("_key") or f"overtake-{len(self.events) + 1}"),
            "at": at,
            "type": "overtake",
            "category": "Overtake",
            "message": overtake_message(overtaking_number, overtaken_number, position, overtaking, overtaken),
            "driverNumber": overtaking_number,
            "driverName": overtaking.get("driverName"),
            "teamName": overtaking.get("teamName"),
            "lap": None,
            "sector": None,
            "tone": "success",
        })
        self.events = self.events[-self.max_events:]

    def current_flag(self) -> str | None:
        for event in reversed(self.events):
            flag = event.get("flag")
            if flag:
                return str(flag)
        return None

    def clock_state(self) -> str:
        for event in reversed(self.events):
            text = f"{event.get('category') or ''} {event.get('message') or ''}".lower()
            if "chequer" in text or "checkered" in text:
                return "chequered"
        if self.current_lap:
            return "running"
        return self.session_status or "unknown"

    def standings(self) -> list[dict[str, Any]]:
        rows = [dict(row) for row in self.driver_state.values()]
        for row in rows:
            lap_start = as_int(row.get("stintLapStart"))
            tyre_age_at_start = as_int(row.get("tyreAgeAtStart")) or 0
            if self.current_lap is not None and lap_start is not None:
                row["tyreAgeLaps"] = max(0, self.current_lap - lap_start + tyre_age_at_start + 1)
        rows.sort(key=lambda item: (
            item.get("position") is None,
            item.get("position") or 999,
            item.get("driverNumber") or 999,
        ))
        return rows

    def build_state(self, *, generated_at: str, now: str, input_path: Path, seed_path: Path | None) -> dict[str, Any]:
        standings = self.standings()
        leader = standings[0] if standings else None
        latest_event = self.events[-1] if self.events else None
        last_updated = self.last_updated_at

        race = dict(self.race)
        # Status priority:
        #   1. Seed's race.status (for example archiveReplay/liveReplay
        #      captures from completed sessions, or any custom seed).
        #   2. Path heuristic — `samples/` is a deterministic replay, so
        #      mark it "liveReplay"; otherwise default to "live".
        seeded_status = self.race.get("status")
        if seeded_status:
            race["status"] = seeded_status
        else:
            race["status"] = "liveReplay" if input_path.parts and "samples" in input_path.parts else "live"

        return {
            "schemaVersion": "pitline-live-state-v0",
            "generatedAt": generated_at,
            "source": {
                "kind": "openf1-live-accumulator",
                "transport": "mqtt-ndjson-replay" if "samples" in input_path.parts else "mqtt-runtime-ndjson",
                "input": relative(input_path),
                "seedState": relative(seed_path) if seed_path else None,
                "meetingKey": self.meeting_key,
                "sessionKey": self.session_key,
                "raceSessionId": self.race_session_id,
                "topics": self.topics_seen,
                "lastMessageId": self.last_message_id,
                "processedMessages": self.processed_messages,
                "acceptedMessages": self.accepted_messages,
                "ignoredMessages": self.ignored_messages,
            },
            "race": race,
            "clock": {
                "state": self.clock_state(),
                "lap": self.current_lap,
                "totalLaps": self.total_laps,
                "flagState": self.current_flag(),
                "lastUpdatedAt": last_updated,
                "freshnessSeconds": freshness_seconds(now, last_updated),
            },
            "leader": leader,
            "standings": standings,
            "raceControl": {
                "latestEvent": latest_event,
                "events": self.events,
            },
            "weather": self.weather,
        }


def iter_rows(path: Path) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    rows: list[dict[str, Any]] = []
    errors: list[dict[str, Any]] = []
    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        line = raw_line.strip()
        if not line:
            continue
        try:
            value = json.loads(line)
        except json.JSONDecodeError as error:
            errors.append({"line": line_number, "error": str(error)})
            continue
        if isinstance(value, dict):
            rows.append(value)
        else:
            errors.append({"line": line_number, "error": "row is not a JSON object"})
    return rows, errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Accumulate OpenF1 live NDJSON into PITLINE current live state.")
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument(
        "--seed-state",
        type=Path,
        default=None,
        help=f"Optional PITLINE state seed for race identity and driver/team names, e.g. {relative(SAMPLE_SEED)}.",
    )
    parser.add_argument("--meeting-key")
    parser.add_argument("--session-key")
    parser.add_argument("--max-events", type=int, default=1000)
    parser.add_argument("--generated-at", default=None)
    parser.add_argument("--now", default=None)
    args = parser.parse_args()

    if not args.input.is_file():
        print(f"accumulate-openf1-live-state: missing input {args.input}", file=sys.stderr)
        return 1

    seed = read_json(args.seed_state) if args.seed_state and args.seed_state.is_file() else None
    accumulator = LiveStateAccumulator(
        seed=seed,
        meeting_key=args.meeting_key,
        session_key=args.session_key,
        max_events=args.max_events,
    )

    rows, errors = iter_rows(args.input)
    for row in rows:
        accumulator.process_row(row)

    generated_at = canonical_time(args.generated_at) or utc_now()
    now = canonical_time(args.now) or generated_at
    state = accumulator.build_state(
        generated_at=generated_at,
        now=now,
        input_path=args.input,
        seed_path=args.seed_state if seed else None,
    )
    if errors:
        state["source"]["decodeErrors"] = errors

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(state, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "output": relative(args.output),
        "acceptedMessages": state["source"]["acceptedMessages"],
        "ignoredMessages": state["source"]["ignoredMessages"],
        "standings": len(state["standings"]),
        "latestLap": state["clock"]["lap"],
        "flagState": state["clock"]["flagState"],
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
