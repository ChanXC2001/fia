# PITLINE OpenF1 Phase 5J — Archive-to-Product Hardening

## Phase 5J-1 Goal

Phase 5J-1 establishes a schedule time truth layer.

Once a PITLINE race weekend is linked to OpenF1 by `meetingKey` and
`sessionKey`, OpenF1 `v1/sessions` owns session start/end instants.
Formula1.com calendar data still owns public naming, round list, official
URLs, and broad weekend presentation.

## Why This Exists

Miami 2026 exposed the gap:

- PITLINE static race/session seeds still had Race at `2026-05-03T20:00:00Z`.
- OpenF1 current `sessions.2026.json` has Race at `2026-05-03T17:00:00Z`
  to `2026-05-03T19:00:00Z`.
- The app's clock-derived status could eventually mark the race done, but
  the seed archive still said Miami was `upcoming` and the Race session was
  `soon`.

That is unsafe for Schedule, Race Detail, countdowns, and race-scoped Live
replay. Phase 5J-1 makes this drift detectable and fixable.

## Commands

Refresh OpenF1 schedule metadata:

```bash
python3 Scripts/fetch_openf1_metadata.py --years 2026 --authenticated --skip-drivers --min-interval 0.4 --timeout 30
```

Detect schedule drift:

```bash
python3 Scripts/validate_openf1_schedule_drift.py --year 2026 --completed-before 2026-05-06T00:00:00Z
```

Apply OpenF1-derived session times and statuses:

```bash
python3 Scripts/validate_openf1_schedule_drift.py --year 2026 --completed-before 2026-05-06T00:00:00Z --apply
```

Rebuild app-facing resources:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
python3 Scripts/assemble_pitline_snapshot.py --year 2026
cp DataSeeds/build/PitlineArchive.seed.sqlite PITLINE/Resources/PitlineArchive.sqlite
cp DataSeeds/build/PitlineSnapshot.2026.json PITLINE/Resources/PitlineSnapshot.2026.json
```

Validate:

```bash
python3 Scripts/validate_openf1_schedule_drift.py --year 2026 --completed-before 2026-05-06T00:00:00Z --fail-on-drift
python3 Scripts/validate_openf1_session_details.py --years 2023-2026 --required-years 2026 --completed-before 2026-05-06T00:00:00Z
python3 Scripts/validate_2026_completed_openf1_archive.py --completed-before 2026-05-06T00:00:00Z
python3 Scripts/validate_pitline_data_quality.py --year 2026
python3 Scripts/validate_phase3b_sqlite_runtime.py
python3 Scripts/validate_phase2e_ui_time_surface.py
```

## Outputs

The drift report is written to:

```text
DataSeeds/openf1/openf1_schedule_drift.2026.json
```

The report preserves `preApplyChanges` when `--apply` is used, so the exact
fields changed by the reconciliation remain auditable.

## Phase 5J-1 Result

As of the 2026-05-06 refresh:

- Miami Race moved from `2026-05-03T20:00:00Z` to `2026-05-03T17:00:00Z`.
- Miami Race end moved from `2026-05-03T22:00:00Z` to `2026-05-03T19:00:00Z`.
- Miami race/session statuses are now `done`.
- 2026 `completedRounds` is now `4`.
- Canada remains the only `next` race.

## Boundary

The app still does not call OpenF1 directly. The reconciliation happens in
local DataSeeds and generated SQLite/snapshot resources. Live runtime remains
behind the PITLINE app-facing API boundary.

## Phase 5J-2 Goal

Phase 5J-2 turns the Phase 5J-1 manual steps into one local readiness gate.
It is the command to run before opening the app for a coming race weekend, and
again after a weekend finishes.

The gate:

- optionally refreshes OpenF1 meetings/sessions metadata;
- reconciles schedule drift into local season seeds when requested;
- rebuilds `PitlineArchive.seed.sqlite`;
- rebuilds `PitlineSnapshot.2026.json`;
- copies both generated resources into `PITLINE/Resources`;
- runs archive, time, live API, race-scoped Live UI, and Canada readiness
  validators;
- writes a machine-readable report for the run.

## Phase 5J-2 Commands

Use the deterministic local gate when OpenF1 metadata has already been
refreshed:

```bash
python3 Scripts/run_phase5j_openf1_readiness.py --year 2026 --apply-schedule-drift
```

Use the same gate with a fixed cutoff when validating a known point in time:

```bash
python3 Scripts/run_phase5j_openf1_readiness.py --year 2026 --completed-before 2026-05-06T00:00:00Z --apply-schedule-drift
```

Use the authenticated refresh path on your local Mac when `.env.openf1` is
available and you want the latest OpenF1 meetings/sessions before rebuilding:

```bash
python3 Scripts/run_phase5j_openf1_readiness.py --year 2026 --fetch-metadata --authenticated --apply-schedule-drift
```

For a read-only drift check that must fail instead of modifying seeds, omit
`--apply-schedule-drift`:

```bash
python3 Scripts/run_phase5j_openf1_readiness.py --year 2026
```

## Phase 5J-2 Outputs

The run report is written to:

```text
DataSeeds/openf1/phase5j_readiness.2026.json
```

The phase manifest is written to:

```text
DataSeeds/phase5j_openf1_manifest.json
```

The report records every command, return code, copied app resource, schedule
drift summary, and OpenF1 metadata freshness. The manifest is intentionally
small so future checks can read the latest Phase 5J readiness result quickly.

## Phase 5J-2 Result

As of the 2026-05-06 local gate:

- overall result is `pass`;
- schedule drift is `pass` with zero remaining changes;
- app resources were copied to `PITLINE/Resources/PitlineArchive.sqlite` and
  `PITLINE/Resources/PitlineSnapshot.2026.json`;
- Canada live readiness passed against race-scoped session key `11291`;
- live API boundary and Live UI validators passed with `openF1Direct: false`.

## Phase 5J-3 Goal

Phase 5J-3 adds a local Mac race-weekend operations preflight.

It validates the pieces that matter when you actually want to open the app and
watch live data:

- the next race and race session are race-scoped to local snapshot data;
- OpenF1 `session_key` and local `race_sessions.json` times match;
- the dynamic live seed can be materialized for the target race session;
- `.env.openf1` exists locally without being tracked;
- the LaunchAgent plist and install script exist;
- the installed LaunchAgent state can be inspected;
- the local app-facing Live API port and `/health` endpoint are checked;
- `pitline_live_auto.py status` reports stale PID files and recent heartbeat
  context instead of only saying alive/not alive.

## Phase 5J-3 Commands

Run the non-destructive preflight at any time:

```bash
python3 Scripts/validate_phase5j_race_weekend_ops.py --year 2026
```

Run a strict race-weekend gate when you expect the background service and app
API to be online:

```bash
python3 Scripts/validate_phase5j_race_weekend_ops.py --year 2026 --run-network-probe --require-launch-agent --require-live-api
```

Inspect or install the per-user LaunchAgent:

```bash
Scripts/launchd/install_pitline_live.sh status
Scripts/launchd/install_pitline_live.sh install
Scripts/launchd/install_pitline_live.sh reload
```

Inspect app-facing runtime status:

```bash
python3 Scripts/pitline_live_auto.py --host 127.0.0.1 --port 8765 status
curl http://127.0.0.1:8765/health
```

Inspect the local schedule decision without fetching OpenF1 network schedule:

```bash
python3 Scripts/pitline_live_auto.py probe
```

Run an explicit network schedule probe only when you intentionally want to
verify OpenF1 reachability from this Mac:

```bash
python3 Scripts/pitline_live_auto.py probe --network-schedule
```

Launch the app against the local Live API in debug runs:

```text
PITLINE_LIVE_API_BASE_URL=http://127.0.0.1:8765
```

## Phase 5J-3 Outputs

The operations report is written to:

```text
DataSeeds/openf1/phase5j_ops_readiness.2026.json
```

The phase manifest is written to:

```text
DataSeeds/phase5j_ops_manifest.json
```

## Phase 5J-3 Result

As of the 2026-05-06 preflight:

- overall result is `pass` in non-strict mode;
- Canada is the target race, with Race session key `11291`;
- Canada Race is planned for `2026-05-24T20:00:00Z` to
  `2026-05-24T22:00:00Z`;
- PRE_LIVE opens at `2026-05-24T19:50:00Z`;
- dynamic Canada seed generation passed with `raceId=canada`,
  `meetingKey=1285`, `sessionKey=11291`, and
  `raceSessionId=2026-canada-race`;
- `.env.openf1` is present locally and remains untracked;
- LaunchAgent plist is installed and `launchctl` reports it loaded;
- current local API health is still a warning: `127.0.0.1:8765` was not
  reachable from this preflight, and the PID file is stale.

For race day, the warning state should be cleared by reloading the LaunchAgent
and re-running the strict gate above.

## Phase 5J-4 Goal

Phase 5J-4 hardens the strict runtime health gate.

Phase 5J-3 exposed a false negative inside the Codex/macOS sandbox: launchd
reported the orchestrator as running and `lsof` showed the Live API listening
on `127.0.0.1:8765`, but direct socket and `/health` probes from the sandbox
returned `Operation not permitted`.

The fix is to distinguish real runtime failure from sandbox-localhost denial:

- `pitline_live_auto.py status` now reports `signalPermissionDenied` and does
  not mark the PID file stale when launchd owns the process but the sandbox
  blocks `os.kill(pid, 0)`;
- `pitline_live_auto.py status` reports server socket permission denial
  separately from a genuinely unreachable server;
- the operations gate now checks `lsof` listener evidence when local TCP probes
  are denied;
- strict mode can pass with `listener-fallback` /
  `sandbox-listener-runtime-fallback` while preserving the diagnostic in the
  report;
- a dedicated Phase 5J-4 wrapper writes a strict runtime health report and
  manifest.

## Phase 5J-4 Commands

Run the strict runtime health hardening gate:

```bash
python3 Scripts/validate_phase5j_runtime_health.py --year 2026
```

Inspect the lower-level strict operations gate:

```bash
python3 Scripts/validate_phase5j_race_weekend_ops.py --year 2026 --require-launch-agent --require-live-api
```

Confirm real local `/health` from a normal macOS shell:

```bash
curl http://127.0.0.1:8765/health
```

## Phase 5J-4 Outputs

The strict runtime health report is written to:

```text
DataSeeds/openf1/phase5j_runtime_health.2026.json
```

The strict runtime health manifest is written to:

```text
DataSeeds/phase5j_runtime_health_manifest.json
```

## Phase 5J-4 Result

As of the 2026-05-06 strict runtime gate:

- overall result is `pass`;
- blocker count is `0`;
- warning count is `0`;
- LaunchAgent is installed and loaded;
- orchestrator PID file is no longer marked stale;
- local Live API is listening on `127.0.0.1:8765`;
- Codex sandbox health checks use `sandbox-listener-runtime-fallback`;
- direct `/health` from an elevated/local shell returns `ok: true` and
  `openF1Direct: false`.

## Phase 5J-5 Goal

Phase 5J-5 adds a deterministic race-day drill.

It answers the practical question before Canada race day: if the app is opened
around the race window, do all local gates agree on when Live should wake up,
does the Live state stay scoped to Canada Race, and does the app-facing API
still hide OpenF1 internals?

The drill intentionally does not require live network access. It uses local
OpenF1 metadata and a synthetic Canada Race NDJSON stream that includes one
wrong-session message. The wrong-session row must be ignored by the accumulator
so an old or unrelated OpenF1 session cannot leak into the visible Live payload.

The drill validates:

- IDLE at `T-11min`;
- PRE_LIVE at `T-5min`;
- LIVE at `T+3min`;
- LIVE during the post-session close buffer at `end+15min`;
- IDLE after `end+30min`;
- Phase 5J-4 strict runtime health;
- dynamic Canada Race seed generation for `sessionKey=11291`;
- accumulator race-scoping with `acceptedMessages=6` and
  `ignoredMessages=1`;
- app-facing payload shape with `openF1Direct=false` and no raw OpenF1 topics.

The default live capture policy is deliberately conservative:

- outside the target Race window, the LaunchAgent uses local metadata only and
  keeps the MQTT gateway off;
- the default target is the actual `session_name=Race`, not Sprint rows that
  OpenF1 also labels with `session_type=Race`;
- from `T-10min` to race start, PRE_LIVE starts short capture pulses every
  two minutes;
- from race start through the `end+30min` close buffer, LIVE uses the normal
  continuous gateway and accumulator cadence;
- `probe --network-schedule` is manual/explicit and is not the default
  LaunchAgent scheduling path.

## Phase 5J-5 Commands

Run the deterministic race-day drill:

```bash
python3 Scripts/validate_phase5j_race_day_drill.py --year 2026
```

Run the same drill for a specific target race:

```bash
python3 Scripts/validate_phase5j_race_day_drill.py --year 2026 --race-id canada
```

If you only want the deterministic window/payload checks and do not want to
inspect the currently running LaunchAgent/API, skip the runtime health subgate:

```bash
python3 Scripts/validate_phase5j_race_day_drill.py --year 2026 --skip-runtime-health
```

## Phase 5J-5 Outputs

The race-day drill report is written to:

```text
DataSeeds/openf1/phase5j_race_day_drill.2026.json
```

The race-day drill manifest is written to:

```text
DataSeeds/phase5j_race_day_drill_manifest.json
```

Temporary drill artifacts are written under:

```text
/private/tmp/pitline_phase5j_race_day_drill/
```

## Phase 5J-5 Result

As of the 2026-05-06 drill:

- overall result is `pass`;
- blocker count is `0`;
- Canada Race remains the target with `meetingKey=1285` and
  `sessionKey=11291`;
- PRE_LIVE opens at `2026-05-24T19:50:00Z`;
- LIVE starts at `2026-05-24T20:00:00Z`;
- close buffer ends at `2026-05-24T22:30:00Z`;
- local `probe` chooses Canada `sessionKey=11291` from local metadata and does
  not fetch OpenF1 schedule by default;
- PRE_LIVE capture is pulse-based every two minutes, not a continuously running
  MQTT gateway;
- the wrong-session synthetic OpenF1 row is ignored;
- the app-facing payload remains `pitline-live-api-v0`,
  race-scoped to `canada`, and `openF1Direct=false`.
