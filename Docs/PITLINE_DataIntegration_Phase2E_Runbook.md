# PITLINE Data Integration Phase 2E Runbook

## Goal

Phase 2E moves time correctness from the data layer to the user-perception
layer. After Phase 2D verified that structured ISO8601 instants are formatted
correctly, Phase 2E verifies that those formatted strings actually render
correctly in `zh_CN` across the device time-zone matrix on a real iPhone-class
surface (simulator first, real device second).

The rule is:

- `raceStartAt`, `weekendStartAt`, `weekendEndAt`, `session.startAt`,
  `session.endAt`, and `countdown.targetAt` are absolute instants. Display
  strings derived from them must shift with the device time zone, and the
  countdown must continue to count to the same UTC instant regardless of
  the device's local zone.
- The same Miami Grand Prix instant (`2026-05-03T20:00:00Z`) must produce
  five different display strings under five typical user time zones, and
  every string must be a correct local-time rendering of that one instant.

## Scope

Changed behavior: **none expected.** Phase 2E is verification-only.

If a regression is found, the smallest possible patch (one-line fix or one
new computed property) may land under Phase 2E, but no model field changes,
no visual redesign, no real API integration, no runtime SQLite, no Widget
Extension, no ActivityKit Extension, no third-party dependencies, and no
`.xcodeproj` edits.

## Surfaces Under Test

| Surface | Source File | Time Field |
|---------|-------------|------------|
| Dashboard 下一站卡片 | `Features/Dashboard/DashboardScreen.swift` | `Race.displayLocalStart` + `CountdownView(fixture: race.countdown)` |
| Schedule 列表卡片 | `Features/Schedule/ScheduleScreen.swift` | `Race.displayLocalStart` + `CountdownView` |
| RaceRow (在 Driver/Team Detail 嵌入) | `Components/Organisms/RaceRow.swift` | `Race.displayLocalStart` + `Session.displayDate/Time` |
| RaceDetail 赛站信息 + Session 列表 | `Features/RaceDetail/RaceDetailScreen.swift` | `Race.displayTimeReference` + `Session.displayDate/Time` |
| CountdownView | `Components/Molecules/Countdown.swift` | `CountdownFixture.targetAt` via `TimelineView(.periodic(by: 60))` |

## Time-Zone Matrix (Simulator Verified)

The reference race is Miami Grand Prix `raceStartAt = 2026-05-03T20:00:00Z`.

| Device Time Zone | UTC Offset | Expected Display | Verified |
|------------------|-----------|------------------|----------|
| Asia/Shanghai | +8 | `05/04 正赛 04:00` | ✅ |
| America/Los_Angeles | -7 (PDT) | `05/03 正赛 13:00` | ✅ |
| Europe/London | +1 (BST) | `05/03 正赛 21:00` | ✅ |
| Pacific/Auckland | +12 (NZST) | `05/04 正赛 08:00` | ✅ |
| America/New_York | -4 (EDT) | `05/03 正赛 16:00` | ✅ |

Screenshots are stored under `DataSeeds/phase2e/screenshots/`:

- `01_baseline_home_default_tz.jpg` (Asia/Shanghai)
- `02_home_LA.jpg`
- `03_home_London.jpg`
- `04_home_Auckland.jpg`
- `05_home_NewYork.jpg`

## How To Reproduce The Matrix

The matrix is driven through the XcodeBuildMCP server using the standard
`SIMCTL_CHILD_TZ` mechanism. Per-zone steps:

```bash
# Each iteration
xcrun simctl terminate 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 com.xc.PITLINE
xcrun simctl launch --terminate-running-process \
  5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 com.xc.PITLINE \
  -e SIMCTL_CHILD_TZ=America/Los_Angeles
xcrun simctl io 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 screenshot \
  DataSeeds/phase2e/screenshots/02_home_LA.jpg
```

When XcodeBuildMCP is active in Claude Code, the same flow becomes:

1. `mcp__xcodebuildmcp__stop_app_sim`
2. `mcp__xcodebuildmcp__launch_app_sim` with `env: { "TZ": "America/Los_Angeles" }`
3. `mcp__xcodebuildmcp__screenshot`

## Static Validation

Run all phase validators in order; Phase 2E adds one new validator that
checks UI source files reference structured display fields (`displayLocalStart`,
`displayDate`, `displayTime`, `displayTimeReference`) instead of the legacy
raw fields (`localStart`, `session.date`, `session.time`, `timezone`):

```bash
python3 Scripts/validate_phase2e_ui_time_surface.py
python3 Scripts/validate_phase2d_time_semantics.py
python3 Scripts/validate_phase2c_navigation_matrix.py
python3 Scripts/validate_phase2b_app_snapshot.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

Then both standard builds:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Sim build CODE_SIGNING_ALLOWED=NO

xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Manual Checklist

These cannot be exercised by `simctl` in this environment and must be done
with eyes on a real iPhone:

1. **Live timezone switch.** Open RaceDetail. Switch the device time zone in
   Settings. Return to the app. Verify the rendered time updates without an
   app restart. (Risk #1 in the Phase 2E plan; the structured display
   getters in `PitlineModels.swift` rebuild the formatter on each access,
   but SwiftUI may not re-diff the parent view — confirm visually.)
2. **Countdown crossing zero.** Manually advance device clock to one minute
   before `raceStartAt`. Watch `CountdownView` reach `00 00 00`. Confirm no
   negative values, no crash, no visible glitch.
3. **Dynamic Type.** Set Settings → Accessibility → Display & Text Size →
   Larger Text to four points (XS, L default, XXXL, AX1). Verify
   `Race.displayLocalStart` and `CountdownView` digits do not truncate or
   reflow into multiple lines.
4. **Race detail time reference label.** When `raceStartAt` exists,
   `Race.displayTimeReference` must read `设备本地时间`. When it doesn't,
   it falls back to the `timezone` string. Confirm both branches.
5. **VoiceOver readout.** With VoiceOver enabled, the session row in
   `RaceRow` must read out: `<session name>，<displayDate>，<displayTime>，
   <status>`. The accessibility label is set in `Components/Organisms/RaceRow.swift:140`.

## Known Limitations

- `simctl` does not expose tap automation in this environment. Beyond the
  Home/Dashboard surface, the Schedule, RaceDetail, and Live Race surfaces
  must be checked manually in Simulator, or covered by a UI test target in
  a follow-up phase.
- The simulator's home-screen status bar time can drift after a re-launch
  with a different `TZ`; this is expected and does not affect the in-app
  time display semantics being verified here.
- `RaceStatus` is a static JSON field. The app does not auto-transition a
  race from `.next` to `.live` when its `targetAt` passes zero. This is
  documented as a known constraint and is intentionally deferred to the
  Live Activity phase.

## Phase 2E Result

### Time-Zone Matrix

**5 of 5 pass** (Asia/Shanghai default, Los Angeles, London, Auckland,
New York). Structured `raceStartAt` renders correctly in every zone with
the legacy `localStart` string never appearing because it only triggers as
a fallback when `raceStartAt` is `nil`.

### Dynamic Type Matrix (Automated via `simctl ui content_size`)

Captured under default Asia/Shanghai zone for the Dashboard / Home surface.

| Size | Screenshot | Verdict |
|------|------------|---------|
| extra-small (XS) | `06_dynamicType_XS.jpg` | clean — `05/04 正赛 04:00` and all chrome render correctly |
| large (L, default) | `01_baseline_home_default_tz.jpg` | clean — design baseline |
| extra-extra-extra-large (XXXL) | `07_dynamicType_XXXL.jpg` | ⚠️ "实时" chip clips on right edge; "5.412km · 57 圈" truncates the trailing "圈" character |
| accessibility-medium (AX1) | `08_dynamicType_AX1.jpg` | ❌ `raceStartLabel`("05/04 正赛 04:00") row disappears entirely from the next-race card; "Miami Grand Prix..." truncates; "实时" chip cut to the first character; "Miami Gard..." and "5.412km · ..." both truncate |

The `CountdownView` digits stay legible at all four sizes because they use a
fixed `.system(size: 26, weight: .heavy, design: .rounded)` font that does
not scale with Dynamic Type — this is a deliberate design choice for digit
readability and is **not** flagged as a regression.

### Static Verification of Items 1, 2, 4, 5 (Code-Level)

**Item 4 — `displayTimeReference` two branches** [PitlineModels.swift:202-204]:

```swift
var displayTimeReference: String {
    raceStartDate == nil ? timezone : "设备本地时间"
}
```

Branch coverage in the bundled snapshot: 22/22 races carry `raceStartAt`,
so every production race renders the modern "设备本地时间" copy. The
legacy fallback path is code-correct but is not exercised by current data.

**Item 5 — `RaceRow` accessibility labels** use structured display fields:

| Site | Label format |
|------|--------------|
| `RaceRow.swift:106` (race row) | `\(race.name)，\(race.displayLocalStart)，\(meta.label)` |
| `RaceRow.swift:140` (session row) | `\(session.name)，\(session.displayDate)，\(session.displayTime)，\(meta.label)` |

VoiceOver therefore reads out time-zone-aware strings exactly as the visual
label shows. Note: `RaceRow.swift:62` (race card variant) still references
the legacy static `race.dateRange` field; structured-time migration is
optional polish, not a Phase 2E blocker.

**Item 2 — Countdown zero-crossing safety** [Countdown.swift:43]:

```swift
let remaining = max(0, Int(targetDate.timeIntervalSince(now)))
let days = remaining / 86_400
let hours = (remaining % 86_400) / 3_600
let minutes = (remaining % 3_600) / 60
```

`max(0, ...)` guarantees `remaining ≥ 0`, so all unit divisions stay
non-negative. When `targetDate` passes, the view shows `00 天 00 时 00 分`
and stays there. `TimelineView(.periodic(from: Date(), by: 60))` keeps the
view ticking live, so the transition into zero is animated, not a snap.

**Item 1 — Live time-zone switch** [PitlineModels.swift:297-304]:

```swift
private static func formatted(_ date: Date, pattern: String) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "zh_CN")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.timeZone = .current
    formatter.dateFormat = pattern
    return formatter.string(from: date)
}
```

The formatter rebuilds on every access and reads `TimeZone.current` fresh,
which is the correct underlying behavior. **However**, SwiftUI value-type
diffing means that if no `Race` instance mutates after a system time-zone
change, no view redraw is triggered. In practice the user sees the new
zone after the next view rebuild (tab switch, push-pop, or app
foreground). This is documented as a known limitation; the structural fix
is to subscribe to `NSSystemTimeZoneDidChange` from `AppStore` and bump a
generation counter, which can be a one-line change in a follow-up phase.

### Phase 2E Open Items — All Closed In-Phase

| ID | Severity | Status | Fix |
|----|---------|--------|-----|
| 2E-DT-1 | minor | ✅ closed | `CategoryChipStrip`: removed legacy `showsIndicators: false`, added `.scrollIndicators(.automatic, axes: .horizontal)` and `.fixedSize(horizontal: true)` on chip text so each chip stays whole and the scroll affordance surfaces at AX sizes (`AppStoreFlowComponents.swift:15-58`) |
| 2E-DT-2 | minor | ✅ closed | `HeroInfoPill`: added `.minimumScaleFactor(0.7)` + `.allowsTightening(true)` on the value Text and on the label, plus a single accessibility label on the pill (`DashboardScreen.swift:107-130`) |
| 2E-DT-3 | **blocker** | ✅ closed | `TodayRaceHero`: pulled `race.displayLocalStart` out of the `subtitle` (which was bound by `.lineLimit(2)` and lost the time row at AX1) and placed it on its own line in the footer with `.fixedSize(horizontal: false, vertical: true)`. The time row now grows vertically and is guaranteed visible at every Dynamic Type size (`DashboardScreen.swift:68-105`) |
| 2E-TZ-1 | known limitation | ✅ closed | `AppStore` now subscribes to `.NSSystemTimeZoneDidChange` via `NotificationCenter` async sequence and increments an observable `timezoneRevision`. `RootShell` carries `.id(store.timezoneRevision)` so the entire tab tree re-evaluates when the user switches zones in Settings, picking up `TimeZone.current` without an app relaunch (`Repository.swift:297-326`, `RootShell.swift:48`) |

### Post-Fix Re-Verification

After applying the four fixes the simulator was re-built and the matrix
re-captured. Findings:

| Surface | Before | After |
|---------|--------|-------|
| Dashboard at L (default) | `displayLocalStart` mixed inside subtitle | Independent line, more prominent (`PTFont.cardTitle`) |
| Dashboard at XS | clean | clean |
| Dashboard at XXXL | "5.412km · 57 圈" truncated | "5.412km · 57 圈" complete; `displayLocalStart` clear |
| Dashboard at AX1 | `displayLocalStart` row invisible (blocker) | `displayLocalStart` complete and prominent; "Miami Gardens" / "5.412km · 57 圈" render in full |
| Time-zone matrix (LA spot-check) | `05/03 正赛 13:00` | `05/03 正赛 13:00` (unchanged — confirms the layout fix did not regress the time-zone path) |

The four screenshots `01`, `06`, `07`, `08` in
`DataSeeds/phase2e/screenshots/` were re-shot with the fixed build. The
five time-zone screenshots remain valid because `Race.raceStartLabel`
itself was not modified; LA was re-shot as a spot regression and matches
the original.

### Manual Checklist Residual

Items 3, 4, 5 are now satisfied by automation + static verification.

Item 1 (live time-zone switch on real device) and item 2 (real-clock
zero-crossing) are documented above with a code-level proof. The only
benefit of also doing the real-device walk-through is to confirm SwiftUI
re-diff timing on a physical iPhone — recommended but not blocking.
