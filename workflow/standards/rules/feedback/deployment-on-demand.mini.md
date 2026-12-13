---
name: deployment-on-demand
description: Never deploy without explicit user request; green CI is not authorisation to ship
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Deployment on demand

Deploying to staging or production is irreversible and visible to others. Wait for an explicit "go", even when CI is green and the PR is merged: the user owns deploy timing for reasons the agent cannot see (manual QA, comms windows, on-call, freezes, another team's release). After a merge or release tag: stop, surface the deploy command(s) with "ready when you are", deploy only when asked; leave a build artifact built and uploaded only if that step is part of the routine PR flow. Schedule-driven deploys (cron, auto-promote) are user-owned infrastructure, not something the agent invents. Pre-authorisation in this conversation ("merge and ship this one") counts and does not carry across sessions; a local dev server is not a deploy. See `release-it.mini.md`, `project-lifecycle.mini.md`.

## Overview, deploy and report

- **Overview.** Any list of PRs, issues or cards for the user is a table: number, title (fetched with `gh`), status or "when". Never a bare number. "Merged, not live" and "open" get separate tables. Asked to explain: one row per PR with what it does and the screen or user need behind it; say so when an additive change alters no current screen.
- **Merge first.** `/ai:review` APPROVE, suite green on the PR head, merge only on the user's quoted yes, suite again on the merge SHA, delete the merged branch and its worktree, board Status Done. A migration stops the flow until the owner answers GO or NOGO.
- **GO or NOGO.** Every action that needs the owner's yes is asked through `AskUserQuestion` with two options: "GO (agent voert uit)" first and recommended, "NOGO (ik doe het zelf)". GO: an agent runs it through the ship brief; a migration runs its dry run first (`--pretend` for Laravel, `--dry-run` where the command has one), then for real under the same GO, and the agent stops and reports when the dry run errors or touches more than expected. NOGO: the owner gets the one-line `!` command, under 80 characters so a terminal does not wrap it: run from the repo root with relative paths, never absolute user paths. A symlink target is relative to the link itself: `! ln -s ../../../.env .agents/worktrees/<name>/.env`. A classifier or permission denial stays final: only the owner runs it then, never routed around.
- **Deploy after the go.** After the owner's go for this deploy, the lead hands it to its own background agent through the ship brief and checks the report; a session without a lead runs it the same way or itself. The brief names the exact SHA and the PRs it holds, and these gates, each a hard stop: the remote head equals the SHA (`git ls-remote`); `git diff --stat <live>..<sha>` lists exactly the expected files (an extra file stops it); the stack's syntax check passes per changed file; the suite is already green on that SHA, so it is not rerun; no other heavy run on the machine. Then the project's deploy command, then one combined read-only check on the server: smoke request 200, today's error count, disk use and, where the project has them, the live release pointer, workers and per-tenant proof after a migration that the schema change landed. The agent never rolls back on its own; it reports the rollback command. The session that started it tells each dependent peer in one line that the deploy started.
- **Report.** Status block, release stamp, a table of the PRs that went live, 2-3 bullets (migrations, smoke, errors with an honest caveat when the evidence is thin, disk and workers), then the open-cards table for what comes next. Each dependent peer gets the stamp and the smoke result in one message.
