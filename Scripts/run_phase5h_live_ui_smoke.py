#!/usr/bin/env python3
"""Run a Phase 5H runtime live-state smoke for PITLINE UI consumption."""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
SAMPLE_MESSAGES = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "openf1_live_messages.sample.ndjson"
SAMPLE_SEED = ROOT / "DataSeeds" / "openf1" / "live" / "samples" / "PitlineLiveState.sample.json"
DEFAULT_RUNTIME_DIR = ROOT / "DataSeeds" / "openf1" / "live" / "runtime"
DEFAULT_RUNTIME_MESSAGES = DEFAULT_RUNTIME_DIR / "openf1_live_messages.ndjson"
DEFAULT_RUNTIME_STATE = DEFAULT_RUNTIME_DIR / "PitlineLiveState.current.json"
DEFAULT_API_PAYLOAD = DEFAULT_RUNTIME_DIR / "PitlineLiveApi.current.json"
DEFAULT_REPORT = DEFAULT_RUNTIME_DIR / "Phase5HLiveUiSmoke.report.json"


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def relative(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"))


def run_command(args: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        args,
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )


def ensure_replay_input(runtime_messages: Path) -> None:
    if not SAMPLE_MESSAGES.is_file():
        raise RuntimeError(f"Missing sample OpenF1 live messages: {relative(SAMPLE_MESSAGES)}")
    runtime_messages.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(SAMPLE_MESSAGES, runtime_messages)


def seed_state_for_mode(args: argparse.Namespace, runtime_dir: Path) -> Path:
    if args.mode != "replay":
        return SAMPLE_SEED

    seed = read_json(SAMPLE_SEED)
    seed.setdefault("race", {}).pop("status", None)
    replay_seed = runtime_dir / "PitlineLiveState.phase5h_replay_seed.json"
    replay_seed.write_text(json.dumps(seed, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return replay_seed


def capture_real_messages(args: argparse.Namespace, runtime_messages: Path) -> None:
    command = [
        sys.executable,
        "Scripts/openf1_live_gateway.py",
        "--output",
        str(runtime_messages),
        "--duration",
        str(args.capture_duration),
    ]
    if args.capture_limit is not None:
        command.extend(["--limit", str(args.capture_limit)])
    result = run_command(command)
    if result.returncode != 0:
        raise RuntimeError(
            "OpenF1 live gateway capture failed. "
            "Check .env.openf1, network access, and optional paho-mqtt dependency.\n"
            f"stderr: {result.stderr.strip()}"
        )


def accumulate_state(args: argparse.Namespace, runtime_messages: Path, runtime_state: Path) -> dict[str, Any]:
    seed_state = seed_state_for_mode(args, runtime_state.parent)
    command = [
        sys.executable,
        "Scripts/accumulate_openf1_live_state.py",
        "--input",
        str(runtime_messages),
        "--output",
        str(runtime_state),
        "--seed-state",
        str(seed_state),
        "--generated-at",
        args.generated_at,
        "--now",
        args.now,
    ]
    result = run_command(command)
    if result.returncode != 0:
        raise RuntimeError(f"Accumulator failed: {result.stderr.strip()}")
    return read_json(runtime_state)


def build_app_payload(args: argparse.Namespace, runtime_state: Path, api_payload: Path) -> dict[str, Any]:
    command = [
        sys.executable,
        "Scripts/serve_pitline_live_state.py",
        "--state",
        str(runtime_state),
        "--emit-sample",
        "--output",
        str(api_payload),
        "--generated-at",
        args.generated_at,
    ]
    result = run_command(command)
    if result.returncode != 0:
        raise RuntimeError(f"App-facing API payload build failed: {result.stderr.strip()}")
    return read_json(api_payload)


def build_report(args: argparse.Namespace,
                 *,
                 runtime_messages: Path,
                 runtime_state: Path,
                 api_payload: Path,
                 state: dict[str, Any],
                 payload: dict[str, Any]) -> dict[str, Any]:
    source = state.get("source", {})
    clock = state.get("clock", {})
    race = state.get("race", {})
    top = payload.get("topStandings", [])

    return {
        "phase": "5H-runtime-live-ui-smoke",
        "mode": args.mode,
        "generatedAt": args.generated_at,
        "ok": (
            state.get("schemaVersion") == "pitline-live-state-v0"
            and payload.get("schemaVersion") == "pitline-live-api-v0"
            and source.get("transport") in {"mqtt-runtime-ndjson", "mqtt-ndjson-replay"}
            and payload.get("source", {}).get("openF1Direct") is False
            and race.get("status") == "live"
            and payload.get("race", {}).get("status") == "live"
            and bool(top)
        ),
        "paths": {
            "runtimeMessages": relative(runtime_messages),
            "runtimeState": relative(runtime_state),
            "appPayload": relative(api_payload),
        },
        "runtimeState": {
            "source": source,
            "race": race,
            "clock": clock,
            "standings": len(state.get("standings", [])),
            "latestEvent": state.get("raceControl", {}).get("latestEvent"),
        },
        "appPayload": {
            "source": payload.get("source", {}),
            "race": payload.get("race", {}),
            "clock": payload.get("clock", {}),
            "topStandings": top[:20],
            "topStandingsCount": len(top),
            "latestEvent": payload.get("latestEvent"),
            "recentEventsCount": len(payload.get("recentEvents", [])),
            "weather": payload.get("weather", {}),
            "capabilities": payload.get("capabilities", {}),
        },
        "uiExpected": {
            "baseURL": "http://127.0.0.1:8765",
            "environment": "PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765",
            "dashboardEntry": "Live API 比赛中心",
            "liveRaceTitle": "实时 Live",
            "transportLabel": "Live API 实时流 or Live API 轮询",
        },
        "security": {
            "openF1DirectInAppPayload": payload.get("source", {}).get("openF1Direct"),
            "credentialsInReport": False,
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Run PITLINE Phase 5H live UI runtime smoke.")
    parser.add_argument("--mode", choices=["replay", "runtime", "capture"], default="replay")
    parser.add_argument("--runtime-dir", type=Path, default=DEFAULT_RUNTIME_DIR)
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--generated-at", default="2026-03-29T05:16:30Z")
    parser.add_argument("--now", default="2026-03-29T05:16:30Z")
    parser.add_argument("--capture-duration", type=int, default=45)
    parser.add_argument("--capture-limit", type=int, default=None)
    args = parser.parse_args()

    runtime_dir = args.runtime_dir
    runtime_messages = runtime_dir / DEFAULT_RUNTIME_MESSAGES.name
    runtime_state = runtime_dir / DEFAULT_RUNTIME_STATE.name
    api_payload = runtime_dir / DEFAULT_API_PAYLOAD.name

    try:
        if args.mode == "replay":
            ensure_replay_input(runtime_messages)
        elif args.mode == "runtime":
            if not runtime_messages.is_file():
                raise RuntimeError(f"Missing runtime capture: {relative(runtime_messages)}")
        else:
            capture_real_messages(args, runtime_messages)

        state = accumulate_state(args, runtime_messages, runtime_state)
        payload = build_app_payload(args, runtime_state, api_payload)
        report = build_report(
            args,
            runtime_messages=runtime_messages,
            runtime_state=runtime_state,
            api_payload=api_payload,
            state=state,
            payload=payload,
        )

        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(json.dumps({
            "report": relative(args.report),
            "ok": report["ok"],
            "mode": args.mode,
            "race": report["appPayload"]["race"],
            "clock": report["appPayload"]["clock"],
            "topStandings": report["appPayload"]["topStandingsCount"],
            "recentEvents": report["appPayload"]["recentEventsCount"],
        }, ensure_ascii=False, indent=2))
        return 0 if report["ok"] else 1
    except RuntimeError as error:
        print(f"phase5h-live-ui-smoke: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
