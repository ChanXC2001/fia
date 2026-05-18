#!/usr/bin/env python3
"""Merge a DriverCareerArchive supplement into the app resource archive."""

from __future__ import annotations

import argparse
import datetime as dt
import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_BASE = ROOT / "PITLINE" / "Resources" / "DriverCareerArchive.json"


def read_json(path: Path) -> dict[str, Any]:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def write_json(path: Path, value: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def record_keys(record: dict[str, Any]) -> set[str]:
    keys = set(record.get("aliases") or [])
    if record.get("driverId"):
        keys.add(record["driverId"])
    return {key for key in keys if key}


def first_race_min(lhs: dict[str, Any] | None, rhs: dict[str, Any] | None) -> dict[str, Any] | None:
    if lhs is None:
        return rhs
    if rhs is None:
        return lhs
    return lhs if (lhs.get("year", 9999), lhs.get("round", 9999)) <= (rhs.get("year", 9999), rhs.get("round", 9999)) else rhs


def canonical_records(archive: dict[str, Any]) -> list[dict[str, Any]]:
    seen: set[tuple[str, ...]] = set()
    records: list[dict[str, Any]] = []
    for record in archive.get("drivers", []):
        aliases = tuple(sorted(record_keys(record)))
        if aliases in seen:
            continue
        seen.add(aliases)
        records.append(record)
    return records


def merge_record(base: dict[str, Any] | None, supplement: dict[str, Any]) -> dict[str, Any]:
    if base is None:
        base = {}
    aliases = sorted(record_keys(base) | record_keys(supplement))
    seasons: dict[int, dict[str, Any]] = {}
    for source in (base, supplement):
        for season in source.get("seasons", []):
            year = season.get("year")
            if isinstance(year, int):
                seasons[year] = season

    merged = {**supplement, **base}
    merged["driverId"] = aliases[0] if aliases else supplement.get("driverId") or base.get("driverId")
    merged["aliases"] = aliases
    merged["firstRace"] = first_race_min(base.get("firstRace"), supplement.get("firstRace"))
    merged["championshipYears"] = sorted(
        {
            *(base.get("championshipYears") or []),
            *(supplement.get("championshipYears") or []),
            *(season["year"] for season in seasons.values() if season.get("position") == 1),
        }
    )
    merged["seasons"] = [seasons[year] for year in sorted(seasons)]
    return merged


def output_records(records: list[dict[str, Any]]) -> list[dict[str, Any]]:
    output: list[dict[str, Any]] = []
    for record in sorted(records, key=lambda item: item.get("driverId", "")):
        seasons = record.get("seasons", [])
        record = dict(record)
        record["championshipYears"] = sorted(
            {
                *(record.get("championshipYears") or []),
                *(season["year"] for season in seasons if season.get("position") == 1),
            }
        )
        aliases = record.get("aliases") or [record.get("driverId")]
        for alias in aliases:
            if not alias:
                continue
            item = dict(record)
            item["driverId"] = alias
            output.append(item)
    return output


def main() -> int:
    parser = argparse.ArgumentParser(description="Merge DriverCareerArchive supplement into base archive.")
    parser.add_argument("supplement", type=Path)
    parser.add_argument("--base", type=Path, default=DEFAULT_BASE)
    parser.add_argument("--output", type=Path, default=DEFAULT_BASE)
    args = parser.parse_args()

    base_archive = read_json(args.base)
    supplement_archive = read_json(args.supplement)

    groups: list[dict[str, Any]] = []
    key_to_index: dict[str, int] = {}
    for record in canonical_records(base_archive):
        index = len(groups)
        groups.append(record)
        for key in record_keys(record):
            key_to_index[key] = index

    for supplement in canonical_records(supplement_archive):
        matching_indexes = {key_to_index[key] for key in record_keys(supplement) if key in key_to_index}
        if matching_indexes:
            index = min(matching_indexes)
            groups[index] = merge_record(groups[index], supplement)
        else:
            index = len(groups)
            groups.append(merge_record(None, supplement))
        for key in record_keys(groups[index]):
            key_to_index[key] = index

    all_years = [
        season["year"]
        for record in groups
        for season in record.get("seasons", [])
        if isinstance(season.get("year"), int)
    ]
    output = {
        "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "coverage": {
            "fromYear": min(all_years) if all_years else None,
            "toYear": max(all_years) if all_years else None,
        },
        "primarySource": "Formula1.com official results pages stored in PITLINE generated career archive",
        "fieldPolicy": "Driver Detail minimal fields only: standings, points, teams, starts, wins, podiums, poles, fastest laps, DNFs.",
        "drivers": output_records(groups),
    }
    write_json(args.output, output)
    print(
        json.dumps(
            {
                "output": str(args.output.relative_to(ROOT)) if args.output.is_relative_to(ROOT) else str(args.output),
                "drivers": len(output["drivers"]),
                "coverage": output["coverage"],
            },
            ensure_ascii=False,
            indent=2,
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
