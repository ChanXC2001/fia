#!/usr/bin/env python3
"""Validate Phase 5J-3 race-weekend live operations readiness.

This gate answers a different question from Phase 5J-2:

5J-2: are archive/snapshot/live UI resources rebuilt and internally valid?
5J-3: is this local Mac ready to run PITLINE live on race weekend?

The default mode is non-destructive. It does not install LaunchAgents, start
the live server, or touch OpenF1 network endpoints. Optional flags can turn
LaunchAgent/API/network expectations into hard blockers for race-weekend use.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import socket
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
BUILD_DIR = DATA_SEEDS / "build"
OPENF1_DIR = DATA_SEEDS / "openf1"
RUNTIME_DIR = OPENF1_DIR / "live" / "runtime"
LAUNCHD_DIR = ROOT / "Scripts" / "launchd"
LAUNCHD_LABEL = "com.xc.pitline.live"
SOURCE_PLIST = LAUNCHD_DIR / f"{LAUNCHD_LABEL}.plist"
INSTALL_SCRIPT = LAUNCHD_DIR / "install_pitline_live.sh"
DEFAULT_REPORT = OPENF1_DIR / "phase5j_ops_readiness.2026.json"
DEFAULT_MANIFEST = DATA_SEEDS / "phase5j_ops_manifest.json"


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


def load_env_file(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.exists():
        return values
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key.strip()] = value.strip().strip('"').strip("'")
    return values


def check(name: str, ok: bool, detail: Any, *, severity: str = "blocker") -> dict[str, Any]:
    return {
        "name": name,
        "status": "pass" if ok else "fail",
        "severity": severity,
        "detail": detail,
    }


def info(name: str, detail: Any) -> dict[str, Any]:
    return {"name": name, "status": "pass", "severity": "info", "detail": detail}


def tail(value: str, limit: int = 3000) -> str:
    return value if len(value) <= limit else value[-limit:]


def run_command(args: list[str]) -> dict[str, Any]:
    completed = subprocess.run(
        args,
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return {
        "command": args,
        "returncode": completed.returncode,
        "stdoutTail": tail(completed.stdout),
        "stderrTail": tail(completed.stderr),
    }


def parse_last_json(text: str) -> Any:
    decoder = json.JSONDecoder()
    last: Any = None
    index = 0
    while index < len(text):
        brace = text.find("{", index)
        if brace < 0:
            break
        try:
            value, end = decoder.raw_decode(text[brace:])
        except json.JSONDecodeError:
            index = brace + 1
            continue
        last = value
        index = brace + end
    return last


def find_target_race(snapshot: dict[str, Any], race_id: str | None) -> dict[str, Any] | None:
    races = snapshot.get("races", [])
    if not isinstance(races, list):
        return None
    if race_id:
        normalized = race_id.removeprefix(f"{snapshot.get('season', {}).get('year', '')}-")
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


def port_reachable(host: str, port: int) -> dict[str, Any]:
    try:
        with socket.create_connection((host, port), timeout=1):
            return {"reachable": True, "permissionDenied": False}
    except PermissionError as error:
        return {"reachable": False, "permissionDenied": True, "error": str(error)}
    except OSError as error:
        return {"reachable": False, "permissionDenied": False, "error": str(error)}


def get_health(host: str, port: int) -> dict[str, Any]:
    try:
        with urllib.request.urlopen(f"http://{host}:{port}/health", timeout=1) as response:
            payload = json.loads(response.read().decode("utf-8"))
    except urllib.error.URLError as error:
        reason = getattr(error, "reason", None)
        return {
            "ok": False,
            "permissionDenied": isinstance(reason, PermissionError),
            "error": str(error),
        }
    except PermissionError as error:
        return {"ok": False, "permissionDenied": True, "error": str(error)}
    except (OSError, json.JSONDecodeError) as error:
        return {"ok": False, "permissionDenied": False, "error": str(error)}
    return {
        "ok": isinstance(payload, dict),
        "permissionDenied": False,
        "payload": payload if isinstance(payload, dict) else None,
    }


def local_port_listener(host: str, port: int) -> dict[str, Any]:
    completed = subprocess.run(
        ["lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN"],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    rows = [
        line for line in completed.stdout.splitlines()
        if str(port) in line and (host in line or "localhost" in line or "TCP *:" in line)
    ]
    return {
        "command": ["lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN"],
        "returncode": completed.returncode,
        "listening": bool(rows),
        "rows": rows,
        "stderrTail": tail(completed.stderr),
    }


def launch_agent_target_path() -> Path:
    return Path.home() / "Library" / "LaunchAgents" / f"{LAUNCHD_LABEL}.plist"


def launchctl_status() -> dict[str, Any]:
    uid = os.getuid()
    target = f"gui/{uid}/{LAUNCHD_LABEL}"
    completed = subprocess.run(
        ["launchctl", "print", target],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return {
        "target": target,
        "returncode": completed.returncode,
        "loaded": completed.returncode == 0,
        "stdoutTail": tail(completed.stdout),
        "stderrTail": tail(completed.stderr),
    }


def git_tracks_env_file() -> bool:
    completed = subprocess.run(
        ["git", "ls-files", "--error-unmatch", ".env.openf1"],
        cwd=ROOT,
        text=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    return completed.returncode == 0


def planned_state(start_at: dt.datetime | None, end_at: dt.datetime | None, now: dt.datetime) -> dict[str, Any]:
    if start_at is None or end_at is None:
        return {"state": "unknown"}
    pre_at = start_at - dt.timedelta(minutes=10)
    close_at = end_at + dt.timedelta(minutes=30)
    if start_at <= now <= close_at:
        state = "LIVE"
    elif pre_at <= now < start_at:
        state = "PRE_LIVE"
    else:
        state = "IDLE"
    return {
        "state": state,
        "now": iso(now),
        "preLiveAt": iso(pre_at),
        "startAt": iso(start_at),
        "endAt": iso(end_at),
        "closeAt": iso(close_at),
        "secondsUntilPreLive": int((pre_at - now).total_seconds()),
        "secondsUntilStart": int((start_at - now).total_seconds()),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Phase 5J-3 local race-weekend live operations readiness.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--race-id", help="Target race id. Defaults to snapshot race with status=next.")
    parser.add_argument("--session-type", default="RACE")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--now", help="Override current UTC instant for deterministic checks.")
    parser.add_argument("--run-network-probe", action="store_true", help="Run pitline_live_auto.py probe --network-schedule; may need OpenF1 network/auth.")
    parser.add_argument("--require-launch-agent", action="store_true", help="Fail if LaunchAgent is not installed and loaded.")
    parser.add_argument("--require-live-api", action="store_true", help="Fail if local live API is not reachable.")
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    args = parser.parse_args()

    current = parse_time(args.now) or now_utc()
    checks: list[dict[str, Any]] = []
    actions: list[dict[str, str]] = []

    snapshot_path = BUILD_DIR / f"PitlineSnapshot.{args.year}.json"
    snapshot = read_json(snapshot_path, {})
    race = find_target_race(snapshot, args.race_id)
    checks.append(check("snapshot.exists", snapshot_path.is_file(), relative(snapshot_path)))
    checks.append(check("snapshot.targetRace.exists", race is not None, args.race_id or "status=next"))

    race_session: dict[str, Any] | None = None
    openf1_session: dict[str, Any] | None = None
    session_key: Any = None
    if race:
        checks.append(info("target.race", {
            "id": race.get("id"),
            "rawId": race.get("rawId"),
            "name": race.get("name"),
            "status": race.get("status"),
            "raceStartAt": race.get("raceStartAt"),
        }))
        race_session = find_local_race_session(args.year, race, args.session_type)
        checks.append(check("localRaceSession.exists", race_session is not None, args.session_type))
        if race_session:
            session_key = race_session.get("sessionKey")
            checks.append(check("localRaceSession.sessionKey", bool(session_key), session_key))
            checks.append(check("localRaceSession.status", race_session.get("status") in {"soon", "live", "done"}, race_session.get("status")))
            openf1_session = find_openf1_session(args.year, session_key)
            checks.append(check("openf1.session.exists", openf1_session is not None, session_key))
        if openf1_session and race_session:
            local_start = parse_time(race_session.get("startAt"))
            local_end = parse_time(race_session.get("endAt"))
            openf1_start = parse_time(openf1_session.get("date_start"))
            openf1_end = parse_time(openf1_session.get("date_end"))
            checks.append(check("openf1.session.startMatchesLocal", local_start == openf1_start, {
                "local": iso(local_start) if local_start else None,
                "openf1": iso(openf1_start) if openf1_start else None,
            }))
            checks.append(check("openf1.session.endMatchesLocal", local_end == openf1_end, {
                "local": iso(local_end) if local_end else None,
                "openf1": iso(openf1_end) if openf1_end else None,
            }))
            checks.append(info("planned.liveWindow", planned_state(openf1_start, openf1_end, current)))

    env_path = ROOT / ".env.openf1"
    env_values = load_env_file(env_path)
    has_access_token = bool(env_values.get("OPENF1_ACCESS_TOKEN") or os.environ.get("OPENF1_ACCESS_TOKEN"))
    has_password_credentials = bool(
        (env_values.get("OPENF1_USERNAME") or os.environ.get("OPENF1_USERNAME"))
        and (env_values.get("OPENF1_PASSWORD") or os.environ.get("OPENF1_PASSWORD"))
    )
    gitignore = (ROOT / ".gitignore").read_text(encoding="utf-8") if (ROOT / ".gitignore").exists() else ""
    checks.append(check("security.envIgnored", ".env.openf1" in gitignore, ".env.openf1 must stay ignored"))
    checks.append(check("security.envNotTracked", not git_tracks_env_file(), ".env.openf1 must not be tracked"))
    checks.append(check(
        "credentials.localOpenF1Available",
        env_path.exists() and (has_access_token or has_password_credentials),
        {
            "envFileExists": env_path.exists(),
            "hasAccessToken": has_access_token,
            "hasUsernamePassword": has_password_credentials,
            "downgrade": "capture mode unavailable; replay/runtime artifacts remain valid" if not env_path.exists() else None,
        },
        severity="warning",
    ))
    if not env_path.exists():
        actions.append({
            "kind": "credentials",
            "command": "cp .env.openf1.example .env.openf1",
            "detail": "Fill local OpenF1 credentials only on this Mac before live capture.",
        })

    target_plist = launch_agent_target_path()
    launchctl = launchctl_status()
    install_script_text = ""
    if INSTALL_SCRIPT.is_file():
        try:
            install_script_text = INSTALL_SCRIPT.read_text(encoding="utf-8")
        except OSError:
            install_script_text = ""
    checks.append(check("launchd.sourcePlist.exists", SOURCE_PLIST.is_file(), relative(SOURCE_PLIST)))
    checks.append(check("launchd.installScript.exists", INSTALL_SCRIPT.is_file(), relative(INSTALL_SCRIPT)))
    checks.append(check("launchd.installScript.executable", os.access(INSTALL_SCRIPT, os.X_OK), relative(INSTALL_SCRIPT)))
    checks.append(check(
        "launchd.reloadWaitsForUnload",
        "wait_until_unloaded" in install_script_text and "launchctl print" in install_script_text,
        "reload waits for launchd to finish removing the old service before bootstrap",
    ))
    checks.append(check(
        "launchd.bootstrapRetries",
        "bootstrap_agent" in install_script_text and "max_attempts" in install_script_text,
        "reload retries bootstrap after transient launchd settle races",
    ))
    checks.append(check("launchd.targetPlist.installed", target_plist.is_file(), str(target_plist),
                        severity="blocker" if args.require_launch_agent else "warning"))
    checks.append(check("launchd.agent.loaded", launchctl["loaded"], {
        "target": launchctl["target"],
        "stderrTail": launchctl["stderrTail"],
    }, severity="blocker" if args.require_launch_agent else "warning"))
    if not target_plist.is_file() or not launchctl["loaded"]:
        actions.append({
            "kind": "launchd",
            "command": "Scripts/launchd/install_pitline_live.sh install",
            "detail": "Install or reload the per-user LaunchAgent on the local Mac before race weekend.",
        })

    status_result = run_command([sys.executable, "Scripts/pitline_live_auto.py", "--host", args.host, "--port", str(args.port), "status"])
    status_payload = parse_last_json(status_result["stdoutTail"])
    checks.append(check("orchestrator.statusCommand", status_result["returncode"] == 0, status_result))
    if isinstance(status_payload, dict):
        checks.append(info("orchestrator.status", status_payload))
        launch_agent_loaded = bool(launchctl.get("loaded"))
        orchestrator_alive = bool(status_payload.get("orchestrator", {}).get("alive"))
        status_log = status_payload.get("log", {}) if isinstance(status_payload.get("log"), dict) else {}
        current_run = status_log.get("currentRun", {}) if isinstance(status_log.get("currentRun"), dict) else {}
        current_run_id = current_run.get("runId")
        last_event = status_log.get("lastEvent", {}) if isinstance(status_log.get("lastEvent"), dict) else {}
        last_heartbeat = status_log.get("lastHeartbeat")
        checks.append(check(
            "orchestrator.aliveWhenLaunchAgentLoaded",
            (not launch_agent_loaded) or orchestrator_alive,
            status_payload.get("orchestrator"),
            severity="blocker" if args.require_launch_agent else "warning",
        ))
        checks.append(check(
            "orchestrator.statusCurrentRun",
            bool(current_run.get("runId") and current_run.get("startedAt")),
            current_run,
            severity="blocker" if args.require_launch_agent else "warning",
        ))
        checks.append(check(
            "orchestrator.statusLastEventCurrentRun",
            not current_run_id or last_event.get("runId") == current_run_id,
            {
                "currentRun": current_run,
                "lastEvent": last_event,
            },
            severity="blocker" if args.require_launch_agent else "warning",
        ))
        checks.append(check(
            "orchestrator.statusHeartbeatScopedToCurrentRun",
            not isinstance(last_heartbeat, dict) or not current_run_id or last_heartbeat.get("runId") == current_run_id,
            {
                "currentRun": current_run,
                "lastHeartbeat": last_heartbeat,
                "pending": status_log.get("lastHeartbeatPending"),
            },
            severity="blocker" if args.require_launch_agent else "warning",
        ))
    else:
        checks.append(check("orchestrator.statusJson", False, status_result, severity="warning"))

    port_probe = port_reachable(args.host, args.port)
    listener = local_port_listener(args.host, args.port)
    listener_fallback_ok = bool(port_probe.get("permissionDenied") and listener.get("listening"))
    effective_reachable = bool(port_probe.get("reachable") or listener_fallback_ok)
    checks.append(check(
        "liveApi.portReachable",
        effective_reachable,
        {
            "host": args.host,
            "port": args.port,
            "socketProbe": port_probe,
            "listener": listener,
            "verificationMode": "socket" if port_probe.get("reachable") else "listener-fallback" if listener_fallback_ok else "failed",
        },
        severity="blocker" if args.require_live_api else "warning",
    ))
    health_probe = get_health(args.host, args.port) if effective_reachable else {"ok": False, "payload": None}
    health_payload = health_probe.get("payload") if isinstance(health_probe, dict) else None
    status_server = status_payload.get("server", {}) if isinstance(status_payload, dict) else {}
    status_runtime = status_payload.get("runtime_state", {}) if isinstance(status_payload, dict) else {}
    health_sandbox_fallback_ok = bool(
        health_probe.get("permissionDenied")
        and listener.get("listening")
        and status_runtime.get("exists") is True
    )
    checks.append(check(
        "liveApi.health",
        bool((isinstance(health_payload, dict) and health_payload.get("openF1Direct") is False) or health_sandbox_fallback_ok),
        {
            "healthProbe": health_probe,
            "statusServer": status_server,
            "runtimeState": status_runtime,
            "verificationMode": "http-health" if isinstance(health_payload, dict) else "sandbox-listener-runtime-fallback" if health_sandbox_fallback_ok else "failed",
        },
        severity="blocker" if args.require_live_api else "warning",
    ))
    if not effective_reachable:
        actions.append({
            "kind": "live-api",
            "command": "Scripts/launchd/install_pitline_live.sh status",
            "detail": "If LaunchAgent is loaded but API is offline, inspect launchd stdout/stderr logs.",
        })

    if session_key:
        safe_report_stem = "".join(
            char if char.isalnum() or char in {"-", "_", "."} else "_"
            for char in args.report.stem
        )
        seed_output = (
            Path("/private/tmp/pitline_phase5j_ops")
            / f"{safe_report_stem}.{os.getpid()}"
            / f"PitlineLiveState.seed_{session_key}.json"
        )
        seed_result = run_command([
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
            str(seed_output),
        ])
        seed_payload = parse_last_json(seed_result["stdoutTail"])
        checks.append(check("seed.command", seed_result["returncode"] == 0, seed_result))
        if isinstance(seed_payload, dict):
            seed_race = seed_payload.get("race", {})
            checks.append(check(
                "seed.raceScoped",
                seed_race.get("raceId") == race.get("id") if race else False,
                seed_payload,
            ))
            checks.append(check("seed.openf1SessionKey", str(seed_payload.get("source", {}).get("sessionKey")) == str(session_key), seed_payload.get("source")))
        else:
            checks.append(check("seed.payloadJson", False, seed_result, severity="warning"))

    if args.run_network_probe:
        probe_result = run_command([
            sys.executable,
            "Scripts/pitline_live_auto.py",
            "--host",
            args.host,
            "--port",
            str(args.port),
            "probe",
            "--network-schedule",
        ])
        probe_payload = parse_last_json(probe_result["stdoutTail"])
        checks.append(check("orchestrator.networkProbeCommand", probe_result["returncode"] == 0, probe_result,
                            severity="warning" if not (has_access_token or has_password_credentials) else "blocker"))
        if isinstance(probe_payload, dict):
            checks.append(info("orchestrator.networkProbe", probe_payload))
            checks.append(check(
                "orchestrator.networkProbe.hasSchedule",
                bool(probe_payload.get("chosen_session") or probe_payload.get("weekend_schedule")),
                probe_payload,
                severity="warning" if not (has_access_token or has_password_credentials) else "blocker",
            ))
        else:
            checks.append(check(
                "orchestrator.networkProbe.hasJson",
                False,
                probe_result,
                severity="warning" if not (has_access_token or has_password_credentials) else "blocker",
            ))
    else:
        checks.append(info("orchestrator.networkProbeSkipped", "Use --run-network-probe on a networked Mac to test OpenF1 latest-session probing."))

    phase5j_report = read_json(OPENF1_DIR / f"phase5j_readiness.{args.year}.json", {})
    checks.append(check("phase5j2.reportPass", phase5j_report.get("overall") == "pass", {
        "path": relative(OPENF1_DIR / f"phase5j_readiness.{args.year}.json"),
        "overall": phase5j_report.get("overall"),
        "generatedAt": phase5j_report.get("generatedAt"),
    }))

    blockers = [item for item in checks if item["status"] == "fail" and item["severity"] == "blocker"]
    warnings = [item for item in checks if item["status"] == "fail" and item["severity"] == "warning"]
    report = {
        "phase": "5J-3-race-weekend-ops-readiness",
        "generatedAt": iso(now_utc()),
        "year": args.year,
        "target": {
            "raceId": race.get("id") if race else None,
            "sessionType": args.session_type,
            "sessionKey": session_key,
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
            "runNetworkProbe": args.run_network_probe,
            "requireLaunchAgent": args.require_launch_agent,
            "requireLiveApi": args.require_live_api,
        },
        "actions": actions,
        "checks": checks,
    }
    write_json(args.report, report)
    manifest = {
        "phase": report["phase"],
        "generatedAt": report["generatedAt"],
        "year": args.year,
        "overall": report["overall"],
        "target": report["target"],
        "issueCounts": report["issueCounts"],
        "report": relative(args.report),
    }
    write_json(args.manifest, manifest)
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    raise SystemExit(main())
