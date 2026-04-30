# PITLINE DataSeeds Phase 1E Runbook

## Goal

Phase 1E adds a repeatable data quality gate before PITLINE wires generated data
into the app repository layer.

It verifies:

- SQLite foreign-key integrity.
- Current-season race status consistency.
- 2026 next-race detection.
- Race session completeness.
- Circuit facts coverage.
- Snapshot top-level shape expected by `PitlineSnapshot`.
- Snapshot relationship integrity across teams, drivers, races, and live race.
- Swift `Codable` compatibility using the current app model.

## Inputs

```text
DataSeeds/build/PitlineArchive.seed.sqlite
DataSeeds/build/PitlineSnapshot.2026.json
PITLINE/Models/PitlineModels.swift
```

## Commands

Run the Python data quality gate:

```bash
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

Run Swift `Codable` decode validation without modifying app source:

```bash
mkdir -p /private/tmp/pitline-module-cache
env CLANG_MODULE_CACHE_PATH=/private/tmp/pitline-module-cache \
  SWIFT_MODULE_CACHE_PATH=/private/tmp/pitline-module-cache \
  xcrun swiftc \
  PITLINE/Models/PitlineModels.swift \
  /private/tmp/PitlineSnapshotDecodeCheck.swift \
  -o /private/tmp/PitlineSnapshotDecodeCheck

/private/tmp/PitlineSnapshotDecodeCheck DataSeeds/build/PitlineSnapshot.2026.json
```

The temporary Swift decode checker is intentionally outside the project tree.

## Outputs

```text
DataSeeds/build/PitlineDataQuality.2026.json
DataSeeds/build/PitlineDataQuality.2026.md
DataSeeds/phase1e_manifest.json
```

## Current Phase 1E Result

- Overall: `pass`.
- Blockers: `0`.
- Warnings: `0`.
- Info: `0`.
- Swift `PitlineSnapshot` decode: `pass`.

Validated 2026 metrics:

- Teams in snapshot: 11.
- Drivers in snapshot: 22.
- Races in snapshot: 22.
- Race weekends in SQLite for 2026: 22.
- Race sessions in SQLite for 2026: 110.
- Current next race: Round 4, Miami.
- Circuit core facts missing: 0.

## Integration Meaning

Phase 1E does not mean the app should immediately ship generated data. It means
the generated 2026 snapshot is structurally safe enough for a controlled
repository integration phase.

The next phase should still preserve:

- `MockData.json` fallback.
- No real API in the app runtime.
- No Widget Extension.
- No ActivityKit Extension.
- No third-party dependencies.

## Recommended Next Step

Phase 2A should add a repository-level switch that can load
`PitlineSnapshot.2026.json` from the app bundle while keeping `MockData.json` as
fallback. Do not remove the current mock fixture until the generated snapshot has
been verified in simulator navigation, race detail, standings, widgets preview,
and live race screens.
