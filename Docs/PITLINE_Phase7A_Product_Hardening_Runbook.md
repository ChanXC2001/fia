# PITLINE Phase 7A Product Hardening Runbook

## Scope

Phase 7A hardens the current SwiftUI product surface after the Season Globe work. It is deliberately not a new feature lane. The goal is to keep the existing five-tab route graph, preserve the app-facing Live API boundary, and turn the most fragile UI contracts into reproducible checks.

## Implemented Changes

1. Time-surface contract
   - Home, Schedule, Race Detail, RaceRow, and Countdown are validated as logical surfaces even when the UI is split across section files.
   - Schedule and Race Detail countdowns now use `CountdownFixture.targetDate` with `TimelineView` before falling back to legacy snapshot countdown strings.
   - Date formatters used in visible surfaces explicitly bind locale and time zone.

2. Season Globe interaction contract
   - Full globe marker taps are selection-only and keep the user's viewport.
   - Preview / mini globe marker taps may select and navigate.
   - Marker dot hit testing is extracted into a pure helper and covered by tests, including back-hemisphere culling.

3. Globe runtime hardening
   - The More page caches render-ready globe markers so selection/search invalidations do not repeatedly query archive classification data.
   - The selected race card is exposed as a container, while the detail button owns the button trait and label.

4. Evidence tooling
   - `Scripts/capture_phase7a_screenshot_matrix.py` relaunches an installed simulator app into Home and More tab scenarios and writes screenshot evidence plus a JSON manifest.
   - `Scripts/validate_phase7a_product_hardening.py` checks the Phase 7A files, the Phase 2E and Phase 6A validators, interaction tests, cache symbols, accessibility split, and Live API boundary.

## Non-goals

- Do not add a new bottom tab.
- Do not move OpenF1 credentials, topics, or direct upstream calls into SwiftUI.
- Do not make Home's Season Globe a full interaction surface. Home remains the summary preview; More owns the complete interaction.
- Do not let marker selection automatically refocus the full globe viewport.

## Verification Commands

Run from `/Users/xc/Desktop/PITLINE/PITLINE`:

```bash
python3 Scripts/validate_phase2e_ui_time_surface.py
python3 Scripts/validate_phase6a_globe.py
python3 Scripts/validate_phase5g_live_ui.py
python3 Scripts/validate_phase5h_runtime_live_ui.py
python3 Scripts/validate_phase7a_product_hardening.py
```

Build and simulator proof:

```text
build_sim
test_sim
build_run_sim
python3 Scripts/capture_phase7a_screenshot_matrix.py --simulator-id booted --cases smoke
```

## Acceptance Criteria

- All validators pass with zero blockers.
- Xcode simulator build succeeds.
- PITLINETests pass.
- Fresh simulator launch succeeds.
- Screenshot matrix captures Home light, More light, and More dark.
- Manual UI check confirms the full globe remains round and marker taps update the lower card without stealing the viewport.
