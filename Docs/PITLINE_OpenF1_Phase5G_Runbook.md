# PITLINE OpenF1 Phase 5G Runbook

Phase 5G connects the app-facing live API to PITLINE's SwiftUI live race surfaces.

The recommended architecture is:

```text
OpenF1 MQTT/authenticated data
  -> PITLINE live gateway / accumulator
  -> PITLINE app-facing API
     - GET /live/current
     - GET /live/events
     - GET /live/stream
  -> iOS PitlineLiveStore
  -> Dashboard + LiveRaceScreen
```

## Security Boundary

The iOS app must not contain OpenF1 credentials, MQTT topics, OpenF1 token endpoints, or direct OpenF1 hosts. The app only knows the PITLINE app-facing base URL through the debug environment key:

```text
PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765
```

If that key is missing, `PitlineLiveStore` stays disabled and UI falls back to the bundled snapshot live race fixture.

## Swift Flow

- `PitlineLiveAPIClient` can read `/live/current` and consume `/live/stream` Server-Sent Events.
- `PitlineLiveStore` starts from `RootShell`, consumes SSE first, and falls back to polling `/live/current`.
- `PitlineLiveDisplayMapper` maps `PitlineLiveAPIState` into the existing `LiveRace` UI model so current components keep working.
- `DashboardScreen` uses live state for the live entry label and styling.
- `LiveRaceScreen` shows connection status, race hero, standings, telemetry tiles, and event timeline from live API state when available.

## Local Smoke

Start the local app-facing API from the project root:

```bash
python3 Scripts/serve_pitline_live_state.py \
  --state DataSeeds/openf1/live/samples/PitlineLiveState.current.sample.json \
  --host 127.0.0.1 \
  --port 8765
```

Then launch the app with:

```text
PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765
```

Expected UI behavior:

- Dashboard live entry reads `Live API 比赛中心`.
- Live screen title reads `实时 Live`.
- The connection banner reads `Live API 实时流` when SSE is active, or `Live API 轮询` when fallback polling is active.
- The telemetry grid shows flag state, data freshness, air temperature, and track temperature.
- If the server is stopped, the latest live frame remains visible and the banner moves into a failed/stale state.

## Verification

Run the phase validator:

```bash
python3 Scripts/validate_phase5g_live_ui.py
```

Compile app and test targets:

```bash
xcodebuild -project PITLINE.xcodeproj \
  -scheme PITLINE \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/PITLINE_DerivedData \
  build-for-testing \
  CODE_SIGNING_ALLOWED=NO
```

Run focused tests when simulator access is available:

```bash
xcodebuild test -project PITLINE.xcodeproj \
  -scheme PITLINE \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:PITLINETests/PitlineLiveAPIModelTests \
  CODE_SIGNING_ALLOWED=NO
```

## Next Phase

Phase 5H should use a real live weekend session against the same iOS boundary:

- run the OpenF1 accumulator with credentials outside the app;
- serve the resulting runtime state through the PITLINE live API;
- launch PITLINE with `PITLINE_LIVE_API_BASE_URL`;
- capture simulator screenshots for Dashboard and LiveRaceScreen;
- only after this is stable, consider ActivityKit contracts.
