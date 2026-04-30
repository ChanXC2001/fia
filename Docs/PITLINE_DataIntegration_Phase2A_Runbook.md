# PITLINE Data Integration Phase 2A Runbook

## Goal

Phase 2A wires the validated generated 2026 snapshot into the app repository
layer without changing the repository public API or removing the legacy mock
fixture.

The runtime loading order is:

1. `PITLINE/Resources/PitlineSnapshot.2026.json`
2. `PITLINE/Resources/MockData.json`
3. Minimal in-memory repository fallback

## Scope

Changed app behavior:

- `LocalRepository` now prefers the generated app-bundle snapshot.
- `MockData.json` remains bundled and is still the first fallback.
- The repository API remains synchronous.

Not changed:

- No real API integration.
- No SQLite runtime integration.
- No model field changes.
- No WidgetKit Extension.
- No ActivityKit Extension.
- No third-party dependencies.
- No `.xcodeproj` edits.

## Inputs

```text
DataSeeds/build/PitlineSnapshot.2026.json
DataSeeds/build/PitlineDataQuality.2026.json
PITLINE/Resources/MockData.json
PITLINE/Data/Repository.swift
```

## App Resource

The generated 2026 snapshot is copied into:

```text
PITLINE/Resources/PitlineSnapshot.2026.json
```

The file should remain byte-for-byte identical to:

```text
DataSeeds/build/PitlineSnapshot.2026.json
```

## Repository Behavior

`LocalRepository.loadSnapshot()` attempts each bundle JSON resource in priority
order. Missing or failed resources are recorded as debug fallback reasons. The
app only uses `.repositoryFallback` when all bundled snapshot resources are
missing or fail to decode.

This keeps app screens isolated from JSON-specific details and preserves the
future path to a remote or SQLite-backed repository implementation.

## Verification Commands

Run the Phase 1E data quality gate:

```bash
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

Run the iOS build check from the Xcode project root:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

Confirm the generated resource is included in the built app bundle:

```bash
find /tmp/PITLINE_DerivedData -name 'PitlineSnapshot.2026.json' -print
```

## Phase 2B Recommendation

Phase 2B should run a simulator navigation sweep and fix only compatibility
issues caused by the generated 2026 IDs and richer data:

- Dashboard next race.
- Schedule list and race detail.
- Driver detail and team detail.
- Standings tabs.
- Widget preview defaults.
- Live race navigation.

Keep `MockData.json` until Phase 2B passes on device or simulator.
