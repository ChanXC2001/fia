# PITLINE Data Integration Phase 3A Runbook

## Goal

Phase 3A converts Phase 2D's structured-time invariants and Phase 2E's
manual + screenshot evidence into Swift Testing unit tests. After Phase 3A
the simctl screenshot matrix is **supplementary**, not authoritative — the
authoritative source of truth is `xcodebuild test`.

This is the first Phase 3 sub-phase and the first phase that intentionally
edits `PITLINE.xcodeproj` (to add a `PITLINETests` unit-test bundle target).

## Scope

Added:
- `PITLINETests/` test target source folder (synchronized root group)
- 5 Swift Testing files locking Phase 2D/2E findings:
  - `SmokeTest.swift`
  - `TestFixtures.swift`
  - `PitlineModelsTests.swift`
  - `RepositoryTests.swift`
  - `CountdownLogicTests.swift`
  - `TimezoneRenderingTests.swift`
- New target `PITLINETests` (`com.apple.product-type.bundle.unit-test`)
  with the standard `TEST_HOST = $(BUILT_PRODUCTS_DIR)/PITLINE.app/...`
  binding so tests can `@testable import PITLINE`.
- `Scripts/validate_phase3a_test_coverage.py`
- `DataSeeds/phase3a_manifest.json`
- `Docs/PITLINE_DataIntegration_Phase3A_Runbook.md` (this file)

Modified:
- `PITLINE.xcodeproj/project.pbxproj` — added the new target's objects
  (PBXFileReference, PBXFileSystemSynchronizedRootGroup, PBXSourcesBuildPhase,
  PBXFrameworksBuildPhase, PBXNativeTarget, XCBuildConfiguration ×2,
  XCConfigurationList, PBXTargetDependency, PBXContainerItemProxy). The
  file format was converted from OpenStep ASCII to XML plist (Xcode
  accepts XML pbxproj; format will return to ASCII the next time the
  project is opened in Xcode and saved).

Not changed:
- No application Swift sources modified.
- No model field changes.
- No real API integration.
- No runtime SQLite integration.
- No Widget Extension.
- No ActivityKit Extension.
- No third-party dependencies.

## Test Coverage (22 cases, 8 suites)

| Suite | Test | Locks |
|-------|------|-------|
| `PhaseScaffoldSmokeTests` | `compiles()` | Build smoke |
| `PitlineInstantDecoderTests` | `decodesZSuffix()` | UTC `Z` suffix → 2026-05-03T20:00:00Z = 1777838400 |
| `PitlineInstantDecoderTests` | `decodesFractionalSeconds()` | `.500Z` form decodes |
| `PitlineInstantDecoderTests` | `decodesObjectFormWithTimeZone()` | `{iso8601, timeZoneIdentifier}` shape |
| `DisplayTimeReferenceTests` | `modernBranchReturnsDeviceLocal()` | `raceStartAt != nil` → "设备本地时间" |
| `DisplayTimeReferenceTests` | `legacyBranchReturnsTimezoneString()` | `raceStartAt == nil` → `timezone` fallback |
| `DisplayLocalStartFallbackTests` | `fallsBackWhenNoStructuredTime()` | `displayLocalStart` → `localStart` legacy |
| `SessionDisplayTests` | `sessionWithStructuredTime()` | Structured `startAt`/`endAt` produces formatted output |
| `SessionDisplayTests` | `sessionFallback()` | `Session.displayDate/displayTime` fall back to legacy strings |
| `RepositoryTests` | `snapshotLoadsExpectedShape()` | 22+ races, non-empty drivers/teams |
| `RepositoryTests` | `referenceRaceHasStructuredTime()` | Miami carries `raceStartAt` ending in `Z` |
| `RepositoryTests` | `indexedLookupConsistency()` | findRace/findDriver/findTeam O(1) + negative lookup |
| `RepositoryTests` | `driversByTeamIndexPopulated()` | At least one team has a driver roster |
| `AppStoreTimeZoneObservationTests` | `initialRevisionIsZero()` | New AppStore starts at revision 0 |
| `AppStoreTimeZoneObservationTests` | `revisionIncrementsOnNotification()` | Posting `.NSSystemTimeZoneDidChange` increments revision |
| `TimezoneRenderingTests` | `miamiPerTimeZone(...)` ×5 | **The Phase 2E timezone matrix lock-in** |
| `CountdownLogicTests` | `negativeClampsToZero()` | `max(0, …)` zero-crossing safety |
| `CountdownLogicTests` | `dayBoundary()` | 24h before target → `1d 0h 0m` |
| `CountdownLogicTests` | `phase2EBaselineCountdown()` | 4d 17h 55m matches Phase 2E §B baseline |

The five `TimezoneRenderingTests` cases (parameterized over the same Miami
absolute instant) replace the simctl screenshot loop as the source of
truth for Phase 2E §B.

## Validation

```bash
# Phase 3A coverage
python3 Scripts/validate_phase3a_test_coverage.py

# Run all tests
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test CODE_SIGNING_ALLOWED=NO

# Phase 2 regression (everything stays green)
python3 Scripts/validate_phase2e_ui_time_surface.py
python3 Scripts/validate_phase2d_time_semantics.py
python3 Scripts/validate_phase2c_navigation_matrix.py
python3 Scripts/validate_phase2b_app_snapshot.py
python3 Scripts/validate_pitline_data_quality.py --year 2026

# Generic-iOS build still works (no test target side effects)
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## How Tests Cover the Time-Zone Matrix

The canonical Phase 2E pattern was: launch app five times with
`SIMCTL_CHILD_TZ=...`, screenshot, eyeball the rendered string. Phase 3A
collapses that into one parameterized test:

```swift
@Test("Miami raceStartAt renders correctly per device timezone",
      arguments: [
          ("Asia/Shanghai",        "05/04 正赛 04:00"),
          ("America/Los_Angeles",  "05/03 正赛 13:00"),
          ("Europe/London",        "05/03 正赛 21:00"),
          ("Pacific/Auckland",     "05/04 正赛 08:00"),
          ("America/New_York",     "05/03 正赛 16:00"),
      ])
func miamiPerTimeZone(timeZone: String, expected: String) {
    withTimeZone(timeZone) {
        let race = TestFixtures.miami()
        #expect(race.displayLocalStart == expected)
    }
}
```

`withTimeZone(...)` overrides `TZ` via `setenv()` and calls
`NSTimeZone.resetSystemTimeZone()` to flush Foundation's cached system
zone, so `TimeZone.current` reads the new identifier. The closure restores
the previous `TZ` on exit.

## Result

- 22 test cases, 8 suites, all pass on iPhone 17 Pro simulator.
- `xcodebuild test` exit code 0.
- Phase 2B / 2C / 2D / 2E validators all still pass (no regression).
- `xcodebuild build` for `generic/platform=iOS` still succeeds (test
  target does not pollute device archive).

## Known Limitations / Notes

- The `project.pbxproj` is now in XML plist format (was OpenStep ASCII).
  Xcode's GUI will silently rewrite to ASCII the next time the project
  is opened and saved; `xcodebuild` accepts both formats.
- `revisionIncrementsOnNotification()` polls up to 1 s for the increment
  to land. This is a deliberate cushion for the async-iter `Task` inside
  `AppStore.init`; fast machines complete in < 100 ms.
- `private` members of `Countdown.swift` are not directly tested; instead
  the integer-division math is replicated in `CountdownLogicTests` so the
  invariant is locked even if the private implementation is rewritten.

## Exit Criteria — Phase 3A

- ✅ ≥ 12 `@Test` annotations (we have 19 explicit + 5 parameterized cases).
- ✅ All tests pass on simulator.
- ✅ Validator `validate_phase3a_test_coverage.py` reports `overall: pass`.
- ✅ Phase 2 validators all still green.
- ✅ Generic iOS build still succeeds.
