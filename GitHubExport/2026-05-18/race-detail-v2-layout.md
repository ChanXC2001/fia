# Race Detail V2 UI Layout

Design name: `Race Atlas`

Goal: turn the race detail screen from a stack of equal-weight cards into a
race-weekend dossier. The screen should answer, in order:

1. What race is this?
2. What happened, or what is next?
3. What were the session results?
4. What circuit and condition context matters?
5. What can the user do after the race?

## Data Already Available

`RaceDetailData` already provides:

- Race identity: round, status, tone, Chinese and English GP names, country,
  city, date range.
- Timing: local race start, circuit race start, countdown.
- Sessions: title, day, weekday, time, status tone.
- Circuit: track map, id, name, location, Wikipedia URL, laps, length, corners,
  race distance, lap record, first GP year, historical winners.
- Weather: OpenF1 title/subtitle, air, track, humidity, wind, pressure,
  rainfall.
- Results: per-session result kind selector, rows, driver/team/gap/points/tyre.
- Podium: top-three display data.
- Post-race actions: rating and prediction destinations.

No new backend data is required for the V2 layout.

## Finished Race Layout

Recommended order:

1. `Hero Dossier`
2. `Result Snapshot`
3. `Session Results`
4. `Race Context`
5. `Post Race`

### Hero Dossier

Replace trophy-led hero with track-led race identity.

Content:

- Status: `已结束`
- Eyebrow: `R04 · Miami Gardens · 美国`
- Title: `Miami Grand Prix`
- Subtitle: `迈阿密大奖赛 · 05/02 - 05/03`
- Track tile: right side, using `CircuitAsset`
- Winner strip: winner code/name/team/points
- CTAs: `完整赛果`, `赛后评分`

Why:

- The user first needs race identity and winner context, not decorative trophy
  weight.
- Track art creates continuity with circuit data lower down.

### Result Snapshot

Compact summary row:

- P1
- Gap to P2
- DNF count or classified count

Use `resultRows[.race]`; no new data model required.

### Session Results

Keep the current `RaceDetailResultsCard`, but reduce density:

- Keep horizontal result-kind selector.
- Keep table rows.
- Consider showing top 10 by default if vertical height becomes excessive.

### Race Context

Merge current `Race Conditions` and `Circuit Brief`.

Section:

- Title: `Race Context`
- Meta: `OpenF1 weather · {circuitId}`

Structure:

- Top: circuit map + circuit identity.
- Inline tabs: `天气` / `赛道`.
- Finished default: `天气`.
- Upcoming default: `赛道`.

Weather pane:

- Air temperature
- Track temperature
- Humidity
- Wind speed
- Pressure
- Rainfall
- Sample count

Circuit pane:

- Laps
- Length
- Corners
- Race distance
- Most-winning driver
- Most-winning team
- Lap record
- First GP year

Why:

- These are both context data, not separate narrative steps.
- It keeps the user-requested placement: circuit data before Post Race.

### Post Race

Keep at the bottom.

Structure:

- Rating action.
- Prediction review action.
- If local rating exists, show submitted score in meta/title.

Do not reintroduce `Race Control` on this page.

## Upcoming Race Layout

Recommended order:

1. `Hero Countdown`
2. `Weekend Schedule`
3. `Race Context`
4. `My Picks`

Differences:

- Hero emphasizes countdown and start time.
- `Race Context` defaults to `赛道`, because weather may be unavailable before
  the race.
- Missing circuit metrics should collapse gracefully. Canada 2026 has sparse
  length/distance data in the local archive, so the metric grid cannot depend
  on all fields existing.

## SwiftUI Implementation Map

Possible future files/components:

- `RaceDetailFinishedDossierCard`
- `RaceDetailUpcomingDossierCard`
- `RaceDetailResultSnapshotCard`
- `RaceDetailContextCard`
- `RaceDetailContextPane.weather`
- `RaceDetailContextPane.circuit`

Keep:

- `RaceDetailResultsCard`
- `RaceDetailWeekendScheduleCard`
- `RaceDetailPostRaceActionsCard`
- `RaceDetailPredictionCard`

Avoid:

- New bottom tab.
- Direct OpenF1 calls from SwiftUI.
- Hardcoded colors outside `PTColor`.
- Heavy nested cards inside cards.
