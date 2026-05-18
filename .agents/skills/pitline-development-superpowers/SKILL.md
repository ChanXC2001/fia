---
name: pitline-development-superpowers
description: Use when executing PITLINE development work with test-driven discipline, deep analysis before edits, task decomposition, safe implementation, build/test/simulator proof, and evidence-based handoff.
---

# PITLINE Development Superpowers

Use this skill for disciplined PITLINE implementation work.

## Operating Model

1. Measure twice: read the relevant code, data flow, and existing tests before editing.
2. Write a short task list before implementation when the task is non-trivial.
3. Keep changes narrow and compatible with existing architecture.
4. Prefer adding or updating focused tests when changing behavior, data contracts, routing, or shared UI.
5. Verify with the strongest affordable proof: static validator, unit tests, build, and simulator when UI behavior changed.

## PITLINE Verification Order

- Data or repository changes: run the relevant `Scripts/validate_*` tool when one exists.
- Swift model or view changes: run `xcodebuild` or XcodeBuildMCP build.
- Test-covered behavior: run `test_sim`.
- Visual or interaction changes: run simulator and inspect the target screen.
- Phase work: preserve manifest, runbook, and validator evidence where the phase already defines it.

## Implementation Guardrails

- Do not rewrite a screen or data layer when a local fix is enough.
- Do not bypass repository boundaries from SwiftUI views.
- Do not introduce real API credentials, topics, or endpoints into views.
- Do not change tabs, navigation roots, Xcode targets, entitlements, or bundled resources unless the user explicitly requested that scope.
- Do not leave temporary files, dead code, unused assets, or speculative abstractions.

## Handoff

End with:

- What changed.
- Where it changed.
- What verification passed.
- Any known risk or skipped check.

Prefer concrete command results over broad claims.
