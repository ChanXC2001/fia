#!/usr/bin/env python3
"""Build Driver Detail career archive from Formula1.com official pages.

The script is intentionally narrow:
1. Use Formula1.com yearly driver results pages to match PITLINE target drivers
   and find each driver's first F1 season on the official site.
2. Fetch only target-driver active seasons from Formula1.com race-result,
   starting-grid, qualifying, and fastest-laps pages.
3. Persist only Driver Detail fields: season rank, points, teams, starts,
   wins, podiums, poles, fastest laps, DNFs, and first race metadata.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import datetime as dt
import json
import re
import sqlite3
import sys
import threading
import time
from collections import Counter
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from build_driver_career_archive import (  # noqa: E402
    DEFAULT_OUTPUT,
    ROOT,
    compact_points,
    localized_team_name,
    normalize_text,
    to_float,
    to_int,
)
from enrich_f1_official_phase1b import normalized_driver, row_is_no_result  # noqa: E402
from fetch_f1_official_seeds import (  # noqa: E402
    BASE_URL,
    Cell,
    code_from_driver_text,
    collapse,
    driver_id_from_href,
    fetch_html,
    full_url,
    parse_points,
    parse_position,
    parse_result_table,
    parse_result_table_html,
    race_slug_from_href,
    read_json,
)


DEFAULT_FROM_YEAR = 1950
DEFAULT_TO_YEAR = 2026
DEFAULT_TARGETS = ROOT / "DataSeeds" / "catalog" / "drivers.json"
DEFAULT_SQLITE = ROOT / "PITLINE" / "Resources" / "PitlineArchive.sqlite"

RETIREMENT_TOKENS = {
    "accident",
    "brakes",
    "clutch",
    "collision",
    "crash",
    "damage",
    "disqualified",
    "dnf",
    "electrical",
    "engine",
    "fire",
    "fuel",
    "gearbox",
    "hydraulics",
    "mechanical",
    "oil",
    "overheating",
    "puncture",
    "retired",
    "spun off",
    "suspension",
    "transmission",
    "water",
    "wheel",
    "withdrawn",
}


def official_driver_key(href: str | None) -> str | None:
    if not href:
        return None
    parts = [part for part in href.split("/") if part]
    try:
        index = parts.index("drivers")
    except ValueError:
        return None
    if index + 1 >= len(parts):
        return None
    key = parts[index + 1]
    return key.upper() if key else None


def parse_points_safe(value: Any) -> float:
    try:
        return parse_points(str(value))
    except (TypeError, ValueError):
        return 0.0


def race_result_url(row: list[Cell]) -> str | None:
    return full_url(row[0].href) if row and row[0].href else None


def race_label(year: int, row: list[Cell], index: int) -> dict[str, Any]:
    name = row[0].text if row else f"Round {index}"
    slug, formula1_key = race_slug_from_href(row[0].href if row else None, name)
    return {
        "id": f"{year}-{slug or f'round-{index}'}",
        "year": year,
        "round": index,
        "name": name,
        "formula1RaceKey": formula1_key,
        "url": race_result_url(row),
    }


def is_retirement(row: list[Cell], classified_position: int | None) -> bool:
    if classified_position is not None:
        return False
    text = normalize_text(" ".join(cell.text for cell in row))
    return any(token in text for token in RETIREMENT_TOKENS)


def empty_bucket() -> dict[str, Any]:
    return {
        "position": None,
        "points": None,
        "resultPoints": 0.0,
        "teamNames": Counter(),
        "starts": 0,
        "gridStarts": 0,
        "wins": 0,
        "podiums": 0,
        "poles": 0,
        "fastestLaps": 0,
        "dnfs": 0,
    }


def load_target_drivers() -> dict[str, dict[str, Any]]:
    targets: dict[str, dict[str, Any]] = {}
    for item in read_json(DEFAULT_TARGETS, []):
        driver_id = item.get("id")
        if not driver_id:
            continue
        targets[driver_id] = {
            "driverId": driver_id,
            "displayName": item.get("displayNameEn") or item.get("displayNameZh") or driver_id,
            "code": item.get("code"),
            "profileKey": official_driver_key(item.get("profileUrl")),
            "profileUrl": item.get("profileUrl"),
            "localFirstYear": None,
            "localLastYear": None,
        }

    if DEFAULT_SQLITE.exists():
        con = sqlite3.connect(DEFAULT_SQLITE)
        try:
            for table in ("driver_season_standings", "race_results"):
                try:
                    rows = con.execute(f"select driver_id, substr(id, 1, 4) from {table}").fetchall()
                except sqlite3.Error:
                    continue
                for driver_id, year_text in rows:
                    if driver_id not in targets:
                        continue
                    try:
                        year = int(year_text)
                    except (TypeError, ValueError):
                        continue
                    target = targets[driver_id]
                    target["localFirstYear"] = year if target["localFirstYear"] is None else min(target["localFirstYear"], year)
                    target["localLastYear"] = year if target["localLastYear"] is None else max(target["localLastYear"], year)
        finally:
            con.close()
    return targets


class OfficialTargetCareerBuilder:
    def __init__(self, years: list[int], delay: float, workers: int, metrics: set[str] | None = None) -> None:
        self.years = years
        self.delay = delay
        self.workers = max(workers, 1)
        self.metrics = metrics or {"race-result", "starting-grid", "qualifying", "fastest-laps"}
        self.targets = load_target_drivers()
        self.standings_candidates: dict[str, dict[str, Any]] = {}
        self.target_by_official_key: dict[str, list[dict[str, Any]]] = {}
        self.targets_by_result_key: dict[str, list[dict[str, Any]]] = {}
        self.result_key_by_year: dict[int, dict[str, str]] = {}
        self.records: dict[str, dict[int, dict[str, Any]]] = {}
        self.first_races: dict[str, dict[str, Any]] = {}
        self.aliases_by_record: dict[str, set[str]] = {}
        self.lock = threading.Lock()
        self.manifest: dict[str, Any] = {
            "sourcePolicy": "Formula1.com official pages only",
            "years": {},
            "matchedDrivers": 0,
            "unmatchedDrivers": [],
        }

    def build(self) -> dict[str, Any]:
        self._scan_official_driver_standings()
        self._match_targets()
        active_years = self.years
        print(
            f"Matched {len(self.target_by_official_key)} official driver keys; scanning {len(active_years)} requested years for {', '.join(sorted(self.metrics))}.",
            flush=True,
        )
        for year in active_years:
            self._fetch_year_metrics(year)

        return {
            "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
            "coverage": {"fromYear": min(active_years), "toYear": max(active_years)},
            "primarySource": "Formula1.com official results pages",
            "fieldPolicy": "Driver Detail minimal fields only: standings, points, teams, starts, wins, podiums, poles, fastest laps, DNFs.",
            "drivers": self._driver_records(),
            "manifest": self.manifest,
        }

    def _scan_official_driver_standings(self) -> None:
        for year in self.years:
            url = f"{BASE_URL}/en/results/{year}/drivers"
            print(f"Scanning official driver standings for {year}...", flush=True)
            try:
                rows = parse_result_table(url)
            except Exception as error:  # noqa: BLE001
                print(f"  official driver standings skipped: {error}", file=sys.stderr, flush=True)
                continue
            count = 0
            for row in rows[1:]:
                if row_is_no_result(row) or len(row) < 5:
                    continue
                key = official_driver_key(row[1].href)
                position = parse_position(row[0].text)
                if not key or position is None:
                    continue
                driver_name, code = code_from_driver_text(row[1].text)
                candidate = self.standings_candidates.setdefault(
                    key,
                    {
                        "officialKey": key,
                        "displayNames": Counter(),
                        "codes": Counter(),
                        "nationalities": Counter(),
                        "profileUrls": {},
                        "seasons": {},
                    },
                )
                candidate["displayNames"][driver_name] += 1
                if code:
                    candidate["codes"][code] += 1
                if row[2].text:
                    candidate["nationalities"][row[2].text] += 1
                candidate["profileUrls"][year] = full_url(row[1].href)
                candidate["seasons"][year] = {
                    "position": position,
                    "points": parse_points_safe(row[4].text),
                    "teamName": row[3].text,
                }
                count += 1
            self.manifest["years"].setdefault(str(year), {})["officialDriverRows"] = count
            time.sleep(self.delay)

    def _match_targets(self) -> None:
        by_profile_key = self.standings_candidates
        by_name: dict[str, list[dict[str, Any]]] = {}
        for candidate in self.standings_candidates.values():
            names = candidate["displayNames"]
            for name in names:
                by_name.setdefault(normalize_text(name), []).append(candidate)
                by_name.setdefault(driver_id_from_href(None, name), []).append(candidate)

        unmatched: list[dict[str, Any]] = []
        grouped_aliases: dict[str, set[str]] = {}
        for target in self.targets.values():
            candidate = None
            if target.get("profileKey") and target["profileKey"] in by_profile_key:
                candidate = by_profile_key[target["profileKey"]]
            if candidate is None:
                candidate = self._choose_by_name(target, by_name)
            if candidate is None:
                unmatched.append({
                    "driverId": target["driverId"],
                    "displayName": target["displayName"],
                    "reason": "No Formula1.com official driver result match",
                })
                continue
            official_key = candidate["officialKey"]
            active_years = sorted(candidate["seasons"])
            target["officialKey"] = official_key
            target["officialDisplayName"] = candidate["displayNames"].most_common(1)[0][0]
            target["officialCode"] = candidate["codes"].most_common(1)[0][0] if candidate["codes"] else target.get("code")
            target["officialNationality"] = candidate["nationalities"].most_common(1)[0][0] if candidate["nationalities"] else None
            target["officialActiveYears"] = active_years
            target["officialFirstYear"] = min(active_years)
            target["officialLastYear"] = max(active_years)
            target["standingsSeasons"] = candidate["seasons"]
            self.target_by_official_key.setdefault(official_key, []).append(target)
            grouped_aliases.setdefault(official_key, set()).add(target["driverId"])

        for official_key, aliases in grouped_aliases.items():
            record_id = self._record_id(official_key)
            self.aliases_by_record[record_id] = aliases
        self._rebuild_result_match_index()
        self.manifest["matchedDrivers"] = sum(len(items) for items in self.target_by_official_key.values())
        self.manifest["unmatchedDrivers"] = unmatched

    def _rebuild_result_match_index(self) -> None:
        for official_key, targets in self.target_by_official_key.items():
            target = targets[0]
            self.targets_by_result_key[official_key] = targets
            names = {
                target.get("officialDisplayName"),
                target.get("displayName"),
            }
            for year in sorted(set(target.get("officialActiveYears", [])) | set(self.years)):
                bucket = self.result_key_by_year.setdefault(year, {})
                for name in names:
                    if not name:
                        continue
                    bucket[normalize_text(name)] = official_key
                    bucket[driver_id_from_href(None, name)] = official_key

        for target in self.targets.values():
            if target.get("officialKey"):
                continue
            local_key = f"LOCAL:{target['driverId']}"
            self.targets_by_result_key[local_key] = [target]
            self.aliases_by_record[target["driverId"]] = {target["driverId"]}
            names = {
                target.get("displayName"),
                target.get("driverId"),
            }
            for year in self.years:
                bucket = self.result_key_by_year.setdefault(year, {})
                for name in names:
                    if not name:
                        continue
                    bucket.setdefault(normalize_text(name), local_key)
                    bucket.setdefault(driver_id_from_href(None, name), local_key)

    def _choose_by_name(self, target: dict[str, Any], by_name: dict[str, list[dict[str, Any]]]) -> dict[str, Any] | None:
        keys = [
            normalize_text(target.get("displayName")),
            driver_id_from_href(None, target.get("displayName") or ""),
            normalize_text(target.get("driverId")),
            target.get("driverId"),
        ]
        candidates: list[dict[str, Any]] = []
        for key in keys:
            for candidate in by_name.get(key, []):
                if candidate not in candidates:
                    candidates.append(candidate)
        if not candidates:
            return None

        target_code = target.get("code")
        if target_code:
            coded = [item for item in candidates if target_code in item["codes"]]
            if coded:
                candidates = coded
        local_first = target.get("localFirstYear")
        local_last = target.get("localLastYear")
        if local_first is not None:
            overlapping = [
                item
                for item in candidates
                if min(item["seasons"]) <= local_first and (local_last is None or max(item["seasons"]) >= local_first)
            ]
            if overlapping:
                candidates = overlapping
        return min(candidates, key=lambda item: (abs((local_first or min(item["seasons"])) - min(item["seasons"])), min(item["seasons"])))

    def _fetch_year_metrics(self, year: int) -> None:
        year_targets = set(self.result_key_by_year.get(year, {}).values())
        if not year_targets:
            return
        races_url = f"{BASE_URL}/en/results/{year}/races"
        print(f"Fetching official target-driver metrics for {year}...", flush=True)
        try:
            rows = parse_result_table(races_url)
        except Exception as error:  # noqa: BLE001
            print(f"  official race list skipped: {error}", file=sys.stderr, flush=True)
            return
        races = [
            race_label(year, row, index)
            for index, row in enumerate(rows[1:], start=1)
            if not row_is_no_result(row) and race_result_url(row)
        ]
        manifest = self.manifest["years"].setdefault(str(year), {})
        manifest["raceWeekends"] = len(races)
        manifest["targetOfficialKeys"] = len(year_targets)
        counters = Counter()
        with concurrent.futures.ThreadPoolExecutor(max_workers=self.workers) as executor:
            futures = [executor.submit(self._fetch_race_metrics, race, year_targets) for race in races]
            for future in concurrent.futures.as_completed(futures):
                counters.update(future.result())
        manifest["raceResultRows"] = counters["raceResultRows"]
        manifest["startingGridRows"] = counters["startingGridRows"]
        manifest["qualifyingPoleRows"] = counters["qualifyingPoleRows"]
        manifest["fastestLapRows"] = counters["fastestLapRows"]
        time.sleep(self.delay)

    def _fetch_race_metrics(self, race: dict[str, Any], year_targets: set[str]) -> Counter:
        counters = Counter()
        url = race["url"]
        if not url:
            return counters
        if "race-result" in self.metrics:
            try:
                race_rows = parse_result_table_html(fetch_html(url, attempts=2), url)
                counters["raceResultRows"] += self._merge_race_results(race, race_rows, year_targets)
            except Exception as error:  # noqa: BLE001
                print(f"  race-result skipped {race['id']}: {error}", file=sys.stderr, flush=True)

        if "starting-grid" in self.metrics:
            starting_grid_url = url.replace("/race-result", "/starting-grid")
            try:
                starting_grid_rows = parse_result_table_html(fetch_html(starting_grid_url, attempts=2), starting_grid_url)
                counters["startingGridRows"] += self._merge_starting_grid(race, starting_grid_rows, year_targets)
            except Exception as error:  # noqa: BLE001
                print(f"  starting-grid skipped {race['id']}: {error}", file=sys.stderr, flush=True)

        if "qualifying" in self.metrics:
            qualifying_url = url.replace("/race-result", "/qualifying")
            try:
                qualifying_rows = parse_result_table_html(fetch_html(qualifying_url, attempts=2), qualifying_url)
                counters["qualifyingPoleRows"] += self._merge_qualifying(race, qualifying_rows, year_targets)
            except Exception as error:  # noqa: BLE001
                print(f"  qualifying skipped {race['id']}: {error}", file=sys.stderr, flush=True)

        if "fastest-laps" in self.metrics:
            fastest_url = url.replace("/race-result", "/fastest-laps")
            try:
                fastest_rows = parse_result_table_html(fetch_html(fastest_url, attempts=2), fastest_url)
                counters["fastestLapRows"] += self._merge_fastest_laps(race, fastest_rows, year_targets)
            except Exception as error:  # noqa: BLE001
                print(f"  fastest-laps skipped {race['id']}: {error}", file=sys.stderr, flush=True)
        return counters

    def _result_official_key(self, cell: Cell, year: int) -> str | None:
        key = official_driver_key(cell.href)
        if key:
            return key
        name, code = code_from_driver_text(cell.text)
        lookup = self.result_key_by_year.get(year, {})
        for candidate in (normalize_text(name), driver_id_from_href(None, name)):
            if candidate in lookup:
                return lookup[candidate]
        if code and str(code).upper() in lookup:
            return lookup[str(code).upper()]
        return None

    def _merge_race_results(self, race: dict[str, Any], rows: list[list[Cell]], year_targets: set[str]) -> int:
        merged = 0
        for row in rows[1:]:
            if row_is_no_result(row) or len(row) < 7:
                continue
            official_key = self._result_official_key(row[2], race["year"])
            if official_key not in year_targets:
                continue
            driver_id, display_name, code = normalized_driver(row[2].text, row[2].href)
            classified_position = to_int(row[0].text)
            with self.lock:
                targets = self.targets_by_result_key.get(official_key, [])
                if not targets:
                    continue
                target = targets[0]
                record_id = self._record_id(official_key)
                bucket = self._season_bucket(record_id, race["year"])
                standing = target.get("standingsSeasons", {}).get(race["year"], {})
                bucket["position"] = standing.get("position", bucket["position"])
                bucket["points"] = standing.get("points", bucket["points"])
                if row[3].text:
                    bucket["teamNames"][row[3].text] += 1
                elif standing.get("teamName"):
                    bucket["teamNames"][standing["teamName"]] += 1
                bucket["resultPoints"] += parse_points_safe(row[6].text)
                bucket["starts"] += 1
                if classified_position == 1:
                    bucket["wins"] += 1
                if classified_position is not None and 1 <= classified_position <= 3:
                    bucket["podiums"] += 1
                if is_retirement(row, classified_position):
                    bucket["dnfs"] += 1
                self._record_first_race(record_id, race)
                self._update_record_meta(record_id, target, display_name, code)
            merged += 1
        return merged

    def _merge_starting_grid(self, race: dict[str, Any], rows: list[list[Cell]], year_targets: set[str]) -> int:
        headers = [collapse(cell.text) for cell in rows[0]] if rows else []
        try:
            driver_index = headers.index("Driver")
        except ValueError:
            driver_index = 2
        try:
            team_index = headers.index("Team")
        except ValueError:
            team_index = 3

        merged = 0
        for row in rows[1:]:
            if row_is_no_result(row) or len(row) <= driver_index:
                continue
            official_key = self._result_official_key(row[driver_index], race["year"])
            if official_key not in year_targets:
                continue
            driver_id, display_name, code = normalized_driver(row[driver_index].text, row[driver_index].href)
            with self.lock:
                targets = self.targets_by_result_key.get(official_key, [])
                if not targets:
                    continue
                target = targets[0]
                record_id = self._record_id(official_key)
                bucket = self._season_bucket(record_id, race["year"])
                standing = target.get("standingsSeasons", {}).get(race["year"], {})
                bucket["position"] = standing.get("position", bucket["position"])
                bucket["points"] = standing.get("points", bucket["points"])
                if len(row) > team_index and row[team_index].text:
                    bucket["teamNames"][row[team_index].text] += 1
                elif standing.get("teamName"):
                    bucket["teamNames"][standing["teamName"]] += 1
                bucket["gridStarts"] += 1
                self._record_first_race(record_id, race)
                self._update_record_meta(record_id, target, display_name, code)
            merged += 1
        return merged

    def _merge_qualifying(self, race: dict[str, Any], rows: list[list[Cell]], year_targets: set[str]) -> int:
        merged = 0
        for row in rows[1:]:
            if row_is_no_result(row) or len(row) < 4:
                continue
            if to_int(row[0].text) != 1:
                continue
            official_key = self._result_official_key(row[2], race["year"])
            if official_key not in year_targets:
                continue
            with self.lock:
                record_id = self._record_id(official_key)
                bucket = self._season_bucket(record_id, race["year"])
                bucket["poles"] += 1
                if row[3].text:
                    bucket["teamNames"][row[3].text] += 1
            merged += 1
        return merged

    def _merge_fastest_laps(self, race: dict[str, Any], rows: list[list[Cell]], year_targets: set[str]) -> int:
        headers = [collapse(cell.text) for cell in rows[0]] if rows else []
        try:
            position_index = headers.index("Pos.")
            driver_index = headers.index("Driver")
        except ValueError:
            return 0
        merged = 0
        for row in rows[1:]:
            if row_is_no_result(row) or len(row) <= driver_index:
                continue
            if to_int(row[position_index].text) != 1:
                continue
            official_key = self._result_official_key(row[driver_index], race["year"])
            if official_key not in year_targets:
                continue
            with self.lock:
                record_id = self._record_id(official_key)
                self._season_bucket(record_id, race["year"])["fastestLaps"] += 1
            merged += 1
        return merged

    def _record_id(self, official_key: str) -> str:
        targets = self.targets_by_result_key.get(official_key) or self.target_by_official_key.get(official_key, [])
        if not targets:
            return official_key
        return sorted(target["driverId"] for target in targets)[0]

    def _season_bucket(self, record_id: str, year: int) -> dict[str, Any]:
        return self.records.setdefault(record_id, {}).setdefault(year, empty_bucket())

    def _record_first_race(self, record_id: str, race: dict[str, Any]) -> None:
        current = self.first_races.get(record_id)
        candidate = {
            "year": race["year"],
            "round": race["round"],
            "raceName": race["name"],
            "raceId": race["id"],
        }
        if current is None or (candidate["year"], candidate["round"]) < (current["year"], current["round"]):
            self.first_races[record_id] = candidate

    def _update_record_meta(self, record_id: str, target: dict[str, Any], display_name: str, code: str | None) -> None:
        meta = self.records.setdefault(record_id, {}).setdefault("_meta", {})
        meta["displayNameEn"] = target.get("officialDisplayName") or display_name
        meta["displayNameZh"] = target.get("displayName") or display_name
        meta["code"] = target.get("officialCode") or code
        meta["nationality"] = target.get("officialNationality")
        meta["officialKey"] = target.get("officialKey")
        meta["officialFirstYear"] = target.get("officialFirstYear")
        meta["officialLastYear"] = target.get("officialLastYear")

    def _driver_records(self) -> list[dict[str, Any]]:
        output: list[dict[str, Any]] = []
        for record_id, rows_by_year in sorted(self.records.items()):
            meta = rows_by_year.get("_meta", {})
            aliases = sorted(self.aliases_by_record.get(record_id, {record_id}))
            season_rows = [
                self._finalize_season(year, rows_by_year[year])
                for year in sorted(key for key in rows_by_year if isinstance(key, int))
            ]
            if not season_rows:
                continue
            championship_years = [row["year"] for row in season_rows if row.get("position") == 1]
            record = {
                "driverId": aliases[0],
                "aliases": aliases,
                "officialKey": meta.get("officialKey"),
                "displayNameEn": meta.get("displayNameEn") or aliases[0],
                "displayNameZh": meta.get("displayNameZh") or meta.get("displayNameEn") or aliases[0],
                "code": meta.get("code"),
                "nationality": meta.get("nationality"),
                "firstRace": self.first_races.get(record_id),
                "championshipYears": championship_years,
                "seasons": season_rows,
            }
            for alias in aliases:
                alias_record = dict(record)
                alias_record["driverId"] = alias
                output.append(alias_record)
        return output

    def _finalize_season(self, year: int, row: dict[str, Any]) -> dict[str, Any]:
        team_names = [localized_team_name(name) for name, _ in row["teamNames"].most_common()]
        points = row["points"] if row["points"] is not None else row["resultPoints"]
        starts = max(row["starts"], row.get("gridStarts", 0))
        dnfs = row["dnfs"] + max(0, starts - row["starts"])
        return {
            "year": year,
            "teamName": " / ".join(team_names),
            "position": row["position"],
            "points": compact_points(to_float(points)),
            "starts": starts,
            "wins": row["wins"],
            "podiums": row["podiums"],
            "poles": row["poles"],
            "fastestLaps": row["fastestLaps"],
            "dnfs": dnfs,
        }


def parse_years(args: argparse.Namespace) -> list[int]:
    if args.years:
        return sorted(set(args.years))
    return list(range(args.from_year, args.to_year + 1))


def output_label(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def main() -> int:
    parser = argparse.ArgumentParser(description="Build PITLINE Driver Detail career archive from Formula1.com official pages.")
    parser.add_argument("--years", nargs="*", type=int)
    parser.add_argument("--from-year", type=int, default=DEFAULT_FROM_YEAR)
    parser.add_argument("--to-year", type=int, default=DEFAULT_TO_YEAR)
    parser.add_argument("--delay", type=float, default=0.02)
    parser.add_argument("--workers", type=int, default=6)
    parser.add_argument(
        "--metrics",
        nargs="*",
        choices=["race-result", "starting-grid", "qualifying", "fastest-laps"],
        help="Limit fetched race metric pages. Defaults to all supported pages.",
    )
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()

    metrics = set(args.metrics or []) or None
    archive = OfficialTargetCareerBuilder(parse_years(args), args.delay, args.workers, metrics).build()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", encoding="utf-8") as handle:
        json.dump(archive, handle, ensure_ascii=False, indent=2)
        handle.write("\n")

    print(
        json.dumps(
            {
                "output": output_label(args.output),
                "drivers": len(archive["drivers"]),
                "coverage": archive["coverage"],
                "matchedDrivers": archive["manifest"]["matchedDrivers"],
                "unmatchedDrivers": len(archive["manifest"]["unmatchedDrivers"]),
                "fields": archive["fieldPolicy"],
            },
            ensure_ascii=False,
            indent=2,
        )
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
