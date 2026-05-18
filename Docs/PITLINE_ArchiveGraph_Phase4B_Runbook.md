# PITLINE Archive Graph Phase 4B Runbook

## Goal

Phase 4B turns the bundled SQLite archive into a queryable relationship graph for detail screens.

The app already loads the current season snapshot for the main tabs. Phase 4B adds deeper offline queries so UI can answer questions such as:

- Which team did a driver race for in a given season?
- Where did that driver finish at a given circuit?
- Which drivers represented a team in a given year?
- Which winners and pole sitters belong to a circuit's history?

## Runtime Boundary

`LocalRepository` remains the app boundary. Views should call repository methods instead of opening SQLite directly.

New repository queries:

```swift
func driverCareer(_ driverId: String) -> ArchiveDriverCareer?
func driverSeason(driverId: String, year: Int) -> ArchiveDriverSeason?
func teamSeason(teamId: String, year: Int) -> ArchiveTeamSeason?
func raceClassification(year: Int, raceId: String) -> ArchiveRaceClassification?
func circuitHistory(circuitId: String) -> ArchiveCircuitHistory?
```

`ArchiveGraphStore` opens the bundled archive read-only for each query. This keeps `SQLiteConnection` from becoming shared mutable state and preserves the existing fallback behavior when the archive is missing.

## Data Shape

The graph is built from these archive tables:

- `driver_team_seasons`: driver-team-year stints
- `driver_season_standings`: driver season rankings
- `constructor_season_standings`: team season rankings
- `race_weekends`: year, round, circuit, race metadata
- `race_results`: race classification by driver and team
- `qualifying_results`: pole and qualifying order
- `sprint_results`: sprint classification
- `circuits`: circuit profile and identity

Race IDs exposed to Swift strip the stored `YYYY-` prefix, matching the existing JSON snapshot convention.

## Performance Indexes

Phase 4B adds indexes for common graph traversals:

```text
idx_race_results_driver
idx_race_results_team
idx_race_results_weekend_team
idx_qualifying_results_driver
idx_qualifying_results_team
idx_sprint_results_driver
idx_sprint_results_team
idx_race_weekends_year_circuit
```

These keep future detail pages from scanning whole result tables when users pivot by driver, team, or circuit.

## Build Commands

Rebuild and promote the archive after schema changes:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
python3 Scripts/assemble_pitline_snapshot.py --year 2026
cp DataSeeds/build/PitlineArchive.seed.sqlite PITLINE/Resources/PitlineArchive.sqlite
cp DataSeeds/build/PitlineSnapshot.2026.json PITLINE/Resources/PitlineSnapshot.2026.json
```

Validate:

```bash
python3 Scripts/validate_phase4b_archive_graph.py
python3 Scripts/validate_phase3b_sqlite_runtime.py
python3 Scripts/validate_phase3c_multi_season.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

## Locked Sample Relationships

The Phase 4B validator and tests intentionally check concrete graph edges:

- Lewis Hamilton, 2026 Japan GP: Ferrari, P6, 8 points
- Ferrari, 2026 constructor standing: P2
- 2026 Japan GP winner: Kimi Antonelli, Mercedes
- Suzuka circuit history: multiple seasons, including 2022 and 2026

These samples are not product copy. They are regression locks for the relationship layer.
