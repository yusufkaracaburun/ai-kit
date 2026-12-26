# Install ai-kit as a Claude Code plugin

A third install channel (alongside the symlink-install and project-bootstrap). Plugin install gives you marketplace-style discovery and `claude plugin update ai@yusufkaracaburun` updates inside Claude Code, but **only for Claude Code** — Cursor users keep using the symlink-install.

## Install

Inside Claude Code:

```text
/plugin marketplace add yusufkaracaburun/marketplace
/plugin install ai@yusufkaracaburun
```

The first command registers the catalog at `https://github.com/yusufkaracaburun/marketplace/blob/master/.claude-plugin/marketplace.json` — a standalone marketplace listing ai-kit (and any future plugins under `yusufkaracaburun`). The second installs the `ai` plugin from that marketplace; `source.url` in the catalog points back at `https://github.com/yusufkaracaburun/ai-kit.git`, subdir `workflow`, pinned to the latest release tag.

After install, Claude Code namespace-prefixes plugin skills: `/ai:setup`, `/ai:tdd`, etc. Slash commands likewise get the prefix: `/ai:doctor`. Subagents (`explore`, `reviewer`, `qa-runner`, `verifier`, `judge`, `builder`, `designer`) become discoverable via the Task tool.

> **3.0 rename.** Until ai-kit 3.0 (2026-05-23, numbering from before the
> 1.0.0 version reset) the plugin was named
> `ai-kit` and skills were prefixed `aikit-` — `/plugin install
> ai-kit@yusufkaracaburun` then `/aikit-setup`. The plugin is now
> named `ai` and skills lost the prefix — `/plugin install
> ai@yusufkaracaburun` then `/ai:setup`. Users on the legacy path
> must re-run the new install commands.

## Update

```text
/plugin marketplace update yusufkaracaburun
! claude plugin update ai@yusufkaracaburun
/reload-plugins
```

The marketplace update alone leaves the plugin cache on the old version; `! claude plugin update ai@yusufkaracaburun` from the prompt moves it. Run both once per machine (the plugin cache is user-level), then `/reload-plugins` in every other open session (a session started later picks up the new version itself), then `/ai:upgrade` per app. A release that adds a hook event needs a full session restart; `/reload-plugins` does not register new hook events.

The catalog repo pins `source.ref` to a release tag. After each ai-kit
release, the catalog repo's `.claude-plugin/marketplace.json` is bumped
to the new tag (see `bin/release.sh` — it prints a copy-paste reminder).
Claude Code only fetches a new copy when the version or `ref` changes.

## Uninstall

`marketplace remove` does **not** auto-uninstall plugins it cataloged —
uninstall them first, then drop the catalog:

```text
/plugin uninstall ai@yusufkaracaburun
/plugin marketplace remove yusufkaracaburun
```

List what you have before removing anything:

```text
/plugin                              # installed plugins + their marketplace
/plugin marketplace list             # registered catalogs
```

### Filesystem fallback

If `/plugin marketplace remove` errors, nuke on disk and restart Claude
Code so it refreshes its plugin state:

```bash
rm -rf ~/.claude/plugins/marketplaces/yusufkaracaburun/
rm -rf ~/.claude/plugins/cache/yusufkaracaburun/
```

## Plugin vs symlink-install — pick one

You can technically run both at the same time. `ai-kit-doctor.sh` will warn you when it detects both. Pick one channel for updates to avoid stale-version confusion:

| You want… | Use… |
| --- | --- |
| Cursor support, full local control, agent-agnostic | Symlink-install (`install.sh`) |
| Claude Code only, marketplace discovery, version pin | Plugin install |
| Both Cursor and Claude Code, and you'll manage updates yourself | Symlink-install only |
| Quickest Claude Code onboarding | Plugin install |

If you switch from symlink to plugin, run `bin/ai-kit-no-globals.sh on` to suppress the doctor warning about missing global symlinks.

## What the plugin includes

Bundled (via `workflow/.claude-plugin/plugin.json`):

- All 33 skills (`workflow/skills/`)
- All 7 subagents (`workflow/agents/explore`, `workflow/agents/reviewer`, `workflow/agents/qa-runner`, `workflow/agents/verifier`, `workflow/agents/judge`, `workflow/agents/builder`, `workflow/agents/designer`)
- All 9 slash commands (`workflow/commands/*.md`)
- The PostToolUse skill-logging hook (`workflow/bin/hooks/post-skill-log.sh` +
  `workflow/bin/log-skill.sh`, wired by `workflow/hooks/hooks.json`).
  Opt-in: silent no-op unless `AI_KIT_USAGE=1` is set in the env. Resolves
  the bundled `log-skill.sh` via `${CLAUDE_PLUGIN_ROOT}`, no project paths
  required.
- The SessionStart peer-sessions hook (`workflow/bin/hooks/peer-sessions-check.sh`,
  ADR-0014). Fires on every session start except in a subagent: with live
  peers it injects the peers table and the protocol, in a lead session the
  protocol, otherwise a one-line pointer. In a project with `.ai-kit-setup`,
  the first interactive session without a live lead gets `role=lead`. It
  resolves `${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-claim.sh` and reads the
  protocol from `${CLAUDE_PLUGIN_ROOT}/standards/rules/session-coordination.mini.md`.
  A session of the same project that ended without `release` (a crash, a kill)
  is listed with its last status block and the agents that never handed back,
  until a session runs `ai-kit-claim.sh pickup <session>` or 7 days have
  passed. `/ai:resume` uses the same record.
- The SessionStart and SessionEnd global-rules hook
  (`workflow/bin/hooks/global-rules-link.sh`, ADR-0015). Keeps
  `~/.claude/rules/ai-kit` pointing at the `rules/` dir of the newest version
  in the plugin cache. That dir holds every universal always-on rule,
  pre-emitted by `bin/sync-plugin-rules.sh`, so Claude Code loads them natively
  in every project on the machine. The session that ran `claude plugin update`
  re-points the link when it ends, so the next session starts on the new
  rules. Opt out machine-wide: `bin/ai-kit-no-global-rules.sh on`.
- The PreToolUse lead-guard hook (`workflow/bin/hooks/lead-guard.sh`). In a
  session whose claim says `role=lead`, denies code edits, write/test/build
  Bash commands, Paper write tools and chrome actions on the main thread; memo
  and scratch paths (`~/.claude/`, `.agents/memory/`, `.planning/`, `/tmp`,
  `$TMPDIR`), Claude Code settings files (`.claude/settings.json`,
  `.claude/settings.local.json`, for `/update-config`), coordination actions
  (`CONTEXT.md`, `docs/decisions.md`, `docs/roadmap.md`, `git add` of literal
  files, `git worktree remove`, `git branch -d`, `gh issue create|edit|comment|close`,
  screenshots), `docs/adr/*.md`, a `CHANGELOG.md` that exists in HEAD, one test
  case file, `shellcheck`, the release script, `git commit` and `git push`
  (`review-gate.sh` checks the review approval), `gh pr create`, `gh pr merge`
  without `--delete-branch`, and subagents pass.
  Turn it off with `ai-kit-claim.sh set role=build`. ADR-0017.
- The UserPromptSubmit lead-nudge hook (`workflow/bin/hooks/lead-nudge.sh`). In a
  `role=lead` session, prints one line restating the lead reply contract before
  each user prompt; a session with no role, while peers are live, is asked to
  register one; silent otherwise. ADR-0017.
- The advisory project hooks: `search-delegation-check.sh` and
  `build-delegation-check.sh` (PreToolUse), `phase-check.sh`
  (UserPromptSubmit) and `context-drift-check.sh` (PostToolUse). Each is
  silent in a project without `.ai-kit-setup` and follows its
  `branches.<name>_hook` choice there; context-drift fires only on `wired`.
  `/ai:upgrade` removes the copies older setups left in `.claude/hooks/`.
  ADR-0018.
- The issue-card hook (`workflow/bin/hooks/issue-card.sh`, PreToolUse and
  PostToolUse on Bash). Denies `gh issue create` when the body lacks the `##`
  headings of every `.github/ISSUE_TEMPLATE/*.md`, or cannot be read; where an
  `epic` template exists it also denies a story, task or bug without
  `--parent`; after the create it sets type, Priority and Backlog where they are empty. These
  checks are off unless the marker has `branches.issue_card_hook` = `wired`
  (`write-setup-marker.sh --issue-card-hook=wired`) and the repo has `.md`
  templates. The board step runs in every repo: each github.com issue URL a
  create prints on its own line goes on that repo's board in Backlog (Todo on a
  board without it), unless it is already on a board; no board or a failed add
  is a message to the agent with the issue URL. It adds no new hook event, so
  `/reload-plugins` picks it up.
- The brief-gate hook (`workflow/bin/hooks/brief-gate.sh`, PreToolUse on
  `Agent` and `Task`, `role=lead` sessions only). Denies a brief without its
  required blocks (ADR-0021). In a github.com repo a build or design brief also
  needs a line `Card: #N` or `Card: none`; once accepted, the card moves to
  Doing through `gh`. A failed move is a message, and no board means no message.
- The merge-reminder hook (`workflow/bin/hooks/merge-reminder.sh`, PostToolUse
  on Bash). After `gh pr merge` it lists the still open issues the merged pull
  request names, with their column. It changes nothing.
- The board drift list (`workflow/bin/ai-kit-board-drift.sh`). Names open cards
  whose column does not match merged pull requests or worktrees. A lead session
  sees the last list at start, and a list older than 4 hours is redone in the
  background; `/ai:checkpoint` runs it at once.
- The SessionStart and SessionEnd session-reap hook
  (`workflow/bin/hooks/session-reap.sh`). Kills detached processes an ended
  session left running and logs each kill to
  `${XDG_STATE_HOME:-~/.local/state}/ai-kit/session-reap.log`. Desktop apps
  under `/Applications` and `~/Applications`, such as Docker Desktop, are left
  running, and so is a script on a runtime inside such an app.

**Not bundled** (intentionally):

- Project rules — emitted into a project at `/ai:setup` time (`bin/emit-rules.sh`); plugin context can't write into your project repo. `bin/bootstrap-project.sh` emits only stack rules into `.claude/rules` while `~/.claude/rules/ai-kit` resolves and the opt-out is absent; otherwise it adds the universal set (ADR-0015).

`bin/*.sh` (everything the slash-commands invoke) lives at `workflow/bin/`; the
repo-root `bin/` (like `standards/`, `context/`, `orchestration/`, `CHANGELOG.md`) is a
symlink into `workflow/`, so there is one copy and nothing to sync. Plugin commands resolve `${CLAUDE_PLUGIN_ROOT}/bin/<script>.sh`, so
the global clone is not required — `/plugin install` alone is enough.

### Opt-in usage logging

If you want local usage stats (no network, no telemetry — JSONL in
`${XDG_STATE_HOME:-~/.local/state}/ai-kit/usage.jsonl`), set
`AI_KIT_USAGE=1` in the env Claude Code runs under. Inspect with
`bin/usage-stats.sh`; wipe with `bin/usage-purge.sh`. Both plugin and
symlink installs honour the same flag and write to the same file.

## Local development

Test plugin changes without re-publishing:

```bash
claude --plugin-dir /Users/<you>/Sites/localhost/ws/ai-kit/workflow
```

Inside Claude Code, `/reload-plugins` picks up edits without restart, except a newly added hook event: that needs a full restart.

To validate the manifest before committing:

```bash
claude plugin validate /Users/<you>/Sites/localhost/ws/ai-kit/workflow
```

## Verify install

```text
/plugin                       # list installed plugins
/ai:doctor                 # routes through the wrapper if commands loaded
```

Or via the doctor script directly (curl-install only — plugin users get this
via `/ai:doctor`):

```bash
~/.local/share/ai-kit/bin/ai-kit-doctor.sh
```

The doctor's `Plugin install` section now reports whether the plugin manifest exists and whether its version matches `VERSION`.
