#!/usr/bin/env python3
"""Capture a small Phase 7A simulator screenshot matrix.

The script assumes the current PITLINE build is already installed on the
target simulator. It relaunches the app with PITLINE_INITIAL_TAB so the
evidence targets the two user-facing Season Globe entry points without adding
new app routes.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Optional


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT_DIR = ROOT / "DataSeeds" / "phase7a" / "screenshots"


SMOKE_SCENARIOS = [
    {"name": "01_home_light", "initialTab": "home", "appearance": "light"},
    {"name": "02_widgets_light", "initialTab": "widgets", "appearance": "light"},
    {"name": "03_widgets_dark", "initialTab": "widgets", "appearance": "dark"},
]

FULL_EXTRA_SCENARIOS = [
    {"name": "04_widgets_large_content", "initialTab": "widgets", "appearance": "light", "contentSize": "extra-large"},
    {"name": "05_home_accessibility_content", "initialTab": "home", "appearance": "light", "contentSize": "accessibility-extra-large"},
]


def run(command: list[str], env: Optional[dict[str, str]] = None) -> dict[str, Any]:
    run_env = os.environ.copy()
    if env:
        run_env.update(env)
    result = subprocess.run(
        command,
        cwd=ROOT,
        env=run_env,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return {
        "command": command,
        "environment": env or {},
        "returncode": result.returncode,
        "stdout": result.stdout.strip(),
        "stderr": result.stderr.strip(),
    }


def booted_simulator() -> Optional[str]:
    result = run(["xcrun", "simctl", "list", "devices", "booted", "-j"])
    if result["returncode"] != 0:
        return None
    payload = json.loads(result["stdout"] or "{}")
    for devices in payload.get("devices", {}).values():
        for device in devices:
            if device.get("state") == "Booted" and device.get("udid"):
                return device["udid"]
    return None


def set_content_size(simulator_id: str, content_size: Optional[str]) -> Optional[dict[str, Any]]:
    if not content_size:
        return None
    return run(["xcrun", "simctl", "ui", simulator_id, "content_size", content_size])


def capture_scenario(
    simulator_id: str,
    bundle_id: str,
    output_dir: Path,
    scenario: dict[str, str],
    settle_seconds: float,
) -> dict[str, Any]:
    output_dir.mkdir(parents=True, exist_ok=True)
    screenshot_path = output_dir / f"{scenario['name']}.png"

    appearance = run(["xcrun", "simctl", "ui", simulator_id, "appearance", scenario["appearance"]])
    content_size = set_content_size(simulator_id, scenario.get("contentSize"))
    launch = run(
        [
            "xcrun",
            "simctl",
            "launch",
            "--terminate-running-process",
            simulator_id,
            bundle_id,
        ],
        env={"SIMCTL_CHILD_PITLINE_INITIAL_TAB": scenario["initialTab"]},
    )
    time.sleep(settle_seconds)
    screenshot = run(["xcrun", "simctl", "io", simulator_id, "screenshot", str(screenshot_path)])

    return {
        "scenario": scenario,
        "screenshot": str(screenshot_path),
        "ok": launch["returncode"] == 0 and screenshot["returncode"] == 0,
        "commands": {
            "appearance": appearance,
            "contentSize": content_size,
            "launch": launch,
            "screenshot": screenshot,
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--simulator-id", default="booted")
    parser.add_argument("--bundle-id", default="com.xc.PITLINE")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT_DIR)
    parser.add_argument("--cases", choices=["smoke", "full"], default="smoke")
    parser.add_argument("--settle-seconds", type=float, default=3.0)
    args = parser.parse_args()

    simulator_id = args.simulator_id
    if simulator_id == "booted":
        simulator_id = booted_simulator()
        if not simulator_id:
            print("No booted simulator found.", file=sys.stderr)
            return 2

    scenarios = list(SMOKE_SCENARIOS)
    if args.cases == "full":
        scenarios.extend(FULL_EXTRA_SCENARIOS)

    results = [
        capture_scenario(simulator_id, args.bundle_id, args.output_dir, scenario, args.settle_seconds)
        for scenario in scenarios
    ]
    manifest = {
        "phase": "7A",
        "kind": "screenshot-matrix",
        "simulatorId": simulator_id,
        "bundleId": args.bundle_id,
        "cases": args.cases,
        "ok": all(result["ok"] for result in results),
        "results": results,
    }
    manifest_path = args.output_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0 if manifest["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
