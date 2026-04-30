# Phase 3D — Issue Queue

This is the consolidated audit output of Phase 3D. **Nothing in Phase 3D
modifies application code.** Each row below is a candidate work item to be
scheduled into Phase 3D.x point releases or absorbed into Phase 4 / Phase 5
when the relevant feature lands.

| ID | Status | Severity | Effort | Origin | Surface | Action |
|----|--------|---------|-------:|--------|---------|--------|
| **P-1** | open | medium | 30 min | perf | `Countdown.swift` | Hoist a single `TimelineView` so all `CountdownView` instances tick on the same beat (no phase desync) |
| P-2 | **skipped (3D.1)** | low | 15 min | perf | `LiveRaceSheet.StandingsStrip` | Memoize repository lookups; not yet user-visible |
| P-3 | **skipped (3D.1)** | low | 5 min | perf | `LiveRaceSheet.EventTimeline` | Replace `events.map(\.id)` with cached signal |
| P-4 | open | low | 2 h | perf | `Repository.applySQLiteOverlay` | Hop SQLite query off-main with loading state |
| P-5 | n/a | none | — | perf | `Models/PitlineModels.formatted` | Affirmation: `DateFormatter` rebuild is intentional (Phase 2E correctness) |
| **W-1** | **closed (3D.1)** | medium | 10 min | ux | `WidgetsScreen.visibleShelves` | Use `Dictionary(grouping:)` once, look up by key |
| W-2 | open | low | 30 min | ux | `WidgetsScreen.swift` | Split into 4 files (root / shelf / preference / hero) |
| W-3 | open | low | 1 h | ux | `WidgetCapabilityPill` + `WidgetThemeTile` | Adopt iOS 26 `.glassEffect()` |
| W-4 | open | low | 30 min | ux | various widget chips/cards | Enrich VoiceOver labels |
| **L-1** | open | medium | 30 min | ux | `LiveRaceSheet.HeroBlock` | Split into header + stat grid + progress footer |
| L-3 | **skipped (3D.1)** | low | 15 min | perf | `LiveRaceSheet.StandingsStrip` | Duplicate of P-2 |
| **L-4** | open | medium | 1 h | ux | `LiveRaceScreen` | Archive-mode banner / disable when `selectedSeason != current` |
| L-8 | open | low | 1 h | ux | `LiveStatTile` + `StandingTile` | `.glassEffect()` adoption |
| **D-1** | **closed (3D.1)** | medium | 10 min | ux | `TodayRaceHero.eyebrow` | Conditional eyebrow copy in archive mode |
| **D-2** | open | medium | 30 min | ux | `CountdownView` use site | Archive-ended display variant |
| D-3 | **closed (3D.1)** | low | 15 min | ux | `LiveRaceEntry` | Hide in archive mode |
| D-5 | open | low | 1 h + product | ux | `featuredRaces` | Archive featured-races strategy |

## Phase 3D.1 — closed in this batch

3 items landed:

- **D-1** — `TodayRaceHero.eyebrow` reads `"归档赛季首站"` when `season.phase != "赛季进行中"`; the live "下一站大奖赛" copy is preserved on the current season.
- **D-3** — `LiveRaceEntry` is wrapped in `if season.phase == "赛季进行中"` so it disappears in archive mode (where its target race + leader are stale).
- **W-1** — `WidgetsScreen.visibleShelves` now classifies the 6 templates in a single `Dictionary(grouping:)` pass instead of five `filter` passes; verified semantically equivalent against the bundled snapshot data.

The orphaned `templates(where:)` helper was removed (Karpathy "Surgical
Changes" — clean up only the orphans your own change created).

## Phase 3D.1 — skipped (with reasoning)

3 items the audit listed for 3D.1 were re-evaluated and **skipped** under
karpathy-guidelines (Skill: `karpathy-guidelines`):

- **P-2** / **L-3** (duplicate) — the Phase 3D audit itself said "negligible
  today; defer until reproducible perf evidence". Repository lookups are O(1)
  hash reads; total ≤ 100 lookups/min on Dashboard. *Simplicity First* /
  *no speculative changes*. Re-open when a real-device Instruments trace shows
  measurable cost.
- **P-3** — every "fix" attempted (replace `events.map(\.id)` with `events.count`
  / extract to `let` / introduce `@State` cache) is either incorrect (drops
  reorder detection) or zero-net change (computed properties evaluate per
  access). No simpler alternative exists. *No speculative changes.*

## Recommended scheduling

### Phase 3D.1 — quick wins (≤ 1 hour total)
- **D-1, D-3, P-3, W-1, P-2, L-3** — collectively ≤ 60 min. Buys clean
  archive-mode chrome on Dashboard and removes one perf finding.

### Phase 3D.2 — file-decomposition pass (≤ 1.5 h total)
- **W-2, L-1** — split the two largest screen files. Mechanical, low risk.

### Phase 3D.3 — archive-mode polish (≤ 2 h total)
- **D-2, L-4** — give archive seasons their own clear chrome. Requires UI
  decisions; consult product copy before coding.

### Phase 3D.4 — perf evidence + tuning (gate by trace data)
- **P-1, P-4** — only act on these once a real-device Instruments trace
  confirms the cost. Recipe in `perf_static_analysis.md`.

### Phase 4+ — Liquid Glass + Widget Extension
- **W-3, L-8** roll into the broader Liquid Glass adoption task.
- **L-2, L-6** are placeholders that get real implementations once Phase 4
  Widget Extension and Phase 5 real API ship.

## Bold IDs

The bolded rows above are the highest-leverage **medium-severity** items.
Five of them total under 1.5 hours and clear the entire archive-mode UX
debt accumulated in Phase 3C. Suggest landing those first if a Phase 3D.x
sub-phase is opened.
