# PITLINE OpenF1 Phase 5E Runbook

## Goal

Phase 5E adds the first live-data boundary for PITLINE without changing the iOS app into an OpenF1 client.

OpenF1 offers authenticated live access through MQTT and MQTT over WebSocket. For PITLINE, the correct product boundary is:

```text
OpenF1 MQTT
        |
        v
PITLINE backend/live worker
        |
        v
Ignored raw NDJSON runtime capture
        |
        v
PitlineLiveState normalized state
        |
        v
Future LocalRepository/live repository surface
```

SwiftUI must not call OpenF1 directly. The app should consume PITLINE-owned live state later, with the same model discipline used by the archive pipeline.

## Why MQTT First

OpenF1 documents MQTT and WebSocket as the recommended real-time transports. MQTT is the better upstream choice for PITLINE because the live connection should be owned by a backend or local worker, not by the iOS client. WebSocket remains useful only if a browser client needs to subscribe directly to MQTT-over-WSS.

The iOS app-facing transport is a separate decision. After Phase 5E, a PITLINE backend can expose a compact API, Server-Sent Events, WebSocket, or push/ActivityKit updates derived from `PitlineLiveState`.

## Phase 5E-A Scope

Implemented in Phase 5E-A:

- `Scripts/openf1_live_gateway.py`
  - Obtains an OAuth2 token through `Scripts/openf1_client.py`.
  - Connects to `mqtt.openf1.org:8883` with TLS.
  - Subscribes to PITLINE live-state topics.
  - Writes raw messages to an ignored NDJSON runtime path.
- `Scripts/build_openf1_live_state_sample.py`
  - Builds a deterministic `PitlineLiveState` fixture from the bundled SQLite archive.
  - Uses the 2026 Japan race by default.
- `Scripts/validate_openf1_live_gateway.py`
  - Verifies the gateway, sample schema, documentation, manifest, and credential boundary.
- `DataSeeds/openf1/live/samples/PitlineLiveState.sample.json`
  - Generated deterministic sample for future model work.

## Phase 5E-B Scope

Implemented in Phase 5E-B:

- `Scripts/accumulate_openf1_live_state.py`
  - Reads gateway-style OpenF1 MQTT NDJSON rows.
  - Filters messages by `meeting_key` and `session_key`.
  - Accumulates position, interval, lap, stint, pit, weather, and race-control messages.
  - Emits a rolling `PitlineLiveState.current.json` shape owned by PITLINE.
- `DataSeeds/openf1/live/samples/openf1_live_messages.sample.ndjson`
  - Deterministic replay fixture that mirrors the gateway row format.
- `DataSeeds/openf1/live/samples/PitlineLiveState.current.sample.json`
  - Generated current-state example: 2026 Japan replay, lap 12, yellow flag, top-five running order.
- `Scripts/validate_openf1_live_accumulator.py`
  - Verifies current-state shape, session filtering, security boundaries, and manifest/runbook coverage.

## Phase 5E-C Scope

Implemented in Phase 5E-C:

- `Scripts/serve_pitline_live_state.py`
  - Serves `PitlineLiveState.current.json` through a PITLINE-owned local/backend API.
  - Provides `/health`, `/live/current`, `/live/events`, and `/live/stream`.
  - Supports a deterministic `--emit-sample` mode for CI and review.
- `DataSeeds/openf1/live/samples/PitlineLiveApi.current.sample.json`
  - Compact app-facing payload for future SwiftUI repository adapters and ActivityKit planning.
  - Hides OpenF1 topics, credentials, MQTT host names, and raw runtime capture details.
- `Scripts/validate_openf1_live_api_boundary.py`
  - Verifies the app-facing API sample, endpoint contract, manifest/runbook coverage, and app credential boundary.

Deferred:

- Direct SwiftUI live refresh.
- ActivityKit / Live Activity extension.
- High-frequency `car_data` and `location` rendering.
- Team radio audio.
- Production deployment of a long-running live API or push service.
- Full race-clock reconciliation from all OpenF1 timing topics.

## Commands

Build the local normalized sample:

```bash
python3 Scripts/build_openf1_live_state_sample.py --year 2026 --race-id japan
```

Validate Phase 5E:

```bash
python3 Scripts/validate_openf1_live_gateway.py
```

Build deterministic current-state replay:

```bash
python3 Scripts/accumulate_openf1_live_state.py \
  --input DataSeeds/openf1/live/samples/openf1_live_messages.sample.ndjson \
  --seed-state DataSeeds/openf1/live/samples/PitlineLiveState.sample.json \
  --output DataSeeds/openf1/live/samples/PitlineLiveState.current.sample.json \
  --generated-at 2026-03-29T05:16:20Z \
  --now 2026-03-29T05:16:20Z
```

Validate the Phase 5E-B accumulator:

```bash
python3 Scripts/validate_openf1_live_accumulator.py
```

Build deterministic app-facing API payload:

```bash
python3 Scripts/serve_pitline_live_state.py \
  --state DataSeeds/openf1/live/samples/PitlineLiveState.current.sample.json \
  --emit-sample \
  --output DataSeeds/openf1/live/samples/PitlineLiveApi.current.sample.json \
  --generated-at 2026-03-29T05:16:30Z
```

Validate the Phase 5E-C app boundary:

```bash
python3 Scripts/validate_openf1_live_api_boundary.py
```

Optional live capture, only from a backend/local Python environment with `paho-mqtt` installed and `.env.openf1` present:

```bash
python3 Scripts/openf1_live_gateway.py --duration 300
```

The live capture command writes to:

```text
DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson
```

That runtime directory is ignored by git and should not be bundled into the app.

After a runtime capture exists, build the runtime current state with:

```bash
python3 Scripts/accumulate_openf1_live_state.py \
  --input DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson \
  --output DataSeeds/openf1/live/runtime/PitlineLiveState.current.json
```

`PitlineLiveState.current.json` is still backend/local runtime output. It is the source artifact a future PITLINE backend, SSE/WebSocket endpoint, ActivityKit updater, or repository adapter can consume.

For real races, pass `--meeting-key` and `--session-key` if the runtime file contains multiple sessions. Pass `--seed-state` only when you intentionally want to preload race identity and driver/team names from a PITLINE seed.

Serve runtime current state locally:

```bash
python3 Scripts/serve_pitline_live_state.py \
  --state DataSeeds/openf1/live/runtime/PitlineLiveState.current.json \
  --host 127.0.0.1 \
  --port 8765
```

Available local endpoints:

```text
GET /health
GET /live/current
GET /live/events
GET /live/stream
```

`/live/current` is the conservative first SwiftUI integration target. `/live/stream` uses Server-Sent Events and can be used by a backend bridge or future app-facing service. This adapter does not expose OpenF1 topics, tokens, usernames, passwords, MQTT host names, or raw capture rows.

## Security Rules

- Keep `.env.openf1` local and ignored.
- Do not write OpenF1 passwords, access tokens, or raw runtime messages into Swift files, bundle resources, SQLite seeds, or tracked JSON fixtures.
- Do not print the access token in logs.
- Treat `DataSeeds/openf1/live/runtime/` as disposable backend capture output.
- Keep the iOS app on the PITLINE repository/model boundary.

## Live State Contract

The Phase 5E sample uses:

```text
schemaVersion = pitline-live-state-v0
source.recommendedUpstreamTransport = mqtt
source.kind = openf1-archive-replay | openf1-live-accumulator
race.status = archiveReplay | liveReplay | live
clock.state = running | chequered | unknown
clock.flagState = GREEN | YELLOW | RED | null
standings[] = current ordered driver state
raceControl.latestEvent = most recent meaningful race-control event
weather = compact weather summary or latest live weather point
```

The Phase 5E-C app-facing payload uses:

```text
schemaVersion = pitline-live-api-v0
source.kind = pitline-live-api-adapter
source.openF1Direct = false
race = compact race identity
clock = lap, total laps, flag, freshness
leader = compact current leader
topStandings[] = compact app-facing rows
latestEvent = structured latest event
weather = compact latest weather
capabilities = polling/SSE support flags
```

This is intentionally close to the future ActivityKit content state: identity, clock, leader, ordered positions, race-control state, weather summary, and freshness.

## Next Phase

Phase 5F should add the Swift-side repository adapter and model decoding for `pitline-live-api-v0`, still behind a local/dev configuration flag. ActivityKit should wait until that Swift contract is stable.
