# PITLINE Phase 2E — 5-Minute Real-Device Confidence Walk

Phase 2E's automation already covered:

- ✅ Time-zone matrix (5 zones)
- ✅ Dynamic Type matrix (XS / L / XXXL / AX1)
- ✅ `displayTimeReference` both branches (code-verified)
- ✅ `RaceRow` accessibility labels (code-verified)
- ✅ Countdown zero-crossing safety (code-verified, `max(0, ...)`)

This 5-minute walk on a physical iPhone closes the final two confidence gaps
that simctl cannot reach:

1. SwiftUI re-diff timing on a live system time-zone change
2. Real wall-clock countdown rolling into zero

## Prerequisites

- A development iPhone running iOS 18+
- PITLINE installed (build for `generic/platform=iOS` and run on device)

## Step-by-Step (5 minutes)

### Item 1 — Live time-zone switch (90 seconds)

1. Launch PITLINE. Confirm Dashboard shows `迈阿密大奖赛 / 05/04 正赛 04:00`
   under Asia/Shanghai.
2. Tap the Miami card → enter RaceDetail. Confirm "赛站信息" row reads
   `设备本地时间`.
3. Without closing the app, open Settings → General → Date & Time. Disable
   "Set Automatically". Change Time Zone to **Los Angeles**.
4. Return to PITLINE (do **not** force-quit).
5. **Expected**: the RaceDetail header still shows the old `04:00` until you
   pop back and re-enter; on the next view rebuild the time updates to
   `13:00`. This matches the documented limitation 2E-TZ-1.
6. **Bonus**: switch to a Schedule list row, swipe back, and re-enter
   RaceDetail — confirm the new zone is now reflected.
7. Reset Settings → Date & Time → "Set Automatically" before continuing.

### Item 2 — Countdown crossing zero (3 minutes)

Two paths — pick whichever is convenient.

**Path A (preferred, no clock change):** wait until any race in the
snapshot is within 5 minutes of `raceStartAt` and observe the home card
naturally. With the bundled 2026 calendar this is rare on demand, so use
Path B.

**Path B (manual clock advance):**

1. Find a race in `PitlineSnapshot.2026.json` with the nearest future
   `raceStartAt` (Miami `2026-05-03T20:00:00Z` is the next one as of
   2026-04-29).
2. Settings → General → Date & Time → disable "Set Automatically".
3. Set the device clock to **two minutes before** the race start in your
   current zone (e.g. `2026-05-04 03:58` Asia/Shanghai).
4. Open PITLINE. Watch Dashboard's `CountdownView`.
5. **Expected**:
   - Countdown shows `00 天 00 时 01 分`, then `00 天 00 时 00 分` after the
     `TimelineView` periodic tick (within 60 s).
   - No negative numbers, no flicker, no crash.
   - The countdown stays at `00 天 00 时 00 分` indefinitely (this is correct
     — `RaceStatus` does not auto-transition `.next → .live` because that
     transition is JSON-driven; deferred to the Live Activity phase).
6. Reset Settings → Date & Time → "Set Automatically".

## Pass Criteria

- Item 1: time updates correctly **on the next view rebuild** (acceptable),
  not necessarily without leaving the screen.
- Item 2: zero-crossing produces `00 天 00 时 00 分` and the app does not
  crash or display garbage.

If both pass, Phase 2E is fully closed and you can move to the next phase.

## Recording Findings

If you spot anything new, append a row to `phase2eOpenItems` in
`DataSeeds/phase2e_manifest.json` with id `2E-TZ-2`, `2E-CD-1`, etc., and
update the result section in
`Docs/PITLINE_DataIntegration_Phase2E_Runbook.md`.
