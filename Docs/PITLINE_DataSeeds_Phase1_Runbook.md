# PITLINE DataSeeds Phase 1 Runbook

## Purpose

Phase 1 creates a reproducible local data seed pipeline for PITLINE's 2020-present archive.

The current pipeline uses Formula1.com official result pages as the source for:

- Driver standings.
- Constructor/team standings.
- Race-result skeletons.

It does not yet ingest:

- Full race classification for every driver.
- Qualifying results.
- Sprint results.
- Circuit metadata.
- Full future schedule for an in-progress season.
- OpenF1 live/telemetry data.

## Files

```text
Scripts/fetch_f1_official_seeds.py
Scripts/build_pitline_archive.py
DataSeeds/
  catalog/
  seasons/
  build/PitlineArchive.seed.sqlite
  build/PitlineArchive.seed.manifest.json
```

## Source Pages

For each year, the fetch script reads:

```text
https://www.formula1.com/en/results/{year}/drivers
https://www.formula1.com/en/results/{year}/team
https://www.formula1.com/en/results/{year}/races
```

These are official Formula1.com result pages. The script records each page in `DataSeeds/catalog/data_sources.json`.

## Fetch Seeds

```bash
python3 Scripts/fetch_f1_official_seeds.py --years 2020 2021 2022 2023 2024 2025 2026
```

Generated folders:

```text
DataSeeds/seasons/2020/
DataSeeds/seasons/2021/
DataSeeds/seasons/2022/
DataSeeds/seasons/2023/
DataSeeds/seasons/2024/
DataSeeds/seasons/2025/
DataSeeds/seasons/2026/
```

Each season contains:

```text
season.json
driver_standings.json
constructor_standings.json
driver_team_seasons.json
team_season_identities.json
races.json
```

## Build SQLite Archive

```bash
python3 Scripts/build_pitline_archive.py --overwrite
```

Output:

```text
DataSeeds/build/PitlineArchive.seed.sqlite
DataSeeds/build/PitlineArchive.seed.manifest.json
```

The build script:

- Loads `Docs/PITLINE_Archive_Schema_v0.sql`.
- Imports catalog files.
- Imports per-season standings and race skeletons.
- Runs `PRAGMA foreign_key_check`.
- Writes a manifest with table counts.

## Current Import Counts

As of the latest Phase 1 run on 2026-04-28:

```text
data_sources: 21
drivers: 40
teams: 17
circuits: 33
seasons: 7
team_season_identities: 71
driver_team_seasons: 155
race_weekends: 134
driver_season_standings: 155
constructor_season_standings: 71
```

Per-season counts:

```text
driver standings:      2020 23, 2021 21, 2022 22, 2023 22, 2024 24, 2025 21, 2026 22
constructor standings: 2020 10, 2021 10, 2022 10, 2023 10, 2024 10, 2025 10, 2026 11
race result rows:      2020 17, 2021 22, 2022 22, 2023 22, 2024 24, 2025 24, 2026 3
```

The 2026 race count is intentionally 3 because Formula1.com race-results pages only list completed races at the current date.

## Known Limitations

### Circuit Metadata

Formula1.com race-result list pages do not include circuit names, circuit lengths, corners, coordinates, or track maps.

Phase 1 creates placeholder circuit records such as:

```text
unknown-australia
unknown-bahrain
unknown-monaco
```

These exist only to satisfy archive foreign keys. They must be enriched in a later circuit-data phase.

### Chinese Localization

The official result pages are English. Phase 1 keeps most catalog names in English. Chinese display names should be handled in a later localization/catalog enrichment pass.

### Detailed Stats

Driver and constructor standings pages provide final position and points. They do not provide wins, podiums, poles, fastest laps, or DNFs in the parsed table. Those fields stay at SQLite defaults until derived from detailed result imports.

### Current Season

For an in-progress season, `races.json` represents completed race results, not the full future schedule. Use Formula1.com season schedule pages or another official schedule source in a later calendar enrichment phase.

## Validation Commands

```bash
sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite "PRAGMA foreign_key_check;"
sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite "SELECT year, COUNT(*) FROM driver_season_standings GROUP BY year ORDER BY year;"
sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite "SELECT year, COUNT(*) FROM constructor_season_standings GROUP BY year ORDER BY year;"
sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite "SELECT year, COUNT(*) FROM race_weekends GROUP BY year ORDER BY year;"
```

Example leader check:

```bash
sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite \
  "SELECT s.year, d.display_name_en, ds.points
   FROM driver_season_standings ds
   JOIN drivers d ON d.id = ds.driver_id
   JOIN seasons s ON s.year = ds.year
   WHERE ds.position = 1
   ORDER BY s.year;"
```

## Next Data Phase

Recommended Phase 1B:

1. Enrich circuits from official race/schedule pages.
2. Add full race result classification per race.
3. Add qualifying and sprint result imports.
4. Add Chinese name/localization catalog.
5. Add `PitlineSnapshot` assembler from SQLite without changing screen UI.

