# UX Review — `LiveRaceSheet.swift`

- **Path**: [`PITLINE/Features/LiveRace/LiveRaceSheet.swift`](../../../PITLINE/Features/LiveRace/LiveRaceSheet.swift)
- **Lines**: 414 (root view + 8 sub-views, plus `runLapTicker` async loop)
- **Audit date**: 2026-04-30 (Phase 3D)
- **Reviewer scope**: structure, async correctness, performance, accessibility,
  iOS 26 Liquid Glass adoption, archive-mode behaviour (Phase 3C interaction).
  **No code edits in Phase 3D.**

## Composition map

| Sub-view | Lines | Role |
|----------|------:|------|
| `LiveRaceScreen` (root) | 12-102 | layout + `task(id:)` `runLapTicker` |
| `HeroBlock` | 106-204 | top hero with stats + progress bar — **largest sub-view, 100 lines** |
| `LiveStatTile` (generic) | 206-220 | tile wrapper |
| `StandingsStrip` | 224-241 | horizontal scroll of `StandingTile` |
| `StandingTile` | 243-275 | one standings row |
| `EventFilter` | 279-305 | event-type chip strip |
| `EventTimeline` | 307-325 | timeline list with spring animation |
| `LockScreenPreview` | 329-359 | mock lock-screen of future Live Activity |
| `DynamicIslandPreview` | 361-392 | mock Dynamic Island |
| `AutoStartCard` | 394-414 | settings toggle |

## Findings

### L-1 (medium) — `HeroBlock` is the natural split point
`HeroBlock` is 100 lines and renders three logical sub-areas: header
(title + status), stat grid (4 `LiveStatTile`), and progress footer
(`RaceProgressBar` + percentage). Splitting yields three smaller pieces
that compile and review faster:

- `LiveRaceHeroHeader`
- `LiveRaceStatGrid`
- `LiveRaceProgressFooter`

Estimated cost: 30 minutes. No public API change. Defer to Phase 3D.2 with
`WidgetsScreen` split.

### L-2 (low) — `runLapTicker` is correct but bound to fixture
**Where**: `LiveRaceSheet.swift:82-96`. The async loop is well-formed:
respects `Task.isCancelled`, sleeps before incrementing, breaks cleanly on
sleep cancellation. The 7.2 s `lapTickInterval` is a fixed fixture matching
the legacy F11 web prototype. Once Phase 5 wires real OpenF1 streaming the
constant should come from network state, not the source file.

**Fix candidate**: defer to Phase 5 (real API). For now the constant is
correct and clearly commented.

### L-3 (low) — `findDriver` / `findTeam` per `StandingTile` per render
**Where**: `LiveRaceSheet.swift:232-233`. With ~10 standings × repository
lookups × every `currentLap` mutation. Already covered in
`perf_static_analysis.md` as P-2; mentioned here for cross-link.

### L-4 (medium) — Phase 3C archive-mode coupling
When `AppStore.selectedSeason != snapshot.season.year` (the user has
switched into a historical archive season), `LiveRaceScreen` still reads
`store.snapshot.liveRace` which carries the JSON shell's fixture (a 2026
fake live race). The race / leader / team it references via repository
lookups now resolve against the **archive year's** repository, so:

- The lookup may succeed (driver/team IDs are stable across years per Phase
  3B audit) but display 2024-Lewis-at-Mercedes data inside what reads to
  the user as a "2026 live race" UX.
- The lookup may fail (e.g. a driver retired between seasons), triggering
  the `EmptyStateView` branch.

**Fix candidate** (Phase 3D.3, ~1 h): hide or disable the LiveRace tab when
`store.selectedSeason != store.snapshot.season.year`, or render a banner:
"归档赛季中没有实时比赛 · 切回当前赛季可恢复"。Track in Phase 3C deferred
queue.

### L-5 (low) — `EventTimeline` array hash on every render
**Where**: `LiveRaceSheet.swift:323`. Already covered as perf finding P-3;
the same mitigation applies (extract `events.map(\.id)` to a `let` outside
the modifier or memoize via `@State`-backed view-model). Defer.

### L-6 (low) — Hardcoded "5月3日 周六" + "9:41" in `LockScreenPreview`
**Where**: `LiveRaceSheet.swift:336-337`. The lock-screen mock uses static
copy, which is correct for a *preview* (it shows what the future Live
Activity could look like). However once Phase 4 (Widget Extension) lands,
this preview should reflect the actual `race` and the system clock. Mark
as a Phase 4 dependency, not a Phase 3D action.

### L-7 (none — affirmation) — Async + animation interaction is clean
The `withAnimation(Motion.smooth) { currentLap += 1 }` inside the async
loop is the recommended pattern. Cancellation is honoured before mutation.
No race conditions visible.

### L-8 (low) — Liquid Glass adoption candidates
- `LiveStatTile` (line 217) and `StandingTile` (line 263) use
  `.thinMaterial` already. iOS 26 `.glassEffect()` would unify with the
  RootShell tab bar's Liquid Glass capsule for visual cohesion.
- `LockScreenPreview` and `DynamicIslandPreview` are deliberately styled
  to match Apple's lock-screen / dynamic-island chrome. Don't liquid-glass
  these — they intentionally render as Apple-native surfaces.

## Open issues queue (Phase 3D.x candidates)

| ID | Severity | Effort | Action |
|----|---------|-------:|--------|
| L-1 | medium | 30 min | Split `HeroBlock` into 3 sub-views |
| L-3 | low | 15 min | Memoize standings repository lookups |
| L-4 | medium | 1 h | Archive-mode banner / disable for LiveRace |
| L-5 | low | 5 min | Replace `events.map(\.id)` with cached signal |
| L-8 | low | 1 h | `.glassEffect()` on `LiveStatTile` + `StandingTile` |

L-2, L-6, L-7 are intentional and need no action under Phase 3 scope.
