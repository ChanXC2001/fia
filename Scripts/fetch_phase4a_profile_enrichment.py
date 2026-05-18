#!/usr/bin/env python3
"""Fetch Phase 4A profile enrichment for PITLINE.

The script writes a standalone enrichment layer:

    DataSeeds/catalog/profile_enrichment_2026.json

It does not edit runtime resources directly. The archive builder merges this
file into the SQLite seed when present.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from html.parser import HTMLParser
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import DATA_SEEDS, fetch_html, read_json, write_json  # noqa: E402


YEAR = 2026
BASE_F1 = "https://www.formula1.com"
OUTPUT = DATA_SEEDS / "catalog" / "profile_enrichment_2026.json"


DRIVER_WIKI_TITLES = {
    "alexander-albon": "Alex Albon",
    "arvid-lindblad": "Arvid Lindblad",
    "carlos-sainz": "Carlos Sainz Jr.",
    "charles-leclerc": "Charles Leclerc",
    "esteban-ocon": "Esteban Ocon",
    "fernando-alonso": "Fernando Alonso",
    "franco-colapinto": "Franco Colapinto",
    "gabriel-bortoleto": "Gabriel Bortoleto",
    "george-russell": "George Russell (racing driver)",
    "isack-hadjar": "Isack Hadjar",
    "kimi-antonelli": "Andrea Kimi Antonelli",
    "lance-stroll": "Lance Stroll",
    "lando-norris": "Lando Norris",
    "lewis-hamilton": "Lewis Hamilton",
    "liam-lawson": "Liam Lawson",
    "max-verstappen": "Max Verstappen",
    "nico-hulkenberg": "Nico Hülkenberg",
    "oliver-bearman": "Oliver Bearman",
    "oscar-piastri": "Oscar Piastri",
    "pierre-gasly": "Pierre Gasly",
    "sergio-perez": "Sergio Pérez",
    "valtteri-bottas": "Valtteri Bottas",
}

TEAM_PROFILE_SLUGS = {
    "alpine": "alpine",
    "aston-martin": "aston-martin",
    "audi": "audi",
    "cadillac": "cadillac",
    "ferrari": "ferrari",
    "haas": "haas",
    "mclaren": "mclaren",
    "mercedes": "mercedes",
    "racing-bulls": "racing-bulls",
    "red-bull": "red-bull-racing",
    "williams": "williams",
}

TEAM_WIKI_TITLES = {
    "alpine": "Alpine F1 Team",
    "aston-martin": "Aston Martin in Formula One",
    "audi": "Audi in Formula One",
    "cadillac": "Cadillac Formula 1 Team",
    "ferrari": "Scuderia Ferrari",
    "haas": "Haas F1 Team",
    "mclaren": "McLaren",
    "mercedes": "Mercedes-Benz in Formula One",
    "racing-bulls": "Racing Bulls S.p.A.",
    "red-bull": "Red Bull Racing",
    "williams": "Williams Racing",
}

CIRCUIT_WIKI_TITLES = {
    "albert-park-grand-prix-circuit": "Albert Park Circuit",
    "aut-dromo-hermanos-rodr-guez": "Autódromo Hermanos Rodríguez",
    "aut-dromo-jos-carlos-pace": "Autódromo José Carlos Pace",
    "autodromo-nazionale-monza": "Autodromo Nazionale Monza",
    "baku-city-circuit": "Baku City Circuit",
    "circuit-de-barcelona-catalunya": "Circuit de Barcelona-Catalunya",
    "circuit-de-monaco": "Circuit de Monaco",
    "circuit-de-spa-francorchamps": "Circuit de Spa-Francorchamps",
    "circuit-gilles-villeneuve": "Circuit Gilles Villeneuve",
    "circuit-of-the-americas": "Circuit of the Americas",
    "circuit-zandvoort": "Circuit Zandvoort",
    "hungaroring": "Hungaroring",
    "las-vegas-strip-circuit": "Las Vegas Strip Circuit",
    "lusail-international-circuit": "Lusail International Circuit",
    "madring": "Madring",
    "marina-bay-street-circuit": "Marina Bay Street Circuit",
    "miami-international-autodrome": "Miami International Autodrome",
    "red-bull-ring": "Red Bull Ring",
    "shanghai-international-circuit": "Shanghai International Circuit",
    "silverstone-circuit": "Silverstone Circuit",
    "suzuka-circuit": "Suzuka Circuit",
    "yas-marina-circuit": "Yas Marina Circuit",
}

CIRCUIT_CORNER_FALLBACKS = {
    # Madring's official event site publishes "5.4 kilometers, 22 turns and 57 laps".
    "madring": 22,
}


class VisibleTextParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ignored_depth = 0
        self.parts: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag in {"script", "style", "svg"}:
            self.ignored_depth += 1

    def handle_endtag(self, tag: str) -> None:
        if tag in {"script", "style", "svg"} and self.ignored_depth:
            self.ignored_depth -= 1

    def handle_data(self, data: str) -> None:
        if not self.ignored_depth:
            text = re.sub(r"\s+", " ", data).strip()
            if text:
                self.parts.append(text)


def now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def fetch_json(url: str, attempts: int = 3) -> dict[str, Any]:
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": "PITLINE-SeedBuilder/0.1 (+local development)",
            "Accept": "application/json",
        },
    )
    last_error: Exception | None = None
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.loads(response.read().decode("utf-8", "ignore"))
        except (urllib.error.URLError, TimeoutError, ConnectionError, json.JSONDecodeError) as error:
            last_error = error
            if attempt < attempts:
                time.sleep(0.8 * attempt)
    raise RuntimeError(f"Failed to fetch {url} after {attempts} attempts: {last_error}")


def wikipedia_api(params: dict[str, str]) -> dict[str, Any]:
    query = urllib.parse.urlencode({"format": "json", **params})
    return fetch_json(f"https://en.wikipedia.org/w/api.php?{query}")


def wikipedia_page_url(title: str) -> str:
    return f"https://en.wikipedia.org/wiki/{urllib.parse.quote(title.replace(' ', '_'))}"


def resolve_wikipedia_page(title: str) -> tuple[str, str | None]:
    data = wikipedia_api({
        "action": "query",
        "prop": "pageprops",
        "redirects": "1",
        "titles": title,
    })
    pages = data.get("query", {}).get("pages", {})
    for page in pages.values():
        if "missing" in page:
            continue
        resolved = page.get("title", title)
        qid = page.get("pageprops", {}).get("wikibase_item")
        return resolved, qid
    return title, None


def fetch_wikitext(title: str) -> str:
    data = wikipedia_api({
        "action": "query",
        "prop": "revisions",
        "redirects": "1",
        "rvslots": "main",
        "rvprop": "content",
        "titles": title,
    })
    pages = data.get("query", {}).get("pages", {})
    for page in pages.values():
        revisions = page.get("revisions") or []
        if not revisions:
            return ""
        slots = revisions[0].get("slots", {})
        return slots.get("main", {}).get("*", "")
    return ""


def fetch_wikidata_entity(qid: str) -> dict[str, Any]:
    data = fetch_json(f"https://www.wikidata.org/wiki/Special:EntityData/{qid}.json")
    return data.get("entities", {}).get(qid, {})


def first_claim(entity: dict[str, Any], pid: str) -> Any:
    claims = entity.get("claims", {}).get(pid, [])
    if not claims:
        return None
    ranked = [claim for claim in claims if claim.get("rank") == "preferred"] or claims
    snak = ranked[0].get("mainsnak", {})
    data_value = snak.get("datavalue")
    return data_value.get("value") if data_value else None


def wikidata_label(qid: str, cache: dict[str, str]) -> str | None:
    if qid in cache:
        return cache[qid]
    entity = fetch_wikidata_entity(qid)
    labels = entity.get("labels", {})
    label = (labels.get("en") or labels.get("zh") or {}).get("value")
    if label:
        cache[qid] = label
    return label


def wikidata_time_to_date(value: Any) -> str | None:
    if not isinstance(value, dict):
        return None
    raw = value.get("time")
    if not raw:
        return None
    raw = raw.lstrip("+")
    return raw.split("T", 1)[0]


def clean_wikitext(value: str) -> str:
    value = re.sub(r"<ref[^>/]*/>", "", value)
    value = re.sub(r"<ref[^>]*>.*?</ref>", "", value, flags=re.DOTALL)
    value = re.sub(r"\{\{convert\|([^|}]+).*?\}\}", r"\1", value)
    value = re.sub(r"\{\{[^{}]*\}\}", "", value)
    value = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]+)\]\]", r"\1", value)
    value = re.sub(r"'''?", "", value)
    value = value.replace("&nbsp;", " ")
    return re.sub(r"\s+", " ", value).strip()


def infobox_number(wikitext: str, keys: list[str]) -> int | None:
    for key in keys:
        match = re.search(rf"^\s*\|\s*{re.escape(key)}\s*=\s*(.+)$", wikitext, flags=re.MULTILINE)
        if not match:
            continue
        cleaned = clean_wikitext(match.group(1))
        number = re.search(r"\d+", cleaned.replace(",", ""))
        if number:
            return int(number.group(0))
    return None


def f1_profile_chunks(url: str) -> list[str]:
    parser = VisibleTextParser()
    parser.feed(fetch_html(url))
    return parser.parts


def label_value(chunks: list[str], label: str) -> str | None:
    normalized = label.lower()
    for index, chunk in enumerate(chunks):
        if chunk.lower() != normalized:
            continue
        for value in chunks[index + 1: index + 5]:
            if value and value.lower() != normalized and not value.startswith("*"):
                return value
    return None


def integer_text(value: str | None) -> int | None:
    if not value:
        return None
    match = re.search(r"\d{4}", value)
    return int(match.group(0)) if match else None


def enrich_drivers(driver_ids: set[str], fetch_failures: list[dict[str, str]]) -> dict[str, Any]:
    label_cache: dict[str, str] = {}
    drivers: dict[str, Any] = {}
    for driver_id in sorted(driver_ids):
        title = DRIVER_WIKI_TITLES.get(driver_id, driver_id.replace("-", " ").title())
        profile_url = f"{BASE_F1}/en/drivers/{driver_id}"
        driver: dict[str, Any] = {
            "profileUrl": profile_url,
            "headshotAsset": f"driver_{driver_id}_portrait",
            "wikipediaUrl": wikipedia_page_url(title),
        }
        try:
            resolved_title, qid = resolve_wikipedia_page(title)
            driver["wikipediaUrl"] = wikipedia_page_url(resolved_title)
            if qid:
                entity = fetch_wikidata_entity(qid)
                date_of_birth = wikidata_time_to_date(first_claim(entity, "P569"))
                if date_of_birth:
                    driver["dateOfBirth"] = date_of_birth
                birth_place = first_claim(entity, "P19")
                if isinstance(birth_place, dict) and birth_place.get("numeric-id"):
                    label = wikidata_label(f"Q{birth_place['numeric-id']}", label_cache)
                    if label:
                        driver["birthPlace"] = label
        except Exception as error:  # noqa: BLE001 - keep enrichment best-effort.
            fetch_failures.append({"kind": "driver", "id": driver_id, "error": str(error)})
        drivers[driver_id] = driver
    return drivers


def enrich_teams(team_ids: set[str], fetch_failures: list[dict[str, str]]) -> dict[str, Any]:
    teams: dict[str, Any] = {}
    labels = {
        "Full Team Name": "fullName",
        "Base": "baseLocation",
        "Team Chief": "teamPrincipal",
        "Technical Chief": "technicalChief",
        "Chassis": "chassisName",
        "Power Unit": "engineName",
    }
    for team_id in sorted(team_ids):
        slug = TEAM_PROFILE_SLUGS.get(team_id, team_id)
        official_url = f"{BASE_F1}/en/teams/{slug}"
        wiki_title = TEAM_WIKI_TITLES.get(team_id, team_id.replace("-", " ").title())
        team: dict[str, Any] = {
            "profileUrl": official_url,
            "logoAsset": f"team_{team_id}_logo",
            "wikipediaUrl": wikipedia_page_url(wiki_title),
            "seasonIdentity": {},
        }
        try:
            chunks = f1_profile_chunks(official_url)
            for label, key in labels.items():
                value = label_value(chunks, label)
                if not value:
                    continue
                if key in {"teamPrincipal", "technicalChief", "chassisName", "engineName"}:
                    team["seasonIdentity"][key] = value
                else:
                    team[key] = value
            first_entry = integer_text(label_value(chunks, "First Team Entry"))
            if first_entry is not None:
                team["seasonIdentity"]["firstTeamEntry"] = first_entry
        except Exception as error:  # noqa: BLE001
            fetch_failures.append({"kind": "team", "id": team_id, "error": str(error)})
        try:
            resolved_title, _ = resolve_wikipedia_page(wiki_title)
            team["wikipediaUrl"] = wikipedia_page_url(resolved_title)
        except Exception as error:  # noqa: BLE001
            fetch_failures.append({"kind": "team-wiki", "id": team_id, "error": str(error)})
        teams[team_id] = team
    return teams


def enrich_circuits(circuit_ids: set[str], fetch_failures: list[dict[str, str]]) -> dict[str, Any]:
    circuits: dict[str, Any] = {}
    for circuit_id in sorted(circuit_ids):
        title = CIRCUIT_WIKI_TITLES.get(circuit_id, circuit_id.replace("-", " ").title())
        circuit: dict[str, Any] = {
            "trackMapAsset": f"circuit_{circuit_id}_map",
            "wikipediaUrl": wikipedia_page_url(title),
        }
        try:
            resolved_title, qid = resolve_wikipedia_page(title)
            circuit["wikipediaUrl"] = wikipedia_page_url(resolved_title)
            if qid:
                entity = fetch_wikidata_entity(qid)
                coordinate = first_claim(entity, "P625")
                if isinstance(coordinate, dict):
                    circuit["latitude"] = coordinate.get("latitude")
                    circuit["longitude"] = coordinate.get("longitude")
            turns = infobox_number(fetch_wikitext(resolved_title), ["turns", "corners"])
            if turns is not None:
                circuit["corners"] = turns
        except Exception as error:  # noqa: BLE001
            if circuit_id in CIRCUIT_CORNER_FALLBACKS:
                circuit["corners"] = CIRCUIT_CORNER_FALLBACKS[circuit_id]
            else:
                fetch_failures.append({"kind": "circuit", "id": circuit_id, "error": str(error)})
        circuits[circuit_id] = circuit
    return circuits


def current_ids() -> tuple[set[str], set[str], set[str]]:
    season_dir = DATA_SEEDS / "seasons" / str(YEAR)
    driver_ids = {item["driverId"] for item in read_json(season_dir / "driver_standings.json", [])}
    team_ids = {item["teamId"] for item in read_json(season_dir / "constructor_standings.json", [])}
    circuit_ids = {item["circuitId"] for item in read_json(season_dir / "races.json", [])}
    return driver_ids, team_ids, circuit_ids


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch PITLINE Phase 4A driver/team/circuit profile enrichment.")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--skip-network", action="store_true", help="Write only asset/source placeholders without fetching remote facts.")
    args = parser.parse_args()

    retrieved_at = now_iso()
    driver_ids, team_ids, circuit_ids = current_ids()
    failures: list[dict[str, str]] = []

    if args.skip_network:
        drivers = {
            driver_id: {
                "profileUrl": f"{BASE_F1}/en/drivers/{driver_id}",
                "headshotAsset": f"driver_{driver_id}_portrait",
                "wikipediaUrl": wikipedia_page_url(DRIVER_WIKI_TITLES.get(driver_id, driver_id.replace("-", " ").title())),
            }
            for driver_id in sorted(driver_ids)
        }
        teams = {
            team_id: {
                "profileUrl": f"{BASE_F1}/en/teams/{TEAM_PROFILE_SLUGS.get(team_id, team_id)}",
                "logoAsset": f"team_{team_id}_logo",
                "wikipediaUrl": wikipedia_page_url(TEAM_WIKI_TITLES.get(team_id, team_id.replace("-", " ").title())),
                "seasonIdentity": {},
            }
            for team_id in sorted(team_ids)
        }
        circuits = {
            circuit_id: {
                "trackMapAsset": f"circuit_{circuit_id}_map",
                "wikipediaUrl": wikipedia_page_url(CIRCUIT_WIKI_TITLES.get(circuit_id, circuit_id.replace("-", " ").title())),
            }
            for circuit_id in sorted(circuit_ids)
        }
    else:
        drivers = enrich_drivers(driver_ids, failures)
        teams = enrich_teams(team_ids, failures)
        circuits = enrich_circuits(circuit_ids, failures)

    output = {
        "schemaVersion": 1,
        "year": YEAR,
        "retrievedAt": retrieved_at,
        "sourcePolicy": {
            "officialF1": "Use Formula1.com for current-season driver/team line-up and team profile fields.",
            "wikipedia": "Use Wikipedia/Wikidata for biographical facts and circuit geolocation/corner counts.",
            "assets": "Original PITLINE artwork is referenced by local asset names only; images are not downloaded or stored in SQLite.",
        },
        "sources": {
            "f1Teams": f"{BASE_F1}/en/teams",
            "f1Drivers": f"{BASE_F1}/en/drivers",
            "madringOfficial": "https://www.madring.com/en",
        },
        "assetNaming": {
            "driverPortrait": "driver_<driver-id>_portrait",
            "teamLogo": "team_<team-id>_logo",
            "circuitMap": "circuit_<circuit-id>_map",
        },
        "drivers": drivers,
        "teams": teams,
        "circuits": circuits,
        "fetchFailures": failures,
    }
    write_json(args.output, output)
    print(f"Profile enrichment written: {args.output}")
    print(json.dumps({
        "drivers": len(drivers),
        "teams": len(teams),
        "circuits": len(circuits),
        "fetchFailures": len(failures),
    }, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
