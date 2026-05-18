#!/usr/bin/env python3
"""Build a lightweight whole-career archive for Driver Detail.

The main PITLINE archive intentionally covers the app's season surfaces. Driver
Detail needs a different shape: a pre-aggregated, per-driver career file that can
include seasons outside the global season picker without changing the rest of
the app.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import time
import unicodedata
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_OUTPUT = ROOT / "PITLINE" / "Resources" / "DriverCareerArchive.json"
JOLPICA_BASE = "https://api.jolpi.ca/ergast/f1"

TEAM_NAME_ZH: dict[str, str] = {
    "alfa romeo": "阿尔法·罗密欧",
    "alfa romeo ferrari": "阿尔法·罗密欧·法拉利",
    "alfa romeo racing ferrari": "阿尔法·罗密欧·法拉利",
    "alphatauri": "小红牛",
    "alphatauri honda": "小红牛·本田",
    "alphatauri rbpt": "小红牛·RBPT",
    "alpine": "阿尔派",
    "alpine renault": "阿尔派·雷诺",
    "aston martin": "阿斯顿·马丁",
    "aston martin aramco mercedes": "阿斯顿·马丁·梅赛德斯",
    "bar honda": "BAR·本田",
    "bmw sauber": "宝马索伯",
    "brawn mercedes": "布朗·梅赛德斯",
    "cadillac": "凯迪拉克",
    "caterham renault": "卡特汉姆·雷诺",
    "ferrari": "法拉利",
    "force india ferrari": "印度力量·法拉利",
    "force india mercedes": "印度力量·梅赛德斯",
    "haas": "哈斯",
    "haas ferrari": "哈斯·法拉利",
    "haas f1 team": "哈斯",
    "honda": "本田",
    "jaguar cosworth": "捷豹·考斯沃斯",
    "jordan ford": "乔丹·福特",
    "jordan honda": "乔丹·本田",
    "jordan toyota": "乔丹·丰田",
    "lotus mercedes": "路特斯·梅赛德斯",
    "lotus renault": "路特斯·雷诺",
    "marussia ferrari": "玛鲁西亚·法拉利",
    "mclaren": "迈凯伦",
    "mclaren mercedes": "迈凯伦·梅赛德斯",
    "mclaren renault": "迈凯伦·雷诺",
    "mclaren honda": "迈凯伦·本田",
    "mercedes": "梅赛德斯",
    "midland toyota": "米德兰·丰田",
    "minardi cosworth": "米纳尔迪·考斯沃斯",
    "minardi european": "米纳尔迪·European",
    "minardi ford": "米纳尔迪·福特",
    "racing bulls": "小红牛",
    "racing point bwt mercedes": "赛点·梅赛德斯",
    "racing point force india mercedes": "赛点印度力量·梅赛德斯",
    "red bull": "红牛",
    "red bull racing": "红牛",
    "red bull racing honda": "红牛·本田",
    "red bull racing honda rbpt": "红牛·本田 RBPT",
    "red bull racing renault": "红牛·雷诺",
    "renault": "雷诺",
    "sauber": "索伯",
    "sauber bmw": "索伯·宝马",
    "sauber ferrari": "索伯·法拉利",
    "scuderia alphatauri honda": "小红牛·本田",
    "scuderia toro rosso": "红牛二队",
    "scuderia toro rosso ferrari": "红牛二队·法拉利",
    "scuderia toro rosso honda": "红牛二队·本田",
    "spyker ferrari": "世爵·法拉利",
    "super aguri honda": "超级亚久里·本田",
    "toyota": "丰田",
    "virgin cosworth": "维珍·考斯沃斯",
    "williams": "威廉姆斯",
    "williams bmw": "威廉姆斯·宝马",
    "williams cosworth": "威廉姆斯·考斯沃斯",
    "williams ferrari": "威廉姆斯·法拉利",
    "williams mercedes": "威廉姆斯·梅赛德斯",
    "williams renault": "威廉姆斯·雷诺",
    "williams toyota": "威廉姆斯·丰田",
}


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def write_json(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def normalize_text(value: Any) -> str:
    text = "" if value is None else str(value)
    text = unicodedata.normalize("NFKD", text)
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


def slugify(value: Any) -> str:
    return re.sub(r"[^a-z0-9]+", "-", normalize_text(value)).strip("-")


def to_int(value: Any) -> int | None:
    if value in (None, ""):
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def to_float(value: Any) -> float:
    if value in (None, ""):
        return 0.0
    try:
        return float(value)
    except (TypeError, ValueError):
        return 0.0


def compact_points(value: float) -> int | float:
    rounded = round(value)
    if abs(value - rounded) < 0.001:
        return int(rounded)
    return round(value, 1)


def localized_team_name(value: str) -> str:
    normalized = normalize_text(value)
    if normalized in TEAM_NAME_ZH:
        return TEAM_NAME_ZH[normalized]
    for key, label in TEAM_NAME_ZH.items():
        if normalized == key or normalized.startswith(f"{key} "):
            return label
    return value


class CareerBuilder:
    def __init__(self, years: list[int], fetch_supplemental: bool, delay: float) -> None:
        self.years = years
        self.fetch_supplemental = fetch_supplemental
        self.delay = delay
        self.drivers = read_json(DATA_SEEDS / "catalog" / "drivers.json", [])
        self.driver_by_id = {item["id"]: item for item in self.drivers}
        self.person_key_by_driver_id = self._person_keys()
        self.aliases_by_person: dict[str, set[str]] = {}
        for driver_id, person_key in self.person_key_by_driver_id.items():
            self.aliases_by_person.setdefault(person_key, set()).add(driver_id)
        self.records: dict[str, dict[int, dict[str, Any]]] = {}
        self.jolpica_standings: dict[int, list[dict[str, Any]]] = {}
        self.jolpica_results: dict[int, dict[str, dict[str, int]]] = {}
        self.jolpica_qualifying: dict[int, dict[str, int]] = {}

    def _person_keys(self) -> dict[str, str]:
        mapping: dict[str, str] = {}
        for item in self.drivers:
            driver_id = item["id"]
            display = item.get("displayNameEn") or item.get("displayNameZh") or driver_id
            key = normalize_text(display)
            mapping[driver_id] = key or driver_id
        return mapping

    def person_key(self, driver_id: str) -> str:
        return self.person_key_by_driver_id.get(driver_id, driver_id)

    def build(self) -> dict[str, Any]:
        if self.fetch_supplemental:
            self._load_jolpica()

        for year in self.years:
            self._merge_year(year)

        drivers: list[dict[str, Any]] = []
        for person_key, rows_by_year in sorted(self.records.items()):
            aliases = sorted(self.aliases_by_person.get(person_key, []))
            seasons = [rows_by_year[year] for year in sorted(rows_by_year)]
            if not seasons:
                continue
            for alias in aliases:
                drivers.append(
                    {
                        "driverId": alias,
                        "aliases": aliases,
                        "seasons": seasons,
                    }
                )

        return {
            "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
            "coverage": {"fromYear": min(self.years), "toYear": max(self.years)},
            "primarySource": "Formula1.com official results pages stored in DataSeeds/seasons",
            "supplementalSource": "Jolpica Ergast-compatible API for fastest laps and missing qualifying metrics" if self.fetch_supplemental else None,
            "drivers": drivers,
        }

    def _merge_year(self, year: int) -> None:
        season_dir = DATA_SEEDS / "seasons" / str(year)
        standings = read_json(season_dir / "driver_standings.json", [])
        supplemental_standings = self.jolpica_standings.get(year, [])
        if not standings and not supplemental_standings:
            return
        team_names = self._team_names(season_dir)
        local_metrics = self._local_metrics(season_dir)
        jolpica_metrics = self.jolpica_results.get(year, {})
        jolpica_poles = self.jolpica_qualifying.get(year, {})

        standing_rows: list[dict[str, Any]] = []
        seen_person_keys: set[str] = set()
        for standing in standings:
            driver_id = standing["driverId"]
            person_key = self.person_key(driver_id)
            standing_rows.append({**standing, "personKey": person_key})
            seen_person_keys.add(person_key)
        for standing in supplemental_standings:
            person_key = standing["personKey"]
            if person_key in seen_person_keys:
                continue
            standing_rows.append(standing)
            seen_person_keys.add(person_key)

        for standing in standing_rows:
            driver_id = standing["driverId"]
            person_key = standing["personKey"]
            self.aliases_by_person.setdefault(person_key, set()).add(driver_id)
            local = local_metrics.get(driver_id, {})
            supplemental = jolpica_metrics.get(person_key, {})
            starts = max(local.get("starts", 0), supplemental.get("starts", 0))
            wins = max(local.get("wins", 0), supplemental.get("wins", 0))
            podiums = max(local.get("podiums", 0), supplemental.get("podiums", 0))
            poles = max(local.get("poles", 0), jolpica_poles.get(person_key, 0), supplemental.get("gridPoles", 0) if local.get("poles", 0) == 0 and jolpica_poles.get(person_key, 0) == 0 else 0)
            fastest_laps = max(local.get("fastestLaps", 0), supplemental.get("fastestLaps", 0))
            dnfs = max(local.get("dnfs", 0), supplemental.get("dnfs", 0))
            if starts == 0:
                starts = local.get("classifiedFinishes", 0) + dnfs

            self.records.setdefault(person_key, {})[year] = {
                "year": year,
                "teamName": localized_team_name(team_names.get(driver_id) or standing.get("officialTeamName") or ""),
                "position": to_int(standing.get("position")),
                "points": compact_points(to_float(standing.get("points"))),
                "starts": starts,
                "wins": wins,
                "podiums": podiums,
                "poles": poles,
                "fastestLaps": fastest_laps,
                "dnfs": dnfs,
            }

    def _team_names(self, season_dir: Path) -> dict[str, str]:
        grouped: dict[str, list[str]] = {}
        for stint in read_json(season_dir / "driver_team_seasons.json", []):
            driver_id = stint.get("driverId")
            if not driver_id:
                continue
            name = stint.get("officialTeamName") or stint.get("teamId")
            if name and name not in grouped.setdefault(driver_id, []):
                grouped[driver_id].append(name)
        return {driver_id: " / ".join(names) for driver_id, names in grouped.items()}

    def _local_metrics(self, season_dir: Path) -> dict[str, dict[str, int]]:
        metrics: dict[str, dict[str, int]] = {}

        def bucket(driver_id: str) -> dict[str, int]:
            return metrics.setdefault(
                driver_id,
                {
                    "starts": 0,
                    "wins": 0,
                    "podiums": 0,
                    "poles": 0,
                    "fastestLaps": 0,
                    "dnfs": 0,
                    "classifiedFinishes": 0,
                },
            )

        for result in read_json(season_dir / "race_results.json", []):
            driver_id = result.get("driverId")
            if not driver_id:
                continue
            item = bucket(driver_id)
            position = to_int(result.get("classifiedPosition"))
            status = normalize_text(result.get("status"))
            item["starts"] += 1
            if position == 1:
                item["wins"] += 1
            if position is not None and 1 <= position <= 3:
                item["podiums"] += 1
            if to_int(result.get("fastestLapRank")) == 1:
                item["fastestLaps"] += 1
            if position is not None:
                item["classifiedFinishes"] += 1
            elif status in {"dnf", "retired", "not classified", "nc"}:
                item["dnfs"] += 1

        for result in read_json(season_dir / "qualifying_results.json", []):
            driver_id = result.get("driverId")
            if driver_id and to_int(result.get("position")) == 1:
                bucket(driver_id)["poles"] += 1

        return metrics

    def _load_jolpica(self) -> None:
        for year in self.years:
            print(f"Fetching Jolpica supplemental metrics for {year}...", flush=True)
            self.jolpica_standings[year] = self._jolpica_standings(year)
            self.jolpica_results[year] = self._jolpica_result_metrics(year)
            self.jolpica_qualifying[year] = self._jolpica_qualifying_metrics(year)
            time.sleep(self.delay)

    def _fetch_jolpica(self, path: str, attempts: int = 3) -> dict[str, Any] | None:
        url = f"{JOLPICA_BASE}/{path}"
        request = urllib.request.Request(url, headers={"User-Agent": "PITLINE career archive builder"})
        last_error: Exception | None = None
        for attempt in range(1, attempts + 1):
            try:
                with urllib.request.urlopen(request, timeout=30) as response:
                    return json.loads(response.read().decode("utf-8"))
            except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as error:
                last_error = error
                if attempt < attempts:
                    time.sleep(min(0.5 * attempt, 2.0))
        print(f"  supplemental skipped: {url}: {last_error}", flush=True)
        return None

    def _fetch_jolpica_races(self, path: str) -> list[dict[str, Any]]:
        offset = 0
        limit = 100
        races_by_key: dict[tuple[str, str], dict[str, Any]] = {}
        while True:
            data = self._fetch_jolpica(f"{path}?limit={limit}&offset={offset}")
            if not data:
                break
            mrdata = data.get("MRData", {})
            total = to_int(mrdata.get("total")) or 0
            page_limit = to_int(mrdata.get("limit")) or limit
            page_offset = to_int(mrdata.get("offset")) or offset
            races = mrdata.get("RaceTable", {}).get("Races", [])
            for race in races:
                key = (str(race.get("season")), str(race.get("round")))
                races_by_key[key] = race
            offset = page_offset + page_limit
            if offset >= total or not races:
                break
        return [races_by_key[key] for key in sorted(races_by_key, key=lambda item: (item[0], int(item[1])))]

    def _jolpica_standings(self, year: int) -> list[dict[str, Any]]:
        data = self._fetch_jolpica(f"{year}/driverstandings.json?limit=100")
        standings = data.get("MRData", {}).get("StandingsTable", {}).get("StandingsLists", []) if data else []
        rows = standings[0].get("DriverStandings", []) if standings else []
        output: list[dict[str, Any]] = []
        for item in rows:
            driver = item.get("Driver", {})
            person_key = self._map_jolpica_driver(driver, year)
            if not person_key:
                continue
            aliases = sorted(self.aliases_by_person.get(person_key, []))
            driver_id = aliases[0] if aliases else slugify(f"{driver.get('givenName', '')} {driver.get('familyName', '')}")
            constructors = item.get("Constructors") or []
            team_name = " / ".join(constructor.get("name", "") for constructor in constructors if constructor.get("name"))
            position = to_int(item.get("position"))
            output.append({
                "driverId": driver_id,
                "personKey": person_key,
                "position": position,
                "points": compact_points(to_float(item.get("points"))),
                "officialTeamName": team_name,
            })
        return output

    def _jolpica_result_metrics(self, year: int) -> dict[str, dict[str, int]]:
        races = self._fetch_jolpica_races(f"{year}/results.json")
        metrics: dict[str, dict[str, int]] = {}

        def bucket(person_key: str) -> dict[str, int]:
            return metrics.setdefault(
                person_key,
                {"starts": 0, "wins": 0, "podiums": 0, "fastestLaps": 0, "dnfs": 0, "gridPoles": 0},
            )

        for race in races:
            for result in race.get("Results", []):
                person_key = self._map_jolpica_driver(result.get("Driver", {}), year)
                if not person_key:
                    continue
                item = bucket(person_key)
                position = to_int(result.get("position"))
                grid = to_int(result.get("grid"))
                status = normalize_text(result.get("status"))
                item["starts"] += 1
                if position == 1:
                    item["wins"] += 1
                if position is not None and 1 <= position <= 3:
                    item["podiums"] += 1
                if grid == 1:
                    item["gridPoles"] += 1
                fastest_lap = result.get("FastestLap") or {}
                if to_int(fastest_lap.get("rank")) == 1:
                    item["fastestLaps"] += 1
                if status not in {"finished"} and not re.match(r"^\+?\d+ laps?$", status):
                    item["dnfs"] += 1
        return metrics

    def _jolpica_qualifying_metrics(self, year: int) -> dict[str, int]:
        races = self._fetch_jolpica_races(f"{year}/qualifying.json")
        poles: dict[str, int] = {}
        for race in races:
            for result in race.get("QualifyingResults", []):
                if to_int(result.get("position")) != 1:
                    continue
                person_key = self._map_jolpica_driver(result.get("Driver", {}), year)
                if person_key:
                    poles[person_key] = poles.get(person_key, 0) + 1
        return poles

    def _map_jolpica_driver(self, driver: dict[str, Any], year: int) -> str | None:
        local_ids = {
            item.get("driverId")
            for item in read_json(DATA_SEEDS / "seasons" / str(year) / "driver_standings.json", [])
            if item.get("driverId")
        }
        by_code = {
            str(self.driver_by_id[driver_id].get("code")).upper(): self.person_key(driver_id)
            for driver_id in local_ids
            if driver_id in self.driver_by_id and self.driver_by_id[driver_id].get("code")
        }
        candidates = [
            driver.get("driverId"),
            f"{driver.get('givenName', '')} {driver.get('familyName', '')}",
            f"{driver.get('familyName', '')} {driver.get('givenName', '')}",
        ]
        by_name = {
            normalize_text(self.driver_by_id[driver_id].get("displayNameEn") or self.driver_by_id[driver_id].get("displayNameZh")): self.person_key(driver_id)
            for driver_id in local_ids
            if driver_id in self.driver_by_id
        }
        by_slug = {
            slugify(driver_id): self.person_key(driver_id)
            for driver_id in local_ids
            if driver_id
        }
        global_by_name = {
            normalize_text(item.get("displayNameEn") or item.get("displayNameZh")): self.person_key(item["id"])
            for item in self.drivers
        }
        global_by_slug = {slugify(item["id"]): self.person_key(item["id"]) for item in self.drivers}
        for candidate in candidates:
            normalized = normalize_text(candidate)
            slug = slugify(candidate)
            if normalized in by_name:
                return by_name[normalized]
            if slug in by_slug:
                return by_slug[slug]
            if normalized in global_by_name:
                return global_by_name[normalized]
            if slug in global_by_slug:
                return global_by_slug[slug]
        code = driver.get("code")
        if code and str(code).upper() in by_code:
            return by_code[str(code).upper()]
        if code:
            matches = [
                self.person_key(item["id"])
                for item in self.drivers
                if item.get("code") and str(item["code"]).upper() == str(code).upper()
            ]
            if len(set(matches)) == 1:
                return matches[0]
        return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Driver Detail whole-career archive.")
    parser.add_argument("--years", nargs="*", type=int, default=list(range(2001, 2027)))
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--fetch-supplemental", action="store_true", help="Fetch Jolpica for fastest laps and missing qualifying data.")
    parser.add_argument("--delay", type=float, default=0.1)
    args = parser.parse_args()

    archive = CareerBuilder(args.years, args.fetch_supplemental, args.delay).build()
    write_json(args.output, archive)
    print(json.dumps({
        "output": str(args.output.relative_to(ROOT)),
        "drivers": len(archive["drivers"]),
        "coverage": archive["coverage"],
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
