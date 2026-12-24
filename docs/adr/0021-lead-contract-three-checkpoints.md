# ADR-0021: Lead contract, three checkpoints checked by hooks

## Status

Accepted (2026-12-12), grilled as "lead contract base", epic #379. Supersedes
decision 1 (the contract text) of [ADR-0017](0017-lead-contract.md); its
decisions 2 to 4 and its amendments hold, including the 2026-12-12 amendment
on lead rights. ADR-0014 holds, except its decision 3 (lead designated by the
user), replaced by decision 8 below.

## Context

The lead part of `standards/rules/session-coordination.mini.md` held 1111
words. The 2026-12-12 inventory counted 29 duties and 13 conflicts in it; a
later review found 8 of them real contradictions and 5 wording conflicts. No
hook read a brief or a report; every duty about truthfulness was text only.

Six of 10 incident classes recur without a hook: unverified claim (11),
distorted decision or brief (8), asking what could be looked up (6), research
not reused (6), over-asking (3), scope added unasked (2). The trigger: a
research subagent dropped the best candidate, the lead accepted that without
looking, and the owner found it a day later. A scan of 391 sessions found 105
corrections; the reply to the owner breaks most, with a lone "advice?" message
22 times in 20 sessions.

The MAST study (arXiv 2503.13657) argues for structural checks over prompt
changes. Claude Code docs (2026-12-12): PreToolUse matches `Agent` and
`AskUserQuestion` and can deny; SubagentStop can send a reason back; plugin
agents cannot carry hooks, so these live in the plugin's `hooks.json`. Not
documented: SubagentStop for background subagents and whose session id it
carries, `Task` as a matcher alias, and `CLAUDE_CODE_ENTRYPOINT`.

## Decision

Each item quotes or sums up its decision lines in `docs/decisions.md`, all
dated 2026-12-12; a later line wins. The hook for each is in the map below.

1. **Three checkpoints** (Q1). The brief out to a subagent, the report back
   and the reply to the owner each have a fixed form, checked by a hook. "A
   hook checks the form only; rule text keeps what no hook can see. No new rule
   per incident."
2. **Brief** (Q2, Q13). A lead's brief to `builder`, `designer` or an agent
   type named `explore`, in any case, bare or with a plugin prefix such as
   `ai:explore`, is denied without the blocks "Decisions in force" and
   "Earlier research" (files on the topic, dropped candidates with the reason,
   what the lead looked at itself). Mechanical spawns (ship, CLI) are exempt.
   A block counts only with content: "none" is content, an empty heading is
   not. Build and design briefs also need "Existing to reuse": the code being
   replaced, the shared components per UI concept, and the project rule files
   for the target directory, nested `.claude/rules/` files included.
3. **Report and dropped candidates** (Q3, Q10). A report that lacks its
   required part (the Dropped table with candidate, reason and evidence for
   research; test output or screenshot evidence for build and design) goes
   back to the subagent, only in a session whose claim says lead. A dropped
   candidate stays open until the lead has opened its evidence itself and noted
   that in the next brief; no verifier round and no owner review.
4. **Research folder** (Q4). Research lives in `.agents/research/<topic>/` in
   the main checkout, shared by its worktrees and local unless the project
   commits it. The research agent appends to its `candidates.md` and writes
   nowhere else; a dropped candidate keeps its row and reason. A topic is one
   path segment of `[a-z0-9-]`; a brief with no topic gets the Dropped table
   in the report only. The brief hook checks that named research files exist.
5. **Reply to the owner** (Q5, Q7, Q14). A lead turn that reports Needs-you
   above 0 without an interactive question in the same turn is blocked;
   sessions without the lead role keep the text rule. While a point is open,
   every turn asks it again, a command for the owner included; this replaces
   "asked once, carried forward as a count". A hook denies
   a question whose first option has no recommended mark, in every session. A
   research round ends with one conclusion line and the link; a question
   follows only for the owner's choice and shows the strongest dropped
   candidate too.
6. **When to ask** (Q6). The lead asks the owner only for a choice that is the
   owner's (scope, money, taste, irreversible or visible to others) or when the
   harness denies an action. Anything reversible inside the asked task it does
   itself, installs in a throwaway worktree included. Work outside the asked
   task does not start without a question. Rule text, no hook.
7. **Mistake reports** (Q8). A lead-mistake report is recorded with a failure
   class. The kit changes only for a hole in one of the three checkpoints; the
   rest waits for the monthly workflow audit (harvest skill, "Lead-mistake
   reports").
8. **Lead role** (Q9, Q11). The first session on a repo is lead from its
   start, also when it works alone; the owner no longer names it. It
   delegates, coordinates, checks, judges and keeps the records. This holds
   only in a project with the kit's setup marker; elsewhere a session is lead
   only when it sets the role itself. Decision 10 narrows "never executes" to
   "never makes work". 2026-12-12, review leftovers (#391): the project is the
   physical path of the main checkout, so a folder reached through a symlink
   has the same lead, and only a live interactive terminal session takes the
   role (see the map).
9. **Linked sessions** (Q9, Q12). The owner names one session head lead of
   others. It records the link and tells them; each names its lead in its
   status block. Only the head lead asks about a choice that spans repos; a
   repo lead asks about its own repo. A session has one head lead at a time,
   and only `link` and `unlink` write the link keys on a claim, not `set`.
10. **Lead rights** (eleventh and twelfth story). The lead commits, pushes and
    merges once the review gate approved the staged tree; a merge needs the
    owner's quoted yes. It edits changelog lines and decision records, opens a
    pull request, closes an issue, moves its board card and runs the release
    after the owner's go. In any project it runs one test file inside the
    repository, a lint or type check, and a release of that same repository.
    A full suite, an end-to-end run, a build and an install stay denied, and
    it never makes code, tests, rules, skills or design. A release, a deploy,
    shipping to live, and reading or changing production data each need the
    owner's approval for that one action; a deploy goes to an agent. The
    forms are listed in the 2026-12-12 amendment of
    [ADR-0017](0017-lead-contract.md).
11. **Hygiene** (tenth story). The hygiene check reports rules, skills and a
    second setup marker below the repo root. It only reports.
12. **Rule text.** Of the duties the rule rewrite dropped, two stay: an
    unanswered point lands in an artifact as open, never as decided, and work
    goes through the phase skill, not only by naming it. Four leave: say once
    when an owner instruction makes the product worse, a replacing decision
    lands in the decision log at once, the lead's own "N open" check on an
    epic, and the auto-mode allow advice.
13. **Release.** Twelve stories land on main one at a time and ship in one
    release, none alone (the breakdown line said nine; later lines add three).

## Considered options

- A fixed script that drives the steps: rigid and much to build. Text cleanup
  only: text alone was skipped in six classes.
- A verifier subagent per rejection (about 100k tokens a round), or the owner
  reviewing every dropped candidate: moves the checking back to the owner.
- A word list at Stop for open points in prose, or a status block in every
  session: unreliable, and noise everywhere.
- A project file for session links (an edit per combination); a solo session
  that turns lead when a second arrives (the owner chose always lead).

## What this does not solve

- Hooks check form, not truth. A lead can write "none" under "Earlier research"
  or note a look it did not take. A report section with any text under it
  passes; no hook checks the Dropped columns or that "Tests" holds real output.
  A builder or designer report that stops early passes without its section
  when its first line or heading is a real "Blocked" or "Question"; the hook
  cannot tell a real reason from an invented one.
- "Existing to reuse" can be incomplete; the hook checks that nested rule files
  are named, not that the list is whole.
- No hook sees the owner's approval for a merge, a release or a deploy. Unknown
  deploy commands, and a push to a branch that deploys on push, pass the lead
  guard. The guard knows work by name and reads commands as bash. It does
  not look into a command in `{ ...; }`, a function, an if/then or do body,
  after `!` or behind a quoted command name; it passes some git commands on
  purpose (`git mv`, `git pull`, `git worktree add`), a script run from a
  temp dir and writes through other MCP tools; and it cannot stop a spelling
  chosen to get around it. That is a summary. The one list is "Known limits"
  in the header of `lead-guard.sh`; ADR-0017 groups it in classes.
- `bin/release.sh` runs `git commit` and `git push` inside the script, so
  neither passes the review gate.
- A research brief to any other agent type, such as `general-purpose` or
  `code-explore`, passes the brief gate unchecked.
- The report hook and the reply hook send back once; the second try passes
  (`stop_hook_active`). The brief, report and question gates pass silently
  without `jq`; without it the reply check reads the status block through
  `python3` and skips the Needs-you check. In a lead session, every lead
  hook, the guard included, passes silently when it cannot load
  `lib/hook-common.sh`. The exception is the guard's denial of a subagent's
  claim write, which runs before the lib is loaded.
- The automatic lead rests on the registry entry's `kind` and `entrypoint`
  and on `CLAUDE_CODE_ENTRYPOINT`, none of which Claude Code documents. On
  2026-12-12 a headless run reported `kind` interactive with entrypoint
  `sdk-cli`, so `kind` alone does not tell a terminal from a headless run and
  the rule needs every signal present to agree. The terminal case is
  unproven until a terminal session starts after the update. An IDE or
  desktop session may report other values and then never becomes lead on
  its own.
- A claim is pruned once its session is dead and another session starts. A
  session resumed after its claim was pruned has no role; one whose claim
  survived keeps its role.
- The `Lead: <name>` line of a linked session, the head lead's sole right to
  ask about choices across repos, over-asking and a passive lead stay text. A
  session without the lead role is not blocked on open points in prose.
- Live run, 2026-12-12 (Claude Code 2.1.346, headless sessions with the
  local plugin): the lead guard, the review gate on a lead's commit, the
  brief gate (the host used the tool name `Agent` in that run), the report gate (also for a background
  subagent, so SubagentStop fires for it), the reply check, the lead nudge
  and the subagent claim denial fired as written. Not proven by that run:
  the question gate (the question tool is absent headless), the automatic
  lead role in a terminal (from code, `peer-sessions-check.sh` also gives
  the role to a resumed interactive session without a role in a set-up
  project without a live lead; not seen live), the cleanup at session end, and whether the
  report gate read the last message or the transcript. The test cases feed
  recorded payload shapes.
- A lead session that was already running when the kit updated has a claim
  without a project root; it counts by its working directory until it
  restarts.
- Sloppy work reaching the owner gets smaller, not zero. Small tasks cost
  more, because a solo session is lead and delegates.

## Consequences

- Easier: the owner gets asked through `AskUserQuestion` with a recommended
  option, and a dropped research candidate keeps its row and reason when the
  brief names a topic. The lead commits, pushes, merges and runs a test file,
  a lint or a type check without a subagent.
- Harder or costlier: a brief takes two or three blocks; a report can bounce
  once; an interactive solo session in a set-up project is lead, so the lead
  guard denies its edits to repo files until it runs
  `ai-kit-claim.sh set role=build`. The guard has gaps, listed in its
  header, that the rule text points to.
- Text only: truth of a brief or report, when to ask, the head lead's right
  to ask across repos, and the owner's approval for a release or deploy.

## Checkpoint to hook map

All files are in `workflow/bin/hooks/` and wired in `workflow/hooks/hooks.json`.
Each hook acts only on the main thread of a session whose claim says
`role=lead`, unless the line says otherwise.

- **Brief out**, `brief-gate.sh` (PreToolUse on `Agent` and `Task`). It reads
  the brief to `builder`, `designer` or `explore`, bare or with a plugin
  prefix; every other type passes, and so does a spawn from inside a
  subagent. It denies a brief that lacks a block with content
  (`lib/has-block.sh`), a `.agents/research/` path in the "Earlier research"
  block that does not exist in the repo or its main checkout (a path may
  hold spaces or start with `./`), and, for build and design, a nested
  `.claude/rules/` file that is not named (or its directory marked "none
  apply"). Other file paths in the block are not checked. An explore denial
  also names the "Dropped" section the report will need. Since 2026-12-23
  (#409) a build or design brief in a github.com repo also needs a line
  `Card: #N` or `Card: none`; an accepted brief moves that card to Doing, and
  a failed move is a message, never a denial.
- **Report in**, `report-gate.sh` (SubagentStop). It reads the subagent's last
  message, or, when that is empty, the last assistant text in the subagent's
  own transcript (`agent_transcript_path`). It sends the report back once
  when its required `##` section is missing or empty
  (`lib/report-sections.sh`): "Dropped" for explore, the built-in one
  included, "Tests" for builder, "Audit evidence" for designer. A builder or
  designer report that stops early passes: its first line reads "Blocked on"
  and a word, or "Blocked:" or "Question:" with a reason that is not "none",
  "n/a" or the like, or its first heading is "Blocked" or "Question". It passes silently
  when neither the message nor the transcript has text.
- **Reply to the owner**, three hooks. `question-gate.sh` (PreToolUse on
  `AskUserQuestion`, every session) denies a question whose first option has
  no "(Recommended" or "(Aanbevolen" mark and, on a pass, writes a marker per
  session. `lead-nudge.sh` (UserPromptSubmit) removes that marker in every
  session and reminds a lead of the reply form. `lead-reply-check.sh` (Stop)
  blocks a reply that does not open with a `yaml` fence holding `Doing:`; it
  reads `last_assistant_message` and falls back to the transcript only when
  that is empty. It then blocks a Needs-you count above 0 without the marker;
  that count comes from `last_assistant_message` only.
- **What a lead may run**, `lead-guard.sh` (PreToolUse on file edits, Bash,
  Paper writes and Chrome tools). It denies work on the main thread and lets
  through the forms `lib/lead-allow.pl` proves (ADR-0017 amendments): a test
  file must exist inside the repository the command runs in, `flutter test`
  needs `--no-pub`, and `gh release create` needs the tag first and is denied
  with `-R`, `--repo`, `--target` or any absolute or `..` path. Runners,
  builds, installs and end-to-end tools count as work behind a wrapper with
  its flags, in a pipe or here-string into a shell, in a command
  substitution and in a `-c` or `eval` body. The lead may also edit the
  loadmaster config. In every session, a subagent's `ai-kit-claim.sh set`,
  `link`, `unlink` or `release` is denied; `show`, `lead` and `prune` pass.
  `review-gate.sh` denies a commit or push of a tree without a
  `/ai:review` APPROVE in every session of a project whose setup marker turns
  it on (the default); `bin/release.sh` commits and pushes inside the script
  and does not reach it.
- **Lead role**, `peer-sessions-check.sh` (SessionStart). It writes the
  claim with the project root, the physical path of the main checkout. In a
  project whose main checkout holds `.ai-kit-setup`, a session takes
  `role=lead` under a lock per project when it has no role, the session
  registry lists it, no live lead claims that root (an older claim without a
  root counts by its working directory), and it is an interactive terminal:
  the registry entry of its live process says `kind` interactive and every
  entrypoint present is `cli`; with no `kind`, `CLAUDE_CODE_ENTRYPOINT=cli`
  alone. Its start context names the lead and the head-lead links, and tells
  a session with another role in a project without a live lead how to take
  the role. `session-reap.sh`, at session start and at session end, removes
  the question markers of the ending session and of dead sessions.
- **Links**, `bin/ai-kit-claim.sh link` and `unlink`. `link` refuses a session
  without a live claim, writes `linked` on the head lead's claim and
  `head_lead` on each linked claim, and removes a session from its old head
  lead's list. `set` refuses the link keys; `release` clears the links of
  its claim at once, and `prune` drops links to dead claims.
- **Research folder.** No hook writes or guards it. The explore agent's own
  instructions make it append-only and refuse to write outside a repository.
  The folder sits in the main checkout; a worktree of a bare repo uses its
  own root, a submodule its own working directory.

## Decision line to section map

Q1 = 1. Q2, Q13 and the explore and empty-block lines = 2. Q3, Q10 and the
report-hook lead-only line = 3. Q4 and the research-agent and folder lines = 4.
Q5, Q7, Q14 and the recommended-option hook = 5. Q6 = 6. Q8 = 7. Q9 = 8 and 9.
Q11 and the setup-marker line = 8. Q12 and the one-head-lead line = 9. Both
lead-rights lines and the project-checks line = 10. Hygiene = 11. The
dropped-duties line = 12. The story-breakdown line = 13.
