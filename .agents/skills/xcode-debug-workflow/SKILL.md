---
name: xcode-debug-workflow
description: Use when diagnosing build, simulator, signing, Xcode project, Swift compiler, preview, asset, bundle resource, WidgetKit, ActivityKit, or runtime issues in the PITLINE iOS app.
---

# Xcode Debug Workflow

Use this skill for Xcode and iOS build/debug tasks.

## First Checks

- Confirm the working directory and the real Xcode project root.
- List schemes with `xcodebuild -list -project PITLINE.xcodeproj` from the Xcode project root.
- Prefer a generic iOS build for compile validation when simulator access is not needed:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Debugging Sequence

1. Read the first real compiler or linker error, not just the final failure summary.
2. Separate sandbox, signing, simulator, and code errors.
3. If sandboxing blocks Xcode internals, rerun the same command with the required approval instead of changing project files.
4. For resource issues, verify bundle inclusion and file naming before changing code.
5. For SwiftUI preview issues, first confirm the app target builds.
6. For simulator-only issues, identify device/runtime availability separately from source compilation.

## Project Guardrails

- Do not edit `.xcodeproj`, `.xcworkspace`, signing, entitlements, assets, or Info.plist unless the user explicitly asks.
- Do not clean DerivedData unless the user approves or the task clearly requires it.
- Do not use destructive git commands.
- Keep command output summaries concise and include the exact command that matters.

## Common PITLINE Notes

- `MockData.json` is loaded from the main bundle by `LocalRepository`.
- The project uses file-system synchronized groups, so source membership may differ from older PBX file lists.
- Build verification should not require network access.
