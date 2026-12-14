# ADR-0017: Lead contract, enforced by a hook

## Status

Decision 1 (the contract text) superseded by [ADR-0021](0021-lead-contract-three-checkpoints.md) (2026-12-12); decisions 2 to 4 and the amendments hold. Extends decision 3 of ADR-0014 (one lead per repo).

Lead-guard tool list superseded by [ADR-0020](0020-paper-replaces-pencil.md), 2026-10-29.

## Context

ADR-0014 made one session per repo the lead, and its 2026-09-29 amendment
said the lead dispatches rather than executes. That stayed a prose rule. Two
mobile app B lead sessions on 2026-10-09/10, both on Opus, show what the rule
did not prevent:

- The lead did 104 Pen edits, 71 Chrome actions and the log redaction inline,
  with the rule loaded.
- The user had to ask "advies?" six times; the lead listed choices without a
  recommendation.
- The open-questions list was re-pasted for about ten turns instead of being
  carried as a count.
- An agent's false claim ("password in review notes") reached the user as
  fact, with no evidence checked.
- 4 of 6 review passes were written by the lead itself as "Lean already.
  Ship." instead of going through a reviewer.
- 55 of 57 spawns made no model choice.

The rule existed and was skipped. More prose would be skipped the same way.

## Decision

1. **The lead contract**, in `standards/rules/session-coordination.mini.md`,
   eight rules from the user:
   1. The lead never executes. Code, tests, builds, e2e, commits, design
      edits, browser and store-console flows, CLI release ops and log
      redaction go to a subagent.
   2. Every reply opens with a status block: Doing, Where, Needs-you, Advice.
   3. No claim travels without evidence: a path, a diff stat, exact output or
      a screenshot, or a few targeted reads by the lead. Otherwise it is
      marked unverified.
   4. The lead guards quality, it does not produce it: every agent diff goes
      through a reviewer subagent, checked against the project's design
      principles.
   5. The lead guards scope and picks the simpler design. Work past the brief
      becomes a follow-up issue.
   6. Every question carries advice.
   7. When an instruction would make the product worse, push back once with
      reasons, then execute the user's decision.
   8. The lead runs on the strongest model. Subagents default to Opus through
      `CLAUDE_CODE_SUBAGENT_MODEL`; a spawn names a different model only when
      the task fits it better.
      Amended 2026-10-11: the lead runs on the session default (Opus), not
      Fable. Fable runs inside `grill-with-docs`, `grill-me`, `to-issues`,
      `to-prd` and `diagnose` through their `model: fable` frontmatter. That
      key holds for the turn the skill loads; a multi-turn grill falls back to
      the session model from the next user prompt on.
      Amended 2026-10-30: `CLAUDE_CODE_SUBAGENT_MODEL` sets the default for
      general-purpose spawns (Sonnet). `builder`, `reviewer`, `designer`,
      `judge` and `verifier` pin Opus and `explore` pins Sonnet in their `model:`
      frontmatter, which beats the env var (Claude Code v2.1.251 and later).
      This supersedes the Opus-default sentence of item 8.
      Amended 2026-11-13: the lead runs on Opus, confirmed. The user sets
      the session default with `/model`; the kit never sets it. `qa-runner`
      pins Sonnet like `explore`. A subagent's model resolves in this order:
      the per-call `model`, then the agent's `model:` frontmatter, then
      `CLAUDE_CODE_SUBAGENT_MODEL`, then the main session's model (source:
      https://code.claude.com/docs/en/sub-agents.md). A plugin
      cannot set env, so `/ai:setup` writes `CLAUDE_CODE_SUBAGENT_MODEL` into
      the project's `.claude/settings.json` and `ai-kit-doctor.sh` warns when
      it is unset.
      Skill `model:` frontmatter (#270) is weaker than it looked. It applies
      for the current turn only, and Claude Code skips it without a message
      in auto mode when auto mode does not support that model, and when the
      model is outside an org `availableModels` allowlist (source:
      https://code.claude.com/docs/en/skills.md). That is the likely
      reason `npx ccusage@latest session` showed 0 Fable requests since
      2026-10-14; likely, untested. Until a run shows Fable requests there,
      treat every prep-skill turn as Opus. A Fable measurement needs the user
      to switch the session with `/model` for the run.
      2026-12-12: decision 1 is superseded by
      [ADR-0021](0021-lead-contract-three-checkpoints.md), and the rule no
      longer states a model policy. It points to the `model-pin` lines in
      `workflow/agents/*.md`, which follow decision 3 below.
2. **Enforcement is a hook, not more prose.** `workflow/hooks/lead-guard.sh`
   (PreToolUse, plugin-bundled) denies Edit/Write on repo files, mutating or
   heavy Bash, `mcp__pencil__execute` and Chrome write tools. The switch is
   the claim role: only a session whose claim says `role=lead` is gated.
   `agent_id` in the payload separates subagents, which pass. Memo and scratch
   paths pass (`~/.claude/`, `.agents/memory/`, `.planning/`, `/tmp`,
   `$TMPDIR`, and since 2026-12-14 (#396) `<repo>/_temp/` at the git root). Amended 2026-11-23 (#336): Claude Code settings files
   (`.claude/settings.json`, `.claude/settings.local.json`) pass too, so the
   lead can apply a settings change the user asked for via `/update-config`.
   The override is the role itself: `ai-kit-claim.sh set role=build`.
3. **The model split lives in settings, not agent frontmatter.** Kit agents
   run on the consumer's default. A frontmatter `model:` pin is allowed only
   with a `<!-- model-pin: <reason> -->` line, which `eval-structure.sh`
   checks. `explore` is the one pin (`sonnet`, a bounded read-only role).
   Amended 2026-10-30: the env default is Sonnet for general-purpose spawns,
   so `builder`, `reviewer`, `designer` and `verifier` pin `opus`, each with a
   `model-pin` reason. `explore` keeps its `sonnet` pin; `qa-runner` has none.
   Amended 2026-11-13: `qa-runner` pins `sonnet` too, a read-only runner
   like `explore`. `structure.sh` asserts both pins.
   2026-12-12: the source of truth is the `model-pin` line in each
   `workflow/agents/*.md`. `judge` pins `opus` too; `explore` and `qa-runner`
   pin `sonnet`.
4. **The rule body stays within its 14-line budget.** The contract replaced
   and merged bullets rather than adding a section.

## Consequences

**Positive**

- The lead's inline work is blocked at the tool call, where the prose rule
  was only read.
- The status block and evidence rule give the user one place to look and
  mark unverified claims as such.

**Negative**

- The lead cannot commit itself. A commit goes to an agent as a brief that
  names the paths and requires reading `git diff --staged` first. A
  dedicated committer agent is #196.
  2026-12-12: no longer true. The lead commits the staged tree, pushes and
  merges itself once `/ai:review` approved it (amendment 2026-12-12 below).
- No inline exceptions, not even `gh issue comment`. Small writes are batched
  into an agent that is already running.
- A classifier or permission denial is final for the session: the lead hands
  the user the exact `!` command once and stops asking. The command fits on
  one terminal line: a script is copied to a short `/tmp/ak-<name>.sh` first.
  2026-12-12: both parts are replaced. A command the owner has to run is an
  open point, asked again through `AskUserQuestion` every turn while it is
  open ([ADR-0021](0021-lead-contract-three-checkpoints.md), decision 5).
  Do not copy a script to a temp path to run it: the lead guard lets a script
  in a temp dir run, which is a known gap, not an allowed form.
  2026-12-13: an action that needs the owner's yes is asked as GO (an agent
  runs it, a migration's dry run first under the same GO: `--pretend` for
  Laravel, `--dry-run` where the command has one) or NOGO (the owner
  gets the `!` command); a denial stays final (deployment-on-demand rule).
  The NOGO `!` command stays under 80 characters with relative paths, so a
  terminal does not wrap it into two commands.
- The Bash patterns have known gaps and one false deny (#199).

**Consensus with the live leads.** On 2026-10-10 the three live lead sessions
agreed on the edges:

- system-07: a single production command runs through the user's `!`, or
  goes to an agent with a stop-on-failure brief.
- Heavy runs: the claim is the lock. The lead broadcasts until every peer
  writes it into its claim. A shared gate script is #200.
- Verification by the lead means a few targeted reads (a path, a stat line,
  an export), never a diff review.
- an app: merge permission is allowed in `settings.local.json`.

**Unproven**

- That a Fable-led session behaves better than an Opus-led one. Compare
  after one full Fable-led day.
  Amended 2026-10-11: the Fable-lead hypothesis was dropped untested. The
  open question is now whether Fable on the prep and debug skills beats Opus
  there, measured by the user on 2026-10-15.

**Open**

- #195 device-runner agent for simulator and emulator E2E.
- #196 committer agent.
- #197 PreCompact memo so peer answers and decisions survive compaction.
- #198 `sync-plugin-rules.sh` root resolution.
- #199 lead-guard pattern gaps.
- #200 `ai-kit-heavy.sh`, one machine-load gate.

## Amendment 2026-11-25 (grill lead rights)

The lead does coordination itself; execution stays denied. A replay of real
denied commands showed that most were memo writes, staging and issue comments,
and each one cost a subagent spawn. The Bash patterns also misread heredoc
bodies and `gh api -X GET`.

The lead may now:

- write through Bash (`>`, `>>`, sed -i, mkdir, touch, cp, rm) when every path
  is literal and inside the dirs Write already allows; `$HOME`, `$TMPDIR` and
  `~` resolve. A `cp` source may be outside. Recursive rm works in temp dirs
  only, and never on the temp dir itself.
- edit `CONTEXT.md`, `docs/decisions.md` and `docs/roadmap.md` at the root of
  its own repo or a worktree of it.
- `git add` existing literal files (no option, directory, glob or variable), run
  `git worktree remove` and `git branch -d` without force.
- `gh issue create`, `edit` and `comment`, without `--delete-last`.
- take Chrome screenshots and zooms.
- run `gh api` with method GET. A heredoc body is data unless a shell or an
  interpreter may read it.

Still denied: commit, push and every other git write, `gh pr` writes, closing,
deleting, reopening, transferring or locking an issue, releases, code, skills,
rules, ADRs, tests, builds, installs, process kills, Paper writes and every
other Chrome action. Commit and push stay with the ship brief until #346.

Every segment of a compound command is judged, and one denied segment denies
the call. `lib/lead-allow.pl` takes out only what it can prove, on top of the
shared shell mask. A segment it cannot prove, and a call it cannot read, falls
back to the old patterns. This ends "No inline exceptions, not even
`gh issue comment`" under Consequences.

Known limits: `gh api -f` or `-F` without `-X` posts and passes. A script
written to a temp dir can be run from it. The patterns still miss
`{ git push; }`, if/then and do bodies, `!`, time, env and eval prefixes, a
quoted `git`, xargs and `find -delete`.
2026-12-12: time, env and eval prefixes and xargs are now read
(amendment 2026-12-12, #391). The current list of gaps is the header of
`workflow/bin/hooks/lead-guard.sh`.

## Amendment 2026-12-12 (the lead ships, #390)

"The lead never executes" narrows to "the lead never makes work". Two ship
subagents cost 85,008 and 82,566 tokens for two or three commands each, and
the review gate already denies a commit or push of an unapproved tree in every
session, the lead's included. One exception: a push may ship a branch the
remote already has, but only as `<remote>/<branch>:refs/heads/<new>`.

The lead may now also:

- `git commit` the staged tree: `-m`, `-F`, `-s`, `-q`, `-v` only, so no `-a`,
  `--amend`, `--no-verify` or paths. A `$(cat <<'EOF' … EOF)` message passes.
- `git push` to a remote named by letters, digits, dots, dashes and
  underscores, with literal refs and `-u`, `--tags` or `--follow-tags`. Quotes
  are read away first. A `src:dst` refspec with both sides set passes
  (2026-12-12). Force, `--delete`, `--mirror`, `--prune`, a URL or `ext::`
  remote, a refspec that starts with `+`, a `:` refspec with an empty side and
  `a:b:c` stay denied. The review gate still checks the pushed tree. It lets a
  branch the remote already has through without an APPROVE only as
  `<remote>/<branch>:refs/heads/<new>`, without `+`, when `git ls-remote` on
  the remote's push URL reports `<new>` absent. Every other form needs an
  APPROVE.
- append with `>>` to its lead docs: the root `CONTEXT.md`,
  `docs/decisions.md`, `docs/roadmap.md`, `docs/adr/*.md` and a tracked
  `CHANGELOG.md`.
- `gh pr create`, `gh pr merge` without `--delete-branch` or `--admin`, and
  `gh issue close`.
- edit `docs/adr/*.md` at the root of its repo or a worktree of it, and a
  `CHANGELOG.md` at any depth there whose path exists in HEAD (not through a
  symlink). A changelog that is new, untracked or only staged stays denied, so
  `git mv` cannot turn a rule file into a writable changelog.
- run one test case file, `shellcheck`, the release script and
  `ai-kit-issue-meta.sh` for board moves. These were never patterns.

Added the same day (#392): in any project, not only the kit, the lead may run

- one existing test file whose name holds `test` or `spec`, inside the
  repository the command runs in and with no `..` segment: `vitest run`,
  `jest`, `pest`, `phpunit`, `php artisan test`, `flutter test --no-pub` and
  `dart test`;
- a lint or type check: `eslint` without `--fix`, `tsc --noEmit`,
  `prettier --check`, `pint --test`, `phpstan analyse`, `dart analyze`,
  `flutter analyze`, and a bare `lint` or `typecheck` package script;
- a release command: `gh release create` with a literal tag first, `git tag`
  (plain or with `-a` and `-m`, before or after the name; no delete, force or
  sign) and `release-it` with at most
  `--ci` and one of `patch`, `minor` or `major`. `gh release create` is denied
  with `-R`, `--repo` or `--target`, and with an absolute or `..` path for a
  notes file or an asset.

Node tools count bare, through `npx`, `pnpm` (`exec`), `yarn`, `bunx`,
`bun x` or `node_modules/.bin`; PHP tools bare or through `vendor/bin`. Of the
bun script forms only `bun run lint` and `bun run typecheck` pass. Still
denied: these tools in any other form, other bun script and install forms, a
full suite, an end-to-end run (Playwright, Patrol, Maestro), a build and an
install. That holds behind `nice`, `env`, `time` and `timeout`, with their
flags skipped (`env -i`, `env -u X`, `time -p`, `nice --adjustment=N`), and
anywhere in a shell `-c` body that names a runner, build, install or
end-to-end tool, `run-all.sh` or `ai-kit-heavy-run.sh`.
2026-12-12, review leftovers (#391): superseded. These forms stay denied
behind a wrapper with its flags (`nice`, `env`, `time`, `timeout`, `sudo`,
`caffeinate`, `command`, `exec`, `eval`, `xargs`, a shell), in a pipe or
here-string into a shell, in a command substitution, and in a shell `-c` or
`eval` body, which the guard judges as a command. The current list is the
header of `workflow/bin/hooks/lead-guard.sh`.

Newly denied: `run-all.sh`, `ai-kit-heavy-run.sh`, a command whose name
contains `deploy`, `deploy` under dep, kamal, fly, envoy, firebase, netlify,
vercel, serverless or cap, and `gh workflow run`. The names count behind
`bash`, `sh` or `zsh` with flags, `nice`, `env`, `time`, `nohup` and
`timeout`, and as a quoted script path. A quoted name in an argument, as in
`grep "x; deploy"`, stays a read.

Known limits: the hook knows heavy runs and deploys by name only. These pass:
`vercel --prod`, `ssh host ./deploy.sh`, `gcloud app deploy`, `eb deploy`,
`kubectl apply` and `terraform apply`. An escaped or globbed script name
passes, and so does a loop or `xargs` over `tests/bin/cases`. A push to a
remote or branch that deploys on push passes, and so does any script named
`release.sh`. A `sudo` or `caffeinate` prefix hides every command from the
patterns. `git mv`, `git rm`, `git checkout <rev> -- <path>`, `git pull`,
`git worktree add` and the git plumbing commands change the working tree and
pass the guard; that was true before this amendment too. The rule text carries
these cases (#386); no pattern chases them.
2026-12-12, review leftovers (#391): the `sudo` and `caffeinate` sentence is
superseded; the guard reads past both. The rule text no longer lists single
gaps either. It points to the header of `workflow/bin/hooks/lead-guard.sh`,
the one current list of what the guard still passes.

Known limits since #392, from 594 reviewer probes:

- A command inside a double-quoted substitution is not judged.
- A pipe into `sh` or `xargs` is not judged.
- A wrapper flag that takes a value hides the command after it:
  `env -C dir`, `env --chdir=dir`, `timeout -k5 10` and `time -o file` pass.
- vitest and jest treat the file argument as a filter, so it can match more
  than one file.
- A package script named `lint` or `typecheck` runs whatever the script holds.
  `pnpm vitest` and `yarn jest` pass too and run a package script of that
  name when one exists.
- `dart test` and `npx` may fetch packages before they run.

2026-12-12, review leftovers (#391): the first three items are superseded; the
guard now judges substitutions, pipes into a shell or `xargs`, and commands
behind wrapper flags with a value. The last three stay. The current list is
the "Known limits" part of the header of `workflow/bin/hooks/lead-guard.sh`.
In summary, what it still passes falls into these classes; the header is the
list and may hold more:

- tools, deploys and write commands the guard does not know by name, and
  writes through MCP tools other than Paper and Claude-in-Chrome;
- ordinary bash it does not look into: a command in `{ ...; }` or a function
  body, an if/then or do body, after `!`, or a quoted command name, as in
  `if true; then pnpm install; fi` or `{ git push -f origin main; }`;
- git commands that change the working tree and pass on purpose (`git mv`,
  `git rm`, `git pull`, `git worktree add`, git plumbing);
- a script written to a temp dir and run from there;
- zsh-only syntax, because the guard reads a command as bash;
- spellings chosen to get around a check, such as a hidden `-c` option or, in
  a subagent, a claim write spelled through a variable;
- what other tools do with an allowed form: vitest and jest read the file as
  a filter, a package script runs whatever it holds, and `npx` or `dart test`
  may fetch packages first.

Added by the review leftovers (#391), 2026-12-12:

- The lead may edit `~/.config/loadmaster/config.toml`, the heavy-run weights
  and capacity, and only that file (not through a symlink).
- A subagent may not run `ai-kit-claim.sh set`, `link`, `unlink` or `release`,
  in any session: it runs under its parent's session id, so the write would
  change the parent's claim. `show`, `lead` and `prune` pass.

The hook cannot see the owner's yes for a merge, a release or a deploy; the
rule text carries that (#386).

## Amendment 2026-12-14 (coordination the guard denied)

An audit of 312 denied lead commands in 134 sessions found coordination the
guard treated as work. The lead now also runs these itself (full list in
`docs/decisions.md`, 2026-12-14): opening an http(s) URL or a local `.html`
file in a browser; memo and temp writes through a variable set in the same
call; memory under the second account's linked `projects` dir; any `sed -i`
script on one memo file without sed's `w` and `e` (spelled as a lead types
it; rare POSIX bracket classes are not parsed), or any `perl -pi` script on
one memo file; writes to
`.agents/research/<topic>/*.md`; adding a sub-issue; `gh issue reopen`;
`env -u` before an allowed gh command; `php artisan route:list`,
`migrate:status` and `about`; and a single SELECT through
`wrangler d1 execute`. The brief gate no longer asks that a research file a
brief names as output already exists. Reading production data still needs
the owner's yes for that read; the guard only drops the agent hand-off. Other
`open` forms that start an app are #393.

## Reversibility

Cheap. Delete the `PreToolUse` entry from `workflow/hooks/hooks.json` and
`workflow/hooks/lead-guard.sh`, or set `role=build` in a single session. The
rule text reverts with one commit. No state outside the claims file the
role already lives in.
