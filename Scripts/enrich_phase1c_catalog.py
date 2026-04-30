#!/usr/bin/env python3
"""Phase 1C catalog enrichment for PITLINE DataSeeds.

Adds local Chinese display names, country metadata, stable aliases, team colors,
and Formula1.com official circuit facts where available.
"""

from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import re
import sys
import time
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import DATA_SEEDS, fetch_html, read_json, source_record, write_json  # noqa: E402


DRIVER_ALIASES = {
    "guanyu-zhou": "zhou-guanyu",
    "kimi-r-ikk-nen": "kimi-raikkonen",
}

DRIVER_ZH = {
    "alexander-albon": "亚历山大·阿尔本",
    "antonio-giovinazzi": "安东尼奥·吉奥维纳兹",
    "arvid-lindblad": "阿尔维德·林德布拉德",
    "carlos-sainz": "卡洛斯·塞恩斯",
    "charles-leclerc": "夏尔·勒克莱尔",
    "daniel-ricciardo": "丹尼尔·里卡多",
    "daniil-kvyat": "丹尼尔·科维亚特",
    "esteban-ocon": "埃斯特班·奥康",
    "fernando-alonso": "费尔南多·阿隆索",
    "franco-colapinto": "弗朗科·科拉平托",
    "gabriel-bortoleto": "加布里埃尔·博托莱托",
    "george-russell": "乔治·拉塞尔",
    "isack-hadjar": "伊萨克·哈贾尔",
    "jack-aitken": "杰克·艾特肯",
    "jack-doohan": "杰克·杜汉",
    "kevin-magnussen": "凯文·马格努森",
    "kimi-antonelli": "基米·安东内利",
    "kimi-raikkonen": "基米·莱科宁",
    "lance-stroll": "兰斯·斯特罗尔",
    "lando-norris": "兰多·诺里斯",
    "lewis-hamilton": "刘易斯·汉密尔顿",
    "liam-lawson": "利亚姆·劳森",
    "logan-sargeant": "洛根·萨金特",
    "max-verstappen": "马克斯·维斯塔潘",
    "mick-schumacher": "米克·舒马赫",
    "nicholas-latifi": "尼古拉斯·拉提菲",
    "nico-hulkenberg": "尼科·霍肯伯格",
    "nikita-mazepin": "尼基塔·马泽平",
    "nyck-de-vries": "尼克·德弗里斯",
    "oliver-bearman": "奥利弗·贝尔曼",
    "oscar-piastri": "奥斯卡·皮亚斯特里",
    "pierre-gasly": "皮埃尔·加斯利",
    "pietro-fittipaldi": "彼得罗·菲蒂帕尔迪",
    "robert-kubica": "罗伯特·库比卡",
    "romain-grosjean": "罗曼·格罗斯让",
    "sebastian-vettel": "塞巴斯蒂安·维特尔",
    "sergio-perez": "塞尔吉奥·佩雷兹",
    "valtteri-bottas": "瓦尔特里·博塔斯",
    "yuki-tsunoda": "角田裕毅",
    "zhou-guanyu": "周冠宇",
}

TEAM_META = {
    "alfa-romeo": ("阿尔法·罗密欧", "Alfa Romeo", "ALF", "瑞士", "CH", "#900000", "#f4d03f"),
    "alphatauri": ("阿尔法托利", "AlphaTauri", "AT", "意大利", "IT", "#2b4562", "#ffffff"),
    "alpine": ("阿尔派", "Alpine", "ALP", "法国", "FR", "#2293d1", "#ff87bc"),
    "aston-martin": ("阿斯顿·马丁", "Aston Martin", "AMR", "英国", "GB", "#006f62", "#cedc00"),
    "audi": ("奥迪", "Audi", "AUD", "德国", "DE", "#52e252", "#c9ffc9"),
    "cadillac": ("凯迪拉克", "Cadillac", "CAD", "美国", "US", "#111827", "#d1d5db"),
    "ferrari": ("法拉利", "Ferrari", "FER", "意大利", "IT", "#e80020", "#ffc0c5"),
    "haas": ("哈斯", "Haas", "HAA", "美国", "US", "#b6babd", "#ffffff"),
    "mclaren": ("迈凯伦", "McLaren", "MCL", "英国", "GB", "#ff8000", "#ffd0a3"),
    "mercedes": ("梅赛德斯", "Mercedes", "MER", "德国", "DE", "#00a19c", "#baf7f0"),
    "racing-bulls": ("Racing Bulls", "Racing Bulls", "RB", "意大利", "IT", "#1634cb", "#d4defd"),
    "racing-point": ("赛点", "Racing Point", "RPF", "英国", "GB", "#f596c8", "#ffffff"),
    "rb": ("RB", "RB", "RB", "意大利", "IT", "#1634cb", "#d4defd"),
    "red-bull": ("红牛车队", "Red Bull Racing", "RBR", "奥地利", "AT", "#1e41ff", "#fcd700"),
    "renault": ("雷诺", "Renault", "REN", "法国", "FR", "#fff500", "#111111"),
    "sauber": ("索伯", "Sauber", "SAU", "瑞士", "CH", "#52e252", "#111111"),
    "williams": ("威廉姆斯", "Williams", "WIL", "英国", "GB", "#00a3e0", "#b7e8ff"),
}

CIRCUIT_META = {
    "albert-park-grand-prix-circuit": ("阿尔伯特公园赛道", "澳大利亚", "AU"),
    "aut-dromo-hermanos-rodr-guez": ("罗德里格斯兄弟赛道", "墨西哥", "MX"),
    "aut-dromo-internacional-do-algarve": ("阿尔加维国际赛道", "葡萄牙", "PT"),
    "aut-dromo-jos-carlos-pace": ("若泽·卡洛斯·帕塞赛道", "巴西", "BR"),
    "autodromo-internazionale-enzo-e-dino-ferrari": ("恩佐与迪诺·法拉利赛道", "意大利", "IT"),
    "autodromo-nazionale-monza": ("蒙扎国家赛车场", "意大利", "IT"),
    "bahrain-international-circuit": ("巴林国际赛道", "巴林", "BH"),
    "bahrain-international-circuit-outer-track": ("巴林国际赛道外圈", "巴林", "BH"),
    "baku-city-circuit": ("巴库城市赛道", "阿塞拜疆", "AZ"),
    "circuit-de-barcelona-catalunya": ("巴塞罗那-加泰罗尼亚赛道", "西班牙", "ES"),
    "circuit-de-monaco": ("摩纳哥赛道", "摩纳哥", "MC"),
    "circuit-de-spa-francorchamps": ("斯帕-弗朗科尔尚赛道", "比利时", "BE"),
    "circuit-gilles-villeneuve": ("吉尔·维伦纽夫赛道", "加拿大", "CA"),
    "circuit-of-the-americas": ("美洲赛道", "美国", "US"),
    "circuit-paul-ricard": ("保罗·里卡尔赛道", "法国", "FR"),
    "circuit-zandvoort": ("赞德沃特赛道", "荷兰", "NL"),
    "hungaroring": ("亨格罗宁赛道", "匈牙利", "HU"),
    "intercity-istanbul-park": ("伊斯坦布尔公园赛道", "土耳其", "TR"),
    "jeddah-corniche-circuit": ("吉达滨海赛道", "沙特阿拉伯", "SA"),
    "las-vegas-strip-circuit": ("拉斯维加斯大道赛道", "美国", "US"),
    "lusail-international-circuit": ("卢赛尔国际赛道", "卡塔尔", "QA"),
    "marina-bay-street-circuit": ("滨海湾街道赛道", "新加坡", "SG"),
    "madring": ("Madring 马德里赛道", "西班牙", "ES"),
    "miami-international-autodrome": ("迈阿密国际赛道", "美国", "US"),
    "mugello": ("穆杰罗赛道", "意大利", "IT"),
    "n-rburgring": ("纽博格林赛道", "德国", "DE"),
    "red-bull-ring": ("红牛环", "奥地利", "AT"),
    "shanghai-international-circuit": ("上海国际赛车场", "中国", "CN"),
    "silverstone-circuit": ("银石赛道", "英国", "GB"),
    "sochi-autodrom": ("索契赛车场", "俄罗斯", "RU"),
    "suzuka-circuit": ("铃鹿赛道", "日本", "JP"),
    "yas-marina-circuit": ("亚斯码头赛道", "阿拉伯联合酋长国", "AE"),
}

GRAND_PRIX_ZH = {
    "70th Anniversary": "70 周年",
    "Abu Dhabi": "阿布扎比",
    "Australia": "澳大利亚",
    "Austria": "奥地利",
    "Azerbaijan": "阿塞拜疆",
    "Bahrain": "巴林",
    "Belgium": "比利时",
    "Barcelona-Catalunya": "巴塞罗那-加泰罗尼亚",
    "Brazil": "巴西",
    "Canada": "加拿大",
    "China": "中国",
    "Eifel": "艾费尔",
    "Emilia-Romagna": "艾米利亚-罗马涅",
    "France": "法国",
    "Great Britain": "英国",
    "Hungary": "匈牙利",
    "Italy": "意大利",
    "Japan": "日本",
    "Las Vegas": "拉斯维加斯",
    "Mexico": "墨西哥",
    "Miami": "迈阿密",
    "Monaco": "摩纳哥",
    "Netherlands": "荷兰",
    "Portugal": "葡萄牙",
    "Qatar": "卡塔尔",
    "Russia": "俄罗斯",
    "Sakhir": "萨基尔",
    "Saudi Arabia": "沙特阿拉伯",
    "Singapore": "新加坡",
    "Spain": "西班牙",
    "Styria": "施蒂利亚",
    "Turkey": "土耳其",
    "Tuscany": "托斯卡纳",
    "United States": "美国",
}

RACING_SLUG_ALIASES = {
    "abu-dhabi": ["united-arab-emirates", "United_Arab_Emirates"],
    "eifel": ["germany", "Germany"],
}


def replace_ids(value: Any, aliases: dict[str, str]) -> Any:
    if isinstance(value, dict):
        return {key: replace_ids(aliases.get(item, item) if key.endswith("Id") or key == "id" else item, aliases) for key, item in value.items()}
    if isinstance(value, list):
        return [replace_ids(item, aliases) for item in value]
    if isinstance(value, str):
        return aliases.get(value, value)
    return value


def merge_by_id(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    merged: dict[str, dict[str, Any]] = {}
    for item in items:
        current = merged.get(item["id"], {})
        merged[item["id"]] = {**current, **item}
    return sorted(merged.values(), key=lambda item: item["id"])


def load_catalog(name: str) -> list[dict[str, Any]]:
    return read_json(DATA_SEEDS / "catalog" / name, [])


def save_catalog(name: str, items: list[dict[str, Any]]) -> None:
    write_json(DATA_SEEDS / "catalog" / name, sorted(items, key=lambda item: item["id"]))


def normalize_seed_ids() -> None:
    for path in [DATA_SEEDS / "catalog" / "drivers.json"]:
        items = replace_ids(read_json(path, []), DRIVER_ALIASES)
        write_json(path, merge_by_id(items))

    for season_dir in sorted((DATA_SEEDS / "seasons").glob("[0-9][0-9][0-9][0-9]")):
        for filename in [
            "driver_standings.json",
            "driver_team_seasons.json",
            "race_results.json",
            "qualifying_results.json",
            "sprint_results.json",
        ]:
            path = season_dir / filename
            if path.exists():
                value = replace_ids(read_json(path, []), DRIVER_ALIASES)
                write_json(path, merge_by_id(value))


def apply_localizations() -> None:
    drivers = []
    for item in load_catalog("drivers.json"):
        item = dict(item)
        zh = DRIVER_ZH.get(item["id"])
        if zh:
            item["displayNameZh"] = zh
        drivers.append(item)
    save_catalog("drivers.json", drivers)

    teams = []
    for item in load_catalog("teams.json"):
        item = dict(item)
        if item["id"] in TEAM_META:
            zh, en, code, country, country_code, color, accent = TEAM_META[item["id"]]
            item.update(
                {
                    "displayNameZh": zh,
                    "displayNameEn": en,
                    "shortName": en,
                    "code": code,
                    "country": country,
                    "countryCode": country_code,
                    "primaryColor": color,
                    "accentColor": accent,
                }
            )
        teams.append(item)
    save_catalog("teams.json", teams)

    circuits = []
    for item in load_catalog("circuits.json"):
        item = dict(item)
        if item["id"] in CIRCUIT_META:
            zh, country, country_code = CIRCUIT_META[item["id"]]
            item["displayNameZh"] = zh
            item["country"] = country
            item["countryCode"] = country_code
        circuits.append(item)
    save_catalog("circuits.json", circuits)

    for season_dir in sorted((DATA_SEEDS / "seasons").glob("[0-9][0-9][0-9][0-9]")):
        races = []
        for race in read_json(season_dir / "races.json", []):
            race = dict(race)
            event_name = race.get("officialEventName") or race.get("grandPrixNameEn", "").replace(" Grand Prix", "")
            zh = GRAND_PRIX_ZH.get(event_name)
            if zh:
                race["grandPrixNameZh"] = f"{zh}大奖赛"
            circuit_meta = CIRCUIT_META.get(race.get("circuitId"))
            if circuit_meta:
                race["countryCode"] = circuit_meta[2]
            races.append(race)
        write_json(season_dir / "races.json", races)


def clean_text(value: str | None) -> str:
    value = re.sub(r"<[^>]+>", "", value or "")
    return re.sub(r"\s+", " ", html.unescape(value)).strip()


def parse_float_km(value: str | None) -> float | None:
    if not value:
        return None
    match = re.search(r"([0-9]+(?:\.[0-9]+)?)\s*km", value, re.IGNORECASE)
    return float(match.group(1)) if match else None


def parse_int(value: str | None) -> int | None:
    if not value:
        return None
    match = re.search(r"\d+", value)
    return int(match.group(0)) if match else None


def racing_urls(year: int, slug: str) -> list[str]:
    candidates = [slug, *RACING_SLUG_ALIASES.get(slug, [])]
    urls: list[str] = []

    def append(url: str) -> None:
        if url not in urls:
            urls.append(url)

    for candidate in candidates:
        compact = "".join(part.capitalize() for part in candidate.split("-"))
        title = "-".join(part.capitalize() for part in candidate.split("-"))
        append(f"https://www.formula1.com/en/racing/{year}/{candidate}")
        append(f"https://www.formula1.com/en/racing/{year}/{candidate}.html")
        append(f"https://www.formula1.com/en/racing/{year}/{title}.html")
        append(f"https://www.formula1.com/en/racing/{year}/{compact}.html")
    return urls


def parse_facts(html_text: str) -> dict[str, Any]:
    facts: dict[str, Any] = {}
    for match in re.finditer(
        r"<dt[^>]*>(.*?)</dt>\s*<dd[^>]*>(.*?)</dd>(?:\s*<span[^>]*>(.*?)</span>)?",
        html_text,
        flags=re.DOTALL,
    ):
        label = clean_text(match.group(1))
        value = clean_text(match.group(2))
        extra = clean_text(match.group(3))
        if label == "Circuit Length":
            facts["lengthKm"] = parse_float_km(value)
        elif label == "First Grand Prix":
            facts["firstGrandPrixYear"] = parse_int(value)
        elif label == "Number of Laps":
            facts["raceLaps"] = parse_int(value)
        elif label == "Fastest lap time":
            facts["lapRecord"] = f"{value} · {extra}" if extra else value
        elif label == "Race Distance":
            facts["raceDistanceKm"] = parse_float_km(value)
    return {key: value for key, value in facts.items() if value is not None}


def fetch_circuit_facts(delay: float) -> list[dict[str, Any]]:
    circuit_to_candidate: dict[str, tuple[int, str, str]] = {}
    for season_dir in sorted((DATA_SEEDS / "seasons").glob("[0-9][0-9][0-9][0-9]")):
        for race in read_json(season_dir / "races.json", []):
            year = int(race["year"])
            slug = race["id"].split("-", 1)[1]
            circuit_to_candidate[race["circuitId"]] = (year, slug, race["id"])

    fact_records: list[dict[str, Any]] = []
    circuits = {item["id"]: item for item in load_catalog("circuits.json")}
    source_records = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")

    for circuit_id, (year, slug, race_id) in sorted(circuit_to_candidate.items()):
        fetched_url = None
        html_text = None
        for url in racing_urls(year, slug):
            try:
                html_text = fetch_html(url, attempts=2)
                fetched_url = url
                break
            except Exception:
                continue
        if not html_text or not fetched_url:
            print(f"circuit facts skipped: {circuit_id}", flush=True)
            continue

        facts = parse_facts(html_text)
        if facts:
            circuit = dict(circuits.get(circuit_id, {"id": circuit_id}))
            circuit.update(facts)
            circuit["sourceId"] = f"f1-official-circuit-facts-{circuit_id}"
            circuits[circuit_id] = circuit
            fact_records.append({"circuitId": circuit_id, "raceId": race_id, "url": fetched_url, **facts})
            source_records.append(
                source_record(
                    f"f1-official-circuit-facts-{circuit_id}",
                    f"Formula1.com circuit facts for {circuit.get('displayNameEn', circuit_id)}",
                    fetched_url,
                    retrieved_at,
                    "Official Formula1.com racing page facts parsed into PITLINE circuit catalog.",
                )
            )
            print(f"circuit facts: {circuit_id} <- {fetched_url}", flush=True)
        time.sleep(delay)

    save_catalog("circuits.json", list(circuits.values()))
    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id(source_records))
    write_json(DATA_SEEDS / "catalog" / "circuit_facts_official.json", fact_records)
    return fact_records


def write_localization_catalogs() -> None:
    write_json(
        DATA_SEEDS / "catalog" / "entity_localizations_zh.json",
        {
            "driverAliases": DRIVER_ALIASES,
            "drivers": DRIVER_ZH,
            "teams": {
                key: {
                    "displayNameZh": value[0],
                    "displayNameEn": value[1],
                    "code": value[2],
                    "country": value[3],
                    "countryCode": value[4],
                    "primaryColor": value[5],
                    "accentColor": value[6],
                }
                for key, value in TEAM_META.items()
            },
            "circuits": {
                key: {
                    "displayNameZh": value[0],
                    "country": value[1],
                    "countryCode": value[2],
                }
                for key, value in CIRCUIT_META.items()
            },
            "grandPrix": GRAND_PRIX_ZH,
        },
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Apply PITLINE Phase 1C catalog enrichment.")
    parser.add_argument("--fetch-circuit-facts", action="store_true", help="Fetch Formula1.com racing pages for circuit technical facts.")
    parser.add_argument("--delay", type=float, default=0.2)
    args = parser.parse_args()

    normalize_seed_ids()
    apply_localizations()
    write_localization_catalogs()
    fact_count = len(fetch_circuit_facts(args.delay)) if args.fetch_circuit_facts else 0

    manifest = {
        "updatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "driverAliasesApplied": DRIVER_ALIASES,
        "driverLocalizations": len(DRIVER_ZH),
        "teamLocalizations": len(TEAM_META),
        "circuitLocalizations": len(CIRCUIT_META),
        "grandPrixLocalizations": len(GRAND_PRIX_ZH),
        "officialCircuitFactsFetched": fact_count,
    }
    write_json(DATA_SEEDS / "phase1c_manifest.json", manifest)
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
