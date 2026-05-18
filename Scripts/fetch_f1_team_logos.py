#!/usr/bin/env python3
"""Fetch official 2026 Formula1.com team logos into PITLINE assets."""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
ASSET_CATALOG = ROOT / "PITLINE" / "Assets.xcassets"
PROFILE_ENRICHMENT = ROOT / "DataSeeds" / "catalog" / "profile_enrichment_2026.json"
MANIFEST = ROOT / "DataSeeds" / "catalog" / "team_logo_sources_2026.json"

TEAM_PAGES = {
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

LOGO_PATTERN = re.compile(
    r"https://media\.formula1\.com/image/upload/[^\"'<>\s]+?logo(?:white|light)\.(?:webp|png|svg)",
    re.IGNORECASE,
)

LOGO_TOKENS = {
    "alpine": "alpine",
    "aston-martin": "astonmartin",
    "audi": "audi",
    "cadillac": "cadillac",
    "ferrari": "ferrari",
    "haas": "haas",
    "mclaren": "mclaren",
    "mercedes": "mercedes",
    "racing-bulls": "racingbulls",
    "red-bull": "redbullracing",
    "williams": "williams",
}


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def fetch_text(url: str) -> str:
    request = Request(
        url,
        headers={
            "User-Agent": "PITLINE data seeding/1.0 (+local development)",
            "Accept": "text/html,application/xhtml+xml",
        },
    )
    for attempt in range(3):
        try:
            with urlopen(request, timeout=90) as response:
                return response.read().decode("utf-8", errors="replace")
        except Exception:
            if attempt == 2:
                raise
            time.sleep(1.2 * (attempt + 1))
    raise RuntimeError(f"Unable to fetch {url}")


def fetch_bytes(url: str) -> bytes:
    request = Request(
        url,
        headers={
            "User-Agent": "PITLINE data seeding/1.0 (+local development)",
            "Accept": "image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8",
        },
    )
    for attempt in range(3):
        try:
            with urlopen(request, timeout=90) as response:
                return response.read()
        except Exception:
            if attempt == 2:
                raise
            time.sleep(1.2 * (attempt + 1))
    raise RuntimeError(f"Unable to fetch {url}")


def find_logo_url(page_html: str, team_id: str) -> str:
    matches = sorted(set(LOGO_PATTERN.findall(page_html)))
    token = LOGO_TOKENS[team_id]
    team_matches = [match for match in matches if token in match.lower()]
    if not team_matches:
        raise RuntimeError(f"No Formula1.com logowhite asset found for {team_id}")
    return team_matches[0].replace("%2C", ",")


def resize_logo_url(url: str, height: int) -> str:
    return re.sub(r"c_fit,h_\d+", f"c_fit,h_{height}", url)


def color_logo_url(url: str) -> str:
    return re.sub(r"logo(?:white|light)(\.(?:webp|png|svg))", r"logo\1", url, flags=re.IGNORECASE)


def convert_to_png(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["sips", "-s", "format", "png", str(source), "--out", str(destination)],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
    )


def write_imageset(asset_name: str, png_bytes_source: Path) -> None:
    imageset = ASSET_CATALOG / f"{asset_name}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    image_file = imageset / f"{asset_name}.png"
    image_file.write_bytes(png_bytes_source.read_bytes())
    write_json(
        imageset / "Contents.json",
        {
            "images": [
                {
                    "filename": image_file.name,
                    "idiom": "universal",
                    "scale": "1x",
                },
                {
                    "idiom": "universal",
                    "scale": "2x",
                },
                {
                    "idiom": "universal",
                    "scale": "3x",
                },
            ],
            "info": {
                "author": "xcode",
                "version": 1,
            },
        },
    )


def update_profile_enrichment(entries: list[dict[str, str]], retrieved_at: str) -> None:
    enrichment = load_json(PROFILE_ENRICHMENT)
    enrichment["retrievedAt"] = retrieved_at
    enrichment.setdefault("sources", {})["f1TeamLogos"] = "https://www.formula1.com/en/teams"
    enrichment.setdefault("sourcePolicy", {})[
        "assets"
    ] = "Official Formula1.com team logo source URLs are stored in seeds/SQLite; downloaded logo artwork is bundled by asset name in Assets.xcassets."
    teams = enrichment.setdefault("teams", {})
    for entry in entries:
        team = teams.setdefault(entry["teamId"], {})
        team["profileUrl"] = entry["pageUrl"]
        team["logoUrl"] = entry["logoUrl"]
        team["logoAsset"] = entry["assetName"]
    write_json(PROFILE_ENRICHMENT, enrichment)


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch Formula1.com 2026 team logos.")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--height", type=int, default=512, help="Formula1.com media transform height to request.")
    args = parser.parse_args()

    retrieved_at = datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    entries: list[dict[str, str]] = []

    with tempfile.TemporaryDirectory() as temp_dir:
        temp = Path(temp_dir)
        for team_id, slug in TEAM_PAGES.items():
            page_url = f"https://www.formula1.com/en/teams/{slug}"
            logo_url = color_logo_url(resize_logo_url(find_logo_url(fetch_text(page_url), team_id), args.height))
            asset_name = f"team_{team_id}_logo"
            entry = {
                "teamId": team_id,
                "pageSlug": slug,
                "pageUrl": page_url,
                "logoUrl": logo_url,
                "assetName": asset_name,
                "retrievedAt": retrieved_at,
            }
            entries.append(entry)
            if args.dry_run:
                print(f"{team_id}: {logo_url}")
                continue

            source = temp / f"{asset_name}{Path(logo_url).suffix or '.webp'}"
            png = temp / f"{asset_name}.png"
            source.write_bytes(fetch_bytes(logo_url))
            convert_to_png(source, png)
            write_imageset(asset_name, png)
            print(f"{team_id}: {logo_url} -> {asset_name}")

    if not args.dry_run:
        update_profile_enrichment(entries, retrieved_at)
        write_json(
            MANIFEST,
            {
                "schemaVersion": 1,
                "retrievedAt": retrieved_at,
                "source": "https://www.formula1.com/en/teams",
                "teams": entries,
            },
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
