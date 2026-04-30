# UX Review — `DashboardScreen.swift` (post Phase 2E + 3C)

- **Path**: [`PITLINE/Features/Dashboard/DashboardScreen.swift`](../../../PITLINE/Features/Dashboard/DashboardScreen.swift)
- **Lines**: 320 (approx, post Phase 2E fix 2E-DT-3 split)
- **Audit date**: 2026-04-30 (Phase 3D)
- **Reviewer scope**: Verify Phase 2E fixes haven't introduced churn; surface
  Phase 3C archive-mode UX gaps. **No code edits in Phase 3D.**

## What changed in Phase 2E

| Site | Phase 2E fix |
|------|--------------|
| `TodayRaceHero.subtitle` (Race name + English) | `displayLocalStart` extracted to its own footer line with `.fixedSize(horizontal:false, vertical:true)` |
| `HeroInfoPill` (city / track meta) | Added `.minimumScaleFactor(0.7)` + `.allowsTightening(true)` |
| `CategoryChipStrip` (in shared `AppStoreFlowComponents.swift`) | Switched `showsIndicators:false` → `.scrollIndicators(.automatic)` + chip text `.fixedSize` |

Re-read against archive-season behaviour from Phase 3C revealed three new
Dashboard-only items that should be queued for Phase 3D.x cleanup.

## Findings

### D-1 (medium) — "下一站大奖赛" eyebrow shows on completed-archive seasons
**Where**: `DashboardScreen.swift:69` — `eyebrow: "下一站大奖赛"` is a hard-coded
copy. When the user picks a 2024 archive season, the next-race card shows
2024 Bahrain (status `.done`) with the literal "下一站大奖赛" eyebrow plus a
`已结束` status badge in the footer. The two contradict each other.

**Fix candidate** (Phase 3D.x, ~10 min): conditionally swap eyebrow copy:

```swift
let isCurrent = store.selectedSeason == store.snapshot.season.year
eyebrow: isCurrent ? "下一站大奖赛" : "归档赛季首站",
```

Tracks `2E-DT/3C-archive-eyebrow`. **Not a Phase 3D action.**

### D-2 (medium) — `CountdownView` shows `00 天 00 时 00 分` for archive races
**Where**: `DashboardScreen.swift:93` invokes `CountdownView(fixture:)`. With
the SQLite-derived countdown for a past race, `targetAt - now` is negative,
the `max(0, ...)` clamp fires, and the countdown sits at zeros indefinitely.

For the user this reads as "race is starting now", which is wrong. In archive
mode the countdown should either:

- Hide entirely (`isCurrent ? CountdownView(...) : EmptyView()`)
- Display "已结束 N 年" / "已结束" status in place of digits
- Show the year as a static badge

**Fix candidate** (Phase 3D.x, ~30 min): introduce
`CountdownView.Display.endedRace` variant. Track as `3D-archive-countdown`.

### D-3 (low) — `LiveRaceEntry` is unconditionally rendered
**Where**: `DashboardScreen.swift:43-46`. The "实时比赛中心" entry button is
always visible. In archive mode, tapping it routes to `LiveRaceScreen` which
will likely hit the `EmptyStateView` branch (per `LiveRaceSheet_review.md` L-4).
The button should be hidden or read "归档模式中实时不可用" in archive mode.

**Fix candidate** (Phase 3D.x, ~15 min): wrap in `if isCurrent { LiveRaceEntry(...) }`.

### D-4 (none — affirmation) — Phase 2E fixes hold up under archive-season swap
Re-screenshotting 2020/2024 home cards confirms:
- `displayLocalStart` row is visible at every Dynamic Type and every season
- "5.412km · 57 圈" and "Miami Gardens" survive XXXL
- Category chip strip keeps "实时" reachable via horizontal scroll

The Phase 2E fixes did not introduce regressions when the data source swapped
to SQLite or the season swapped via `selectedSeason`. The 5-zone +
season-swap matrix tests in `MultiSeasonTests.timezoneRenderingSurvivesSwap`
lock that property in code as well.

### D-5 (low) — `featuredRaces` always returns up to 6
**Where**: `DashboardScreen.swift:51-54`. In archive mode where every race is
`.done`, the filter `status == .next || .upcoming` is empty and the fallback
`store.snapshot.races` slice gives the *first* 6 races chronologically. For a
historical season this means "round 1-6 of the year", which may or may not be
the most interesting view. Discuss with product whether archive mode should
prefer rounds with notable events (poles / podium upsets / race wins for
the user's favourite driver). Not actionable in Phase 3.

### D-6 (low) — Liquid Glass surfaces unchanged
The hero card uses `PTColor.surfaceElevated` + a `RoundedRectangle` overlay.
iOS 26 `.glassEffect()` is a natural future swap. Not Phase 3D scope.

## Open issues queue (Phase 3D.x candidates)

| ID | Severity | Effort | Action |
|----|---------|-------:|--------|
| D-1 | medium | 10 min | Conditional eyebrow copy in archive mode |
| D-2 | medium | 30 min | `CountdownView` archive-ended display variant |
| D-3 | low | 15 min | Hide LiveRaceEntry in archive mode |
| D-5 | low | 1 h | Archive featuredRaces selection strategy (product call) |

These four items are the **Phase 3C deferred polish queue** referenced in
`DataSeeds/phase3c_manifest.json::deferredToPhase3D`.
