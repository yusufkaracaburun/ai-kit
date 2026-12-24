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

Deploying to staging or production is irreversible and visible to others. Wait for an explicit "go", even when CI is green and the PR is merged: the user owns deploy timing for reasons the agent cannot see (manual QA, comms windows, on-call, freezes, another team's release). After a merge or release tag: stop, surface the deploy command(s) with "ready when you are", deploy only when asked; leave a build artifact built and uploaded only if that step is part of the routine PR flow. Schedule-driven deploys (cron, auto-promote) are user-owned infrastructure, not something the agent invents. Pre-authorisation in this conversation ("merge and ship this one") counts and does not carry across sessions; a local dev server is not a deploy.

Show the owner PRs, issues or cards as a table: first in plain words what each is and why it matters, then its state (both from `gh`) and what you need from the owner. The ticket number always has its own column. "Merged, not live" and "open" get separate tables. Say so when an additive change alters no current screen.

An action that needs the owner's yes is asked through `AskUserQuestion` with two options: "GO (agent voert uit)" first and recommended, "NOGO (ik doe het zelf)". NOGO gives the owner a one-line `!` command under 80 characters, run from the repo root with relative paths; a symlink target is relative to the link. A classifier or permission denial stays final, never routed around. Merge order, deploy gates and the deploy report: the ship brief (`triage/SHIP-BRIEF.md`).
