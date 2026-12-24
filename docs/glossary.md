# ai-kit glossary

Alphabetical reference for every term that recurs in ai-kit code, docs, and skills. One canonical definition each — if the same idea has two names, this file picks one and aliases the rest.

For how the terms fit together see [architecture.md](architecture.md); for "which primitive should I reach for?" see [primitives.md](primitives.md).

---

### Agent

The host that runs Claude — the IDE or CLI loading ai-kit's artifacts. ai-kit supports two: Claude Code and Cursor.

**Not** a synonym for *subagent*. A subagent is a child context spawned *by* the agent. When ai-kit docs say "agent-agnostic" they mean "works in any host," not "works in any subagent."

### AGENTS.md

The agent-agnostic project entry-point in every ai-kit-bootstrapped repo. Template lives at `context/templates/AGENTS.md.template`; the bootstrapped copy at `<project>/AGENTS.md` routes the host to skills, rules, and `CONTEXT.md`.

**Not** the same file as `.claude/agents/` or `workflow/agents/`. Those are subagent directories.

### Bootstrap

The act of initializing ai-kit in a project: `bin/bootstrap-project.sh` or running `/ai:setup` in the host. Produces `AGENTS.md`, `docs/agents/workflow.md`, `docs/agents/triage-labels.md`, the `.ai-kit-setup` marker, and symlinked skills/agents/commands.

### CHANGELOG.md

Repo-root changelog in Keep a Changelog format; `bin/release.sh` prepends one entry per release. Feature additions = minor bump.

### Checkpoint

One of the three points of the lead contract where a hook checks the form (ADR-0021): the brief out to a subagent (`brief-gate.sh`), the report back from it (`report-gate.sh`), and the reply to the owner (`question-gate.sh` and `lead-reply-check.sh`). The hooks check form, not truth.

### Claim role

The `role` field of a session's claim in `~/.config/ai-kit/claims/<session_id>.md` (`lead`, `build`, `design`, `e2e`, `review`), set with `ai-kit-claim.sh set role=<role>` (ADR-0014). `role=lead` is the switch for *lead-guard*; changing the role is its only override.

### CLAUDE.md

Claude Code's project-memory file. ai-kit prefers `AGENTS.md` + `CONTEXT.md` for agent-agnostic reach; users on Claude Code only may keep a `CLAUDE.md` referencing those.

### Command

See *Slash command*.

### CONTEXT.md

The per-project context file: domain model, stack, recent ADRs index. Skills read this first. Bootstrap does not write it; `grill-with-docs` creates it when the first term is resolved.

### Doctor

`bin/ai-kit-doctor.sh` — diagnostic script that validates the install (global, project, or both) and reports blockers/warnings with exit codes 0/1/2.

### Early stop

A builder or designer report whose first line reads "Blocked on" and a word, or "Blocked:" or "Question:" with a reason, or whose first heading is "Blocked" or "Question". `report-gate.sh` passes it without its required section. After "Blocked:" or "Question:", a reason of none, n/a, nothing, no, a dash or a question mark does not count (ADR-0021).

### Emitter

A script in `bin/` that converts a single canonical source into one or more derived files. `bin/emit-rules.sh` turns `standards/rules/*.mini.md` into host-specific rule files (Cursor `.mdc`, Claude Code `.claude/rules/*.md`). `bin/emit-agents.sh` keeps a marked region of a subagent's `workflow/agents/<name>.md` generated from named sections of its source `SKILL.md`, so shared reference content has one home.

Use this pattern whenever an artifact needs per-host translation, or shares content with another artifact, in a way a symlink cannot solve.

### Frontmatter

The YAML block between `---` lines at the top of a skill / agent / command file. Fields differ per primitive:
- Skill: `name`, `description` (required)
- Subagent: `name`, `description`, `tools` (required)
- Slash command: `description`, `argument-hint`, `allowed-tools`, `model` (all optional)

### Global channel

The machine-wide path through which ai-kit reaches every project without per-repo files: the Claude Code plugin (`ai@yusufkaracaburun`) or the legacy symlink-install. Recorded per project as `global_channel_available` in `.ai-kit-setup` (ADR-0012). Since ADR-0015 it also carries the *global rules*. Cursor has no plugin channel; it reads skills from `~/.agents/skills`.

### Global install

The machine-wide install path. `bin/install-global.sh` creates symlinks under `~/.claude/`, `~/.agents/`, `~/.cursor/` for the hosts in `~/.config/ai-kit/hosts` (asked once, or detected). Opt out per machine with `bin/ai-kit-no-globals.sh on`.

### Global rules

Every `universal: true` + `default_mode: always-on` rule, pre-emitted into the plugin's `rules/` and linked at `~/.claude/rules/ai-kit` by the plugin's SessionStart hook, so Claude Code loads them in every session on the machine (ADR-0015). Pathless ones load at start; `paths:`-scoped ones on touch. Opt-out: `~/.config/ai-kit/no-global-rules`. Bootstrap writes per-repo copies only when that link does not resolve or the opt-out is set.

**Not** the same as *stack rules*, which stay per repo.

### Head lead

The *lead* the owner names as lead of leads for sessions in other repos. It records the link with `ai-kit-claim.sh link <session-id>...` (`unlink` undoes it) and is the only session that asks the owner about a choice that spans repos (ADR-0021). A session has one head lead at a time.

### Hook

A shell script registered in `.claude/settings.json` (or, for the plugin, `workflow/hooks/hooks.json`) that fires on host events. Plugin-shipped, among others: the PreToolUse hooks `lead-guard.sh` (denies work tools to a *lead* session's main thread, and claim writes to any subagent; ADR-0017), `commit-guard.sh` on Bash (denies an agent's `git commit -a` and `--no-verify` on commit or push, in every repo), `brief-gate.sh` on `Agent`/`Task` (also moves the card on the brief's `Card:` line to Doing) and `question-gate.sh` on `AskUserQuestion` (every session); `report-gate.sh` (SubagentStop) and `lead-reply-check.sh` (Stop), the lead contract checkpoints of ADR-0021; a PostToolUse hook (`bin/hooks/post-skill-log.sh`) matching `^Skill$` for usage logging; a PostToolUse hook `merge-reminder.sh` on Bash (after a merge, lists the still open issues the pull request names); a UserPromptSubmit hook `lead-nudge.sh` (re-injects the lead reply contract per prompt); and on SessionStart `peer-sessions-check.sh` (runs at every session start: writes the claim with the project root, gives the first interactive session in a set-up project the lead role, prints the peer table when peers are live, and shows a lead the last list of `ai-kit-board-drift.sh`; ADR-0014, ADR-0021), `global-rules-link.sh` (keeps `~/.claude/rules/ai-kit` pointing at the plugin's *global rules*; ADR-0015), `upstream-release-check.sh`, and `session-reap.sh` on both SessionStart and SessionEnd (kills detached processes left behind by ended sessions). Also plugin-shipped and gated on the project's `.ai-kit-setup` (ADR-0018): `search-delegation-check.sh` and `build-delegation-check.sh` (PreToolUse), `phase-check.sh` (UserPromptSubmit), the opt-in `context-drift-check.sh` (PostToolUse), and `issue-card.sh` (PreToolUse and PostToolUse on Bash; its template checks are opt-in, its PostToolUse half puts every new issue on the repo's board in every repo).

Event types: `PreToolUse`, `PostToolUse`, `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `Stop`, `SubagentStart`, `SubagentStop`, `Notification`.

### Host

Synonym for *Agent* in the "IDE / CLI" sense. This glossary uses *agent* for that meaning and reserves *host* for ambiguous contexts where "agent" could be misread as "subagent."

### Known limits

The part of the header of `workflow/bin/hooks/lead-guard.sh` that lists what the *lead-guard* still passes. It is the one list; the rule and ADR-0017 point to it. In summary: tools and writes it does not know by name (MCP writes other than Paper and Claude-in-Chrome included); ordinary bash it does not look into (`{ ...; }`, a function, an if/then or do body, after `!`, a quoted command name); git commands that pass on purpose (`git mv`, `git pull`, `git worktree add`); a script run from a temp dir; zsh-only syntax; spellings chosen to get around a check; and what other tools do with an allowed form.

### Lead

The one session per repo that owns push/merge order and the board (ADR-0014). In a project set up with the kit (`.ai-kit-setup` in the main checkout), the first session on the repo becomes lead at start, also when it works alone: `peer-sessions-check.sh` writes `role=lead` into its claim when the project (the physical path of its main checkout, so a symlinked folder is the same project) has no live lead (a lead claim from before roots existed counts by its working directory), and a later session's start context names the lead. Elsewhere a session is lead only when it sets the role itself. A released claim, a role switch (`ai-kit-claim.sh set role=build`) or a session that is no longer live frees the role for the next session that starts. Only a live interactive terminal session becomes lead this way: the registry entry of its live process says `kind` interactive and every entrypoint present (registry and `CLAUDE_CODE_ENTRYPOINT`) is `cli`, or, when no live entry carries `kind`, `CLAUDE_CODE_ENTRYPOINT=cli` alone decides; subagents, headless runs and sessions the registry does not list never do. Under the lead contract (ADR-0021, with the lead rights in the ADR-0017 amendments) the lead never makes work: it delegates, coordinates, checks, judges and keeps the records. It commits, pushes and merges itself after a review-gate APPROVE, edits the changelog and decision records, runs one test file, a lint or a type check, opens a pull request, closes an issue, and runs the release after the owner's go. A deploy goes to an agent after the owner approves it. Every reply opens with a Doing / Where / Needs-you / Advice status block, and no agent claim reaches the user without evidence.

### Lead-guard

The plugin's PreToolUse hook `workflow/bin/hooks/lead-guard.sh`. For a session with *claim role* `lead`, which the first session on a kit-set-up repo gets automatically, it denies work on the main thread: Edit/Write on repo files, mutating or heavy Bash, Paper write tools and Chrome write tools. Subagents (except that a subagent may not run `ai-kit-claim.sh set`, `link`, `unlink` or `release`, in any session; `show`, `lead` and `prune` pass), memo or scratch paths (Bash writes included), `~/.config/loadmaster/config.toml`, Claude Code settings files (`.claude/settings.json`, `.claude/settings.local.json`) and the lead's own actions pass: the changelog and decision records, commit, push and merge after a review-gate APPROVE, one test file inside the repository, a lint or a type check (also a project's own runner, such as `vitest run <file>`, `pest <file>` or `tsc --noEmit`), opening a pull request, closing an issue, and the release after the owner's go (ADR-0017). A full suite, an end-to-end run, a build, an install and a deploy are not among them; they go to an agent. What it still passes is the *known limits* list in its header. The only override is changing the role.

### Lead-nudge

The plugin's UserPromptSubmit hook `workflow/bin/hooks/lead-nudge.sh`. For a session with *claim role* `lead`, it prints one line before each user prompt that restates the lead reply contract, including slash commands, relayed peer messages and turns that carry an agent result or task notification; only `!bash` stays silent. On every prompt, in every session, it removes the session's *question marker*. A session whose claim has no role gets a one-line request to register one while other sessions are live (ADR-0017).

### Linked session

A session the *head lead* linked with `ai-kit-claim.sh link`. Its claim holds `head_lead` and `head_lead_name`, its start context names the head lead, and its status block carries `Lead: <name>`. A repo lead asks the owner about its own repo only. A bare `unlink` on the linked side, `unlink <id>` on the head lead, or `release` on either side ends the link at once; a bare `unlink` on the head lead removes only its own head link. `prune` ends a link when a session dies.

### Marker

The `.ai-kit-setup` file at a project root. Indicates the project has been bootstrapped and records the setup mode (`solo-both`, `project-only`, `brownfield`, etc.). Written by `bin/write-setup-marker.sh`.

### Plugin

A Claude Code distributable bundle of skills + agents + commands, defined by `workflow/.claude-plugin/plugin.json` and catalogued in `.claude-plugin/marketplace.json` of the separate `yusufkaracaburun/marketplace` repo. **Claude Code-only**; Cursor users keep using the symlink install.

### PostToolUse hook

A hook event firing after a tool call completes. ai-kit ships three: one matches `^Skill$` and logs to local usage stats, `context-drift-check.sh` matches `Edit|Write|MultiEdit`, and `issue-card.sh` matches `Bash`.

### Primitive

Any first-class artifact type that the host loads: skill, subagent, slash command, hook, rule. The two non-host primitives are *emitter* and *template*.

### Project-only install

Setup mode that skips `install-global.sh` — only the project gets ai-kit assets. Picks: solo developers who want repo isolation, or shared machines where global symlinks would pollute another user's setup.

### Question marker

The empty file `~/.config/ai-kit/questions/<session_id>` that `question-gate.sh` writes when an `AskUserQuestion` passes. `lead-reply-check.sh` reads it to see that the turn asked; `lead-nudge.sh` removes it at the next prompt, and `session-reap.sh`, at session start and end, removes the marker of the ending session and those of dead sessions.

### Rule

Agent-agnostic guidance stored in `standards/rules/<name>.mini.md`. 38 mini-rules shipped today (`ls standards/rules/`). Emitted per host by `bin/emit-rules.sh`.

### Setup

The `/ai:setup` skill (`workflow/skills/setup/SKILL.md`) — the user-facing entry point for project initialization. Wraps `bootstrap-project.sh` and `detect-tooling.sh`.

### Skill

A workflow with `name:` + `description:` frontmatter, auto-discovered by the host. Lives at `workflow/skills/<name>/SKILL.md`. The primary ai-kit primitive — 33 shipped today.

When the host sees a user intent matching a skill's `description`, it loads the SKILL.md body on demand.

### Slash command

A prompt template invoked by `/<name>` in the host. File: `workflow/commands/<name>.md`. Difference from skill: a slash command is *user-invoked* with optional `$ARGUMENTS`, processed before the model sees it; a skill is *auto-discovered* by description match.

### Stack rule

A rule with `universal: false` and a `paths:` scope (laravel-conventions, flutter-conventions, tailwind, …). Chosen per project by `recommend-rules`, emitted into that repo's `.claude/rules/`. Bootstrap writes only these into `.claude/rules` when the global rules link serves the universal set (ADR-0015).

### Subagent

A Claude Code primitive: an isolated child context spawned via the Task tool. Definition: `workflow/agents/<name>.md`, invoked as `subagent_type=ai:<name>`. Use when a skill needs to do heavy work without polluting the main context.

**Cursor and other hosts have no subagent primitive** — skills that delegate must include an inline fallback.

### Symlink install

The default ai-kit distribution mechanism: `bin/install-global.sh` creates symbolic links from `~/.claude/skills/`, `~/.agents/skills/`, etc., back to `~/.local/share/ai-kit/workflow/skills/`. Updates propagate via `git pull` in the source repo.

### Template

A file under `context/templates/` (or `orchestration/`) that `bootstrap-project.sh` copies — with light variable expansion — into a fresh project. Distinct from *emitter*: templates are mostly literal; emitters transform.

### VERSION

The single-source-of-truth version file at the repo root. All derived version fields (plugin manifest, marketplace catalog) must mirror it. `bin/sync-plugin-version.sh` enforces this for the plugin manifest; `bin/release.sh --bump-marketplace` bumps the catalog.

---

## Aliases

- "agent" (host sense) = "host" — this glossary uses *agent*
- "agent" (subagent sense) = "subagent" — this glossary uses *subagent*; never the bare word
- "command" = "slash command" — full name preferred to avoid confusion with `bin/` scripts
- "doctor" = `bin/ai-kit-doctor.sh`
- "the kit" / "ai-kit" — the repository
