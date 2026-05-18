# PITLINE Race Detail V2 Figma Spec

## Scope

Design target: iPhone 17 Pro, 402 x 874 simulator viewport, native SwiftUI.

Source truth inspected:
- `RaceDetailScreen`
- `RaceDetailContentView`
- `RaceDetailState`
- `RaceDetailHeroCards`
- `RaceDetailInfoCards`
- `RaceDetailResultsCards`
- `RaceDetailScheduleCards`
- `RaceDetailContextCards`
- `PTColor`, `PTFont`, `PTSpacing`, `PTRadius`, `PTMaterial`
- `PitlineArchive.sqlite` Miami 2026 and Canada 2026 rows

Figma tool status: Figma plugin installed, but this Codex turn does not expose writable `use_figma` / `create_new_file` tools. This spec is structured as a direct Figma handoff.

## Current Data Inventory

`RaceDetailData` already supports:
- Race identity: round, status, tone, Chinese and English GP names, country flag, city/country, date range.
- Start timing: device-local race start, circuit-local race start, countdown.
- Weekend sessions: session title, day, weekday, start time, status tone.
- Circuit facts: track map asset, circuit id, circuit name, location, Wikipedia URL, laps, length, corners, race distance, most-winning driver/team, lap record, first GP year.
- Weather: OpenF1 summary, sample count/subtitle, air, track, humidity, wind, pressure, rainfall.
- Results: per-session rows, available result kinds, driver/team/time or gap/points/tyre.
- Podium: top three drivers with portrait/team data where available.
- Post-race actions: local rating status and prediction review route.

Existing data does not currently provide:
- Sector map geometry.
- Corner-by-corner telemetry.
- Live lap chart for this detail page.
- Reliable race-control surface in the requested final UI, so it should stay removed from this screen.

## Design Direction

Name: `Race Atlas`

Intent: make the page feel like a race weekend dossier, not a stack of equal-weight cards. The top half answers "what happened / what is next"; the middle explains "where and under what conditions"; the bottom handles personal post-race actions.

Visual language:
- Keep PITLINE Fresh Blue and white base.
- Reduce nested card feeling by using full-width sections plus one elevated hero.
- Use blue only for action, active state, and key status. Do not wash every card in pale blue.
- Use track map as the spatial anchor instead of trophy art for both states.
- Use lighter 14-18 radius subcells inside 24-28 radius containers; avoid 32 radius except the hero.

## Finished Race Layout

Frame: `Race Detail / Finished / Miami`

Screen order:
1. Hero Dossier
2. Result Snapshot
3. Session Results
4. Conditions and Circuit
5. Post Race

### 1. Hero Dossier

Height target: 300-340.

Content:
- Status badge: `已结束`
- Eyebrow: `R04 · Miami Gardens · 美国`
- Title: `Miami Grand Prix`
- Subtitle: `迈阿密大奖赛 · 05/02 - 05/03`
- Track tile on the right, not trophy art.
- Winner strip: `Winner 基米·安东内利 · Mercedes · 25 分`
- Action row: primary `完整赛果`, secondary `赛后评分`

Reason:
- The current hero spends valuable visual weight on a trophy tile and a large podium card. The actual first question after a finished race is winner + top result, then full results.
- Full podium can remain in the hero, but compressed into a horizontal result strip rather than a tall framed podium block.

Figma structure:
- Auto layout vertical, width 370, padding 18, gap 14.
- Top HStack: text column fill + 132 x 102 track tile.
- Result strip: three compact columns, `P1` emphasized, `P2/P3` smaller.
- Button row: 1:1 split, height 42.

### 2. Result Snapshot

Height target: 84.

Content:
- Three compact stat cells:
  - `P1 ANT`
  - `差距 +3.264`
  - `完赛 18/22` or `DNF 4`

Reason:
- This gives immediate race interpretation before the long result table.
- Uses existing `resultRows[.race]`; no new data required.

### 3. Session Results

Keep, but reduce visual weight.

Changes:
- Section title: `Session Results`
- Meta: `7 sessions`
- Segmented control stays horizontal, but card body starts closer to title.
- Result table should show first 10 rows by default, with a local `Show all` affordance if this becomes too tall later.

Reason:
- Current results card is useful, but it dominates vertical scroll. The first viewport should not be mostly table chrome.

### 4. Conditions and Circuit

Merge current `Race Conditions` and `Circuit Brief` into one composed module.

Section title: `Race Context`
Meta: `OpenF1 weather · miami-international-autodrome`

Top row:
- Left: 148 x 110 track tile.
- Right: circuit name, location, link.

Below:
- Two-tab inline selector: `赛道` / `天气`
- Default for finished race: `天气`, because post-race context matters.
- `赛道` pane shows laps, length, corners, distance, wins, lap record.
- `天气` pane shows air, track, humidity, wind, pressure, rainfall.

Reason:
- The user asked to put circuit before Post Race, but the deeper layout issue is that weather and circuit are adjacent context blocks. Combining them removes section repetition and makes the page feel designed rather than stacked.

### 5. Post Race

Keep at bottom after context.

Changes:
- Keep two actions: `赛后评分`, `预测结果`.
- Make it a flatter action panel, not another heavy card.
- If rating exists, surface the score in the title row.

## Upcoming Race Layout

Frame: `Race Detail / Upcoming / Canada`

Screen order:
1. Hero Countdown
2. Weekend Schedule
3. Circuit and Weather
4. My Picks

### 1. Hero Countdown

Use existing countdown and start labels, but make the track tile the visual anchor.

Content:
- Status badge: `下一站`
- Title: `Canada Grand Prix`
- Subtitle: `加拿大大奖赛 · R05`
- Location: `加拿大`
- Countdown: days / hours / minutes
- Time row: device-local and circuit-local race start
- CTA: `设置比赛提醒`

### 2. Weekend Schedule

Keep timeline, but make the active session row more precise:
- Current data has FP1, SQ, Sprint, Qualifying, Race.
- Active row from `statusTone == soon/live`.
- Keep date group labels.

### 3. Circuit and Weather

Default pane: `赛道`, because upcoming races may not have OpenF1 weather samples.

Show missing fields gracefully:
- Canada has `corners = 14`, `race_laps = 69`, lap record.
- Canada length and race distance are partially missing in SQLite, so design must allow sparse metric grids without awkward blanks.

### 4. My Picks

Use existing `PicksRacePredictionSummary`.

Make the CTA title stateful:
- `开始预测` when no prediction.
- `继续预测` when partially submitted.
- `查看预测` when locked/submitted.

## Component Tokens

Figma variables should mirror Swift tokens:
- Color / Primary: `#2F6DF6`
- Color / Primary Strong: `#1558EA`
- Color / Primary Soft: `#D9E7FF`
- Color / Background: iOS system background / white fallback
- Color / Surface: secondary system background fallback `#F5F6F8`
- Color / Text Primary: near black
- Color / Text Secondary: iOS secondary label
- Spacing: 4, 8, 12, 16, 20, 24, 32, 40
- Radius: 14, 18, 24, 32
- Shadow 1: y 6, blur 14, black 5%
- Shadow 2: y 8, blur 18, black 5%

## Figma Frames To Create

1. `Race Detail V2 / Finished / Miami / Top`
2. `Race Detail V2 / Finished / Miami / Context`
3. `Race Detail V2 / Upcoming / Canada / Top`
4. `Race Detail V2 / Components`

## SwiftUI Mapping

Recommended implementation later:
- Replace `RaceDetailFinishedHeroCard` with `RaceDetailFinishedDossierCard`.
- Replace `RaceDetailUpcomingHeroCard` with `RaceDetailUpcomingDossierCard`.
- Add `RaceDetailResultSnapshotCard`.
- Replace separate weather/circuit order with `RaceDetailContextCard`.
- Keep `RaceDetailResultsCard`, but tune vertical density.
- Keep `RaceDetailPostRaceActionsCard`, but flatten action styling.

Do not add new app routes or bottom tabs.
Do not reintroduce Race Control on this page.
Do not invent data not present in `RaceDetailData`.
