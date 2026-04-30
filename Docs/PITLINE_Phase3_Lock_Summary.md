# PITLINE — Phase 3 Lock Summary

A single-page index of what Phase 3 produced, intended for on-boarding
readers who arrive after the dust has settled. The full Roadmap is in
[`PITLINE_Phase3_Roadmap.md`](PITLINE_Phase3_Roadmap.md); each sub-phase
has its own Runbook below.

## Headline outcomes

| Sub-phase | Headline | Net effect |
|-----------|----------|-----------|
| 3A | **Test infrastructure** | `xcodebuild test` is now the authoritative gate; 28 cases lock Phase 2D/2E invariants |
| 3B | **SQLite runtime activation** | `PitlineArchive.sqlite` is the runtime source for season + drivers + teams + races; JSON shell remains the fallback |
| 3C | **Multi-season selector** | Profile → "归档赛季" sheet lets users browse 7 archived seasons (2020-2026) |
| 3D | **Performance + UX audit** | 16 polish items queued into 4 sub-phases (3D.1-3D.4); zero code edits |
| 3E | **Final lock** | 9 validators + test suite + double build all green; cross-phase audit script in place |

## Deliverables map

### Phase 3A — Test infrastructure
- Runbook: [`PITLINE_DataIntegration_Phase3A_Runbook.md`](PITLINE_DataIntegration_Phase3A_Runbook.md)
- Validator: `Scripts/validate_phase3a_test_coverage.py`
- Manifest: `DataSeeds/phase3a_manifest.json`
- Source: `PITLINETests/` (7 Swift files, 22 cases) — added to `.xcodeproj`
- Test count: 22 cases (PitlineModels / Repository / Countdown / Timezone / AppStore observation)

### Phase 3B — SQLite runtime activation
- Runbook: [`PITLINE_DataIntegration_Phase3B_Runbook.md`](PITLINE_DataIntegration_Phase3B_Runbook.md)
- Validator: `Scripts/validate_phase3b_sqlite_runtime.py` (20/20)
- Manifest: `DataSeeds/phase3b_manifest.json`
- Source: `PITLINE/Data/SQLiteConnection.swift`, `PITLINE/Data/SQLiteSnapshotLoader.swift`,
  modified `PITLINE/Data/Repository.swift`
- Resource: `PITLINE/Resources/PitlineArchive.sqlite` (1.9 MB, 7 seasons)
- Loading order: SQLite overlay (year-keyed) → JSON shell → in-memory fallback

### Phase 3C — Multi-season selector
- Runbook: [`PITLINE_DataIntegration_Phase3C_Runbook.md`](PITLINE_DataIntegration_Phase3C_Runbook.md)
- Validator: `Scripts/validate_phase3c_multi_season.py` (31/31)
- Manifest: `DataSeeds/phase3c_manifest.json`
- Source: `PITLINE/Features/Profile/SeasonPicker.swift`, `PITLINETests/MultiSeasonTests.swift`,
  modified `Repository.swift` (`targetYear:` + `discoverAvailableSeasons` + `switchSeason`),
  `RootShell.swift` (composite `.id()`),
  `ProfileScreen.swift` (`SeasonArchiveSection` + `.sheet`)
- Tests added: 6 (`availableSeasonsRange`, `defaultSelectedSeason`,
  `switchSeasonReplacesData`, `switchSeasonNoOpForCurrent`,
  `switchSeasonIgnoresUnknown`, `timezoneRenderingSurvivesSwap`)
- Screenshot evidence: `DataSeeds/phase3c/screenshots/season_2020.jpg` … `season_2026.jpg`
- Dev hook: `PITLINE_INITIAL_SEASON=YYYY` env var (mirrors Phase 2E `TZ` capture pattern)

### Phase 3D — Performance + UX audit
- Runbook: [`PITLINE_DataIntegration_Phase3D_Runbook.md`](PITLINE_DataIntegration_Phase3D_Runbook.md)
- Validator: `Scripts/validate_phase3d_audit.py` (38/38)
- Manifest: `DataSeeds/phase3d_manifest.json`
- Reports:
  - `DataSeeds/phase3d/perf_static_analysis.md` — 5 perf findings + real-device trace recipe
  - `DataSeeds/phase3d/ux_reviews/WidgetsScreen_review.md` — 4 items
  - `DataSeeds/phase3d/ux_reviews/LiveRaceSheet_review.md` — 5 items
  - `DataSeeds/phase3d/ux_reviews/DashboardScreen_review.md` — 4 items
  - `DataSeeds/phase3d/issue_queue.md` — consolidated 16-item queue with 3D.1-3D.4 schedule
- **Zero code edits in 3D** — audit-only.

### Phase 3E — Final lock
- Runbook: [`PITLINE_DataIntegration_Phase3E_Runbook.md`](PITLINE_DataIntegration_Phase3E_Runbook.md)
- Validator: `Scripts/validate_phase3e_lock.py` (39/39)
- Manifest: `DataSeeds/phase3e_manifest.json`
- Summary: this file.

## Cross-cutting invariants preserved (key wins)

1. **Phase 2E timezone matrix survives every Phase 3 change.**
   The parameterized `TimezoneRenderingTests.miamiPerTimeZone` test
   passes after Phase 3A landed (test source), after Phase 3B replaced
   the data source with SQLite, after Phase 3C swapped the underlying
   season — all without modifying the test or the model code. The
   structured-time contract from Phase 2D is now provably reusable.

2. **Phase 2D structured-time wrappers survive Phase 3C archive seasons.**
   `MultiSeasonTests.timezoneRenderingSurvivesSwap` asserts that 2024
   Bahrain still reports `displayTimeReference == "设备本地时间"`. The
   property held in code and is locked by the test net.

3. **Offline-first guarantee from Phase 2A still in place.**
   If `PitlineArchive.sqlite` is missing from the bundle,
   `LocalRepository.applySQLiteOverlay` returns `nil` and the JSON
   shell carries the load alone. `MockData.json` remains the second
   fallback.

4. **No third-party dependency added.** Phase 3B uses Apple's
   `import SQLite3`. Phase 3A uses Apple's Swift Testing. Phase 3C
   uses pure SwiftUI. Phase 3D adds zero code. The "无第三方依赖"
   protocol from Phase 0 is fully respected.

## What Phase 3 did NOT do

- ❌ No real network API integration (deferred to Phase 5).
- ❌ No Widget Extension target (Phase 4).
- ❌ No ActivityKit / Live Activity extension (Phase 4 / 5).
- ❌ No model field changes (`Race`, `Driver`, `Team`, `Session`,
  `PitlineSnapshot` are byte-identical to their Phase 2E forms).
- ❌ No `.xcodeproj` edits beyond Phase 3A's `PITLINETests` test target.

## Phase 4 entry pre-conditions (now met)

Phase 4 (Widget Extension) needs three things from Phase 3:

| Need | Provided by |
|------|-------------|
| Test net to detect Widget refactor regressions | Phase 3A (28 cases incl. cross-phase invariants) |
| Persistent storage that the Widget extension can share via App Group | Phase 3B (`PitlineArchive.sqlite` is read-only and idempotent) |
| Year-aware queries so the Widget can show any selected season | Phase 3C (`SQLiteSnapshotLoader.load(year:)`) |
| Polish backlog so Phase 4 doesn't accidentally inherit it | Phase 3D (issue queue with explicit 3D.x scheduling) |

Phase 4 can begin immediately.
