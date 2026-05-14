#!/usr/bin/env python3
"""Phase 6A.0 — Inject correct IANA `timeZoneIdentifier` for 22 circuits.

Replaces the global `"UTC"` fallback in `PitlineSnapshot.<year>.json` with the
per-circuit IANA timezone taken from the Wikipedia data audit. Coordinates and
`timezone` (display label) are left untouched — only `timeZoneIdentifier`
changes. Top-level Race entry and all nested PitlineInstant fields
(`weekendStartAt`, `raceStartAt`, `weekendEndAt`, every session's `startAt`
and `endAt`) are updated when they carry a `timeZoneIdentifier` string.

Idempotent. Safe to re-run.

Usage::

    python3 Scripts/fix_phase6a_timezones.py --year 2026 --apply
    python3 Scripts/fix_phase6a_timezones.py --year 2026          # dry run

Outputs a small change report (lines updated, races touched). Designed to keep
the Phase 2D/2E `targetAt`/`displayLocalStart` contracts intact.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
RESOURCES = REPO_ROOT / "PITLINE" / "Resources"

# circuitId -> IANA timezone identifier
# Source: Wikipedia circuit pages, cross-checked with tzdata.
CIRCUIT_TIMEZONES: dict[str, str] = {
    "albert-park-grand-prix-circuit": "Australia/Melbourne",
    "shanghai-international-circuit": "Asia/Shanghai",
    "suzuka-circuit": "Asia/Tokyo",
    "miami-international-autodrome": "America/New_York",
    "circuit-gilles-villeneuve": "America/Toronto",
    "circuit-de-monaco": "Europe/Monaco",
    "circuit-de-barcelona-catalunya": "Europe/Madrid",
    "red-bull-ring": "Europe/Vienna",
    "silverstone-circuit": "Europe/London",
    "circuit-de-spa-francorchamps": "Europe/Brussels",
    "hungaroring": "Europe/Budapest",
    "circuit-zandvoort": "Europe/Amsterdam",
    "autodromo-nazionale-monza": "Europe/Rome",
    "madring": "Europe/Madrid",
    "baku-city-circuit": "Asia/Baku",
    "marina-bay-street-circuit": "Asia/Singapore",
    "circuit-of-the-americas": "America/Chicago",
    "aut-dromo-hermanos-rodr-guez": "America/Mexico_City",
    "aut-dromo-jos-carlos-pace": "America/Sao_Paulo",
    "las-vegas-strip-circuit": "America/Los_Angeles",
    "lusail-international-circuit": "Asia/Qatar",
    "yas-marina-circuit": "Asia/Dubai",
}


def patch_instant(instant: object, tz: str) -> int:
    """Mutate a PitlineInstant dict in place if its `timeZoneIdentifier` is
    missing or UTC. Returns 1 if changed, else 0."""
    if not isinstance(instant, dict):
        return 0
    current = instant.get("timeZoneIdentifier")
    if current in (None, "", "UTC"):
        instant["timeZoneIdentifier"] = tz
        return 1
    return 0


def patch_race(race: dict, tz: str) -> int:
    """Patch top-level + nested instants on one race. Returns updated count."""
    changes = 0
    # Top-level race tz identifier
    if race.get("timeZoneIdentifier") in (None, "", "UTC"):
        race["timeZoneIdentifier"] = tz
        changes += 1
    for key in ("weekendStartAt", "raceStartAt", "weekendEndAt"):
        changes += patch_instant(race.get(key), tz)
    for session in race.get("sessions", []) or []:
        if isinstance(session, dict):
            for key in ("startAt", "endAt"):
                changes += patch_instant(session.get(key), tz)
    countdown = race.get("countdown")
    if isinstance(countdown, dict):
        changes += patch_instant(countdown.get("targetAt"), tz)
    return changes


def run(snapshot_path: Path, apply: bool) -> tuple[int, int, list[str]]:
    data = json.loads(snapshot_path.read_text(encoding="utf-8"))
    races = data.get("races", [])
    races_touched = 0
    fields_touched = 0
    missing: list[str] = []

    for race in races:
        circuit_id = race.get("circuitId")
        tz = CIRCUIT_TIMEZONES.get(circuit_id)
        if tz is None:
            missing.append(f"{race.get('id')} (circuitId={circuit_id})")
            continue
        before = json.dumps(race, sort_keys=True)
        changes = patch_race(race, tz)
        after = json.dumps(race, sort_keys=True)
        if before != after:
            races_touched += 1
            fields_touched += changes

    if apply and (races_touched or fields_touched):
        snapshot_path.write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    return races_touched, fields_touched, missing


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--apply", action="store_true",
                        help="Write changes; omit for dry run.")
    args = parser.parse_args()

    snapshot = RESOURCES / f"PitlineSnapshot.{args.year}.json"
    if not snapshot.exists():
        print(f"error: snapshot not found at {snapshot}", file=sys.stderr)
        return 1

    races_touched, fields_touched, missing = run(snapshot, args.apply)
    mode = "APPLIED" if args.apply else "dry-run"
    print(f"[{mode}] {snapshot.name}")
    print(f"  races touched: {races_touched}")
    print(f"  instant fields updated: {fields_touched}")
    if missing:
        print(f"  WARNING: {len(missing)} circuits without timezone mapping:")
        for m in missing:
            print(f"    - {m}")
        return 2
    if not args.apply and (races_touched or fields_touched):
        print("\n  re-run with --apply to write changes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
