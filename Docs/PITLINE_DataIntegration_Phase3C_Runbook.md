# PITLINE Data Integration Phase 3C Runbook

## Goal

Phase 3C unlocks user-visible **multi-season switching** across the seven
F1 seasons present in the bundled SQLite archive (2020-2026). After
Phase 3B made SQLite the runtime data source for the current season,
Phase 3C lets the user pick any archived season at runtime through a
Profile-anchored sheet. The Phase 1 ETL investment finally surfaces in
the UI.

## Scope

### Added
- `PITLINE/Features/Profile/SeasonPicker.swift` — `SeasonPickerSheet`,
  the Profile-presented sheet that lists `availableSeasons` newest-first
  and calls `AppStore.switchSeason(_:)` on tap.
- `PITLINETests/MultiSeasonTests.swift` — 6 cases locking
  `availableSeasons` shape, `switchSeason` swap behaviour, no-op for
  current-year, ignore-unknown, and **most importantly** a
  cross-Phase invariant: switching to 2024 must keep Phase 2D's
  `displayTimeReference == "设备本地时间"` for Bahrain.
- `Scripts/validate_phase3c_multi_season.py`
- `DataSeeds/phase3c_manifest.json`
- `DataSeeds/phase3c/screenshots/season_2020..2026.jpg` — 7-season
  evidence matrix.
- `Docs/PITLINE_DataIntegration_Phase3C_Runbook.md` (this file)

### Modified
- `PITLINE/Data/Repository.swift`:
  - `LocalRepository.init(targetYear: Int? = nil)` — accepts a season
    override; `nil` preserves Phase 3B behaviour.
  - `applySQLiteOverlay(to:year:)` now requires the year explicitly so
    season switching shares one code path.
  - `LocalRepository.discoverAvailableSeasons() -> [Int]` — enumerates
    seasons from the bundled SQLite, newest first.
  - `AppStore` gains `private(set) var selectedSeason: Int`,
    `let availableSeasons: [Int]`, and `func switchSeason(_:)`.
  - `AppStore.init` honours the `PITLINE_INITIAL_SEASON` env var
    (development-only matrix capture hook).
- `PITLINE/Shell/RootShell.swift`:
  - The TabView's `.id()` is now `"tz=\(tz)|season=\(selectedSeason)"`
    so either signal forces a full view rebuild.
- `PITLINE/Features/Profile/ProfileScreen.swift`:
  - Adds an `归档赛季` `DetailSectionCard` that opens the picker via
    `.sheet(isPresented:)`. Hidden when `availableSeasons` is empty so
    the row never advertises an unreachable archive.

### Not changed
- No model field changes (`Season`, `Race`, `Driver`, `Team`).
- No public API surface change (the protocol stays the same; new fields
  are on `AppStore`, not `PitlineRepositoryProtocol`).
- No real network API integration.
- No third-party dependencies.
- No Widget Extension or ActivityKit Extension.
- No `.xcodeproj` edits beyond synchronized-folder pickup of the new
  Swift files.

## Switch Flow

```
        Profile  ──tap "切换归档赛季"──► SeasonPickerSheet
                                              │
                                              │ tap year (e.g. 2024)
                                              ▼
                                     AppStore.switchSeason(2024)
                                              │
                                              ▼
                            LocalRepository(targetYear: 2024)
                                              │
                                              │ JSON shell + SQLite (year=2024) overlay
                                              ▼
              AppStore.snapshot mutates ──► RootShell .id() flips
                                              │
                                              ▼
                          Every time-rendering view rebuilds
```

The JSON shell is reused without re-parsing because `Bundle` URLs cache
the file contents; the perceptible cost is the SQLite query for a single
year (under 100 ms in practice).

## Validation

```bash
# Phase 3C coverage
python3 Scripts/validate_phase3c_multi_season.py

# Full test suite (now 28 cases)
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test CODE_SIGNING_ALLOWED=NO

# Phase 3B + earlier regression
python3 Scripts/validate_phase3b_sqlite_runtime.py
python3 Scripts/validate_phase3a_test_coverage.py
python3 Scripts/validate_phase2e_ui_time_surface.py
python3 Scripts/validate_phase2d_time_semantics.py
python3 Scripts/validate_phase2c_navigation_matrix.py
python3 Scripts/validate_phase2b_app_snapshot.py
python3 Scripts/validate_pitline_data_quality.py --year 2026

# Generic-iOS build still works
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Result

- ✅ `validate_phase3c_multi_season.py`: 31 / 31 checks pass.
- ✅ `xcodebuild test`: 28 / 28 cases pass — including the new 6
  `MultiSeasonTests` and the unchanged 5-zone `miamiPerTimeZone`
  parameterized matrix from Phase 2E.
- ✅ Phase 2 + 3A + 3B validators all green.
- ✅ Generic-iOS build succeeds.
- ✅ Screenshot matrix complete:
  `DataSeeds/phase3c/screenshots/season_{2020..2026}.jpg` show seven
  distinct first-races (2020 Austria, 2021 Bahrain, 2022 Bahrain,
  2023 Bahrain, 2024 Bahrain, 2025 Australia, 2026 Australia) — each
  with archive-correct city, length, and lap count.

## Capture Recipe (7-Season Matrix)

Same shape as the Phase 2E timezone matrix. For each year:

```bash
xcrun simctl terminate <UDID> com.xc.PITLINE
xcrun simctl launch --terminate-running-process <UDID> com.xc.PITLINE \
  -e SIMCTL_CHILD_PITLINE_INITIAL_SEASON=2024
xcrun simctl io <UDID> screenshot \
  DataSeeds/phase3c/screenshots/season_2024.jpg
```

Through XcodeBuildMCP this becomes:

1. `mcp__xcodebuildmcp__stop_app_sim`
2. `mcp__xcodebuildmcp__launch_app_sim` with
   `env: { "PITLINE_INITIAL_SEASON": "2024" }`
3. `mcp__xcodebuildmcp__screenshot`

## Known Limitations / Notes

- The "下一站" badge can show on a completed-archive race because
  `Race.status` is read straight from SQLite and the JSON-shell-derived
  copy reads `下一站大奖赛` regardless of season status. UX polish for
  archive mode (badge text, hide countdown when all races are `done`)
  is deferred to Phase 3D — that's the audit phase's domain.
- `LiveRace`, `widgetTemplates`, and `user` continue to come from the
  JSON shell across all seasons. In archive mode the LiveRace tab still
  shows the current-season fixture; the 2026 vs. archived-year visual
  consistency is acceptable for Phase 3C scope.
- The dev hook `PITLINE_INITIAL_SEASON` is **environment-only**;
  shipping builds never read it through user-facing surfaces.

## Exit Criteria — Phase 3C

- ✅ User can switch to any of the seven archived seasons via Profile.
- ✅ Switching is observable (tab tree rebuilds via composite `.id()`).
- ✅ Switching to a season not present in the archive is a safe no-op.
- ✅ Phase 2E timezone correctness is preserved across switches
  (`timezoneRenderingSurvivesSwap` test).
- ✅ All Phase 2 + 3A + 3B validators still green.
- ✅ ≥ 12 baseline tests now joined by 6 multi-season tests = 28 total.
- ✅ Generic iOS build still succeeds.
- ✅ 7-season screenshot matrix archived under
  `DataSeeds/phase3c/screenshots/`.
