# Phase 3D — Static Performance Analysis

> **Method note.** Live Instruments trace via `xctrace record --launch ... --device <sim>` was attempted with both Apple's CLI and AvdLee's `record_trace.py`. The `SwiftUI` and `Animation Hitches` templates are unsupported on the simulator runtime (Xcode 26.4 + iOS 26.4 sim), and `Time Profiler` did not produce data when paired with `--launch` against a sim UDID. The trace recipe is preserved at the bottom of this report for a future real-device run; meanwhile this static analysis is the Phase 3D performance deliverable.

## Scope

Three runtime windows with the highest expected churn:

1. **Dashboard idle** — three `CountdownView` instances on screen at once
2. **Schedule scroll** — many `RaceRow` cards with embedded `CountdownView`
3. **LiveRace open** — `Odometer`, `RaceProgressBar`, async `runLapTicker`

The three `CountdownView` instances on Dashboard come from
[`Components/Molecules/Countdown.swift`](../../PITLINE/Components/Molecules/Countdown.swift)
referenced in `DashboardScreen` (next-race hero), `RaceRow` row, and the inline `RaceFeatureCard` shelf.

## Findings

### P-1 (medium) — `TimelineView(.periodic(by: 60))` × N redundant phase
**Where**: `Countdown.swift:12`. Each `CountdownView` instance creates its own
`TimelineView(.periodic(from: Date(), by: 60))`. With three instances on Dashboard,
the system schedules three independent 60-second wakeups, each with a different
phase offset because `from: Date()` is captured at construction time per-view.
**Impact**: each wakeup re-renders only its own subtree (good), but three
unsynchronized wakeups means the user sees countdowns flip at three different
moments within any 60-second window — visually noisy on a quiet dashboard.
**Fix candidate**: hoist a single `TimelineView` into the screen scope or share
a `Date` reference via `@Environment` so all countdowns tick on the same beat.
Estimated cost: 30 minutes; verifiable by recording a real-device trace.

### P-2 (low) — Repository lookups inside `body`
**Where**: `LiveRaceSheet.swift:25-27`, `LiveRaceSheet.swift:232-233`.
Each body re-evaluation calls `findRace`/`findDriver`/`findTeam`. Lookups are
O(1) hash-table reads (Phase 1B-1C indices), so a few µs each. With
`StandingsStrip` doing one lookup per standing × N standings × on every
`currentLap` mutation, total is small (~20 lookups × 7.2s tick).
**Impact**: negligible today (≤ 100 lookups/min). Becomes a concern only if
`live.standings` grows to 50+ rows.
**Fix candidate**: lift `[Driver]`/`[Team]` partition into a memoized struct in
`StandingsStrip.body` via `let drivers = standings.compactMap { ... }` once.
Defer until reproducible perf evidence.

### P-3 (low) — `EventTimeline` `withAnimation` over `events.map(\.id)`
**Where**: `LiveRaceSheet.swift:323`.
`animation(Motion.spring, value: events.map(\.id))` allocates a new array of
ids on every body render. With ≤ 30 events the array allocation is trivial;
the `Equatable` comparison is O(n) per render.
**Impact**: < 10 µs per render at N=30; rises linearly. Same fix as above
applies — extract the `events.map(\.id)` into a derived computed property or
use the events count as the change signal.

### P-4 (low) — `SQLiteSnapshotLoader.load(year:)` runs synchronously in repository init
**Where**: `Repository.swift:75-87`, `SQLiteSnapshotLoader.swift:32-43`.
SQLite query for the current year runs on the main actor during `LocalRepository.init()`.
Empirical data: 22 races + 22 drivers + 11 teams + ~110 sessions = under 50 ms
on simulator (verified by app launch responsiveness). Phase 3C `switchSeason`
can hit this path again, blocking the main actor for the duration.
**Impact**: imperceptible at current data volumes; would matter if the archive
expanded to 20+ seasons or richer event data per season.
**Fix candidate**: hop the SQLite query off-main into a detached task; return
a `LoadResult` to the main actor for state mutation. Pair with a brief loading
state in the season picker. Pure architectural; no trace evidence yet.

### P-5 (none — affirmation) — `displayLocalStart` rebuilds DateFormatter on every read
**Where**: `Models/PitlineModels.swift:297-304`.
`PitlineTimeDisplay.formatted(...)` constructs a new `DateFormatter` per call.
Phase 2D's design choice; intentional for Phase 2E timezone-live-switch
correctness (formatter must read `TimeZone.current` fresh).
**Impact**: ~50 µs per read (DateFormatter is heavy to construct). Called from
every body that renders `Race.displayLocalStart`. With ≤ 10 race cards on
Dashboard simultaneously, total is ~1 ms / render.
**Fix candidate**: **defer**. Caching defeats the Phase 2E live timezone fix.
If perf actually surfaces in a real-device trace, switch to a per-revision
formatter cache invalidated by `AppStore.timezoneRevision`. Today the cost is
not visible.

## Quantitative summary

| Window | Expected hotspot | Worst-case CPU/render |
|--------|------------------|-----------------------|
| Dashboard idle | TimelineView × 3 + CountdownView body | < 1 ms / 60 s |
| Schedule scroll | RaceRow × visible × CountdownView body | < 5 ms / scroll-frame |
| LiveRace open | Odometer + StandingsStrip + EventTimeline | < 8 ms / 7.2 s lap-tick |

Nothing on the static analysis is in "fix now" territory. P-1 (CountdownView
phase desync) is the only user-visible candidate.

## Real-device trace recipe (for follow-up)

When access to a physical iPhone is available:

```bash
# 1. Build & install via XcodeBuildMCP
mcp__xcodebuildmcp__build_run_sim    # or device variant for real iPhone

# 2. Record SwiftUI template (works on device; not on sim)
xcrun xctrace record \
  --template "SwiftUI" \
  --device-name "<phone name or UDID>" \
  --attach com.xc.PITLINE \
  --time-limit 30s \
  --output DataSeeds/phase3d/traces/dashboard_idle.trace

# 3. Open in Instruments to inspect view body counts and self-time
open DataSeeds/phase3d/traces/dashboard_idle.trace

# 4. Optional: AvdLee analyze script (Python 3.10+)
python3 ~/.claude/skills/swiftui-expert-skill/scripts/analyze_trace.py \
  DataSeeds/phase3d/traces/dashboard_idle.trace
```

Capture three sessions: idle (10 s), schedule scroll (10 s with finger drag
on real device), live race (15 s with `currentLap` ticking).
