#!/usr/bin/env python3
"""Backfill qualifying result files from Formula1.com qualifying pages only."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
import time
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import (  # noqa: E402
    DATA_SEEDS,
    fetch_html,
    merge_by_id,
    parse_result_table_html,
    read_json,
    source_record,
    write_json,
)
from enrich_f1_official_phase1b import load_catalog_map, parse_qualifying  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description="Backfill Formula1.com qualifying result files.")
    parser.add_argument("--years", nargs="*", type=int, default=list(range(2001, 2027)))
    parser.add_argument("--delay", type=float, default=0.1)
    args = parser.parse_args()

    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    data_sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    drivers = load_catalog_map("drivers.json")
    teams = load_catalog_map("teams.json")
    manifest: dict[str, object] = {"retrievedAt": retrieved_at, "years": {}}

    for year in args.years:
        season_dir = DATA_SEEDS / "seasons" / str(year)
        races = read_json(season_dir / "races.json", [])
        if not races:
            continue

        qualifying_results: list[dict[str, object]] = []
        fetched = 0
        for race in races:
            race_url = race.get("officialUrl")
            if not race_url:
                continue
            qualifying_url = race_url.replace("/race-result", "/qualifying")
            qualifying_source = f"f1-official-{race['id']}-qualifying"
            print(f"Qualifying {race['id']}...", flush=True)
            try:
                rows = parse_result_table_html(fetch_html(qualifying_url, attempts=2), qualifying_url)
                parsed = parse_qualifying(race, rows, qualifying_source, drivers, teams)
            except Exception as error:  # noqa: BLE001 - keep backfill resilient.
                print(f"  qualifying skipped: {error}", file=sys.stderr, flush=True)
                continue
            if parsed:
                qualifying_results.extend(parsed)
                data_sources.append(
                    source_record(
                        qualifying_source,
                        f"Formula1.com {race['id']} Qualifying",
                        qualifying_url,
                        retrieved_at,
                        "Official F1 qualifying result page parsed into PITLINE seed format.",
                    )
                )
                fetched += 1
            time.sleep(args.delay)

        if qualifying_results:
            write_json(season_dir / "qualifying_results.json", qualifying_results)
        manifest["years"][str(year)] = {
            "races": fetched,
            "qualifyingResults": len(qualifying_results),
        }

    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id(data_sources, []))
    print("Qualifying backfill complete.")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
