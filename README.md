# ai-kit

[![CI](https://github.com/yusufkaracaburun/ai-kit/actions/workflows/test.yml/badge.svg)](https://github.com/yusufkaracaburun/ai-kit/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**The agile lifecycle as Claude Code + Cursor primitives.** Stack-agnostic.
Pure Bash + Markdown. One canonical source emits skills, slash commands and
rules to both hosts, and subagents and hooks to Claude Code — no per-host duplication, no
runtime daemon, no network calls, no telemetry.

**Quickstart (Claude Code):**

```text
/plugin marketplace add yusufkaracaburun/marketplace
/plugin install ai@yusufkaracaburun
/ai:setup     # once per repo
/ai:next      # what to work on first
```

Cursor and other hosts: see [Install](#install).

![/ai:next ranking this repo's open work](docs/assets/demo.gif)

| Primitive | Count | Reaches |
| --------- | -----:| ------- |
| Skills | 33 | Claude Code · Cursor |
| Subagents | 7 | Claude Code |
| Slash commands | 9 | Claude Code · Cursor |
| Hooks | 19 plugin-wired entries over 15 scripts (`workflow/hooks/hooks.json`) | Claude Code |
| Rules | 38 canonical mini-rules | Cursor · Claude Code (via emitter) |
| Curated companions | 24 MCP servers · 28 hook recipes · 23 plugins | Recommend-only — never auto-installed |
| Repo templates | 5 baseline files (`.editorconfig`, `.gitattributes`, `CODEOWNERS`, `renovate.json`, `.envrc`) | Drop-in via `/ai:setup` |

[Mental model](docs/mental-model.md) · [Architecture](docs/architecture.md) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)

## Install

**Claude Code plugin (recommended).** Self-contained — no global clone, `/plugin marketplace update` plus `claude plugin update ai@yusufkaracaburun` handle version bumps ([update steps](docs/install-plugin.md#update)):

```text
/plugin marketplace add yusufkaracaburun/marketplace
/plugin install ai@yusufkaracaburun
```

The `yusufkaracaburun/marketplace` catalog ([repo](https://github.com/yusufkaracaburun/marketplace))
hosts ai-kit and future plugins behind one stable address.
[docs/install-plugin.md](docs/install-plugin.md) covers scope (user vs. project) + the trade-offs.

**Cursor or other hosts (one-line curl).** Clones into `~/.local/share/ai-kit` and links the skills globally:

```bash
curl -fsSL https://raw.githubusercontent.com/yusufkaracaburun/ai-kit/master/install.sh | bash
```

- **Project-only** (no machine-wide symlinks): append `-s -- --no-global` to `bash`.
- **Pin a release**: `… | AI_KIT_REF=v2.12.0 bash` (see [tags](https://github.com/yusufkaracaburun/ai-kit/tags) for the current one).
- **Update later**: `~/.local/share/ai-kit/install.sh --update`.

**Are you an AI agent doing the install?** Follow [docs/install-for-agents.md](docs/install-for-agents.md) — a self-contained prompt with detection, verification, and reporting steps.

## First run

In any project, inside Claude Code or Cursor:

```bash
/ai:setup
```

`/ai:setup` writes `AGENTS.md`, symlinks the skills into the project
(when a global install already serves them, it asks first),
drops a `.ai-kit-setup` marker, and detects your stack. The default mode
(`solo-both`) needs no input.

First moves:

- `/ai:status` — confirm install is healthy.
- `/ai:grill-with-docs` — stress-test your next idea before you build it.
- `/ai:review` — second pass on a diff before opening the PR.
- `/ai:which "<intent>"` — pick a skill if unsure.

## The agile lifecycle

33 skills covering one loop — idea to retro:

| Phase | Skills |
| ----- | ------ |
| Ideation | `grill-with-docs` · `to-prd` · `should-i-use` · `validate-idea` |
| Development | `to-issues` → `triage` → `tdd` · `design-to-code` · `clone-website` |
| Testing | `review` · `qa` · `diagnose` · `score` |
| Deployment | project release procedure (see `deployment-on-demand` rule) |
| Ops & review | `retro` · `feedback` · `workflow-audit` |
| Session continuity | `checkpoint` ↔ `resume` |
| Cross-cutting | `setup` · `setup-gh-workflow` · `recommend-rules` · `recommend-tools` · `audit-architecture` · `optimize` |
| Automation | `autonomous` (AFK queue drainer — wraps `tdd` → `review` → PR) |

9 slash commands: `/ai:doctor` · `/ai:dedupe` · `/ai:status` · `/ai:which` · `/ai:upgrade` · `/ai:no-globals` · `/ai:prefer-plugin` · `/ai:hygiene` · `/ai:phase`.

See [docs/mental-model.md](docs/mental-model.md) for the "which skill, when" table and lifecycle diagram.

## Companion tools

ai-kit **wires** companion tools without vendoring them. `/ai:recommend-tools`
detects which fit and writes the integration glue or surfaces the install
command; install the tools from their own upstreams.

**Glue-wired** (ai-kit writes `AGENTS.md` block, Claude Code hook, `wiki/`
scaffold):

- **graphify** — codebase knowledge graph. Scoped subgraph per query instead of raw grep. `/ai:setup` offers it on repos with about 500 code files or more that graphify can parse.
- **caveman** — token-compressed agent responses (~65% fewer output tokens), plus the `cavecrew-*` sub-agents. Universal: `/ai:setup` **asks** for it in Tier A (default yes) and installs via the official plugin CLI on an explicit yes. Never silent — activation is machine-wide, and the prompt says so.
- **llm-wiki** — self-maintaining knowledge base for non-code documents.

**Recommend-only** (deterministic scorer reads vendored `standards/external/*.json`
tables; user runs the install command):

- **24 MCP servers** — context7, playwright, github, supabase, postgresql,
  stripe, redis, mysql, obsidian, firecrawl, exa, … (full list:
  [`standards/external/mcp-servers.json`](standards/external/mcp-servers.json))
- **28 hook recipes** — prettier-format, eslint-fix, black-isort, ruff, gofmt,
  rustfmt, laravel-pint, phpstan, cargo-clippy, gitleaks-scan, commitlint,
  branch-guard, large-diff-warn, … (full list:
  [`standards/external/hooks-patterns.json`](standards/external/hooks-patterns.json))
- **23 Claude Code plugins** — claude-mem, tdd-guard,
  ask-questions-if-underspecified, claude-md-management, skill-creator,
  github, laravel-boost, frontend-design, lazyweb, chrome-devtools-mcp,
  typescript-lsp, php-lsp (full list:
  [`standards/external/plugins.json`](standards/external/plugins.json))

Glue templates live in [context/templates/companions/](context/templates/companions/);
repo baseline files in [context/templates/repo/](context/templates/repo/).

## Feedback loop

ai-kit at < 50 users has no telemetry pipeline. Real friction surfaces via
one skill:

- **`/ai:feedback`** — guided capture of one piece of feedback (friction,
  surprise, clarity, gap, win). Redacts paths + secrets, opens a GitHub
  issue against the ai-kit repo. Never publishes without preview.

The loop: `/ai:feedback` → `/ai:triage` → strong themes become `/ai:to-prd`
PRDs; specific failures become eval cases under `tests/eval/` → CI gate.

## How it's wired

Two install paths, pick one:

1. **Plugin** (Claude Code) — self-contained. `/plugin install` ships everything
   the slash-commands need under `${CLAUDE_PLUGIN_ROOT}`. No global symlinks,
   no clone to maintain.
2. **Global symlinks** (Cursor + Claude Code legacy) — the one-line curl
   installer clones into `~/.local/share/ai-kit` and `install-global.sh`
   symlinks skills into `~/.claude/skills` + `~/.agents/skills`, subagents and
   commands into `~/.claude/`, and commands into `~/.cursor/commands`, for the
   hosts listed in `~/.config/ai-kit/hosts` (asked once, or detected).
   Skip with `--no-global` for project-only mode.

Either way, **`/ai:setup`** bootstraps `AGENTS.md`, project skills,
and the `.ai-kit-setup` marker — works the same against both install paths.

`AGENTS.md` is the agent-agnostic entry point; skills route from there. Three-layer
source → distribution → host model and per-primitive routing: see
[docs/architecture.md](docs/architecture.md). "I want to add X — which primitive?":
see [docs/primitives.md](docs/primitives.md).

## Troubleshooting

| Issue | First thing to try |
| ----- | ------------------ |
| `/ai:setup` not found | Plugin: re-run `/plugin install ai@yusufkaracaburun` and restart Claude Code. Curl-install: re-run `install-global.sh` and verify the `setup` symlinks |
| ai-kit root unknown | Plugin: `${CLAUDE_PLUGIN_ROOT}` is set by Claude Code — restart it. Curl-install: set `AI_KIT_ROOT` or re-run `install-global.sh` |
| Skills missing in Cursor | Reload the window, check `~/.agents/skills` (or the project `.cursor/skills`) resolves |
| Re-configure a project | `/ai:setup` again (keep/change/skip per branch) or `rm .ai-kit-setup` |
| Usage log empty | `export AI_KIT_USAGE=1` and open a new shell |

Full list: [docs/troubleshooting.md](docs/troubleshooting.md).

## Privacy & local data

No telemetry. The board hooks and scripts call GitHub through your own `gh`. Outside the project (where it writes the
`.ai-kit-setup` marker and setup files) ai-kit writes only local paths:

- Install and plugin state: `~/.config/ai-kit/root`, `~/.config/ai-kit/hosts`,
  the `~/.config/ai-kit/plugin-current` link, and skill, subagent, command and
  rule links under `~/.claude/{skills,agents,commands,rules/ai-kit}`,
  `~/.agents/skills` and `~/.cursor/commands`.
- Session hooks: claims in `~/.config/ai-kit/claims/`, recovery records in
  `~/.config/ai-kit/sessions/` (last status block and the start of each agent
  brief, private to you, removed 7 days after their last change) and kills logged to
  `~/.local/state/ai-kit/session-reap.log`, the board drift list per project in
  `~/.cache/ai-kit/board-drift/`.
- Only when you ask: the toggle markers `~/.config/ai-kit/{no-globals,prefer-plugin,no-global-rules}`,
  the `recommend-rules` cache in `~/.cache/ai-kit/`, path rewrites by
  `/ai:rename-housekeeping` in `~/.claude/*.md`, `~/.claude/rules/**`,
  `~/.claude/projects/*/memory/**`, `~/.cursor/**/*.md`, `~/.codex/**/*.md` and
  `~/.gemini/**/*.md`, backups made before it or caveman/ponytail cleanup edit
  files, in `~/.claude/.backups/`, the opt-in rename hook
  (`~/.claude/hooks/rename-detector.sh`, its `~/.claude/settings.json` entry and
  `~/.claude/known-projects.json`), caveman and ponytail cleanup in
  `~/.claude/settings.json`, and with `AI_KIT_USAGE=1` a skill-usage log at
  `~/.local/state/ai-kit/usage.jsonl` (skill name, event, project basename; never
  paths, prompts, or file contents). `retro` reads it; `bin/usage-purge.sh`
  wipes it. Full data contract (every path above) + the Claude Code auto-log hook JSON snippet:
[SECURITY.md](SECURITY.md).

The plugin's `context-drift-check.sh` hook is opt-in per project:
it fires only where `/ai:setup` recorded it as wired. After an edit it nudges you to update
`CONTEXT.md` or an ADR when you change code those docs name. Deterministic
shell, no LLM, silent when no such docs exist. `issue-card.sh` is opt-in too
(`branches.issue_card_hook` = `wired`): it holds `gh issue create` to the repo's
own `.md` issue templates (a story, task or bug needs `--parent` where an epic
template exists) and fills the new issue's empty type, Priority and Status.
Its board step runs in every repo: each new issue goes on the repo's board.

## Contributing

Pure Bash + Markdown, no build step. `./tests/bin/run-all.sh` runs the suite in
parallel; CI runs the same on every push. See [CONTRIBUTING.md](CONTRIBUTING.md) for
skill-authoring rules and [docs/eval.md](docs/eval.md) for the eval harness.

## License & provenance

ai-kit is licensed [MIT](LICENSE). It incorporates work from these MIT-licensed
upstreams:

| Upstream | What we took |
| -------- | ------------ |
| [mattpocock/skills](https://github.com/mattpocock/skills) | Workflow skills |
| [ciembor/agent-rules-books](https://github.com/ciembor/agent-rules-books) | Book mini rules |
| [mattpocock/sandcastle](https://github.com/mattpocock/sandcastle) | Sandcastle templates |
| [garrytan/gstack](https://github.com/garrytan/gstack) | Concepts → review, qa, ship |
