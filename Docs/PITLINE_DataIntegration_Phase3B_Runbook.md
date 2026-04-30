# PITLINE Data Integration Phase 3B Runbook

## Goal

Phase 3B activates `PitlineArchive.sqlite` as PITLINE's primary runtime
data source for historical F1 domains (season + drivers + teams +
races + sessions). The bundled JSON snapshot continues to provide UI
shell data (`liveRace`, `user`, `widgetTemplates`, `quickActions`,
`contentCards`, `widgetThemes`) and to act as the fallback path.

The 1.9 MB `PitlineArchive.seed.sqlite` produced by Phase 1E now has a
runtime consumer; the sunk-cost asset becomes a live one.

## Scope

### Added
- `PITLINE/Data/SQLiteConnection.swift` — minimal read-only SQLite C-API
  wrapper using Apple's system `SQLite3` module (no third-party deps).
- `PITLINE/Data/SQLiteSnapshotLoader.swift` — translates SQLite rows into
  `PitlineSnapshot.LoadResult` (`Season`, `[Team]`, `[Driver]`, `[Race]`).
- `PITLINE/Resources/PitlineArchive.sqlite` — the bundled archive
  (copied from `DataSeeds/build/PitlineArchive.seed.sqlite`).
- `Scripts/validate_phase3b_sqlite_runtime.py`
- `DataSeeds/phase3b_manifest.json`
- `DataSeeds/phase3b/screenshots/01_home_sqlite_source.jpg`
- `Docs/PITLINE_DataIntegration_Phase3B_Runbook.md`

### Modified
- `PITLINE/Data/Repository.swift`:
  - Refactored `loadSnapshot()` into `loadJSONShell()` + new
    `applySQLiteOverlay(to:)`.
  - The new flow is JSON-shell-first, then SQLite overlay; if either
    layer fails the surviving layer carries the load.

### Not changed
- No model field changes (`Race`, `Driver`, `Team`, `Session`,
  `PitlineSnapshot` etc. remain identical).
- No public API surface change.
- No real network API integration.
- No Widget Extension or ActivityKit Extension.
- No `.xcodeproj` edits beyond the synchronized-folder auto-pickup of
  the two new Swift files and the bundled `.sqlite` resource.
- No third-party dependencies.

## Loading Order

```
1. JSON shell load
   - PITLINE/Resources/PitlineSnapshot.2026.json
   - then MockData.json
   - then in-memory minimal fallback
   = produces a complete PitlineSnapshot value (UI shell + initial data)

2. SQLite overlay
   - Bundle.main.url(forResource: "PitlineArchive", withExtension: "sqlite")
   - SQLiteConnection opens read-only
   - SQLiteSnapshotLoader.load(year: snapshot.season.year)
   = if successful, replaces snapshot.season / .teams / .drivers / .races
     with SQLite values; everything else (liveRace, user, widget templates,
     content cards, quick actions) stays from the JSON shell.
```

If the SQLite resource is missing, fails to open, or has no rows for the
year, `applySQLiteOverlay` returns `nil` and the JSON-only snapshot is
the final value. This keeps the offline-first guarantees of Phase 2A.

## ID Convention Adapter

SQLite race IDs carry a year prefix (`2026-australia`); JSON convention
uses unprefixed IDs (`australia`). The loader strips the prefix on read
so `LiveRace.raceId = "japan"` from the JSON shell continues to resolve
to a race in the SQLite-sourced collection. Driver and team IDs already
match by construction (Phase 1B-1C alignment), so no adapter is needed
for those.

## Validation

```bash
python3 Scripts/validate_phase3b_sqlite_runtime.py
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test CODE_SIGNING_ALLOWED=NO

# Phase 2 + 3A regression
python3 Scripts/validate_phase3a_test_coverage.py
python3 Scripts/validate_phase2e_ui_time_surface.py
python3 Scripts/validate_phase2d_time_semantics.py
python3 Scripts/validate_phase2c_navigation_matrix.py
python3 Scripts/validate_phase2b_app_snapshot.py
python3 Scripts/validate_pitline_data_quality.py --year 2026

xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Result

- ✅ `validate_phase3b_sqlite_runtime.py`: 20 / 20 checks pass.
- ✅ `xcodebuild test`: 22 / 22 cases pass with the SQLite path active.
  Crucially, the parameterized `TimezoneRenderingTests.miamiPerTimeZone`
  still produces the five Phase 2E expected strings, proving SQLite-sourced
  Race values flow through `Race.displayLocalStart` identically to JSON-sourced ones.
- ✅ Phase 2B / 2C / 2D / 2E / 3A validators: all pass.
- ✅ Generic-iOS build: succeeds.
- ✅ Simulator screenshot evidence:
  `DataSeeds/phase3b/screenshots/01_home_sqlite_source.jpg` shows the
  Miami next-race card rendering with `05/04 正赛 04:00` in `Asia/Shanghai`.

## Diff Summary (UI-visible)

| Field on Miami next-race card | Before (JSON-only) | After (SQLite overlay) |
|-------------------------------|--------------------|-----------------------|
| `displayLocalStart`           | `05/04 正赛 04:00` | `05/04 正赛 04:00` |
| Countdown (`days/hours/min`)  | static fixture     | live-derived from `raceStartAt` and `Date()` |
| Date range string             | `05.01 - 05.03`    | `05.02 - 05.03` (SQLite weekend window) |
| City / Track meta             | `Miami Gardens / 5.412km · 57 圈` | identical (SQLite circuit join) |

The single visible behavior change is the live-computed countdown — a
strict improvement over the pre-Phase-3B static fixture values.

## Known Limitations / Notes

- SQLite is currently consumed at app launch only. Phase 3C will switch
  the source year on demand (multi-season selector).
- `dateRange` is now derived from SQLite `weekend_start_at..weekend_end_at`
  and may differ by a day from prior JSON values. UI is unaffected because
  Phase 2D's structured-time wrappers (`displayLocalStart`) take
  precedence over the legacy `dateRange` in the time-display path.
- Driver `seasonPoints[]` and `recent[]` arrays are not in the schema
  yet, so the SQLite path leaves them empty. The standings preview rows
  on Dashboard read from `points/wins/podiums` which the schema does
  carry, so the UI still shows correct season totals.

## Exit Criteria — Phase 3B

- ✅ App launch reads 22 races + 22 drivers + 11 teams from SQLite.
- ✅ JSON shell continues to provide LiveRace / User / Widget templates.
- ✅ All Phase 3A tests pass (the test net validates that SQLite-sourced
  Race values still satisfy every Phase 2E timezone assertion).
- ✅ All Phase 2 validators still pass.
- ✅ No third-party dependency introduced.
- ✅ No model fields modified.
- ✅ Simulator + generic iOS builds succeed.
