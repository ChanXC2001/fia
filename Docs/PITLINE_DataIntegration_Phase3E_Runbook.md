# PITLINE Data Integration Phase 3E Runbook

## Goal

Phase 3E is the **final lock** of Phase 3. It introduces no new behaviour
and modifies no application code. Its job is to:

1. Confirm every Phase 3 sub-phase (3A, 3B, 3C, 3D) shipped a manifest, a
   Runbook, and a passing validator.
2. Re-run the full regression sweep (Phase 2B-2E + Data Quality + Phase
   3A-3D) to prove no later sub-phase silently broke an earlier
   guarantee.
3. Re-run `xcodebuild test` and the double build (`iOS Simulator` +
   `generic/platform=iOS`) end-to-end.
4. Update `AGENTS.md` so the phase index points at every Phase 3 doc.
5. Document the optional `git tag phase-3-complete` recipe but **defer
   tag creation** (and any commit) to the user, per the project's
   "no commit unless explicitly asked" rule.

After Phase 3E, the project is ready to enter Phase 4 (Widget Extension)
on top of:
- A locked-down test net (Phase 3A: 28 cases).
- A SQLite-backed runtime data path (Phase 3B).
- A multi-season selector (Phase 3C: 7 archived seasons).
- A queued, prioritised polish backlog (Phase 3D: 16 items in 4 sub-phases).

## Scope

### Added
- `Scripts/validate_phase3e_lock.py` — cross-phase manifest audit.
- `DataSeeds/phase3e_manifest.json` — captures the locked state.
- `Docs/PITLINE_DataIntegration_Phase3E_Runbook.md` — this file.
- `Docs/PITLINE_Phase3_Lock_Summary.md` — single-page phase summary
  cross-linking 3A → 3D deliverables (for future on-boarding readers).

### Not changed
- **Zero application Swift sources modified.**
- Zero `.xcodeproj` edits.
- Zero model field changes.
- Zero new third-party dependencies.
- Test target unchanged; 28 cases continue to pass.

## Final Regression Result

All commands below were executed at lock time and recorded in
`phase3e_manifest.json`.

### Validators (9)

| Phase | Validator | Result |
|-------|-----------|--------|
| 2B | `validate_phase2b_app_snapshot.py` | overall=pass |
| 2C | `validate_phase2c_navigation_matrix.py` | overall=pass, blocker=0 |
| 2D | `validate_phase2d_time_semantics.py` | overall=pass, blocker=0 |
| 2E | `validate_phase2e_ui_time_surface.py` | overall=pass, 37/37 |
| 3A | `validate_phase3a_test_coverage.py` | overall=pass, 19 @Test annotations |
| 3B | `validate_phase3b_sqlite_runtime.py` | overall=pass, 20/20 |
| 3C | `validate_phase3c_multi_season.py` | overall=pass, 31/31 |
| 3D | `validate_phase3d_audit.py` | overall=pass, 38/38 |
| 3E | `validate_phase3e_lock.py` | overall=pass, 39/39 |
| Data | `validate_pitline_data_quality.py --year 2026` | overall=pass |

### Test suite

```
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test CODE_SIGNING_ALLOWED=NO
```

Result: `** TEST SUCCEEDED **` — 28 cases (1 smoke + 22 Phase 3A net + 6
Phase 3C `MultiSeasonTests`) including the parameterized
`miamiPerTimeZone` 5-zone matrix.

### Builds

```
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

Result: `** BUILD SUCCEEDED **`.

The simulator build is implied by the test suite step above
(`xcodebuild test` performs both build and run).

## Optional Git Tag — Deferred to User

Phase 3 is shippable. The recommended ceremony for marking it:

```bash
# 1. Review what's about to be committed
git status
git diff --stat HEAD

# 2. Stage Phase 3 deliverables (specific files, not -A)
git add PITLINE/Data/SQLiteConnection.swift \
        PITLINE/Data/SQLiteSnapshotLoader.swift \
        PITLINE/Data/Repository.swift \
        PITLINE/Shell/RootShell.swift \
        PITLINE/Features/Profile/SeasonPicker.swift \
        PITLINE/Features/Profile/ProfileScreen.swift \
        PITLINE/Resources/PitlineArchive.sqlite \
        PITLINE.xcodeproj/project.pbxproj \
        PITLINETests/ \
        Docs/PITLINE_Phase3_Roadmap.md \
        Docs/PITLINE_DataIntegration_Phase3A_Runbook.md \
        Docs/PITLINE_DataIntegration_Phase3B_Runbook.md \
        Docs/PITLINE_DataIntegration_Phase3C_Runbook.md \
        Docs/PITLINE_DataIntegration_Phase3D_Runbook.md \
        Docs/PITLINE_DataIntegration_Phase3E_Runbook.md \
        Docs/PITLINE_Phase3_Lock_Summary.md \
        DataSeeds/phase3a_manifest.json \
        DataSeeds/phase3b_manifest.json \
        DataSeeds/phase3c_manifest.json \
        DataSeeds/phase3d_manifest.json \
        DataSeeds/phase3e_manifest.json \
        DataSeeds/phase3b/ \
        DataSeeds/phase3c/ \
        DataSeeds/phase3d/ \
        Scripts/validate_phase3a_test_coverage.py \
        Scripts/validate_phase3b_sqlite_runtime.py \
        Scripts/validate_phase3c_multi_season.py \
        Scripts/validate_phase3d_audit.py \
        Scripts/validate_phase3e_lock.py \
        AGENTS.md

# 3. Commit
git commit -m "Phase 3 complete: tests + SQLite + multi-season + audit + lock"

# 4. Tag
git tag phase-3-complete -m "Phase 3 — test infra, SQLite runtime, multi-season, audit, lock"
```

This Runbook stops short of executing those commands because the project
guideline is to commit only when the user explicitly asks. When you're
ready, paste the recipe above, or run them in pieces.

## Exit Criteria — Phase 3E (and Phase 3 as a whole)

- ✅ Every Phase 3 sub-phase (3A-3D) has a manifest + Runbook + validator.
- ✅ Phase 3E validator confirms cross-phase artefact presence (39/39).
- ✅ `xcodebuild test` 28/28 pass.
- ✅ `xcodebuild build` for `generic/platform=iOS` succeeds.
- ✅ `AGENTS.md` references every Phase 3 sub-phase plus the Phase 3
  Roadmap.
- ✅ Phase 3 Lock Summary doc cross-links 3A → 3D.
- 🔲 (Optional, deferred) `git tag phase-3-complete` — execute when the
  user is ready.
