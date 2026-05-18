# Domain Docs

How the imported engineering skills should consume PITLINE domain documentation when exploring the codebase.

## Layout

PITLINE is treated as a single-context repo:

```text
/
├── AGENTS.md
├── CONTEXT.md                 # optional, created lazily by grill-with-docs
├── Docs/
│   ├── agents/
│   ├── adr/                   # optional, created lazily when ADRs are needed
│   └── PITLINE_*.md
├── PITLINE/
├── PITLINETests/
└── Scripts/
```

## Before exploring

Read the smallest useful set of these sources:

- `AGENTS.md` for repo guardrails, phase boundaries, local skills, and validation commands.
- `CONTEXT.md` if it exists, for canonical domain language.
- `Docs/adr/` if it exists, for architectural decisions that touch the task.
- Relevant `Docs/PITLINE_*.md` runbooks for data, OpenF1, archive, live race, or phase-specific work.

If `CONTEXT.md` or `Docs/adr/` does not exist, proceed silently. Do not create them upfront. The `grill-with-docs` workflow can create or update them when domain terms or architecture decisions are actually resolved.

## Vocabulary rules

Use PITLINE's existing domain terms for drivers, teams, races, sessions, standings, widgets, live race, OpenF1, archive graph, and phase names. Prefer the names already used in `AGENTS.md`, `Docs/PITLINE_*.md`, Swift models, and tests.

If a task introduces a new domain term, either map it to an existing PITLINE term or note that it should be resolved through `grill-with-docs` before broad implementation.

## ADR conflicts

If a recommendation or implementation contradicts an existing ADR, surface that conflict explicitly instead of silently replacing the decision.
