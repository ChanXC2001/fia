# PITLINE Data Enrichment Phase 4A Runbook

## Goal

Phase 4A adds richer driver, team, and circuit profile data while keeping the app local-first.

The app does not download profile data or images at runtime. External references are fetched by seed scripts, merged into the SQLite archive, then bundled as offline resources.

## Source Policy

- Formula1.com is the primary source for the current 2026 driver/team line-up and team profile fields.
- Wikipedia and Wikidata are reference sources for biographical facts, circuit coordinates, and circuit corner counts.
- Original PITLINE artwork is represented by local asset names only. Do not store image blobs in SQLite.

## New Enrichment File

The fetch step writes:

```text
DataSeeds/catalog/profile_enrichment_2026.json
```

This file has three import sections:

- `drivers`: `dateOfBirth`, `birthPlace`, `profileUrl`, `wikipediaUrl`, `headshotAsset`
- `teams`: `fullName`, `baseLocation`, `profileUrl`, `wikipediaUrl`, `logoAsset`, plus `seasonIdentity`
- `circuits`: `latitude`, `longitude`, `corners`, `wikipediaUrl`, `trackMapAsset`

## Asset Naming

Use these names when adding original artwork to `PITLINE/Assets.xcassets`:

```text
driver_<driver-id>_portrait
team_<team-id>_logo
circuit_<circuit-id>_map
```

Examples:

```text
driver_george-russell_portrait
team_mercedes_logo
circuit_miami-international-autodrome_map
```

SwiftUI checks whether the image asset exists before rendering it. Missing assets fall back to the existing generated helmet/team/circuit visuals.

## Commands

Refresh profile enrichment:

```bash
python3 Scripts/fetch_phase4a_profile_enrichment.py
```

Build the archive and app-compatible snapshot:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
python3 Scripts/assemble_pitline_snapshot.py --year 2026
```

Promote generated resources into the app bundle after validation:

```bash
cp DataSeeds/build/PitlineArchive.seed.sqlite PITLINE/Resources/PitlineArchive.sqlite
cp DataSeeds/build/PitlineSnapshot.2026.json PITLINE/Resources/PitlineSnapshot.2026.json
```

Validate:

```bash
python3 Scripts/validate_phase3b_sqlite_runtime.py
python3 Scripts/validate_phase3c_multi_season.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

## Runtime Behavior

`LocalRepository` still loads the JSON shell first and applies the SQLite overlay for season, teams, drivers, races, and sessions. Driver, team, and race detail screens now consume the enriched fields through Swift models, not hardcoded view data.
