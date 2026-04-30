---
name: pitline-build-verification
description: Use after PITLINE code or project changes to plan and run Xcode build verification, Preview checks, added-file validation, target membership checks, xcodebuild commands, failure triage, and safe rollback guidance.
---

# PITLINE Build Verification

Use this skill after PITLINE code, resource, project, widget, or app structure changes need validation.

## Current Guardrails

- Do not modify project files, Swift files, assets, or Info.plist unless the user asked for that work.
- Do not run `rm`, `git reset`, or `git clean`.
- Do not install third-party libraries as part of verification.
- Treat sandbox failures separately from source failures.

## Standard Build Command

Run from the Xcode project root:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

If sandboxing blocks Xcode internals, rerun the same command with approval rather than changing source or project files.

## Verification Checklist

- Confirm the project root and scheme.
- Check newly added files are visible to the build system.
- Check resource files are included in the app bundle when needed.
- Check generated or synchronized project behavior before editing `.xcodeproj`.
- Build the app target after model, repository, or view changes.
- Use previews or simulator only when visual behavior needs runtime inspection.

## Failure Triage

1. Identify the first real error.
2. Classify it as Swift compile, linker, asset/resource, signing, simulator, sandbox, or project membership.
3. Avoid broad fixes before understanding the class of failure.
4. Suggest the smallest safe rollback only for changes made in the current task.

## Reporting

- Include the exact command used.
- Summarize success or the first actionable error.
- Mention any checks that could not be run.
