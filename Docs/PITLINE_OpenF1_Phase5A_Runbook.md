# PITLINE OpenF1 Phase 5A Runbook

## Goal

Phase 5A prepares PITLINE for OpenF1 without leaking paid-account credentials into the iOS app.

OpenF1 is useful for:

- 2023-present detailed sessions.
- Live session state, race control, intervals, weather, and timing-adjacent data.
- High-frequency telemetry-adjacent feeds such as car data and location, if routed through a cache or backend.

OpenF1 should not replace PITLINE's existing 2020-present archive. The local SQLite archive remains the app's stable read model for historical seasons, standings, race results, driver pages, team pages, and circuit pages.

## Official Docs Summary

- Historical OpenF1 data is available from 2023 onward.
- Historical REST requests can be made without authentication.
- Paid/supporter access enables real-time data, higher rate limits, REST auth, MQTT, and WebSocket access.
- Auth uses `POST https://api.openf1.org/token` with `application/x-www-form-urlencoded` `username` and `password`.
- The token response includes `access_token`, `expires_in`, and `token_type`. Tokens expire after about 1 hour.
- Authenticated REST calls use `Authorization: Bearer <token>`.
- MQTT uses `mqtt.openf1.org:8883`; MQTT over WebSocket uses `wss://mqtt.openf1.org:8084/mqtt`.
- For MQTT/WebSocket, the OAuth2 access token is used as the password.
- OpenF1 recommends MQTT/WebSocket for live data instead of constant REST polling.

## Security Boundary

Do not put OpenF1 username, password, or access tokens in:

- Swift source files.
- `PITLINE/Resources`.
- SQLite seed files.
- Git-tracked JSON files.
- Xcode build settings committed to the repository.

For local ETL and verification, use:

```text
.env.openf1
```

This file is ignored by git. The tracked template is:

```text
.env.openf1.example
```

## Local Setup

Create the local credential file:

```bash
cp .env.openf1.example .env.openf1
```

Fill:

```text
OPENF1_USERNAME=your-openf1-username-or-email
OPENF1_PASSWORD=your-openf1-password
```

Then verify:

```bash
python3 Scripts/verify_openf1_auth.py
```

The verifier obtains a token and performs a small authenticated REST request. It prints token type, expiry, and row count, but never prints the token or password.

## PITLINE Integration Plan

Recommended data path:

```text
OpenF1 REST / MQTT / WSS
        |
        v
Scripts/openf1_client.py or future backend worker
        |
        v
cache / normalized seed JSON / SQLite import
        |
        v
PitlineArchive.sqlite / optional PitlineCache.sqlite
        |
        v
PitlineRepositoryProtocol
        |
        v
SwiftUI screens
```

The iOS app should read normalized data through repository APIs. SwiftUI screens should not know whether an item came from Formula1.com seeds, OpenF1 REST, OpenF1 live streaming, or a manual correction.

## Endpoint Priority For PITLINE

Recommended first batch:

- `v1/meetings`: bridge OpenF1 meeting keys to PITLINE race weekends.
- `v1/sessions`: bridge session keys to PITLINE sessions and structured times.
- `v1/drivers`: cross-check driver numbers, acronyms, team names, team colors, and headshot URLs.
- `v1/session_result`: post-session classification where available.
- `v1/starting_grid`: qualifying/grid display.
- `v1/race_control`: flags, safety car, penalties, and incident timeline.
- `v1/weather`: live and session-level conditions.
- `v1/intervals` and `v1/position`: live race state.

Defer:

- `v1/car_data` and `v1/location`, because their sampling rate is high and they should be aggregated before app display.
- `v1/team_radio`, because audio links require separate product, rights, and UX decisions.

## Commands

Static config validation:

```bash
python3 Scripts/validate_openf1_config.py
```

Credential verification after `.env.openf1` is filled:

```bash
python3 Scripts/verify_openf1_auth.py
```

Optional default endpoint override:

```bash
python3 Scripts/verify_openf1_auth.py --endpoint v1/sessions --year 2026
```

## Implementation Notes

`Scripts/openf1_client.py` is intentionally small and standard-library only. It handles:

- Loading `.env.openf1`.
- OAuth2 token exchange.
- Bearer-token REST requests.
- Error reporting without printing secrets.

The next implementation phase should add OpenF1 DTO decoders and normalized import files before any SwiftUI screen consumes live data.
