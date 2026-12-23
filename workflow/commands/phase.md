---
description: Read or flip the project lifecycle phase (development | production) — calibrates every ai-kit skill's default caution.
argument-hint: "[development|production]"
allowed-tools: Bash
---

Read or set this project's lifecycle phase.

!`bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-phase.sh" $ARGUMENTS`

If no argument: prints the current phase (default `production` when unset).

If the user passed `development` or `production`: the marker key
`branches.lifecycle` is updated. The canonical rule
`project-lifecycle.mini.md` reads this key and emits the matching behaviour
contract on every session — restart Claude Code to apply.

If the script cannot run and you edit `branches.lifecycle` in `.ai-kit-setup` by hand, still print `lifecycle: <old> → <new>`.

Phase semantics live in `standards/rules/project-lifecycle.mini.md`. Summary:

- `development` — no real users, data resetable, edit landed migrations, no
  backwards-compat shims, no defensive code for impossible cases.
- `production` — additive migrations, keep the old form for clients outside the
  repo, destructive ops gated.

For a full re-setup walkthrough use `/ai:setup` instead.
