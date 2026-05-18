# PITLINE OpenF1 Phase 5F Runbook

## Goal

Phase 5F adds the Swift-side decoding and repository boundary for the Phase 5E-C `pitline-live-api-v0` payload.

This phase does not make SwiftUI call OpenF1. The app still does not know about OpenF1 MQTT topics, OAuth tokens, usernames, passwords, or raw runtime captures.

Note: Phase 5G now supersedes this phase's "no UI consumption" boundary by wiring the app-facing live API into Dashboard and LiveRaceScreen. The OpenF1 security boundary remains unchanged.

## Architecture

```text
OpenF1 MQTT
        |
        v
PITLINE backend/live scripts
        |
        v
PitlineLiveState.current.json
        |
        v
serve_pitline_live_state.py
        |
        v
pitline-live-api-v0
        |
        v
PitlineLiveAPIState + PitlineLiveStateProviding
```

## Swift Scope

Implemented in Phase 5F:

- `PITLINE/Models/PitlineLiveAPIModels.swift`
  - `PitlineLiveAPIState`
  - typed race, clock, flag, event tone, driver, event, weather, and capability fields
  - `activitySummary` seam for future ActivityKit planning
- `PITLINE/Data/PitlineLiveAPIRepository.swift`
  - `PitlineLiveStateProviding`
  - `PitlineLiveAPIClient`
  - `PitlineLiveFileRepository`
  - `PitlineLiveAPIConfiguration`
- `PITLINETests/PitlineLiveAPITests.swift`
  - decodes `PitlineLiveApi.current.sample.json`
  - locks the dev-only `PITLINE_LIVE_API_BASE_URL` configuration seam

No UI screen consumes the live API in this phase. `LiveRaceSheet` still reads the existing snapshot fixture until the live adapter is explicitly wired in a later phase.

## Dev Configuration

The network client is intentionally opt-in for local development:

```text
PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765
```

`PitlineLiveAPIConfiguration.developmentClient()` only returns a client in `DEBUG` builds and only when that environment variable is present.

## Verification

Run the Phase 5F static validation:

```bash
python3 Scripts/validate_phase5f_live_api_swift.py
```

Run the focused Swift tests:

```bash
xcodebuild test \
  -project PITLINE.xcodeproj \
  -scheme PITLINE \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:PITLINETests/PitlineLiveAPIModelTests
```

Run a compile-only build when simulator execution is not needed:

```bash
xcodebuild -project PITLINE.xcodeproj \
  -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData \
  build CODE_SIGNING_ALLOWED=NO
```

## Next Phase

Phase 5G can wire a dev-only live state loader into `AppStore` or `LiveRaceSheet`. That should stay behind an explicit flag until the current-state refresh cadence, offline fallback, and ActivityKit mapping are stable.
