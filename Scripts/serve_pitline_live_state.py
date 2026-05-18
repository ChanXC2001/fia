#!/usr/bin/env python3
"""Serve PITLINE live state through an app-facing local/backend API."""

from __future__ import annotations

import argparse
import json
import sys
import time
from datetime import datetime, timezone
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlparse


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_STATE = ROOT / "DataSeeds" / "openf1" / "live" / "runtime" / "PitlineLiveState.current.json"
DEFAULT_SAMPLE_STATE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.current.sample.json"
DEFAULT_SAMPLE_OUTPUT = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveApi.current.sample.json"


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


def age_seconds(now_value: str, then_value: Any) -> int | None:
    now = parse_time(now_value)
    then = parse_time(then_value)
    if now is None or then is None:
        return None
    return max(0, int((now - then).total_seconds()))


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def read_state(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def driver_summary(row: dict[str, Any]) -> dict[str, Any]:
    return {
        "position": row.get("position"),
        "driverNumber": row.get("driverNumber"),
        "driverName": row.get("driverName"),
        "teamName": row.get("teamName"),
        "gapToLeader": row.get("gapToLeader"),
        "interval": row.get("interval"),
        "lapsCompleted": row.get("lapsCompleted"),
        "status": row.get("status"),
        "tyreCompound": row.get("tyreCompound"),
        "pitStops": row.get("pitStops"),
        "stintNumber": row.get("stintNumber"),
        "stintLapStart": row.get("stintLapStart"),
        "stintLapEnd": row.get("stintLapEnd"),
        "tyreAgeAtStart": row.get("tyreAgeAtStart"),
        "tyreAgeLaps": row.get("tyreAgeLaps"),
        "lastPitLap": row.get("lastPitLap"),
        "lastPitLaneDuration": row.get("lastPitLaneDuration"),
        "lastPitStopDuration": row.get("lastPitStopDuration"),
        "lastPitDuration": row.get("lastPitDuration"),
        "lastUpdatedAt": row.get("lastUpdatedAt"),
    }


def event_summary(event: dict[str, Any] | None) -> dict[str, Any] | None:
    if not event:
        return None
    return {
        "id": event.get("id"),
        "at": event.get("at"),
        "type": event.get("type"),
        "category": event.get("category"),
        "message": event.get("message"),
        "flag": event.get("flag"),
        "scope": event.get("scope"),
        "driverNumber": event.get("driverNumber"),
        "driverName": event.get("driverName"),
        "teamName": event.get("teamName"),
        "lap": event.get("lap"),
        "sector": event.get("sector"),
        "tone": event.get("tone"),
    }


def compact_weather(weather: dict[str, Any] | None) -> dict[str, Any] | None:
    if not weather:
        return None
    return {
        "sampleCount": weather.get("sampleCount"),
        "firstSampleAt": weather.get("firstSampleAt"),
        "lastSampleAt": weather.get("lastSampleAt"),
        "airTemperature": weather.get("airTemperature"),
        "trackTemperature": weather.get("trackTemperature"),
        "humidity": weather.get("humidity"),
        "pressure": weather.get("pressure"),
        "rainfallObserved": weather.get("rainfallObserved"),
        "windDirection": weather.get("windDirection"),
        "windSpeed": weather.get("windSpeed"),
    }


def build_app_payload(state: dict[str, Any],
                      *,
                      generated_at: str | None = None,
                      max_standings: int = 5,
                      max_events: int = 1000) -> dict[str, Any]:
    response_at = canonical_time(generated_at) or utc_now()
    clock = state.get("clock", {})
    source = state.get("source", {})
    standings = [driver_summary(row) for row in state.get("standings", [])[:max_standings]]
    latest_event = event_summary(state.get("raceControl", {}).get("latestEvent"))
    recent_events = [
        event_summary(event)
        for event in state.get("raceControl", {}).get("events", [])[-max_events:]
    ]
    recent_events = [event for event in recent_events if event is not None]

    return {
        "schemaVersion": "pitline-live-api-v0",
        "responseGeneratedAt": response_at,
        "source": {
            "kind": "pitline-live-api-adapter",
            "stateSchemaVersion": state.get("schemaVersion"),
            "stateGeneratedAt": state.get("generatedAt"),
            "stateAgeSeconds": age_seconds(response_at, state.get("generatedAt")),
            "stateFreshnessSeconds": clock.get("freshnessSeconds"),
            "stateLastMessageId": source.get("lastMessageId"),
            "openF1Direct": False,
        },
        "race": {
            "year": state.get("race", {}).get("year"),
            "round": state.get("race", {}).get("round"),
            "raceId": state.get("race", {}).get("raceId"),
            "name": state.get("race", {}).get("name"),
            "circuitId": state.get("race", {}).get("circuitId"),
            "sessionName": state.get("race", {}).get("sessionName"),
            "status": state.get("race", {}).get("status"),
        },
        "clock": {
            "state": clock.get("state"),
            "lap": clock.get("lap"),
            "totalLaps": clock.get("totalLaps"),
            "flagState": clock.get("flagState"),
            "lastUpdatedAt": clock.get("lastUpdatedAt"),
            "freshnessSeconds": clock.get("freshnessSeconds"),
        },
        "leader": driver_summary(state.get("leader", {})) if state.get("leader") else None,
        "topStandings": standings,
        "latestEvent": latest_event,
        "recentEvents": recent_events,
        "weather": compact_weather(state.get("weather")),
        "capabilities": {
            "polling": True,
            "serverSentEvents": True,
            "webSocket": False,
            "activityKitReadyShape": True,
        },
    }


class LiveStateHandler(BaseHTTPRequestHandler):
    server_version = "PITLINELiveState/0.1"
    protocol_version = "HTTP/1.1"

    def do_GET(self) -> None:
        path = urlparse(self.path).path
        if path == "/health":
            self.send_json(self.health_payload())
            return
        if path == "/live/current":
            self.send_json(self.current_payload())
            return
        if path == "/live/events":
            payload = self.current_payload()
            self.send_json({
                "schemaVersion": "pitline-live-events-v0",
                "responseGeneratedAt": payload["responseGeneratedAt"],
                "latestEvent": payload["latestEvent"],
                "recentEvents": payload.get("recentEvents", []),
            })
            return
        if path == "/live/stream":
            self.stream_payloads()
            return
        self.send_error(HTTPStatus.NOT_FOUND, "Unknown PITLINE live endpoint")

    def log_message(self, format: str, *args: Any) -> None:
        if self.server.quiet:  # type: ignore[attr-defined]
            return
        super().log_message(format, *args)

    def health_payload(self) -> dict[str, Any]:
        state_path = self.server.state_path  # type: ignore[attr-defined]
        exists = state_path.is_file()
        payload: dict[str, Any] = {
            "ok": exists,
            "schemaVersion": "pitline-live-health-v0",
            "statePath": relative(state_path),
            "stateExists": exists,
            "openF1Direct": False,
        }
        if exists:
            state = read_state(state_path)
            payload["stateSchemaVersion"] = state.get("schemaVersion")
            payload["stateGeneratedAt"] = state.get("generatedAt")
            payload["stateFreshnessSeconds"] = state.get("clock", {}).get("freshnessSeconds")
        return payload

    def current_payload(self) -> dict[str, Any]:
        state = read_state(self.server.state_path)  # type: ignore[attr-defined]
        return build_app_payload(
            state,
            generated_at=None,
            max_standings=self.server.max_standings,  # type: ignore[attr-defined]
            max_events=self.server.max_events,  # type: ignore[attr-defined]
        )

    def send_json(self, payload: dict[str, Any], status: HTTPStatus = HTTPStatus.OK) -> None:
        body = json.dumps(payload, ensure_ascii=False, indent=2).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def stream_payloads(self) -> None:
        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", "text/event-stream; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Connection", "keep-alive")
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()

        def write_chunk(payload_bytes: bytes) -> None:
            if not payload_bytes:
                return
            self.wfile.write(f"{len(payload_bytes):x}\r\n".encode("ascii"))
            self.wfile.write(payload_bytes)
            self.wfile.write(b"\r\n")
            self.wfile.flush()

        last_mtime: float | None = None
        last_heartbeat = time.monotonic()
        try:
            while True:
                state_path = self.server.state_path  # type: ignore[attr-defined]
                emitted = False
                if state_path.is_file():
                    mtime = state_path.stat().st_mtime
                    if last_mtime is None or mtime != last_mtime:
                        last_mtime = mtime
                        payload = self.current_payload()
                        body = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
                        frame = (
                            f"event: live-state\r\n"
                            f"data: {body}\r\n\r\n"
                        ).encode("utf-8")
                        write_chunk(frame)
                        last_heartbeat = time.monotonic()
                        emitted = True
                if not emitted and time.monotonic() - last_heartbeat >= 15:
                    write_chunk(b": keepalive\r\n\r\n")
                    last_heartbeat = time.monotonic()
                time.sleep(self.server.poll_interval)  # type: ignore[attr-defined]
        except (BrokenPipeError, ConnectionResetError):
            return


def make_server(args: argparse.Namespace) -> ThreadingHTTPServer:
    server = ThreadingHTTPServer((args.host, args.port), LiveStateHandler)
    server.state_path = args.state  # type: ignore[attr-defined]
    server.max_standings = args.max_standings  # type: ignore[attr-defined]
    server.max_events = args.max_events  # type: ignore[attr-defined]
    server.poll_interval = args.poll_interval  # type: ignore[attr-defined]
    server.quiet = args.quiet  # type: ignore[attr-defined]
    return server


def emit_sample(args: argparse.Namespace) -> int:
    if not args.state.is_file():
        print(f"serve-pitline-live-state: missing state file {args.state}", file=sys.stderr)
        return 1
    payload = build_app_payload(
        read_state(args.state),
        generated_at=args.generated_at,
        max_standings=args.max_standings,
        max_events=args.max_events,
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({
        "output": relative(args.output),
        "schemaVersion": payload["schemaVersion"],
        "race": payload["race"],
        "topStandings": len(payload["topStandings"]),
        "latestEvent": payload["latestEvent"],
    }, ensure_ascii=False, indent=2))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Serve PITLINE live state through a local app-facing API.")
    parser.add_argument("--state", type=Path, default=DEFAULT_STATE)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--max-standings", type=int, default=20)
    parser.add_argument("--max-events", type=int, default=1000)
    parser.add_argument("--poll-interval", type=float, default=1.0)
    parser.add_argument("--quiet", action="store_true")
    parser.add_argument("--emit-sample", action="store_true")
    parser.add_argument("--output", type=Path, default=DEFAULT_SAMPLE_OUTPUT)
    parser.add_argument("--generated-at")
    args = parser.parse_args()

    if args.emit_sample:
        return emit_sample(args)

    if not args.state.is_file():
        print(f"serve-pitline-live-state: missing state file {args.state}", file=sys.stderr)
        return 1

    server = make_server(args)
    print(json.dumps({
        "baseURL": f"http://{args.host}:{args.port}",
        "state": relative(args.state),
        "endpoints": ["/health", "/live/current", "/live/events", "/live/stream"],
    }, ensure_ascii=False, indent=2))
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        return 0
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
