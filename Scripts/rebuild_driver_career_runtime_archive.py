#!/usr/bin/env python3
"""Rebuild the Driver Detail runtime career archive.

The fetch scripts can keep manifests and source diagnostics. The app resource
must stay small and focused on fields used by Driver Detail UI.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT = ROOT / "PITLINE" / "Resources" / "DriverCareerArchive.json"

DRIVER_FIELDS = {"driverId", "aliases", "championshipYears", "firstRace", "seasons"}
SEASON_FIELDS = {
    "year",
    "teamName",
    "position",
    "points",
    "starts",
    "wins",
    "podiums",
    "poles",
    "fastestLaps",
    "dnfs",
}

# The local catalog entry points at Nelson Piquet Jr. (F1 official key NELPIQ02).
# Name-only matching can accidentally merge Nelson Piquet Sr. seasons.
REJECT_PRE_2000_SEASONS: dict[str, set[int]] = {
    "nelson-piquet": {1989, 1990, 1991},
}

FIRST_RACE_OVERRIDES: dict[str, dict[str, Any]] = {
    "michael-schumacher": {
        "year": 1991,
        "round": 11,
        "raceName": "Belgium",
        "raceId": "1991-belgium",
    },
}


def read_json(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def write_json(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def to_int(value: Any, default: int = 0) -> int:
    if value in (None, ""):
        return default
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


def to_optional_int(value: Any) -> int | None:
    if value in (None, ""):
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def compact_points(value: Any) -> int | float:
    try:
        number = float(value)
    except (TypeError, ValueError):
        number = 0.0
    rounded = round(number)
    if abs(number - rounded) < 0.001:
        return int(rounded)
    return round(number, 1)


def record_keys(record: dict[str, Any]) -> set[str]:
    keys = set(record.get("aliases") or [])
    if record.get("driverId"):
        keys.add(record["driverId"])
    return {key for key in keys if isinstance(key, str) and key}


def normalized_season(season: dict[str, Any]) -> dict[str, Any] | None:
    year = to_optional_int(season.get("year"))
    if year is None:
        return None
    return {
        "year": year,
        "teamName": str(season.get("teamName") or ""),
        "position": to_optional_int(season.get("position")),
        "points": compact_points(season.get("points")),
        "starts": to_int(season.get("starts")),
        "wins": to_int(season.get("wins")),
        "podiums": to_int(season.get("podiums")),
        "poles": to_int(season.get("poles")),
        "fastestLaps": to_int(season.get("fastestLaps")),
        "dnfs": to_int(season.get("dnfs")),
    }


def canonical_records(archive: dict[str, Any]) -> list[dict[str, Any]]:
    groups: list[dict[str, Any]] = []
    key_to_index: dict[str, int] = {}
    for record in archive.get("drivers", []):
        keys = record_keys(record)
        indexes = {key_to_index[key] for key in keys if key in key_to_index}
        if indexes:
            index = min(indexes)
            group = groups[index]
            group["aliases"] = sorted(record_keys(group) | keys)
            for season in record.get("seasons", []):
                year = season.get("year")
                if isinstance(year, int):
                    group.setdefault("seasonsByYear", {}).setdefault(year, season)
            if group.get("firstRace") is None and record.get("firstRace") is not None:
                group["firstRace"] = record.get("firstRace")
        else:
            index = len(groups)
            group = {
                "driverId": sorted(keys)[0] if keys else record.get("driverId"),
                "aliases": sorted(keys),
                "firstRace": record.get("firstRace"),
                "seasonsByYear": {},
            }
            for season in record.get("seasons", []):
                year = season.get("year")
                if isinstance(year, int):
                    group["seasonsByYear"].setdefault(year, season)
            groups.append(group)
        for key in record_keys(groups[index]):
            key_to_index[key] = index
    return groups


def first_race_min(lhs: dict[str, Any] | None, rhs: dict[str, Any] | None) -> dict[str, Any] | None:
    if lhs is None:
        return rhs
    if rhs is None:
        return lhs
    left_key = (to_int(lhs.get("year"), 9999), to_int(lhs.get("round"), 9999))
    right_key = (to_int(rhs.get("year"), 9999), to_int(rhs.get("round"), 9999))
    return lhs if left_key <= right_key else rhs


def completed_years() -> set[int]:
    seasons_root = ROOT / "DataSeeds" / "seasons"
    years: set[int] = set()
    for child in seasons_root.iterdir() if seasons_root.exists() else []:
        if not child.is_dir() or not child.name.isdigit():
            continue
        year = int(child.name)
        season_path = child / "season.json"
        if not season_path.exists():
            years.add(year)
            continue
        season = read_json(season_path)
        phase = str(season.get("phase") or "").lower()
        completed_rounds = to_int(season.get("completedRounds"))
        total_rounds = to_int(season.get("totalRounds"))
        if phase == "completed" or (total_rounds > 0 and completed_rounds >= total_rounds):
            years.add(year)
    return years


class RuntimeArchiveBuilder:
    def __init__(self, completed: set[int]) -> None:
        self.completed = completed
        self.groups: list[dict[str, Any]] = []
        self.key_to_index: dict[str, int] = {}
        self.rejected: list[dict[str, Any]] = []

    def add_archive(self, path: Path, source: str) -> None:
        for record in canonical_records(read_json(path)):
            keys = record_keys(record)
            if source == "pre_2000" and self._reject_pre_2000_record(record):
                continue
            index = self._index_for_keys(keys)
            if index is None:
                index = len(self.groups)
                self.groups.append({"aliases": sorted(keys), "firstRace": record.get("firstRace"), "seasons": {}})
            group = self.groups[index]
            group["aliases"] = sorted(record_keys(group) | keys)
            group["firstRace"] = first_race_min(group.get("firstRace"), record.get("firstRace"))
            for raw in record.get("seasonsByYear", {}).values():
                season = normalized_season(raw)
                if season is None:
                    continue
                group["seasons"].setdefault(season["year"], season)
            for key in record_keys(group):
                self.key_to_index[key] = index

    def overlay_poles(self, path: Path) -> None:
        for record in canonical_records(read_json(path)):
            keys = record_keys(record)
            index = self._index_for_keys(keys)
            if index is None:
                continue
            group = self.groups[index]
            for raw in record.get("seasonsByYear", {}).values():
                season = normalized_season(raw)
                if season is None:
                    continue
                existing = group["seasons"].get(season["year"])
                if existing is not None:
                    existing["poles"] = max(existing["poles"], season["poles"])

    def overlay_starts(self, path: Path) -> None:
        for record in canonical_records(read_json(path)):
            if self._reject_pre_2000_record(record):
                continue
            keys = record_keys(record)
            index = self._index_for_keys(keys)
            if index is None:
                continue
            group = self.groups[index]
            group["firstRace"] = first_race_min(group.get("firstRace"), record.get("firstRace"))
            for raw in record.get("seasonsByYear", {}).values():
                season = normalized_season(raw)
                if season is None:
                    continue
                existing = group["seasons"].get(season["year"])
                if existing is not None:
                    existing["starts"] = max(existing["starts"], season["starts"])

    def output(self) -> dict[str, Any]:
        records: list[dict[str, Any]] = []
        for group in self.groups:
            aliases = sorted(record_keys(group))
            seasons = [group["seasons"][year] for year in sorted(group["seasons"])]
            if not aliases or not seasons:
                continue
            championship_years = [
                season["year"]
                for season in seasons
                if season.get("position") == 1 and self._is_completed_championship_year(season["year"])
            ]
            first_race = group.get("firstRace")
            for alias in aliases:
                record: dict[str, Any] = {
                    "driverId": alias,
                    "aliases": aliases,
                    "championshipYears": championship_years,
                    "seasons": seasons,
                }
                override = FIRST_RACE_OVERRIDES.get(alias)
                if override is not None:
                    record["firstRace"] = override
                elif isinstance(first_race, dict):
                    record["firstRace"] = first_race
                records.append(record)

        return {
            "schemaVersion": 1,
            "drivers": sorted(records, key=lambda item: item["driverId"]),
        }

    def _index_for_keys(self, keys: set[str]) -> int | None:
        indexes = {self.key_to_index[key] for key in keys if key in self.key_to_index}
        if not indexes:
            return None
        return min(indexes)

    def _reject_pre_2000_record(self, record: dict[str, Any]) -> bool:
        keys = record_keys(record)
        rejected_years = set().union(*(REJECT_PRE_2000_SEASONS.get(key, set()) for key in keys))
        if not rejected_years:
            return False
        years = {
            to_int(season.get("year"), -1)
            for season in record.get("seasonsByYear", {}).values()
        }
        if years and years.issubset(rejected_years):
            self.rejected.append({"aliases": sorted(keys), "years": sorted(years), "reason": "cross-generation name collision"})
            return True
        return False

    def _is_completed_championship_year(self, year: int) -> bool:
        if year in self.completed:
            return True
        # Historical seasons outside the active PITLINE seed folders are complete.
        return year < 2026 and year not in {2026}


def validate_runtime_archive(archive: dict[str, Any]) -> None:
    top_keys = set(archive)
    if top_keys != {"schemaVersion", "drivers"}:
        raise ValueError(f"unexpected top-level keys: {sorted(top_keys)}")
    seen_ids: set[str] = set()
    for record in archive["drivers"]:
        extra = set(record) - DRIVER_FIELDS
        if extra:
            raise ValueError(f"{record.get('driverId')} has extra driver fields: {sorted(extra)}")
        driver_id = record["driverId"]
        if driver_id in seen_ids:
            raise ValueError(f"duplicate driverId: {driver_id}")
        seen_ids.add(driver_id)
        previous_year = None
        for season in record["seasons"]:
            extra_season = set(season) - SEASON_FIELDS
            if extra_season:
                raise ValueError(f"{driver_id} has extra season fields: {sorted(extra_season)}")
            year = season["year"]
            if previous_year is not None and year <= previous_year:
                raise ValueError(f"{driver_id} seasons are not strictly ascending")
            previous_year = year


def main() -> int:
    parser = argparse.ArgumentParser(description="Rebuild the Driver Detail runtime-only career archive.")
    parser.add_argument("--base", type=Path, required=True, help="Clean 2001+ career archive.")
    parser.add_argument("--pre-2000", type=Path, required=True, help="Formula1.com pre-2001 target-driver supplement.")
    parser.add_argument("--missing-local", type=Path, action="append", default=[], help="Local supplement for no-standings substitute seasons.")
    parser.add_argument("--pole-source", type=Path, action="append", default=[], help="Overlay only pole counts from this archive.")
    parser.add_argument("--start-source", type=Path, action="append", default=[], help="Overlay only start counts and first-race metadata from this archive.")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()

    builder = RuntimeArchiveBuilder(completed_years())
    builder.add_archive(args.base, source="base")
    builder.add_archive(args.pre_2000, source="pre_2000")
    for path in args.missing_local:
        builder.add_archive(path, source="missing_local")
    for path in args.start_source:
        builder.overlay_starts(path)
    for path in args.pole_source:
        builder.overlay_poles(path)

    archive = builder.output()
    validate_runtime_archive(archive)
    write_json(args.output, archive)

    print(
        json.dumps(
            {
                "output": str(args.output.relative_to(ROOT)) if args.output.is_relative_to(ROOT) else str(args.output),
                "schemaVersion": archive["schemaVersion"],
                "drivers": len(archive["drivers"]),
                "rejected": builder.rejected,
            },
            ensure_ascii=False,
            indent=2,
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
