# Phase 3D — Issue Queue

This is the consolidated audit output of Phase 3D. **Nothing in Phase 3D
modifies application code.** Each row below is a candidate work item to be
scheduled into Phase 3D.x point releases or absorbed into Phase 4 / Phase 5
when the relevant feature lands.

| ID | Severity | Effort | Origin | Surface | Action |
|----|---------|-------:|--------|---------|--------|
| **P-1** | medium | 30 min | perf | `Countdown.swift` | Hoist a single `TimelineView` so all `CountdownView` instances tick on the same beat (no phase desync) |
| P-2 | low | 15 min | perf | `LiveRaceSheet.StandingsStrip` | Memoize repository lookups; not yet user-visible |
| P-3 | low | 5 min | perf | `LiveRaceSheet.EventTimeline` | Replace `events.map(\.id)` with cached signal |
| P-4 | low | 2 h | perf | `Repository.applySQLiteOverlay` | Hop SQLite query off-main with loading state |
| P-5 | none | — | perf | `Models/PitlineModels.formatted` | Affirmation: `DateFormatter` rebuild is intentional (Phase 2E correctness) |
| **W-1** | medium | 10 min | ux | `WidgetsScreen.visibleShelves` | Use `Dictionary(grouping:)` once, look up by key |
| W-2 | low | 30 min | ux | `WidgetsScreen.swift` | Split into 4 files (root / shelf / preference / hero) |
| W-3 | low | 1 h | ux | `WidgetCapabilityPill` + `WidgetThemeTile` | Adopt iOS 26 `.glassEffect()` |
| W-4 | low | 30 min | ux | various widget chips/cards | Enrich VoiceOver labels |
| **L-1** | medium | 30 min | ux | `LiveRaceSheet.HeroBlock` | Split into header + stat grid + progress footer |
| **L-4** | medium | 1 h | ux | `LiveRaceScreen` | Archive-mode banner / disable when `selectedSeason != current` |
| L-8 | low | 1 h | ux | `LiveStatTile` + `StandingTile` | `.glassEffect()` adoption |
| **D-1** | medium | 10 min | ux | `TodayRaceHero.eyebrow` | Conditional eyebrow copy in archive mode |
| **D-2** | medium | 30 min | ux | `CountdownView` use site | Archive-ended display variant |
| D-3 | low | 15 min | ux | `LiveRaceEntry` | Hide in archive mode |
| D-5 | low | 1 h + product | ux | `featuredRaces` | Archive featured-races strategy |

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
