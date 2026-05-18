#!/usr/bin/env python3
"""Capture OpenF1 MQTT live messages for a PITLINE backend/live worker.

This script is intentionally outside the iOS app. It exchanges local OpenF1
credentials for a short-lived token, connects to OpenF1 MQTT, and writes raw
messages to an ignored NDJSON file for backend normalization experiments.
"""

from __future__ import annotations

import argparse
import json
import ssl
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT = ROOT / "DataSeeds" / "openf1" / "live" / "runtime" / "openf1_live_messages.ndjson"
DEFAULT_TOPICS = [
    "v1/sessions",
    "v1/position",
    "v1/intervals",
    "v1/laps",
    "v1/race_control",
    "v1/weather",
    "v1/pit",
    "v1/stints",
    "v1/overtakes",
]

sys.path.insert(0, str(Path(__file__).resolve().parent))
from openf1_client import OpenF1Error, config_from_environment, obtain_access_token  # noqa: E402


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def parse_topics(raw: str | None) -> list[str]:
    if not raw:
        return DEFAULT_TOPICS
    topics = [topic.strip() for topic in raw.split(",") if topic.strip()]
    if not topics:
        raise OpenF1Error("--topics did not contain any usable MQTT topics")
    return topics


def decode_payload(payload: bytes) -> Any:
    text = payload.decode("utf-8", "replace")
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return {"raw": text}


def build_client(mqtt_module: Any, client_id: str) -> Any:
    callback_api = getattr(mqtt_module, "CallbackAPIVersion", None)
    if callback_api is not None:
        try:
            return mqtt_module.Client(callback_api.VERSION2, client_id=client_id)
        except TypeError:
            pass
    return mqtt_module.Client(client_id=client_id)


def is_success_reason(reason_code: Any) -> bool:
    if reason_code == 0:
        return True
    if str(reason_code).lower() == "success":
        return True
    value = getattr(reason_code, "value", None)
    return value == 0


class LiveGateway:
    def __init__(self,
                 *,
                 output: Path,
                 topics: list[str],
                 limit: int | None,
                 duration: int | None) -> None:
        self.output = output
        self.topics = topics
        self.limit = limit
        self.deadline = time.monotonic() + duration if duration else None
        self.count = 0
        self.started_at = utc_now()
        self._handle = None

    def open(self) -> None:
        self.output.parent.mkdir(parents=True, exist_ok=True)
        self._handle = self.output.open("a", encoding="utf-8")
        self.write_event("gateway_started", {
            "topics": self.topics,
            "startedAt": self.started_at,
        })

    def close(self) -> None:
        if self._handle is not None:
            self.write_event("gateway_stopped", {
                "messageCount": self.count,
                "stoppedAt": utc_now(),
            })
            self._handle.close()
            self._handle = None

    def write_event(self, event: str, payload: dict[str, Any]) -> None:
        if self._handle is None:
            raise OpenF1Error("Gateway output is not open")
        row = {
            "receivedAt": utc_now(),
            "event": event,
            "payload": payload,
        }
        self._handle.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
        self._handle.flush()

    def on_connect(self, client: Any, userdata: Any, flags: Any, reason_code: Any, properties: Any = None) -> None:
        if not is_success_reason(reason_code):
            self.write_event("connect_failed", {"reasonCode": str(reason_code)})
            client.disconnect()
            return

        for topic in self.topics:
            client.subscribe(topic)
        self.write_event("connected", {"topicCount": len(self.topics)})

    def on_message(self, client: Any, userdata: Any, message: Any) -> None:
        if self._handle is None:
            raise OpenF1Error("Gateway output is not open")

        row = {
            "receivedAt": utc_now(),
            "topic": message.topic,
            "payload": decode_payload(message.payload),
        }
        self._handle.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
        self._handle.flush()
        self.count += 1

        if self.limit is not None and self.count >= self.limit:
            client.disconnect()
            return
        if self.deadline is not None and time.monotonic() >= self.deadline:
            client.disconnect()


def run(args: argparse.Namespace) -> int:
    try:
        import paho.mqtt.client as mqtt
    except ImportError as error:
        raise OpenF1Error(
            "Missing optional dependency paho-mqtt. Install it only in your "
            "backend/local Python environment before running this gateway."
        ) from error

    config = config_from_environment(args.env_file)
    static_token = config.access_token
    token_response = (
        {"access_token": static_token}
        if static_token
        else obtain_access_token(config, timeout=args.timeout)
    )
    access_token = token_response.get("access_token")
    if not access_token:
        raise OpenF1Error("OpenF1 token response did not include access_token")

    topics = parse_topics(args.topics)
    gateway = LiveGateway(
        output=args.output,
        topics=topics,
        limit=args.limit,
        duration=args.duration,
    )
    gateway.open()

    client = build_client(mqtt, client_id=f"pitline-live-gateway-{int(time.time())}")
    mqtt_username = args.username or config.username or "pitline"
    client.username_pw_set(username=mqtt_username, password=access_token)
    client.tls_set(cert_reqs=ssl.CERT_REQUIRED, tls_version=ssl.PROTOCOL_TLS_CLIENT)
    client.on_connect = gateway.on_connect
    client.on_message = gateway.on_message

    refresh_interval = max(60, args.token_refresh)
    next_token_refresh = (
        None if static_token else time.monotonic() + refresh_interval
    )

    try:
        client.connect(args.host, args.port, keepalive=args.keepalive)
        client.loop_start()
        while True:
            if gateway.deadline is not None and time.monotonic() >= gateway.deadline:
                gateway.write_event("duration_reached", {"durationSeconds": args.duration})
                break
            if gateway.limit is not None and gateway.count >= gateway.limit:
                gateway.write_event("limit_reached", {"limit": gateway.limit})
                break
            if next_token_refresh is not None and time.monotonic() >= next_token_refresh:
                try:
                    fresh = obtain_access_token(config, timeout=args.timeout)
                    fresh_token = fresh.get("access_token")
                    if fresh_token:
                        client.username_pw_set(username=mqtt_username, password=fresh_token)
                        client.reconnect()
                        gateway.write_event("token_refreshed", {"refreshedAt": utc_now()})
                        next_token_refresh = time.monotonic() + refresh_interval
                    else:
                        gateway.write_event("token_refresh_failed", {"error": "no access_token in response"})
                        next_token_refresh = time.monotonic() + 60
                except OpenF1Error as refresh_error:
                    gateway.write_event("token_refresh_failed", {"error": str(refresh_error)})
                    next_token_refresh = time.monotonic() + 60
            time.sleep(1.0)
        client.loop_stop()
        client.disconnect()
    finally:
        gateway.close()

    try:
        output_label = str(args.output.relative_to(ROOT))
    except ValueError:
        output_label = str(args.output)
    print(json.dumps({
        "output": output_label,
        "messagesCaptured": gateway.count,
        "topics": topics,
    }, ensure_ascii=False, indent=2))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Capture OpenF1 MQTT live messages for PITLINE.")
    parser.add_argument("--env-file", type=Path, default=ROOT / ".env.openf1")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--host", default="mqtt.openf1.org")
    parser.add_argument("--port", type=int, default=8883)
    parser.add_argument("--keepalive", type=int, default=30)
    parser.add_argument("--timeout", type=int, default=30)
    parser.add_argument("--username", help="MQTT username. Defaults to OPENF1_USERNAME or 'pitline'.")
    parser.add_argument("--topics", help="Comma-separated MQTT topics. Defaults to the PITLINE live-state set.")
    parser.add_argument("--duration", type=int, help="Optional maximum runtime in seconds.")
    parser.add_argument("--limit", type=int, help="Optional maximum number of messages to capture.")
    parser.add_argument(
        "--token-refresh",
        type=int,
        default=3000,
        help="Seconds between proactive OpenF1 token refresh + MQTT reconnect (default 3000 = 50 min, < 1h TTL).",
    )
    args = parser.parse_args()

    try:
        return run(args)
    except OpenF1Error as error:
        print(f"openf1-live-gateway: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
