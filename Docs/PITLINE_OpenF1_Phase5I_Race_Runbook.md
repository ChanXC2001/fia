# PITLINE OpenF1 Phase 5I — Real Live Race Runbook

This runbook turns the Phase 5G/5H plumbing into a real-time race-day capture
against an OpenF1 Sponsor account.

## What 5I added on top of 5A–5H

- `.env.openf1` is filled with real Sponsor credentials (mode 600, gitignored).
- `paho-mqtt 2.1.0` installed in the local Python.
- `Scripts/openf1_live_gateway.py` patched so `--duration` exits cleanly
  even when no MQTT messages arrive, and a `--token-refresh` interval
  proactively re-issues the OAuth token + reconnects (default 50 min,
  below the 1 h TTL).
- `Scripts/serve_pitline_live_state.py` switched to `HTTP/1.1` with
  `Transfer-Encoding: chunked` + CRLF SSE framing + 15 s `: keepalive`.
  This is what makes `URLSession.bytes(from:)` actually stream events on
  iOS (the previous HTTP/1.0 + connection-close framing buffered the
  whole response and never yielded).
- `PITLINE/Data/PitlineLiveAPIRepository.swift` SSE consumer now emits on
  every `data:` line instead of waiting for the trailing blank-line
  terminator (`URLSession.AsyncLineSequence` does not reliably surface
  it). One PITLINE SSE event = one full-state JSON in one `data:` line,
  so this is safe.
- `PITLINE/Data/PitlineLiveStore.swift` adds `os.Logger(subsystem:
  com.xc.PITLINE, category: live-store)` `APPLY-OK` / `APPLY-ERR`
  entries so future debugging does not need source edits.

## Hard prerequisites

- OpenF1 Sponsor subscription (€9.90 / month). Free tier exposes only
  historical data and cannot reach the MQTT live broker.
- `.env.openf1` present at repo root, mode 600, with `OPENF1_USERNAME`
  and `OPENF1_PASSWORD`. Gitignored.
- `paho-mqtt` available to the local `python3`.
- Live window for the target session is currently open. OpenF1 defines
  "live" as **30 min before session start to 30 min after session end**.

## Pre-flight (≤ 1 min, anytime)

```bash
cd /Users/xc/Desktop/PITLINE3/PITLINE

# 1. Sponsor token issuance
python3 Scripts/verify_openf1_auth.py

# 2. paho-mqtt importable
python3 -c "import paho.mqtt.client as m; print('paho-mqtt', getattr(m, 'CallbackAPIVersion', 'legacy'))"

# 3. What session is currently live or next
python3 -c "
import urllib.request, json
url = 'https://api.openf1.org/v1/sessions?session_key=latest'
with urllib.request.urlopen(url, timeout=10) as r:
    s = json.load(r)[0]
print(f\"latest: {s['session_name']} {s['country_name']} {s['date_start']} -> {s['date_end']}\")
"
```

A pass on all three is the green light. If `verify_openf1_auth.py`
fails, recheck `.env.openf1`. If paho-mqtt fails, install with
`python3 -m pip install --user paho-mqtt`.

## Race-day capture (run at T-30 min through end of session)

Open three terminals at the repo root.

### Terminal 1 — MQTT capture (long-lived)

```bash
python3 Scripts/openf1_live_gateway.py \
  --output DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson \
  --duration 14400        # 4 h cap; race + buffer + warmup
```

`--duration 14400` means it self-terminates after 4 h even if
nothing happens. Token refresh fires automatically every 50 min.

The file `DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson`
will grow as messages arrive. It is gitignored.

### Terminal 2 — Accumulator (loops, re-runs on new messages)

```bash
while true; do
  python3 Scripts/accumulate_openf1_live_state.py \
    --input DataSeeds/openf1/live/runtime/openf1_live_messages.ndjson \
    --seed-state DataSeeds/openf1/live/samples/PitlineLiveState.sample.json \
    --output DataSeeds/openf1/live/runtime/PitlineLiveState.current.json \
    >/dev/null 2>&1
  sleep 2
done
```

The `--seed-state` is critical — it provides race identity (year, round,
raceId, name) that the iOS Codable model treats as required. Without it,
JSON decode fails and the app falls back to the bundled `MockData.json`
liveRace fixture.

The accumulator is idempotent and cheap. Re-running every 2 s on the
ever-growing NDJSON keeps the runtime state fresh.

### Terminal 3 — App-facing API server (long-lived)

```bash
python3 Scripts/serve_pitline_live_state.py \
  --state DataSeeds/openf1/live/runtime/PitlineLiveState.current.json \
  --host 127.0.0.1 \
  --port 8765
```

Confirm with `curl -s http://127.0.0.1:8765/health` — should report
`stateExists: true` and `stateFreshnessSeconds < 30` once the
accumulator has processed any message.

## Launch the app

```bash
SIMCTL_CHILD_PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765 \
xcrun simctl launch --terminate-running-process \
  5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 com.xc.PITLINE
```

Or via Xcode: edit the `PITLINE` scheme → Run → Arguments → Environment
Variables, add `PITLINE_LIVE_API_BASE_URL` = `http://127.0.0.1:8765`.

### What you should see

- Dashboard live entry label: `Live API 比赛中心` (was `实时比赛中心`).
- LAP counter mirrors the live race lap, not the bundled fixture's lap 41.
- Tap into LiveRaceScreen → connection banner reads
  `Live API 实时流` (SSE) or `Live API 轮询` (polling fallback).
- Race control events, weather tile, and standings update in near real time
  (~3 s latency from OpenF1).

## Live verification

```bash
xcrun simctl spawn 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 \
  log show --last 30s --predicate 'subsystem == "com.xc.PITLINE"' 2>&1 \
  | grep -i 'live-store'
```

Expected: a recent `APPLY-OK transport=serverSentEvents lap=<N> raceId=<id>`
line. `APPLY-ERR` lines indicate decode or transport failure — investigate
the runtime JSON shape before opening the app again.

## Automatic mode (orchestrator)

For zero-touch capture across the season, run the orchestrator instead of
the three-terminal flow:

```bash
python3 Scripts/pitline_live_auto.py auto
```

It probes OpenF1 every 30 s for the current race weekend's session
schedule and:

| Decision | Action |
|---|---|
| Inside any session's [start − 30 min, end + 30 min] window | Spawn the gateway + run accumulator every 3 s + keep the API server up |
| Outside any live window | Stop the gateway, archive the captured NDJSON to `DataSeeds/openf1/live/archive/<session_key>/`, leave runtime state file frozen |

The iOS app sees a continuous `Live API` source: real-time during the
race, frozen-at-final-frame replay between races. Status label
distinguishes them (`实时比赛中` vs `实时回放`).

### Schedule + cadence

The orchestrator picks the next session out of the current weekend's
five-session schedule (P1, Sprint Quali, Sprint, Quali, Race) using
`/v1/sessions?meeting_key=latest`. It honors all five — not just Race.

**Three-state schedule:**

```
       T-10min                T-0                 T_end                T_end+30min
─────────┬──────────────────────┬───────────────────┬─────────────────────┬─────────
   IDLE  │      PRE_LIVE        │       LIVE        │       LIVE          │   IDLE
 nothing │  gateway on,         │  gateway on,      │  gateway on,        │ gateway off,
         │  accumulator         │  accumulator      │  accumulator        │ archive ndjson,
         │  every 2 min         │  every 30 s       │  every 30 s         │ runtime state
         │                      │  (full speed)     │  (post-session      │ frozen → app
         │                      │                   │   cooldown)         │ shows replay
```

`PRE_LIVE` exists so the gateway is already connected and the iOS app
sees a fresh frame when the lights go out, without burning the host CPU
during the warmup. `LIVE` covers actual session time plus a 30 min
buffer so cooldown laps and post-race radio are captured.

**Adaptive probe cadence** keeps idle weeks cheap. Between Miami and
Canada there is a 19-day gap; the orchestrator wakes itself at:

| Gap to next live window | Probe interval |
|---|---|
| Inside `LIVE` window | 30 s |
| Inside `PRE_LIVE` window | 60 s (accumulator throttled to every 2 min) |
| ≤ 2 h | 60 s |
| ≤ 24 h | 5 min |
| > 24 h | 30 min |

That works out to ≈ 900 OpenF1 schedule probes during a 19-day idle
gap, instead of 55 000 if it polled every 30 s. CPU and network both
stay near zero between race weekends.

### Per-session data coverage

OpenF1 carries different topics on different session types. The iOS
Live UI degrades gracefully:

| Endpoint / topic | Practice | Sprint Quali | Sprint | Quali | Race |
|---|---|---|---|---|---|
| `laps` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `weather` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `race_control` (flags, SC, incidents) | ✅ | ✅ | ✅ | ✅ | ✅ |
| `stints` (tyre compound) | ✅ | ✅ | ✅ | ✅ | ✅ |
| `intervals` (gap to leader) | ❌ | ❌ | ✅ | ❌ | ✅ |
| `championship_drivers/teams` | ❌ | ❌ | ❌ | ❌ | ✅ |
| `overtakes` | ❌ | ❌ | ✅ | ❌ | ✅ |

Practice and Qualifying have no "leader" concept, so the LiveRaceScreen
falls back to lap-time-based ordering for those sessions. Race and Sprint
get the full leader/intervals UI.

### Subcommands

```bash
python3 Scripts/pitline_live_auto.py auto       # default, long-running
python3 Scripts/pitline_live_auto.py probe      # one-shot: print current decision + next live window
python3 Scripts/pitline_live_auto.py status     # is the orchestrator running? is the server reachable?
python3 Scripts/pitline_live_auto.py replay 11280              # load the latest NDJSON archived under session_key 11280
python3 Scripts/pitline_live_auto.py replay path/to/file.ndjson # explicit NDJSON path
```

`replay` writes the chosen NDJSON to the runtime path and re-runs the
accumulator, so the next `/live/current` (or SSE event) the app fetches
shows that race's final state. Useful for showing any past captured GP
in the same Live UI surface.

### LaunchAgent (boot-time auto-start, optional)

A per-user LaunchAgent template lives at:

```text
Scripts/launchd/com.xc.pitline.live.plist
Scripts/launchd/install_pitline_live.sh
```

Install:

```bash
./Scripts/launchd/install_pitline_live.sh install
```

This copies the plist to `~/Library/LaunchAgents/`, calls
`launchctl bootstrap gui/<uid>`, and starts the orchestrator
immediately. It will then auto-start on every login and auto-restart
on crash (with a 30 s throttle).

Other commands:

```bash
./Scripts/launchd/install_pitline_live.sh status     # launchctl print + tail logs
./Scripts/launchd/install_pitline_live.sh reload     # picks up plist edits
./Scripts/launchd/install_pitline_live.sh uninstall  # bootout + remove plist
```

LaunchAgent stdout/stderr go to:

```text
DataSeeds/openf1/live/runtime/launchd.stdout.log
DataSeeds/openf1/live/runtime/launchd.stderr.log
```

Both are gitignored. The orchestrator's own structured event log is at:

```text
DataSeeds/openf1/live/runtime/pitline_live_auto.log
```

### Canada readiness guard

Canada 2026 race-scoped Live depends on OpenF1 session `11291`
mapping to PITLINE race id `canada`. When no harvested archive seed
exists for that session yet, `pitline_live_auto.py` now materializes a
dynamic seed from local OpenF1 metadata plus the generated 2026 app
snapshot instead of falling back to the bundled Japan sample seed. The
seed resolver first uses OpenF1 `meetingKey` to bind to the local race
identity, then falls back to exact session/race start matching. That
keeps archive replay scoped correctly when OpenF1 revises a session
start after the static PITLINE calendar was generated.

Dry-run the Canada path without network access:

```bash
python3 Scripts/validate_canada_live_readiness.py
```

The validator proves this chain:

```text
OpenF1 session_key 11291
-> dynamic seed raceId=canada, meetingKey=1285, sessionKey=11291
-> synthetic MQTT NDJSON accepted by accumulator
-> PitlineLiveState.current.json raceId=canada, totalLaps=70
-> app-facing payload openF1Direct=false
```

Manual seed inspection:

```bash
python3 Scripts/pitline_live_auto.py seed 11291 --output /private/tmp/pitline_canada_seed.json
```

## Teardown

`Ctrl-C` in each terminal. The gateway flushes a `gateway_stopped`
event into the NDJSON. The accumulator and server exit immediately.

Optionally clear runtime artifacts (still gitignored):

```bash
rm -rf DataSeeds/openf1/live/runtime/*
```

## Security boundary (unchanged from 5G)

- OpenF1 credentials never leave `.env.openf1`. They are not embedded
  in the iOS app, the SQLite archive, or any committed JSON.
- The iOS app only knows `PITLINE_LIVE_API_BASE_URL`. It does not know
  the OpenF1 host, MQTT topics, or token endpoint.
- Runtime NDJSON capture and live state JSON live under
  `DataSeeds/openf1/live/runtime/`, which is gitignored.

## Known iOS 26.4 simulator quirks (not blockers)

- `os_log` messages can show `<compose failure [shared UUID]>` in
  `simctl log show`. The actual entries do reach the unified log;
  filtering by `subsystem == "com.xc.PITLINE"` returns the
  composed text. This is a simulator infrastructure issue, not an
  app bug.

## Miami GP 2026 timing reference

- Race session_key: 11280
- Meeting key: 1284
- PITLINE race id: `miami`
- Current OpenF1 Race start: 2026-05-03 17:00 UTC
- Current OpenF1 Race end: 2026-05-03 19:00 UTC
- Note: Phase 5J-1 reconciles PITLINE schedule seeds to this OpenF1
  instant. Race-scoped replay also uses `meetingKey=1284` to bind the
  refreshed OpenF1 archive to `miami`.

## Canada GP 2026 timing reference

- Race session_key: 11291
- Meeting key: 1285
- PITLINE race id: `canada`
- Window opens: 2026-05-24 19:50 UTC (北京时间 5/25 03:50)
- Race start: 2026-05-24 20:00 UTC (北京时间 5/25 04:00)
- Race end: 2026-05-24 22:00 UTC
- Window closes: 2026-05-24 22:30 UTC
