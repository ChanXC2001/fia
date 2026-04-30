# PITLINE DataSeeds Phase 1C Runbook

## Goal

Phase 1C turns the Phase 1/1B archive into app-ready data without replacing the
current app fixture. It adds:

- Chinese localization and stable display metadata for drivers, teams, circuits,
  and Grand Prix names.
- Official Formula1.com circuit facts in the circuit catalog.
- Driver ID normalization for known slug variants.
- A generated `PitlineSnapshot` JSON that matches the current Swift Codable
  model shape.

## Inputs

```text
DataSeeds/catalog/
DataSeeds/seasons/2020...2026/
DataSeeds/build/PitlineArchive.seed.sqlite
PITLINE/Resources/MockData.json
```

`MockData.json` is used only for product-only fixture sections that do not yet
belong in the historical archive:

- `quickActions`
- `quickActionPanels`
- `contentCards`
- `widgetTemplates`
- `widgetThemes`

## Commands

Apply Phase 1C catalog enrichment:

```bash
python3 Scripts/enrich_phase1c_catalog.py --fetch-circuit-facts --delay 0.05
```

If network access is unavailable, keep the checked-in catalog facts and rerun
the command later. The script includes Formula1.com racing slug aliases for:

- `abu-dhabi` -> `united-arab-emirates`
- `eifel` -> `germany`

Rebuild SQLite:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
```

Generate an app-compatible snapshot:

```bash
python3 Scripts/assemble_pitline_snapshot.py --year 2026
```

Repeat the same command with `--year 2020` through `--year 2025` to generate
historical season snapshots.

Validate:

```bash
PYTHONPYCACHEPREFIX=/tmp/pitline_pycache python3 -m py_compile \
  Scripts/fetch_f1_official_seeds.py \
  Scripts/enrich_f1_official_phase1b.py \
  Scripts/enrich_phase1c_catalog.py \
  Scripts/build_pitline_archive.py \
  Scripts/assemble_pitline_snapshot.py

sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite "PRAGMA foreign_key_check;"
sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite \
  "SELECT COUNT(*) FROM circuits WHERE length_km IS NOT NULL AND race_distance_km IS NOT NULL AND lap_record IS NOT NULL;"

python3 - <<'PY'
import json
from pathlib import Path
snap = json.loads(Path("DataSeeds/build/PitlineSnapshot.2026.json").read_text())
print(sorted(snap.keys()))
print(snap["season"])
print(snap["liveRace"]["leaderDriverId"])
PY
```

## Outputs

```text
DataSeeds/catalog/entity_localizations_zh.json
DataSeeds/catalog/circuit_facts_official.json
DataSeeds/phase1c_manifest.json
DataSeeds/build/PitlineArchive.seed.sqlite
DataSeeds/build/PitlineArchive.seed.manifest.json
DataSeeds/build/PitlineSnapshot.2020.json ... PitlineSnapshot.2026.json
DataSeeds/build/PitlineSnapshot.2020.manifest.json ... PitlineSnapshot.2026.manifest.json
```

## Current Phase 1C Counts

- Drivers: 40 canonical driver records after alias merge.
- Teams: 17.
- Circuits: 31.
- Circuit facts with length, race distance, and lap record: 31.
- Formula1.com circuit facts fetched during the Phase 1C run: 29.
- Formula1.com slug exceptions patched offline after network approval became
  unavailable: 2.
- App snapshots generated for 2020-2026.
- 2026 app snapshot: 11 teams, 22 drivers, 3 race weekends.

## Known Boundaries

- The 2026 archive currently reflects Formula1.com `results` data, so it only
  includes completed 2026 races available on the official results pages as of
  the seed generation date. Future 2026 calendar rows should be added in a
  later calendar-specific phase.
- Current Swift app models store driver and constructor points as `Int`.
  Historical half-points are rounded in the generated snapshot for Codable
  compatibility. The archive still keeps SQLite `REAL` points.
- The generated snapshot does not replace `PITLINE/Resources/MockData.json`.
  Replacing the app fixture should be a separate, reviewed phase.
- No real API sync, Widget Extension, or ActivityKit Extension is introduced in
  this phase.
