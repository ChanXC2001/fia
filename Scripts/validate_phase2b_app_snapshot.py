#!/usr/bin/env python3
"""Validate PITLINE Phase 2B app-snapshot integration assumptions.

This check stays local and deterministic. It does not fetch network data, open
Xcode, or modify project files.
"""

from __future__ import annotations

import hashlib
import json
import pathlib
import sys
from typing import Any


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_SNAPSHOT = ROOT / "PITLINE" / "Resources" / "PitlineSnapshot.2026.json"
BUILD_SNAPSHOT = ROOT / "DataSeeds" / "build" / "PitlineSnapshot.2026.json"
SWIFT_ROOT = ROOT / "PITLINE"


def load_json(path: pathlib.Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def swift_files() -> list[pathlib.Path]:
    return sorted(SWIFT_ROOT.rglob("*.swift"))


def main() -> int:
    issues: list[dict[str, str]] = []

    if not APP_SNAPSHOT.exists():
        issues.append({"severity": "blocker", "message": f"Missing app snapshot: {APP_SNAPSHOT.relative_to(ROOT)}"})
    if not BUILD_SNAPSHOT.exists():
        issues.append({"severity": "blocker", "message": f"Missing build snapshot: {BUILD_SNAPSHOT.relative_to(ROOT)}"})

    if issues:
        print(json.dumps({"overall": "fail", "issues": issues}, ensure_ascii=False, indent=2))
        return 1

    app_hash = sha256(APP_SNAPSHOT)
    build_hash = sha256(BUILD_SNAPSHOT)
    if app_hash != build_hash:
        issues.append({
            "severity": "blocker",
            "message": "App bundle snapshot is not byte-identical to DataSeeds/build snapshot.",
        })

    snapshot = load_json(APP_SNAPSHOT)
    teams = {team["id"] for team in snapshot.get("teams", [])}
    drivers = {driver["id"] for driver in snapshot.get("drivers", [])}
    races = {race["id"] for race in snapshot.get("races", [])}

    user = snapshot.get("user", {})
    if user.get("favoriteDriverId") not in drivers:
        issues.append({"severity": "blocker", "message": "favoriteDriverId does not reference an existing driver."})
    if user.get("favoriteTeamId") not in teams:
        issues.append({"severity": "blocker", "message": "favoriteTeamId does not reference an existing team."})

    for driver in snapshot.get("drivers", []):
        if driver.get("teamId") not in teams:
            issues.append({
                "severity": "blocker",
                "message": f"Driver {driver.get('id')} references missing team {driver.get('teamId')}.",
            })

    next_races = [race for race in snapshot.get("races", []) if race.get("status") == "next"]
    if len(next_races) != 1:
        issues.append({"severity": "warning", "message": f"Expected exactly one next race, found {len(next_races)}."})

    live = snapshot.get("liveRace", {})
    live_refs = {
        "raceId": races,
        "leaderDriverId": drivers,
        "leaderTeamId": teams,
    }
    for key, valid_ids in live_refs.items():
        if live.get(key) not in valid_ids:
            issues.append({"severity": "blocker", "message": f"liveRace.{key} references missing id {live.get(key)}."})

    for item in live.get("standings", []):
        if item.get("driverId") not in drivers:
            issues.append({
                "severity": "blocker",
                "message": f"liveRace standings references missing driver {item.get('driverId')}.",
            })

    stale_terms = ["antonelli"]
    stale_hits: list[str] = []
    for path in swift_files():
        text = path.read_text(encoding="utf-8")
        for term in stale_terms:
            if term in text and "kimi-antonelli" not in text:
                stale_hits.append(f"{path.relative_to(ROOT)} contains stale id fragment '{term}'")

    for hit in stale_hits:
        issues.append({"severity": "warning", "message": hit})

    blocker_count = sum(1 for issue in issues if issue["severity"] == "blocker")
    output = {
        "phase": "2B",
        "overall": "fail" if blocker_count else "pass",
        "appSnapshot": str(APP_SNAPSHOT.relative_to(ROOT)),
        "sourceSnapshot": str(BUILD_SNAPSHOT.relative_to(ROOT)),
        "snapshotSha256": app_hash,
        "counts": {
            "teams": len(teams),
            "drivers": len(drivers),
            "races": len(races),
            "nextRaces": len(next_races),
            "liveStandings": len(live.get("standings", [])),
        },
        "issues": issues,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blocker_count else 0


if __name__ == "__main__":
    sys.exit(main())
