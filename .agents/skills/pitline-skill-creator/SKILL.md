---
name: pitline-skill-creator
description: Use when creating, updating, reviewing, or pruning PITLINE project-local skills under .agents/skills, including naming, scope, trigger descriptions, AGENTS.md registration, and avoiding duplicate or overly broad skills.
---

# PITLINE Skill Creator

Use this skill when adding or changing skills for this repository.

## Scope

Project-local skills live under:

```text
.agents/skills/<skill-name>/SKILL.md
```

Only create a new skill when it adds durable PITLINE-specific behavior that existing skills do not already cover.

## Creation Rules

- Use lowercase kebab-case names.
- Keep each skill focused on one repeatable workflow.
- Include only `SKILL.md` unless a script or reference is genuinely needed.
- Do not create README, installation notes, changelogs, or extra documentation inside a skill.
- Register the skill in `AGENTS.md` after creation.
- Prefer updating an existing skill over adding a near-duplicate.

## Required SKILL.md Shape

Every skill must include YAML frontmatter:

```markdown
---
name: skill-name
description: Use when ...
---
```

The description should be explicit enough that an agent knows when to use the skill from metadata alone.

## Review Checklist

- Does this skill solve a recurring PITLINE task?
- Is it project-specific rather than generic advice?
- Does it preserve the current app architecture and validation boundaries?
- Is the body concise enough to load during real work?
- Is there a clear relationship to existing skills?

## Guardrails

- Do not edit Swift, Xcode project files, app resources, entitlements, or generated data while creating skills unless the user explicitly requested both.
- Do not install external skills by name unless the source is known and the user approves any network access.
- Do not add content-publishing or social-media automation skills unless the user explicitly asks for that workflow.
