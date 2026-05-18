#!/usr/bin/env python3
"""Fetch official Formula1.com driver portraits into PITLINE local assets.

These assets are intended for local product validation only. They are wired
through the existing headshotAsset/headshotUrl fields so original artwork can
replace them later without changing SwiftUI call sites.
"""

from __future__ import annotations

import argparse
import html
import json
import re
import sqlite3
import subprocess
import tempfile
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit


ROOT = Path(__file__).resolve().parents[1]
ASSET_CATALOG = ROOT / "PITLINE" / "Assets.xcassets"
PROFILE_ENRICHMENT = ROOT / "DataSeeds" / "catalog" / "profile_enrichment_2026.json"
MANIFEST = ROOT / "DataSeeds" / "catalog" / "driver_portrait_sources_2026.json"
APP_SNAPSHOT = ROOT / "PITLINE" / "Resources" / "PitlineSnapshot.2026.json"
BUILD_SNAPSHOT = ROOT / "DataSeeds" / "build" / "PitlineSnapshot.2026.json"
APP_ARCHIVE = ROOT / "PITLINE" / "Resources" / "PitlineArchive.sqlite"
SEED_ARCHIVE = ROOT / "DataSeeds" / "build" / "PitlineArchive.seed.sqlite"

USER_AGENT = "PITLINE data seeding/1.0 (+local development)"
DRIVERS_SOURCE = "https://www.formula1.com/en/drivers"
MEDIA_RESOLVE = "media.formula1.com:443:151.101.2.92"

PORTRAIT_PATTERN = re.compile(
    r"https://media\.formula1\.com/image/upload/[^\"'<>\\\s]+?common/f1/2026/[^\"'<>\\\s]+?right\.(?:webp|jpg|jpeg|png)",
    re.IGNORECASE,
)


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def write_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def run_curl(args: list[str], *, text: bool = False) -> str | bytes:
    command = [
        "curl",
        "--fail",
        "--location",
        "--silent",
        "--show-error",
        "--retry",
        "3",
        "--retry-delay",
        "1",
        "--connect-timeout",
        "20",
        "--max-time",
        "120",
        "--user-agent",
        USER_AGENT,
        *args,
    ]
    result = subprocess.run(command, check=True, capture_output=True, text=text)
    return result.stdout


def fetch_text(url: str) -> str:
    for attempt in range(3):
        try:
            return run_curl(
                ["--header", "Accept: text/html,application/xhtml+xml", url],
                text=True,
            )
        except subprocess.CalledProcessError:
            if attempt == 2:
                raise
            time.sleep(1.2 * (attempt + 1))
    raise RuntimeError(f"Unable to fetch {url}")


def download_file(url: str, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(3):
        try:
            subprocess.run(
                [
                    "curl",
                    "--fail",
                    "--location",
                    "--silent",
                    "--show-error",
                    "--retry",
                    "3",
                    "--retry-delay",
                    "1",
                    "--connect-timeout",
                    "20",
                    "--max-time",
                    "120",
                    "--user-agent",
                    USER_AGENT,
                    "--resolve",
                    MEDIA_RESOLVE,
                    "--header",
                    "Accept: image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
                    "--output",
                    str(destination),
                    url,
                ],
                check=True,
                stderr=subprocess.PIPE,
                text=True,
            )
            return
        except subprocess.CalledProcessError:
            if attempt == 2:
                raise
            time.sleep(1.2 * (attempt + 1))
    raise RuntimeError(f"Unable to download {url}")


def normalize_html(value: str) -> str:
    normalized = html.unescape(value)
    normalized = normalized.replace("\\u002F", "/")
    normalized = normalized.replace("\\/", "/")
    normalized = normalized.replace("\\u0026", "&")
    return normalized


def find_portrait_url(page_html: str, driver_id: str) -> str:
    normalized = normalize_html(page_html)
    matches = sorted(set(PORTRAIT_PATTERN.findall(normalized)))
    if not matches:
        raise RuntimeError(f"No Formula1.com portrait asset found for {driver_id}")

    def score(url: str) -> tuple[int, int, int, int]:
        lower = url.lower()
        return (
            1 if lower.endswith(".webp") else 0,
            1 if "w_720" in lower else 0,
            1 if "c_fill" in lower else 0,
            len(url),
        )

    return max(matches, key=score).replace("%2C", ",")


def square_portrait_url(url: str, size: int) -> str:
    transform = f"c_fill%2Cw_{size}%2Ch_{size}%2Cg_face"
    if "/q_auto/" in url:
        return re.sub(r"/image/upload/[^/]+/q_auto/", f"/image/upload/{transform}/q_auto/", url, count=1)
    return url.replace("/image/upload/", f"/image/upload/{transform}/", 1)


def convert_to_png(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["sips", "-s", "format", "png", str(source), "--out", str(destination)],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True,
    )


def write_imageset(asset_name: str, png_source: Path) -> None:
    imageset = ASSET_CATALOG / f"{asset_name}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    image_file = imageset / f"{asset_name}.png"
    image_file.write_bytes(png_source.read_bytes())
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
    enrichment.setdefault("sources", {})["f1DriverPortraits"] = DRIVERS_SOURCE
    enrichment.setdefault("sourcePolicy", {})[
        "assets"
    ] = (
        "Official Formula1.com driver portrait source URLs are stored for local testing; "
        "downloaded portrait artwork is bundled by asset name in Assets.xcassets and should "
        "be replaced by original PITLINE artwork before production release."
    )
    drivers = enrichment.setdefault("drivers", {})
    for entry in entries:
        driver = drivers.setdefault(entry["driverId"], {})
        driver["profileUrl"] = entry["profileUrl"]
        driver["headshotUrl"] = entry["portraitUrl"]
        driver["headshotAsset"] = entry["assetName"]
    write_json(PROFILE_ENRICHMENT, enrichment)


def update_snapshot(path: Path, entries_by_driver: dict[str, dict[str, str]]) -> None:
    if not path.exists():
        return
    snapshot = load_json(path)
    for driver in snapshot.get("drivers", []):
        entry = entries_by_driver.get(driver.get("id"))
        if entry:
            driver["headshotUrl"] = entry["portraitUrl"]
            driver["headshotAsset"] = entry["assetName"]
    write_json(path, snapshot)


def update_sqlite(path: Path, entries_by_driver: dict[str, dict[str, str]]) -> None:
    if not path.exists():
        return
    connection = sqlite3.connect(path)
    try:
        connection.executemany(
            "UPDATE drivers SET headshot_url = ?, headshot_asset = ? WHERE id = ?",
            [
                (entry["portraitUrl"], entry["assetName"], driver_id)
                for driver_id, entry in sorted(entries_by_driver.items())
            ],
        )
        connection.commit()
    finally:
        connection.close()


def source_suffix(url: str) -> str:
    suffix = Path(urlsplit(url).path).suffix
    return suffix if suffix else ".webp"


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch Formula1.com 2026 driver portraits.")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--size", type=int, default=512, help="Square portrait size requested from Formula1.com media.")
    args = parser.parse_args()

    enrichment = load_json(PROFILE_ENRICHMENT)
    drivers = enrichment.get("drivers", {})
    if not drivers:
        raise RuntimeError(f"No drivers found in {PROFILE_ENRICHMENT}")

    retrieved_at = datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    entries: list[dict[str, str]] = []

    with tempfile.TemporaryDirectory() as temp_dir:
        temp = Path(temp_dir)
        for driver_id, metadata in sorted(drivers.items()):
            profile_url = metadata.get("profileUrl") or f"https://www.formula1.com/en/drivers/{driver_id}"
            asset_name = metadata.get("headshotAsset") or f"driver_{driver_id}_portrait"
            source_url = find_portrait_url(fetch_text(profile_url), driver_id)
            portrait_url = square_portrait_url(source_url, args.size)
            entry = {
                "driverId": driver_id,
                "profileUrl": profile_url,
                "sourceUrl": source_url,
                "portraitUrl": portrait_url,
                "assetName": asset_name,
                "retrievedAt": retrieved_at,
            }
            entries.append(entry)
            if args.dry_run:
                print(f"{driver_id}: {portrait_url}", flush=True)
                continue

            source = temp / f"{asset_name}{source_suffix(portrait_url)}"
            png = temp / f"{asset_name}.png"
            download_file(portrait_url, source)
            convert_to_png(source, png)
            write_imageset(asset_name, png)
            print(f"{driver_id}: {portrait_url} -> {asset_name}", flush=True)

    if not args.dry_run:
        entries_by_driver = {entry["driverId"]: entry for entry in entries}
        update_profile_enrichment(entries, retrieved_at)
        update_snapshot(APP_SNAPSHOT, entries_by_driver)
        update_snapshot(BUILD_SNAPSHOT, entries_by_driver)
        update_sqlite(APP_ARCHIVE, entries_by_driver)
        update_sqlite(SEED_ARCHIVE, entries_by_driver)
        write_json(
            MANIFEST,
            {
                "schemaVersion": 1,
                "retrievedAt": retrieved_at,
                "source": DRIVERS_SOURCE,
                "note": "Official Formula1.com portraits imported for local PITLINE testing. Replace with original artwork before production release.",
                "drivers": entries,
            },
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
