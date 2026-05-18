#!/usr/bin/env python3
"""PITLINE live capture orchestrator.

Long-running process that:
  * Uses local OpenF1 schedule metadata by default to decide when capture is
    allowed, so non-race-day operation does not hit OpenF1 live endpoints.
  * Decides current state: IDLE, PRE_LIVE, or LIVE from the target race
    session window.
  * In LIVE: ensures the MQTT gateway and the API server are running;
    re-runs the accumulator on the growing NDJSON so the runtime state
    stays fresh.
  * In PRE_LIVE: starts short MQTT capture pulses every 2 minutes.
  * In IDLE: lets the gateway exit (if any) but keeps the API server up.
    The runtime state file is left untouched, so the app sees the last
    successfully captured frame as a frozen replay until the next session
    enters its live window.

Subcommands:
  auto    (default) Long-running scheduler.
  probe   Print the current decision once and exit. No side effects.
  replay  Load an archived NDJSON capture into runtime state for offline
          viewing (acts as if we just captured it).
  status  Print orchestrator + server health.

The script is stdlib-only. paho-mqtt is only required by the spawned
gateway subprocess, not by the orchestrator itself.
"""

from __future__ import annotations

import argparse
import json
import os
import signal
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

# Bring in openf1_client for OAuth2 token issuance. During live F1 sessions
# OpenF1 returns HTTP 401 on every endpoint (including historical ones)
# unless Authorization: Bearer is present, so the schedule probe must be
# authenticated even though we are only reading session metadata.
sys.path.insert(0, str(Path(__file__).resolve().parent))
try:
    from openf1_client import (  # noqa: E402
        OpenF1Error,
        config_from_environment,
        obtain_access_token,
    )
except ImportError:
    OpenF1Error = RuntimeError  # type: ignore[assignment, misc]
    config_from_environment = None  # type: ignore[assignment]
    obtain_access_token = None  # type: ignore[assignment]


ROOT = Path(__file__).resolve().parents[1]
RUNTIME_DIR = ROOT / "DataSeeds" / "openf1" / "live" / "runtime"
ARCHIVE_DIR = ROOT / "DataSeeds" / "openf1" / "live" / "archive"
SAMPLE_SEED_STATE = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.sample.json"
SNAPSHOT_BUILD_DIR = ROOT / "DataSeeds" / "build"
OPENF1_METADATA_DIR = ROOT / "DataSeeds" / "openf1" / "metadata"

NDJSON_PATH = RUNTIME_DIR / "openf1_live_messages.ndjson"
STATE_PATH = RUNTIME_DIR / "PitlineLiveState.current.json"
ORCHESTRATOR_LOG = RUNTIME_DIR / "pitline_live_auto.log"
ORCHESTRATOR_PID = RUNTIME_DIR / "pitline_live_auto.pid"
SCHEDULE_OVERRIDE_PATH = RUNTIME_DIR / "schedule_override.json"

OPENF1_API_BASE = "https://api.openf1.org"

# Three-state capture policy (per user spec):
#   IDLE      = not race day / outside target race window. Gateway off.
#               Use local schedule metadata only; do not fetch live data.
#   PRE_LIVE  = T-10min to T-0. Start one short MQTT capture pulse every
#               PRE_LIVE_TICK_SECONDS; roll up captured rows afterward.
#   LIVE      = T-0 to T_end+30min. Gateway on continuously. Accumulator
#               runs at the normal live cadence so the app sees fresh state.
LIVE_WINDOW_BEFORE = timedelta(minutes=10)
LIVE_WINDOW_AFTER = timedelta(minutes=30)
PRE_LIVE_TICK_SECONDS = 120       # 2 min between PRE_LIVE accumulator passes
PRE_LIVE_CAPTURE_SECONDS = 30      # short capture pulse; avoids continuous pre-race scraping

# Adaptive probe cadence. The orchestrator stays cheap when far from any
# session (one HTTPS GET every 30 min) and ramps up as a session approaches.
PROBE_INTERVAL_LIVE = 30          # in window: probe schedule every 30s
PROBE_INTERVAL_PRE = 30           # T-10min to T-0: tick often, capture every 2 min
PROBE_INTERVAL_NEAR = 60          # within 2h of window opening
PROBE_INTERVAL_TODAY = 300        # within 24h
PROBE_INTERVAL_FAR = 1800         # > 24h away
SERVER_HOST = "127.0.0.1"
SERVER_PORT = 8765


def now_utc() -> datetime:
    return datetime.now(timezone.utc)


def parse_iso(value: str) -> datetime | None:
    if not value:
        return None
    text = value.replace("Z", "+00:00") if value.endswith("Z") else value
    try:
        parsed = datetime.fromisoformat(text)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed.astimezone(timezone.utc)


def read_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def local_session_window(session_key: int) -> "SessionWindow" | None:
    for path in sorted(OPENF1_METADATA_DIR.glob("sessions.*.json")):
        try:
            sessions = read_json(path)
        except (OSError, json.JSONDecodeError):
            continue
        if not isinstance(sessions, list):
            continue
        for row in sessions:
            if row.get("session_key") == session_key:
                return SessionWindow.from_payload(row)
    return None


def load_schedule_overrides() -> dict[int, dict[str, Any]]:
    """Read user-supplied schedule overrides keyed by session_key.

    Lets us correct the orchestrator's view of a session's start/end
    when OpenF1's schedule lags behind a real-world change (weather
    delay, security advance, etc.). Auto-purges entries whose end has
    passed by more than 24 hours.
    """
    if not SCHEDULE_OVERRIDE_PATH.exists():
        return {}
    try:
        raw = json.loads(SCHEDULE_OVERRIDE_PATH.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}
    out: dict[int, dict[str, Any]] = {}
    cutoff = now_utc() - timedelta(hours=24)
    changed = False
    for key, value in raw.items():
        try:
            session_key = int(key)
        except (TypeError, ValueError):
            changed = True
            continue
        end = parse_iso(value.get("date_end") or "")
        if end is not None and end < cutoff:
            changed = True
            continue
        out[session_key] = value
    if changed:
        try:
            SCHEDULE_OVERRIDE_PATH.write_text(
                json.dumps({str(k): v for k, v in out.items()}, ensure_ascii=False, indent=2),
                encoding="utf-8",
            )
        except OSError:
            pass
    return out


def apply_overrides(sessions: list["SessionWindow"],
                    overrides: dict[int, dict[str, Any]]) -> list["SessionWindow"]:
    if not overrides:
        return sessions
    patched: list[SessionWindow] = []
    for session in sessions:
        if session.session_key in overrides:
            ov = overrides[session.session_key]
            new_start = parse_iso(ov.get("date_start") or "") or session.date_start
            new_end = parse_iso(ov.get("date_end") or "") or session.date_end
            patched.append(SessionWindow(
                session_key=session.session_key,
                meeting_key=session.meeting_key,
                session_name=session.session_name,
                country_name=session.country_name,
                date_start=new_start,
                date_end=new_end,
            ))
        else:
            patched.append(session)
    return patched


@dataclass
class SessionWindow:
    session_key: int | None
    meeting_key: int | None
    session_name: str | None
    country_name: str | None
    date_start: datetime | None
    date_end: datetime | None

    @classmethod
    def from_payload(cls, row: dict[str, Any]) -> "SessionWindow":
        return cls(
            session_key=row.get("session_key"),
            meeting_key=row.get("meeting_key"),
            session_name=row.get("session_name"),
            country_name=row.get("country_name"),
            date_start=parse_iso(row.get("date_start") or ""),
            date_end=parse_iso(row.get("date_end") or ""),
        )

    def label(self) -> str:
        bits = []
        if self.country_name:
            bits.append(self.country_name)
        if self.session_name:
            bits.append(self.session_name)
        if self.session_key is not None:
            bits.append(f"key={self.session_key}")
        return " ".join(bits) if bits else "<unknown session>"

    def live_window(self) -> tuple[datetime, datetime] | None:
        if self.date_start is None or self.date_end is None:
            return None
        return (self.date_start - LIVE_WINDOW_BEFORE, self.date_end + LIVE_WINDOW_AFTER)


class Orchestrator:
    def __init__(self,
                 *,
                 host: str,
                 port: int,
                 probe_interval: int,
                 capture_session_type: str) -> None:
        self.host = host
        self.port = port
        self.probe_interval = probe_interval  # used as override; otherwise adaptive
        self.capture_session_type = capture_session_type
        self.gateway: subprocess.Popen | None = None
        self.gateway_session_key: int | None = None
        self.gateway_mode: str | None = None
        self.capture_session_key: int | None = None
        self.server: subprocess.Popen | None = None
        self.last_state: str = "init"
        self.last_window: SessionWindow | None = None
        self.last_accumulate_at: float = 0.0
        self.last_pre_live_capture_at: float = 0.0
        self.stopping = False
        self.last_log: float = 0.0
        self.run_id: str | None = None
        self.started_at: str | None = None
        # Bearer token cache for OpenF1 schedule probes during live sessions.
        # Token TTL is 1 hour; we refresh 10 min before expiry.
        self._token: str | None = None
        self._token_expiry: float = 0.0

    # ---- logging -------------------------------------------------------

    def log(self, event: str, **fields: Any) -> None:
        record = {"ts": now_utc().isoformat().replace("+00:00", "Z"), "event": event}
        if self.run_id:
            record["runId"] = self.run_id
        if self.started_at:
            record["startedAt"] = self.started_at
        record.update(fields)
        line = json.dumps(record, ensure_ascii=False, separators=(",", ":"))
        print(line, flush=True)
        try:
            ORCHESTRATOR_LOG.parent.mkdir(parents=True, exist_ok=True)
            with ORCHESTRATOR_LOG.open("a", encoding="utf-8") as handle:
                handle.write(line + "\n")
        except OSError:
            pass

    def emit_heartbeat_if_due(self, state: str | None = None) -> None:
        if time.monotonic() - self.last_log < 60:
            return
        self.log("heartbeat",
                 state=state or self.last_state,
                 gateway=self.gateway_running(),
                 gateway_mode=self.gateway_mode,
                 server=self.server_running(),
                 state_file_exists=STATE_PATH.exists())
        self.last_log = time.monotonic()

    # ---- OpenF1 probe --------------------------------------------------

    def _ensure_token(self) -> str | None:
        """Return a valid OpenF1 Bearer token, refreshing if near expiry.

        Returns None if openf1_client is unavailable or .env.openf1 is
        missing — in that case the caller falls back to anonymous request,
        which works for free historical data but fails with 401 during a
        live F1 session.
        """
        if config_from_environment is None or obtain_access_token is None:
            return None
        if self._token and time.monotonic() < self._token_expiry:
            return self._token
        try:
            cfg = config_from_environment()
            if cfg.access_token:
                # explicit token override from .env.openf1
                self._token = cfg.access_token
                self._token_expiry = time.monotonic() + 3000  # assume ≥50min
                return self._token
            if not cfg.username or not cfg.password:
                return None
            response = obtain_access_token(cfg, timeout=10)
            token = response.get("access_token") if isinstance(response, dict) else None
            if not token:
                return None
            try:
                expires_in = int(response.get("expires_in") or 3600)
            except (TypeError, ValueError):
                expires_in = 3600
            self._token = token
            # Refresh 10 minutes before expiry.
            self._token_expiry = time.monotonic() + max(60, expires_in - 600)
            self.log("token_refreshed", expires_in_seconds=expires_in)
            return self._token
        except OpenF1Error as error:
            self.log("token_refresh_failed", error=str(error))
            return None
        except Exception as error:  # pragma: no cover  # noqa: BLE001
            self.log("token_refresh_failed", error=str(error))
            return None

    def _request_sessions(self, query: str) -> list[dict[str, Any]] | None:
        url = f"{OPENF1_API_BASE}/v1/sessions?{query}"
        headers = {"Accept": "application/json", "User-Agent": "PITLINE-live-auto/0.1"}
        token = self._ensure_token()
        if token:
            headers["Authorization"] = f"Bearer {token}"
        try:
            request = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(request, timeout=10) as response:
                payload = json.loads(response.read().decode("utf-8"))
        except urllib.error.HTTPError as error:
            # 401 likely means our token is missing or expired during a live
            # session. Force-refresh once and retry.
            if error.code == 401 and token is not None:
                self._token = None
                self._token_expiry = 0.0
                fresh = self._ensure_token()
                if fresh and fresh != token:
                    headers["Authorization"] = f"Bearer {fresh}"
                    try:
                        retry = urllib.request.Request(url, headers=headers)
                        with urllib.request.urlopen(retry, timeout=10) as response:
                            payload = json.loads(response.read().decode("utf-8"))
                    except (urllib.error.URLError, json.JSONDecodeError, OSError) as retry_error:
                        self.log("probe_failed", error=str(retry_error))
                        return None
                else:
                    self.log("probe_failed", error=f"HTTP 401 (no usable token)")
                    return None
            else:
                self.log("probe_failed", error=str(error))
                return None
        except (urllib.error.URLError, json.JSONDecodeError, TimeoutError, OSError) as error:
            self.log("probe_failed", error=str(error))
            return None
        return payload if isinstance(payload, list) else None

    def local_capture_session(self) -> SessionWindow | None:
        """Return the target capture session from local metadata.

        This is the default scheduler path for the long-running LaunchAgent.
        It intentionally avoids OpenF1 network reads while the app is outside
        the race capture window.
        """
        sessions: list[SessionWindow] = []
        for path in sorted(OPENF1_METADATA_DIR.glob("sessions.*.json")):
            try:
                rows = read_json(path)
            except (OSError, json.JSONDecodeError):
                continue
            if not isinstance(rows, list):
                continue
            for row in rows:
                if not self._matches_capture_session_type(row):
                    continue
                session = SessionWindow.from_payload(row)
                if session.date_start is not None and session.date_end is not None:
                    sessions.append(session)
        sessions = apply_overrides(sessions, load_schedule_overrides())
        return self._choose_session(sessions)

    def probe_latest_session(self) -> SessionWindow | None:
        return self.local_capture_session()

    def probe_latest_openf1_session(self) -> SessionWindow | None:
        """Return the target session from OpenF1's current latest meeting.

        Uses meeting_key=latest so we can see all sessions of the active
        weekend (P1, Sprint, Quali, Race), not just the most-recently
        started one. Picks:
          1. any session whose live window covers `now`, or
          2. the closest upcoming session, or
          3. the most-recent past session (last item).
        """
        payload = self._request_sessions("meeting_key=latest")
        if not payload:
            # Fallback: if probe failed (e.g. 401 + no token) but we have
            # an active override, synthesize a SessionWindow from it so
            # the orchestrator still enters PRE_LIVE/LIVE on schedule.
            return self._fallback_from_override()
        sessions = [
            SessionWindow.from_payload(row)
            for row in payload
            if self._matches_capture_session_type(row)
        ]
        sessions = apply_overrides(sessions, load_schedule_overrides())
        sessions = [s for s in sessions if s.date_start is not None and s.date_end is not None]
        return self._choose_session(sessions)

    def _matches_capture_session_type(self, row: dict[str, Any]) -> bool:
        wanted = self.capture_session_type.strip().lower()
        if wanted in {"", "any", "*"}:
            return True
        session_type = str(row.get("session_type") or "").strip().lower()
        session_name = str(row.get("session_name") or "").strip().lower()
        if wanted.startswith("session_type:"):
            return session_type == wanted.split(":", 1)[1].strip()
        if wanted in {"race", "race_session", "r"}:
            # OpenF1 marks Sprint as session_type=Race, so default PITLINE
            # race-day capture must match the actual session name instead.
            return session_name == "race"
        return session_name == wanted or session_type == wanted

    def _choose_session(self, sessions: list[SessionWindow]) -> SessionWindow | None:
        if not sessions:
            return None
        now = now_utc()
        for session in sessions:
            window = session.live_window()
            if window and window[0] <= now <= window[1]:
                return session
        upcoming = [s for s in sessions if s.date_start is not None and s.date_start > now]
        if upcoming:
            upcoming.sort(key=lambda s: s.date_start)  # type: ignore[arg-type]
            return upcoming[0]
        sessions.sort(key=lambda s: s.date_start)  # type: ignore[arg-type]
        return sessions[-1]

    def _fallback_from_override(self) -> SessionWindow | None:
        """If OpenF1 schedule probe fails entirely, look at the override
        file and synthesize a SessionWindow from any active entry. This
        lets the orchestrator still enter LIVE state during a session
        when our credentials have expired or OpenF1 is unreachable.
        """
        overrides = load_schedule_overrides()
        if not overrides:
            return None
        now = now_utc()
        candidates: list[SessionWindow] = []
        for key, value in overrides.items():
            start = parse_iso(value.get("date_start") or "")
            end = parse_iso(value.get("date_end") or "")
            if start is None or end is None:
                continue
            candidates.append(SessionWindow(
                session_key=key,
                meeting_key=None,
                session_name="(override)",
                country_name=None,
                date_start=start,
                date_end=end,
            ))
        if not candidates:
            return None
        for s in candidates:
            window = s.live_window()
            if window and window[0] <= now <= window[1]:
                self.log("probe_fallback_override", session_key=s.session_key)
                return s
        candidates.sort(key=lambda s: s.date_start)  # type: ignore[arg-type]
        return candidates[0]

    # ---- subprocess lifecycle ------------------------------------------

    def server_running(self) -> bool:
        if self.server is None:
            return False
        return self.server.poll() is None

    def start_server(self) -> None:
        if self.server_running():
            return
        if not self._port_available():
            self.log("server_skip_port_busy", port=self.port)
            return
        cmd = [
            sys.executable,
            str(ROOT / "Scripts" / "serve_pitline_live_state.py"),
            "--state", str(STATE_PATH),
            "--host", self.host,
            "--port", str(self.port),
            "--quiet",
        ]
        self.server = subprocess.Popen(cmd, cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
        self.log("server_started", pid=self.server.pid, port=self.port)

    def stop_server(self) -> None:
        if not self.server_running():
            self.server = None
            return
        assert self.server is not None
        self.server.terminate()
        try:
            self.server.wait(timeout=5)
        except subprocess.TimeoutExpired:
            self.server.kill()
        self.log("server_stopped")
        self.server = None

    def _port_available(self) -> bool:
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
            sock.settimeout(0.5)
            try:
                sock.connect((self.host, self.port))
                return False
            except (ConnectionRefusedError, OSError):
                return True

    def gateway_running(self) -> bool:
        if self.gateway is None:
            return False
        return self.gateway.poll() is None

    def start_gateway_for(self,
                          window: SessionWindow,
                          *,
                          mode: str,
                          duration_seconds: int | None = None) -> None:
        if window.date_end is None:
            self.log("gateway_skip_no_end", session=window.label())
            return
        if (
            self.gateway_running()
            and self.gateway_session_key == window.session_key
            and self.gateway_mode == mode
        ):
            return
        if self.gateway_running():
            self.log(
                "gateway_replace",
                from_key=self.gateway_session_key,
                to_key=window.session_key,
                from_mode=self.gateway_mode,
                to_mode=mode,
            )
            self.stop_gateway()

        # Truncate only when the target session changes. PRE_LIVE pulses for
        # the same session append to the same runtime file; a later LIVE
        # transition then continues from those rows instead of losing warmup
        # context. A new race/session always starts clean.
        NDJSON_PATH.parent.mkdir(parents=True, exist_ok=True)
        if self.capture_session_key != window.session_key:
            try:
                NDJSON_PATH.unlink()
            except FileNotFoundError:
                pass
            self.capture_session_key = window.session_key

        deadline = window.date_end + LIVE_WINDOW_AFTER
        seconds = duration_seconds or max(60, int((deadline - now_utc()).total_seconds()))
        cmd = [
            sys.executable,
            str(ROOT / "Scripts" / "openf1_live_gateway.py"),
            "--output", str(NDJSON_PATH),
            "--duration", str(seconds),
        ]
        self.gateway = subprocess.Popen(cmd, cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
        self.gateway_session_key = window.session_key
        self.gateway_mode = mode
        self.log("gateway_started", pid=self.gateway.pid, session=window.label(), mode=mode, duration_s=seconds)

    def stop_gateway(self) -> None:
        if not self.gateway_running():
            self.gateway = None
            self.gateway_session_key = None
            return
        assert self.gateway is not None
        self.gateway.terminate()
        try:
            self.gateway.wait(timeout=10)
        except subprocess.TimeoutExpired:
            self.gateway.kill()
        self.log("gateway_stopped")
        self.gateway = None
        self.gateway_session_key = None
        self.gateway_mode = None

    def reap_gateway_if_dead(self) -> dict[str, Any] | None:
        if self.gateway is not None and self.gateway.poll() is not None:
            ended = {
                "returncode": self.gateway.returncode,
                "session_key": self.gateway_session_key,
                "mode": self.gateway_mode,
            }
            self.log("gateway_exited", **ended)
            self.gateway = None
            self.gateway_session_key = None
            self.gateway_mode = None
            return ended
        return None

    # ---- accumulator ---------------------------------------------------

    def run_accumulator(self) -> None:
        if not NDJSON_PATH.exists():
            return
        # Safety: if the runtime NDJSON only contains gateway events
        # (no actual v1/* topic messages), running the accumulator would
        # wipe the previous state.json with an empty result. This happens
        # when OpenF1 stops broadcasting earlier than the live window
        # closes (post-race silence) or when the gateway connected but
        # never received messages. Better to keep the last good frame.
        if not self._ndjson_has_messages():
            return
        seed = self._best_seed_for_current_session()
        cmd = [
            sys.executable,
            str(ROOT / "Scripts" / "accumulate_openf1_live_state.py"),
            "--input", str(NDJSON_PATH),
            "--seed-state", str(seed),
            "--output", str(STATE_PATH),
        ]
        try:
            subprocess.run(cmd, cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                           timeout=15, check=False)
        except subprocess.TimeoutExpired:
            self.log("accumulator_timeout")

    def _ndjson_has_messages(self) -> bool:
        """Return True if NDJSON contains at least one MQTT topic row.

        We treat lines with `event` keys (gateway_started / connected /
        token_refreshed) as bookkeeping, not data. If only those exist,
        accumulator would produce a near-empty state.
        """
        try:
            with NDJSON_PATH.open("r", encoding="utf-8") as handle:
                for line in handle:
                    line = line.strip()
                    if not line:
                        continue
                    try:
                        row = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    if "topic" in row:
                        return True
        except OSError:
            return False
        return False

    def _best_seed_for_current_session(self) -> Path:
        """Return a session-specific seed for the active capture.

        The old fallback was the bundled Japan sample seed. That is unsafe
        for future live races: its meeting/session keys make the accumulator
        reject Canada/Miami/etc. messages. We now materialize a dynamic seed
        from the local season snapshot and OpenF1 session metadata whenever a
        specific archive seed is missing or has a stale race identity.
        """
        window = self.last_window
        if window is None and self.gateway_session_key is not None:
            window = local_session_window(self.gateway_session_key)
        if window is None:
            return SAMPLE_SEED_STATE
        return self.seed_for_window(window, status="live")

    def seed_for_window(self,
                        window: SessionWindow,
                        *,
                        status: str,
                        output: Path | None = None) -> Path:
        local_race, local_session_type = self._local_race_for_window(window)
        archive_seed = self._archive_seed_for_window(window)

        if local_race is None:
            return archive_seed or SAMPLE_SEED_STATE

        identity_seed = archive_seed or self._latest_identity_seed() or SAMPLE_SEED_STATE
        seed_data = read_json(identity_seed) if identity_seed.is_file() else {}
        standings = seed_data.get("standings", []) if isinstance(seed_data, dict) else []
        session_key = window.session_key
        meeting_key = window.meeting_key
        year = int(local_race.get("year") or (window.date_start.year if window.date_start else now_utc().year))
        race_id = local_race["id"]
        session_code = local_session_type or self._session_code(window)
        session_name = window.session_name or self._session_name_for_code(session_code)
        laps = self._total_laps(local_race)
        start_at = window.date_start.isoformat().replace("+00:00", "Z") if window.date_start else None

        seed = {
            "schemaVersion": "pitline-live-state-v0",
            "generatedAt": now_utc().isoformat().replace("+00:00", "Z"),
            "source": {
                "kind": "pitline-dynamic-live-seed",
                "transport": "local-openf1-metadata",
                "meetingKey": meeting_key,
                "sessionKey": session_key,
                "raceSessionId": f"{year}-{race_id}-{session_code}",
                "identitySeed": relative(identity_seed),
            },
            "race": {
                "year": year,
                "round": local_race.get("round"),
                "raceId": race_id,
                "rawRaceId": f"{year}-{race_id}",
                "name": local_race.get("name") or window.country_name or race_id,
                "circuitId": local_race.get("circuitId"),
                "sessionName": session_name,
                "status": status,
            },
            "clock": {
                "state": "unknown",
                "lap": None,
                "totalLaps": laps,
                "flagState": None,
                "lastUpdatedAt": start_at,
            },
            "standings": standings,
        }

        target = output or RUNTIME_DIR / f"PitlineLiveState.seed_dynamic_{session_key or 'current'}.json"
        write_json(target, seed)
        return target

    def _archive_seed_for_window(self, window: SessionWindow) -> Path | None:
        if window.session_key is None:
            return None
        specific = ARCHIVE_DIR / str(window.session_key) / f"PitlineLiveState.seed_{window.session_key}.json"
        return specific if specific.is_file() else None

    def _latest_identity_seed(self) -> Path | None:
        seeds = sorted(ARCHIVE_DIR.glob("*/PitlineLiveState.seed_*.json"))
        return seeds[-1] if seeds else None

    def _local_race_for_window(self, window: SessionWindow) -> tuple[dict[str, Any] | None, str | None]:
        year = window.date_start.year if window.date_start else now_utc().year
        snapshot_path = SNAPSHOT_BUILD_DIR / f"PitlineSnapshot.{year}.json"
        if not snapshot_path.is_file():
            return None, None
        snapshot = read_json(snapshot_path)
        races = snapshot.get("races", [])
        if not isinstance(races, list):
            return None, None

        # OpenF1 can revise a session's clock after the static PITLINE
        # calendar was generated. The meeting key is the most stable bridge
        # between OpenF1 and the local race identity in that case.
        if window.meeting_key is not None:
            meeting_key = str(window.meeting_key)
            season_races = read_json(ROOT / "DataSeeds" / "seasons" / str(year) / "races.json")
            race_ids = {
                str(race.get("id") or "")
                for race in season_races
                if str(race.get("meetingKey") or "") == meeting_key
            } if isinstance(season_races, list) else set()
            race_ids.update({
                race_id.removeprefix(f"{year}-")
                for race_id in list(race_ids)
            })
            for race in races:
                if str(race.get("meetingKey") or "") == meeting_key or str(race.get("id") or "") in race_ids:
                    return race, self._session_code(window)

        # Strongest match: the OpenF1 session starts at the same instant as
        # one of the app's structured session.startAt values.
        if window.date_start is not None:
            for race in races:
                for session in race.get("sessions", []):
                    session_start = parse_iso(session.get("startAt") or "")
                    if session_start and abs((session_start - window.date_start).total_seconds()) <= 300:
                        return race, str(session.get("type", "")).lower()

        # Race sessions can also match directly against raceStartAt.
        if window.date_start is not None:
            for race in races:
                race_start = parse_iso(race.get("raceStartAt") or "")
                if race_start and abs((race_start - window.date_start).total_seconds()) <= 300:
                    return race, "race"

        meeting = self._meeting_for_window(window, year)
        if meeting:
            meeting_start = parse_iso(meeting.get("date_start") or "")
            meeting_end = parse_iso(meeting.get("date_end") or "")
            if meeting_start and meeting_end:
                for race in races:
                    race_start = parse_iso(race.get("raceStartAt") or "")
                    if race_start and meeting_start <= race_start <= meeting_end:
                        return race, self._session_code(window)

        return None, None

    def _meeting_for_window(self, window: SessionWindow, year: int) -> dict[str, Any] | None:
        if window.meeting_key is None:
            return None
        meetings_path = OPENF1_METADATA_DIR / f"meetings.{year}.json"
        if not meetings_path.is_file():
            return None
        meetings = read_json(meetings_path)
        if not isinstance(meetings, list):
            return None
        return next((row for row in meetings if row.get("meeting_key") == window.meeting_key), None)

    def _session_code(self, window: SessionWindow) -> str:
        name = (window.session_name or "").strip().lower()
        if name == "race":
            return "race"
        if name == "sprint":
            return "spr"
        if "sprint qualifying" in name:
            return "sq"
        if "qualifying" in name:
            return "q"
        if "practice 1" in name:
            return "fp1"
        if "practice 2" in name:
            return "fp2"
        if "practice 3" in name:
            return "fp3"
        return "session"

    def _session_name_for_code(self, code: str) -> str:
        return {
            "race": "Race",
            "spr": "Sprint",
            "sq": "Sprint Qualifying",
            "q": "Qualifying",
            "fp1": "Practice 1",
            "fp2": "Practice 2",
            "fp3": "Practice 3",
        }.get(code, "Session")

    def _total_laps(self, race: dict[str, Any]) -> int | None:
        for stat in race.get("stats", []):
            if stat.get("label") == "比赛圈数":
                try:
                    return int(stat.get("value"))
                except (TypeError, ValueError):
                    return None
        return None

    def archive_capture(self, session_key: int) -> None:
        if not NDJSON_PATH.exists() or NDJSON_PATH.stat().st_size == 0:
            return
        target_dir = ARCHIVE_DIR / str(session_key)
        target_dir.mkdir(parents=True, exist_ok=True)
        stamp = now_utc().strftime("%Y%m%dT%H%M%SZ")
        target = target_dir / f"openf1_live_messages.{stamp}.ndjson"
        try:
            target.write_bytes(NDJSON_PATH.read_bytes())
            self.log("capture_archived", session_key=session_key, path=str(target.relative_to(ROOT)))
        except OSError as error:
            self.log("archive_failed", error=str(error))

    # ---- state machine -------------------------------------------------

    def decide_state(self, window: SessionWindow | None) -> str:
        """Three-state semantics matching the user-requested capture
        schedule:
          - IDLE: outside any session window
          - PRE_LIVE: [start - 10min, start) - short capture every 2 min
          - LIVE: [start, end + 30min] - continuous full-rate capture
        """
        if window is None or window.date_start is None or window.date_end is None:
            return "IDLE"
        now = now_utc()
        start = window.date_start
        end = window.date_end + LIVE_WINDOW_AFTER
        pre = start - LIVE_WINDOW_BEFORE
        if start <= now <= end:
            return "LIVE"
        if pre <= now < start:
            return "PRE_LIVE"
        return "IDLE"

    def tick(self) -> None:
        ended_gateway = self.reap_gateway_if_dead()
        if ended_gateway and ended_gateway.get("mode") == "pre_live_pulse":
            self.run_accumulator()
            self.last_accumulate_at = time.monotonic()

        # API server should always be running so the iOS app always has
        # something to connect to.
        self.start_server()

        window = self.probe_latest_session()
        state = self.decide_state(window)

        if state != self.last_state:
            self.log(
                "state_change",
                from_state=self.last_state,
                to_state=state,
                session=window.label() if window else None,
                window_start=window.live_window()[0].isoformat().replace("+00:00", "Z") if window and window.live_window() else None,
                window_end=window.live_window()[1].isoformat().replace("+00:00", "Z") if window and window.live_window() else None,
            )
        self.last_state = state
        self.last_window = window

        if state == "LIVE" and window is not None:
            self.start_gateway_for(window, mode="live")
            self.run_accumulator()
            self.last_accumulate_at = time.monotonic()
        elif state == "PRE_LIVE" and window is not None:
            # Warmup: do not keep MQTT connected continuously before the
            # race. Start one short capture pulse every two minutes, then
            # roll up whatever the pulse captured after it exits.
            capture_due = (
                self.last_pre_live_capture_at == 0.0
                or time.monotonic() - self.last_pre_live_capture_at >= PRE_LIVE_TICK_SECONDS
            )
            if capture_due and not self.gateway_running():
                self.start_gateway_for(
                    window,
                    mode="pre_live_pulse",
                    duration_seconds=PRE_LIVE_CAPTURE_SECONDS,
                )
                self.last_pre_live_capture_at = time.monotonic()
        else:
            if self.gateway_running():
                # Outside both windows. Stop and archive what we captured.
                key = self.gateway_session_key
                self.stop_gateway()
                if key is not None:
                    self.archive_capture(key)
                # One last accumulator pass so the runtime state ends on
                # the final frame even if the gateway died mid-flight.
                self.run_accumulator()
                self.last_accumulate_at = time.monotonic()
            self.last_pre_live_capture_at = 0.0

        # Heartbeat is logging-only; it never triggers schedule probes or capture.
        self.emit_heartbeat_if_due(state)

    def adaptive_sleep_seconds(self) -> int:
        """Pick the next sleep interval based on which schedule state we
        are in and how close the next session is."""
        if self.last_state == "LIVE":
            return PROBE_INTERVAL_LIVE
        if self.last_state == "PRE_LIVE":
            return PROBE_INTERVAL_PRE
        window = self.last_window
        if window is None or window.date_start is None:
            return PROBE_INTERVAL_TODAY
        now = now_utc()
        seconds_until_pre = (window.date_start - LIVE_WINDOW_BEFORE - now).total_seconds()
        if seconds_until_pre <= 0:
            return PROBE_INTERVAL_NEAR
        if seconds_until_pre <= 7200:         # within 2h of T-10min
            return PROBE_INTERVAL_NEAR
        if seconds_until_pre <= 86400:        # within 24h
            return PROBE_INTERVAL_TODAY
        return PROBE_INTERVAL_FAR             # > 1 day away

    def run_forever(self) -> None:
        self.write_pid()
        self.started_at = now_utc().isoformat().replace("+00:00", "Z")
        self.run_id = f"{os.getpid()}-{int(time.time())}"
        self.last_log = time.monotonic() - 60
        try:
            self.log("orchestrator_started", host=self.host, port=self.port,
                     schedule_source="local-metadata",
                     capture_session_type=self.capture_session_type,
                     probe_intervals={"live": PROBE_INTERVAL_LIVE,
                                      "pre_live": PROBE_INTERVAL_PRE,
                                      "near": PROBE_INTERVAL_NEAR,
                                      "today": PROBE_INTERVAL_TODAY,
                                      "far": PROBE_INTERVAL_FAR},
                     pre_live_minutes=int(LIVE_WINDOW_BEFORE.total_seconds() // 60),
                     pre_live_accumulate_seconds=PRE_LIVE_TICK_SECONDS,
                     pre_live_capture_seconds=PRE_LIVE_CAPTURE_SECONDS,
                     post_session_buffer_minutes=int(LIVE_WINDOW_AFTER.total_seconds() // 60))
            while not self.stopping:
                try:
                    self.tick()
                except Exception as error:
                    self.log("tick_error", error=str(error))
                # Sleep in 1-second slices so SIGINT/SIGTERM is honored
                # quickly even when the adaptive interval is long.
                target = self.adaptive_sleep_seconds()
                slept = 0
                while slept < target and not self.stopping:
                    time.sleep(1)
                    self.emit_heartbeat_if_due()
                    slept += 1
        finally:
            self.shutdown()

    def shutdown(self) -> None:
        self.log("orchestrator_stopping")
        self.stop_gateway()
        self.stop_server()
        try:
            ORCHESTRATOR_PID.unlink()
        except FileNotFoundError:
            pass

    def write_pid(self) -> None:
        try:
            ORCHESTRATOR_PID.parent.mkdir(parents=True, exist_ok=True)
            ORCHESTRATOR_PID.write_text(str(os.getpid()), encoding="utf-8")
        except OSError:
            pass

    def install_signal_handlers(self) -> None:
        def handler(signum: int, _frame: Any) -> None:
            self.log("signal_received", signal=signum)
            self.stopping = True
        signal.signal(signal.SIGINT, handler)
        signal.signal(signal.SIGTERM, handler)


# ---- subcommands -------------------------------------------------------

def cmd_auto(args: argparse.Namespace) -> int:
    orchestrator = Orchestrator(host=args.host, port=args.port,
                                probe_interval=args.probe_interval,
                                capture_session_type=args.capture_session_type)
    orchestrator.install_signal_handlers()
    orchestrator.run_forever()
    return 0


def cmd_probe(args: argparse.Namespace) -> int:
    """One-shot: print current state, the chosen session, the full
    weekend schedule, and what cadence the orchestrator would use."""
    orchestrator = Orchestrator(
        host=args.host,
        port=args.port,
        probe_interval=args.probe_interval,
        capture_session_type=args.capture_session_type,
    )
    chosen = (
        orchestrator.probe_latest_openf1_session()
        if args.network_schedule
        else orchestrator.probe_latest_session()
    )
    weekend = _probe_weekend_sessions(args.capture_session_type) if args.network_schedule else []
    state = orchestrator.decide_state(chosen)

    now = now_utc()
    orchestrator.last_window = chosen
    sleep_s = orchestrator.adaptive_sleep_seconds()

    out: dict[str, Any] = {
        "state": state,
        "now": now.isoformat().replace("+00:00", "Z"),
        "next_probe_in_seconds": sleep_s,
        "schedule_source": "openf1-network" if args.network_schedule else "local-metadata",
        "capture_session_type": args.capture_session_type,
        "schedule": {
            "pre_live_minutes_before_start": int(LIVE_WINDOW_BEFORE.total_seconds() // 60),
            "pre_live_accumulate_seconds": PRE_LIVE_TICK_SECONDS,
            "pre_live_capture_seconds": PRE_LIVE_CAPTURE_SECONDS,
            "live_buffer_minutes_after_end": int(LIVE_WINDOW_AFTER.total_seconds() // 60),
        },
    }
    if chosen is not None:
        out["chosen_session"] = _session_summary(chosen, now)
    if weekend:
        out["weekend_schedule"] = [_session_summary(s, now) for s in weekend]
    print(json.dumps(out, ensure_ascii=False, indent=2))
    return 0


def _probe_weekend_sessions(capture_session_type: str) -> list[SessionWindow]:
    """Standalone helper for the `probe` CLI subcommand. Reuses the
    Orchestrator's authenticated request path so we get the same
    behavior whether you're checking via probe or via the long-lived
    auto loop."""
    transient = Orchestrator(
        host=SERVER_HOST,
        port=SERVER_PORT,
        probe_interval=PROBE_INTERVAL_LIVE,
        capture_session_type=capture_session_type,
    )
    payload = transient._request_sessions("meeting_key=latest")  # noqa: SLF001
    if not payload:
        return []
    sessions = [
        SessionWindow.from_payload(row)
        for row in payload
        if transient._matches_capture_session_type(row)  # noqa: SLF001
    ]
    sessions = apply_overrides(sessions, load_schedule_overrides())
    sessions = [s for s in sessions if s.date_start is not None]
    sessions.sort(key=lambda s: s.date_start)  # type: ignore[arg-type]
    return sessions


def _session_summary(window: SessionWindow, now: datetime) -> dict[str, Any]:
    summary: dict[str, Any] = {
        "session_key": window.session_key,
        "name": window.session_name,
        "country": window.country_name,
        "date_start_utc": window.date_start.isoformat().replace("+00:00", "Z") if window.date_start else None,
        "date_end_utc": window.date_end.isoformat().replace("+00:00", "Z") if window.date_end else None,
    }
    if window.date_start is None or window.date_end is None:
        return summary
    pre_at = window.date_start - LIVE_WINDOW_BEFORE
    start_at = window.date_start
    close_at = window.date_end + LIVE_WINDOW_AFTER
    until_pre = (pre_at - now).total_seconds()
    if until_pre > 0:
        summary["status"] = "upcoming"
        summary["pre_live_in"] = _human_duration(until_pre)
        summary["starts_in"] = _human_duration((start_at - now).total_seconds())
    elif now < start_at:
        summary["status"] = "PRE_LIVE"
        summary["starts_in"] = _human_duration((start_at - now).total_seconds())
    elif now <= close_at:
        summary["status"] = "LIVE"
        summary["closes_in"] = _human_duration((close_at - now).total_seconds())
    else:
        summary["status"] = "past"
        summary["ended"] = _human_duration((now - close_at).total_seconds()) + " ago"
    return summary


def _human_duration(seconds: float) -> str:
    seconds = int(abs(seconds))
    days, rem = divmod(seconds, 86400)
    hours, rem = divmod(rem, 3600)
    minutes, _ = divmod(rem, 60)
    parts: list[str] = []
    if days:
        parts.append(f"{days}d")
    if hours:
        parts.append(f"{hours}h")
    if minutes or not parts:
        parts.append(f"{minutes}m")
    return " ".join(parts)


def cmd_status(args: argparse.Namespace) -> int:
    pid = None
    if ORCHESTRATOR_PID.exists():
        try:
            pid = int(ORCHESTRATOR_PID.read_text().strip())
        except (OSError, ValueError):
            pid = None
    alive = False
    signal_permission_denied = False
    if pid is not None:
        try:
            os.kill(pid, 0)
            alive = True
        except PermissionError:
            # Codex/macOS sandbox can deny signal permission even for a
            # process launchd still reports as running. Treat that as alive
            # but surface the diagnostic so strict gates do not flag a stale
            # pid file incorrectly.
            alive = True
            signal_permission_denied = True
        except OSError:
            alive = False
    server_alive = False
    server_permission_denied = False
    server_error: str | None = None
    try:
        with socket.create_connection((args.host, args.port), timeout=1):
            server_alive = True
    except PermissionError as error:
        server_permission_denied = True
        server_error = str(error)
    except OSError:
        server_alive = False
    state_info: dict[str, Any] = {"exists": STATE_PATH.exists()}
    if STATE_PATH.exists():
        try:
            data = json.loads(STATE_PATH.read_text(encoding="utf-8"))
            state_info["generatedAt"] = data.get("generatedAt")
            state_info["raceId"] = data.get("race", {}).get("raceId")
            state_info["lap"] = data.get("clock", {}).get("lap")
            state_info["status"] = data.get("race", {}).get("status")
        except (OSError, json.JSONDecodeError):
            pass
    log_info: dict[str, Any] = {"exists": ORCHESTRATOR_LOG.exists()}
    if ORCHESTRATOR_LOG.exists():
        last_event: dict[str, Any] | None = None
        last_heartbeat: dict[str, Any] | None = None
        current_run_id: str | None = None
        current_started_at: str | None = None
        current_events: list[dict[str, Any]] = []
        try:
            lines = ORCHESTRATOR_LOG.read_text(encoding="utf-8").splitlines()[-1000:]
            for line in lines:
                try:
                    event = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if isinstance(event, dict):
                    if event.get("event") == "orchestrator_started":
                        current_run_id = event.get("runId")
                        current_started_at = event.get("startedAt") or event.get("ts")
                        current_events = [event]
                    elif current_run_id is not None and event.get("runId") == current_run_id:
                        current_events.append(event)
                    elif current_run_id is None and event.get("runId"):
                        current_run_id = event.get("runId")
                        current_started_at = event.get("startedAt")
                        current_events = [event]
            relevant_events = current_events if current_events else []
            for event in relevant_events:
                last_event = event
                if event.get("event") == "heartbeat":
                    last_heartbeat = event
            if current_run_id or current_started_at:
                log_info["currentRun"] = {
                    **({"runId": current_run_id} if current_run_id else {}),
                    **({"startedAt": current_started_at} if current_started_at else {}),
                }
            if last_event is None:
                # Fall back only when the log does not contain a run marker,
                # such as immediately after upgrading from an older runtime.
                for line in lines:
                    try:
                        event = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    if isinstance(event, dict):
                        last_event = event
                        if event.get("event") == "heartbeat":
                            last_heartbeat = event
            if last_event:
                log_info["lastEvent"] = last_event
            if last_heartbeat:
                log_info["lastHeartbeat"] = last_heartbeat
            elif current_run_id or current_started_at:
                log_info["lastHeartbeat"] = None
                log_info["lastHeartbeatPending"] = True
        except OSError:
            pass
    print(json.dumps({
        "orchestrator": {
            "pid": pid,
            "alive": alive,
            "pidFile": relative(ORCHESTRATOR_PID),
            "pidFileStale": pid is not None and not alive,
            "signalPermissionDenied": signal_permission_denied,
        },
        "server": {
            "host": args.host,
            "port": args.port,
            "reachable": server_alive,
            "permissionDenied": server_permission_denied,
            **({"error": server_error} if server_error else {}),
        },
        "runtime_state": state_info,
        "log": log_info,
        "ndjson_size": NDJSON_PATH.stat().st_size if NDJSON_PATH.exists() else 0,
    }, ensure_ascii=False, indent=2))
    return 0


def cmd_seed(args: argparse.Namespace) -> int:
    window = local_session_window(args.session_key)
    if window is None:
        print(f"seed: session_key not found in local OpenF1 metadata: {args.session_key}", file=sys.stderr)
        return 1
    orchestrator = Orchestrator(
        host=args.host,
        port=args.port,
        probe_interval=args.probe_interval,
        capture_session_type=args.capture_session_type,
    )
    seed_path = orchestrator.seed_for_window(window, status=args.status, output=args.output)
    seed = read_json(seed_path)
    print(json.dumps({
        "seed": relative(seed_path),
        "race": seed.get("race"),
        "source": seed.get("source"),
        "standings": len(seed.get("standings", [])),
    }, ensure_ascii=False, indent=2))
    return 0


def cmd_override(args: argparse.Namespace) -> int:
    """Set, list, or clear a schedule override for a session_key.

    Use when OpenF1's published schedule lags a real-world change
    (race moved earlier/later by stewards, weather delay, etc.).
    """
    SCHEDULE_OVERRIDE_PATH.parent.mkdir(parents=True, exist_ok=True)
    current = load_schedule_overrides()

    if args.list:
        print(json.dumps(current, ensure_ascii=False, indent=2))
        return 0

    if args.clear:
        if args.session_key is None:
            SCHEDULE_OVERRIDE_PATH.unlink(missing_ok=True)
            print(json.dumps({"cleared": "all"}, ensure_ascii=False, indent=2))
            return 0
        current.pop(args.session_key, None)
        SCHEDULE_OVERRIDE_PATH.write_text(
            json.dumps({str(k): v for k, v in current.items()}, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        print(json.dumps({"cleared": args.session_key}, ensure_ascii=False, indent=2))
        return 0

    if args.session_key is None or args.start is None:
        print("override: --session-key and --start are required when setting", file=sys.stderr)
        return 2

    start_dt = parse_iso(args.start)
    if start_dt is None:
        print(f"override: invalid --start: {args.start}", file=sys.stderr)
        return 2
    end_dt = parse_iso(args.end) if args.end else None
    if end_dt is None and args.duration is not None:
        end_dt = start_dt + timedelta(minutes=args.duration)
    if end_dt is None:
        print("override: provide either --end or --duration", file=sys.stderr)
        return 2

    current[args.session_key] = {
        "date_start": start_dt.isoformat().replace("+00:00", "Z"),
        "date_end": end_dt.isoformat().replace("+00:00", "Z"),
        "set_at": now_utc().isoformat().replace("+00:00", "Z"),
        "note": args.note or "",
    }
    SCHEDULE_OVERRIDE_PATH.write_text(
        json.dumps({str(k): v for k, v in current.items()}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(json.dumps({
        "set": {
            "session_key": args.session_key,
            **current[args.session_key],
        },
        "note": "Orchestrator (if running via LaunchAgent) picks this up on next probe; usually within 5 min.",
    }, ensure_ascii=False, indent=2))
    return 0


def cmd_replay(args: argparse.Namespace) -> int:
    """Load an archived NDJSON capture into the runtime state file."""
    candidate = Path(args.source)
    if not candidate.is_absolute():
        candidate = ROOT / candidate
    if not candidate.exists():
        archive = ARCHIVE_DIR / args.source
        if archive.is_dir():
            ndjsons = sorted(archive.glob("*.ndjson"))
            if not ndjsons:
                print(f"no NDJSON files under {archive}", file=sys.stderr)
                return 1
            candidate = ndjsons[-1]
    if not candidate.exists():
        print(f"replay source not found: {candidate}", file=sys.stderr)
        return 1
    NDJSON_PATH.parent.mkdir(parents=True, exist_ok=True)
    NDJSON_PATH.write_bytes(candidate.read_bytes())
    seed = SAMPLE_SEED_STATE
    session_key: int | None = None
    try:
        session_key = int(args.source)
    except ValueError:
        for part in candidate.parts:
            if part.isdigit():
                session_key = int(part)
    if session_key is not None:
        window = local_session_window(session_key)
        if window is not None:
            replay_orchestrator = Orchestrator(
                host=args.host,
                port=args.port,
                probe_interval=args.probe_interval,
                capture_session_type=args.capture_session_type,
            )
            seed = replay_orchestrator.seed_for_window(window, status="liveReplay")
    cmd = [
        sys.executable,
        str(ROOT / "Scripts" / "accumulate_openf1_live_state.py"),
        "--input", str(NDJSON_PATH),
        "--seed-state", str(seed),
        "--output", str(STATE_PATH),
    ]
    completed = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    print(json.dumps({
        "replayed_from": str(candidate),
        "seed_state": relative(seed),
        "ndjson_size": NDJSON_PATH.stat().st_size,
        "accumulator_returncode": completed.returncode,
        "accumulator_summary": completed.stdout.strip().splitlines()[-1] if completed.stdout else "",
    }, ensure_ascii=False, indent=2))
    return completed.returncode


def main() -> int:
    parser = argparse.ArgumentParser(description="PITLINE live capture orchestrator.")
    parser.add_argument("--host", default=SERVER_HOST)
    parser.add_argument("--port", type=int, default=SERVER_PORT)
    parser.add_argument("--probe-interval", type=int, default=PROBE_INTERVAL_LIVE,
                        help="Probe cadence override (default uses adaptive: 30s LIVE/PRE tick / 60s near / 300s today / 1800s far).")
    parser.add_argument("--capture-session-type", default="Race",
                        help="Local schedule session type to capture. Default: Race. Use 'any' only for manual experiments.")
    sub = parser.add_subparsers(dest="command")

    sub.add_parser("auto", help="Run the orchestrator forever (default).")
    probe = sub.add_parser("probe", help="Print current session and decided state, then exit.")
    probe.add_argument("--network-schedule", action="store_true",
                       help="Use OpenF1 meeting_key=latest for this manual probe. Default uses local metadata only.")
    sub.add_parser("status", help="Print orchestrator + server health.")

    seed = sub.add_parser("seed", help="Materialize a session-specific PITLINE live seed from local metadata.")
    seed.add_argument("session_key", type=int, help="OpenF1 session_key, e.g. 11291 for Canada 2026 Race.")
    seed.add_argument("--status", default="live", choices=["live", "liveReplay", "archiveReplay"],
                      help="Race status to embed in the seed.")
    seed.add_argument("--output", type=Path, help="Optional output path. Defaults to the ignored runtime directory.")

    replay = sub.add_parser("replay", help="Load an archived NDJSON capture as runtime state.")
    replay.add_argument("source", help="session_key (under DataSeeds/openf1/live/archive/) or explicit NDJSON path.")

    override = sub.add_parser("override", help="Set/list/clear a schedule override for a session_key (use when OpenF1 lags a real-world schedule change).")
    override.add_argument("session_key", type=int, nargs="?", help="OpenF1 session_key (e.g. 11280 for Miami 2026 Race).")
    override.add_argument("--start", help="New start time, ISO 8601 UTC (e.g. 2026-05-03T17:00:00Z).")
    override.add_argument("--end", help="New end time, ISO 8601 UTC. If omitted, --duration is used.")
    override.add_argument("--duration", type=int, help="Session duration in minutes (alternative to --end).")
    override.add_argument("--note", help="Free-text note (e.g. 'race moved 3h earlier per F1 announcement').")
    override.add_argument("--list", action="store_true", help="List active overrides.")
    override.add_argument("--clear", action="store_true", help="Clear override for the given session_key, or all if no key.")

    args = parser.parse_args()
    cmd = args.command or "auto"
    if cmd == "auto":
        return cmd_auto(args)
    if cmd == "probe":
        return cmd_probe(args)
    if cmd == "status":
        return cmd_status(args)
    if cmd == "seed":
        return cmd_seed(args)
    if cmd == "replay":
        return cmd_replay(args)
    if cmd == "override":
        return cmd_override(args)
    parser.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
