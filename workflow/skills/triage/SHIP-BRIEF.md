# Ship brief

A lead does the commit, the push and the merge itself once `/ai:review` approved the staged tree; a merge still needs the owner's quoted yes. The steps `lead-guard.sh` denies a lead (a branch switch, deleting a squash-merged branch, editing a comment through the API) go to an agent with this brief. So does a deploy, after the owner approved it, and every step for a session that is not lead. One change gets one ship brief. A single general-purpose subagent (Task tool) runs commit, PR, merge and deploy, in that order, and stops at the first red check or at a deploy the user has not approved. A batch is the one exception to one change per brief: several branches, each reviewed and approved in turn in this worktree, ship in one run. One spawn for the whole chain, because a spawn per step mostly pays start-up cost.

Skills that hand off to it: `to-prd` (Idea mode), `autonomous`, `harvest`, `diagnose`.

## Rules for the subagent

- Precondition: the staged tree carries a `/ai:review` APPROVE; stage nothing beyond the reviewed paths. In a batch this holds per branch.
- Batch: push each branch by name in one command, `git -C <path> push origin a b c`; never `--all` or a bare `:`, which the review gate denies.
- Run the steps in order; skip a step only when its field says `none`.
- Stage by path and read `git diff --staged` before the commit. Never `git commit -a`, `--no-verify` or a force push.
- Run git as `git -C <literal absolute path>`, no `cd … &&`, no shell variables: the review gate denies a commit or push whose repo it cannot read from the command.
- A failed hook, a denied commit or push, or a red CI check is a stop: report the command and its output, change nothing else.
- Merge only when the field says so and the project's merge policy allows it. Deploy only when the user approved this deploy in this conversation; otherwise stop before it and print the deploy command (see the `deployment-on-demand` rule).
- After a squash merge, delete the local branch only once `gh pr view <n> --json state` says `MERGED`: switch to the base, then `git branch -D <branch>`. `-d` refuses it, because squashed commits are not ancestors of the base. Before `-D`, `git rev-parse <branch>` must equal `gh pr view <n> --json headRefOid -q .headRefOid`; if not, stop and report the local commits the PR lacks. A branch checked out in a linked worktree needs `git worktree remove <path>` from the main checkout first, since the switch and the delete both fail there; if it refuses a dirty worktree, stop and report, never `--force`. This step also applies when the lead merged itself and hands only the branch delete to this brief.
- Never `git reset`, `git checkout --`, `git stash` or `git clean`.
- A migration under the owner's GO runs its dry run first (`--pretend` for Laravel, `--dry-run` where the command has one); errors or a wider effect than expected are a stop: report, do not run it for real.
- **Card boxes, before the push or merge that closes a card** (also an epic, with its Done when and Definition of Done). The boxes are those under Acceptance criteria, Done when and Definition of Done; a card without any skips this rule and the next two.
  1. Proof per box: the PROVEN entries of the verifier the brief quotes (autonomous runs), or evidence you produced or were given yourself (lead runs): a commit, test output, `file:line`, a measurement. No evidence for that one box: it stays open. A box ticked before you came counts as open too until you have evidence for it, although the script does not print it.
  2. After the commit, post one evidence comment on the card: the SHA, and per box its evidence or why it stays open. A quoted review or verifier report goes in there. Keep the comment's URL.
  3. Write the proven boxes' exact text, one per line, to a file and run `bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-tick-dod.sh" N <file>`. It ticks those boxes only and prints each one that stays open. A refusal is a stop before the push; never edit the body another way.
- **A box stays open: no closing keyword.** Write `Refs #N` in the commit message, PR title and PR body, and name the open boxes in the report. Decide this before the commit; when the script prints an open box you did not expect, stop before the push.
- **Post-merge boxes** (proof exists only after the push or merge, such as sub-issues closed or the commit on main) stay open until then. After the push or merge that lands it on the base, prove each by its command, tick it with the same script, add the merge SHA and its evidence to the same comment (`gh api -X PATCH repos/{owner}/{repo}/issues/comments/<id> -F body=@<file>`), and only when no box is open any more: `gh issue close N`. When this brief lands nothing on the base, the PR body lists those boxes with their commands.
- After a merge for `Fixes #N`, check the issue closed: `gh issue view N --json state`. A merge into an `epic/*` branch does not auto-close, so close it with `gh issue close N --comment "Shipped in <PR url>"`. Once it is closed, on a repo with a board, always move its card to `Done` (idempotent, also on a board of another owner) with `bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-issue-meta.sh" N --status Done`. A `refs #N` story stays open. After the merge a hook lists the named cards that are still open: handle each one, or name it in the report.

## PR body

- Base: the project's main branch, or `epic/<name>` for a story of an epic.
- The project template if present; otherwise **Summary** (what and why), **Test plan** with before/after evidence (the test that failed and now passes, output, or a screenshot for a visual change), **Merge danger** (one-way or two-way door, and the blast radius), **Out of scope**. Door and blast radius from mattpocock/skills abeeaf9.
- Show the change with the smallest view that makes it clear, also under a project template: changed text or copy gets a table (where, old, new); UI uses the before/after screenshot from the test plan; a changed flow, state machine or data shape gets a mermaid block; a refactor or backend change with no visible behaviour gets one line saying so, no picture.
- Diff ≤ 400 lines where possible; split larger work into stories (`/ai:to-issues`). Title in the Conventional Commits form the squash commit will carry.

## Merge and deploy

- **Merge first.** `/ai:review` APPROVE, then the full suite once on that approved tree: before the merge, or before the push when the change goes to the base without a PR. A green run of that same tree is reused, CI included. A red or missing run stops the merge and the push. A fix runs its affected tests, goes back to `/ai:review`, and the newly approved tree gets its own full run. Merge only on the user's quoted yes. After the merge the suite runs again only when the base moved since that run: `git rev-parse <sha>^{tree}` of the merge differs from the tested one. Then delete the merged branch and its worktree, board Status Done. A migration stops the flow until the owner answers GO or NOGO.
- **GO or NOGO.** Every action that needs the owner's yes is asked through `AskUserQuestion` with two options: "GO (agent voert uit)" first and recommended, "NOGO (ik doe het zelf)". GO: an agent runs it through this brief. NOGO: the owner gets the one-line `!` command, under 80 characters so a terminal does not wrap it, run from the repo root with relative paths, never absolute user paths. A symlink target is relative to the link itself: `! ln -s ../../../.env .agents/worktrees/<name>/.env`. A classifier or permission denial stays final: only the owner runs it then, never routed around.
- **Deploy after the go.** The lead hands the deploy to its own background agent with this brief and checks the report; a session without a lead runs it the same way or itself. The brief names the exact SHA and the PRs it holds. Each gate is a hard stop: the remote head equals the SHA (`git ls-remote`); `git diff --stat <live>..<sha>` lists exactly the expected files (an extra file stops it); the stack's syntax check passes per changed file; the suite is already green on that SHA's tree (`git rev-parse <sha>^{tree}`), so it is not rerun; no other heavy run on the machine. Then the project's deploy command, then one combined read-only check on the server: smoke request 200, today's error count, disk use and, where the project has them, the live release pointer, workers and per-tenant proof that a migration's schema change landed. The agent never rolls back on its own; it reports the rollback command. The session that started the deploy tells each dependent peer in one line that it started.

## Template

```markdown
## Ship brief

**Change:** one line, plus the issue it closes (`Fixes #N`) or refers to (`refs #N`)
**Boxes:** the verifier's `## Boxes` entries and the review verdict, or `own evidence`, or `none` (no card, or no boxes on it)
**Paths to stage:** every path, one per line
**Branch:** `<name>` from `<base>` (batch: every branch, one per line); `git switch -c` when HEAD is not on it (uncommitted work carries over), or `none` to commit on the current branch
**Commit message:** Conventional Commits subject, body says why
**PR:** title and body (see PR body above) against `<base>`, or `none`
**Full run:** `<tree id>` green, command and count line, or `run it before the merge or push`
**Merge:** `squash` / `rebase` / `none`
**Deploy:** the project's deploy command, or `none`
**After:** the branch to leave HEAD on, or `stay`
```

## Report

```markdown
## Shipped
- Commit: <sha> <subject>
- PR: <url> | none
- Merge: <state> | none
- Deploy: <state> | not approved: <command> | none
- #N closed, board Done | #N open: <why, for example open boxes, refs story or no board>
- Boxes: <n> ticked, evidence <comment url> | open: <box and reason, one per line> | none

## Stopped at
<step, exact command, the failing output's decisive line>   (omit when nothing stopped)
```

After a deploy, the session reports to the user: status block, release stamp, a table of the PRs that went live (in plain words what each is and why it matters, then its state, the number in its own column), 2-3 bullets (migrations, smoke, errors with an honest caveat when the evidence is thin, disk and workers), then the open cards in the same table form, with what is needed from the user. Each dependent peer gets the stamp and the smoke result in one message.
