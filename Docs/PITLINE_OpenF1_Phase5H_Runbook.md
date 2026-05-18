# PITLINE OpenF1 Phase 5H Runbook

Phase 5H proves that PITLINE's live UI can consume runtime-shaped OpenF1 live state through the app-facing PITLINE API boundary.

The iOS app still does not know OpenF1 credentials, MQTT topics, token endpoints, or raw OpenF1 captures.

## Runtime Flow

```text
OpenF1 MQTT
  -> Scripts/openf1_live_gateway.py
  -> DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson
  -> Scripts/accumulate_openf1_live_state.py
  -> DataSeeds/openf1/live/runtime/PitlineLiveState.current.json
  -> Scripts/serve_pitline_live_state.py
  -> PITLINE_LIVE_API_BASE_URL
  -> PitlineLiveStore
  -> Dashboard + LiveRaceScreen
```

## Recommended Modes

Use replay mode for deterministic validation:

```bash
python3 Scripts/run_phase5h_live_ui_smoke.py \
  --mode replay \
  --runtime-dir /private/tmp/pitline_phase5h \
  --report /private/tmp/pitline_phase5h/Phase5HLiveUiSmoke.report.json
```

Replay mode copies the sample OpenF1 NDJSON into a runtime path, accumulates it as `mqtt-runtime-ndjson`, and builds an app-facing `pitline-live-api-v0` payload with race status `live`.

Use runtime mode after a real capture already exists:

```bash
python3 Scripts/run_phase5h_live_ui_smoke.py --mode runtime
```

Use capture mode only when local OpenF1 credentials, network access, and the optional `paho-mqtt` dependency are available:

```bash
python3 Scripts/run_phase5h_live_ui_smoke.py \
  --mode capture \
  --capture-duration 45
```

## App Launch

Start the app-facing API:

```bash
python3 Scripts/serve_pitline_live_state.py \
  --state DataSeeds/openf1/live/runtime/PitlineLiveState.current.json \
  --host 127.0.0.1 \
  --port 8765
```

Launch PITLINE with:

```text
PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765
```

Expected UI:

- Dashboard entry: `Live API 比赛中心`
- Live screen title: `实时 Live`
- Connection banner: `Live API 实时流` when SSE is active, or `Live API 轮询` if polling fallback takes over
- Telemetry grid: flag state, data age, air temperature, and track temperature
- Event timeline: latest race control event plus system/weather events

## Validation

Run:

```bash
python3 Scripts/validate_phase5h_runtime_live_ui.py
```

Then compile:

```bash
xcodebuild -project PITLINE.xcodeproj \
  -scheme PITLINE \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/PITLINE_DerivedData \
  build-for-testing \
  CODE_SIGNING_ALLOWED=NO
```

Simulator proof should capture Dashboard and LiveRaceScreen screenshots with `PITLINE_LIVE_API_BASE_URL` set. If simulator access is blocked by the execution environment, keep the static validator, local smoke report, and Xcode build result as the current evidence boundary.
