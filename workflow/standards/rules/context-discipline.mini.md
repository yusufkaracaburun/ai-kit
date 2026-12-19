---
name: context-discipline
description: Token-budget discipline — grep before read, delegate wide exploration, lean on CONTEXT.md
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Context discipline

An agent drowning in context gives vaguer answers and misses details. Apply this always, not only near the limit.

- **Search before read.** `grep` / `find` / `Glob` to locate, `Read` only the slice that matters.
- **Delegate sweeps.** A repo-wide search or "find all callers of Y" goes to a sub-agent (`Explore` / `ai:explore`), so only the conclusion comes back. A `grep` in a file you already named is not a sweep.
- **Cached truth first.** Read `CONTEXT.md` (domain glossary) and `docs/adr/` before code. If they contradict what you would derive, trust the docs and verify only the conflict. Never re-explore a module across sessions.
- **Open the named section** of a SKILL.md, ADR or CONTEXT.md, never a whole one because it might be relevant.
- **Quote `file:line`** in chat instead of pasting blocks. A persisted doc (`docs/`, an audit table, an issue body meant to last) cites the path plus a symbol, never a line number: lines shift and nothing checks them.
- **Two sources conflict:** prefer the more recently changed (`git log` on the file), not the more recently read.
- **Keep always-loaded files lean.** Root `CLAUDE.md` / `AGENTS.md` and pathless `.claude/rules/` load every session: under 200 lines, only what every session needs. Directory notes go to `<subdir>/CLAUDE.md`, stack conventions to path-scoped rules, procedures to skills.
