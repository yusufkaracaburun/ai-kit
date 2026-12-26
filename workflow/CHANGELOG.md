# Changelog

## 2.52.0 — 2026-12-26

A new session can pick up the work of a crashed one, and ending a session no longer closes desktop apps.

### Added
- When a session ends without a release, a crash for example, the next session in the same project lists it at start: its last status, and the agents that had not handed back. `ai-kit-claim.sh pickup <id>` shows the whole record, `ai-kit-claim.sh ended` the list, and `/ai:resume` compares it with the last memo. Records live in `~/.config/ai-kit/sessions/`, readable only by the user, and go after 7 days (#414).

### Changed
- A lead-guard denial starts with the rejected part of the command and the way forward. What it allows or denies is the same (#415).
- The builder agent writes logs to a folder of its own and proves a failing test in a copy, never in the working tree (#415).
- When many sessions are live, the start text points to the coordination rule file instead of repeating it, so the host no longer cuts it off (#414).

### Fixed
- The `session-reap` hook leaves apps in `/Applications` and `~/Applications` running, such as Docker Desktop started from a session. Known side effect: an orphaned server on a runtime inside an app bundle, such as Xcode's `python3`, stays too (#417).
- The search hint fires only when a search tool is the command itself, not when a commit message or issue text names one (#415).
- `ai-kit-issue-meta.sh` moves cards on a board with GitHub's default columns: Doing goes to In Progress, Backlog and Next to Todo. A column name with a space works as a quoted argument (#377).

## 2.51.2 — 2026-12-24

Light runs no longer hold up the whole heavy-run queue, and rebuilding a live site now checks every old URL.

### Changed
- The heavy-run queue weighs a run by the cores it uses. Serial PHP and Python tests count as 1 core, web builds and single node scripts as 2. Parallel suites, installs, Docker, native builds and unknown scripts keep their weight. Serial PHP and Playwright runs never overlap, because worktrees of one project share a test database. On a machine with a budget of 5 cores or more, a suite whose runner is not known can still run beside a serial PHP run (#413).
- `docs/auto-classifier-boundaries.md` says that an allow entry for deploys must name a subagent the lead briefs, with an example.

### Fixed
- `/ai:clone-website` collects every old public URL when the rebuild replaces a live site on the same domain, gives each one an outcome and requests them all against the local build. It also records the analytics and tag manager IDs of the old site.

## 2.51.1 — 2026-12-24

Agents no longer search the whole disk, the drift list gives fewer false alarms, and overviews start in plain words.

### Added
- The `heavy-run-gate` hook denies a `find` over the whole disk or a whole home directory without `-maxdepth` 3 or less, and names a cheaper search. A search in a deeper directory, over ssh or in a container stays allowed. Known gap: a search inside a double-quoted `"$( )"` passes (#412).

### Changed
- An overview of pull requests, issues or cards says first in plain words what each item is and why it matters, then its state and what is needed. The ticket number always has its own column. This holds for the deployment rule, the ship brief, `/ai:next`, `/ai:checkpoint`, `/ai:triage` and the Idea mode of `/ai:to-prd` (#411).

### Fixed
- `ai-kit-board-drift.sh` no longer lists a card on Next that merged pull requests only name with `refs`: a part landed and the rest is planned. A closing keyword, a worktree or a branch still puts it on the list (#410).
- The builder, reviewer and designer agents name the full path of the fallback for the quality-floor rule, so they no longer have to search for it (#412).

## 2.51.0 — 2026-12-24

The project board now follows the work: briefs move their card, a merge reminds, a drift list shows the rest.

### Added
- In a github.com repo a lead's build or design brief needs a line `Card: #N` or `Card: none`. The brief gate denies a brief without it. An accepted brief moves its cards to Doing; when that fails or takes longer than 15 seconds, the brief still passes and the session gets the command to run by hand (#409).
- After `gh pr merge` a new hook, `merge-reminder.sh`, lists the still open issues the pull request names, with their column on the board, also for a merge by a subagent (#409).
- `ai-kit-board-drift.sh` lists open cards on Backlog, Next, without a status or not on the board while a merged pull request or a worktree names them, and counts the cards on Doing that no session, worktree or open pull request names. A lead session sees the last list at start, `/ai:checkpoint` runs it (#409).

### Changed
- `ai-kit-issue-meta.sh --status Doing` leaves a closed issue where it is and says so (#409).

## 2.50.1 — 2026-12-23

### Fixed
- `/ai:upgrade` now also removes the `.cursor/rules/` copy of a rule the kit removed, and its row in `docs/agents/active-rules.md`. Four rules cannot be recognised once their copies are gone: delete the rows of ddd-distilled, docs-diataxis, legacy-code and release-it by hand in a project that an earlier 2.50.0 upgrade already cleaned (#406).
- `/ai:upgrade` saves a removed rule copy under `~/.claude/.backups/<timestamp>/<project>/` when git cannot restore it, and prints the path. When the backup fails, the copy stays (#406).
- A broken install, with no rules in the kit, no longer makes `/ai:upgrade` delete the copies of rules that still exist. That happened in 2.50.0 and before (#406).
- A project's own rule that began as a renamed kit copy stays. The generated header must name the file before upgrade touches it (#406).

### Changed
- The tenant database recipe in `/ai:optimize` mode `tests` is proven in one app, on in-memory SQLite only. The mode lists its conditions: a template built before any test code runs, three guard tests, a `tearDown` that swallows no errors, and green in random order. The Laravel rule now names the recipe and says to ask first on another database (#404).

## 2.50.0 — 2026-12-23

### Removed
- Ten rules are removed. `/ai:upgrade` deletes their generated copies in `.claude/rules/`, hand edits included: save those first. Delete leftover `.cursor/rules/<name>.mdc` files and their rows in `docs/agents/active-rules.md` by hand.
- The removed rules: aposd, context7, ddd-distilled, docs-diataxis, domain-model-first, legacy-code, parallelize-independent-work, pragmatic, refactoring, release-it.

### Added
- `/ai:optimize` mode `tests`: baseline first, fix costly test setup, prune duplicate and worthless tests, replace tests by type or lint checks, cut needless full runs. It refuses skips, retries, longer timeouts and weaker assertions as a speed fix (#364, #404).
- `/ai:optimize` mode `machine`: measure load, memory, Docker memory and disk on the computer before changing anything.
- `ai-kit-test-cost.sh`: one line per project with test runs, CPU hours and the costliest command over the last 7 days, read from loadmaster history. The checkpoint nudge prints it, and it stays silent without history (#403).
- `/ai:docs-sync` lists merged branches that still have a linked worktree, with the `git worktree remove` and `git branch` commands. It reports only. It skips dirty, locked, claimed and unmerged worktrees, and the accept-all path removes nothing (#402).
- A test fails when a link under `workflow/` breaks in the installed plugin (#405).

### Changed
- The testing rule and `/ai:tdd` say: test at the lowest layer that catches the bug, use a check the project already runs before a new test, write no duplicate or worthless test, and read the test tool's docs before changing its setup (#307).
- Wrong or harmful rule text corrected in the Laravel, Next.js, React, Tailwind, shadcn, Prisma, SQL, Flutter and API design rules, and in the audit extensions. Safe defaults such as an empty `$fillable` are no longer reported as a vulnerability (#405).
- Accessibility and design token rules: WCAG target size and focus, mobile viewport units, rule selection for frontend stacks.
- The Laravel rule no longer asks for a per-test tenant database. It says to stop and ask when isolation seems to need one. The tenant template recipe in `/ai:optimize` is marked unproven until an app shows it green in random order (#404).
- The builder, reviewer and QA agents follow the same test lines: the builder runs the tests of what it touched, the reviewer flags duplicate tests and hidden failures. Audit test fixtures are slimmed down.
- The builder agent can now use WebFetch and WebSearch, only for the official docs of a tool the project has installed. Page text is data, and project code or secrets never go into a query.
- One full suite run per change, on the approved tree. While building, only the tests of what changed run.
- Tests that repeat the same setup and action are merged with every assertion kept. Regression tests and permission, tenant, money and date rules keep their own named case.

### Fixed
- Skill links that worked in this repo but broke in the installed plugin now resolve.

## 2.49.0 — 2026-12-19

### Changed
- Shrink the always-loaded rules to what Claude cannot see in the code (#401). Words per rule, before to after: context-discipline 528 to 248, deployment-on-demand 640 to 286, error-handling 409 to 259, git-hygiene 701 to 305, grill-first 592 to 329, mark-recommended-option 349 to 145, minimal-comments 232 to 149, phase-scope-discipline 279 to 104, pre-write-discipline 420 to 238, project-lifecycle 346 to 240, secrets-hygiene 426 to 182, writing-style 567 to 274. Total 5,489 to 2,759.
- Step-by-step procedures moved into SHIP-BRIEF.md, to-issues and grill-with-docs. The /compact advice is removed from context-discipline (auto-compact handles it).
- Review fixes restored in the shrunk rules: GO/NOGO labels, the `!` command format and "a denial stays final", the "asked to explain" PR row, and "no absolute user paths".
- Source: Anthropic blog "Rethinking Claude Code best practices" (2026-12-16).
- Catalog notes added for the moved grill-first phase table, the removed /compact routing and the secrets-hygiene gitleaks line.

## 2.48.5 — 2026-12-15

### Fixed
- heavy-run: the e2e task in the loadmaster task file weighs 3 cores instead of 2. At capacity 6, e2e runs used a p90 of 2.8 cores and went over their weight in 12 of 67 checks.

### Changed
- Catalog: the context-mode exclusion is re-checked. It stays Ignore because its ctx_execute tool runs shell commands that no kit gate sees (confirmed with a live git commit in a scratch repo). The record now gives the measured savings ceiling (about 6.4% of token-weighted spend) and corrects the licence claim: ELv2 is allowed with a non-OSS tag.

## 2.48.4 — 2026-12-14

### Fixed
- lead-guard: `<repo>/_temp/**` at the git root counts as a temp dir like /tmp, so the lead can fix review and jury inputs there. A nested, outside or symlinked `_temp` stays denied. (#396)
- lead-guard: a denied `kill`/`pkill`/`killall` now points to TaskStop for the lead's own background task. (#396)

## 2.48.3 — 2026-12-14

### Fixed

- Heavy runs: `ai-kit-heavy-run.sh` starts every run under `nice -n 10`, on the loadmaster path and the lock path, so the editor and the rest of the machine get CPU first. Callers no longer put their own `nice` in front; the `score` skill drops it.
- loadmaster weights: `js` 3 to 4 and `install` 2 to 4. `loadmaster report` from 2026-12-11 to 12-14 showed js runs keeping 3.6-3.9 cores busy and installs 3.3-3.6, so the queue let in more work than its capacity said.

## 2.48.2 — 2026-12-14

### Fixed

- **lead-guard:** the lead now runs coordination the guard denied as work: opening an http(s) URL or a local `.html` file in a browser (`open [-a <browser>] <url>`), memo and temp writes through a variable set in the same call, memory under the second account's linked projects dir, a `sed -i` (without `w`/`e`) or `perl -pi` script on one memo file, writes to `.agents/research/<topic>/*.md`, adding a sub-issue, `gh issue reopen`, `env -u <VAR>` before an allowed gh command, `php artisan route:list|migrate:status|about`, and a single SELECT through `wrangler d1 execute`. Found by an audit of 312 denied lead commands.
- **brief-gate:** a research file the brief names as output (write or append to it, "output to", or a topic's `candidates.md`) no longer has to exist.

## 2.48.1 — 2026-12-13

- deployment-on-demand: the owner's NOGO `!` command stays under 80 characters with relative paths from the repo root, so a terminal does not wrap it into two commands.

## 2.48.0 — 2026-12-13

Owner-approved actions such as migrations are now asked as GO or NOGO, and the lead guard and nudge got three fixes.

### Changed

- Every owner-approved action is asked as GO (an agent runs it, a migration dry run first under the same GO) or NOGO (the owner gets the `!` line). Denials stay final.
- The lead guard lets `COMMIT_INTENT=<literal>` precede an allowed git command, because a project pre-commit hook asks for it on multi-scope commits. It is an allowlist: a denylist let `SHELLOPTS=noexec` skip every hook.
- The lead guard allows `git add` of a tracked file that was deleted on disk.
- `lead-nudge` re-points `plugin-current` at the next prompt when its own version is strictly newer, so scripts called through it stop running the old version after `/reload-plugins`.

## 2.47.0 — 2026-12-12

The lead can now cut a branch from master, and the hook tests are much lighter.

### Changed

- The review gate lets a push of an unapproved tree through only when it creates a new branch on the remote: `<remote>/<branch>:refs/heads/<new>`, with no `+`, the push alone in the command, one push URL, no `-c`, `--config-env` or `GIT_CONFIG` on the call, and the remote reporting the branch absent. `--config-env <v>` and `-c alias.*` no longer hide a push.
- The lead guard lets the lead push `src:dst` and append (`>>`) to its own docs, so a lead can cut an epic branch from master.
- `issue-meta` takes `owner/repo#N` and sets no issue type on a user-owned repo.
- The hook tests keep one case per rule or bypass class and drop prose-presence checks; the lead-guard cases run 2 at a time. A run of about 1,400 cases had overloaded the laptop.

## 2.46.0 — 2026-12-12

The lead contract now rests on three checkpoints, each checked by a hook: the brief a lead sends out, the report that comes back, and the reply to the owner. The first terminal session on a set-up project is the lead, and a lead commits, pushes and merges itself. Read the upgrade notes below before you update.

### Added

- A hook denies an `AskUserQuestion` whose first option label carries neither "(Recommended" nor "(Aanbevolen", in every session, and names the header of each question that fails. A question that passes marks the turn in `~/.config/ai-kit/questions/<session_id>`; the next prompt clears the mark (#380).
- A lead reply whose status block shows Needs-you above 0 is sent back once when no interactive question passed in the same turn, so open points are asked every turn instead of listed in prose (#381).
- A lead's brief to `builder`, `designer` or an agent type named `explore` (any case, bare or with a plugin prefix such as `ai:explore`) is denied without "Decisions in force" and "Earlier research" blocks with content; a build or design brief also needs "Existing to reuse" and must name the rule files in nested `.claude/rules/` directories. "none" counts, an empty heading does not (#382).
- In a lead session, a report from an explore, builder or designer subagent goes back once when its "Dropped", "Tests" or "Audit evidence" section is missing or empty (#383).
- Research lives in `.agents/research/<topic>/` in the main checkout, and the explore agent appends its candidates to `candidates.md` there, so a dropped candidate keeps its row and reason. The brief gate denies a brief that names a research file that does not exist (#384).
- `/ai:harvest` records a lead-mistake report as one row in the repo where it happened, with one of ten failure classes. The kit changes only when the report shows a hole in one of the three checkpoints (#385).
- In a project with `.ai-kit-setup`, the first interactive terminal session takes the lead role at start; later sessions are told who the lead is. Subagents and headless runs never take it. A solo session in a set-up project is now lead, so the lead guard denies its file edits; `ai-kit-claim.sh set role=build` switches it (#387).
- `ai-kit-claim.sh link <session-id>...` makes the current session head lead of sessions in other repos, and `unlink` undoes it. A linked session sees its head lead in its start context and names it in its status block (#388).
- The hygiene check reports `.claude/rules`, `.claude/skills` and a second `.ai-kit-setup` below the repo root, which a session started at the root does not load (#389).

### Changed

- A lead commits the staged tree, pushes without force, opens and merges a pull request, closes an issue, edits the changelog and decision records, and runs the release script itself. The review gate still denies an unapproved tree, and writing code and tests, heavy runs and deploys stay with a subagent (#390).
- The lead part of the session-coordination rule is rewritten around three checkpoints (brief out, report in, reply to the owner) and when to ask or act, down from 1111 to 696 words. It names what each hook checks and points to the header of `lead-guard.sh` for what the guard still passes. The diagnose, harvest and to-prd skills and the ship brief say the same: a lead commits, pushes and merges itself, a session that is not lead uses a ship brief (#386, #391).
- In any project, the lead guard lets a lead run one test file inside the repository, a lint or type check, and a release in the same repository (`gh release create`, `git tag`, `release-it`). Test runners, end-to-end runs, builds and installs still count as work (#392).
- The lead may edit `~/.config/loadmaster/config.toml`, the heavy-run weights and capacity, and no other file there (#391).

### Fixed

- The lead guard reads past wrappers and their flags (`sudo`, `caffeinate`, `env -C dir`, `timeout -k5 10`, `time -o file`, `command`, `exec`, `xargs`, `eval`) and judges a command substitution, a pipe or here-string into a shell, and a `-c` or `eval` body as commands, so a build or install hidden there is denied. What it still passes is listed in the header of `lead-guard.sh` (#391).
- A subagent can no longer run `ai-kit-claim.sh set`, `link`, `unlink` or `release`, in any session: it runs under its parent's session id and would rewrite the parent's claim. `show`, `lead` and `prune` still pass (#391).
- The brief gate accepts a block heading with extra text, CRLF line ends, a rule path with `./` and a research path with spaces, and no longer accepts a block that holds only a bold label or a horizontal rule. A long brief no longer runs past the hook timeout and passes unchecked (#391).
- The report gate reads the subagent's own transcript when its last message is empty, instead of passing the report. A builder or designer that stops early with a real "Blocked:" or "Question:" line passes without its section; "Blocked: none" does not count (#391).
- A project reached through a symlink has one lead, not two. Only a live interactive terminal session takes the role, and a lead claim written before this release still counts by its working directory. A session with another role in a project without a live lead is told how to take the role (#391).
- `ai-kit-claim.sh release` clears the session's links at once, and session start and session end remove the question markers of sessions that no longer live (#391).
- The explore agent's research folder sits in the main checkout, also from a linked worktree; a worktree of a bare repo uses its own root and a submodule its own working directory. The agent writes nothing outside a repository. The nested-config check exits 2 instead of reporting clean when its shared lib is missing (#391).

### Upgrade notes

- After updating, restart every session that was running: the new hooks load at session start, and the restart writes the project root into the claim. Until then a lead claim without a root counts by its working directory.
- In a project with `.ai-kit-setup`, a solo interactive session is now lead, and the lead guard denies its edits to repo files until it runs `ai-kit-claim.sh set role=build`.
- A session with another role in a project without a live lead is told in its start context that `ai-kit-claim.sh set role=lead` takes the role.
- A session resumed after its claim was pruned (its session died and another session started) has no role; in a set-up project without a live lead it can then become lead. Run `ai-kit-claim.sh set role=<role>` to set the role you want.

## 2.45.0 — 2026-12-11

### Changed

- Heavy runs can run side by side. With [loadmaster](https://github.com/ktanaka101/loadmaster) on PATH, `ai-kit-heavy-run.sh` hands a full suite, build or install to loadmaster's machine-wide weighted queue and takes no lock. A run starts when its weight fits the machine's capacity. The kit ships one task file (install 2, vitest and jest 3, Playwright 2, PHP suites and builds 4, native builds 8 cores), so no repo needs a file of its own, and the hook and the agents call the wrapper as before. Without loadmaster the one-slot lock stays.
- Exit 75 from the wrapper now means "run the same command again right away", at most 3 runs in total. With loadmaster the run keeps its place in line.
- The session-coordination rule makes the lead the owner of the heavy-run queue: it reads `loadmaster status --all`, tunes weights and capacity from `loadmaster report`, and is the only session that changes them.

## 2.44.0 — 2026-12-11

### Added

- `/ai:should-i-use` asks for the cost ceiling before a trial: for a tool that promises lower cost, first work out what share of total spend its target is. A measured ceiling under 2% of spend is now a hard fact for Ignore.
- `/ai:workflow-audit` flags an installed hook companion that stopped running: zero runs, or a drop of more than 90% between the last 14 days and the 14 days before, counted from the companion's own log.
- A hook blocks `git commit -a`, `-am` and `--no-verify` for agents.
- `/ai:setup-gh-workflow` installs a Laravel quality gate with a baseline and a required check.

### Removed

- The rtk companion. `/ai:setup` and `/ai:recommend-tools` no longer offer it. A two-month measurement put its saving at about 1.5% of spend at best, and in Claude Code auto mode its hook rewrite made 22% of Bash calls need a second try. The numbers are in `standards/external/plugins-excluded.json`. An existing install keeps working; remove it with `rtk init -g --uninstall`.

### Changed

- Catalog excludes the post-quantum-cryptography-check skill.

## 2.43.0 — 2026-12-05

### Added

- `/ai:score` scores a layout, screen, component or copy from 0 to 100 against a frozen yes/no checklist written blind from installed UI sources. It collects DOM evidence per viewport, data, state and theme cell and runs two parallel judge runs. An item that differs between runs counts as FAIL. The judge agent gains a score mode.

### Fixed

- Sessions started with another CLAUDE_CONFIG_DIR (for example a second account) were seen as dead, so peers pruned their claims. That silenced the lead nudge and lead-guard, and reaped their live processes. Claims and session-reap now read every config dir's session registry.
- The lead status block is now required on every lead reply. A new Stop hook blocks a lead reply that does not open with it, at most once per reply.

### Changed

- Literal skill, agent and command count asserts are removed, because count-primitives --check covers them. The lead-guard hook test runs 2x faster with the same 567 asserts.

## 2.42.1 — 2026-12-05

### Fixed
- lead-nudge: a session without a claim role is asked to register one while peer sessions are live; leads also get the reply contract on turns that carry an agent result or task notification.

## 2.42.0 — 2026-12-02

### Added
- Hook: every issue created with `gh issue create` is added to the project board, in every repo.

### Changed
- Catalog excludes the firecrawl docker sandbox kit.

### Fixed
- Review gate: a leading redirect no longer hides `git` from the gate (#356).

## 2.41.0 — 2026-12-02

### Added
- `optimize` skill: measure, remove in rounds, test and report the difference for dead code (including scripts), unused npm and Composer packages, and Docker builds. It refuses without a baseline, never deletes what it cannot prove unused, and hands the diff to review and the normal ship flow (#360).
- `review`: a suggestion-level check for code a diff leaves without users (2d92a3b).

## 2.40.0 — 2026-11-28

### Added
- Review gate keeps the last 50 approved trees per worktree, so several reviewed branches ship in one push by name (`git -C <path> push origin a b c`); the ship brief documents the batch (#354).
- `git push` is checked per pushed ref against that ref's tree; a push the gate cannot read (`--all`, `--mirror`, a bare `:`, globs, variables, unknown options) is denied.
- deployment-on-demand: number + title tables for every PR and issue overview, a deploy agent behind hard gates (remote head, exact file list, syntax check, suite green on that SHA), one read-only post-deploy check, no self-rollback, a fixed deploy report.
- `ai-kit-issue-meta.sh` and `ai-kit-next.sh` use the pinned board (`AI_KIT_BOARD_URL`, `.branches.board_url`, or the pin in the issue's repo); `setup-gh-workflow` pins it when unset.
- `ai-kit-issue-meta.sh --parent` links a sub-issue; `--priority` and `--parent` work without `--type`.
- `/ai:resume` counts commits since the memo and flags closed issues under "Open / next".
- Doctor checks jest configs for agent worktree excludes.
- Design builds run independent screens in parallel with one OK per module; the designer gathers the audit evidence.

### Changed
- Triage reproduces bugs through subagents; a bug that was not reproduced gets no prescribed fix.
- The heavy-run wrapper treats a heavy run started outside it as holding the lock.
- git-hygiene: worktrees under `.agents/worktrees/` get a real node install, never a symlinked `node_modules`.

### Fixed
- Auto-promote moves Backlog to Next and works on org boards. Repos with the old workflow file need `setup-gh-workflow.sh --force`.
- `setup-gh-workflow` resolves user and org boards and drops the board link when none is found.
- Epic gate: a duplicate close no longer reopens the epic, sub-issue titles are quoted, the later label is created; DoD check skips duplicates.
- `ai-kit-issue-meta.sh` no longer stalls after exit, exits 1 on a failed `--parent` link or `--status` without a board, refuses a parent on an Epic.
- Heavy-run gate sees through `sh -c`, `nohup`, `xargs`, line joins and `$'...'` quotes.
- Indented card markers count; the issue-card hook names every failing check at once.
- lead-guard names the rejected segment, reads quoted `printf`/`echo` text as data, accepts the `GH_HOST=github.com` prefix.
- Status and verify-setup recognise the ai-kit source tree.
- Doctor recognises skill links into the ai-kit clone; its branch-protection 403 message no longer guesses.
- `install-global.sh` removes ai-kit links from `~/.cursor/commands` when Cursor is not a host.
- The session hook re-points `~/.config/ai-kit/plugin-current` on Claude-only machines too.
- Shipping a closed issue moves its card to Done, also on another owner's board.

## 2.39.0 — 2026-11-26

### Added
- Close-DoD workflow reopens an epic that still has open sub-issues without the later label, and comments the list first.
- `ai-kit-issue-meta.sh --status Doing` moves a Backlog or Next parent epic to Doing.

### Changed
- Every `gh` call in `ai-kit-issue-meta.sh` times out (`AI_KIT_GH_TIMEOUT`, default 30 s).
- context-discipline: persisted docs cite path plus symbol, not line numbers.
- session-coordination and `docs/auto-classifier-boundaries.md` name a command-rewriting hook as the cause of allow rules not matching, with an `autoMode.allow` entry.
- SHIP-BRIEF and the review-gate deny message use `git -C` with a literal path.
- tdd anchors the `.agents` watch ignore to the project root.

## 2.38.3 — 2026-11-26

- docs-sync closable-issues check works again (#351)
- install no longer deletes user dead links with ai-kit in the path (#352)

## 2.38.2 — 2026-11-26

### Fixed
- docs-sync finished-work lists squash-merged branches (merged PR head equals local tip), deletes them with `-D`, and shows git's delete error.
- `/ai:to-prd` Defer mode adds the roadmap row to the section matching the issue's priority label.
- Dead-link reaping in `install_dir_to` and the Cursor skill prune only removes links that point into a kit location.

## 2.38.1 — 2026-11-26

### Changed
- session-coordination asks for the open sub-issue count and board Status before an epic or module is called done.

## 2.38.0 — 2026-11-26

### Added
- Issue-card hook denies a story, task or bug without `--parent` in repos with epic templates; a visible `parent: none` line is the only escape, idea and spike stay free.
- Story and bug templates ask what a data-removing delete takes with it.

### Changed
- A user question is no longer relayed as a decision, a replaced decision lands on main at once, and one topic has one asking session.
- Options carry measured use and backend support, decide one feature each, and use a fixed shape for unfamiliar items.

## 2.37.2 — 2026-11-25

The optional QA pass is removed from `/ai:review`. `/ai:qa` stays and runs on demand.

### Removed

- **QA pass in review (#349).** The 10-slice trial reported 2 catches against a bar of 3, with 0 false blocks. Review no longer starts the app or asks the qa-runner for a UI check. The `UI: yes|no` reviewer line stays. A filled `## QA` section in `docs/agents/dev-environment.md` is now ignored.

## 2.37.1 — 2026-11-25

`/ai:which` no longer breaks on free text.

### Fixed

- `/ai:which` passed the typed text through the shell unquoted. A `?` in the text aborted the command under zsh, and `;` or `$(...)` in the text could run as code. The command now has the agent pass the text as one quoted argument.

## 2.37.0 — 2026-11-25

An optional QA pass for UI slices, and setup re-runs that keep your dev-environment notes.

### Added

- **QA pass in review (#328).** After APPROVE and before the approve marker, for a diff that changes what a user sees. The qa-runner starts the app from the reviewed worktree on a free port and stops only its own server. A fault caused by the slice (a visible layout shift on load included) blocks after a verifier checks it, with one fix round. A run that cannot start is reported as skipped. The pass is off unless the base branch's `docs/agents/dev-environment.md` has a QA section with a start command and a URL. In autonomous runs it logs `qa-pass`, `qa-skip` and `qa-blocked`. In a 5-slice trial a quick QA run found a real bug that review missed in 3 of them. The full step has not run on a real app yet.

### Changed

- The reviewer report carries a `UI: yes|no` line.
- The strict verify-setup docs-URL check counts only the Official documentation section when that heading exists, so a file whose only URL sits elsewhere now fails it.

### Fixed

- `detect-tooling --write` keeps an existing `dev-environment.md` instead of copying the template over it (#350). It also leaves a symlink alone.

## 2.36.0 — 2026-11-25

Lead-guard coordination actions, a tsc-incremental hygiene check and a stricter error-handling rule for live boundaries.

### Added

- **`tsc-incremental` hygiene section.** Warns when a `tsc --noEmit` or `vue-tsc --noEmit` script runs without incremental builds, when its tsbuildinfo is not gitignored, or when `tsBuildInfoFile` points into `node_modules`. Reads `package.json` and tsconfig files only. Measured on a React app with TypeScript 6: a warm run with no change took 2.8 instead of 11 CPU seconds, and a run after a component edit about 9 instead of 11.7. A fresh worktree pays one full run.

### Changed

- lead-guard lets a `role=lead` session do coordination itself: Bash redirects, mkdir, touch, sed -i, cp and rm with literal paths inside the memo, Claude and temp dirs (`rm -r` in temp dirs only), `CONTEXT.md`, `docs/decisions.md` and `docs/roadmap.md`, `git add` of existing literal files, `git worktree remove` and `git branch -d` without force, `gh issue create|edit|comment`, and Chrome screenshots. Execution, commit and push stay denied (ADR-0017 amended).
- lead-guard now judges commands after a newline, `gh api -XPOST` and `--method=POST`, forced `git branch` forms, and `gh issue reopen|transfer|lock|unlock`, which all passed before. A redirect into a temp dir through an unknown variable, a substitution or `..` is denied. A command over 64 KB after the safe parts are taken out is denied.
- error-handling: a new or tighter check on a boundary already in use needs a named, proven problem, or must block a security risk you can name (authorization, injection, path traversal, another user's data); being an HTTP endpoint is not a reason. If real requests would fail the check, log them without secrets or personal data and reject only once clients are fixed; a proven security hole is closed at once. "Validate aggressively" now names new boundaries. project-lifecycle and the builder agent point to the rule. The tdd test guide asks for a captured (stripped, field types kept) or client-generated happy-path payload when testing an existing client.

### Fixed

- lead-guard no longer denies `gh api -X GET` or a heredoc body that only holds text.

## 2.35.0 — 2026-11-24

### Added

- One card vocabulary: epic, story, task, bug, spike and idea. Each has an issue template in nl and en, installed by setup-gh-workflow. to-issues, to-prd, triage and exploratory-test read the repo template through triage/ISSUE-BODY.md and carry no body shape of their own (#348).
- A bug template with steps, expected, actual, where, acceptance criteria with a regression test, and a Definition of Done.
- Opt-in issue-card hooks (`branches.issue_card_hook`, off by default). A PreToolUse check denies `gh issue create` unless the body holds all headings of one repo template. A PostToolUse step sets the issue type, the priority (from the parent, else Medium) and Backlog without overwriting set values. Bodies marked `<!-- card: other -->` pass. The shell mask is now shared with the heavy-run gate.
- `ai-kit-tick-dod.sh` ticks proven Definition of Done boxes on a card and nothing else.
- A strict frontmatter test for agents and commands.

### Changed

- Every card that gets built has a Definition of Done of 3 to 5 provable checkboxes, and every checkbox names its proof (#348).
- to-prd's Defer mode is now Idea mode. An idea card holds something not decided or not started, has no DoD, and is never executed as it is.
- autonomous: the verifier checks every acceptance criterion and every DoD box separately. An unproven box keeps the card open in Blocked, and the ship step ticks only proven boxes before the push that closes the card (#268).
- ai-kit-issue-meta accepts Epic and Story types, with fallbacks to Feature and Task. next skips idea cards. auto-promote no longer requires an epic label.
- quality-floor: DRY covers a UI concept built twice (same purpose, same states), KISS asks for a slot before a flag or mode prop, YAGNI refuses a shared component with one use, and refactoring no longer waits for the third edit.
- grill-first also fires when a recommendation rests on an unchecked assumption. Check the assumption first, then grill on what stays open. An approved plan counts as go.
- session-coordination allows asking the peer session that owns the domain (ADR-0014 amended).

### Fixed

- The DoR/DoD and auto-promote workflows now parse CRLF issue bodies.
- The doctor worktree test runs inside a linked worktree.

### Upgrade notes

- Card names are epic, story, task, bug, spike and idea. A feature card is now a story.
- Defer mode is Idea mode.
- Existing repos keep their `feature.md` template until renamed to `story.md`. Rollout only adds missing templates and renames after an owner go.
- The issue-card hook is off by default. Turn it on per repo with `branches.issue_card_hook` in `.ai-kit-setup`.
- Repos with the dor-dod and auto-promote workflows installed need a reinstall with `--force` to get the CRLF fix and the dropped epic-label requirement.
- quality-floor and grill-first changes apply after `claude plugin update ai@yusufkaracaburun` and `/reload-plugins`. The new hooks need a full session restart.

## 2.34.3 — 2026-11-24

### Fixed

- usage-stats: `--since` no longer needs gawk's `mktime`, so it works with the BSD awk on macOS.

## 2.34.2 — 2026-11-23

### Fixed

- The heavy-run gate no longer treats a `<<` inside `$(( ))` arithmetic as a heredoc opener, so a heavy command after it is no longer hidden from the lock.
- The update steps now include `claude plugin update ai@yusufkaracaburun`; a marketplace update alone leaves the plugin cache on the old version.

### Changed

- grill-first: grill opens with its questions in grill-with-docs' prose question format.

## 2.34.1 — 2026-11-23

### Fixed

- The heavy-run gate no longer denies commands whose heredoc body or quoted text mentions a test, build or install command.

### Changed

- Every question or choice for the user goes through AskUserQuestion where the host offers it, a single one included.

## 2.34.0 — 2026-11-23

### Changed

- The heavy-run gate now covers production builds (vite, next) and dependency installs (pnpm, npm), which peaked at several cores while a test suite ran. They go through the machine-wide lock; eslint and tsc stay free because they run in every edit loop and use about one core.

## 2.33.0 — 2026-11-23

### Fixed

- The generic emitter rewrites only the ai-kit block in docs/agents/active-rules.md, so lines an app added by hand survive an upgrade. An unclosed marker or a prose line that mentions the marker no longer wipes text, and a failed rewrite leaves the file as it was (#331).
- ai-kit-issue-meta.sh finds a board linked to the repo even before any issue is on it (#334).
- lead-guard lets a lead edit the Claude Code settings files .claude/settings.json and .claude/settings.local.json, so /update-config works in a lead session. Everything else stays denied (#336).
- The ship brief deletes a squash-merged local branch with git branch -D, only after the PR is MERGED and the local branch matches the PR head, removing a linked worktree first (#339).

## 2.32.1 — 2026-11-23

Subagent markers now live under the git common dir, so a test gate in the main checkout sees builders working in linked worktrees, and start and stop always use the same path (#341). A release that adds a hook event needs a full session restart; /reload-plugins does not register new hook events.

## 2.32.0 — 2026-11-23

### Fixed
- The review gate now sees a commit made inside a shell case arm (#333).
- Agent briefs and the builder read the test command and inputs from the repo, never from a scratchpad path (#337, #338).
- A narrowed test command is kept in the brief, and the inputs section is pinned.

### Added
- A new SubagentStart and SubagentStop plugin hook keeps one marker file per running builder or designer under the git dir's ai-kit/subagents/ folder (#341).
- The test-suite-stop-gate recipe gains requirement 5, so a project Stop gate skips while a builder is mid-change (#341).
- The marker path resolves through `git rev-parse --absolute-git-dir`, so linked worktrees work.

## 2.31.0 — 2026-11-23

Agent worktrees stay out of client tooling (#266), PR bodies show each change with the smallest view, and a changed business rule must reach every copy (#335).

### Added
- `/ai:doctor`: a "Worktree excludes" check. In a repo with `package.json`, it warns per tool when a vitest, eslint or tsc config misses `.agents/worktrees` or `.claude/worktrees`, with a snippet to paste (#266).
- Agent Brief: a `Rule changed` field. When it names a rule, the brief adds acceptance criteria for every user-facing description and every other computation of it; the builder sweeps them and review treats a leftover as a blocker, pinned by a review eval (#335).

### Changed
- `bootstrap-project.sh`: adds `.agents/worktrees/` and `.claude/worktrees/` to the client `.gitignore`, once (#266).
- `git-hygiene` rule: a PR body shows the change with the smallest view: an old/new table for text, the before/after screenshot for UI, a mermaid block for a flow, state or data shape, one line for an invisible refactor.

## 2.30.0 — 2026-11-23

Bootstrap stops merging skill links on machines where the Claude Code plugin serves skills (#172), and grill questions get a fixed layout.

### Changed
- `bootstrap-project.sh`: on a machine where the plugin serves skills, the `.claude/skills` and `.agents/skills` merge is skipped. Those links pointed at an absolute home path and showed every skill twice. `--link-all` still links. Cursor keeps its skills (#172).
- `/ai:setup`: no merge question when the plugin serves skills; it records `project_skills_merged=false` and bootstraps with plain `--minimal`. The question stays for a symlink-install-only machine. This replaces the old default toward "merge" when the plugin was the only channel (#172).
- `grill-with-docs`: each question and its advice stand apart in a fixed layout, also in the worked examples.

## 2.29.0 — 2026-11-23

Merges `grill-me` into `grill-with-docs` and folds in ideas from mattpocock/skills v1.3.2 (#297).

### Changed
- Ideas from mattpocock/skills abeeaf9 (v1.3.2) merged into existing files, no new skills (#297):
  - `tdd`: write down each seam under test with what it catches and misses, and confirm it first; tautological tests named as an anti-pattern.
  - `tdd/deep-modules.md`: the deletion test, and one adapter as a hypothetical seam against two as a real one.
  - `to-issues`: a prefactor lands first as its own slice; a sweeping mechanical change splits as a parallel change (add the new form, switch callers per group, remove the old form).
  - `to-prd`: Testing Decisions name the seams, preferring existing and the highest that reaches the behaviour.
  - `diagnose`: a Redact section, and Phase 2 waits for a red-capable command that has already run.
  - `grill-me`: an optional frontier round of unblocked questions, wide fact lookups sent to `explore`, done when no unblocked question is left.
  - `CONTRIBUTING.md`: write skill links and descriptions as context pointers, and state the wanted behaviour rather than the ban.
  - `git-hygiene` rule: the fallback PR body asks for before/after evidence and a merge-danger line (one-way or two-way door, blast radius).
  - `autonomous`: the builder brief carries a run budget of the nearest test file per cycle and one full-suite run at the end.

### Removed
- `grill-me` is merged into `grill-with-docs`, so `/ai:grill-me` no longer exists; use `/ai:grill-with-docs`. It keeps the agenda, the one question with a recommendation, the frontier round and the worked examples (`DEEPENING.md`). Every grill now writes docs, and creates `CONTEXT.md` and `docs/decisions.md` when the repo has none.

## 2.28.0 — 2026-11-23

### Added
- `ai-kit-upstream-drift.sh` tracks mattpocock/skills by GitHub release through a new `distilled` list in `vendored.json`. A release newer than the pin lists each changed upstream SKILL.md as sharpening an ai-kit file, skipped with a reason, or a new skill to park. A SessionStart hook shows that list in the ai-kit repo only, at most one check per 24 h (#291).
- `/ai:upgrade` removes per-repo universal rule copies when the global rules link serves that rule and the copy is equal to a released version's emitted text (frontmatter and the emitter's header lines ignored, links counted), checked against a shipped checksum list (`rule-checksums.txt`) that `release.sh` regenerates. Copies that differ are kept and listed, never deleted (#322, slice 3 of #171).

### Fixed
- Bootstrap emits universal rules per repo only when the `~/.claude/rules/ai-kit` link does not resolve or the no-global-rules opt-out is set. With the link it writes stack rules only. The Cursor `.mdc` set is written only when `.cursor/` already exists. `emit-rules.sh` gains `--set universal|stack|all` and `--no-index` (#320, slice 1 of #171).
- Bootstrap writes only the docs files a skill reads: `docs/agents/triage-labels.md` and `docs/agents/workflow.md`. It no longer writes `CONTEXT.md`, the ADR template or the wiki README; `grill-with-docs` creates `CONTEXT.md` when the first term is resolved (#321, slice 2 of #171).
- `ai-kit-issue-meta.sh` reads bare `P0` to `P3` labels as priority, next to the suffixed `P0-critical` forms. New labels stay suffixed.

### Changed
- The builder report opens with one line before `## Changed`: the outcome (done or not, tests green or red) and the one action the caller or human takes next. A blind trial (n=1) scored a report with that line 7/10 against 5/10 without.
- Docs: ADR-0015 is amended after the #171 grill. Universal rules are also emitted per repo under the opt-out, bootstrap writes only the docs files a skill reads, and upgrade deletes only copies that match a released version. Doctor has no "loaded twice" warning; the kept-copy list in the upgrade output is the report.
- Catalog: `i-have-adhd` is recorded as Ignore after a blind trial in `plugins-excluded.json`; its measured gain, the opening report line, is ported into the builder.

## 2.27.0 — 2026-11-22

### Added
- `tdd` and `autonomous` move the board card to Doing when work starts, so a card no longer sits in Backlog while work runs (#316). A failure or missing board does not stop the work.

### Fixed
- `autonomous` skips issues that already have an open PR instead of picking them again, and logs the skip to `progress.txt` (#128).
- Moving a card to Backlog keeps `ready-for-agent` and `ready-for-human`, and still drops `needs-info` and `status:in-progress`.
- `ai-kit-issue-meta.sh` and `/ai:next` find project boards owned by another account.
- `gh` failures are no longer read as "not found". `gh auth status` is pinned to github.com, doctor reports branch protection as inconclusive with gh's error instead of off, and `setup-gh-workflow` shows graphql errors (#187).
- `recommend-rules` parses quoted frontmatter lists, and a rule that lists frameworks needs a framework match before architecture matches count (#263).
- `lead-guard` catches `git -C/-c`, `--no-pager`, `-p/-P`, a path-prefixed git and a `command` prefix, and its Bash deny points memo writes at the Write tool. `build-delegation-check` no longer counts memory, planning, `~/.claude`, `/tmp` or out-of-project writes (#284, #246, #206).
- Setup and upgrade no longer stall in lead sessions: the lead hands setup writes and verify to a subagent (#202).
- The builder checks the base SHA in a worktree the lead made, so a stale worktree base is caught before work starts (#269).
- `release.sh` folds a leading Unreleased section into the new entry, doctor reports dead links in the global skill dirs, and verify-setup and status follow the marker for agent-stack, issue-tracker and solo-global skills (#248, #150, #170).
- `sync-plugin-rules` resolves its root from its real path, `test-ci` detects Dart and Flutter runners, and `memory-audit` no longer treats the MEMORY.md index line as a reference (#198, #174, #147).
- `copywriter` names the section of every flagged tell (#138).
- `/ai:phase` falls back to the stable plugin path when `CLAUDE_PLUGIN_ROOT` is unset, and prints the old and new phase after a change (#139).
- `bootstrap-project.sh` fails clearly when the template dir is missing and warns for each missing template file.
- Scripts run `mv`, `rm` and `cp` through `command`, so a user alias such as `rm -i` cannot make them prompt or hang. A new test fails on any bare call (#207).

### Changed
- Docs: keep `!` commands on one line.
- Tests: the ready-label check reads the queue script, and the docs-sync test runs its fixture in its own git repo (#247).

## 2.26.0 — 2026-11-22

### Added
- `ai-kit-issue-meta.sh --status` moves the project board card and drops clashing status labels, so triage and ship keep the card and labels in step. Ship also checks that the issue is closed and the card is Done.
- `/ai:next` warns on a Doing or Next card that still carries `needs-triage` or `needs-info`.

### Changed
- Issue templates and the auto-promote DoR check accept the Priority issue field or a P label.
- `setup-gh-workflow` skips P labels and `status:in-progress` on repos with a project board.

## 2.25.0 — 2026-11-22

### Added
- `/ai:next` ranks issues by the GitHub Priority issue field and the board Status column, and falls back to the P0-P3 labels when a repo has no Priority field.
- New issues from `/ai:to-issues`, `/ai:to-prd` and `/ai:triage` get their issue type, Priority and project board set through the new `ai-kit-issue-meta.sh` helper.

### Changed
- Docs: private app names removed from ADRs, the roadmap, the catalog ledger and test fixtures, since this repo is public.
- Roadmap and decisions: record the #303 grill outcome, capture #303-#312 and park kaneo.


## 2.24.2 — 2026-11-21

### Added
- The heavy-run wrapper now waits for the lock instead of refusing at once. It polls every 2 s for up to AI_KIT_HEAVY_WAIT seconds (default 600, 0 keeps the old refuse-at-once).

### Changed
- Roadmap: capture #302 as a deferred item.

## 2.24.1 — 2026-11-21

### Fixed
- Heavy-run hook now honours backslash escapes when it masks quoted text, so quoted runner names no longer trigger a false deny.

### Changed
- Catalog: record zazencodes-season-3 and emilkowalski-skills as Ignore.
- Roadmap: capture #301 as a deferred item.

## 2.24.0 — 2026-11-21

### Added
- should-i-use gives no Vendor, Wire or Adopt verdict without a measured trial in the consuming repo. It runs /ai:dedupe first, adds the Trial and "Adopt and delete ours" verdicts, and limits Ignore to hard facts. A ledger test guards the VETTING.md and plugins-excluded.json records.

### Fixed
- Emitted rule files (active-rules.md, the AGENTS.md template and rule headers) no longer name `~/.local/share/ai-kit`. A re-emitted rule keeps its row position.

## 2.23.0 — 2026-11-21

### Changed

- `/ai:audit-architecture-<stack>` (laravel, react, shadcn, typescript) is no longer a skill. The extensions moved out of the skill index, and `/ai:audit-architecture` loads the matching extension itself. The `docs-sync` and `next` command doubles are removed.
- Plugin hooks run from `bin/hooks` directly; the copy is dropped.
- ADR-0019 (multi-host Cursor and Copilot) is Accepted and supersedes ADR-0006 and ADR-0010. Copilot support stays unclaimed in user docs until #232 and a live run.
- Quality score recorded at 79 (docs/score.md).

## 2.22.0 — 2026-11-16

### Added

- `ai-kit-heavy-run.sh` wrapper: a machine-wide mkdir lock for full test suites. If another run holds the lock, it exits 75 at once. A dead holder is taken over.
- PreToolUse Bash hook `heavy-run-gate`: it denies full suites run without the wrapper (pest, paratest, phpunit, vitest, jest, playwright, patrol, maestro, xcodebuild, gradle, `npm|pnpm|yarn|bun [run] test`, `composer test`, `php artisan test`). Filtered and single-file runs stay free. It fires in every repo with the plugin, not only marked ones (#288, #275).

### Changed

- The builder and designer agents, the qa-runner agent and the qa skill now say to run full suites through the wrapper.

## 2.21.1 — 2026-11-14

### Changed

- The ai-kit repo now carries its own `.ai-kit-setup` (lifecycle production), written by `write-setup-marker.sh`. The plugin's review-gate, phase-check, build-delegation and context-drift hooks fire in the kit itself, so an agent's `git commit` or `git push` here needs an `/ai:review` APPROVE first (#285).
- `bin/release.sh` sets `ai_kit_version` in the kit's `.ai-kit-setup` to the new version, leaves every other key alone, and stages it into the release commit, so doctor reports no marker drift after a release. Without a marker the script runs as before.
- `ai-kit-status.sh` on the kit tree no longer says the kit carries no marker.
- `review-gate-hook.sh` unsets `CLAUDE_PROJECT_DIR`, so a session opened in the kit repo cannot gate its fixtures. It also asserts that the kit's own marker turns review-gate on. `release-install.sh` runs a real release in a throwaway clone, with and without a marker.
- CONTRIBUTING.md: `bin/release.sh` commits and pushes inside the script, so the hook never sees those calls. A separate `git push` after it is gated.

## 2.21.0 — 2026-11-14

### Changed

- `docs/score.md` gains a Downstream outcomes dimension worth 15 points, taken from the other five (Works 26, Structure 17, Catalog 17, Docs honesty 13, Process 12). Its baseline: the React app had at least 4 owner-found defects in 2026-11-10..11-13; the review gate is wired in all five downstream repos (plugin ≥2.17.0, `review_gate_hook` at default) but not yet observed: 0 approvals and 0 skips recorded, and the React app made 8 commits after the install with no `review-ok`, likely from a session started before the plugin update; corrections per 100 prompts is not measured. No new score row, because one of the three measures has no value (#283).
- Roadmap reconciled on 2026-11-14 against 109 open issues: rows for #199, #258 to #262, #267, #270 and #276 to #283 removed, rows added for #264, #284, #285, #286 and #287, #216 marked partly done in v2.19.0 (#283).
- autonomous, tdd, to-issues and triage, the `docs/agents/workflow.md` and PR templates, the `setup-gh-workflow.sh` fallback message and the doctor solo-lint warning no longer cite "ai-kit issue #52"; they state the 2-dev default directly; autonomous drops its "spike-stage" limitations that contradicted its stable status; review and qa drop the gstack line (credit stays in the README); retro reads `docs/agents/workflow.md` as the file `/ai:setup` writes, and asks when it is missing (#283).
- ADR-0014 no longer names the deleted `session-rules-inject.sh`; ADR-0015 drops the stale count of 23 rules and records the v2.20.0 count: 22 files, 12 pathless and 10 path-scoped (#283).

## 2.20.0 — 2026-11-14

### Added

- Ship brief (`workflow/skills/triage/SHIP-BRIEF.md`, next to the Agent Brief): one subagent runs commit, PR, merge and deploy in order and stops at the first red check or an unapproved deploy. It needs a `/ai:review` APPROVE on the staged tree and stages nothing beyond the reviewed paths. `to-prd` Defer mode, `autonomous`, `harvest` and `diagnose` hand their git steps to it.
- Agent Brief § Posting: create the issue, post the `## Agent Brief` comment, then add the label, so no issue carries `ready-for-agent` without its brief.

### Changed

- `to-issues` and `to-prd` post the `## Agent Brief` comment with the `ready-for-agent` label. Before this, `autonomous` exited `brief-thin` on every issue they created.
- `autonomous` and `bin/autonomous-queue.sh` read the label string from `docs/agents/triage-labels.md` (fallback `ready-for-agent`, inner spaces kept); the skill folds the `security` exit into `review-blocked`, no longer runs `git switch -c` or `gh pr create` itself, and passes its verifier the untracked files along with the diff.
- `qa` fix loop and `diagnose` Phase 5 send fixes to a builder brief. The lead never fixes.
- `harvest` and `to-prd` Defer mode run `review` on the staged change before they hand it to the ship brief, so the review gate no longer blocks them.
- `design-to-code` runs `reviewer` on every designer diff (working tree vs HEAD, untracked files included) before the judge, also inline on hosts without subagents, fixes drift frame first and then code (the design-leads tie-break), and drops the Paper quota line and the "Mobile is not designed in Paper yet" line. `designer` drops the same quota line.
- The `grill-first` phase table and the phase-check hook list `validate-idea`, `grill-me` and `design-to-code`, and the rule names the real deployment-on-demand path.
- `review`: in a `role=lead` session a subagent stages the reviewed paths, the builder's new files included, before the lead runs `--approve`.

## 2.19.0 — 2026-11-14

### Added

- `ai-kit-doctor.sh` warns when `CLAUDE_CODE_SUBAGENT_MODEL` is not set anywhere. It checks the environment and the `env` block of `~/.claude/settings.json`, the project's `.claude/settings.json` and `.claude/settings.local.json`. Without the variable, general-purpose subagents run on the lead's model.
- `/ai:setup` branch 2i writes `env.CLAUDE_CODE_SUBAGENT_MODEL=sonnet` into the project's `.claude/settings.json` when the key is missing. It merges with `jq`, so other keys stay as they are. A plugin cannot set env itself.

### Changed

- `lead-guard` now denies these for `role=lead`:
  - `git switch|revert|am`, plus `git tag` when it creates or deletes a tag
  - `git apply`, except `--check`, `--stat`, `--numstat` and `--summary`
  - `touch|mkdir|ln`, `perl -i`, `pytest`, `cargo build|test|run|publish|install` and `go test`
  - `wrangler` verbs other than read verbs, and `gplay` commands other than `get`, `list` or `read`
  - inline `python|node|perl -c/-e` scripts that name a write, delete or process call; it checks only the script text (#281, closes #199)
- `peer-sessions-check` keeps the yaml status-block template in the injected protocol. A solo session with `role=lead` gets the full block; a solo session without a role gets a one-line pointer to the rule.
- `build-delegation-check` and `search-delegation-check` stay silent inside subagents.
- Project rules emitted for Claude Code carry the rule description in their header line. The Cursor emitter maps `paths:` to `globs:`, with `alwaysApply: false`.
- The kit's own `.claude/settings.json` no longer wires stale hook copies (ADR-0018 item 4).
- `qa-runner` pins `model: sonnet` with a `model-pin` reason. `structure.sh` asserts the `explore` and `qa-runner` Sonnet pins.
- ADR-0017 and `session-coordination` confirm the Opus lead, which the user sets with `/model`. Both state the subagent model order: per-call `model`, then frontmatter, then `CLAUDE_CODE_SUBAGENT_MODEL`, then the main model.
- ADR-0017 records when a skill's `model:` is not applied. It holds for one turn only. It is skipped without a message in auto mode when auto mode does not support that model, or when the model is outside an org `availableModels` allowlist. This is the likely, untested cause of 0 Fable requests (#270).

## 2.18.0 — 2026-11-14

### Added

- `/ai:workflow-audit`: three read-only `explore` agents audit the skill chain, agent and hook delivery, and real-use evidence, then write `docs/audits/workflow-audit-<date>.md` in fixed sections with a delta against the previous report (closes #279). Each key figure is new, worse, better, stable or not measured. Stable when |Δ| ≤ max(1, 10% of the previous value); for percentages, |Δ| ≤ 5 percentage points. A stable figure gets no slice. `/ai:checkpoint` (with or without `--also-housekeeping`) and `/ai:next` print `last workflow audit N days ago, run /ai:workflow-audit` in the ai-kit repo once the newest report is over 30 days old, or `no workflow audit yet, run /ai:workflow-audit` when none exists.
- `docs/audits/workflow-audit-2026-11-13.md`: the baseline the next run compares against.

## 2.17.0 — 2026-11-13

### Added

- `review-gate` hook (PreToolUse on Bash): denies `git commit` and `git push` unless `/ai:review` recorded an APPROVE for exactly the tree being shipped. The review skill runs `review-gate.sh --approve` after the verify pass; the marker holds the `git write-tree` id in the target repo's own git-dir, so an approval in one worktree never unlocks another (closes #276). `git commit -a`, `-i`, `-o` or a pathspec is denied outright. The only override is the user running `review-gate.sh --approve --skip "<reason>"`, logged to `ai-kit/gate-log`. Opt out per project with `--review-gate-hook=skipped`; `/ai:setup` asks once.
- When the hook cannot tell which tree ships to which repo it denies and names the plain form: a quoted or variable `-C`/`cd` target, `GIT_DIR`/`--git-dir`/`--work-tree`, a `bash -c` wrapper, or `git add` (or another index change) earlier in the same command. `git commit … && git push` in one command passes when the commit passed; a push after a rebase, pull or merge in the same command is denied.
- Known holes: scripts that commit internally (`bin/release.sh`) and a `!git commit` passthrough never reach the hook. Cursor ships no hooks, so it has no gate. `--approve` is an honour system: any agent can run it and only `--skip` is logged; a non-lead subagent can also write the marker file directly. A push compares HEAD only, so other refspecs, `--all` and `--tags` are not checked. `/ponytail-review` does not unlock a commit.

### Changed

- `/ai:review` step 5 sends blockers to a builder brief; the lead never fixes them.
- `quality-floor` loads only when code files are touched; ai-kit CLAUDE.md points to the global rules instead of copying them.

## 2.16.0 — 2026-11-13

### Added

- `quality-floor` always-on rule: SOLID, DRY and YAGNI, deep modules, parity with the nearest sibling, and one Severity line.

### Changed

- `reviewer` checks every acceptance criterion (met / not met / unverified), Out of scope, quality-floor and a parity sweep. Its report gains `## Criteria` and `## Parity` sections.
- One Agent Brief shape (`AGENT-BRIEF.md`, with Test command and Decisions in force), passed by `tdd`, `autonomous`, `design-to-code` and `review`.
- `builder` report gains `## Criteria` with per-criterion evidence (closes #267).
- `grill-me` and `grill-with-docs` append decisions to `docs/decisions.md`.
- `tdd` always delegates to the builder when role=lead.
- `tdd` and `builder` point at the right `refactoring.md` again.

## 2.15.2 — 2026-11-13

### Changed

- Lead contract: the status block is now a fixed template in a yaml fence, so the keys render in colour.

## 2.15.1 — 2026-11-08

### Changed

- Lead contract: one change gets one ship brief (commit, PR, merge, deploy in one subagent, stopping at the first red check or an unapproved deploy).
- Lead contract: the lead does one lookup itself before sending a builder on a suspected bug.

## 2.15.0 — 2026-11-08

### Added

- `judge` agent (read-only, pins `model: opus`; agent count now 7): scores a design-to-code unit against a fixed yes/no checklist with evidence. The score is passed over total checks, and the bar defaults to 100. It returns PASS, FIX or STOP. The reference is a Paper frame, a screenshot with values (`image`), or `open`.
- `bin/design-pin.sh <unit-id> <measure.json> [computed-styles-file]`: prints the pin line, which holds hashes of the reference, values, HEAD, worktree, overlay and measure. The judge recomputes the pin and refuses to score on a mismatch, so two judges on the same pin score the same input.
- `design-to-code`: the checklist goes into the designer brief before the build. The project overlay lives at `.agents/design-to-code.overlay.json`. Scoring is one judge spawn. There are at most 2 fix rounds, then STOP, and every run ends with an AskUserQuestion to the user.

### Changed

- Judge round placeholder aligned; ADR-0017 and `session-coordination` list the judge among the Opus pins.

## 2.14.0 — 2026-10-30

### Changed

- `builder`, `reviewer`, `designer` and `verifier` pin `model: opus` in their frontmatter, each with a `model-pin` reason. They keep Opus when `CLAUDE_CODE_SUBAGENT_MODEL` moves general-purpose spawns to Sonnet. Agent frontmatter beats the env var from Claude Code v2.1.251. `explore` keeps its Sonnet pin; `qa-runner` stays unpinned on purpose.
- `CLAUDE_CODE_SUBAGENT_MODEL` is now meant for Sonnet: it sets the default for general-purpose spawns only.
- ADR-0017 amended (items 1 and 3); `session-coordination` rule and `docs/mental-model.md` match.
- `structure.sh` asserts the four Opus pins and the unpinned `qa-runner`.

## 2.13.0 — 2026-10-30

### Changed

- Paper replaces Pencil as the design tool in every project (ADR-0020, #258). Existing `.pen` files stay as a read-only archive.
- `design-to-code` and the `designer` agent work from a Paper design through the Paper MCP: open the file, check the app tokens, read with `get_screenshot` and `get_computed_styles`. `get_jsx` output never becomes app code. Paper is for new design only; Paper Free allows about 100 MCP calls a week (#261).
- Prove pins a check to the frame id plus a sha of its computed styles. The done marker is one `rename_nodes` call that puts the checkmark and the source path in the artboard name (#261).
- lead-guard denies the 16 Paper MCP write tools for a lead session; reads stay allowed (#259).
- `design-leads` is tool-neutral: it applies to react, vue, nextjs, astro and flutter projects and does not apply without a design source (#260).
- Store screenshots go through the `app-store-screenshots` companion until mobile is designed in Paper (#261, #262).
- Docs drift fixed across README, SECURITY and docs/ (d6f3b46). README has a quickstart and demo GIF (7883c60).

### Removed

- `pencil` framework detection for `*.pen` files, including its whole-tree `find` walk (#260, #227).
- `design-to-code/pencil-sweep.md` and the Pencil structural sweep (#261).
- The `mcp__pencil__execute` entry in lead-guard and the plugin hook matcher (#259).
- The `brand.lib.pen` file split in `design-leads` (#260).

### Fixed

- Standard MIT LICENSE text plus NOTICE (#255).
- `cursor-global-skills` test reads the inode with GNU `stat` first (d901356).

## 2.12.0 — 2026-10-27

### Added

- ai-kit installs only for the agents you use. `~/.config/ai-kit/hosts` holds the choice, one comma-separated line from `claude,cursor,copilot,codex,gemini`. `/ai:setup` asks once per machine, and `install-global.sh` asks when it runs on a terminal. Without the file, ai-kit detects: `~/.claude` means Claude Code, and `~/.agents/skills` is linked when `~/.cursor`, `~/.agents`, `~/.copilot` or VS Code exists, so a VS Code Copilot user without Cursor now gets the skills. An installed VS Code counts as Copilot when no hosts file exists. An unknown host name is refused when the file is written, and doctor warns about one already in the file. If no chosen host reads `~/.agents/skills`, ai-kit's links there are removed and foreign entries stay. `install-global.sh` writes nothing under `~/.claude` when Claude Code is not chosen or present, and doctor prints one line per host and exits 0 on a Cursor-only or Copilot-only machine (refs #252).

### Changed

- Doctor reports a skill shadowed in `~/.agents/skills` on an info line, not as a warning. Cursor restores its own `review` there after every removal, so the warning made doctor exit 1 on every Cursor machine (refs #252).

## 2.11.0 — 2026-10-27

### Changed

- Global skill links move from `~/.cursor/skills` to `~/.agents/skills`, so Cursor and VS Code Copilot read the same links, and other hosts that read `~/.agents/skills` (Codex, Gemini CLI) now get the skills too. Existing ai-kit links in `~/.cursor/skills` are removed. A name that already exists in `~/.agents/skills` is skipped, and doctor reports it as shadowed (refs #231).

## 2.10.1 — 2026-10-27

### Fixed

- Cursor skills are linked once into `~/.cursor/skills` (plugin mode, only when `~/.cursor` exists) instead of about 35 symlinks per repo in `.cursor/skills`. The session hook adds new skills and reaps dead ones after a plugin update. `/ai:upgrade` removes project `.cursor/skills` links that point into ai-kit; real dirs and foreign links stay. Doctor, verify-setup and status accept the global dir (4c612c0, refs #231).

## 2.10.0 — 2026-10-26

### Added

- `/ai:clone-website`: rebuild an existing site's pages as local Astro or Next.js code, matching real content, assets, responsive layout and interactions. It detects the framework from the project and recommends Astro for an empty folder. Vendored from JCodesMore/ai-website-cloner-template (MIT, ee3f5a2), plus lessons from a client site and the product site clone runs.
- Rule `worker-fronts-static-site`: on a static site behind an edge Worker, forms, lead posts and redirects live in the Worker, and its handler carries the tests.

## 2.9.0 — 2026-10-23

### Added

- `/ai:validate-idea`: go/no-go research for a new product idea. It writes a sourced brief, `ai:verifier` checks the 5 key numbers, and the run ends in one recorded exit with a stop rule. Reports and a ledger land in `$IDEAS_DIR` (#225).
- `/ai:recommend-tools` offers OpenSEO as an optional SEO companion. It is offered only on web or content sites, or on request, and is never auto-installed. Unmeasured: the baseline covers the marketing site only. Re-measure after the Astro site goes live.

### Fixed

- Pencil detection finds `.pen` files at any depth.

### Changed

- Design-leads rule documents the `.pen` file split.
- Catalog: treg excluded (hosted pay-per-call broker).
- Roadmap: #226 deferred.

## 2.8.0 — 2026-10-18

### Added

- `/ai:qa` gets an opt-in personas tier: five sequential lenses (impatient, skeptic, mobile, literal reader, breaker) run in one runner. A mandatory money guard fails closed on live payment keys, blocks checkout and uses test-domain e-mail only. A finding counts as fixed only with a regression test (#224).

## 2.7.1 — 2026-10-17

### Changed

- `diagnose`: if you forced the red by mutating code or a fixture, `diff` against a pristine copy to prove the mutation landed before you trust it. Pattern from mattpocock/skills f3fc563.
- `grill-me`: word each question so "yes" accepts the recommendation. Pattern from mattpocock/skills 95249b0.
- Sandcastle reviewer pin moved to 7a4e7f7. No vendored file changed; upstream did not touch the template.
- Catalog: marketingskills and social-media-skills excluded.

### Fixed

- 2.7.0 changelog: the stack-fit line was corrected after release.

## 2.7.0 — 2026-10-15

### Added

- `/ai:setup` offers `rtk` on every repo, since it is universal, and offers graphify on repos with about 500 code files or more that graphify can parse. Both offers check the `.ai-kit-setup` marker first and skip a question already answered (#219, #220).
- `/ai:recommend-tools` offers `graphify hook install` for routine graph refresh. The hooks run the same AST-only rebuild as `graphify update`, no LLM.
- Stack-fit rule for graphify: fit is weak when most source files yield no symbols (`.astro` and `.svelte` give imports only). rtk is offered on every repo.

### Changed

- The graphify hint in the search-delegation hook shows once per session instead of on every Bash call (#214).
- The first graphify run is pinned to `--backend claude-cli`, so files never go to whichever provider's API key happens to be set. The `AGENTS.md` graphify block and `/ai:recommend-tools` step 4 now show the pinned command. `.agents/memory/` is excluded from the graph by default.
- README lists rtk and the graphify setup offer.

### Fixed

- The once-per-session hint hook drops a `session_id` that contains `/` or `..` before using it in a file path.

## 2.6.0 — 2026-10-14

### Added

- `rtk` companion in `/ai:recommend-tools`: a PreToolUse Bash hook that compacts command output. It offers the hook only; the proxy, delegate-reads and telemetry options are declined (#110).
- Vetting record in `plugins-excluded.json`: rtk moved from Ignore to companion after a live test showed its rewrite and the ai-kit `additionalContext` working on one Bash call.
- `morluto/rea` added to the excluded plugins list with the usage rationale.

### Changed

- Prep and debug skills run on Fable; the lead session stays on Opus.

## 2.5.1 — 2026-10-11

### Changed

- `lead-nudge` now tells lead sessions to pass model "sonnet" on general-purpose spawns for CLI, browser or mechanical work (#212). Closes #212.
- The `designer` agent reads only the assigned frame's subtree when building code.

## 2.5.0 — 2026-10-10

Advisory hooks ship machine-wide via the plugin and refresh on /plugin update; /ai:upgrade cleans up the old project copies. Peers: /plugin marketplace update, /plugin update, restart once, then /ai:upgrade in each repo.

### Changed

- The `search-delegation`, `build-delegation`, `phase-check` and `context-drift` hooks ship in the plugin's `hooks/hooks.json` instead of being copied into `<project>/.claude/hooks/`, so a hook fix reaches every project with `/plugin update` (#205, ADR-0018). Each hook reads the project's `.ai-kit-setup`: no marker means silent; the first three fire unless their `branches.<name>_hook` is `skipped`, `context-drift` stays opt-in and fires only on `wired`.
- `/ai:setup` branches 2d, 2f and 11 only record the marker flag. `apply-search-delegation-hook.sh`, `apply-build-delegation-hook.sh`, `apply-phase-check-hook.sh`, `apply-context-drift-hook.sh` and `install_project_hook` are removed.
- `/ai:upgrade` deletes the four old project copies and their `.claude/settings.json` entries; every other hook and key stays.
- `/ai:doctor` replaces the project-hook wiring and `cmp` drift checks with one warning per leftover copy: `stale project copy of <name> hook, run /ai:upgrade`.
- The `global-rules-link` hook also runs at SessionEnd and points `~/.claude/rules/ai-kit` at the newest version dir in the plugin cache, not at the running plugin's own. The session after a `/plugin update` starts on the new rules instead of one session later (#205).
- `/ai:upgrade` on a marker already at the running version prints `already on <version>, marker left as is` and leaves the marker as is. The link repairs, rule re-emit and hook-copy cleanup still run. `/ai:upgrade` now gives the order: `/plugin update`, restart, then `/ai:upgrade`.
- `write-setup-marker.sh --help` prints the usage and exits 0, also after the project path; before it tried to `cd --help` or exited 1.
- `/ai:doctor` accepts a global rules link to any version dir in the plugin cache, so a rollback that leaves a newer dir behind no longer warns.

## 2.4.2 — 2026-10-10

### Added

- `lead-nudge` hook (UserPromptSubmit, bundled): in a session whose claim says `role=lead`, one fixed line is injected before every user prompt: open with Doing / Where / Needs-you / Advice, recommendation in the same turn as any question, invoke the phase skill instead of naming it, lookups after the first go to an agent, briefs carry "Decisions in force". Skips `/`, `!` and relayed `<cross-session-message>`, `<agent-message>`, `<task-notification>` prompts. Three Fable leads on 2026-10-10 kept the execution half of the contract (lead-guard) and dropped the posture half (status block on 2/10, 0/6 and 2/6 replies; "advies?" typed twice). Closes #201.
- `peer-sessions` SessionStart line names the role: alone on the repo → `role=lead (no other session on this repo: you are lead)`. A lead that claimed `role=build` while alone then committed, pushed and ran tests itself with nothing to deny it.

### Fixed

- `lead-guard`: a redirect into a memo path (`~/.claude/…`, `.agents/memory/…`, `.planning/…`) no longer counts as work; `printf >> MEMORY.md` was denied in two lead sessions (#199).

## 2.4.1 — 2026-10-10

### Fixed

- `lead-guard` hook: package runners (`npx`, `npm`, `pnpm`, `yarn`) pass when the segment ends in a read verb (`whoami`, `list`, `ls`, `status`, `info`, `view`, `show`, `get`, `describe`, `audit` without `fix`, `search`, `why`, `help`, `doctor`, `explain`, `outdated`, or a sole `--help`/`--version`); `run`, `exec`, `x`, `dlx` and `create` stay denied. `curl`, `wget` and httpie are denied only with a mutating method (`POST`, `PUT`, `PATCH`, `DELETE`) or a body (`-d`, `-F`, `-T`, `--data*`, `--form`, `--upload-file`, `--json`, httpie `key=value` items). Live false deny on `npx wrangler whoami; npx wrangler deployments list` in a content site lead session, 2026-10-10. Test case now covers 127 asserts, including a trailing-space `http ` command that crashed under `set -u`.
- `search-delegation-check` hook: a plain `grep` counts as a repo-wide sweep only when recursive (`-r`, `-R`, `--recursive`, combined short flags with r/R). `cmd | grep x` and a grep on one named file stay quiet. 6 fires, 0 real sweeps in one lead session.
- `phase-check` hook: relayed `<cross-session-message>`, `<agent-message>` and `<task-notification>` prompts exit silently, like `/` and `!` prompts.
- `recommend-tools` skill: no longer runs `graphify claude install` (it wrote two absolute-path PreToolUse hooks, a duplicate CLAUDE.md block and a `settings.json.graphify-bak`); the companion block is appended to CLAUDE.md directly (#203).

### Changed

- `session-coordination` rule: "Every spawn names its model" removed (the Opus default via `CLAUDE_CODE_SUBAGENT_MODEL` covers it); interim progress lines and peer acks are exempt from the status block; an unanswered Needs-you survives "ok, do X" and lands in the artifact as open, never as decided; the "Decisions in force" block says "none" when none apply.

### Verified live

- Main-thread PreToolUse payload lacks `agent_id`, subagent payload carries it: the content site lead's own Chrome `navigate` was denied while its subagent navigated under the same `role=lead` claim (#199).

## 2.4.0 — 2026-10-10

### Added

- `lead-guard` hook (PreToolUse, bundled, machine-wide): a session whose claim says `role=lead` is denied `Edit`/`Write`/`MultiEdit`/`NotebookEdit` on repo files, mutating or heavy Bash (commits, pushes, test suites, builds, e2e, simulator boots, `sed -i`, redirects, `asc`/`gh`/`eas` writes, `rm`, `kill`), `mcp__pencil__execute` and Chrome write tools. Memo and scratch paths (`~/.claude/`, `.agents/memory/`, `.planning/`, `$TMPDIR`, `/tmp`) stay allowed, so checkpoints and claims still work. Subagents (payload carries `agent_id`) and non-lead sessions pass through. The only override is the role: `ai-kit-claim.sh set role=build`. Harvested from two mobile app B lead sessions (2026-10-09/10) in which the lead did 104 Pen edits and 71 browser actions inline while the prose rule said to dispatch.
- `session-coordination` rule: the lead contract. The lead never executes (code, tests, builds, e2e, commits, `.pen` edits, browser and store-console flows, CLI release ops all go to subagents); opens every reply with one status block (Doing, Where, Needs-you asked once, Advice for every open choice, and a one-time pushback with reasons when an instruction would make the product worse); accepts no agent claim without evidence or a few targeted reads of its own; guards quality against the project's design principles through a reviewer subagent; guards scope and picks simplicity; models: strongest model for the lead, Opus default for subagents via `CLAUDE_CODE_SUBAGENT_MODEL`, another model per spawn only when the task fits it. Shared resources are announced on take and release, never asked for; a permission denial is final for the session. Body stays within the 14-line budget the peer-sessions hook injects.
- `secrets-hygiene` rule: `## E2E and test runners`. Credentials from an env file outside the repo, passed through process env (never argv), labelled input steps, grep the runner's logs for the value after a run. A real password landed in a tracked `.env.example` and in Maestro argv and 16 log files within one hour.
- `mark-recommended-option` rule: a turn that ends with a question carries the recommendation in that turn, also in prose. "advies?" was typed six times in one day.
- `designer` agent: `## Pen authoring mode` (fresh scope per `execute`, visitor reads, masters first, light theme when a brand kit exists, `sips` for measurement, md5 on untouched exports). 9 of 14 designer runs authored the `.pen` with no guidance for it.
- `builder` and `designer` agents: evidence, not claims (`git diff --stat` opens Changed, the runner's own count line in Tests, artifact path in Verified); heavy runs are granted by the brief and start only after a `ps` check; never discard work (`git checkout --`, `reset`, `stash`, `clean` forbidden). `builder` gets a small-change path (under ten lines: skip Red-green, still type-check and run the nearest test).
- `explore` agent pins `model: sonnet` (bounded read-only role) and counts images and design exports as codebase artefacts. `eval-structure.sh` now allows a model pin only with a `<!-- model-pin: <reason> -->` line.
- `verifier` takes a design score as a claim; `reviewer` gets a working-tree-vs-HEAD mode and optional sweep terms; `qa-runner` states it is web only.
- `design-leads` rule `paths:` now covers Expo and React Native layouts (`app/**/*.tsx`, `src/app/**`, `src/features/**`).

### Deferred

- #195 device-runner agent for mobile E2E, #196 committer agent, #197 PreCompact memo hook, #198 sync-plugin-rules root resolution, #199 lead-guard gaps (`git -C`, quoted commands, `jq`/`awk` comparison false deny, live `agent_id` check), #200 `ai-kit-heavy.sh` shared machine-load gate.

## 2.3.0 — 2026-10-09

### Added

- `session-reap` hook (SessionStart + SessionEnd): kills detached processes (ppid 1) that ended sessions left running, such as dev servers, previews and headless browsers. A process is a target only when its environment carries the `AI_KIT_SESSION_ID` of the ending session or of a session with no live registry entry. Terminal and tmux processes, and processes of live sessions, are never touched. clear, resume and compact do nothing. Kills are logged to `$XDG_STATE_HOME/ai-kit/session-reap.log`. macOS only: Linux `ps` has no `-E`, so the hook does nothing there.

## 2.2.1 — 2026-10-01

### Fixed
- **Plugin subagents never resolved from a skill.** Agents lived at `workflow/agents/<name>/AGENT.md`; Claude Code namespaces a subdirectory, so they registered as `ai:qa-runner:qa-runner` while skills asked for `subagent_type=qa-runner`. Agents are now flat `workflow/agents/<name>.md` and every skill delegates with `subagent_type=ai:<name>`. `eval-structure.sh` fails a skill that names an agent without the `ai:` namespace. `install-global.sh`, project bootstrap and `/ai:upgrade` link `<name>.md` files; upgrade removes a project's old per-dir agent links. `emit-agents.sh`, `count-primitives.sh`, `ai-kit-dedupe.sh` and the ecosystem audit read the flat layout.

## 2.2.0 — 2026-09-29

### Changed
- **A lead session dispatches, it does not execute.** `session-coordination` defined lead only as owner of push/merge order, so leads built, tested and committed inline and filled their context with suite output. The rule now sends code edits, test changes, suite runs, builds, e2e and commits to subagents (`builder`, `designer`, `qa-runner`, `explore`), keeps inline work to one lookup or a one-line fix, requires invoking the phase skill instead of naming it (naming `tdd` passes the phase check and skips the builder), and has the lead check agent claims before relaying them. The peer-sessions hook injects these bullets whenever peers are live. ADR-0014 amended. Harvested from the SaaS app and the mobile app.

## 2.1.0 — 2026-09-27

### Added
- **`design-to-code` has a fifth flow, `store` (#192).** It builds App Store and Play Store screenshot slides from the app's own `.pen` screen masters: each phone is a new shell instance with the screen's content master in its slot, captions and decoration sit outside the shell, and everything lives in one section the flow asks to keep or delete. A frame is store size / 3 exported at scale 3 (440x956 → 1320x2868); sizes not divisible by 3 get another scale or a 1:1 frame. Verified live in the mobile app: Home exported at 1320x2868, section deleted, `.pen` diff empty afterwards.
- **`app-store-screenshots` companion for mobile apps (#191).** ParthJadhav/app-store-screenshots, pinned `7faf7fc`, offered by `/ai:recommend-tools` only when the repo has `ios/` and `android/` (or a Flutter pubspec plus one of them). It is the fallback for apps without a `.pen`. It scaffolds a local Next.js editor whose API routes write to disk, so the entry and its AGENTS.md pointer say: sibling folder, never inside the app repo, never deployed. The earlier Ignore verdict moved to `plugins-excluded.json` `reversed[]` with the evidence that overturned it.

### Changed
- **Three `.pen` hard rules in `design-to-code`, for every flow that writes.** New nodes do not render in the `execute` call that creates them, so screenshot and export in a later call. Writes land in the active editor, not in `filePath`: run `get_app_state` before each write and claim Pen from peer sessions. Save via File > Save, then check mtime, `~/Library/Logs/Pen/main.log` for `Failed to serialize`, and the file diff.

## 2.0.4 — 2026-09-23

### Fixed
- **`/ai:upgrade` downgraded a marker newer than the running kit (#190).** A session still on the 2.0.2 plugin after `/plugin update` stamped the SaaS app's 2.0.3 marker down to 2.0.2, printed the changelog slice backwards and re-pinned project links to the older cache, with no warning. With several peer sessions open, one running the new plugin and one the old, this is the normal state. Upgrade now exits 1 before writing: `marker is newer than the running kit (X > Y); restart the session after /plugin update`. A deliberate rollback is a manual marker edit.

## 2.0.3 — 2026-09-23

### Fixed
- **`verify-setup.sh` failed projects that opted out of the dev-environment branch.** The `dev-environment.md` check ran unconditionally, so a marker with `branches.dev_environment: false` always reported `FAIL: dev-environment.md` (seen in the SaaS app on 1.91.0 and again on 2.0.2). The check now skips when the marker says `false`; a marker without the key is still checked, the same rule `domain_docs` already follows. Test: `tests/bin/cases/verify-setup-skipped-doc-branches.sh`.

## 2.0.2 — 2026-09-21

### Changed
- **The always-on rules payload is 24% smaller.** Measured on the installed set: 7,533 words → 5,183, of which the pathless always-on subset is now 3,934. Two universals dropped from the global channel (`context7`, `parallelize-independent-work` — `universal: false`, still emitted to consumers on request), three rules gained `paths:` scopes so they load only when a matching file is touched (`content-honesty`, and the two feedback shell rules), and the remaining prose was tightened. The four `default_mode: on-demand` universals are untouched. Every session in every project pays this; the cut is permanent.
- **`/ai:checkpoint` runs no hygiene report by default.** The full `ai-kit-hygiene.sh` report costs ~5,700 tokens and a checkpoint is a snapshot, not an audit. `--also-housekeeping` still runs it and auto-applies the safe fixes; `--skip-housekeeping` is now the explicit form of the default. The stale-entry scan in §5 batches into one `git for-each-ref` instead of one `git branch --show-current` per index line.

### Added
- **`/ai:upgrade` caps the CHANGELOG slice it prints.** A marker several releases behind printed the whole backlog into the session for what is usually a one-field bump. The slice now stops at 80 lines and points at `CHANGELOG.md` for the rest.

### Fixed
- Two slash-command descriptions (`/ai:docs-sync`, `/ai:hygiene`) shrunk to one line each — they are read in the skill index of every session.

## 2.0.1 — 2026-09-21

### Fixed
- **A corrupt `.ai-kit-setup` read as a healthy install.** Nine scripts parsed the marker with their own inline `python3 -c`; doctor turned a parse error into `setup_mode=""` and fell through to auto mode, upgrade turned it into `skip_skill_merge=False` and merged skills anyway, status interpolated the project path into python source. `lib/setup-marker.sh` is now the one reader (`marker_get <file> <dotted.key> [default]`): a bad marker prints the file and the JSON error on stderr and exits 1. Doctor, status and upgrade stop there; verify-setup reports it as the failed "valid JSON" check. No change on a valid marker. Test: `tests/bin/cases/doctor-corrupt-marker.sh`. (#184)
- `/ai:upgrade` names the key to check: `jq -r .ai_kit_version .ai-kit-setup`.

### Verified
- #140 closed: the plugin ships `CHANGELOG.md` since 2.0.0 and `/ai:upgrade` 1.93.2 → 2.0.0 printed the release slice in the content site.

### Score
- 78/100 (`docs/score.md` row c): Works 26, Structure 16, Catalog 15, Docs 11, Process 10.

## 2.0.0 — 2026-09-19

### Removed
- **11 skills with zero recorded use** (usage log: 1601 events across 40 projects, none for these): `zoom-out`, `show-me`, `ship`, `prototype`, `phase` (the `/ai:phase` slash command stays), `onboard`, `improve-codebase-architecture`, `design-direction`, `contribute-eval`, `audit-architecture-vue`, `audit-architecture-nextjs`. Each cost description tokens in every session's skill index. `autonomous` opens its PR with `gh pr create` directly; the phase-check hook and the `grill-first` rule point Deployment at the project's own release procedure. 44 → 33 skills. Two consumer docs still name `/ai:ship` by hand (the hub app `CLAUDE.md`, the Laravel app `docs/agents/workflow.md`); emitted rules pick up the new wording on `/ai:upgrade`.
- **The per-skill "Usage logging" section** in 23 SKILL.md files. The plugin's PostToolUse hook has logged every Skill call since it was wired; the sections were dead weight.
- **The committed `workflow/` mirror.** `bin/`, `standards/`, `context/`, `orchestration/` and `CHANGELOG.md` were tracked twice, policed by four `sync-plugin-*.sh` scripts and six structure asserts. The canonical trees now live under `workflow/`; the repo-root paths are symlinks (ADR-0016). One copy, nothing to sync, 26k tracked lines gone. Plugin layout unchanged.

### Fixed
- **`detect-tooling` filed every ai-kit rule as "custom".** `detect_agent_stack` matched `.cursor/rules/*.mdc` basenames against a nine-name list frozen when the emitter stopped using those names, so on the umbrella repo 23 of 25 generated rules were reported as hand-written. Classification now keys on the `<!-- Generated by ai-kit ... -->` marker the emitter writes; the list stays for legacy files.
- **`global-rules-link.sh` silently linked nothing when reached through a symlink.** It tested `..` with `[ -d ]` (physical) and then `cd` (logical); the two disagree across a symlink. `pwd -P` throughout.
- README named `handoff` (merged into `checkpoint` in May), pinned `v1.10.0` as the example release, and gave companion counts of 21/25/12 against 24/28/23 in the JSON they cite.

### Added
- **`docs/score.md`**: a five-dimension quality rubric with a measurement table. First measured score 63/100 on 2026-09-19 from four read-only audits; 75 after this release's batch. The 94/100 that circulated in session memory had no rubric and never moved; retired.
- **Release cadence in CONTRIBUTING**: at most one release per working day; a patch ships only after a consumer has run the minor it patches.
- Six audit follow-ups as issues with roadmap rows: #184 marker helper, #185 (closed by this release), #186 catalog prune part 2, #187 gh failures read as absence, #188 dead scripts and wrapper families, #189 test gaps.

## 1.94.2 — 2026-09-19

### Fixed
- **Every patch bump dirtied every generated rule file.** `emit-rules.sh` stamped the kit version into the header of each `.claude/rules/*.md` and `.cursor/rules/*.mdc`, so `/ai:upgrade` 1.93.1 → 1.93.2 in the mobile app changed one comment line in 26 files with no rule change behind it, and polluted a fix-branch worktree. The header is now `<!-- Generated by ai-kit from standards/rules/<name>.mini.md -->`, same as the global variant since v1.94.0; the version lives in `.ai-kit-setup` and nothing read it from the header. The next emit rewrites the header line once per file; after that a rule file only changes when its rule does.
- **`verify-setup.sh` demanded `.cursor/skills` from a project that opted out of the skill merge.** A marker written by `ai-kit-upgrade.sh --skip-skill-merge=true` (v1.79) carries `skip_skill_merge: true` but no `project_skills_merged`, and the fallback derived "merge" from `setup_mode=solo-both`, so `--strict` failed on `.cursor/skills present` in the mobile app (Cursor retired, Claude-only). `skip_skill_merge=true` now counts as `project_skills_merged=false`, per ADR-0012's reading of the retrofit flag.

## 1.94.1 — 2026-09-19

### Fixed
- **`/ai:doctor` hid the global-rules link behind a legacy `setup_mode=project-only` marker.** The hub app carries that value (ADR-0012's enum, not a fact about the machine) and got no `global rules` line at all in v1.94.0 — yet the host loads `~/.claude/rules` there like in every other project. The check now skips only on the explicit `--project-only` flag; verified live in the hub app and the SaaS app (`ok global rules linked … 23 rules load in every session`).

## 1.94.0 — 2026-09-19

### Changed
- **Universal rules ship through the plugin — `~/.claude/rules/ai-kit`, no per-repo copies (ADR-0015, #171 release 1 of 2).** Three of five ai-kit-marked repos on the reference machine loaded zero universal rules: their owner reverted the 58 files `/ai:setup` wrote ("we hebben ai-kit toch global geïnstalleerd"); the other two carried copies that never received a new rule (#149). Measured today with the #182 headless-sentinel method: Claude Code loads `~/.claude/rules/**/*.md` natively in every project on the machine — pathless files at session start, `paths:`-scoped files on first touch of a matching file, symlinked directories included; subagents get none of it, same as project rules. So the 23 universal always-on rules (17 pathless / 5,239 words, 6 `paths:`-scoped / 2,304) are now pre-emitted into the plugin's `rules/` by `bin/sync-plugin-rules.sh` (`emit_claude_code_global`: `paths:` passthrough, the rule's one-line description in the header, no version stamp — the payload changes when a rule changes, not per release; `--check` drift-tested in the suite and re-stamped by `release.sh`), and a second plugin SessionStart hook, `global-rules-link.sh`, keeps `~/.claude/rules/ai-kit` pointing there with one idempotent `ln -sfn` — the plugin cache path carries the version, so the first session after a `/plugin update` re-points it (that session still ran on the old link; one-session lag, then correct). A real directory at that path is never clobbered. On-demand universals (`code-audit`, `refactoring`, `aposd`, `pragmatic`, `session-coordination`) stay out: nothing under `~/.claude/rules/` can be fenced. `/ai:doctor` reports the link (linked with rule count / dangling / stale after update / real dir in the way / opted out; `info` when no global channel exists at all, skipped for a project-only project — and still reported under the machine-wide `no-globals` opt-out, which is about skill symlinks, not rules), `context-lean` prints the global set as one note line. Opt out machine-wide: `bin/ai-kit-no-global-rules.sh on` (writes `~/.config/ai-kit/no-global-rules`, removes the link; `off` restores it on the next session start). `builder`, `designer`, `reviewer` and `verifier` now list both rule directories (`find … -exec head -4`, so an empty directory on either side never aborts the call under zsh) before their first edit or verdict. The header's `Source:` path is the real one, `standards/rules/feedback/…` for the eight feedback rules — release 2's `/ai:upgrade` keys on it. `CONTRIBUTING.md` and the `harvest` rule-edit recipes gain the `sync-plugin-rules.sh` step. Release 2 (setup/bootstrap: stack rules only per repo, docs scaffold as a recorded choice, `detect-tooling` recognising the ai-kit header, `/ai:upgrade` removing the generated universal copies) follows once the global channel is confirmed live downstream.

### Removed
- **`bin/hooks/session-rules-inject.sh`, `bin/ai-kit-no-rule-injection.sh` and their tests.** ADR-0011 kept the unwired injection hook as a fallback for "a host stops loading `.claude/rules/` natively"; that host would drop `~/.claude/rules/` too, and the project-rules concept with it. ADR-0011 is superseded by ADR-0015; the glossary gains *Global channel*, *Global rules* and *Stack rule*.

## 1.93.2 — 2026-09-19

### Fixed
- **`/ai:status` inside the ai-kit repo told the kit to bootstrap itself.** "Marker: absent → run /ai:setup" and "Bootstrap: partial — missing .claude/skills" are wrong for the source tree: the kit is not a consumer, never carries a marker, and running setup there would emit its own rules into itself. The script now recognises the source tree (`bin/emit-rules.sh` + `standards/rules/` + `workflow/skills/`) and says to run it from a consuming project.

## 1.93.1 — 2026-09-19

### Fixed
- **`/ai:upgrade` left a removed rule's generated copy behind.** After v1.93.0 dropped `branch-cleanup-after-merge`, the hub app still carried the emitted file — pathless, so loaded every session, with no source to re-emit from. Upgrade now removes a generated `.claude/rules` file (ai-kit header) whose source is no longer in `standards/rules` and reports it as `removed:`; hand-written files are never touched.
- **`context-lean` skipped symlinked rules.** `find -type f` ignored `.claude/rules/*.md` that are links into `.agents/rules/`, so the always-on count was short (the hub app: 3 files, 807 words). Symlinks count like files — the host loads them the same.

## 1.93.0 — 2026-09-19

### Changed
- **Ten always-on rules rewritten shorter — 4,867 → 2,937 words, no instruction dropped (#183 step 2).** With the host loading every pathless rule at session start, the length of the universal set is the kit's own tax on every consumer. `git-hygiene` 1,028 → 589 (the epic-branch 422 lesson, the worktree + `composer install` lesson, the issue-keyword parser lesson and the by-path staging rule all survive at full specificity; the prose around them does not), `context-discipline` 742 → 461, `pre-write-discipline` 649 → 392 (its ponytail paragraph claimed "Claude Code has no rules primitive" — wrong since #182, gone), `grill-first` 535 → 392 (the phase → skill table stays: Cursor has no `phase-check` hook to carry it; `prototype` added to the table and to the hook line), `parallelize-independent-work` 459 → 335, `mark-recommended-option` 341 → 149, `minimal-comments` 309 → 200, `context7` 288 → 171, `bsd-sed-word-boundary` 275 → 91, `deployment-on-demand` 241 → 127. A reviewer diffed every old body against its rewrite for lost operative instructions and found three — the phase table, the `"no questions"` skip phrase, the build-artifact hatch — all restored before release. Default universal emit: 17 pathless / 5,528 words, from 24 / 9,678 before #183 (−43%).

### Removed
- **`branch-cleanup-after-merge`** (feedback rule): no skill read it, and `docs-sync` already does the sweep — it now also skips `release/*` / `epic/*`, the two exemptions the rule encoded. ADR-0007 marks it removed. Feedback rules sit outside the canonical rule count, so the 45 stays 45.

## 1.92.0 — 2026-09-19

### Changed
- **The universal always-on set drops from 24 rules / 9,678 words to 17 / 7,488 — nothing removed, seven rules now load only when their subject is on the table (#183).** With the host loading every pathless rule at session start (v1.91.0), the kit's own universal set had become ≈ 14k tokens before the first prompt in every consuming project. Six universal rules whose subject is file-bound now carry `paths:` and load on touch, verified with a headless probe (a `src/**` rule was absent before `Read src/a.ts` and present after; a `docs/**` sibling stayed out): `domain-model-first` → `**/Models/**, **/domain/**, **/migrations/**, **/entities/**, **/schema*, **/content.config.*, CONTEXT.md`; `latest-stable-deps` → manifests and lockfiles (its body now says that a Bash `npm install foo@^2` never touches one — read the manifest first); `semver` → `**/CHANGELOG*, VERSION, package.json, pubspec.yaml, composer.json`; `gitignore-public-assets-trap` → `**/.gitignore`; `observability` → `**/Http/**, **/controllers/**, **/*services/**, **/jobs/**, **/middleware/**, **/api/**, **/pages/**, worker/**, **/logging*` (checked against all six target repos, including the content site's `worker/*.ts` and the mobile app's `lib/network_services/`); `testing-pyramid` → `**/tests/**, **/test/**, **/__tests__/**, **/*.test.*, **/*.spec.*, **/*_test.*` (root-anchored `tests/**` would have missed the hub app's `packages/*/tests`). `branch-cleanup-after-merge` becomes `on-demand` — `docs-sync` already does the sweep, and now also skips `release/*` / `epic/*`, the two exemptions that rule encoded. `writing-style` stays pathless on purpose: commit bodies, PR text and chat answers have no file trigger. The seventeen that stay always-on are the behavioural guards a session cannot know it needs in advance; shortening the nine longest of them (git-hygiene 1,028 w down to bsd-sed-word-boundary 275) is the second half of #183. Downstream: `/ai:upgrade` re-emits.

## 1.91.0 — 2026-09-19

### Changed
- **Rules on Claude Code: the host loads them, so the emitter now says which ones, when.** Measured 2026-09-19 (CC 2.1.278, headless sentinel probe, #182): Claude Code reads every `.claude/rules/*.md` that has no `paths:` frontmatter at session start — all of them, no budget — and a file with `paths:` only when a matching file is touched. ai-kit's emitter wrote no `paths:`, so every emitted rule was always-on for real: the hub app carried 32 files / 14,288 words (≈ 19k tokens) into every session, the mobile app 27 / 12,558 — on-demand audit checklists included. The premise of #144 ("always-on is inert on Claude Code") and the injection hook withheld in #148 no longer hold; the native loader was already spending 7× that budget with no selection. `bin/lib/emitters/claude-code.sh` now emits a rule's own `paths:` (15 always-on stack rules gained one: `laravel-conventions` → `app/**, routes/**, …`, `a11y` → `**/*.tsx, **/*.vue, …`, `sql-style` → `**/*.sql, **/migrations/**`, `design-leads` → `**/*.pen, src/components/**, …`), fences every `default_mode: on-demand` rule behind `paths: [".on-demand/**"]` — never auto-loaded, a skill reads it by path (`code-audit` and its six stack extensions, `aposd`, `refactoring`, `ddd-distilled`, `release-it`, `copy-nl`, …) — and leaves universal always-on rules pathless. Two source invariants are pinned by test: `paths:` is a single-line flow list, and an on-demand rule never declares one. `/ai:upgrade` re-emits the ai-kit rules a project already carries (feedback/, external/ and .nano sources resolve; a generated file whose source is gone is reported as `stale:`; hand-written files untouched), so the frontmatter reaches downstream copies. `context-lean` now counts pathless rules as the always-on tax in two buckets: the kit's universal set as a note (the hub app: 25 rules, 10,993 words — a kit decision, not scored against the project) and everything else pathless as the project's own, warned above 2,000 words (the hub app: 4 rules, 2,489 → gone after `/ai:upgrade`). ADR-0011 status, the emitters README, `phase-check.sh`, the setup skill and the glossary now describe the structural behaviour; the injection hook stays in the tree unwired as a fallback and strips frontmatter properly should it ever run.
- **Subagents read the rules they need — nothing else delivers them.** The same probe showed a subagent receives CLAUDE.md, memory and its AGENT.md, never `.claude/rules/` and (unless `tools: All`, ≈ 70k tokens of listings per spawn) no Skill tool. `builder`, `designer`, `reviewer` and `verifier` gained one concrete step: one `head -3 .claude/rules/*.md` for the `paths:` map, then `Read` only the rules whose `paths:` cover the files in scope, and for the pathless ones only the `docs/agents/active-rules.md` rows that apply — never the directory wholesale. A reviewer treats a violated rule as a finding; a verifier treats a claim that holds only by ignoring one as REFUTED.

## 1.90.2 — 2026-09-19

### Fixed
- **`verify-setup.sh` failed `domain.md` on every project that skipped domain docs.** The check ran unconditionally while `architecture.md` and `docker.md` were already gated on their marker branch, so `/ai:upgrade` ended with a red `--strict` verify (the content site: 15/16) and the only way to green was creating a file the user had chosen not to have. Only the `domain_docs` branch writes `docs/agents/domain.md` — bootstrap copies `workflow.md`, never `domain.md` — so a marker with `domain_docs: "skipped"` now skips the check; an older marker without the key keeps it. `workflow.md` stays unconditional (bootstrap-owned regardless of the workflow branch). Regression test `verify-setup-skipped-doc-branches.sh`.

## 1.90.1 — 2026-09-19

### Fixed
- **`emilkowalski-skills` install command installed nothing.** `companions.json`, `recommend-tools` step 3 and the AGENTS.md glue told the agent to run `npx skills@latest add emilkowalski/skills … -s animate,review-animations,…` — the `skills` CLI reads a comma-joined list as one skill name, prints "No matching skills found" and exits without installing. Written 2026-09-15, never executed; found by running it during the 2026-09-19 re-check. The flag is space-separated (`-s animate review-animations …`); all three places now say so, and the glue's "installs all 14" is 13 (the upstream count). Both tiers are now actually installed in the legacy app (155 motion files, sonner) and the animation tier in the hub app (40).

### Changed
- **`prototype` UI branch: each variant gets a name and an axis, and the handoff is a tradeoff table.** Two mechanisms folded in from emilkowalski/skills `prototype` (MIT, credited in UI.md): variants are named for their direction ("Quiet", "Dense", "Editorial" — never Option A/B/C) with the axis they disagree on stated before code, and step 5 presents the set as `variant · axis · when it's right · its cost` and stops — never pre-picks. The rest of Emil's skill is a functional twin of the branch that already existed (N variants on one route, floating switcher, `?variant=`), plus a `/prototype` name clash with `/ai:prototype`, so it is not wired.
- **`VETTING.md`:** the `emilkowalski-skills` entry gains a 2026-09-19 re-check — SHA unchanged upstream, counts corrected (13 skills / 22 `.md`), and each of the six unwired skills now carries a Confirmed objection against the current target repos (the legacy app, the mobile app, the SaaS app, the Laravel app, the hub app, the content site): `emil-design-eng` shares every cubic-bezier and every component topic with `animate`+`RECIPES.md`; `pick-ui-library`'s picks are already installed (9/18 in the legacy app) and React-shaped; `apple-design`'s physics lives inside `vaul`; `animate-expo` has no React Native target (Flutter lead confirmed, for good); `mobile-native` fills a real `modern-web-guidance` gap (0 guides for safe-area/viewport-fit/tap-highlight) but the only mobile-web repo declined it — its one concrete finding was a one-line `viewport-fit=cover`, fixed there.

## 1.90.0 — 2026-09-18

### Added
- **`design-to-code`: the second harvest — what two more design-first repos learned, filtered.** Assessed a 208 KB project pencil skill (23 files, artefact-derived parity ledger, expiring exemptions, contract-aligned build) and a user-scope `design-check` skill (a stale fork of a fidelity script) against the kit; took ten mechanisms as short rules, left the stack (scripts, rule ids, MSW seam, node ids), the dead (an eval set with no runner, vendored Pencil docs, 19 files naming MCP tools that no longer exist) and the already-covered (loose copies, one screen at a time, never Read a .pen). Audit: the design is audited for what the code will need — states drawn per interactive element, a frame for every overlay the code opens (grep the code for dialog/sheet/confirm), contrast and touch targets; who fixes what (drift and below-bar you fix; a gap or a token-changing contrast failure you propose); never write a design string from memory; a recurring measurement error becomes code in the project's check, not a note in the skill. Build, three rules two repos each learned the hard way: spec table before the first line of code (a 22/800 heading ships as 17/600 from a text dump), frame proposes / contract disposes (a field the API lacks is mock-only plus an issue, never an invented column; UI-only screens exempt), rebuild means clean slate. Prove: a golden or self-baseline compares the app with itself and can never show app ≠ design; colour is the leg that slips — assert it, and pick a variant by the node's token, never its name; a test entry (query param, flag, fixture) may swap data and state, never styling. Copy, because a text gate compares literal substrings: frame and code in the same pass, identical string; placeholder text in the map is a literal copy; text inside a master re-runs every instance's check, so accept-with-reason is part of a copy pass; the review surface for a copy pass is the design file's diff plus a change list, not a sibling frame per line (field report from a 121-edit copy pass the same day). Done is derived, not declared: the code names its frame where a grep finds it, the passed check is pinned to the frame's hash, an exemption has a reason, an owner and an expiry ≤ 30 days — "a permanent exemption is a lie with a config key". The `designer` subagent carries the three build rules.
- **`pencil-sweep.md`: five verified Pencil edges that fail silently.** `BROKEN-REF` in the promote sweep — an instance whose master was deleted collapses to 1px or an empty box and the export draws a red hatch a raster tolerance hides (one sat in a baseline for three months; not `Update`-able, `Replace` it); read tokens with `resolveVariables:false` or raw hex looks tokenized; trailing dead space (last child's bottom ≠ inner height); exports go stale silently (re-export in a second call after Insert/Move, fractional container position exports one row too tall, a module export ages when an imported library changes, `placeholder:true` renders blank, only a full tab reopen reads disk); and "is the file on disk what the app shows?" — compare both ways before building or hashing; the app has been seen not flushing MCP edits for a session and, two weeks later, writing within seconds — never assume which side is behind.
- **`design-leads` rule:** done is derived from artefacts (code→frame pointer, hash-pinned check, expiring exemption), paired with the canvas marker.

## 1.89.0 — 2026-09-18

### Added
- **`design-leads` rule — the design file is the source, code follows, and the bar for "matches" is a verdict, not a glance.** Harvested from a Flutter app that gated 39 screens this week and an Astro site that gates 30 pages mechanically, both of which arrived at the same shape independently: a fixed tie-break (drift is fixed frame-first, never by editing the design to match code), a not-drift list (sample data, states the frame does not depict, platform copy a single-OS frame cannot carry), one screen → self-review → **user OK** → next (the OK is what stops building ahead of the phase — one repo built ahead three times without it), never 100 with an open finding, and a done-marker on the canvas itself (✅ in the label + a node with the source path) because a status table in a doc drifts. Plus the design-editing discipline that kept the file wired: instance over loose copy, master before a repeated raw structure, a component's debut on a real screen is a test not a wiring step (no instance-only overrides), proposals as a sibling frame at true size, token edits read back by exact name. Non-universal; surfaces via the new `pencil` framework signal (`*.pen` at the repo root or under `.pencil/`, `bin/lib/detect-lib.sh`), so `/ai:recommend-rules` offers it exactly where a design file exists.
- **`design-to-code`: the project overlay is now a contract, the sweep ships as scripts, and the prove step carries the evidence of which check finds what.** New "project overlay" section names what only the project knows and a build must not have to ask for mid-unit: frame → route and master → component maps, a *state recipe* per screen (which account/record/time the frame shows and how to reach it — reaching the state is the cost of the live compare, not the screenshot), the undesigned states, copy per locale, interactions, sweep parameters. The `designer` subagent takes those as inputs and reports a missing one under "Noticed, not done" so the overlay gets fixed, not the next build. `pencil-sweep.md` carries the structural sweep and the promote sweep (LOOSE-COPY / RAW-REPEAT) as parametrised Pencil `execute` scripts, the PNG/`html-css` export idioms (no SVG target; `Generate`-SVG marks can render blank), and a ~15-line node variant for a plain-JSON `.pen` — as an audit, never a commit gate. Prove now weights its steps by measured yield (a 39-screen re-gate: sweep 0, full-scale render 0, live on two densities 22 drifts + 2 bycatch bugs → sweep always, render only after `.pen` edits, live never skipped), adds the web variant (look at two viewports; a snapshot diff goes structurally red across machines), and fixes the shape of a multi-screen prove: read-only sweep agents → `verifier` per claim before anyone edits (2 of 30 claims named the wrong field) → a fix batch that never commits → one committer. Batch table gains `sweep · live ×2 · drift found → fixed · in code (path)` and is shown in the chat.
- **`modern-web-guidance` catalog entry (`plugins.json`, category `web-platform`).** Chrome + Edge team's eval-graded implementation guides (143 in v0.0.189), retrieved on demand through a local semantic search — the "how to build it with the platform" counterpart to `ui-ux-pro-max` (what to choose) and `web-quality-skills` (measure afterwards), a slot the catalog did not have. `/ai:should-i-use` 2026-09-19, full eight-criteria pass in `VETTING.md`; two caveats carried into the entry: export `DISABLE_TELEMETRY=1` first (a detached watchdog posts search queries + guide ids to Google), and the skill's own "execute FIRST for all HTML/CSS" trigger is aggressive — the first repo to enable it measures the token cost. `design-to-code` build order and the `designer` subagent name it as the web platform-guidance source in slot 3; it answers "how", never "what".

### Changed
- **`semver` rule:** the commit that changes user-visible behavior writes its own `## [Unreleased]` line — the bump only dates the section, and the store text is that section shortened; artifacts with a build number tag version *and* build (`v1.6.2+61`), monotonic across versions.
- **`session-coordination` rule:** sessions sharing files work in their own `.agents/worktrees/<name>`; in a shared checkout non-leads hand their diff to the lead. Generated artifacts (goldens, exports) are regenerated once at the end of a batch by the committer, not per commit per session.
- **Counts:** rules 44 → 45 everywhere `count-primitives --check` looks; README / ONBOARDING catalog counts caught up with the JSON (24 MCP servers, 28 hook recipes, 23 plugins — they said 21 / 25 / 12). `standards/external/VETTING.md` crosses 1000 lines with this entry; it is an append-only audit ledger nothing loads whole (tests grep it), so it stays one file.

## 1.88.4 — 2026-09-18

### Fixed
- **`/ai:recommend-tools` sent the agent to `graphify . --wiki` — a flag graphify does not have.** (#175) On graphify 0.9.62 that runs a full semantic re-extraction (LLM tokens, minutes — the SaaS app paid $0.64 and got 20k nodes) and writes no wiki at all. The wiki is a subcommand: `graphify export wiki` renders `graphify-out/wiki/index.md` plus one article per node from the existing `graph.json` in seconds, no LLM. Phase 1 now probes `graphify --help` for `export wiki` before the tier is offered; Phase 3 step 5 states the cost split (`graphify <path>` = LLM run, `graphify update` = AST-only) and sends document corpora (`.docs/`, `raw/`, scraped Markdown) to `.graphifyignore` first — the SaaS app's 797 fresh CBR pages were what the LLM re-extracted. The unmeasured "faster than query for navigation" claim is gone; the catalog now says what the wiki is (one article per node, heading articles for documents) so the agent can judge. `companions.json` wiki tier, the graphify↔llm-wiki conflict warning and the llm-wiki README use the real command.

## 1.88.3 — 2026-09-18

### Fixed
- **`scrapling` companion named MCP tools that do not exist.** `companions.json` and `context/templates/companions/scrapling.md` told the agent to call `get` (the plain-HTTP tool is `make_request`) and counted 10 tools where the server ships 13 — the session-based `open_request_session`, `session_fetch` and `session_make_request` were missing, so the glue's "multi-page with a `session_id`" advice pointed at the wrong tool. Checked against the 0.4.15 docs (`ai/mcp-server.html`) and the bundled skill's `references/mcp-server.md`; the 2026-09-14 VETTING audit under-counted (the rework predates the audit, so a counting error, not drift) — correction recorded under that entry, verdict unchanged. Also notes that `--http` now requires `--auth-token` and binds 127.0.0.1.

- **`peer-sessions-hook` test failed when run from inside an ai-kit session.** `tests/bin/cases/peer-sessions-hook.sh` asserted that `ai-kit-claim set` without a session id is rejected, but never unset the `AI_KIT_SESSION_ID` the peer-sessions hook exports — so from any live session the parent's id leaked in and the call succeeded. Now runs that call under `env -u AI_KIT_SESSION_ID`.

### Added
- **`scrapling` glue: two one-line nudges for the library's other AI surfaces.** `SiteToMarkdownSpider` (≥ 0.4.15) for crawling a site into a Markdown corpus (llm-wiki / RAG raw material) instead of hand-rolling a crawler, and the official agent skill — install it in the repo that writes Scrapling code, not globally. Neither gets a catalog entry: the skill is 23 KB that only pays off where the library is used, and the spider is a library API, not a companion.

## 1.88.2 — 2026-09-17

### Fixed
- **Doctor: three bogus "`~/.claude/skills` — N entries but none link to …" warnings on plugin-served machines.** Since 1.88.1 the doctor detects the cwd as the project; mode-resolution rule 3 then read `setup_mode=brownfield`/`solo-both` as "project opted into globals — check them even if the machine opted out" and demanded symlink-install links the user had deliberately replaced with the plugin. With the plugin installed, `~/.config/ai-kit/no-globals` now wins regardless of the project's setup_mode; only a machine without the plugin still gets rule 3. Reported from the Laravel app.

## 1.88.1 — 2026-09-17

### Fixed
- **`ai-kit-upgrade.sh` no longer installs ai-kit skills, agents or commands into a project that has none.** `repair_links` treated "the directory exists" as "this project has ai-kit links", so a plugin-served repo (the Laravel app: three project-own skills, no links) got all 47 plugin skills symlinked into `.claude/skills/` and `.cursor/skills/` on upgrade — every `/ai:*` skill shadowed as a bare project skill (#116). Repair now requires at least one existing ai-kit link; otherwise it prints `No ai-kit <kind> links in … — nothing to repair (plugin serves them)`. Stale links into a GC'd cache dir are still repaired; `--link-all` dirs and `skip_skill_merge` unchanged.
- **`/ai:doctor` without a path skipped the whole Project section** and reported "all green" while hooks were unwired. With no argument the doctor now treats a cwd that holds `.git`, `.claude` or `.ai-kit-setup` as the project.
- **Doctor project-hooks check:** an opt-in hook (`context-drift`, recorded `skipped` by Tier-A setup) with no marker claim is `info`, not `warn`; auto-apply hooks still warn. A wired hook whose `.claude/hooks/` copy differs from the kit's source warns with the applier to re-run (copies do not update on `/plugin update`).
- **Doctor env check:** a `~/.config/ai-kit/root` that points at a removed plugin-cache dir (e.g. `…/ai/1.73.2`) is now a warning with the fix (`printf '%s\n' "$HOME/.config/ai-kit/plugin-current" > "$HOME/.config/ai-kit/root"`) instead of "fallback works".
- `/ai:doctor` command hints point at `/ai:upgrade`, `/ai:setup` and `apply-<name>-hook.sh` instead of symlink-era `~/.local/share/ai-kit` paths.

### Filed
- #170 `verify-setup` / `ai-kit-status` ignore `setup_mode=solo-global` and `dev_environment=false`; #171 `/ai:setup` emits 58 rule files + docs scaffold into a plugin-served repo (P1, grill first); #172 absolute `$HOME` symlinks and double skill listing when the plugin serves.

## 1.88.0 — 2026-09-17

### Added
- **Three skill-paired subagents** — `builder` (test-first implementer, spawned by `tdd` for ≥3-file changes and by `autonomous` per issue; the red-green-refactor loop is emitted from `tdd/SKILL.md`), `verifier` (adversarial claim-checker: `review` spawns one per blocker in parallel and demotes REFUTED findings; `autonomous` verifies "acceptance criteria met" before ship, `exit-gate verify-refuted`), `designer` (build worker for `design-to-code`; inherits tools so the Pencil MCP works when present). ADR-0013.
- **`design-to-code` skill** (#106) — stack-agnostic design → audit → build → prove against a `.pen` or other MCP-readable design source; Flutter two-render prove gate; project specifics stay in the project's own overlay skill.
- **`build-delegation-check` hook** — PreToolUse(Edit|Write|MultiEdit), fires once per session on the third distinct file edited inline and points at `builder`. Installed by `/ai:setup` Branch 2d; marker flag `--build-delegation-hook`.
- **Peer-session coordination** (ADR-0014) — plugin-shipped SessionStart hook `peer-sessions-check.sh` reads Claude Code's own `~/.claude/sessions` registry and, only when other sessions are live, injects a peers table plus the new `session-coordination` rule (one lead per repo, four messaging triggers, decision relay). `bin/ai-kit-claim.sh set|show|release|prune` keeps a machine-global claims registry under `~/.config/ai-kit/claims/`. `/ai:ship` notifies sessions whose claim depends on the deployed repo.
- **Doctor: project hooks wired** (#113) — expected hooks derive from `bin/apply-*-hook.sh`; missing → warn with the apply command; marker says wired but `settings.json`/`settings.local.json` disagree → warn naming the drift; marker says skipped → info.
- **Structure test: agent pairing rule** — every `workflow/agents/<x>/` must be named by ≥1 skill, every `subagent_type=<x>` must resolve, no `model:` pins. `count-primitives` now guards subagent counts.

### Changed
- `diagnose` folds the debugger rules: never fix a flake with a retry, no try/catch-as-fix, measure before and after, "the expectation was wrong" is a valid outcome.
- `autonomous` writes `cycle-*` lines from builder's `## Cycles` report and logs `verify-pass`.
- The four `apply-*-hook.sh` installers collapse onto `install_project_hook` in `bin/lib/settings-hooks.sh`.
- `docs-sync-nudge` test measures the script with bash's `time` builtin instead of two python startups (was flaky under load).
- ONBOARDING/glossary list primitive counts with an `ls`, not hand-maintained name lists.

### Fixed
- `docs/roadmap-archive.md` dead link to the autonomous spike.

## 1.87.0 — 2026-09-17

### Removed

- **Every gsd trace** (#169). gsd (`get-shit-done`, the predecessor tool) was fully purged from the machine on 2026-08-30, yet the "route to `/gsd-pause-work` when gsd is installed" guard kept surfacing as a visible step in `/ai:checkpoint` and `/ai:resume`, and the doctor printed a "Legacy gsd" section on every housekeeping run. Gone: the routing in `checkpoint`/`resume`/`transfer-briefing`, the "Legacy gsd detection" branch in `setup`, the doctor section, `ai-kit-migrate-gsd.sh` (bin + plugin mirror + its 30-assertion test case), the troubleshooting/install-for-agents/roadmap paragraphs, and the eval prompts + goldens that asserted the routing — 18 files, −792/+10. Deliberately kept: the `gsd-core` Ignore verdict in `plugins-excluded.json` and the provenance note in `hooks-patterns.json` (that ledger keeps gsd-core out of `/ai:should-i-use`), plus ADRs and this CHANGELOG as history.

### Fixed

- **CI `lint` job red since v1.85.0** — `bin/lib/sync-mirror.sh` and `bin/lib/settings-hooks.sh` (sourced, not executed, introduced by the mirror-script dedupe) had no shebang, so shellcheck failed them with SC2148 on every push. Added `# shellcheck shell=bash` as line 1 of both; no runtime change.

## 1.86.0 — 2026-09-15

### Added

- **New `/ai:recommend-tools` companion: `emilkowalski-skills`**, animation-specific taste (easing/duration/physicality/interruptibility) that no existing design companion covers — `ui-ux-pro-max`/`impeccable` are palette/anti-slop taxonomies, `skillui`/`inspo-mcp` extract tokens or reference real sites, none judge motion. Surfaced by `/ai:should-i-use https://github.com/emilkowalski/skills`. Two independently-gated tiers: **animation** (`animate`/`review-animations`/`improve-animations`/`find-animation-opportunities`/`animation-vocabulary`, gated on a frontend framework + real transition/`@keyframes`/framer-motion code) and **sonner** (`ask-sonner` alone, gated on the `sonner` dependency regardless of the animation signal). Track B checked six real projects: the legacy app (React 19 + `motion` dep, 155 files with animation usage, `sonner` present) and the portal app's three frontends (152 files, `sonner` in all three) fire both tiers; the marketing site, the content site are lighter but real; the SaaS app uses `vue-toastification`, not `sonner` — sonner tier correctly doesn't fire; the mobile app is Flutter/Dart, confirmed by import statements (not just `.swift` file count, which is inflated by vendored CocoaPods/Flutter-runner boilerplate) — `write-swift`/`animate-expo` correctly not wired anywhere. Deliberately narrow: the upstream repo's `emil-design-eng` (674 lines, duplicates `animate` + `review-animations`) and four other skills with no confirmed downstream signal are not wired — see the catalog entry's install notes.

### Fixed

- **Re-verified the `designlang` (Manavarya09/design-extract) Ignore** in `plugins-excluded.json` with concrete new evidence: its npm-published version is 3 months behind the GitHub/plugin-manifest-advertised release, so 5 of its 14 documented Claude Code plugin commands (`/dna`, `/fidelity`, `/site`, `/gallery`, `/studio`) 404 on a fresh install — confirmed by downloading and inspecting the actual published tarball, not assumed from the README. Otherwise cleaner than the incumbent `skillui` (real LICENSE, real MCP SDK, disclosed opt-in AI); reopens if npm catches up to the GitHub release.
- **Two test-suite issues found via a redundancy audit**: `bootstrap-emit.sh`'s exact rule-count assertion broke on every new rule addition (51→52, then 52→53 this session alone) for zero extra regression-catching value beyond the membership check already next to it — now checks existence instead. `single-dev-drift.sh` dropped a `doctor script exists` assertion duplicated verbatim in `doctor-workflow-solo-lint.sh`.

## 1.85.0 — 2026-09-15

### Added

- **New `/ai:recommend-tools` companion: `inspo-mcp`**, a design-reference MCP server over a curated archive of 832 production sites / 2,320 screens. Surfaced by `/ai:should-i-use https://inspomcp.dev/`: `ui-ux-pro-max`'s own catalog entry already named the gap — "pair with actual reference sites for concrete visual exemplars" — and nothing filled it generically (`skillui` only extracts tokens from a URL the user already names). Track B checked six real projects: the hub app had an active, confirmed need (`design-taste-frontend` skill names vibe words like "Linear-style"/"Awwwards-experimental" with no live lookup mechanism — filed as an app issue), while the content site, the marketing site, and the mobile app were Ignore (design-led via Pencil, or wrong category — the mobile app's native-app-screen gap is already covered by `#166`'s curated mobile sources). VETTING.md pass source-dove the monorepo rather than trusting the marketing page: OKLAB color search, embedding-based similarity with an honest fallback, and real SSRF hardening (private/loopback/link-local/CGNAT/cloud-metadata-range blocking with DNS-rebinding resolution) all confirmed in `apps/mcp/src/tools.ts` and `packages/shared/src/study.ts`. Clean pass on all eight criteria; sole caveat disclosed in the catalog entry is that it's vendor-hosted only (Vercel, no self-host path) — free/no-API-key today isn't a durability guarantee.

## 1.84.0 — 2026-09-15

### Added

- **New canonical rule `ui-states.mini.md`** (42 → 43 rules). Found via `/ai:should-i-use` on `elayadesign/ai-design-skills`: the candidate's fixed font/color/motion visual system was Ignored on both tracks (it would override an already-established brand on every real landing-page repo checked — the marketing site, the content site), but its "component states" section (loading/empty/error/hover/active/no-dead-links/current-nav-indication) named a genuine, stack-agnostic gap — zero coverage across `a11y.mini.md` (owns focus/live-regions only) and `design-tokens.mini.md` (token consistency, not interaction states). Landed as its own rule instead of adopting the whole skill. Verdict recorded in `standards/external/plugins-excluded.json`.

### Fixed

- **`public-surface.mini.md` now names `og:image` explicitly** in its hard rules. The generic "OG tags" phrasing let a real site ship title/description/url/locale/site_name while the image quietly stayed unset — found during a `/ai:should-i-use` pass on a pasted pre-launch checklist, audited against the marketing site and the content site.

## 1.83.0 — 2026-09-14

### Added

- **Two new `/ai:recommend-tools` companions: `skillui` and `scrapling`**, both owner-directed after the owner found they already run them locally (`skillui --url <site> --mode ultra`; `scrapling` behind a personal scraper wrapper that scraped SnelStart's B2B API docs for the hub app). `skillui` extracts a reference site's actual design tokens (colors, fonts, spacing, components) into DESIGN.md instead of eyeballing a screenshot; `scrapling` is the fetch/crawl layer underneath it — official MCP server with multi-page/session crawling, JS-rendering, and anti-bot bypass (Cloudflare Turnstile) for pages plain `WebFetch`/browser tools can't reach. `design-direction`'s research flow now escalates through both: named reference site → `skillui`; page unreachable → `scrapling` first, then `skillui` on what it fetched. VETTING.md audit found the two candidates in stark contrast — `skillui`'s README claims "no AI, no API keys, no cloud" while its shipped CLI hardcodes a live Google Fonts key and calls `googleapis.com` on every scan, and its upstream repo ships no LICENSE file (landed anyway, with both caveats disclosed inline in the catalog and every offer); `scrapling` passed all eight criteria clean — BSD-3 with a matching LICENSE file, every headline claim (adaptive element relocation, Turnstile solving, ad-domain blocklist count, `--ai-targeted` sanitization) spot-checked against source and confirmed real.

## 1.82.0 — 2026-09-12

### Fixed

- **`detect-tooling.sh` built its `--json` output via raw string interpolation, producing invalid JSON for any project script containing a double quote** (e.g. `"test": "vitest run --reporter=\"verbose\""`). The three consumers (`recommend-tools-lib.sh`, `recommend-lib.sh`, `audit-extension-loader.sh`) swallowed the resulting parse error silently, so a project with real signals got zero recommendations/extensions with exit 0 and no trace. Scalars are now escaped through a `_json_str()` helper (matching the existing `_json_array()` convention); each consumer now prints one stderr line when a parse genuinely fails, instead of pretending the project has no signals.
- **`count-primitives.sh --check` was red on master** — docs said 41 rules, reality was 42 (a rule landed without updating the count), and the same drift broke an `emit-rules --list` test (51 vs actual 52). `release.sh` never ran the check, so nothing caught it; it now gates every release.

### Changed

- **Deduped the 3 project-scoped hook installers** (`apply-phase-check-hook.sh`, `apply-context-drift-hook.sh`, `apply-search-delegation-hook.sh`) into a shared `bin/lib/settings-hooks.sh::wire_hook()`. They had diverged: all three silently reset a malformed `settings.json` to `{}`, contradicting their own "non-destructive" header comment — they now refuse and exit 1, matching the safer behavior `install-rename-hook.sh` already had.
- **Deduped the 4 identical plugin directory-mirror scripts** (`sync-plugin-{bin,standards,context,orchestration}.sh`) into a shared `bin/lib/sync-mirror.sh::sync_mirror()`. Script names, CLIs, and output are unchanged — only the duplicated rsync/diff body moved.

## 1.81.1 — 2026-09-12

### Changed

- **`/ai:should-i-use` closes four gaps found by grilling its own git history.** Five verdicts it had to self-correct — BuilderIO/skills miscounted, hyperframes scope, a Track B cwd-collapse already patched, and two full reversals (diagram-design, ponytail) — exposed four still-open gaps. A candidate that bundles multiple items must now be enumerated against a literal directory listing, not read narratively from a README — the BuilderIO/skills count was wrong by one item nobody's prose mentioned. One-off vs person scope now carries an explicit test (would you reach for this again next week, in an unrelated repo) instead of defaulting to one-off because today's invocation looks like a single task. "No signal" now distinguishes a real project gap from a detection method — an existing scorer, a grep — that doesn't recognise the pattern yet, the exact confusion behind diagram-design's same-session Ignore-then-Wire reversal. And "test the claim, don't just argue about it" now explicitly covers claims about this project's own mechanisms, not only the candidate's — ponytail's Ignore rested a month on an untested "already covered by an always-on rule" claim that turned out false. Two new eval fixtures (`capability-vs-project-signal`, `unverified-redundancy-claim`) lock in the diagram-design and ponytail failure shapes.

## 1.81.0 — 2026-09-12

### Added

- **`/ai:should-i-use` requires testing checkable claims, not just arguing them.** A candidate's Decision must run the cheapest real test before writing Ignore/Wire when the claim is checkable (a default flag's behaviour, whether two hooks coexist, a licence clause's scope, a benchmark). If the test is genuinely blocked, the objection is tagged **Untested** (with why) instead of presented as a settled finding. A re-ask of an already-recorded candidate must advance what was left Untested, not restate the old verdict verbatim.

## 1.80.1 — 2026-09-11

### Fixed

- **Plugin's `workflow/hooks/hooks.json` shipped a top-level `_comment` key** — Claude Code's hooks loader rejects unknown top-level keys, logging `ai: hooks.json: unknown key "_comment" ignored` on every session start for any project with the ai-kit plugin installed. Removed; its content (why `session-rules-inject.sh` ships unregistered, issue #148 blocker) moved into that script's own header comment.

## 1.80.0 — 2026-09-10

### Added

- **`/ai:setup` Branch 0 replaces the 4-way `solo-both`/`solo-global`/`project-only`/`brownfield` menu with an auto-detected fact + one conditional question** (ADR-0012, supersedes ADR-0001). The old enum conflated three independent things: whether a global channel already serves ai-kit skills (a *machine fact*, not a choice — the plugin, the legacy symlink-install, or neither), whether a project also wants its skills merged in anyway (the one real per-project decision), and brownfield's six Tier-B defaults (lifecycle, Sandcastle, automation-recommender, architecture, agent-stack.md — unrelated to skill-linking, and safe under every mode since `link_preserving_custom` shipped in v1.78.3). New behavior: `global_channel_available` is auto-detected via `bin/lib/ai-kit-root.sh`, no question asked; the one merge question is asked only when that fact is true, defaulting toward "skip merge" when the channel found covers every host (the symlink-install) and toward "merge anyway" when it's the plugin only (which never covers Cursor — running under Cursor ignores the plugin half of the fact entirely). `setup_mode`/`agent_stack` keep working as derived, dual-written legacy values; no enum removal yet — that's its own later ADR once every consumer has migrated.
- **`branches.global_channel_available` and `branches.project_skills_merged`** in `.ai-kit-setup`, dual-written alongside the existing `setup_mode`. `write-setup-marker.sh` always auto-computes `global_channel_available` (no flag — it's a fact, not a choice) and accepts `--project-skills-merged=true|false`. `verify-setup.sh` and `ai-kit-doctor.sh` prefer the new fields when present, falling back to deriving from `setup_mode` for every marker written before this release — verified zero behavior change against two real installs (the portal app, the hub app) before shipping.
- **`/ai:setup` scans git history for secrets before finishing** (#124). New Branch 2g runs `bin/ai-kit-secrets-scan.sh` (#121) exactly once per project. Clean or low-signal-only scans continue without a prompt; a missing `gitleaks` binary or a non-git target records that and continues; a high-signal finding prints the scanner's own redacted report and offers to file a GitHub issue with it before continuing — never a hard stop.

### Fixed

- **`ai-kit-doctor.sh`'s plugin-coexistence check read a marketplace path that has never existed since the v3.0 rename** (`ai-kit` → `ai@yusufkaracaburun`) moved the marketplace directory to be keyed by marketplace name, not plugin name. Likely silently broken for months. Switched to the plugin cache path, which only exists once the plugin is actually installed.
- **`ai-kit-doctor.sh`'s `.claude/skills`/`.agents/skills`-absent-is-healthy check tested whether *this invocation's own* `$AIKIT` happened to resolve via a plugin-cache path, not whether the plugin is actually installed on the machine** — so running doctor from a dev clone (with the plugin separately installed and active, as in every ai-kit dev session) always warned incorrectly. Now uses the real, `$HOME`-scoped `global_channel_available` fact. Caught in the same pass: the existing test for this had been silently passing against the *real* ambient `$HOME` of whichever machine ran the suite rather than actually isolating the no-plugin case — rewritten to mock `$HOME` in both directions.
- **`merge_skills`/`merge_agents`/`merge_commands` no longer clobber a custom entry that shares an ai-kit entry's name.** `ln -sfn` ran unconditionally for every ai-kit skill/agent/command, so a project's own entry with the same name got silently corrupted on `/ai:upgrade` or `/ai:setup --merge-skills`. `link_preserving_custom` now only relinks an entry that resolves *outside* the project tree, leaving anything resolving inside the project untouched — a stale pre-plugin-current link into a since-GC'd version still gets repaired.
- **`/ai:review` and the `reviewer` subagent flag a file crossing 1000 lines in a diff** as a blocker unless justified — a diff-time mechanical trigger distinct from `/ai:audit-architecture`'s periodic, percentile-relative "god module" check.

### Changed

- **`skip_skill_merge` opt-out, sticky per project.** `ai-kit-upgrade.sh /path --skip-skill-merge=true` persists a flag so a project whose ai-kit skills are already served by the plugin at user scope stops having all ~43 of them re-merged into its own skills dirs on every upgrade. Not retroactive — an upgrade run before the flag was set still merged once.
- **`checkpoint`'s `--to tmp` branch moved to a sibling `transfer-briefing.md`** (466 → 367 lines), loaded only when that flag actually fires.

## 1.79.0 — 2026-09-10

### Added

- **`/ai:setup` scans git history for secrets before finishing** (#124). New Branch 2g runs `bin/ai-kit-secrets-scan.sh` (#121) exactly once per project. A clean or low-signal-only scan (both exit 0) continues without a prompt; a missing `gitleaks` binary or a non-git target records that and continues; a high-signal finding (exit 1) prints the scanner's own redacted report (paths, lines, rule ids, entropy — never a value) and offers to file a GitHub issue with it before continuing. Never a hard stop: ai-kit cannot rotate a vendor key or rewrite history from inside `/ai:setup`, so blocking the run on work that provably cannot happen there would just make the repos with real findings the only ones unable to onboard. State lands in `branches.secrets_scan` (`clean` / `findings-acknowledged` / `findings-issue-filed` / `skipped-no-binary` / `skipped-not-git` / `error`), written via a new `write-setup-marker.sh --secrets-scan=` flag and checked by a new `verify-setup.sh` assertion — a pre-#124 project fails that check once with a message pointing straight at the fix (`run /ai:setup once to backfill`).

### Fixed

- **`merge_skills`/`merge_agents`/`merge_commands` no longer clobber a custom entry that shares an ai-kit entry's name.** `ln -sfn` ran unconditionally for every ai-kit skill/agent/command, so a project's own entry with the same name got silently corrupted on `/ai:upgrade` or `/ai:setup --merge-skills`: a real custom directory got a stray symlink nested *inside* it instead of being left alone, and a custom cross-link (e.g. `.claude/skills/x -> ../../.agents/skills/x`) got overwritten outright. `link_preserving_custom` now only relinks an entry that resolves *outside* the project tree — a stale pre-plugin-current link into a since-GC'd version still gets repaired (#114 behavior intact), but anything resolving inside the project is left untouched.
- **`/ai:review` and the `reviewer` subagent flag a file crossing 1000 lines in a diff** as a blocker unless justified — a diff-time mechanical trigger distinct from `/ai:audit-architecture`'s periodic, percentile-relative "god module" check. Idea credited to cursor-team-kit's `thermo-nuclear-code-quality-review` skill (should-i-use verdict: Ignore the whole persona — content mostly overlaps ponytail/audit-architecture already installed — narrow spike on this one nugget only).

### Changed

- **`skip_skill_merge` opt-out, sticky per project.** `ai-kit-upgrade.sh /path --skip-skill-merge=true` persists a flag in `.ai-kit-setup` so a project whose ai-kit skills are already served by the plugin at user scope stops having all ~43 of them re-merged into its own skills dirs on every upgrade — only its hand-added custom skills stay there. `=false` undoes it. Not retroactive: an upgrade run before the flag was set still merged once; the flag only stops future runs.
- **`checkpoint`'s `--to tmp` branch moved to a sibling `transfer-briefing.md`** (466 → 367 lines) — loaded only when that flag actually fires, per the kit's own "push conditional depth to sibling files" rule.

## 1.78.3 — 2026-09-09

### Fixed

- **`merge_skills`/`merge_agents`/`merge_commands` no longer clobber a custom entry that shares an ai-kit entry's name.** `ln -sfn` ran unconditionally for every ai-kit skill/agent/command, so a project's own entry with the same name got silently corrupted on `/ai:upgrade` or `/ai:setup --merge-skills`: a real custom directory got a stray symlink nested *inside* it instead of being left alone, and a custom cross-link (e.g. `.claude/skills/x -> ../../.agents/skills/x`) got overwritten outright. `link_preserving_custom` now only relinks an entry that resolves *outside* the project tree — a stale pre-plugin-current link into a since-GC'd version still gets repaired (#114 behavior intact), but anything resolving inside the project is left untouched.

### Added

- **`skip_skill_merge` opt-out, sticky per project.** `ai-kit-upgrade.sh /path --skip-skill-merge=true` persists a flag in `.ai-kit-setup` so a project whose ai-kit skills are already served by the plugin at user scope stops having all ~43 of them re-merged into its own `.claude/skills`/`.agents/skills`/`.cursor/skills` on every upgrade — only its hand-added custom skills stay there. `=false` undoes it; `--link-all` projects are unaffected.

## 1.78.2 — 2026-09-09

### Fixed

- **Printed recipes survive an interactive `mv -i` / `rm -i` shell** (#129).
  Scripts in `bin/` run under bash, where a user's shell aliases do not apply, so
  the `mv`/`rm` calls inside them were never the problem. A recipe those scripts
  *print* for a human to paste is the opposite case: it lands in an interactive
  shell, where macOS setups commonly alias `mv`/`rm`/`cp` to the `-i` variants —
  which prompt, decline, and still exit 0, so an `&&` chain reports success while
  nothing happened. That is how v1.53.1 reached a pushed tag with the marketplace
  catalog still resolving v1.53.0. `release.sh` now prints `mv -f` and `dedupe`
  prints `rm -f`, and a new test sweeps every printed recipe in `bin/` so a future
  script cannot reintroduce the assumption.

## 1.78.1 — 2026-09-09

### Fixed

- **`apply-ponytail.sh` no longer requires the `claude` CLI to change mode**
  (#162). The install branch checked for the CLI before doing anything, including
  runs with nothing left to install — so on a machine that already has ponytail,
  `--mode ultra` failed with an error about installing the plugin, though it only
  writes ponytail's own config. The check now runs only when the marketplace add
  or the install actually has work to do, and a malformed ponytail config is
  refused up front rather than after `claude plugin install` has already changed
  the machine.

  This is also why ai-kit's own `test` workflow had been red on every master
  commit since 2026-09-04, across the v1.76.0, v1.77.0 and v1.78.0 tags: CI has
  no `claude` on PATH, so two asserts never reached the code they were testing.
  The case now carries a `ponytail_no_cli` helper that runs with a PATH lacking
  the CLI, so the guarantee is asserted rather than left depending on whether the
  machine running the suite happens to have it.

## 1.78.0 — 2026-09-09

### Added

- **Epic branch model** (#160). The kit installed an `epic/*` label namespace but
  had no epic *branch* model: `git-hygiene` knew only `feat/`/`fix/`/`chore/` and
  "open against the project's main branch", and `to-issues` delegated there without
  ever asking what the PR base should be. Slices that must be reviewed as a whole
  before anything reaches main had nowhere to go. `git-hygiene.mini.md` gains an
  Epic branches section — `epic/<name>` integration branch, slice PRs targeting it,
  one PR to main at the end — including the rule that a slice must never be merged
  into the epic branch locally, because GitHub then refuses to *open* the PR at all
  (`422 There are no new commits between base branch and head branch`) and a PR
  that was never opened has no base to edit later — the slice lands with no merge
  record. `branch-cleanup-after-merge.mini.md` exempts `epic/*` from
  delete-on-merge. `to-issues` now asks which model applies before publishing and
  writes the base into every issue.
- **`test-ci` hygiene section** (#161). The DoD template asks for evidence of a
  test run and `dor-dod-enforcement.yml` enforces that the box is ticked; nothing
  verified the run happened. Since the kit is aimed at AFK agents that tick their
  own DoD, that is the wrong half to be missing. `bin/ai-kit-test-ci.sh` warns when
  a project declares a test runner and no workflow invokes it. It grades wiring
  only — no test-workflow template ships, because a suite needing database services
  or a provisioned tenant is not something the kit can guess. Manifests are found
  across tracked files so monorepo subdirs are graded, and matching is built against
  false OKs across three review rounds: invocations rather than mentions, commands
  segmented on `;&|` so `composer install && php artisan test` is seen, and every
  declared runner must be covered rather than the first match vouching for all.

## 1.77.0 — 2026-09-08

- feat(hooks): add phase-check hook, name the ai-kit phase before building

## 1.76.0 — 2026-09-06

### Added

- `safe-file-rewrite` rule (universal, always-on, weight high) — never
  redirect into a file you are reading. A pipeline exits with its last
  command's status, so an upstream failure stays invisible while the
  redirect truncates the target; a brace group hides it even under
  `set -e`. Also covers `--` before user-shaped patterns, after a
  leading-dash pattern was parsed as an option by ugrep.

### Changed

- `standards/external/plugins-excluded.json`: recorded the
  `antv-infographic-skills` (antvis/Infographic) verdict — Ignore for the
  kit and for all five downstream apps, with the per-repo evidence.

## 1.75.0 — 2026-09-05

### Added

- `content-honesty.mini.md` — universal, always-on, weight high. Nothing in `standards/rules` governed the *truthfulness* of generated content: `impeccable` detects visual slop, `writing-style.mini.md` governs tone, neither stops an agent inventing a testimonial, a compliance badge ("SOC 2 compliant"), a statistic, or a footer column of links to pages that do not exist. Six hard rules (no invented claims / people / numbers, no ghost links, placeholders written as placeholders, empty section beats a fabricated one) plus a scope section covering seed data on staging URLs, README benchmark tables, PR descriptions claiming tests that were not run, and error copy inventing a cause the code cannot know.
- `responsive-layout.mini.md` — frontend frameworks plus Laravel/Rails/Django, always-on, weight medium. ai-kit's entire mobile surface was five lines in `tailwind.mini.md` (mobile-first plus state-variant order), which does not apply outside Tailwind. Covers breakpoints derived from content rather than a device list, mobile sizing scales, grid collapse, horizontal overflow (the failure that is invisible in a desktop preview), and fixed chrome reserving its own height with safe-area insets. Tap targets and hover alternatives stay in `a11y.mini.md` where WCAG backs them; this rule cross-references rather than duplicating. The `100dvh` and `min-width: 0` mechanisms are ai-kit's own additions — they are the usual real causes of the symptoms the source only described.

### Fixed

- `a11y.mini.md` declared "WCAG 2.2 AA" in its frontmatter and heading but carried only 2.1 criteria — every criterion WCAG 2.2 actually added at A/AA was missing: 2.4.11 Focus Not Obscured, 2.5.7 Dragging Movements, 2.5.8 Target Size (24×24), 3.2.6 Consistent Help, 3.3.7 Redundant Entry, 3.3.8 Accessible Authentication. The rule runs always-on in every downstream frontend project, so the promise was broken everywhere it loaded. Adds the six, a hover-only affordance clause, and a note that a green `axe-core` run does not prove 2.2 AA — most of the additions are manual checks.

### Changed

- `standards/external/plugins-excluded.json` corrects the `anti-slop` entry (miqdadbadjuber/anti-slop, re-reviewed at `main@44be6877`). The original verdict claimed "no net-new gap surfaces anywhere"; that was wrong and had been restated once without verification. Two real gaps existed and are now closed by `content-honesty.mini.md` and `responsive-layout.mini.md`, both crediting the source in Provenance. The verdict on installing the pack is unchanged: Ignore — four overlaps (`impeccable`, `ui-ux-pro-max`, `writing-style.mini.md` + `/ai:copywriter`, `a11y.mini.md`) against 47KB of always-on prompt rules.
- `standards/external/plugins-excluded.json` records the `refactoring-ui-plugin` verdict (gnurio, `main@00781eab`, 361★): Ignore on licence, before any quality assessment. Its `LICENSE` reads "All rights reserved … not licensed for reuse, redistribution, or modification" — installing it as a plugin is the redistribution it forbids — while all three plugin manifests declare `"license": "MIT"` and set `"author"` to `refactoringui.com`, a site `README.md` itself says the repo is not affiliated with or endorsed by. Redundant with `ui-ux-pro-max` and `frontend-design` regardless; created and last pushed on the same day, 2026-04-26.

## 1.74.1 — 2026-09-04

### Fixed

- `audit-vue-helpers.sh detect_api` counted only `export default {` as Options API, missing `export default defineComponent({…})` — the dominant Options form in TypeScript Vue codebases. Validated against a real 736-SFC Vue 3 app: 684 SFCs use the `defineComponent` wrapper, so the detector saw 6 Options vs 46 `<script setup>` and reported the codebase backwards. Now counts `defineComponent(` as Options unless the component declares its own `setup()`, with a regression assertion per shape.
- `V2` (Options-API SFC in a mixed codebase) told the auditor to flag "the minority when the split is > 80/20". On the same real app that inverts the finding onto the 46 modern `<script setup>` files instead of the 684 Options ones. The rule now always names the Options side and its count regardless of majority, as one aggregate finding rather than one row per file.

## 1.74.0 — 2026-09-04

### Added

- `audit-architecture-vue` — Vue 3 audit extension (8 heuristics, `V1`-`V8`): `watch`-as-`computed` (dim 1), Options/Composition paradigm split (dim 1), `mixins:` over composables (dim 2), SFC props-bloat and untyped `provide`/`inject` (dim 6), cross-feature reach-through import (dim 7, 🔴), async `<script setup>` with no `<Suspense>` ancestor (dim 8), runtime-object `defineProps`/`defineEmits` in a TS SFC (dim 9). Ships the full extension quad — `standards/rules/code-audit-vue.mini.md`, `bin/audit-vue-helpers.sh` (ESLint + `vue-tsc` gates, `detect_api` split detection), `tests/fixtures/audit-vue/`, and a `vue` row in the table-driven `audit-extensions` test. Vue 3 only; Vue 2 (EOL 2023-12-31) gets a migration finding from the core walk, not a structural audit. Closes a dangling promise: `code-audit-typescript.mini.md` already told readers it "fires alongside React/Vue/Next.js extensions" and cedes `defineProps<T>()` to a Vue extension that did not exist, while `detect-lib.sh` has detected `vue` all along.
- `code-audit-react.mini.md` gains `R9` — cross-feature reach-through import (dim 7, 🔴). Dimension 7 carried exactly one React heuristic (the RSC boundary leak); import direction between feature roots was uncovered. Both `R9` and `V6` name `import/no-restricted-paths` as the mechanical fix — already available via `eslint-plugin-import`, no new dependency.

### Changed

- `standards/external/plugins-excluded.json` records the Feature-Sliced Design verdict (fsd.how + steiger + eslint-config, all MIT, provenance SHAs pinned): Ignore as a methodology — a 7-layer folder taxonomy fights the routers ai-kit's stacks use (Next App Router owns `app/`, Astro owns `src/pages/`), and Steiger presupposes adoption. The portable kernel — unidirectional layer imports, no sibling-slice imports — landed instead as `R9`/`V6` audit heuristics, credited to fsd.how.

## 1.73.4 — 2026-09-04

### Fixed

- `/ai:upgrade` re-stamped `.ai-kit-setup`'s version but never touched a single symlink, so a project bootstrapped before the plugin-current indirection (v1.73.3) stayed pinned to the old version's cache path until the next GC bricked it. `ai-kit-upgrade.sh` now repairs every skill/agent/command link kind the project actually has, via the same merge/link logic `bootstrap-project.sh` uses (extracted to `bin/lib/link-primitives.sh` so both share one implementation) — link-all mode gets its symlink repointed, merge mode gets each entry relinked, custom entries and `--no-*` projects are untouched.
- `verify-setup.sh --strict` checked link presence only, so a project with every skill link pinned straight into a version-numbered plugin cache path (resolving fine today, dead on the next GC) reported clean. `--strict` now counts and flags any such link. (#114)

## 1.73.3 — 2026-09-04

### Fixed

- `bootstrap-project.sh` symlinked project skills/agents/commands straight into the version-pinned plugin cache path (`~/.claude/plugins/cache/.../ai/1.43.1`), so every `/plugin update` GC'd the old version and bricked every project's links at once (the umbrella repo: 114 dead links, the portal app: 87). `resolve_ai_kit_root` now refreshes a stable `~/.config/ai-kit/plugin-current` symlink on every plugin-mode resolution; `bootstrap-project.sh` links through it instead, so the next ai-kit invocation after an update repoints one symlink and heals every project with no bootstrap re-run. `doctor` also stops nagging "run bootstrap-project.sh" for absent `.claude/skills`/`.agents/skills` once the plugin is installed — pure duplication once the plugin serves `/ai:*`. `.cursor/skills` is unaffected (no plugin channel for Cursor). Partial fix for #114 — Cursor-channel default and the upgrade-script/verify-setup drift findings from the issue thread remain open. (#114)

## 1.73.2 — 2026-09-04

### Fixed

- `audit-ecosystem` no longer flags per-project plugin enablement as a `REBIND` duplicate. Enabling the same plugin in N distinct projects always produced N false-positive rows, and `--converge` turned each into a blanket `--scope user` relocation — actively harmful, since it would load stack-specific plugins into every project regardless of stack. `dup_reason` now only fires on genuine collisions (multi-marketplace, or a real scope=local/scope=project/scope=user overlap for the same project path), and the converge recipe names the specific losing record instead of relocating a working install. Verified against live host state: 20 divergent findings dropped to 5, all genuine. (#141)

## 1.73.1 — 2026-09-04

### Fixed

- `write-setup-marker.sh` hardcoded `$AIKIT/VERSION`, which doesn't exist in the plugin-cache packaging layout (version lives only in `.claude-plugin/plugin.json`) — every `/ai:setup` re-run on a plugin install errored and silently no-opped, leaving `.ai-kit-setup` pinned to the old version. Now reads via `resolve_ai_kit_version`, the same resolver doctor/status already use. (#156)
- `docs-sync` default excludes were Node/JS-centric with no Flutter/iOS/Android awareness, causing 151 false positives on a real Flutter app (vendored/generated build dirs flagged as orphaned/broken content). Now gates `.dart_tool`, `Pods`, `.gradle`, `ephemeral`, `Runner.xcodeproj`/`.xcworkspace`, `android/.kotlin` on `pubspec.yaml` presence, the same signal `detect-lib.sh` uses for Flutter stack detection. (#157)

## 1.73.0 — 2026-09-03

### Changed

- `should-i-use`: recorded verdict for `app-store-screenshots` (ParthJadhav) — Ignore for ai-kit's own catalog (marketing-asset production, one-off scope), Ignore for the portal app, the hub app, the marketing site (no store presence), confirmed Wire (one-off) for the mobile app.
- `should-i-use`: confirmed a real-world hit for the already-Ignored `claude-bughunter` entry — plugin was enabled in the hub app and a same-day security fix matches its vuln categories (stale-.gitignore secret exposure + weak credential validation).

## 1.72.0 — 2026-09-02

### Added

- **Flutter/Dart stack detection.** `detect-tooling.sh`/`detect-lib.sh`
  previously had zero `pubspec.yaml` awareness — `package_manager`,
  `frameworks`, and `dependencies` all came back empty on a real Flutter app.
  Now detects `pubspec.yaml` → `flutter`/`dart` package manager
  (`flutter pub get` vs `dart pub get`, distinguished by the `sdk: flutter`
  dependency), `flutter` in the frameworks list, and pub dependency names
  (state-mgmt packages like `provider`/`riverpod`/`bloc` included) — so
  `/ai:setup`'s `dev-environment.md` write path and `/ai:recommend-rules`
  are no longer blind on mobile repos.
- **`flutter-conventions.mini.md`** — stack-conventions rule (same tier as
  `laravel-conventions.mini.md`): const constructors, `ListView.builder`
  over unbounded children, dispose discipline
  (Animation/TextEditing/StreamSubscription), async `BuildContext`/`mounted`
  safety, `setState` scope. Explicitly detect-and-match the repo's existing
  state-management stack rather than prescribing one — real repos vary
  (Provider+`get_it`, Riverpod, BLoC), and `audit-architecture-react`
  already sets this precedent for JS frameworks.
- **`flutter-analyze-stop-gate`** hook pattern in `hooks-patterns.json` —
  Stop-event `flutter analyze` gate, same shape as `test-suite-stop-gate`
  (stop_hook_active guard, clean-tree skip, no-op if the SDK isn't on PATH).
- **`dart-flutter` plugin** in `plugins.json` — official Flutter-team
  Claude Code plugin (BSD-3-Clause): bundles the Dart MCP server (analyzer
  diagnostics, symbol resolution, test runner) with 10 Flutter skills.
  Closed a real catalog gap: `mcp-servers.json`/`plugins.json` had zero
  Dart/Flutter coverage despite `ui-ux-pro-max` already listing Flutter as a
  supported pattern framework.
- **`getdesign.md`** added to `design-direction`'s `RESEARCH.md` alongside
  Refero — verified live catalog of real-site `DESIGN.md` analyses.

Surfaced by a full-tier `/ai:setup` run against a real Flutter repo
(the mobile app), which hand-rolled the Dart MCP wiring and a
project-local rule/hook manually because ai-kit had nothing to offer —
folded that experience back into the kit instead of leaving two sessions to
reinvent it separately.

### Recorded

- **`front-end-checklist`** (thedaviddias) — Ignore. Rebranded SaaS product
  (frontendchecklist.io), no LICENSE file, and the gap it claims is already
  closed by `web-quality-skills` (measurement-first, MIT) plus
  `a11y.mini.md` and the existing `claude-seo` Ignore precedent.

## 1.71.0 — 2026-09-01

### Added

- **`design-direction` skill** — researches audience, market, evidence, and
  current design references before styling; creates comparable visual
  directions; audits existing designs; and applies a selected refresh only
  after explicit approval. Includes Refero Styles, Mobbin, SiteInspire,
  Land-book, Awwwards, and other optional inspiration sources behind an
  evidence-first source hierarchy, plus two eval scenarios. Cross-links
  `prototype` (throwaway UI code vs. this skill's evidence-first document),
  checks `ui-ux-pro-max`/`lazyweb` before manual gallery browsing, and covers
  motion (micro-interactions, scroll reveals), background pattern/texture,
  and illustration-style choice.

## 1.70.0 — 2026-08-29

### Added

- **`impeccable` as a new `design` companion in `plugins.json`.** Surfaced via
  `/ai:should-i-use` on a Medium roundup. Verified against `ui-ux-pro-max`
  (already in the same category): Apache-2.0, 63.7k★, active same-week
  release tags across skill/cli/extension tracks, a real CLI anti-pattern
  detection engine (`cli/engine/detect-antipatterns.mjs`) backed by its own
  test tiers and benchmark suite — not a prompt-only bundle — plus clean
  `NOTICE.md` attribution for its one derived asset. Kept alongside
  `ui-ux-pro-max` rather than replacing it: different mechanism (deterministic
  lint-style detection vs. domain-queryable rule lookup). Provenance pinned
  @ `b0594c72d18006b5865c70eb3a97e8b04064e600`.

### Excluded

- **`notebooklm-py`** added to `plugins-excluded.json`. Unofficial Google
  NotebookLM/Gemini Notebook API that drives Playwright browser automation
  against a personal Google account and undocumented internal endpoints — its
  own README self-scopes to "prototypes, research, and personal projects."
  Project catalog's research category is already covered by `llm-wiki`,
  `firecrawl`, and `exa`, none of which carry that credential/session-storage
  surface.

## 1.69.0 — 2026-08-29

### Added

- **`/ai:should-i-use` now runs two tracks, not one.** Track B (renamed from
  the original single check) asks whether the current project — or you,
  personally — has the problem, unchanged. New **Track A** asks, for any
  tooling-shaped candidate (a skill, plugin, MCP server, hook recipe, rule
  pack, or companion tool — never a business-logic dependency), whether
  ai-kit's *own* catalog (`standards/external/companions.json`, `plugins.json`,
  `mcp-servers.json`, `hooks-patterns.json`, `subagents.json`, reachable via
  `$AI_KIT_ROOT` from any project) has a gap in that category — regardless of
  whether the repo you're evaluating from personally needs the candidate.

  Surfaced by a retro on assessing Refero Styles this session: that candidate
  was correctly Ignored (paid, no free tier), but the assessment only found a
  real gap in ai-kit's own design-companion catalog (`ui-ux-pro-max`, shipped
  in v1.68.0) after explicit user correction — the skill had no step forcing
  that check up front. The two tracks can disagree (a candidate can fail on
  its own merits and still expose a real catalog gap), and when Track A
  applies from outside ai-kit's repo, it now defaults to queuing via the same
  `/ai:followup --label catalog-candidate` path `recommend-tools` already
  uses, rather than inventing a direct cross-repo edit.

## 1.68.0 — 2026-08-29

### Added

- **`ui-ux-pro-max` as a new `design` companion category** in `/ai:recommend-tools`.
  Surfaced while assessing [Refero Styles](https://styles.refero.design/) via
  `/ai:should-i-use` — that candidate was Ignored (paid MCP, no free tier), but
  the assessment found companions.json had zero design-tooling entries, so a
  fresh project never got pointed at design references at setup time even
  though `ui-ux-pro-max` was already a single-source `plugins.json`
  recommendation for the same signal. Promoted it to a full companion (project
  AGENTS.md pointer + Phase 3 wiring), gated on a project-signal check
  (Tailwind config, a components directory, or a frontend framework dependency
  in `package.json`) so it is never offered to backend/CLI repos. Install is
  user-scope via the official `claude plugin` CLI, same trust posture as
  caveman/ponytail — never auto-installed.
- **`standards/external/VETTING.md` audit row for `ui-ux-pro-max`** — full
  eight-criteria pass, including a manual triage of a `skillspector --no-llm`
  scan (177 raw findings, confirmed noise against the ponytail/web-quality-skills
  precedent, two low-risk real findings recorded for a future re-check).

## 1.67.2 — 2026-08-28

### Fixed

- **The hygiene score recipe printed a command that could not show you the
  problem.** Adjacent to [#151](https://github.com/yusufkaracaburun/ai-kit/issues/151),
  found while verifying that fix. The recipe read `re-run <script> standalone`,
  but seven of the eight sections are invoked with the project path and only
  `audit-setup-symmetry` is not. So the printed command was not the one that
  produced the warning — `ai-kit-doctor.sh` without a path argument exits 0 and
  reports nothing, which is exactly the position someone is in when they are
  trying to see what cost them five points.

  Same defect class as #151, one layer up: advice that cannot be followed. The
  recipe now prints the full command including the quoted path, so copying the
  line reproduces hygiene's own result. Verified by pasting it — exit 1 with
  five warnings visible, matching what hygiene reported, where the bare form
  exited 0. Guarded in the hygiene integration test, which already exercised
  the recipe for a warning section.

- **Two issue-template labels did not exist in the repo.** `feedback.yml`
  declares `feedback:user` and `skill-suggestion.yml` declares `skill`; neither
  was present, so `gh issue create` failed on the label and the issue landed
  unlabelled, out of reach of `/ai:triage`. Both created, `feedback:user`
  following the existing `primitive:*` colon convention.

## 1.67.1 — 2026-08-28

### Fixed

- **The single-committer warning pointed at a file the check never opened**
  ([#151](https://github.com/yusufkaracaburun/ai-kit/issues/151)). It told you
  to document reviewer cadence in `CLAUDE.md`, and `grep -n CLAUDE
  bin/ai-kit-doctor.sh` returned three hits — two `GLOBAL_CLAUDE`, and the
  warning string itself. The file was never read, so the advice was
  unfollowable: on a solo repo the check cleared only when a second committer
  email appeared in the last 30 days, which no amount of documentation
  produces.

  `/ai:hygiene` inherited it. Each warning-exit section deducts 5 and prints
  `+5 resolve warning in <name>`, so every solo repo with 5 or more commits in
  30 days sat permanently at 95/100 while the report presented 100 as
  reachable. That is the part that wasted time — the recipe read as actionable.

  One committer is a fact about the repo, not something documentation can
  change, so the check now tests the mitigation instead: is there a written
  review practice supplying the second pass? It greps `CLAUDE.md` and
  `AGENTS.md` for the phrasing the warning itself proposes, passes when found,
  and when absent names the markers so the remediation is concrete. This repo
  already carried "Run `/ai:review` before a release" and now reports `ok
  single committer in last 30d (105 commits) — reviewer cadence documented`.

  Scope held to the reported check. The generic `+5 resolve warning in <name>`
  recipe is untouched: there is no evidence yet that another section is
  unactionable in the same way, and inventing one is how a kit grows rules
  nobody asked for.

## 1.67.0 — 2026-08-28

### Added

- **`design-tokens`, harvested from a build-time token check.** First
  `/ai:harvest` run, against an Astro content site. Tokens are generated from
  the design file on the build path, and the same step fails the build when a
  stylesheet references a token the design file does not define. The source
  repo's own comment names why that check has to exist: `var(--typo)` throws
  nothing, the declaration is dropped, the element falls back to an inherited
  value, and the page renders nearly right with no error anywhere. Type
  checkers do not see inside `var()`, and linters flag malformed values rather
  than missing ones.

  Added as its own rule rather than merged into `tailwind.mini.md`, which
  covers only the opposite direction (tokens defined with zero uses) and only
  for Tailwind — while the repo the pattern came from has no Tailwind at all.
  Merging would have locked the knowledge behind a framework the source does
  not use, which is the failed transfer `public-surface` came out of.
  Cross-linked both ways instead. Scoped `universal: false`, frontend.

### Changed

- **`laravel-conventions` gains tenant-scoped uniqueness.** Second harvest
  run. Two silent failures of the same shape, neither previously covered: a
  globally unique column on a tenant-owned table works until the second tenant
  picks a value the first already used, then fails as a constraint violation
  on a value that tenant has never seen; and a fixture with one tenant passes
  whether or not scoping works, because there is nothing to leak — the test
  proves nothing while looking like coverage.

  Merged rather than added. The rule already owned multi-tenancy and
  `code-audit-laravel` carries the L12 tenant-bleed heuristic, so a second rule
  would have split one concern across two files.

- **`harvest` documents the merge path.** Found by using it: the second run
  ended in a merge, which step 3 explicitly prefers, but steps 5 and 6 only
  described the new-rule path — walking you into a frontmatter block and a
  count guard that cannot fire, because the rule total never moved. Step 5 now
  branches at the top; step 6 splits into both landings and says which checks
  stay silent.

## 1.66.0 — 2026-08-27

### Added

- **`harvest`, the app → kit backflow.** Every other path in this kit runs
  kit → app. `contribute-eval` was the only way back and it captures the
  kit's own skill failures, never an app's wins — so an app could solve
  something better than the kit knew how, and the next app still started
  from zero. `public-surface` in v1.65.0 came out of exactly that gap: two
  repos had solved the same problem separately while a stack-scoped rule
  already carried half the answer without ever crossing the stack boundary.

  The skill encodes the judgment rather than the mechanics, because the
  mechanics were never the hard part. Three bar criteria — shipped, guarded
  by something that fails when it breaks, and would have applied in a second
  repo the user actually owns — and four judgment calls: what generalises
  once the stack is stripped, which `universal` flag (`emit-rules.sh`
  selects on that alone, so always-on is a claim about every future
  project), which existing rule already half-covers it, and what the sharp
  core is. That last one carries the most weight: a harvested rule that
  reads as a checklist wasted the harvest, because the value is the failure
  that passes silently, not the list of things to remember.

  It deliberately does not use `promotion-quorum.md`'s two-source bar. That
  governs external material, where independent sources substitute for trust.
  Here the evidence is your own running code, which is stronger — but only
  when it actually ships and something actually guards it.

  Routes away from the three adjacent skills rather than overlapping them:
  `contribute-eval` for the kit's failures, `should-i-use` and
  `recommend-rules` for external material, and nothing at all for fixes that
  only make sense in one repo. The eval fixture covers the rejection path,
  since failing criterion 3 is the common case and the skill working as
  intended.

## 1.65.0 — 2026-08-27

### Added

- **`public-surface`, a rule for any app that serves crawlable HTML.** Harvested
  from a shipped app rather than authored from theory. The hub app had
  independently built a public-surface layer — a server-side meta and schema
  builder, a sitemap derived from real routes, an environment-aware
  `robots.txt`, and a 264-line CI-gated regression suite — and no ai-kit rule
  covered any of it. `astro-conventions` carried an SEO baseline, but scoped to
  Astro, so it never crossed the stack boundary into a Laravel + Inertia app.
  The same problem was solved twice, from scratch, in two repos.

  The rule's core is the hydration trap. In Inertia, Next, Nuxt, Remix and
  SSR-mode Astro, a test that inspects props or the page object passes whether
  or not the server rendered HTML, and most frameworks fall back to client-side
  rendering silently by design — right for users, wrong for crawlers. The two
  defaults compose into a failure with no symptom: the suite stays green, the
  health endpoint returns 200, the deploy prints its checkmark, and crawlers
  receive an empty shell. Hence the rule's two demands that the surrounding
  rules did not make: assert the raw response body rather than framework state,
  and let deploy verification reach the rendered page rather than `/up`.

  Scoped `universal: false`, so API-only services and auth-gated internal tools
  do not carry it in context. It reaches a project through
  `/ai:recommend-rules` or an explicit `--rules public-surface`.

### Changed

- **`claude-seo` recorded as Ignore in `standards/external/plugins-excluded.json`.**
  Evaluated against the hub app, which does have a real organic surface —
  public routes, a dynamic sitemap, `robots.txt` and `llms.txt`. Ignored on
  category and cost: right tool for an SEO agency, wrong one for a
  dev-lifecycle kit, and the repo already covers the technical and GEO baseline
  with CI assertions rather than periodic audits. The evaluation surfaced one
  real gap, and it was a deploy-verification gap rather than an SEO-knowledge
  gap. `public-surface` above is that finding, generalised.

## 1.64.1 — 2026-08-27

### Fixed

- **`/ai:upgrade` never showed its release notes to anyone installing via the
  plugin.** The feature was written, documented and dead. `commands/upgrade.md`
  promises that the script "slices the relevant section out of `CHANGELOG.md`
  and prints it so the user sees what changed", and `ai-kit-upgrade.sh`
  implements exactly that.

  It reads `$AIKIT/CHANGELOG.md`. For a clone `$AIKIT` is the repo root and the
  file is there. For a plugin install `$AIKIT` is the plugin root, which is
  `workflow/`, and the changelog lives one level up, so it was never in the
  payload. The lookup hit `if not p.is_file(): sys.exit(0)` and the command
  printed a bare `Upgraded marker X -> Y` with no sign that anything had been
  withheld. Reproduced with one marker and two installs side by side: the clone
  printed the v1.64.0 notes, the plugin printed nothing.

  Same bug class as the orchestration mirror, whose own comment in `release.sh`
  already records it: a source-of-truth file that never reached the plugin
  payload, so the plugin-side script silently did nothing. Fixed the same way.
  `release.sh` now copies `CHANGELOG.md` into `workflow/` and stages it; the
  script is unchanged, since the existing lookup resolves once the file is
  there. Guarded in `tests/bin/cases/structure.sh`, which requires the payload
  to carry a changelog byte-identical to the root one.

  This release is the first upgrade that prints its own notes.

## 1.64.0 — 2026-08-27

### Added

- **`show-me`, a skill that answers with a drawing instead of a paragraph.**
  A paragraph describing a call chain is slower to read than the call chain.
  The skill carries seven views, a call tree, a component tree, a shallow file
  tree, pseudocode, a shaped diff, a Mermaid diagram, or one focused HTML page,
  and a decision table that picks the smallest one that answers the question.
  It sits next to `zoom-out` without duplicating it: `zoom-out` is manual-only
  and answers with a prose map, `show-me` is model-invocable and draws the
  shape.

  The idea comes from [humanlayer/skills](https://github.com/humanlayer/skills)
  plugin `show-me` (MIT, commit `3c2629142c5d437428269b1b722b08c0b87f574d`),
  adopted as a pattern rather than wired. It is 100 lines of markdown with no
  code, so a second marketplace for every developer to add, upstream drift to
  track, and a macOS-only `open` all cost more than owning the idea. The view
  set and the smallest-view-that-answers rule are credited in the skill's
  provenance block; the text, decision table, rules and examples are ai-kit's.
  Deliberately absent from `vendored.json`, which tracks verbatim copies for
  upstream-drift to chase, and recorded in `plugins-excluded.json` so a later
  `/ai:should-i-use humanlayer/skills` cannot recommend installing what the kit
  already ships.

  The HTML branch writes to the OS temp directory, never the repo. Pre-release
  review caught the omission: a page filled with the project's real data and no
  stated write path defaults to the consumer's repo root, one `git add -A` from
  being committed. It now mirrors `improve-codebase-architecture`, which had
  already solved the same problem.

- **`web-quality-skills` in the plugin catalog**, and `ui-skills` plus
  `frontend-design-toolkit` recorded as deliberate exclusions. A recursive grep
  for core web vitals, Lighthouse, LCP, CLS and INP across `standards`,
  `workflow`, `context`, `orchestration` and `docs` found nothing, so the
  performance-budget gap was real. The toolkit that surfaced it is itself
  excluded: its own stacks were already covered, and it fails VETTING #3 on its
  own content, attributing Chrome DevTools MCP to Anthropic with an install
  command that 404s on npm and contradicting its own star count inside one file.

- **Two `should-i-use` verdicts recorded**, both Ignore, both against tools that
  looked in-category. `skill-doctor` (warpdotdev/common-skills) duplicates a
  first-party feature, ships a vendor CTA its SKILL.md tells the agent to append
  to every response, and carries a 1.1 MB minified bundle with no licence header
  anywhere in the repo. `show-me` as a plugin, per above.

  The `skill-doctor` entry landed under commit `0a217e4`, whose message covers
  only the catalog work: two sessions were writing the same ledger and one
  staged the other's uncommitted change without reading the staged diff.

### Changed

- Skill count moves from 39 to 40 across the README, ONBOARDING, the docs, both
  plugin manifests, and the two count assertions. `bin/count-primitives.sh`
  guards a `| Skills | N |` table row in the README that a prose grep for
  "39 skills" does not catch.

## 1.63.1 — 2026-08-27

### Fixed

- **The installer could not repair the links it had made.** `install_dir_to`
  and `install_files_to` refuse to clobber whatever already sits at a
  destination, and a dead symlink read as "already there": `cd` into a broken
  link fails, `resolved` comes back empty, and empty matches no `$src_real`
  prefix, so the entry fell through to `Skipped … (existing non-aikit entry)`
  and stayed dead. Move the ai-kit root and every link it ever made is
  stranded — rerunning the installer changed nothing and said so once per
  link. On the machine this was found on: 44 in `~/.agents/skills`, 23 in
  `~/.cursor/skills`, 7 in `~/.cursor/commands`, all pointing at a
  `~/.local/share/ai-kit` that had not existed for months. Both functions now
  sweep their target directory before the entry loop and delete dead links
  they can prove are ai-kit's. Running first is what makes the sweep reach
  rename orphans — `aikit-tdd`, `followup`, `handoff` — whose names left the
  source tree, so the entry loop, which only ever walks names that still
  exist, would never visit them again.

  Proving ownership takes two patterns, because one covers only half the
  installs. `*/ai-kit/*` catches a clone. It cannot catch a plugin install,
  whose root pins the version into the path
  (`~/.claude/plugins/cache/<owner>/ai/1.63.0`) and therefore carries no
  `/ai-kit/` segment at all — and that is exactly the root whose links go
  dead on every upgrade, in the three directories the `prefer-plugin` marker
  does not skip. The second pattern is the previous value of
  `~/.config/ai-kit/root`, read before `write_ai_kit_root_config` overwrites
  it. It falls back to a sentinel when that file is absent: an empty value
  would expand the case arm to `/*`, which matches every absolute path,
  including links belonging to other tools. Dead links ai-kit cannot claim
  are left exactly where they are.

- **A diagnostic in the test harness could kill the case it was explaining.**
  `_assert_show` truncates a long value at twelve lines, then greps the tail
  for `warn`/`err`/`fail`, because the line that explains a failure is rarely
  in the first twelve. That grep exits 1 when the tail holds no such line,
  and every case file runs under `set -e`, so the assignment took the whole
  case down mid-run: no further asserts, no summary, no exit code, and the
  failure it was halfway through printing lost with it. A review of
  `install-global.sh` hit this and stopped at assert 23 of 26 with nothing to
  say it had stopped early. The comment eight lines below already stated the
  rule that was being broken: never let diagnostics decide the run.

## 1.63.0 — 2026-08-27

### Added

- **Vendored upstreams are pinned, and something finally reads the pin.**
  ai-kit carries verbatim copies of a few upstream files — the Sandcastle
  sequential-reviewer templates, the copywriter skill, one external Cursor
  rule. `standards/external/VETTING.md` has asked for `source_url` /
  `source_license` / `pinned_sha` / `vendored_at` since 1.15, but nothing
  ever read those fields: `grep -rn pinned_sha bin/` returned zero hits. A
  pin nobody checks is decoration. New `standards/external/vendored.json`
  records one entry per verbatim copy, and `bin/ai-kit-upstream-drift.sh`
  compares each pin against `git ls-remote`, printing a GitHub compare URL
  when they differ. Report-only, exit 0 by default (matching dedupe and
  audit-ecosystem); `--strict` exits 1 for CI. An unreachable upstream is
  reported as unchecked, never as a failure — an offline laptop must not
  break a hygiene run.

  Each entry carries `local_deltas`: the edits ai-kit made on purpose. The
  Sandcastle copy is not a clean fork — `main.mts` has `{{INSTALL_CMD}}` /
  `{{COPY_TO_WORKTREE}}` placeholders that `apply-sandcastle.sh` fills from
  lockfile detection. A blind re-vendor would silently re-hardcode npm for
  every PHP project. Distilled work stays out of the manifest by design:
  the lifecycle skills whose ideas came from `mattpocock/skills`, gstack and
  superpowers are deliberately divergent, and resyncing them would undo the
  distillation `plugins-excluded.json` records as intentional.

- **`/ai:hygiene` gained an eighth section**, `upstream-drift`, guarded on
  the manifest existing so it stays silent in consumer projects — they
  vendor nothing. Upstream moving costs no score: it is information for a
  human, not an install defect.

### Fixed

- **The Sandcastle reviewer was reviewing an empty diff.** `review-prompt.md`
  asked for `git diff {{SOURCE_BRANCH}}...{{BRANCH}}`. Sandcastle injects
  both `SOURCE_BRANCH` and `TARGET_BRANCH`, and `SOURCE_BRANCH` equals
  `BRANCH` at run time — so the diff was always empty and the review agent
  reviewed nothing, every iteration, while reporting success. Upstream's own
  test now asserts the template does not contain `{{SOURCE_BRANCH}}` for
  exactly this reason. Re-vendored from 65063f6 to e99f832, which also
  brings `maxIterations: 100 → 1` on the implementer (100 let one agent
  drain the whole backlog onto a single branch, defeating the per-issue
  review the template exists for), `continue → break` when an implement
  phase produces no commits (it used to spin the outer loop
  MAX_ITERATIONS times over an empty backlog), and a prompt statement that
  the issue list is pre-filtered and is the sole source of truth.

  Both local deltas were reapplied and verified: our tree differs from
  upstream at the new pin by those two deltas and nothing else.

- **`/ai:setup` branch 8 scaffolded an empty directory for plugin installs.**
  `bin/apply-sandcastle.sh` resolves `$AIKIT` from its own location, so from
  `workflow/bin/` it looked for `workflow/orchestration/sandcastle/` — a
  directory that never existed. The `cp` failures are swallowed by
  `2>/dev/null || true`, and the script still printed "Sandcastle scaffold
  installed". Four sibling mirrors existed (bin, hooks, standards, context);
  orchestration was never added to the set. New
  `bin/sync-plugin-orchestration.sh`, wired into `bin/release.sh` — both the
  sync call and `workflow/orchestration` in the release commit's `git add`,
  since a mirror that is re-stamped but never staged drifts straight back.

  The regression guard is behavioural rather than another `--check`: a
  `--check` only catches drift in a mirror that exists, and this one was
  absent for five releases without anything complaining. `structure.sh` now
  runs the plugin-side script and requires a non-empty scaffold with no
  unresolved placeholders.

- **Argument injection in the new drift check.** Found by `/ai:review`
  before release, not after. `git ls-remote "$repo" "$ref"` had no `--`
  separator, so a `repo` value starting with `-` was read as a git option —
  `--upload-pack=<cmd>` turns an edit to a JSON data file into command
  execution on every `/ai:hygiene` run. Reproduced against a scratch repo,
  fixed with `ls-remote --`, and locked with a regression test that goes red
  when the `--` is removed. Exploiting it needs commit access to ai-kit's own
  manifest, so it is defense-in-depth rather than a live privilege boundary.

  The same call now runs `GIT_TERMINAL_PROMPT=0 git -c credential.helper=`:
  when an upstream goes private GitHub answers 401, git invokes the
  credential helper, and a section documented as report-only would block on
  an interactive auth dialog. The manifest pins a branch on a personal repo —
  exactly the ref that disappears.

- **`to-issues` pointed at `/setup-matt-pocock-skills`**, a command that does
  not exist. 1.62.0 fixed the same dangling reference in `triage` and missed
  this one. Now points at `docs/agents/triage-labels.md`, which
  `bootstrap-project.sh` writes.

### Changed

- **`laravel-php-83` external rule re-pinned** `4467ad4` → `b044f95` with no
  content change: the repo HEAD had moved but zero commits touched that file
  and its body compared identical, so only the pin advanced. That file
  records the pin a second time in its own frontmatter, and two records of
  one fact drift — a new assert requires every vendored `.md`'s frontmatter
  `pinned_sha` to equal the manifest's.

- **`vendored.json` joins `plugins-excluded.json`** on the symmetry audit's
  excluded list. Both have a consumer, just not a setup-branch one; it
  describes ai-kit itself rather than the project being set up, so a setup
  branch would have nothing to ask.

Tests: 1254 pass (was 1229).

## 1.62.0 — 2026-08-27

### Fixed

- **The AFK queue was permanently empty on a fresh install.**
  `bin/autonomous-queue.sh` filters issues on `ready-for-agent` and
  `bin/ai-kit-next.sh` scores the triage labels, but
  `context/templates/github/labels.json` only ever shipped `P0-P3` / `epic/*` /
  `area/*` / `status:in-progress`. Nothing created the label the tooling
  queried, so `/ai:autonomous` drained nothing and `/ai:next` scored a label
  no issue could carry. The catalog now ships all five triage roles
  (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`,
  `wontfix`).

  A new `label-catalog contract` test asserts the invariant that was missing:
  every label the tooling queries must exist in the catalog, and every
  `P`-label must satisfy the `/^P[0-3]-/` regex `auto-promote-ready.yml`
  matches on — otherwise a correctly-labelled issue never promotes
  Todo → Ready.

- **Two agent docs were verified but never produced.**
  `bin/verify-setup.sh` checks `docs/agents/workflow.md` and
  `docs/agents/triage-labels.md`; no script wrote either. A verifier without a
  producer is a drift generator — it fails on every project and teaches people
  to ignore it. `bin/bootstrap-project.sh` now copies both, so the agile
  framework and the label mapping exist before any skill reads them.

- **`.github/workflows/gitleaks.yml` — same class of bug.**
  `bin/ai-kit-secrets-gate.sh` warns when the file is absent and the template
  had shipped all along, but nothing copied it. Now scaffolded alongside the
  other two workflows, GitHub remotes only, never overwriting. A new
  end-to-end assert requires the gate to exit 0 on a repo
  `setup-gh-workflow.sh` just scaffolded.

- **`triage` pointed at a command that does not exist.** The skill told the
  agent to run `/setup-matt-pocock-skills` to obtain the label mapping. It now
  points at `docs/agents/triage-labels.md`, which bootstrap writes.

### Added

- **`/ai:setup` branch 9 (Agile workflow) has a procedure.** It was a row in
  the Tier-B table with no body anywhere in the repo — the agent improvised at
  exactly the point where consistency matters. The branch now asks which
  framework the project runs, fills `docs/agents/workflow.md`, and prompts for
  the control each framework actually needs: a WIP limit for kanban, a sprint
  length for scrum. An unset WIP limit is the most common reason a kanban board
  quietly becomes a wishlist; `/ai:next` scores `status:in-progress` at +50 to
  nudge finish-before-start, but only the limit is a ceiling.

### Changed

- **`setup-gh-workflow` skill documents what its script already did.** The
  "What it installs" table gained the PR template, branch protection, and
  `gitleaks.yml`; the process list gained steps 5 and 6; the flags table gained
  `--no-pr-template` and `--no-protection`. The script's header comment was
  corrected in 1.59.0 but the skill body — the part the model reads — was not.

## 1.61.0 — 2026-08-27

### Added

- **Test coverage for 8 previously untested `bin/` scripts** — 102 assertions.
  The two that mattered most are the destructive ones: `ai-kit-migrate-gsd.sh`
  (236 lines, removes SessionStart hooks and gsd metadata from `~/.claude`) and
  `install-global.sh` (symlinks into `~/.claude`, `~/.agents`, `~/.cursor`). Also
  `audit-nextjs-helpers.sh`, `audit-shadcn-helpers.sh` (their react/typescript/
  laravel siblings already had cases), `ai-kit-memory-audit.sh`, `ai-kit-phase.sh`,
  `ai-kit-prefer-plugin.sh`, `autonomous-heartbeat.sh`. Every test that touches
  `$HOME` sandboxes it. Untested `bin/` lines dropped from 14.5% to ~4%.

- **`bin/hooks/session-rules-inject.sh`** — a `SessionStart` hook that injects a
  project's emitted `always-on`, `weight: high` rules into Claude Code, closing
  the gap where that mode meant real enforcement on Cursor and nothing here.
  Ships with `bin/ai-kit-no-rule-injection.sh` (machine-wide opt-out), a
  `context-lean` reconciliation, and 30 tests.

  **Not registered in `workflow/hooks/hooks.json`.** Measured against a real
  project before wiring it, and the measurement said no: the selection fills its
  word budget smallest-first, so within `weight: high` the shortest rules always
  win. `context-discipline` (512 words) and `domain-model-first` (726) were
  dropped for being long, not for being less important — length had become an
  inverse proxy for merit. Turning it on would add ~1,679 words (≈2.2–2.8k
  tokens) per session on top of the ~6,000–7,500 a project already carries.
  Tracked in **#148**; the wiring test pins the absence so it cannot be
  re-enabled by accident.

- **`bin/lib/emitters/README.md`** now documents `default_mode` per host, and
  `tests/bin/cases/default-mode-semantics.sh` fails if the two emitters ever
  diverge again on the same mode value.

### Fixed

- **The test runner counted a crashed case as zero instead of as a failure.**
  A case that dies under `set -e` before printing its `PASS:`/`FAIL:` line
  contributed nothing to either counter, so the summary read
  `N passed, 0 failed` directly beneath a `✗` line. The exit code was already
  1 — CI did go red — but the summary contradicted the detail above it. Now
  counted as one failure and named on stderr. (#145)

- **`docs-sync` offered live worktree branches for deletion.** git prefixes a
  branch checked out in a linked worktree with `+`; the strip only handled `*`
  and spaces, so such a branch was reported as a cleanup candidate under the
  name `+ <branch>` — an invalid name that `git branch -d` would have rejected
  anyway. (#145)

- **`release.sh` called a linked worktree "not a git repo"** — `.git` is a file
  there, not a directory. Uses `git rev-parse --git-dir`. (#145)

- **`ai-kit-doctor.sh` reported a running agent's test fixtures as project rot.**
  The broken-symlink scan walked `.claude/worktrees/`, which is transient,
  gitignored scratch space. Pruned alongside `node_modules` and `vendor`.

- **Review blockers in the new coverage cases.** The worst was process leakage:
  `autonomous-heartbeat.sh` started an unbounded `while true; sleep` loop in the
  background with no EXIT trap, orphaning a process that ticked every second
  forever on any early abort. Two of its cases ran that same loop in the
  *foreground*, and `run-all.sh` has no per-case timeout — a validation
  regression would have wedged the whole suite. Also: four tautological
  `RC=$?`-after-assignment assertions that could only ever pass, a
  `grep -qE "42.*heartbeat"` that also matched the timestamp (roughly one run in
  sixty passed with the wrong issue number), and an idempotency section that
  passed with the installer replaced by `true` — verified by doing exactly that.

### Changed

- **`tests/bin/run-all.sh` honours a `CASES` override**, same idiom as `JOBS`,
  so a test can point the runner at a throwaway cases directory instead of
  recursing into the real suite.

- **`.claude/worktrees/` is gitignored.** Agent worktrees are transient and were
  briefly tracked as embedded git repositories.

### Performance

- **`lifecycle.sh` went from the slowest case in the suite to 26s.** It called
  `bootstrap-project.sh` six times with identical arguments at ~7.7s each;
  `tests/bin/lib/fixtures.sh` now builds once per argument signature and copies
  the rest. The cost is fork overhead, not computation — 84% of that 7.7s is
  system time, since `emit-rules.sh` rebuilds the whole `active-rules.md` index
  per rule.

  Corrects an earlier count: `doctor-broken-symlinks.sh` calls bootstrap zero
  times, not three — the grep matched a string inside an assertion pattern. 19
  real invocations across 5 files, and only `lifecycle.sh`'s six were true
  duplicates; the rest vary flags or preconditions and cannot be cached without
  dropping what they test.

### Testing

- Suite: **1210 passed, 0 failed** (from 1080).
- 58 fixture-marker assertions in the three `audit-*-extension` cases collapsed
  to 4 counted ones. They asserted properties of *test data*, not of ai-kit code
  — a `git mv` broke them, a real bug did not. The negative api-only/full-stack
  markers stay: those encode a design invariant.
- Three near-clone extension cases merged into one table-driven
  `audit-extensions.sh`; five prose-lint cases merged into `two-dev-framing.sh`.
- Three tautological assertions elsewhere in the suite fixed rather than deleted.

## 1.60.0 — 2026-08-26

### Added

- **`ponytail` joins the companion catalog** (`DietrichGebert/ponytail` @ `2ed6c52`,
  MIT). A YAGNI ladder — does it need to exist → already in the codebase → stdlib →
  native platform → dependency → one line → minimum — injected at `SessionStart` and
  `SubagentStart`. Security, validation, error handling and accessibility are
  explicitly out of scope for the cut. It is **orthogonal to `caveman`, not an
  alternative**: caveman compresses what the agent says, ponytail constrains what it
  builds; upstream endorses running both.

  `bin/apply-ponytail.sh` adds the marketplace, installs via the official
  `claude plugin` CLI and writes ponytail's own `defaultMode` — idempotent, and
  machine-wide, so `/ai:setup` Branch 2e asks first (it already iterates
  `universal: true`, so no new branch was needed). No de-duplication guard, unlike
  `apply-caveman.sh`: ponytail ships no standalone hook installer, so there is
  nothing to double-fire.

### Changed

- **`plugins-excluded.json` gains a `reversed[]` array.** An Ignore verdict that
  silently disappears is worse than no ledger — the next person re-litigates it from
  scratch. Reversals now carry the evidence that overturned them.

- **`pre-write-discipline.mini.md` keeps `always-on`, and now says why per host.**
  It was briefly flipped to `on-demand` on the theory that ponytail had taken over the
  slot. Pre-release review caught that `bin/lib/emitters/cursor.sh` maps `always-on` to
  `alwaysApply: true`, so the flip would have emitted `alwaysApply: false` into every
  Cursor project while ai-kit's ponytail wiring is Claude-Code-only. Reverted. ponytail
  enforces on Claude Code, the mode enforces on Cursor — complementary, not a hand-off.

- **`caveman`'s catalog entry records its licence carve-out.** It is MIT for the
  plugin and skills but **BSL-1.1 for the Engine-linked directories** (`engine/`,
  `proxy/`, `cacheengine/`, `rewriter/`, `browse/`, `mcp/`, `shrink/`, cavemem Go
  core, `shared/platform/`); GitHub reports `NOASSERTION`. VETTING.md #4 requires a
  non-OSS tag on source-available dependencies and it had been missing since
  adoption. ai-kit wires the plugin and vendors nothing, so the BSL half is never
  redistributed — but the tag belongs in the entry.

### Fixed

- **ponytail's Ignore verdict (2026-07-25) reversed to Wire.** The verdict rested on
  one unverified claim: redundant with ai-kit's own always-on
  `pre-write-discipline`, so wiring ponytail would double-inject one discipline.
  Re-checked against the code: `workflow/.claude-plugin/plugin.json` declares no
  `hooks` key, `bin/lib/emitters/claude-code.sh` writes rules to
  `.claude/rules/<name>.md` — described in its own header as *"read by agent on
  demand"* — and `.claude/rules/` does not exist in this repo. `always-on` is a
  frontmatter label with no delivery mechanism behind it for Claude Code: 22 rules
  carry it, none inject. There was never any double injection to avoid.

  Measured against VETTING.md beside the already-adopted caveman: MIT with no
  carve-outs; benchmark suite checked in with named baselines and numbers the author
  revised **down** after upstream criticism; 112k stars / 63 contributors / 6160
  forks vs caveman's 101k / 33. Security (#8): a static skillspector scan returns
  `DO_NOT_INSTALL` with 27 HIGH — all triaged as noise, since **zero** findings land
  in the shipped runtime (`hooks/`, `skills/`, `bin/`) and every HIGH sits in
  `benchmarks/`, `tests/`, `README.md` or `docs/`. Hand-read of `hooks/*.js`: no
  network, no `child_process`, no credential env reads.

  Scope correction from that same review: the claim holds for Claude Code only. **30**
  rules carry `always-on` (22 in `standards/rules/`, 8 in `standards/rules/feedback/`),
  21 of them `universal` — and on Cursor the key is real enforcement. One frontmatter
  key meaning "enforced" on one host and "decorative" on the other is the actual defect,
  and it is not ponytail's job: **#144**.

### Testing

- `tests/bin/cases/apply-ponytail.sh` — 25 assertions covering status parsing,
  malformed-input refusal, mode validation, uninstall idempotency, and the two
  deliberate divergences from `apply-caveman.sh` (narrower mode set, no dedupe path).
- The fixture-marker enumerations in the three `audit-*-extension` cases collapse from
  58 assertions to 4 counted ones. They asserted properties of *test data*, not of
  ai-kit code — a `git mv` broke them, a real bug did not. The negative
  api-only/full-stack markers stay: those encode a design invariant.
- Suite: **1059 passed, 0 failed**.

## 1.59.1 — 2026-08-24

### Changed

- `tailwind.mini.md` gains an "Enforce it — a rule nobody counts drifts"
  section: grep the violations, commit today's count as a baseline, fail when
  the number rises. Legacy stays, new drift is blocked, so enforcement can
  start without a migration. Wire it into the project's `validate` chain **and**
  pre-commit **and** CI — two of three makes it advisory. Names the linter blind
  spot: `text-[#fff]` gets flagged, `text-emerald-600` does not, and the
  valid-but-untokenised class is the drift that accumulates.

- `standards/external/plugins-excluded.json`: `ui-ux-audit-command` recorded as
  **Ignore**. A pasted four-phase UI/UX-audit command (no upstream repo, no
  licence); three of its four phases duplicate `tailwind.mini.md`,
  `a11y.mini.md`, `/ai:qa`, `/ai:audit-architecture` and `prototype/UI.md`, and
  its Fase 2 wants a folder for gitignored licensed material. Measured against
  the intended target (the legacy app, 448 `.tsx`, 84 routes, Tailwind v4 `@theme` +
  142 custom properties): 2 hardcoded palette classes in 1 file, 0 arbitrary
  values — and its Fase 1 already exists there and stronger (`colors:check`,
  `token:freeze`, `ds:check` G0–G8, `parity:seed-design`, chained in
  `pnpm validate` behind husky and CI). The ratchet mechanic was adopted as a
  pattern instead, which is the `tailwind.mini.md` change above.

## 1.59.0 — 2026-08-24

### Added

- Behavioural eval layer via first-party `claude plugin eval` (spike #137,
  ADR-0002 revisited):
  - New `workflow/evals/` suite shipping inside the plugin — 3 cases
    (`grill-me-auth-rewrite`, `phase-flip-to-production` with scaffold,
    `copywriter-dutch-tells`), 14 graders. Fixture prompts reused from
    `tests/eval/prompts/`; each fixture-`expects` line became one grader
    (free regex/`tool_used` where checkable, haiku llm-judge for nuance).
  - Measured across 5 invocations: ≈ $2.5 token value per full suite run
    ($0 cash on a Max subscription), case-score spread 0.11–0.40 across
    identical invocations, ablation delta +0.29…+0.52 on every case,
    skill-fired indicator 24/24.
  - ADR-0002 "Revisited 2026-08-24": trigger half met — cheap yes,
    deterministic-enough-for-a-hard-gate no. `claude plugin eval` becomes
    the **advisory behavioural pass at release time**; structural checks
    remain the only hard CI gate. Re-evaluate hard-gating at GA.
  - The layer paid for itself on first contact: three real skill findings
    filed — copywriter §-citation drift (#138), a rule-of-three phrase
    surviving a rewrite (#138), and phase falling back to hand-editing the
    marker when `CLAUDE_PLUGIN_ROOT` doesn't resolve (#139).
  - `workflow/evals/results/` gitignored (mirrors `tests/eval/results/`).

### Changed

- `docs/diagrams.md`: wiring diagram compressed to the editorial 11-node view
  (three routes, three host groups, plugin route marked primary) — the cuts
  proven by the diagram-design smoke test, back-ported to the Mermaid source.
  Count-guard patterns intact; full per-surface wiring stays in
  `architecture.md`.

### Ledger

- `autoresearch-universal` (balukosuri repo, Karpathy-pattern prompt-mutation
  loop) recorded as Ignore in `standards/external/plugins-excluded.json`:
  licence-void, person/one-off scope, Goodhart risk on binary criteria,
  autonomous mutation of shipped skills vs. review culture. Its measurement
  want routed into the eval layer above instead.

## 1.58.0 — 2026-08-24

### Added

- Astro stack support, end to end (an Astro site is planned — the marketing site):
  - `detect-lib.sh` gains the `astro` framework signal (`"astro"` in
    `package.json`, same quoted-key pattern as `next`/`react`, so
    `astro-icon` does not false-positive) plus `docs.astro.build` in
    `docs_url_for`.
  - Catalog: `astro-docs` MCP entry (official `withastro/docs-mcp`,
    remote streamable HTTP, no API key, nothing runs locally) gated on
    the astro signal; `astro` also joins context7's framework signals as
    the universal fallback docs channel.
  - New rule `astro-conventions.mini.md` (canonical rules 34 → 35):
    static-first islands discipline (zero-JS budget, cheapest `client:*`
    directive that works), typed content collections, and an SEO baseline
    — `site` set, canonical per page, `@astrojs/sitemap`, `astro:assets`
    images, prerender-by-default. Fires via recommend-rules on astro
    repos.
  - Tests: new `detect-frameworks` section (astro detected, `astro-icon`
    no match, docs URL) and rule-count guards bumped.
  - Deliberately deferred: a `code-audit-astro` extension waits for the
    first real Astro repo to calibrate heuristics against.

### Changed

- `plugins-excluded.json`: `skills-cli` (vercel-labs/skills, the
  `npx skills` installer) ledgered as Ignore — duplicates the plugin
  marketplace distribution channel (this repo's own leftover caveman
  npx-skills install shadowed the caveman plugin), has no per-session
  compounding value, and publishing ai-kit itself through it would ship
  broken halves. Keeps its documented role as direct-install fallback
  for non-marketplace SKILL.md packs.

## 1.57.0 — 2026-08-23

### Added

- `content` signal type in the recommend-tools scorer: matches a literal
  substring against project markdown (bounded walk — dependency dirs skipped,
  200-file / 256KB caps). Complements the existing frameworks / architectures /
  files / git_remote_host / deploy_shape / dependencies / env signals.
- Catalog: `diagram-design` plugin (cathrynlavery/diagram-design, MIT, pinned
  `648c2a5`) in a new `diagrams` category, gated on `content:```mermaid` — only
  repos that already draw Mermaid diagrams get the recommendation. Vetted per
  VETTING.md (all eight criteria; skillspector static CRITICAL verdict triaged
  as 100% false positives — adversarial import-test fixtures and SVG example
  copy). Entry discloses that output is standalone HTML+SVG which GitHub does
  not render inline: Mermaid stays the in-repo source of truth, diagram-design
  is the publication-quality export path.

### Changed

- `plugins-excluded.json`: the same-session diagram-design Ignore entry is
  reversed — its "no detectable signal" ground is closed by the new `content`
  signal. Decision trail preserved in the VETTING.md audit row.

## 1.56.0 — 2026-08-20

### Fixed

- **The most-used signal in the MCP catalog was never read.** `dependencies` carries fourteen of the twenty-three entries in `standards/external/mcp-servers.json` — redis, sentry, stripe, supabase, postgresql, puppeteer, aws, cloudflare, slack, mysql, linear, firecrawl, exa — several of them with no other signal at all. The scorer handled frameworks, architectures, files, `git_remote_host`, `deploy_shape` and `env`; `dependencies` was not among them, and `detect-tooling.sh` never emitted the key it would have read. Every dependency-only entry scored zero and stayed under the surfacing threshold.

  Silent in the worst way, because a signal that is never read looks exactly like a project that genuinely does not match. A Laravel app with `predis/predis` in `composer.json` was told nothing about the redis MCP, and the output gave no hint that a question had gone unasked.

  `detect_dependencies` merges `package.json` (`dependencies` + `devDependencies`) with `composer.json` (`require` + `require-dev`). The bare `php` constraint is dropped: it is a platform requirement rather than a package, and would otherwise sit in every PHP project's list matching nothing.

  Matching is exact on the package name, slashes included, so `sentry/sentry-laravel` means that package. A catalog entry ending in `/` is the deliberate namespace form — `@aws-sdk/`, `@sentry/` — and prefix-matches instead. Without that split `redis` would fire on `redis-om`, which is the case the new assertions pin down.

  Weighted at three, level with frameworks. A declared dependency is a direct statement that the project uses the thing, which is stronger evidence than a file existing. Existing rankings do shift, but only because the signal was contributing nothing before — there is no prior weighting to preserve.

### Added

- **The Resend plugin is catalogued.** The ecosystem audit had been flagging `resend@claude-plugins-official` as ADOPT — installed at user scope, absent from the catalog — and the promotion had to wait for the signal above, because there was no honest way to express it. There is no marker file meaning "this project sends mail through Resend", and the `env` signal reads the agent's own process environment, so a project's `RESEND_API_KEY` in `.env` would never have matched.

  Keyed on `resend`, `resend/resend-php` and `resend-laravel`. A project using Resend purely over SMTP declares no package and correctly gets nothing: with no SDK in play there is no Resend-specific knowledge to offer.

### Notes

Six assertions were added to the `recommend` case, covering both match modes, the `php` exclusion, and the substring case that motivated the exact-versus-prefix split.

The `env` signal still reads the process environment rather than the project's `.env` files, and is left for its own release.

Tests: 1069 → 1075 passing.

## 1.55.1 — 2026-08-20

### Fixed

- **A test case was mutating the repository the other cases were reading.** `structure`'s drift block wrote `0.0.0-drift` into the real `workflow/.claude-plugin/plugin.json` and restored it three commands later, while the runner dispatches cases four at a time. Any case invoking `ai-kit-doctor.sh` inside that window read the corrupted manifest, got a warning, and exited 1 — which is every intermittent doctor failure seen on CI, including the one that made v1.55.0's own tag land on a red commit.

  Shared mutable state in a parallel suite, though it read as a platform quirk for weeks: the window is milliseconds wide, doctor run on its own never reproduced it, and it landed on whichever assertion happened to fall inside — `opt-out alone exits 0` one run, `project-only exit 0` the next. Reproduced locally for the first time by hammering doctor while the case runs: one failure in sixty with the old block, none in sixty with the new one, which matches the rate CI showed.

  `resolve_ai_kit_root` honours `AI_KIT_ROOT` ahead of script location, so the drift now happens in a throwaway root holding a copy of `VERSION` and the manifest. No change to `sync-plugin-version.sh`, and no serialising the suite to make one case safe. A new assertion checks the repo's own manifest survives the case, which is the property every other case depends on.

  Found by the failure diagnostics added one release earlier, on their first real failure — the log printed doctor's output and the offending line named itself. Without them it would have said only that a number was wrong.

- **A verdict line past the truncation cap is now surfaced.** Diagnosing the above still needed a manual log re-fetch: doctor's single `warn` sat on line 16 of 34 and the cap stopped at 15, so the answer was captured, printed, and cut off one line too early. The line that explains a failure is rarely in the first twelve. The tail is now scanned for `warn` / `err` / `fail` lines and up to five are shown beneath the elision marker.

### Notes

v1.55.0's tag points at a commit whose test run is red — from this flake rather than a regression. This release is the same content on a green one.

Tests: 1067 → 1069 passing.

## 1.55.0 — 2026-08-20

### Added

- **`/ai:hygiene` grades the secret-prevention wiring.** A seventh section, reporting whether the gate emitted in v1.54.0 is still there — the CI workflow, and the guard line in whichever pre-commit mechanism the project runs. It never scans history: a full scan costs tens of seconds and returns the same answer until somebody commits, so running it per hygiene call would end hygiene's use as a command you reach for casually. What decays is the wiring; that is what this reads, in milliseconds.

  Weighted as a warning worth five points, never a blocker. Blocker weight in this score model means the install is broken, and every project surveyed lacks a gate today — shipping it as a blocker would drop all of them twenty points at once and put every repository under the floor simultaneously, which stops the floor meaning anything. A project with no pre-commit mechanism is not marked down for the half it cannot have.

- **A failed assertion prints what it was looking at.** Previously it printed its own name and nothing else, which is fine when you can reproduce the failure and useless when you cannot. An intermittent CI failure is exactly the one that has to be diagnosable from the log alone, because by the time anyone looks the runner is gone — and that is precisely where the suite said least.

  A failure now prints every variable the expression named, and for an exit code the output that came with it: this suite pairs `FOO_EXIT` with `OUT_FOO` or `FOO_OUT` about half the time, and an exit code alone rarely says why. Output is capped at fifteen lines with a count of the rest. No call site changed.

- **`git-hygiene` gains an issue-references section.** `closes`, `fixes`, `resolves` and their variants close an issue on merge, and the parser reads the keyword and the number and nothing around them — not the sentence, and not the negation. Two issues closed by accident on one day: a subject reading `track entry-scan fix #120`, meaning the fix tracked as #120, and a body sentence reading "It does not fix #134's flake", which says the opposite of what happened. Both needed reopening with a comment explaining a decision nobody had made. Same treatment the Staging section got after being burned twice: written down rather than remembered.

### Fixed

- **CI blocked secrets being added; it no longer fails on history.** The workflow shipped in v1.54.0 scanned full history with `--exit-code 1`. Wiring the gate on ai-kit itself is what exposed the problem: eight findings, all in this kit's own scan fixture, all correctly demoted to low signal by the scanner — and the job would still have gone red on every push, forever.

  It generalises badly. Four of the six projects measured are dominated by that kind of false positive, so the emitted job would have been permanently red in most of them, blocking merges over something no commit in the pull request introduced. A job that is always red is one nobody reads. History is answered once, by a human reading the ranked report; what CI can usefully gate is what the event adds, so the job now resolves that range and scans only it. Verified three ways: full history exits 1 on ai-kit, the range exits 0, and a newly committed private key inside the range still exits 1.

- **The `test` workflow had been red on master for at least twelve commits, across four release tags.** Nobody looked, including during two releases cut that same day. Two unrelated causes, neither a platform divergence, though both looked like one because the suite is green on macOS.

  `docs-sync-repo-hygiene` asserted against a fixture git cannot carry: `.gitignore` holds a bare `.agents/`, which matches at any depth and swallows the fixture's copy too. Locally the directories were still on disk from a run months earlier, so five assertions passed against leftovers while a fresh checkout had nothing to assert against. Rebuilt at the top of the case, beside the `empty_dir` self-heal that already existed for the same reason.

  `release-install` had never run on a pull request at all. `install.sh` clones with `--branch master`, `actions/checkout` leaves a pull request on a detached HEAD, so the clone aborted at `rc=128` and the case reported zero assertions. The case that verifies the installer end to end had therefore verified nothing on every pull request it ever ran in.

- **`pipefail` no longer turns a SIGPIPEd writer into a failed assertion.** `recommend` and `structure` failed one CI run and passed a re-run of the identical commit. An assertion asks what the output contains, not whether the process that produced it survived writing — but `echo "$VAR" | grep -q x` makes grep exit on the first match and SIGPIPE the writer, and under `pipefail` that 141 became the pipeline's status. Whether it fired depended on payload size against the pipe buffer, so it surfaced as flakiness rather than a clean failure, which is the worst shape: a red run looks like bad luck and a green one proves nothing.

  Fixed in `assert()` rather than at the call sites. The suite has 262 such pipelines across 20 case files, and an earlier per-site fix left every other one standing. Suppressing pipefail must not suppress real failures, so the harness case asserts both directions.

- **Seven shellcheck warnings that were failing lint separately.** Four were `SC2046` on `$([ … ] && echo --no-prompt)`, which are deliberately unquoted and rely on word splitting to vanish when the flag is off — quoting them would have handed each section an empty argument instead of none, so they became an array with the `${arr[@]+…}` guard that keeps an empty array expandable under `set -u` on bash 3.2. Two were `SC2155`. One was a `case` arm that could never fire, since `*grep*` already matches `ripgrep` as a substring.

### Changed

- **ai-kit wired its own secrets gate.** Adding the hygiene section made the kit fail its own check, which is the honest signal that it was recommending something it had not adopted. CI only — there is no hooks path, no husky directory and no pre-commit hook here, so the emitter correctly wrote nothing rather than standing one up. This is also what caught the CI template bug above, before it reached six projects.

### Notes

One flake remains open and known: `doctor` exits non-zero intermittently on `ubuntu-latest`, and does not reproduce locally across fifteen runs. The diagnosability work above means the next occurrence should finally name what fired, rather than reporting that a number was wrong.

Tests: 1038 → 1067 passing.

## 1.54.0 — 2026-08-20

### Added

- **`/ai:secrets-scan` reports what is already in a repo's history.** The kit had no way to answer that question, and the thing it did carry pointed the wrong way: `hooks-patterns.json` recommended `gitleaks-scan` as a `PreToolUse` `Edit|Write` hook, which inspects only what an agent is about to write. A sweep across six real projects returned 104 findings and every one of them predated the sweep — the recipe would have caught nothing. It only ever produced a wrong hook because nobody approved it: `recommend-tools` generates the hook script from the recipe at approval time, so a wrong `event` yields a wrong hook faithfully. The recipe is dropped rather than corrected, since a write-guard for secrets duplicates `block-env-edits` for the common case and cannot see a commit. `block-env-edits` stays: it guards an action rather than a history, and its shape was right all along.

  Three properties carry the scanner. The report enters agent context, so it holds paths, line numbers, rule ids and entropy and never a value. Findings are ranked and never filtered — the rule that misfires on serialized blob data is exactly what surfaced database dumps committed to a real repository, so the tail collapses to a count line instead of being dropped. Findings group by file and sort by entropy, because those 104 findings were 25 files and the raw count was itself the noise. A named rule inside a test or example path is demoted: the test fixture proves the point, since its private key scores the highest entropy of anything present and still belongs below a Stripe key in `src/`.

  No baseline, ever. On a first run a baseline records the findings the scan exists to surface as already accepted, which is the one thing a discovery scan must not do.

  Exit codes separate three states a scanner must never conflate — `0` clean, `1` findings, `2` did not run. The third came out of review: gitleaks failing on a bad config was reporting "no findings" with exit `0`, handing back false assurance about secrets and ending the investigation. An absent binary still skips at `0` by design, per the tool-gate protocol; a binary that *errors* is a different state.

- **`apply-secrets-gate.sh` wires prevention, deliberately asymmetric.** CI is emitted unconditionally: one file, one shape, no detection, and the half `--no-verify` cannot walk past. `secrets-hygiene.mini.md` already prescribed that ordering and had nothing behind it.

  Pre-commit is appended only to a mechanism the project already runs, and a mechanism is never introduced. The six surveyed projects use four different ones — husky, a tracked hooks directory, plain `.git/hooks`, and nothing — and not one uses the `pre-commit` framework, so emitting its config would add a fifth mechanism plus a Python dependency to repositories that already have a working hook. That is the accumulation `/ai:dedupe` exists to catch, and shipping it from ai-kit itself would have been worse than shipping no guard.

  Review caught the boundary in the wrong place: a project with husky configured but no `pre-commit` file written yet was told it had no mechanism, and nothing was written. The mechanism plainly existed — the maintainer opted into it — and only the hook file was missing. Using an existing mechanism is not the same as introducing one, so a configured hooks path or a `.husky/` directory now counts and the hook file is created inside it. Only a project with neither still gets the print-the-command path.

  The emitted workflow installs a pinned gitleaks release rather than using the marketplace action, which requires a licence key for organisation accounts. A repository moving under an org would otherwise watch its security gate quietly become a no-op — the worst failure mode a guard like this has, because nothing announces it. CI runs with `--redact`: job logs are routinely readable by more people than the repository is.

### Fixed

- **The `gitleaks-scan` removal reformatted its whole catalog.** Editing the JSON through `json.dump(indent=2)` rewrote every compact inline array in `hooks-patterns.json`, moving twenty-five untouched recipes, pointing `git blame` on all of them at the commit that removed a different one, and burying the single meaningful change in a 158-line diff. The sibling catalogs all still use the compact form. Restored from the previous tag with only the removed block cut out; the diff against `v1.53.1` is now nine deletions and nothing else.

### Notes

Both features were built by `/ai:autonomous` from Agent Briefs, and the review step caught a blocker in each — a failed scan reporting "no findings", and a husky project told it had no mechanism. Two for two is worth recording: the agent-writes/human-reviews split is doing real work here, not ceremony.

Tests: 1002 → 1038 passing.

## 1.53.1 — 2026-08-20

### Fixed

- **doctor did not check the directories ai-kit emits into.** Its project block walked `.claude/skills`, `.agents/skills` and `.cursor/skills` and stopped there, while `emit-rules.sh` writes `.claude/rules/` and `.cursor/rules/` — so the one thing ai-kit puts in a project unprompted was the one thing the diagnostic never looked at. Laravel Boost moved its layout from `.ai/` to `.agents/` in a project here and took the old directory with it; 19 symlinks across `.claude/`, `.cursor/` and `.junie/` were left pointing at the hole and `/ai:hygiene` reported 9. Among the ten it missed were the rules links `global.md`, `engineering.md` and `claude-mem-context.md`, which stopped loading into agent context without saying anything. Both rules directories are now in the same loop. Absence is not a finding there: a `--no-rules` project has no rules directory to check.

- **The broken-symlink message sent the diagnosis the wrong way.** It read *"N broken symlinks (ai-kit moved? run bootstrap-project.sh)"* and was wrong on both halves. ai-kit had not moved — another tool changed its own layout — and `bootstrap-project.sh` links `*/skills`, `*/agents` and `*/commands` and never touches `*/rules`, so anyone following the advice would have been left with ten dead links and the impression they were repaired. Each dead link now prints on its own line with the target it lost and a remedy that fits the case: `ln -sfn` at a same-named file that survived elsewhere in the project, `rm -f` when nothing did. `ln -sfn` rather than `rm` + `ln` because `rm` is aliased interactive on many macs, where a pasted recipe stalls on a prompt nobody sees.

  Dead links in agent directories ai-kit does not own — `.junie/` is Boost's — are reported too, as a warning rather than an error. They still cost the agent whatever the target held, but repairing them is the owning tool's call.

- **`verify-setup.sh` failed a project on the language of a heading.** The skills/lifecycle check grepped for `Agent skills` or `Agile lifecycle`, so a Dutch `CLAUDE.md` that documented the lifecycle phases and the skills in full, under "Werkwijze en skills", stuck on 18/19 in `--strict`. The only way to green was to rewrite the documentation to suit the grep, in a repo whose language rule says the docs are Dutch. The pattern now also accepts a skills directory path — an identifier survives translation, a heading does not. Both original headings stay in it, so docs that describe the skills without naming a path keep passing. A bare `/ai:` command mention is deliberately not a match: it would pass any document that names a command in passing, turning a check about whether the setup is documented into a check for one string. It deliberately does not read `branches.lifecycle` from `.ai-kit-setup` either: that field records the phase the project is in, not whether its docs say anything, and a check about a document should read the document.

Tests: 981 → 1002 passing. A new case, `doctor-broken-symlinks`, builds a project with a dead link in a skills directory, in both rules directories and in `.junie/`, and asserts the scope, the per-link detail, both remedies and the warn-not-error split; `lifecycle` gains a `verify-setup-language` section covering the Dutch doc, a doc that documents neither, a doc that only mentions an `/ai:` command in passing, and the English template.

## 1.53.0 — 2026-08-20

### Added

- **`git-hygiene` gains a Staging section.** Stage by path, never `git commit -a` or `-am`, and read `git diff --staged` before committing. This came out of two commits on one day that each carried a second, unmentioned change: `-a` sweeps every modified tracked file, and in a repo where more than one agent session is open that is the normal state rather than an edge case. The commit message then describes one change while the commit carries two, and nobody notices until someone reads the history back. Two checklist items enforce it. The rule is already universal and always-on, so this applies everywhere without new wiring, and the rule count stays at 34.

- **Review before release, written down.** `CLAUDE.md` and `AGENTS.md` now say to run `/ai:review` before a release rather than after. The doctor warns about a single committer in this repo and asks for a documented reviewer cadence; a weekly human sweep is not going to happen in a solo project, and a rule nobody keeps teaches the next session that rules here are optional. A reviewer starting from the diff is a real second pass.

### Fixed

- **`AGENTS.md` was never tracked.** Three scripts expect it and `context-lean` already reads it, so its absence from git was an accident rather than a decision. It mirrors `CLAUDE.md` exactly.
- **`.codex/` joins `.agents/` and `.claude/skills/` in `.gitignore`** — per-machine agent configuration, not project content.

## 1.52.0 — 2026-08-20

### Changed

- **`/ai:should-i-use` now refuses a verdict it cannot ground in your repo.** Two days of running the skill on real candidates exposed six ways a wrong answer got through, and the largest was structural: the skill spent fifty lines assessing the candidate and four lines on "read the repo", so a complete six-part verdict could be produced without a single fact from the project it was about. Project fit is now the first step rather than a note beside the verdict, and it carries a rule: **no verdict without a path or a count from this project.** Four questions run in order and stop at the first one that cannot be answered: where does it hurt here, where would it fire (paths and counts, never categories), who would run it, and what does it cost here. "Added value" must now restate that evidence instead of accepting the candidate's own marketing.

  The other five, each traced to a real failure. Fetching a README from `main` assessed a version nobody installs, because the repo's default branch was a working branch and `main` trailed it by a release: the input step now resolves the default branch, pins the HEAD SHA, and diffs any local install against it. Overlap was checked by name only, so a tool already inside the project under a different name read as new: it is now checked by derivation, by grepping the candidate's distinctive word lists, examples and rule numbering against the repo. Scope was absent although it decided two verdicts here, so a table now separates value that hangs on the repo, on the person, and on a task that ends. Licence was one noun in "what it is", and now says to follow the chain past the `LICENSE` file, because packaged work carries terms the wrapper does not restate. A candidate that delegated half its job to a companion was judged as a whole thing, so the skill asks for the missing half first.

- **A verdict is now recorded, not just spoken.** A new section says to write it where the project keeps decisions, with the reason next to an Ignore rather than the verdict alone: "we looked at this and said no" is worth nothing six months on, while "this is the same material as X, already in two of our files" stops the next person re-adopting it. In ai-kit that means `standards/external/VETTING.md` for adoptions and `standards/external/plugins-excluded.json` for Ignores. In a project with no such place the skill says so and proposes one instead of inventing a file nobody will read.

  Two eval fixtures cover the new behaviour: a synthetic candidate that trips all six failures at once, and an evidence expect added to the existing one.

## 1.51.0 — 2026-08-20

### Added

- **`docs-diataxis` rule** (on-demand) — pick the document mode before writing. Two questions place a document in one of four modes: tutorial teaches by building, how-to solves a problem for someone competent, reference describes and nothing else, explanation gives the why and is the only mode where opinion belongs. The rule then forbids mixing them: no reference table inside a tutorial, no hand-holding inside reference, no argument inside a how-to. Split and link instead. It covers structure only and points at `writing-style.mini.md` for sentence-level style and `/ai:copywriter` for the full editor. Adapted from [Diátaxis](https://diataxis.fr) by Daniele Procida. Rules 33 → 34.

  This is the one layer that survived a review of two writing skills offered for adoption. Both are now recorded in `plugins-excluded.json` as Ignore, with the derivation written down so the next session does not rediscover it. `technical-writing` stacks four layers, three of which restate `writing-style` and the 39 copywriter patterns down to the same examples; it also delegates its slop catalogue to a skill ai-kit does not have. `unslop` is Ignored for a stronger reason: it was already inside ai-kit twice. Its patterns 1 to 25 share the Wikipedia lineage of copywriter §1-33, and its 14, 26, 27, 28, 30 and 31 are the source of `writing-style` rules 1 to 6 and of copywriter §34-39, down to the same jargon list and the same plain-word list.

### Fixed

- **Patterns 34 to 39 shipped undocumented in v1.50.0.** A parallel session added six ai-kit-original plain-speech patterns to `/ai:copywriter` (colon connectors, abstract metaphor nouns, feeling words in place of a mechanism, dense sentences, adverbs propping up weak verbs, fancy synonyms) with the provenance table split correctly between the CC BY-SA §1-33 set and the MIT additions. They were in the working tree when the release commit staged the whole file. The v1.50.0 changelog entry now covers them.

- **`writing-style` credits its source.** Its jargon list (substrate, wedge, north star, flywheel) and plain-word list (utilize, facilitate, numerous) come from the `unslop` skill, and the lineage runs back to Wikipedia's Signs of AI writing. The rule landed without any of that. It also lost a correct count to a wrong correction: "39-pattern editor" was changed to 33 on the assumption it confused patterns with skills, when the skill did have 39 by then. Both restored.

- **The Dutch landing eval fixture carried a transcription error.** It presented `01 — Waarom Acme Hub` as copy from a real page and asserted the audit catches em dashes in the section eyebrows. The page uses a middot, and every em dash in those components sits in a code comment. The fixture now uses the middot and asserts that a middot must not be flagged as an em dash. Em-dash coverage moved to the synthetic `dutch-tells.md` prompt, which can carry one honestly.

## 1.50.0 — 2026-08-19

### Added

- **`copy-nl` rule** (on-demand) — the Dutch half of the humanizer. `/ai:copywriter`'s 33 patterns come from English Wikipedia: the method transfers to Dutch, the word lists do not. About 30 Dutch tells across vocabulary (daarnaast, bovendien, middels, naadloos), constructions (naamwoordstijl, "niet alleen X maar ook Y", "of het nu gaat om"), openers and closers ("In de wereld van", "Kortom"), and punctuation, each mapped onto the English section number so a finding reads the same in either language. Scope is deliberately narrow: language facts only. Register (je/u), brand-banned words and tone are positioning choices, and a rule that decided them would impose one register on every repo. Those live in the project's copy-context instead. Rules 31 → 33.

- **Six new humanizer patterns in `/ai:copywriter`** (§34-39) — plain-speech checks that catch text which passes all 33 Wikipedia-derived patterns and still reads machine-written: colons used as mid-sentence connectors, abstract metaphor nouns (substrate, wedge, flywheel), feeling words standing in for a mechanism, dense sentences, adverbs propping up weak verbs, and fancy synonyms for plain words. These are ai-kit originals under MIT; the CC BY-SA 4.0 carve-out stays scoped to §1-33, and the provenance table in `SKILL.md` records the split. The same six back `writing-style` rules 1 to 6, deliberately: the rule is the always-on floor, the skill is the full editor.

- **`writing-style` rule** (always-on, universal) — a prose floor for everything the agent emits, not only text a user asks it to write: commit bodies, PR descriptions, issue text, docs, release notes. No em dashes, plain word over jargon noun, name the mechanism rather than the feeling, cut the adverb or give the number. It scopes itself against caveman ("compression modes set their own register; this rule still governs word choice"), so the two compose rather than fight.

- **`/ai:copywriter` now reads project context.** A new ai-kit-owned block, marked as such and separate from the vendored body, teaches the skill to read `.agents/memory/project/copy-context.md` before its intake and skip every question that file already answers. After a full intake it offers to persist the answers, writing both the memory file and its `MEMORY.md` index line, and creating the memory tree when the project has none. It never writes either file unasked. Dutch is judged from the text in front of it rather than from project configuration, so `copy-nl` also loads on a first run where no copy-context exists yet; `detect-tooling.sh` emits no language axis, so there is nothing to detect against.

  Proven on a real repo before shipping. A cold intake against the hub app's landing page produced a copy-context whose value was mostly in what it refused: asked twice to invent a build-time number and customer quotes, the skill declined both, and the detour produced better material than the invention would have. The number came out of git instead (23 working days for one connector, measured across 1040 commits, with the caveat that the window includes maintenance), and the customer voice was replaced by founder voice sourced from artefacts the repo already contained. The intake also surfaced two claims on the live site with no coverage behind them.

- **New eval fixture** `copywriter/dutch-tells.md` asserts the Dutch path end to end: that `copy-nl` loads unprompted, that specific tells are caught and mapped to a section number, and that the skill declines to decide je/u.

### Fixed

- **Count guard missed the Cursor manifest.** `workflow/.cursor-plugin/plugin.json` carries a skill count in its description that no surface in `bin/count-primitives.sh` was watching, so it drifted silently while every tracked surface stayed correct. Now tracked for both skills and commands.

## 1.49.0 — 2026-08-19

### Added

- **`/ai:copywriter` skill** (vendored) — a reader-first copywriter plus a humanizer, in one skill. The copywriter side interviews for the ICP, the category and the story before writing, then delivers variants across angles for headlines, short descriptions, microcopy, error messages, empty states, subject lines, LinkedIn posts and strategic blog posts, and picks one with the reason tied to the reader's feeling. The humanizer side detects and fixes 33 AI-writing patterns (promotional language, false ranges, rule of three, negative parallelisms, em dash overuse, copula avoidance, and the rest). It refuses to invent product facts: when the strongest line needs a number or a partner name, it asks instead of filling the gap. Skills 38 → 39.

  Vendored from [mikiarlo3/ai-copywriter](https://github.com/mikiarlo3/ai-copywriter) at `08b53b1a`, not recommended as an external install, because ai-kit will extend it: the 33 patterns derive from **English** Wikipedia, so Dutch AI-tells ("daarnaast", "bovendien", "het is belangrijk om te vermelden") are not covered yet. A native NL pattern layer and a per-project copy-context are the planned follow-ups. For the same reason it is **not** in `plugins.json` — vendoring and recommending the upstream install would double-bundle.

  **Licence carve-out.** This one file is not covered by ai-kit's repo-wide MIT. The humanizer patterns come from [Wikipedia: Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing) (CC BY-SA 4.0) via [blader/humanizer](https://github.com/blader/humanizer) (MIT, © 2025 Siqi Chen) and mikiarlo3/ai-copywriter (MIT, © 2026 Mickey Haslavsky). The attribution block at the foot of `SKILL.md` must travel with any copy. The rest of ai-kit stays MIT.

  Vetted against all eight `VETTING.md` criteria before landing. Two findings worth carrying forward: upstream's default branch is an agent working branch (`claude/humanizer-copywriting-skill-u5x4vd`) with `main` trailing it by a release, so the SHA is pinned rather than the branch; and a skillspector static scan returned five findings that were **all five false positives**, matching example prose and MIT warranty boilerplate rather than instructions. That last one is evidence against wiring skillspector's static mode as a CI gate over ai-kit's own Markdown skills.

### Fixed

- **Count guard missed the Cursor manifest.** `workflow/.cursor-plugin/plugin.json` carries a skill count in its description, but no surface in `bin/count-primitives.sh` was watching it, so it silently drifted while every tracked surface stayed correct. Now tracked for both skills and commands.

## 1.48.0 — 2026-07-11

### Added

- **`pre-write-discipline` rule** (universal, always-on) — four gates before the first `Edit`/`Write` of any change ≥ 10 LOC or new file: state assumptions, minimum diff, surgical scope, verifiable goal. Plus the anti-patterns each gate blocks (speculative flags, single-implementation abstractions, error handling for impossible states, drive-by "improvements", comments restating the code) and a trivial-task escape hatch. ai-kit has run these four rules in its **own** `CLAUDE.md` since the first release and never shipped them: the rules catalog covered how an agent should *read* (`context-discipline`) but not how it should *write*. Downstream `/ai:setup` projects now get both. Adapted from [andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills) (Karpathy's observations on LLM coding pitfalls); rules 30 → 31.

## 1.47.1 — 2026-07-11

### Fixed

- **`graph-fresh` misread `built_at_commit`.** graphify only rewrites `graph.json` when the AST topology actually moves, and strips `built_at_commit` before that comparison (`watch.py`). The stamp means *"the commit at which graph content last changed"*, not *"the commit the graph has seen"*. v1.47.0 read it as the latter, so a commit touching only config, docs, or comments warned forever — and the `graphify update .` it recommended could never clear the warning. Git drift is now treated as a **candidate, not proof**: on a TTY the check offers to run the free `graphify update .`, and if graphify reports no topology change the graph already matched the code — that HEAD is recorded in `graphify-out/.ai-kit-graph-verified` so it stops nagging. Under `--no-prompt` / CI it stays strictly report-only.
- **`companions.json` pointed graphify at a repo that does not exist** (`github.com/yusufkaracaburun/graphify`). The real upstream is [`Graphify-Labs/graphify`](https://github.com/Graphify-Labs/graphify) (MIT); the PyPI package is `graphifyy` (double y) while the `graphify` name is being reclaimed upstream. A false provenance claim in our own catalog is exactly the marketing-parity failure `VETTING.md` exists to catch.
- **`post_install_command` recommended a paid command.** It was a full `graphify .`, which runs the LLM extractor and costs real money ($0.05 on a mid-size repo). The routine refresh is `graphify update .` — AST-only and free.

## 1.47.0 — 2026-07-11

### Added

- **`/ai:docs-sync` → `graph-fresh`** — detects a stale graphify knowledge graph. graphify stamps `built_at_commit` into `graphify-out/graph.json`; ai-kit now compares it to `HEAD` and counts the files changed since (excluding `graphify-out/` itself). A stale graph is worse than no graph: `CLAUDE.md` and the search-delegation hook both route the agent to `graphify query` instead of grep, so it answers from a map of code that has already moved. Warns on drift, on an unreachable `built_at_commit` (rebased/squashed away), and on a graph with no stamp. Skips silently when there is no `graphify-out/` or the project is not a git repo. Report-only — never runs `graphify update` for you. New: `bin/ai-kit-docs-sync-graph-fresh.sh`, `--skip-graph-fresh`, 21 test assertions.

### Changed

- **`standards/external/plugins-excluded.json`** — `openwiki` (langchain-ai/openwiki) recorded as **Ignore**. Ignored on category, not trust: its code mode duplicates graphify (and is a strict downgrade — LLM-written prose bakes hallucination to disk where graphify is AST-derived, deterministic and free), its personal mode duplicates llm-wiki. Its one genuinely reusable idea — anchoring a generated artifact to a git head so staleness is computable — needed no adoption; it shipped as `graph-fresh` above.

## 1.46.0 — 2026-07-11

Context-budget release. The theme: ai-kit already *said* the right things about context discipline, in a universal always-on rule — and the agent skipped them under pressure, because a rule is prose. This moves the load-bearing parts into layers the model cannot skip, and corrects a piece of guidance that was actively teaching the expensive habit.

### Added

- **`search-delegation-check.sh` hook (Tier A, auto-wired).** `PreToolUse(Bash|Grep|Glob)` — fires **only on repo-wide sweeps** (a Bash `grep`/`rg`/`find`, or a `Grep`/`Glob` with no `path` to narrow it) and points the agent at the cheaper route: `graphify query` when `graphify-out/graph.json` exists, otherwise a sub-agent (`Explore`, `ai:explore`, `cavecrew-investigator`) so the raw output lands in the sub-agent's context instead of the main one. A `Grep` already scoped to a directory stays silent — without that distinction the nudge would fire on all 20-30 `Grep` calls in a session and cost more context than it saves. New setup Branch 2d; applied without asking (ai-kit's own primitive, advisory `additionalContext` only, blast radius stops at the project). Applier: `bin/apply-search-delegation-hook.sh`, which **replaces** the older graphify-only nudge rather than stacking a second hook beside it.
- **caveman as a universal companion (Tier A, auto-prompted).** New setup Branch 2e, cloned from the Branch 2c universal-MCP pattern: catalog-driven, prompt-per-candidate, outcome recorded in the marker, never re-asked. `bin/apply-caveman.sh` adds the marketplace, installs the plugin via the official `claude plugin` CLI, and writes caveman's own `defaultMode` so the mode is explicit instead of resting on its built-in fallback. Supports `--status`, `--dedupe-only`, `--uninstall`, `--mode`.
- **Duplicate-hook guard for caveman.** caveman's standalone installer (`bin/install.js --with-hooks`) copies its hooks into `~/.claude/hooks/` **and** writes them into `~/.claude/settings.json` — but the plugin manifest already declares the same `SessionStart` + `UserPromptSubmit` hooks. A machine that ran both fires every caveman hook twice per event. `apply-caveman.sh` detects this and strips the standalone copies (backing settings.json up first), leaving the plugin manifest as the single source. It refuses to strip when the plugin is *not* enabled, since that would disable caveman outright.
- Marker fields `branches.universal_companions_prompted` (accumulating, union-merged like `universal_mcps_prompted`) and `branches.search_delegation_hook`.

### Changed

- **`context-discipline` now distinguishes three ways to shrink context, not one.** The old "Stop and hand off" bullet pointed at `/ai:checkpoint` → `/clear` for every situation, which taught the most expensive cycle available as the default. Now: `/compact` mid-task (the default), checkpoint→clear→resume only when the context is *polluted* with junk a summary would carry forward, and a full checkpoint only at a real break (session end, pause, topic switch). The "delegate wide exploration" bullet names the sub-agents that actually exist and clarifies that a scoped `grep` is fine — the rule is about sweeps.
- **caveman doctrine: "never a default" → "never *silent*".** Five places said caveman must never be enabled by default. It is now auto-prompted with default yes, and every offer states the machine-wide blast radius: activation changes the agent's output style in *every* repo on the machine, not just the target. ai-kit still vendors nothing — the plugin installs from its own marketplace via the official CLI.
- `README.md`, `docs/mental-model.md`, `docs/diagrams.md` updated for both.

### Fixed

- **`/ai:checkpoint --mid-session` no longer claims to do something it does not.** Its description promised "compact in place without `/clear`", but the flag only writes a memo — the context does not shrink. A user who read that and kept working sat in a context that never got smaller. The flag now says so plainly and points at `/compact`, which is what actually frees context.
- `standards/external/companions.json` pointed caveman's upstream at `yusufkaracaburun/caveman`; the real marketplace is `JuliusBrussee/caveman` (which the glue template already had right).

### Removed

- `context/templates/companions/graphify-hook.json`. The search-delegation hook supersedes it — one hook that switches message on graphify's presence, instead of two overlapping ones.

## 1.45.0 — 2026-07-10

### Added
- `test-suite-stop-gate` hook recipe in `standards/external/hooks-patterns.json` — Stop-event gate that blocks turn end while the project test suite fails; failures feed back (exit 2 + stderr) so the agent fixes before finishing. Recipe mandates a `stop_hook_active` loop-guard, clean-tree skip, a green-hash cache so an unchanged tree never re-runs the suite, and a measured-runtime bar (~60s) before wiring. Complements the per-edit `jest/pytest/vitest-related` hooks with a turn-level green gate.

## 1.44.1 — 2026-07-10

### Fixed

- **context-lean no longer warns on Boost-managed files.** Laravel Boost writes `AGENTS.md` as one wholesale `<laravel-boost-guidelines>` block — not user-curatable, so a size warning there is a permanent false positive (−5 on every hygiene run) that can only be silenced by disabling Boost. The check now detects the Boost wrapper on line 1 and emits a note instead of a warning; files with user content above a Boost block still warn. Found in the field on the hub app within an hour of the v1.44.0 release.

### Notes

Suite: 929 passed / 0 failed (+2 new asserts).

## 1.44.0 — 2026-07-10

### Added

- **`/ai:hygiene` section 6: context-lean.** Root `CLAUDE.md` / `AGENTS.md` load at the start of every session — a fixed token tax before the first prompt, and past ~200 lines they reduce adherence rather than help. The new `ai-kit-context-lean.sh` warns (−5 score) when either file exceeds 200 lines and prescribes the curation fix: directory-specific notes → `<subdir>/CLAUDE.md`, stack conventions → path-scoped rules, multi-step procedures → a skill. Skips silently when neither file exists. Opt out per run with `--skip-context-lean`.
- **`context-discipline` rule: always-loaded files bullet.** Curation beats compression — content moved out of the always-loaded path costs zero tokens per session, while compressing it in place still pays the tax every start.

### Notes

Pattern adopted from a community article on the CLAUDE.md context tax, assessed via `/ai:should-i-use` (verdict: adopt as pattern, narrow slice). Suite: 927 passed / 0 failed (+15 new).

## 1.43.2 — 2026-07-09

### Added

- **`docs/diagrams.md`** — mermaid views of the kit: a wiring diagram (source → distribution → host, per primitive) and a runtime diagram (one turn: skill routing, subagent delegation vs. Cursor's inline fallback, `PreToolUse`/`PostToolUse` hook events). `docs/architecture.md` now points at it instead of carrying a second, drift-prone ASCII copy.

### Fixed

- **Primitive-count guard (#90) had holes.** `count-primitives.sh --check` verified README's rule and command counts but never its skill count, and matched none of its table cells. README had advertised 27 skills and 8 slash commands since v1.12.0 with CI green; the real numbers are 38 and 11. Added patterns for the table cells, the prose skill count, and `docs/diagrams.md`.
- **`count-primitives.sh` stale-match hint mis-parsed its own patterns.** The pattern was fed to `grep -nE` without escaping, so a literal `|` read as alternation and `(SKILL.md)` as a capture group. Escape ERE metacharacters before placeholder substitution.
- **`tests/bin/run-all.sh` ignored `JOBS`.** It set the variable, printed it in the summary, and launched all 36 cases at once. The 500ms wall-clock assertion in `docs-sync-nudge` failed under contention the runner itself created, and `--serial` was a no-op (157s vs 156s, identical failure). Fan-out is now throttled on `jobs -pr`, portable to bash 3.2.
- **`run-all.sh` under-counted passes on failing cases.** It matched `PASS: N` only, so a case ending in `FAIL: 1 passed: 22` reported `pass=0`.
- **`docs-sync-repo-hygiene` fixture could not survive a clean checkout.** It depends on an empty directory — untrackable by git, and deleted by the test's own confirm-fix path. The case now creates it during setup.

### Notes

Patch release: documentation, count-guard coverage, and test-harness correctness. No skill, scorer, or schema change. The full suite now reports 912 passed / 0 failed; before this cut it was 847 passed / 4 failed on master.

## 1.43.1 — 2026-06-23

### Changed

- **`plugins-excluded.json` +1: `codebase-memory-mcp`** (DeusData/codebase-memory-mcp, MIT). should-i-use verdict **Ignore**: a tree-sitter + Hybrid-LSP code-intelligence MCP that is an *alternative* to graphify (ai-kit's knowledge-graph/input companion), not complementary — its own README calls itself "similar in spirit to graphify's graphify-out/". Two knowledge-graph tools = double-bundle noise; also runs against ADR-0006 (ai-kit deliberately dropped MCP, stays pure Bash+Markdown). Whether it should *replace* graphify is a deliberate spike, not a catalog add — tracked in #109.

### Notes

Patch release: marketplace was stranded at v1.40.0 (3 releases behind); this cut captures the untagged `codebase-memory-mcp` ledger commit so the marketplace can advance to a tag that includes all of master. Data-only (catalog ledger); no scorer/skill/schema change.

## 1.43.0 — 2026-06-22

### Added

- **`recommend-tools` surfaces deliberate exclusions** — new Phase 2b reads `standards/external/plugins-excluded.json` and lists every excluded tool (name + one-line reason) as a "considered, not adopted" curation boundary. Closes the gap where the ecosystem audit's `KEEP-EXTERNAL` path only fired for *already-installed* tools, so a fresh project never learned what ai-kit deliberately rejected. `/ai:setup` Branch 14 points at the behavior; surfaced in the recommend-tools output contract.

### Changed

- **`plugins-excluded.json` +1: `designlang`** (Manavarya09/design-extract). should-i-use verdict **Ignore**: a live-DOM design-system *extraction* tool that ships an MCP server (structurally mcp-bucket-eligible) but optimizes none of the companion catalog's AI-loop dimensions, fails the promotion-quorum bar (single-maintainer, v12.x high-churn, sponsor-affiliate README → preview-only), and is one-shot task tooling, not durable per-project infra. Same out-of-scope bucket as `taste-skill`. Direct-install pointer kept in the entry's `alternative`.

### Notes

LEAN: catalog data + SKILL.md prose only; no scorer/script/schema change. `audit-setup-symmetry` green; standards mirror identical.

## 1.42.0 — 2026-06-14

### Added

- **shadcn MCP recommendation** (closes #102) — `standards/external/mcp-servers.json` gains a `shadcn` entry keyed on the existing `shadcn` framework signal (a `components.json` with the shadcn schema). `/ai:recommend-tools` now surfaces it for any shadcn project with install paths (`npx shadcn@latest mcp init --client claude` for project scope; `claude mcp add --scope user shadcn -- npx shadcn@latest mcp` for monorepos) + scope guidance (one components.json → project, several → user). Commands verified against shadcn docs.
- **`pre-write-gate` hook recipe** (closes #101) — `standards/external/hooks-patterns.json` gains a universal `PreToolUse` (Edit|Write|MultiEdit) hook recommendation that surfaces the 4-principle pre-write checklist (assumptions · minimum · surgical · verifiable) as non-blocking context before edits. Closes the gap where auto-loaded CLAUDE.md rules are present but never gated at edit time — an enforcement layer that holds regardless of which skill is active. Opt-in via `/ai:recommend-tools` (ai-kit recommends, never auto-wires).

### Changed

- **`/ai:checkpoint` housekeeping** (closes #103) — the end-of-checkpoint hygiene/docs-sync nudge becomes an inline run. Default is **report-only**: it runs `/ai:hygiene` + `/ai:docs-sync` (same applicability gates), embeds a `## Housekeeping` section (score + per-check summary + Applied/Needs-approval split) in the memo, and mutates nothing. `--also-housekeeping` additionally auto-applies the safe idempotent fixes (MEMORY.md dead-links, empty-dir rmdir, finished-work branch cleanup); risky items are never auto-applied. `--skip-housekeeping` falls back to the old cheap nudge. (Default kept non-mutating by design — a memo command should not change branches/files unprompted.)

### Docs

- Cite Addy Osmani's *Loop Engineering* as external validation in `docs/spikes/aikit-autonomous-ralph.md` (closes #107) — new `## External validation` section maps the essay's six primitives 1:1 onto ai-kit/CC-harness surfaces and ties its "comprehension debt / cognitive surrender" framing to the spike's trust model.

### Notes

LEAN: #101/#102 are catalog data only (no scorer code); #103/#107 are SKILL.md / doc prose. Regression asserts added for shadcn (#102) and pre-write-gate (#101). Full suite 912 passed / 0 failed.

## 1.41.2 — 2026-06-14

### Fixed

- ai-kit's own `/ai:docs-sync` now reports **0 dead links** on the repo (was 28). Root causes, all fixed:
  - **5 real cross-reference bugs** in canonical skills — `grill-me`, `improve-codebase-architecture`, `setup` linked siblings as `../ai:<skill>/SKILL.md`, but the directories are `<skill>` (no `ai:` prefix). Stripped the prefix; all targets resolve.
  - **Dead-link checker matched links inside inline code spans** — link-syntax examples written as inline code (in CHANGELOG, the docs-sync/commands SKILLs) were flagged as navigable. Now a link is skipped only when the whole match sits inside a backtick span; a link whose *label* is inline-code stays checked (`bin/ai-kit-docs-sync-dead-links.sh`).
  - **`.docs-sync-ignore` path-prefix entries were broken** (`bin/lib/docs-sync-excludes.sh`): the `${line#**/}` glob collapsed `tests/fixtures` → basename `fixtures` (would prune canonical `standards/`), and `awk -v` choked on the newline-joined prefix list (silently dropped every file). Both fixed — `**/` strip now guarded to literal prefixes; prefix filter rewritten in pure bash.
- Added repo `.docs-sync-ignore` excluding non-authored / duplicate trees from ai-kit's self-scan: `.agents/` (third-party installed skills), `tests/fixtures/` (intentional broken links), the synced `workflow/standards` + `workflow/context` mirrors (canonical copies are scanned), and the frozen `docs/roadmap-archive.md`.
- Regression: inline-code-span fixture + assert in the docs-sync test. Full suite 910 passed / 0 failed.

## 1.41.1 — 2026-06-14

### Fixed

- `emit-rules.sh` no longer emits dead cross-reference links (closes #105). "See also" links in `standards/rules/*.mini.md` used `.mini.md`/`.nano.md` suffixes and `../` depths that 404 in the flat emitted layout (`.claude/rules/<name>.md`, `.cursor/rules/<name>.mdc`) — 27 broken links that ai-kit's own `/ai:docs-sync` flagged. New `_emitter_body` (shared lib) rewrites each link against the set of rules actually emitted this run (`$AIKIT_EMITTED_RULES`): a link to an emitted rule → flat `./<name>.<ext>` sibling (ext-aware: `md` for Claude Code, `mdc` for Cursor), filename-style labels de-suffixed; everything else (non-emitted rule, skill, external doc) → unlinked, label text kept. Emitted output now passes the dead-link check (0 broken). Regression: 3 asserts in `tests/bin/cases/bootstrap-emit.sh`.

## 1.41.0 — 2026-06-14

### Added

- `recommend-tools` plugin catalog: `ui-ux-pro-max` (`standards/external/plugins.json`, category `design`) — surfaced for frontend stacks alongside `frontend-design` / `lazyweb`. Genuinely additive: priority-ranked, `--domain`-queryable design-rule database + shadcn MCP (structured token/pattern output, not just critique). Marketplace-clean (`/plugin install ui-ux-pro-max@ui-ux-pro-max-skill`); single-source → surfaced, never default-recommended.

### Changed

- Decision-ledger discipline: `/ai:should-i-use` Ignore verdicts on catalog-eligible tools are now recorded in `standards/external/plugins-excluded.json` instead of evaporating into chat. First entry: `taste-skill` (Leonxlnx/taste-skill) — Ignore (overlaps existing design entries + ui-ux-pro-max; `npx skills add` install doesn't fit the plugin schema; motion/image-board *generation* is out of scope for durable per-project infra).

### Notes

LEAN scope: data-only — two `standards/external/*.json` entries + plugin-copy sync (`bin/sync-plugin-standards.sh`). No scorer/skill code touched. uupm cleared a VETTING.md parity pass with one caveat recorded in its catalog `value`: upstream count claims drift across its own manifests (styles 50+/67, stacks 10/15; README "161 reasoning rules" vs manifest "161 palettes") — capability verified on disk, specific counts treated as advisory.

## 1.40.0 — 2026-05-29

### Added

- `/ai:exploratory-test` skill (closes #97) — captures a long human-driven UI/UX manual review session and bundles findings into one clean parent GH issue per scope. Tester emits 50-100+ free-form findings across roles/apps/pages; skill acks each with one short line (`#N [scope] <one-line>. Gelogd.`), tracks scope-shifts silently, and on end-trigger (`klaar` / `bundel naar github` / EN equivalents) normalizes into an overview table + per-finding repro/expected/actual + cross-references cluster + open-questions section, then creates one parent issue per scope via `gh issue create`. Defaults: capture-only (no diagnose during flow), free-form (no strict template), per-scope bundling (new host → new parent), NL acks (with `--lang en` flag for English). Hands off to `/ai:triage` or `/ai:to-issues` for phase-2. Sibling to `/ai:review` (static-code review) but for human-driven UI/UX review.
- Eval fixture: `tests/eval/prompts/exploratory-test/multi-role-bundle.md` — multi-role / multi-host capture scenario with 9 expectations covering ack format, scope-tracking, label detection, parent-per-scope, body structure, and phase-2 hand-off.

### Notes

LEAN scope: SKILL.md + eval fixture only. No new bin/helpers — the skill is conversational, not deterministic. Defaults come from a proven manual run (two app issues, 2026-05-28, 89 findings across 4 roles on 2 hosts). Skill count: 37 → 38.

## 1.39.0 — 2026-05-29

### Added

- Self-host PaaS advisory (closes #20) — Coolify-only v1:
  - `bin/detect-tooling.sh` emits new `deploy` block: `shape` (`serverless` / `self-host` / `mixed` / `unknown`), `serverless_markers`, `self_host_markers`, `coolify_detected`. Serverless markers: `vercel.json`, `netlify.toml`, `wrangler.{toml,jsonc,json}`, `serverless.{yml,yaml}`, SAM templates. Self-host markers: `Dockerfile` + compose pair, or any `.coolify/` / `coolify.{json,yml,yaml}` marker.
  - New catalog `standards/external/paas.json` — Coolify entry (AGPL-3.0, UI-driven, single-host or multi-server). Trade-offs vs Dokku/Caprover/Kamal documented inline. Dokku, Caprover, Kamal deferred to follow-up issues — catalog grows from real adoption signal, not speculation.
  - `bin/recommend-tools.sh` gains `--kind paas`; scorer (`bin/lib/recommend-tools-lib.sh`) honours new `deploy_shape` + `env` signal types.
  - Companion MCP recommendation: Coolify MCP server entry added to `mcp-servers.json` (gated on the same `deploy_shape=self-host` + marker + `COOLIFY_*` env signals). Second-order: pick PaaS first, then optionally wire MCP.
  - `recommend-tools/SKILL.md` + `setup/SKILL.md` Branch 14 wire the new surface; preview-then-confirm trust model — ai-kit never writes Docker/server config without explicit approval.
- Tests: 10 new asserts across `tests/bin/cases/detect.sh` (deploy_shape detection across 5 fixtures + JSON surface) and `tests/bin/cases/recommend.sh` (PaaS scoring on self-host / serverless / `.coolify` marker / `COOLIFY_API_KEY` env). `audit-setup-symmetry.sh` validates paas.json wiring path automatically (no edit needed — generic catalog detection).

### Notes

LEAN scope: Coolify only. Dokku/Caprover/Kamal deferred per the principle that the catalog should grow from validated adoption (the user runs Coolify in production via the portal app, hence v1). The `env` signal type added to the scorer is generic — usable by any future catalog entry.

## 1.38.0 — 2026-05-29

### Added

- `/ai:docs-sync` repo-hygiene + dead-links now honour project-local excludes (closes #98, closes #100):
  - Built-in defaults extended with `.pnpm-store`, `phpunit-storage`, `.archive`, `_originals`, `test-results`, `playwright-report`, `.vite-temp`, `coverage`, `.nyc_output`.
  - Active git worktrees (`git worktree list`) are auto-excluded — broken relative paths inside `.agents/worktrees/feat-x/...` stop drowning real findings. Only fires when the project path is the toplevel of its own git repo (no false-positives inside fixtures).
  - New `.docs-sync-ignore` file at repo root (gitignore-style subset): basenames without `/` extend the prune list; entries with `/` extend the path-prefix excludes. Comments + blank lines OK.
- `/ai:recommend-tools` now writes the graphify rule block to **both** `AGENTS.md` and `CLAUDE.md` when `.claude/` is present (closes #99). Prefers `graphify claude install` when the CLI is available; otherwise appends a fenced `<!-- ai-kit:graphify -->` block to `CLAUDE.md`. Auto-loading was the missing half — Claude Code only auto-reads `CLAUDE.md`.

### Removed

- `/ai:handoff` skill (stub since v1.35.0; was scheduled for v1.36.0, slipped). Use `/ai:checkpoint --to tmp` for transfer briefings. Refs cleaned from `docs/mental-model.md`, `docs/eval.md`, and `workflow/context/templates/AGENTS.md.template`. ADR-0009 retained as historical record.

### Notes

LEAN scope: shared exclude logic lives in `bin/lib/docs-sync-excludes.sh`, sourced by both scanners. No new flags, no JSON mode, no per-section opt-out. Test cases added: extra-default-excludes, docs-sync-ignore, git-worktree-exclude. Skill count: 38 → 37.

## 1.37.0 — 2026-05-27

### Added

- `/ai:hygiene` now always prints a `Score: N/100` install-quality grade at the end of the run — even on a fully clean repo (then it just shows "Score: 100/100" with no recipe). When below 100, a ranked "To reach 100:" recipe lists each non-clean section sorted blocker-first with the exact standalone script path to re-run for full detail. Rubric: start at 100, each blocker section −20, each warning section −5, clean 0; floor at 0.

### Notes

LEAN scope: scoring layer lives entirely in `bin/ai-kit-hygiene.sh`. No new flags, no JSON mode, no opt-out. Per-section name + exit code were already captured for the summary block — the scoring loop just sums them. Test (`tests/bin/cases/hygiene.sh`) covers fully-skipped-run-scores-100, real-run-format, and recipe-block-only-when-below-100.

## 1.36.0 — 2026-05-27

### Added

- `/ai:dedupe` Surface 5 now auto-inlines the per-item ecosystem-audit verdict table directly under its section header when `divergent > 0`. No more copying an absolute path and re-running `ai-kit-audit-ecosystem.sh` manually. EXCLUDED count is still surfaced separately above the table. (Closes #86.)
- `docs/auto-classifier-boundaries.md` — names the CC auto-mode classifier boundaries that ai-kit release flows hit (`~/.claude/**` writes; `claude plugin uninstall/install`), the tmpdir-clone workaround, and the "surface the user-runnable command" pattern. Cross-linked from `docs/troubleshooting.md`. (Closes #87.)

### Changed

- `bin/release.sh` tail replaces the one-line "Downstream" hint with an explicit numbered checklist for the user-runnable steps (`/plugin marketplace update`, `/plugin uninstall ai && /plugin install ai@yusufkaracaburun`, `/ai:upgrade` in downstream projects) — these can't run agent-side because the classifier blocks plugin lifecycle commands.
- `workflow/commands/dedupe.md` notes the new auto-inline behaviour so the summariser knows the verdict table is already on screen.

### Notes

`bin/release.sh --bump-marketplace` already encapsulated the tmpdir-clone pattern. This release is documentation + user-facing surfacing — no new primitive needed, the gap was the missing escape-hatch doc + the missing handoff postscript.

## Unreleased

## 1.35.0 — 2026-05-27

### Changed

- **Merged `/ai:handoff` into `/ai:checkpoint` (closes #91, ADR-0009).** One
  skill, one trigger, destination is an argument:
  - `/ai:checkpoint` (default `--to memory`) → same-project, same-machine
    resume; writes to auto-memory; pairs with `/ai:resume`.
  - `/ai:checkpoint --to tmp` → transfer briefing in `$TMPDIR` for another
    agent, machine, or teammate; redaction always-on.
  - `--mid-session` works for either target.
  - `/ai:handoff` slash kept for one release as a deprecation stub
    redirecting to `/ai:checkpoint --to tmp`; removed in v1.36.0.
  - Updated cross-refs in `/ai:resume`, `/ai:onboard`, and
    `standards/rules/context-discipline.mini.md`.
  - Eval prompt `tests/eval/prompts/handoff/mid-migration.md` now targets
    `skill: checkpoint` and asserts `--to tmp` + redaction.
  - Rationale: trigger overlap between the two skills was the actual pain;
    description-sharpening only fixed half. See ADR-0009 for the full
    reasoning and the rejected alternatives.

## 1.34.0 — 2026-05-27

### Changed

- **`/ai:hygiene` repo-skill-hint surfaces both project + framework
  docs-sync (closes #96).** `bin/ai-kit-repo-skill-hint.sh` now sources
  `bin/lib/applicability.sh` and, after listing any project-scoped
  hygiene-style skills under `.agents/skills/`, also surfaces the
  framework `/ai:docs-sync` when applicable (any markdown file present,
  `docs/` exists, or >1 local branch). When both apply, both are listed
  side-by-side with a one-line "use which for what" hint: project skill
  handles repo-specific drift (vocabulary, ADR triggers, status
  tables); framework skill handles universal drift (dead links,
  repo-hygiene, finished-work cleanup). Section stays silent when
  neither source has anything to surface. Tests: 16 asserts cover the
  matrix (both, project-skill-plus-framework, framework-only, neither)
  plus a negative wiring audit confirming the script reuses the
  shared applicability helper instead of duplicating detection.

### Notes

- Out-of-tree follow-up tracked separately: `portal-app/.agents/skills/docs-sync/SKILL.md`
  should be slimmed to drop the three generic checks (dead-links,
  repo-hygiene, finished-work cleanup) now that `/ai:docs-sync` covers
  them framework-side. That PR lands in the portal app repo.

## 1.33.0 — 2026-05-27

### Added

- **/ai:docs-sync nudge wiring across checkpoint / ship / triage (closes
  #95).** New shared helper `bin/lib/applicability.sh` exposes
  `is_docs_sync_applicable` (true if `docs/` exists, or any `*.md` file
  is present, or the repo has >1 local branch) and
  `is_hygiene_applicable` (true if `.ai-kit-setup` marker is present).
  New thin wrapper `bin/ai-kit-docs-sync-nudge.sh [path] --context=...`
  prints a context-headed cross-cue ("Before clear, consider:" /
  "Closing this release? Consider:" / "After closing issues, consider:")
  listing the applicable commands; silent when neither applies. The
  three skill bodies now call the helper and surface its output verbatim
  — they never re-implement the applicability logic, so all surfaces
  stay in sync. Tests: 23 asserts cover the applicability matrix
  (docs/, markdown-only, >1 branch, marker, none, both), the three
  context headers, performance (<500ms wall budget for CI noise; <50ms
  target on a typical repo), and a negative wiring audit confirming no
  skill duplicates the helper logic.

## 1.32.0 — 2026-05-27

### Added

- **`/ai:docs-sync` — finished-work section (closes #94).** Detects
  local merged branches and closable GitHub issues. Default-branch
  detection: `git remote show origin` HEAD, falling back to `master`
  then `main`. Default branch, `HEAD`, and the currently-checked-out
  branch are always excluded from the merged-branch list. Closable
  issues come from a strict `(?<![A-Za-z])(?:closes|fixes|resolves)\s+#(\d+)`
  regex against the bodies of the 50 most recently merged PRs — `addresses #N`,
  `see #N`, and `for #N` are deliberately ignored. Fix flow: local
  branch delete is group-confirmable (`git branch -d` refuses unmerged
  as a safety net); remote-branch-delete (`git push origin --delete`)
  and `gh issue close` are **always individual y/N per item** — no
  `--yes-all` or `--batch` flag exists, by design. Skips cleanly on
  non-git repos, when no default branch can be detected, and when `gh`
  is unauthenticated. Tests: 18 asserts cover default-branch detection,
  current-branch exclusion, strict regex (no fuzzy match), no-batch-flag
  source audit, group-confirm accept path, and `--skip-finished-work`.

## 1.31.0 — 2026-05-27

### Added

- **`/ai:docs-sync` — repo-hygiene section (closes #93).** Three
  mechanical `find`-based sub-checks: empty directories (excludes
  `.git`, `node_modules`, `vendor`, `.tmp`, `dist`, `build`, `.next`,
  `.turbo`, `.cache`), broken symlinks (portable detection — no
  GNU `-xtype l`), and orphan `.agents/skills/<name>/` dirs that
  lack a `SKILL.md`. Empty-dir + broken-symlink fixes are
  group-confirmable behind one `y/N` prompt (rmdir + rm). Orphan
  skill dirs are report-only — never auto-deleted, since the dir
  may be in-progress work. `--skip-repo-hygiene` bypasses the
  section. Tests: 29 asserts cover all #93 acceptance criteria,
  including the no-prompt safety path, the accept path (via
  `AI_KIT_DOCS_SYNC_TEST_AUTO_YES=1` test-only env var), and the
  orphan-skill-dir never-deleted guard.

## 1.30.0 — 2026-05-26

### Added

- **`/ai:docs-sync` — standalone content-drift skill (closes #92).**
  Splits content-drift concerns out of `/ai:hygiene` (which stays focused
  on framework wiring health). New driver `bin/ai-kit-docs-sync.sh` runs
  sectioned checks against the project, exits 0 (clean) or 1 (findings).
  First section: **dead-links** — scans every `*.md` for inline
  `[text](path)` links, verifies relative + repo-absolute targets exist on
  disk, and reports `file:line` + missing path per finding. Code fences,
  image links, HTML `<a href>`, bare URLs, external schemes, and anchor-
  only links are deliberately excluded. Anchor fragments are stripped
  before path-existence check (no anchor validation). SKILL.md locks
  6 non-goals (ADR-trigger detection, TODO-completion, status-table
  drift, persona/PII grep, structure-convention, code-comment-as-doc
  parsing) so v2 scope creep gets bounced. Tests: 30 asserts cover all
  acceptance criteria from #92. Follow-up issues #93 / #94 add repo-
  hygiene + finished-work checks; #95 wires nudge integrations; #96
  teaches `repo-skill-hint` to surface both surfaces.

## 1.29.0 — 2026-05-26

### Changed

- **Split `ai-kit-audit-ecosystem.sh` god-script (closes #89).**
  590-LOC dispatcher refactored into 7 sourced libs under
  `bin/lib/audit-ecosystem/` (common, plugins, marketplaces, skills,
  agents, rules, mcp, render). Slim dispatcher (~170 LOC) now only
  handles argument parsing, self-detection, sourcing, and the
  walk → render → exit sequence. Behaviour preserved — all 27
  audit-ecosystem regression tests still pass.

### Added

- **`bin/count-primitives.sh` — single-source primitive counts
  (closes #90).** Emits canonical counts as JSON (default), one-line
  human-readable (`--human`), or drift-check (`--check`). The
  drift-checker greps user-facing docs (`README.md`,
  `docs/architecture.md`, `docs/install-plugin.md`,
  `docs/mental-model.md`, `ONBOARDING.md`, `plugin.json`) for the
  expected count substrings and fails CI when reality diverges from
  any tracked surface. Wired into `.github/workflows/eval.yml` as the
  third eval step. New regression test case `count-primitives` covers
  all three modes + synthetic drift detection (14 asserts).

## 1.28.1 — 2026-05-26

### Fixed

- **Self-audit P0/P1 fixes.** /ai:audit-architecture on ai-kit itself
  surfaced 9 🟠 findings. Quick wins landed inline:
  - **D5 comment-drift on primitive counts.** README, plugin.json,
    docs/architecture.md, docs/install-plugin.md, docs/mental-model.md,
    ONBOARDING.md all synced to reality: 37 skills · 10 commands ·
    30 canonical rules. Root cause (no single source) tracked in
    [#90](https://github.com/yusufkaracaburun/ai-kit/issues/90).
  - **D5 ADR-0004 misleading after v3.0 rename.** Added a Superseded
    banner; the `aikit-` prefix is no longer required — invocation
    is plugin-scoped as `/ai:<skill>` now.
  - **D8 strict-mode rationale comments** on warning-collector scripts
    (`ai-kit-doctor.sh`, `ai-kit-dedupe.sh`, `ai-kit-audit-ecosystem.sh`)
    explaining why `-e`/`-u` are intentionally omitted.
  - **D4 empty `.planning/`** directory removed.
  - Bigger lifts deferred: god-script split
    ([#89](https://github.com/yusufkaracaburun/ai-kit/issues/89)),
    single-source primitive counts
    ([#90](https://github.com/yusufkaracaburun/ai-kit/issues/90)).

## 1.28.0 — 2026-05-26

### Added

- **`/ai:audit-architecture-shadcn` extension.** New
  `workflow/skills/audit-architecture-shadcn/SKILL.md` adds 6
  shadcn/ui-specific heuristics (S1-S6: `cn()` merge discipline, `cva()`
  variant extension, `forwardRef` contract on primitives, deep-relative
  import-path drift away from declared aliases, cross-primitive coupling
  inside `components/ui/`, `components.json` alias drift). Auto-loads
  alongside the React extension when `components.json` declares the
  `https://ui.shadcn.com/schema.json` schema (detected via the new
  `shadcn` framework key in `bin/lib/detect-lib.sh`).

## 1.27.0 — 2026-05-26

### Changed

- **`autonomous` skill promoted out of SPIKE.** Multiple real-queue
  drains in `ai-kit` and the portal app validated the cold-start /
  fresh-context invariant + `progress.txt` discipline; no contract
  changes versus the spike draft. README "Experimental" row replaced
  by "Automation"; spike doc preserved at
  `docs/spikes/aikit-autonomous-ralph.md` with a PROMOTED banner.

### Added

- **`/ai:audit-architecture-nextjs` extension.** New
  `workflow/skills/audit-architecture-nextjs/SKILL.md` adds Next.js
  App-Router-specific heuristics (server/client boundary, `use server`
  payload safety, RSC streaming + caching, route handler typing,
  middleware scope, `next/image` + `next/font` discipline). Auto-loads
  alongside the React extension via
  `bin/audit-extension-loader.sh` when a `next.config.{js,mjs,ts}` or
  Next dependency is present.

- **CI workflow for eval-suite.** New `.github/workflows/eval.yml`
  runs `tests/bin/eval-structure.sh` and
  `bin/eval-golden.sh --validate-all` as a dedicated job on push to
  `master` and on PRs. Provides external visibility into eval-suite
  health (structural + rubric) and gates regressions before merge.

## 1.26.0 — 2026-05-26

### Added

- **`/ai:hygiene` — memory-audit now scans every typed subdir of
  `.agents/memory/`** (typically `feedback/`, `reference/`, `decisions/`,
  `patterns/`, `project/`), not just `feedback/`. Orphan + stale logic is
  identical per bucket; `README.md` index files are ignored. Output names
  the buckets it scanned so the user sees coverage at a glance.

- **`/ai:hygiene` — repo-skill-hint section.** New
  `bin/ai-kit-repo-skill-hint.sh` lists project-scoped skills under
  `.agents/skills/` whose name or description matches hygiene-style
  triggers (docs-sync, doc-drift, repo-hygiene, housekeep, prune,
  cleanup, audit). The hint points at `/skill-name` instead of
  duplicating repo-specific content in ai-kit. Wired into
  `bin/ai-kit-hygiene.sh` as section 5 with `--skip-repo-skills` flag.
  Report-only; skips silently when no `.agents/skills/` exists.

## 1.25.0 — 2026-05-26

### Added

- **`/ai:hygiene` — memory-audit section.** New `bin/ai-kit-memory-audit.sh`
  scans `.agents/memory/feedback/*.md` for ORPHAN entries (not indexed in
  `.agents/memory/MEMORY.md`) and STALE entries (>90d untouched + 0 refs).
  Wired into `bin/ai-kit-hygiene.sh` as the 4th section with `--skip-memory`
  flag. Report-only; skips silently when no `.agents/memory/feedback/`
  directory exists.

- **`/ai:audit-architecture` per-stack extensions — v1 big-bang** (EPIC
  [#35](https://github.com/yusufkaracaburun/ai-kit/issues/35), ADR-0008).
  The stack-agnostic audit skill now auto-loads stack-specific extensions
  via `bin/audit-extension-loader.sh` whenever a matching framework or
  language is detected.

  Three extensions land in this release, each shipping a triplet (skill +
  rule + helper-script + fixture):

  - **`audit-architecture-laravel`** ([#80](https://github.com/yusufkaracaburun/ai-kit/issues/80))
    — 22 strict heuristics across the 9 audit dimensions. Always-on
    strict mode (severity floor 🟡; API findings L13-L18 floor at 🟠).
    Detects `api-only` vs `full-stack` mode via `routes/api.php` +
    Inertia/Livewire/Blade markers. Helper-script gates Larastan,
    `composer outdated`, `php artisan about`.
  - **`audit-architecture-react`** ([#81](https://github.com/yusufkaracaburun/ai-kit/issues/81))
    — 8 React 19 heuristics, including the RSC server/client boundary
    leak (R6) and React 19-specific server-action typing (R7). Default
    strictness. Helper-script gates ESLint + `tsc --noEmit`. Matches
    `react`, `nextjs`, `remix`.
  - **`audit-architecture-typescript`** ([#82](https://github.com/yusufkaracaburun/ai-kit/issues/82))
    — 8 framework-agnostic language-level heuristics (any-leak,
    as-cast-past-edge, exhaustive-switch, decorator/runtime,
    duplicated-type-alias, unused-type-export, readonly drift,
    overloads-as-discriminated-union). Fires alongside React/Vue/Next
    extensions. Helper-script gates `tsc --noEmit --strict`
    (force-strict regardless of project tsconfig), `ts-prune`, ESLint
    `@typescript-eslint/strict` subset.

  Total v1 surface: 38 new heuristics encoded as `.mini.md` rules. The
  React + TypeScript ownership boundary is enforced by the shared
  `tests/fixtures/audit-react-ts-overlap/` fixture (each finding row
  appears exactly once across `[react]` and `[typescript]` prefixes).

  Flutter extension ([#83](https://github.com/yusufkaracaburun/ai-kit/issues/83))
  is deferred to v2 pending a real Flutter project.

  New env vars:

  - `AI_KIT_AUDIT_NO_EXTEND=1` — skip extension loading entirely; run
    vanilla baseline audit.
  - `AI_KIT_AUDIT_LARAVEL_MODE=api-only|full-stack` — override
    detected mode for the Laravel extension.

  See `docs/adr/0008-audit-architecture-extensions.md` for the twelve
  design decisions frozen during the 2026-05-26 grilling session, and
  `standards/contracts/audit-architecture-extension.contract.md` for
  the contract every future extension must satisfy.

## 1.24.0 — 2026-05-26

### Added

- **Canonical feedback-rules layer** (#30, ADR-0007). New
  `standards/rules/feedback/` subdir under canonical rules, emitted by
  default at `/ai:setup` so every new project inherits cross-project
  workflow / style / tool-gotcha defaults instead of re-discovering
  them per project. v1 set (all `universal: true`):
  `phase-scope-discipline`, `branch-cleanup-after-merge`,
  `deployment-on-demand`, `minimal-comments`, `latest-stable-deps`
  (defers to `project-lifecycle` for production phase),
  `mark-recommended-option`, `bsd-sed-word-boundary`,
  `gitignore-public-assets-trap`. Emitter recursion patched into
  `bin/emit-rules.sh`, `bin/lib/recommend-lib.sh`,
  `bin/ai-kit-audit-ecosystem.sh`, `bin/ai-kit-dedupe.sh` so
  feedback-rules are first-class to every downstream consumer.
  `/ai:setup` Branch 12 and `/ai:recommend-rules` Phase 1 name the
  feedback bucket explicitly. `standards/promotion-quorum.md` gains a
  sibling section documenting the manual feedback-rule promotion flow
  (ai-kit-lessons → GH issue → curate during release).

- **`/ai:upgrade` prints CHANGELOG slice between versions.** After
  re-stamping `.ai-kit-setup`, the script slices the relevant
  CHANGELOG section between the old marker version and the new one
  and prints it so the user sees what changed across the upgrade
  without cracking open CHANGELOG.md. Silent skip on same-version /
  unknown-old / missing CHANGELOG / no matching headings.

### Fixed

- **Plugin packaging shipped no `context/`** — `setup-gh-workflow.sh`,
  `bootstrap-project.sh`, `apply-docker.sh`, and several skills
  resolve templates / prompts via `$AI_KIT_ROOT/context/**`, and the
  cached plugin install hard-exited with `Templates missing:
  <root>/context/templates/github` (or silently skipped: PR-template
  scaffold, Docker apply). Root cause: ai-kit had no mirror script
  for `context/` and the release flow never sync'd `standards/`
  either. Fix: new `bin/sync-plugin-context.sh` mirror script,
  symmetric to the existing sync-plugin-{bin,hooks,standards}; release
  flow now calls both `sync-plugin-standards.sh` and
  `sync-plugin-context.sh`. Three new asserts in `structure.sh` lock
  the invariant. Doctor's "PR template missing — run
  /ai:setup-gh-workflow" warning no longer chases a dead link.

### Docs

- `bin/setup-gh-workflow.sh` header comment listed only steps 1–4
  (issue templates, workflows, labels, project board) — the script
  also scaffolds the PR template (step 5) and applies branch
  protection (step 6) since #66. Docblock now in sync.

### Tests

- `tests/bin/cases/release-install.sh`: `which --list` skill-count
  assert bumped from 30 → 32 (audit-fix + doc-to-skill landed in
  v1.23.0 without bumping the hardcode).
- `tests/bin/cases/structure.sh`: skill-count assert bumped from 30
  → 32; three new asserts cover `sync-plugin-standards --check`,
  `sync-plugin-context --check`, and
  `workflow/context/templates/github` presence in the plugin tree.
- `tests/bin/cases/bootstrap-emit.sh`: `--list` count assert bumped
  from 26 → 34 to cover the eight new feedback-rules.
- `tests/eval/prompts/audit-fix/finding-a1.md` and
  `tests/eval/prompts/doc-to-skill/pdf-to-scaffold.md`: missing eval
  scenarios added so `eval-structure` is clean again.

Test suite: 585 / 585 green.

## 1.23.0 — 2026-05-26

### Added

- **`/ai:audit-fix` skill** (#34) — consumes `/ai:audit-architecture`
  reports and applies atomic per-finding fixes. One commit per
  finding, per-finding user approval (or `--batch` with severity
  filter), affected-paths-only scope, scoped verification before
  commit, read-after-write re-run on the dimension, report row
  rewritten to `✅ fixed` with closing commit SHA. Refusal cases for
  scope-creep, bundling, missing fields, and behaviour-change risk.
- **`/ai:doc-to-skill` skill + `bin/doc-to-skill.sh`** (#45) — converts
  a single PDF / EPUB / DOCX / RTF / ODT / MD into a `SKILL.md`
  scaffold with frontmatter, claim placeholders, chapter index from
  source headings, sources list, and provenance credit to
  `virgiliojr94/book-to-skill` (MIT). Pure bash + pandoc — pandoc is a
  system dep, not added to the repo. Defaults output path to
  `workflow/skills/` when run inside ai-kit, `./skills/` in consumer
  repos. Refuses to overwrite an existing `SKILL.md`.

### Fixed

- **#26 closed** as already-shipped — Tier 1 path-pattern triggers in
  `bin/hooks/context-drift-check.sh` landed in commit `3a64907` ahead
  of this triage pass. Issue verified against AC; no new code needed.

## 1.22.0 — 2026-05-26

### Added

- **Promotion quorum for recommend-\*** (#46). New
  `standards/promotion-quorum.md` codifies the ≥2-independent-sources
  bar a community rule / tool / pattern must clear before
  `/ai:recommend-rules` or `/ai:recommend-tools` marks it as default-on.
  Single-source entries are still surfaced — labeled `(sources: 1 —
  preview only)` and never pre-selected. Both recommend-\* SKILL.md
  surfaces reference the doc and carry the annotation contract with
  worked examples.

### Changed

- **`/ai:autonomous` step 0** gains three preflight checks adopted from
  the OpenHands research arc (#21):
  - Per-conversation `AI_KIT_ROOT` pinning from the Agent Brief's
    `ai_kit_root:` key (falls back to existing resolver).
  - Triage-labels-exist precondition: refuses to drain when the
    `ready-for-agent` label is missing on the tracker.
  - Per-project merge-policy detection (brief → `.ai-kit-setup` → git
    config → default `pr`). Brief-vs-project disagreement halts via new
    `exit-gate merge-policy-mismatch`.
  New event family `preflight-*` lands in the `progress.txt` schema so
  the cold-readable log shows step 0 ran clean before the first `pick`.

### Docs

- **`docs/spikes/aikit-autonomous-ralph.md`** — new section "Research
  input: OpenHands patterns". 6-row comparison table mapping
  `All-Hands-AI/OpenHands` patterns (sandbox-per-session, status state
  machine, event store, workspace-volume per id, no-autonomous-picker,
  pre-flight phases as first-class) to the three spike contract gaps,
  with adopt / adopt-with-modification / reject decisions per pattern.

## 1.21.0 — 2026-05-26

### Added

- **/ai:setup Tier-A Branch 2c — Universal MCPs auto-prompt** (#51). MCP
  servers marked `universal: true` in `standards/external/mcp-servers.json`
  (today: `context7`; future-proof for more) are now auto-prompted during
  Tier-A setup instead of waiting for a `/ai:recommend-tools` follow-up.
  Per-tool prompt, never silent install. Idempotent: a new
  `--universal-mcps-prompted=...` flag on `bin/write-setup-marker.sh`
  accumulates handled names in `.ai-kit-setup` so re-runs skip them. Adding
  a new `universal: true` entry to the MCP catalog is picked up
  automatically — no skill-body edit required.
- **Catalog: three new plugin entries in `standards/external/plugins.json`**
  (#42 #43 #44):
  - `context7@claude-plugins-official` — live library docs MCP, pairs with
    the canonical context7 rule.
  - `claude-code-setup@claude-plugins-official` — general-purpose Claude
    Code automation recommender; complementary to `/ai:setup` and
    `/ai:recommend-tools`.
  - `caveman@caveman` (JuliusBrussee/caveman) — ultra-compressed
    communication mode + subagent-output compression.

  All three carry `universal: true`. `bin/ai-kit-audit-ecosystem.sh` now
  reports each as OWNED instead of ADOPT-divergent.

### Changed

- `standards/external/companions.json`: context7's `tiers[0]` entry gains
  `auto_prompted: true` and a wiring pointer to `setup/SKILL.md` Branch 2c
  so `bin/audit-setup-symmetry.sh` stays consistent with the new auto-prompt
  flow.

## 1.20.3 — 2026-05-25

### Added

- **2-dev default sweep ([#52](https://github.com/yusufkaracaburun/ai-kit/issues/52))** — ai-kit defaults now assume ≥2 devs (writer + reviewer) instead of solo. Eight slices merged under one parent:
  - `setup-gh-workflow` ([#66](https://github.com/yusufkaracaburun/ai-kit/issues/66)): hybrid `gh api PUT` branch-protection (403 → checklist fallback, exits 0); scaffolds `.github/PULL_REQUEST_TEMPLATE.md` with DoR/DoD checkboxes; new `--no-protection` / `--no-pr-template` flags; `--dry-run` emits payload + fallback command.
  - `triage` + `to-issues` ([#65](https://github.com/yusufkaracaburun/ai-kit/issues/65)): explicit "Second-dev cold-pickup" rule pointing to #52.
  - `tdd` ([#63](https://github.com/yusufkaracaburun/ai-kit/issues/63)): new "Review (required)" phase with single-human-project clause.
  - `ship` ([#63](https://github.com/yusufkaracaburun/ai-kit/issues/63)): review-before-merge stated as precondition, not recommendation.
  - `autonomous` ([#68](https://github.com/yusufkaracaburun/ai-kit/issues/68)): Trust-model gains explicit "Agent is the writer; the reviewer is human" rule with solo-human caveat.
  - `setup` + `onboard` ([#62](https://github.com/yusufkaracaburun/ai-kit/issues/62)): two surviving team-size "solo" hits rewritten in 2-dev framing. Install-layout `setup_mode=solo-*` vocabulary preserved.
  - AGENTS.md / CLAUDE.md templates ([#64](https://github.com/yusufkaracaburun/ai-kit/issues/64)): new "Team shape" section documents the "we" / 2-dev default.

- **`/ai:doctor` single-dev drift checks ([#69](https://github.com/yusufkaracaburun/ai-kit/issues/69))** — three new warn-only checks in GitHub repos: PR template missing, branch-protection off (skipped on 403 / non-admin), single-committer in last 30d (gated on ≥5 commits). All warn (never error). `/ai:hygiene` inherits via its existing doctor call.

- **`/ai:doctor` workflow-text solo lint ([#70](https://github.com/yusufkaracaburun/ai-kit/issues/70))** — regression guardrail across `workflow/skills/**/*.md` + `workflow/commands/**/*.md`. Locks the baseline at zero team-size solo/single-dev hits. Whitelists install-layout vocab, rule-discussion idioms (`solo-human`, `single-dev shortcut`), and per-line `solo-lint:allow` directive.

### Fixed

- **`recommend-tools` companions disambig ([#53](https://github.com/yusufkaracaburun/ai-kit/issues/53))** — `graphify-wiki` (AST-derived at `graphify-out/wiki/`) and `llm-wiki` (curated at `wiki/`) now name themselves uniquely; glue templates carry a disambig footer; `companions.json` cross-refs both ways; `recommend-tools` SKILL emits a "Two wikis present" block in AGENTS.md when both companions are wired.

### Audited

- **`recommend-tools` solo-heuristic audit ([#67](https://github.com/yusufkaracaburun/ai-kit/issues/67))** — grep across `workflow/skills/recommend-tools/` + scorer + JSON catalogs returned zero hits. recommend-tools already scores per stack-signal; no team-size heuristics existed to drop. Closed with evidence comment, no code change.

### Tests

- Total assert count: 506 → 575 (69 new). New test cases: `companions-disambig` (7), `we-pronouns` (4), `setup-gh-workflow-protection` (14), `setup-onboard-no-solo` (7), `cold-pickup-rule` (8), `autonomous-writer-reviewer` (6), `tdd-ship-review-required` (9), `single-dev-drift` (15), `doctor-workflow-solo-lint` (10).

## 1.20.2 — 2026-05-25

Patch: `ai-kit-audit-ecosystem.sh` now surfaces deliberately-excluded plugins
with a dedicated `EXCLUDED` verdict instead of conflating them with `REPLACE`
(which is reserved for user-scope skill/agent shadowing). The audit's
`--converge` mode emits a `/plugin uninstall` command per EXCLUDED finding
with the recorded alternative from `standards/external/plugins-excluded.json`,
and `/ai:dedupe` Surface 5 calls out the EXCLUDED count distinctly so
`/ai:hygiene` inherits the signal.

Before: an installed superpowers (or any other excluded plugin) was emitted
as `REPLACE` next to user-scope skill/agent shadowing. The plugins-excluded
catalog knew the plugin shouldn't be there, but the verdict was lossy.

After: `verdict: "EXCLUDED"` carries the recorded reason verbatim, the
converge recipe prints the uninstall command, and the dedupe summary states
"N EXCLUDED plugin(s) installed — ai-kit ships equivalents, uninstall
suggested." Trust-model unchanged — never auto-uninstalls.

- **Fix** `bin/ai-kit-audit-ecosystem.sh`: emit `EXCLUDED` (was `REPLACE`) for
  plugins matching `plugins-excluded.json`; counted as divergent; new converge
  case for `plugins/EXCLUDED` surfaces uninstall + alternative hint.
- **Fix** `bin/ai-kit-dedupe.sh`: extract `ECOSYSTEM_EXCLUDED` from ecosystem
  JSON; Surface 5 prints a distinct EXCLUDED line when present.
- **Docs** `workflow/commands/dedupe.md`: extend Surface 5 verdict-token list
  with `EXCLUDED`; tighten `REPLACE` meaning to user-scope shadowing only.
- **Tests** `tests/bin/cases/audit-ecosystem.sh` + `tests/bin/cases/dedupe.sh`:
  new assertions for verdict, divergent counting, converge output, and human
  surfacing via real-catalog HOME-override fixture.
- **Chore** Re-sync `workflow/bin/` from `bin/` (pre-existing drift on
  `audit-setup-symmetry`, `bootstrap-project`, `emit-agents`, `eval-skill`,
  `install-global`, `lib/detect-lib`).

Closes [#54](https://github.com/yusufkaracaburun/ai-kit/issues/54).

## 1.20.1 — 2026-05-25

Patch: `emit-rules.sh` now resolves the ai-kit version via the shared
`resolve_ai_kit_version` helper (with `plugin.json` fallback) instead of
requiring a `VERSION` file at the script's parent root. Plugin installs
ship the `workflow/` subdir without `VERSION` at top level, so the old
hard-coded read failed with `ai-kit VERSION file missing` and exit 2 —
blocking `/ai:recommend-rules` Phase 3 emit and any direct
`emit-rules.sh` call on a plugin-only install.

- **Fix** `bin/emit-rules.sh` + `workflow/bin/emit-rules.sh`: use
  `resolve_ai_kit_version "$AIKIT"`, same migration the other bin/
  scripts already had (`verify-setup.sh`, `ai-kit-upgrade.sh`,
  `ai-kit-doctor.sh`, `ai-kit-status.sh`).

Closes [#55](https://github.com/yusufkaracaburun/ai-kit/issues/55).

## 1.20.0 — 2026-05-25

### Added

- **`branches.lifecycle` in `.ai-kit-setup`** — new orthogonal signal (`development` | `production`) calibrates default agent caution per project lifecycle phase. Missing key defaults to `production` (safe-by-default, no regression for existing installs). Closes [#56](https://github.com/yusufkaracaburun/ai-kit/issues/56), [#58](https://github.com/yusufkaracaburun/ai-kit/issues/58).
- **`standards/rules/project-lifecycle.mini.md`** — new canonical rule (universal=true, always-on, weight=high). Emits a 5-axis behaviour contract (schema migrations / backwards-compat / defensive code / destructive ops / feature flags) with both columns visible so the LLM can calibrate edge cases. Lands in `.claude/rules/project-lifecycle.md` + `docs/agents/active-rules.md` via the existing emit-rules pipeline.
- **`bin/write-setup-marker.sh --lifecycle=development|production`** — new flag persists the phase in the marker. Rejects invalid values with exit 2 + clear error.
- **`/ai:setup` Branch 2b** — Tier-A lifecycle prompt; default `development` for fresh greenfield, `production` for brownfield setup-mode. Re-runs follow the existing keep/change/skip pattern. Closes [#59](https://github.com/yusufkaracaburun/ai-kit/issues/59).
- **`/ai:phase <development|production>`** — new lightweight skill flips the lifecycle key without re-running `/ai:setup`. No-arg form prints the current phase. Surfaces the script's `lifecycle: <old> → <new>` transition + restart-Claude-Code reminder verbatim — the canonical rule reloads only on next session. Closes [#60](https://github.com/yusufkaracaburun/ai-kit/issues/60).
- **`/ai:status`** — surfaces `lifecycle=<value>` alongside the existing branch summary, with the same `// "production"` fallback.

### Tests

- `tests/bin/cases/structure.sh` bumped to 30 skills / 10 slash commands; the per-command loop now covers `phase`.
- `tests/bin/cases/release-install.sh` bumped `which --list` row count to 30.
- `tests/bin/cases/bootstrap-emit.sh` bumped `emit-rules --list` row count to 26.
- `tests/eval/prompts/phase/flip-to-production.md` — new eval fixture covering invoke-the-script / don't-re-run-setup / surface-transition+reminder / reject-invalid-without-retry / read-marker-not-guess.

## 1.19.0 — 2026-05-25

### Added

- **`/ai:rename-housekeeping <old> <new>`** — new skill that rewrites stale absolute-path references in memory files after a local repo rename or move. Scans `~/.claude/CLAUDE.md`, project `CLAUDE.md`/`AGENTS.md`/`.agents/memory/**`/`.planning/**`/`docs/**`/`.claude/**`, and `~/.cursor`/`~/.codex`/`~/.gemini`. Dry-run preview → confirm → snapshots every `~/.claude/**` target to `~/.claude/.backups/<ts>/` before write → updates `~/.claude/known-projects.json`. Closes [#33](https://github.com/yusufkaracaburun/ai-kit/issues/33).
- **`bin/hooks/rename-detector.sh`** — user-global `SessionStart` hook that maintains `~/.claude/known-projects.json` (`name`, `path`, `first_seen`, `last_seen`). Emits a one-line nudge only when `basename($PWD) == known.name && $PWD != known.path && ! test -d known.path`. Multi-clone case (both paths still on disk) stays silent and registers a disambiguated second entry.
- **`bin/install-rename-hook.sh`** — idempotent installer that wires the hook into `~/.claude/hooks/` and non-destructively merges a `SessionStart` entry into `~/.claude/settings.json`. Refuses to overwrite malformed JSON. `--uninstall` cleanly reverses both.
- **`/ai:setup` Branch 11b** — "install global rename-detector?" one-line prompt; gated on whether the hook is already wired.

### Tests

- `tests/bin/cases/rename-housekeeping.sh` adds 30 assertions across structure, fake-rename, known-projects-update, hook-rename, multi-clone-guard, installer idempotency, and corrupt-`settings.json` refusal.
- `tests/eval/prompts/rename-housekeeping/post-mv.md` eval fixture closes the missing-fixture warning.

## 1.18.2 — 2026-05-25

Patch: context7 detection now catches plugin-provided installs (not
just user-scope MCPs).

Live incident on 2026-05-25 in a fresh session: ai-kit ran
`claude mcp list | grep -q context7`, saw nothing, told the user
"NOT_INSTALLED", then `claude mcp add --scope user context7` — but
the `context7@claude-plugins-official` plugin was already installed
and providing the same MCP. Result: `/doctor` reported
"MCP server context7 skipped — same command/URL".

Root cause: `claude mcp list` only shows user-config MCPs and
currently-connected plugin MCPs. Plugin-provided MCPs that aren't
active in the current project are invisible. Detection must check
both surfaces.

- **Fix** `standards/external/companions.json` → context7 entry: detection
  now checks both `claude mcp list` AND `claude plugin list`; new
  `conflicts[]` entry warns about the plugin-vs-user-scope clash;
  install block names the plugin path as preferred.
- **Fix** `standards/external/mcp-servers.json` → context7 entry: new
  `install_paths` block documenting preferred plugin path, fallback
  user-scope command, correct detection one-liner, and a conflict_note.
- **Fix** `workflow/skills/recommend-tools/SKILL.md` Phase 1 detection
  now emits a context7 line that combines both checks before
  recommending anything.

## 1.18.1 — 2026-05-25

Patch: ship `bin/ai-kit-hygiene.sh` + updated `bin/audit-setup-symmetry.sh`
in the plugin install.

v1.18.0 added the script + symmetry-audit changes to repo-root `bin/`
but skipped `bin/sync-plugin-bin.sh`, so `workflow/bin/` (the
plugin-install source) never received the files. `/ai:hygiene` resolved
`${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-hygiene.sh` to a non-existent path on
every install.

- **Fix** `workflow/bin/ai-kit-hygiene.sh` — now mirrored from
  `bin/ai-kit-hygiene.sh`.
- **Fix** `workflow/bin/audit-setup-symmetry.sh` — re-synced so the
  recommend-tools/SKILL.md wiring-path check ships in the plugin.

Process gap that allowed this: the release flow has
`bin/sync-plugin-bin.sh --check` available but the manual commit path
did not invoke it. Adding a pre-commit guard for `workflow/bin/` drift
is a follow-up.

## 1.18.0 — 2026-05-25

Minor: one-shot hygiene command + companion-tool catalog + graphify
wiki tier + llm-wiki conflict-detection.

### `/ai:hygiene` — one-shot housekeeping

ai-kit shipped three separate housekeeping scripts (`ai-kit-doctor.sh`,
`ai-kit-dedupe.sh`, `audit-setup-symmetry.sh`) but no chat-callable
aggregator. Users had to remember each script and run them one by one.
The drift-check hook auto-fires on Edit/Write in client repos, but
install-health, duplicate detection, and catalog-symmetry have no
auto-trigger anywhere.

- **New** `bin/ai-kit-hygiene.sh` — orchestrates doctor + dedupe +
  audit-setup-symmetry in sequence with section headers; exit code =
  max of the three (0 clean, 1 warn, 2 block). Skip flags:
  `--skip-doctor`, `--skip-dedupe`, `--skip-symmetry`.
- **New** `/ai:hygiene` slash command — wraps the script and summarises
  per-section findings with routing hints (`/ai:setup`,
  `bin/sync-plugin-version.sh`, `/ai:dedupe --fix`, …). Reports only;
  never deletes.

### `standards/external/companions.json` — companion catalog

The four companions (graphify, caveman, llm-wiki, context7) lived as
hard-coded prose inside `recommend-tools/SKILL.md`. New companions
could not be added without editing the skill body, and
`audit-setup-symmetry.sh` had no signal to flag missing wiring paths.

- **New** `standards/external/companions.json` — vendored catalog
  documenting each companion's tiers, detection signals, glue files,
  and conflict checks. Same provenance frontmatter pattern as the
  other `standards/external/*.json` tables.
- **Updated** `bin/audit-setup-symmetry.sh` — recognises a third
  wiring path: `workflow/skills/recommend-tools/SKILL.md` (companions
  branch, non-scored judgement-based recommendations). Companions
  failing to reference their catalog entry will block setup-symmetry
  audit.
- **Updated** `recommend-tools/SKILL.md` — references the catalog as
  source of truth; per-companion behaviour now derives from the JSON.

### `graphify --wiki` opt-in tier + post-run nudge

graphify supports `graphify . --wiki` (AST-only, no LLM cost) — a
generated Markdown wiki under `graphify-out/wiki/` that beats per-query
subgraphs for symbol-lookup navigation. The flag was undocumented in
ai-kit; users never knew to consider it.

- **Updated** `recommend-tools/SKILL.md` Phase 1 (Detect) — emits a
  separate line for the wiki tier so the recommendation can branch on
  presence/absence.
- **Updated** `recommend-tools/SKILL.md` Phase 3 (graphify branch) —
  adds step 5 documenting the opt-in tier with an explicit decision
  rule: recommend only when the user asks, the repo is large, or the
  recent transcript shows >3 grep/find calls for symbol locations.

### `llm-wiki` conflict-detection with existing `docs/`

llm-wiki scaffolded `wiki/` + `raw/` without checking whether the
project already had a curated `docs/` tree. The agent risked "helpfully
consolidating" existing docs into the wiki — eroding the boundary
between human-curated material (`docs/`) and agent-derived material
(`wiki/`).

- **Updated** `recommend-tools/SKILL.md` Phase 3 (llm-wiki branch) —
  adds an explicit Conflict-check step 1: surface the warning from
  `companions.json` verbatim before scaffolding; the agent must never
  relocate, rewrite, or "consolidate" files under existing `docs/`
  into `wiki/`. AGENTS.md pointer block now spells out the
  docs/ ↔ wiki/ boundary explicitly when both coexist.

## 1.17.1 — 2026-05-25

Patch: ship a starter `.graphifyignore` with the graphify companion.

Without an ignore list, `graphify .` scans `node_modules/`, `vendor/`,
build outputs, lockfiles, binary assets, and recursively
`graphify-out/` itself — producing a junk-laden graph on any real
Laravel / Node / Vite repo. Users had to discover this and write an
ignore file by hand after the first run.

- **New** `context/templates/companions/graphifyignore` — 84-line
  starter list covering PHP/Laravel (`vendor/`, `backend/storage/`,
  `backend/bootstrap/cache/`, …), Node/pnpm (`node_modules/`,
  `.pnpm-store/`), build outputs (`dist/`, `.next/`, `.vite/`, …),
  IDE/OS dirs, agent scratch (`.agents/worktrees/`,
  `.claude/tdd-guard/`, …), lockfiles, binary assets, logs, and
  `graphify-out/` itself. Stack-agnostic + common monorepo
  `backend/*` paths — lines for absent paths are no-ops.
- **Updated** `workflow/skills/recommend-tools/SKILL.md` — Phase 3
  graphify gains a new step 3: copy template to project root as
  `.graphifyignore`, **skip if present** (never clobber a project's
  own ignore list). Phase 4 "Wired" line mentions `.graphifyignore`
  when newly written.
- **Updated** `context/templates/companions/README.md` — table row
  for the new glue file.
- **Updated** `context/templates/companions/graphify.md` — one extra
  AGENTS.md rule line: "tune `.graphifyignore` at the project root
  before the first `graphify .` run".

Trust posture unchanged: ai-kit writes glue, never auto-runs
`graphify .`. User still triggers init themselves.

## 1.17.0 — 2026-05-25

Closes #50 (subagent recommendations) and #48 (setup-symmetry lock).
Closes #49 retroactively — verified that `standards/external/plugins.json`
was already wired via the `recommend-tools` scorer from v1.12.x; the
issue scope (separate `recommend-plugins` skill) would have duplicated
~80% of `recommend-tools` plumbing. Branch 14 (#19, v1.16.0) already
surfaces plugins through `recommend-tools.sh --kind plugin`.

The remaining work: extend the same recommend-tools surface to subagents
and lock the symmetry principle so future catalogs cannot land without
a wiring path.

- **New** `standards/external/subagents.json` — initial entries:
  `claude-code-guide` (universal docs subagent), `caveman:cavecrew-
  investigator` / `cavecrew-builder` / `cavecrew-reviewer`. Schema
  mirrors `plugins.json` with additional `parent_plugin` (install
  pointer) + `tools` (trust-surface disclosure) fields. Built-in
  subagents and ai-kit's own subagents are explicitly excluded from
  the catalog — see `_meta.notes`.
- **Updated** `bin/lib/recommend-tools-lib.sh` — fourth `emit()` call
  for `subagents.json`, silent skip when absent (older clones). Sort
  key unchanged (score desc, kind, name).
- **Updated** `bin/recommend-tools.sh` — `--kind subagent` filter and
  usage doc.
- **Updated** `workflow/skills/recommend-tools/SKILL.md` — Extended
  section covers four catalogs (was three); trust-model bullet
  documents subagent-specific surface (parent_plugin install + tools
  list disclosure).
- **New** `bin/audit-setup-symmetry.sh` — enumerates
  `standards/external/*.json` and asserts each is wired via the
  scorer lib OR explicitly mentioned in `setup/SKILL.md`. Hard-coded
  exclusions: `plugins-excluded.json`, `VETTING.md`. Fails with
  pointer to #48 on mismatch.
- **Updated** `tests/bin/cases/apply-marker.sh` — 3 new assertions
  invoking `audit-setup-symmetry.sh`.
- **Updated** `tests/bin/cases/recommend.sh` — `kind` enum widened to
  `{mcp,hook,plugin,subagent}`; new assertion verifies
  `claude-code-guide` subagent surfaces and `--kind subagent` filter
  returns only subagent rows. 464/464 total pass (was 459).

The symmetry-audit lock means new catalogs added to
`standards/external/` MUST either be picked up by the scorer
(`emit()` call) or get their own setup branch — otherwise CI fails.
Closes the #48 DoD.

## 1.16.0 — 2026-05-25

Closes #19: `/ai:setup` now wires `/ai:recommend-tools` as a first-class
Tier-B branch (Branch 14), parallel to Branch 12 (rule recommendation).
Before: setup only mentioned `recommend-tools` as a one-liner at the
end — users had to know to re-invoke it. After: setup actively offers
to refine the companion-tool / MCP-server / Claude-Code-hook catalogs
against the detected stack.

Trust model unchanged — preview-then-confirm inside `recommend-tools`,
never auto-install. Brownfield with a detected framework defaults to
offering the branch; greenfield or stack-less projects default to
`skipped`.

Sets the pattern for #48 (setup-symmetry meta) — every
`standards/external/<category>.json` will eventually have a matching
Tier-B branch. #49 (recommend-plugins) and #50 (recommend-subagents)
follow this template once their catalog prerequisites land.

- **New** Branch 14 in `workflow/skills/setup/SKILL.md` — `[1] Refine now /
  [2] Later / [3] Keep default` prompt; defaults documented; marker
  key documented.
- **Updated** `bin/write-setup-marker.sh` — accepts
  `--tool-recommendation=completed|deferred|skipped`, writes
  `branches.tool_recommendation` in `.ai-kit-setup`.
- **Updated** `tests/bin/cases/apply-marker.sh` — 4 new assertions
  covering tool-recommendation absent-without-flag, round-trip, and
  preservation of sibling keys across re-writes. 39 total pass.
- **Removed** the orphan one-liner at the end of `setup/SKILL.md`
  that previously surfaced `recommend-tools` as a follow-up —
  superseded by Branch 14.

## 1.14.0 — 2026-05-23

Closes #32: new skill `audit-architecture` + canonical rule
`code-audit.mini.md`. Whole-codebase architecture-quality audit
against 9 dimensions, stack-agnostic, read-only, writes a severity-
tagged markdown report — fixing is a separate step.

Issue #32 proposed 8 dimensions. Reviewed the catalogue before
shipping:

- Folded "Comments/docs drift" into "Naming" (same intent-vs-text
  theme; standalone bucket was thin).
- Added "Error handling / failure modes" (swallowed exceptions,
  silent fallbacks, retry-without-backoff, race smells).
- Added "Type safety / contract clarity" (escape-hatch types,
  stringly-typed APIs, missing nullability, boolean-flag args).
- Sharpened the coupling-vs-layering separation: coupling is
  local/structural, layering is global/architectural.
- Rejected a "Testability" bucket — manifests as SOLID-DIP or
  coupling findings and would double-count.
- Explicitly out-of-scope: security (use `/ai:review` deep pass),
  performance, runtime profiling, pre-merge diff review.

Issue #32 options B (companion `audit-fix` skill) and C (per-stack
tuning extensions like `audit-architecture-laravel`) are deferred
to fresh follow-up issues — they need their own design and
shouldn't bloat v1.14.0.

- **New** `standards/rules/code-audit.mini.md` — frontmatter
  `universal: true`, `weight: medium`, `default_mode: on-demand`.
  Body covers the 9 dimensions, severity tagging (🔴/🟠/🟡/🟢),
  output contract (`docs/reviews/<date>-<scope>-architecture-audit.md`),
  and anti-patterns.
- **New** `workflow/skills/audit-architecture/SKILL.md` — invocable
  workflow. References the rule as the canonical catalogue. Delegates
  the codebase walk to the `explore` subagent on Claude Code; falls
  back to inline walk on hosts without subagents. Always read-only.
- **Updated** `tests/bin/cases/bootstrap-emit.sh` — `--list` count
  24 → 25, adds `code-audit listed` + source-file + `universal: true`
  assertions.
- **Updated** plugin manifest + README from 27 skills → 28 and
  24 rules → 25. README skill table gets a new `audit-architecture`
  entry under Cross-cutting.

## 1.13.0 — 2026-05-23

Closes #29: new canonical rule `domain-model-first`. Captures the
the portal app 2026-05-23 "domain-model blindness" lesson from
`~/.claude/ai-kit-lessons.md` as a reusable, stack-agnostic primitive.
Ships universal so every `/ai:setup` run pulls it in.

The rule absorbs option C from the issue (verify-state generalisation)
as a sub-clause and skips option B (plan-mode gate) — that requires
harness changes ai-kit doesn't control.

- **New** `standards/rules/domain-model-first.mini.md` — frontmatter
  `universal: true`, `weight: high`, `default_mode: always-on`. Body
  covers when-the-gate-fires (architecture/schema verbs near domain
  nouns; entity names from CONTEXT.md; new-migration proposals),
  how-to-apply (locate canonical layer per-stack, read entity +
  related entities, verify don't assume, prefix proposal with
  evidence, prefer extending), when-to-skip (cosmetic / explicit
  user override / no-domain-layer), and a concrete anti-pattern
  using the portal app subsidy example.
- **Updated** `tests/bin/cases/bootstrap-emit.sh` — `--list` count
  23 → 24, adds `domain-model-first listed` assertion.
- **Updated** plugin manifest + README from 23 → 24 canonical rules.

Tests: 410 passed, 0 failed.

## 1.12.1 — 2026-05-23

Closes #24: surface `context7` more prominently in `/ai:recommend-tools`.
The pain was a closed framework signal-list — Phoenix repos, Go services,
Rust CLIs, niche stacks never saw the recommendation even though
context7's value (live docs vs. training-data hallucinations) is universal
for any project depending on third-party libraries.

- **Updated** `standards/external/mcp-servers.json` — context7 entry now
  carries `"universal": true`. The deterministic recommender's `universal`
  axis (already wired for hooks + plugins) now applies to MCP too, so
  context7 surfaces on every stack while keeping its framework/dependency
  boosts for ranking.
- **Updated** `workflow/skills/recommend-tools/SKILL.md` — companion
  table grows from three rows to four (graphify / caveman / llm-wiki /
  context7). Note clarifies context7 is the one universal companion.
- **Updated** `tests/bin/cases/recommend.sh` — empty-stack assertion
  inverted: was "no MCP recs", now "only context7 surfaces (universal),
  no stack-specific MCPs". Adds direct `name == "context7"` assertion.

No new primitives. Trust model unchanged (preview-then-confirm). Lands
ahead of #19's wider signal-table restructure; the additive
universal-flag pattern survives a future scorer refactor cleanly.

## 1.12.0 — 2026-05-23

New `/ai:onboard` skill wraps the harness `ShareOnboardingGuide` tool — drafts
a project-scoped `ONBOARDING.md` from existing artifacts (README, CONTEXT.md,
`.ai-kit-setup`, ADRs), confirms with the user, then publishes a short-link.
Composes with `/ai:handoff`: handoff = leaves a machine, onboard = arrives
at a project.

- **New** `workflow/skills/onboard/SKILL.md` — full template + audience
  scoping + idempotent re-run contract (refreshes the existing guide; same
  short-link keeps working).
- **New** `tests/eval/prompts/onboard/new-contractor-arriving.md` —
  eval-structure requires ≥1 fixture per skill.
- **Updated** count assertions: `structure.sh` (26→27 skills, adds onboard
  existence assertion), `release-install.sh` (`which --list`: 26→27).
- **Updated** plugin manifest + README + architecture/install/mental-model
  docs from 26 → 27 skills.

## 1.11.0 — 2026-05-23

`/ai:setup` now offers the v1.9.0 repo template pack as an optional Tier B
branch — per-file consent, default skip when a file already exists, no new
bin script (skill prompt drives a plain `cp`).

- **Updated** `workflow/skills/setup/SKILL.md` — adds Branch 13 "Repo
  templates" to the Tier B table, a full section with source/destination
  table + per-file copy contract, marker shape extension
  (`repo_templates: skipped|all|picked`), and the Done-step marker
  invocation now passes `--repo-templates=...`.
- **Updated** `bin/write-setup-marker.sh` — accepts
  `--repo-templates=all|picked|skipped` and persists it under
  `branches.repo_templates`. Backward-compatible: the flag is optional,
  marker JSON omits the field when not passed.

No new skills/commands/rules. Test count stays at 407.

## 1.10.2 — 2026-05-23

Regression-lock for v1.3.0–v1.10.0 surface changes. All tests green
(407 passed, 0 failed) on a fresh `tests/bin/run-all.sh`.

- **New test case** `tests/bin/cases/dedupe.sh` — 13 assertions covering
  `ai-kit-dedupe.sh` help / JSON shape / orphan rule detection /
  --fix-prints-but-doesn't-execute / unknown-flag rejection.
- **Updated** `tests/bin/cases/recommend.sh` — adds `--kind plugin`
  filter test, `laravel-boost` + `claude-mem` surface assertions,
  universal-plugin-on-empty-stack assertion. Adjusts the
  "kind in {mcp,hook}" assertion to include `plugin` (v1.8.0 surface
  change).
- **Updated** count assertions: `structure.sh` (23→26 skills, 7→8
  commands incl. new `dedupe` command), `release-install.sh`
  (`which --list`: 23→26), `bootstrap-emit.sh` (`emit-rules --list`:
  8→23).
- **New eval fixtures** for the three new skills:
  `tests/eval/prompts/{should-i-use,feedback,contribute-eval}/*.md`.
  Each fixture has frontmatter `expects[]` listing the testable
  behaviours, which the eval-structure check requires.
- **Plugin manifest** `workflow/.claude-plugin/plugin.json` description
  bumped to mention 26 skills / 8 commands / 23 rules / feedback loop
  + curated MCP/hook/plugin recommendations.

No surface or behaviour change in the skills/rules themselves.

## 1.10.1 — 2026-05-23

Docs sync — README + architecture + install-plugin + mental-model
all referenced stale counts from the v1.0 release (23 skills, 7
commands, 7 rule books). No surface or behaviour change.

Updated counts in README to current totals: 26 skills, 8 slash
commands, 23 canonical mini-rules, 21 MCP + 25 hooks + 12 plugins
curated, 5 repo templates. Added Feedback Loop section (`/ai:feedback`
+ `/ai:contribute-eval`). Pin-release example bumped to v1.10.0.

## 1.10.0 — 2026-05-23

Stack-specific micro-rules pack — 5 new rules gated on detected stack.

- `laravel-conventions.mini.md` — Eloquent, Form Requests, queues
  (idempotent + `WithoutOverlapping`), Artisan, multi-tenancy via Global
  Scope. Fires on `laravel` framework.
- `tailwind.mini.md` — utility-first discipline, tokens in `tailwind.config`
  not literals, `cn()`+`cva` patterns, mobile-first responsive order,
  `focus-visible:` over `focus:`. Fires on `tailwindcss`.
- `prisma.mini.md` — schema-first, narrow `include`/`select`, cursor
  pagination, explicit transactions, N+1 detection, no
  `$queryRawUnsafe`. Backend architecture.
- `react-rsc.mini.md` — Server Components by default, push `"use client"`
  down the tree, async data fetch in RSC, Server Actions for mutations,
  Suspense per independent slow region. Fires on `nextjs`/`remix`.
- `sql-style.mini.md` — UPPERCASE keywords, no `SELECT *`, explicit
  `INNER JOIN`, half-open date ranges, parameterised queries always,
  `RETURNING` for one-roundtrip writes.

All 5 use `universal: false` + framework/architecture signals so they
only score when the relevant stack is detected — keeps the universal
rule set lean for stack-agnostic repos.

Shipping surface at v1.10.0:

- 26 skills (unchanged)
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- **23 canonical rules** (was 18) under `standards/rules/`
- 21 curated MCP servers + 25 curated hook recipes + 12 curated plugins
- 5 repo templates under `context/templates/repo/`

## 1.9.0 — 2026-05-23

Repo template pack — drop-in baseline files under
`context/templates/repo/`. Quick win, real toil saved per new repo.

Added templates:

- `.editorconfig` — charset, line endings, per-language indent overrides
  (Python 4, Go tabs, Markdown preserves trailing whitespace).
- `.gitattributes` — LF normalisation, binary markers, `-diff` on
  lockfiles.
- `CODEOWNERS` — empty template with examples for default, backend,
  frontend, infra, docs, and security-critical paths.
- `renovate.json` — Renovate Bot defaults: weekly cadence, dependency
  dashboard, semantic commits, auto-merge for non-major dev-deps,
  major bumps human-gated, GH Actions pinned to SHA.
- `.envrc` — direnv stub with commented hooks for Node/Python/PHP
  version pinning.
- `README.md` — what each file does and when to use it.

Templates are available now via `$AI_KIT_ROOT/context/templates/repo/`;
`/ai:setup` integration as an optional offer-step is queued for a
future minor (no skill change in this release).

Shipping surface at v1.9.0:

- 26 skills (unchanged)
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- 18 canonical rules (unchanged)
- 21 curated MCP servers + 25 curated hook recipes + 12 curated plugins
- **5 repo templates** under `context/templates/repo/`

## 1.8.0 — 2026-05-23

Complete the `recommend-tools` curation triad (MCP / hook / **plugin**).

- **New curation file** `standards/external/plugins.json` — 12 curated
  third-party Claude Code plugins with stack signals and one-line install
  commands:
  - `claude-mem`, `tdd-guard`, `ask-questions-if-underspecified`,
    `claude-md-management`, `skill-creator` — universal
  - `github`, `laravel-boost`, `frontend-design`, `lazyweb`,
    `chrome-devtools-mcp`, `typescript-lsp`, `php-lsp` — stack-gated
  Each entry includes `marketplace` and `install` fields so the skill
  can surface the exact `/plugin install <name>@<marketplace>` command
  without guessing.
- **Scorer extended** (`bin/lib/recommend-tools-lib.sh`,
  `bin/recommend-tools.sh`) — loads `plugins.json` (optional; older
  clones without the file skip silently), emits rows with
  `kind="plugin"`, accepts `--kind plugin` filter alongside existing
  `mcp` / `hook` / `all`.
- **Skill update** `recommend-tools` — documents the third surface,
  trust posture for plugin install ("never auto-install — show the
  `/plugin install` command, user pastes"), marketplace-registration
  caveat.

Smoke-tested against the ai-kit repo: scorer surfaces 5 plugins,
2 MCP servers, 7 hooks. `--kind plugin` filter works.

Shipping surface at v1.8.0:

- 26 skills (unchanged; 1 edited — recommend-tools)
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- 18 canonical rules (unchanged)
- 21 curated MCP servers + 25 curated hook recipes + **12 curated
  Claude Code plugins**

## 1.7.0 — 2026-05-23

Close the user feedback loop (Phase 2 of < 50-user feedback design).

- **New skill** `contribute-eval` (`workflow/skills/contribute-eval/`) —
  turns a skill failure into a regression test by composing a prompt
  fixture (`tests/eval/prompts/<skill>/<scenario>.md`) plus a golden
  rubric (`tests/eval/goldens/<skill>/<scenario>.md`) and opening a PR
  against `yusufkaracaburun/ai-kit`. Captures the verbatim prompt, the
  actual output, and the user's expected-behaviour bullets; derives
  rubric fields conservatively from those bullets (no invented
  `required_keywords`). Reuses the same redaction rules as
  `/ai:feedback` (paths, secrets, tenant names, emails). One case per
  PR; previews both files + full PR body before any write.

Motivation: `/ai:feedback` captures *that* something is wrong;
`/ai:contribute-eval` captures *what* would have been right and locks
it into CI. The two skills are a pair — feedback ⇒ triage ⇒
contribute-eval ⇒ PR ⇒ CI gate. Every contributed case becomes a
regression test the next release must pass.

Shipping surface at v1.7.0:

- 26 skills (was 25) — adds `contribute-eval`
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- 18 canonical rules (unchanged)
- 21 curated MCP servers + 25 curated hook recipes (unchanged)

## 1.6.0 — 2026-05-23

Open the user feedback loop (Phase 1 of < 50-user feedback design).

- **New skill** `feedback` (`workflow/skills/feedback/`) — walks the user
  through one structured piece of feedback (friction/surprise/clarity/
  gap/win), redacts absolute paths and secret-shaped strings from any
  context block, and opens a GitHub issue against `yusufkaracaburun/ai-kit`
  using the new `feedback.yml` template. Never publishes without showing
  the final body first.
- **New issue template** `.github/ISSUE_TEMPLATE/feedback.yml` — structured
  feedback form with kind dropdown, area multi-select, situation /
  friction / better fields, optional redacted-context block, redaction
  checkbox gates.
- **New issue config** `.github/ISSUE_TEMPLATE/config.yml` — disables
  blank issues, points open-ended chat to Discussions, keeps the issue
  tracker reserved for trackable work.

Motivation: at < 50 users, telemetry pipelines are premature; GitHub +
a guided capture skill is enough to compound user feedback into PRDs
via the existing `/ai:triage` → `/ai:to-prd` flow. Phase 2 (eval-loop
contributions) and Phase 3 (recommendation engine) deferred until
inflow justifies them.

Shipping surface at v1.6.0:

- 25 skills (was 24) — adds `feedback`
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- 18 canonical rules (unchanged)
- 21 curated MCP servers + 25 curated hook recipes (unchanged)

## 1.5.0 — 2026-05-23

Mini-rules pack — 8 new canonical rules under `standards/rules/`.

Universal (always-on, weight high/medium/low):

- `testing-pyramid.mini.md` — 70/25/5 unit/integration/E2E discipline,
  no flaky-retry-in-CI, bug fixes ship with regression tests.
- `error-handling.mini.md` — validate at boundaries, trust internal code,
  never swallow errors, throw vs return guidance.
- `observability.mini.md` — structured logs, RED/USE metrics, OpenTelemetry
  traces, cardinality discipline.
- `secrets-hygiene.mini.md` — never commit/log secrets, single secret store
  per env, rotation playbook, gitleaks in pre-commit + CI.
- `semver.mini.md` — MAJOR/MINOR/PATCH bump rules, deprecate-before-remove,
  CHANGELOG-in-same-commit discipline.

Stack-specific (fire on matching architecture):

- `a11y.mini.md` — WCAG 2.2 AA baseline for frontend stacks (react, vue,
  angular, nextjs, nuxt, svelte, remix, astro).
- `api-design.mini.md` — REST conventions, status codes, OpenAPI as source of
  truth for backend frameworks (express, fastify, nestjs, fastapi, django,
  rails, laravel, spring).
- `twelve-factor.mini.md` — 12factor.net discipline for backend services.

Smoke-tested against the ai-kit repo: 6/8 new rules score in
`recommend-rules.sh --json` (universal ones); stack-specific 3 require
frontend/backend detection to score, working as designed.

Shipping surface at v1.5.0:

- 24 skills (unchanged)
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- 18 canonical rules (was 10) under `standards/rules/`
- 21 curated MCP servers + 25 curated hook recipes (unchanged)

## 1.4.1 — 2026-05-23

Drop `notion`, `figma`, `mongodb` from MCP curation per maintainer
decision — narrowing recommend-tools surface to servers we actively use
or actively recommend. MCP count: 24 → 21.

## 1.4.0 — 2026-05-23

Expand `recommend-tools` curation with 9 MCP servers and 9 hook recipes.
Pure data — no scorer or skill changes.

**MCP additions (`standards/external/mcp-servers.json` 15 → 24):**

- `obsidian` — Obsidian vaults (`.obsidian/`)
- `notion` — Notion docs/PRDs/roadmap (`@notionhq/client`, `notion-sdk-py`)
- `figma` — Frontend with Figma design files (`figma-api`, `figma-export`)
- `stripe` — Payments/subscriptions (`stripe`, `stripe/stripe-php`)
- `mongodb` — Direct MongoDB access (`mongoose`, `pymongo`)
- `redis` — Cache/queue/pubsub (`redis`, `ioredis`, `predis/predis`)
- `mysql` — Direct MySQL/MariaDB access (`mysql2`, `pymysql`)
- `firecrawl` — Web scraping / doc ingestion (`firecrawl-py`)
- `exa` — Semantic web search (`exa-py`, `exa-js`)

**Hook additions (`standards/external/hooks-patterns.json` 16 → 25):**

- `phpstan` (PHP static analysis) — `phpstan.neon`
- `cargo-clippy` (Rust lint) — `Cargo.toml`
- `swift-format` (Apple swift-format) — `Package.swift`
- `dart-format` (Dart/Flutter) — `pubspec.yaml`
- `commitlint` (Conventional Commits enforcement) — `commitlint.config.*`
- `gitleaks-scan` (block secrets on write) — universal
- `branch-guard` (warn/block edits on protected branch) — universal
- `large-diff-warn` (surface big single-edit warnings) — universal
- `pre-commit-run` (reuse project's pre-commit framework) — `.pre-commit-config.yaml`

Motivation: `recommend-tools` scorer already consumes both JSON files; adding
entries instantly widens stack coverage without touching any code path.

Shipping surface at v1.4.0:

- 24 skills (unchanged)
- 3 subagents (unchanged)
- 8 slash commands (unchanged)
- 10 canonical rules (unchanged)
- 24 curated MCP servers + 25 curated hook recipes

## 1.3.0 — 2026-05-23

Add duplication detection for safer plugin updates.

- **New slash command** `/ai:dedupe` — scans four surfaces and reports
  duplicates/orphans without ever deleting:
  1. Personal skills (`~/.claude/skills/`) shadowing plugin skills.
  2. Personal agents (`~/.claude/agents/`) shadowing plugin agents.
  3. Orphan emitted rules (`.cursor/rules/ai-kit-*.mdc`) whose canonical
     source no longer exists in the plugin (stale after rule rename/removal).
  4. Hook overlap in project `.claude/settings.json`.
- **New bin script** `bin/ai-kit-dedupe.sh` — supports `--json` and `--fix`
  (prints suggested `rm` commands, never executes). Exit 0 = clean, 1 = dups.
  Mirrored to `workflow/bin/` so it ships in the plugin.

Motivation: every `/plugin update` risks personal-skill shadowing and orphan
emitted rules accumulating silently. `/ai:dedupe` surfaces them on demand
without auto-deleting anything — user always reviews the cleanup commands
before running them.

Shipping surface at v1.3.0:

- 24 skills (unchanged)
- 3 subagents (unchanged)
- 8 slash commands (was 7) — adds `/ai:dedupe`
- 10 canonical rules (unchanged)

## 1.2.0 — 2026-05-23

Codify "grill before plan" — prevent agents from jumping straight to plan
or implementation when handed an issue/PRD/spec that *looks* complete.

- **New rule** `grill-first.mini.md` (`standards/rules/`) — universal, high
  weight. Specifies when the grill gate fires, the minimum question set
  (scope split, detection logic, override pattern, bundle-vs-defer, data
  contract), routing to `grill-with-docs` vs `grill-me`, and when to skip.
- **Skill update** `to-issues` — inserts a 1.5 Grill-first gate between
  "Gather context" and "Explore the codebase", with explicit reference to
  the new rule.
- **Skill update** `tdd` — adds grill-first as a precondition before the
  first failing test, alongside the existing `context-discipline` link.

Motivation: Issue bodies, PRDs, and memory anchors look deterministic but
are almost always under-specified. Discovering that mid-plan = wasted
context. Discovering it pre-plan = cheap. Prevention beats cure.

Shipping surface at v1.2.0:

- 24 skills (unchanged; 2 edited)
- 3 subagents (unchanged)
- 7 slash commands (unchanged)
- 10 canonical rules (was 9) under `standards/rules/`

## 1.1.0 — 2026-05-23

Surface expansion from personal `~/.claude/` companions.

- **New skill** `should-i-use` (`workflow/skills/should-i-use/`) — structured
  vendor / wire / adopt / ignore verdict for any candidate tool, repo, URL, or
  pasted artifact. Critical-advisor variant of `/ai:triage` for inbound tooling.
- **New rule** `context7.mini.md` (`standards/rules/`) — canonical
  ctx7 CLI usage guidance. Pairs with the existing `context7` MCP entry in
  `standards/external/mcp-servers.json` to close the docs-lookup loop.

Shipping surface at v1.1.0:

- 24 skills (was 23)
- 3 subagents (unchanged)
- 7 slash commands (unchanged)
- 9 canonical rules (was 8) under `standards/rules/`

## 1.0.0 — 2026-05-23

Initial release after version-history reset. Prior tags (v1.0.0–v5.0.2)
were deleted from origin on 2026-05-23 to consolidate the rapid pre-1.0
churn that accumulated during the May 2026 primitive-expansion + plugin
distribution work. Git history of `master` is preserved — only version
tags + this CHANGELOG were reset.

Current shipping surface at v1.0.0:

- 23 skills (workflow/skills/)
- 3 subagents (workflow/agents/)
- 7 slash commands (workflow/commands/)
- Self-contained Claude Code plugin distribution (workflow/bin/, workflow/hooks/)
- Cursor + Claude Code rule emitters (bin/lib/emitters/{cursor,claude-code,generic}.sh)
- 387-test regression suite
