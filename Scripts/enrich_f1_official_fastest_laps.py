#!/usr/bin/env python3
"""Backfill fastest-lap rankings from Formula1.com race fastest-laps pages."""

from __future__ import annotations

import argparse
import datetime as dt
import sys
import time
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import (  # noqa: E402
    DATA_SEEDS,
    collapse,
    driver_id_from_href,
    fetch_html,
    merge_by_id,
    parse_result_table_html,
    read_json,
    source_record,
    write_json,
)
from enrich_f1_official_phase1b import normalized_driver, row_is_no_result  # noqa: E402


def parse_fastest_laps(rows: list[list[Any]]) -> dict[str, dict[str, Any]]:
    if not rows:
        return {}

    headers = [collapse(cell.text) for cell in rows[0]]
    try:
        position_index = headers.index("Pos.")
        driver_index = headers.index("Driver")
    except ValueError:
        return {}

    time_index = headers.index("Time") if "Time" in headers else None
    fastest: dict[str, dict[str, Any]] = {}
    for row in rows[1:]:
        if row_is_no_result(row) or len(row) <= driver_index:
            continue
        rank_text = collapse(row[position_index].text)
        if not rank_text.isdigit():
            continue
        driver_id, _, _ = normalized_driver(row[driver_index].text, row[driver_index].href)
        fastest[driver_id] = {
            "rank": int(rank_text),
            "time": row[time_index].text if time_index is not None and len(row) > time_index else None,
        }
    return fastest


def fastest_laps_url(race: dict[str, Any]) -> str | None:
    official_url = race.get("officialUrl")
    if official_url:
        return official_url.replace("/race-result", "/fastest-laps")
    race_key = race.get("formula1RaceKey")
    race_id = race.get("id")
    if not race_key or not race_id:
        return None
    slug = "-".join(str(race_id).split("-")[1:])
    return f"https://www.formula1.com/en/results/{race.get('year')}/races/{race_key}/{slug}/fastest-laps"


def merge_fastest_laps(race_results: list[dict[str, Any]], fastest: dict[str, dict[str, Any]]) -> int:
    changed = 0
    for result in race_results:
        if result.get("driverId") not in fastest:
            continue
        entry = fastest[result["driverId"]]
        if result.get("fastestLapRank") != entry["rank"] or result.get("fastestLapTime") != entry.get("time"):
            result["fastestLapRank"] = entry["rank"]
            result["fastestLapTime"] = entry.get("time")
            changed += 1
    return changed


def main() -> int:
    parser = argparse.ArgumentParser(description="Backfill Formula1.com fastest-lap rankings into PITLINE race results.")
    parser.add_argument("--years", nargs="*", type=int, default=list(range(2001, 2027)))
    parser.add_argument("--delay", type=float, default=0.1)
    args = parser.parse_args()

    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    data_sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    manifest: dict[str, Any] = {"retrievedAt": retrieved_at, "years": {}}

    for year in args.years:
        season_dir = DATA_SEEDS / "seasons" / str(year)
        races = read_json(season_dir / "races.json", [])
        race_results = read_json(season_dir / "race_results.json", [])
        if not races or not race_results:
            continue

        results_by_race: dict[str, list[dict[str, Any]]] = {}
        for result in race_results:
            results_by_race.setdefault(result["raceWeekendId"], []).append(result)

        fetched = 0
        changed = 0
        for race in races:
            url = fastest_laps_url(race)
            if not url:
                continue
            print(f"Fastest laps {race['id']}...", flush=True)
            try:
                rows = parse_result_table_html(fetch_html(url, attempts=2), url)
            except Exception as error:  # noqa: BLE001 - source backfill should be resilient.
                print(f"  fastest-laps skipped: {error}", file=sys.stderr, flush=True)
                continue

            fastest = parse_fastest_laps(rows)
            changed += merge_fastest_laps(results_by_race.get(race["id"], []), fastest)
            fetched += 1
            source_id = f"f1-official-{race['id']}-fastest-laps"
            data_sources.append(
                source_record(
                    source_id,
                    f"Formula1.com {race['id']} Fastest Laps",
                    url,
                    retrieved_at,
                    "Official F1 fastest-laps page parsed into PITLINE race result metrics.",
                )
            )
            time.sleep(args.delay)

        write_json(season_dir / "race_results.json", race_results)
        manifest["years"][str(year)] = {"races": fetched, "updatedRows": changed}

    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id(data_sources, []))
    print("Fastest-lap backfill complete.")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    import json

    raise SystemExit(main())
