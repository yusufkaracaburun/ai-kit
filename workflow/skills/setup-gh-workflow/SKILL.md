---
name: setup-gh-workflow
description: Install ai-kit's GitHub workflow hygiene, issue templates with DoR/DoD checklists, two workflows (close→DoD check, label→DoR check, auto-promote Backlog→Next), epic/* + area/* + triage labels (P0-P3 + status:in-progress only without a board), a PR template, and branch protection. Tier-A, fires from `/ai:setup` when a GitHub remote is detected. Dutch default; `--lang en` for English. Use when user wants to set up GH issues + Projects with enforced DoR/DoD, or invokes `/ai:setup-gh-workflow`.
---

# Setup GitHub workflow

Install `.github/ISSUE_TEMPLATE/` (epic, story, task, bug, spike and idea templates; all but idea carry a DoD, story and spike also a DoR), two `.github/workflows/` files (DoR/DoD enforcement + auto-promote Backlog to Next), a PR template, branch protection, and a bulk label set into the current project. Adopt-as-pattern from the portal app (`/should-i-use` verdict 2026-05-23), battle-tested, parsing logic verbatim.

## When to invoke

Trigger phrases:

- "set up GH issues + Projects"
- "wire DoR/DoD enforcement"
- "scaffold GitHub workflow"
- "install the issue templates"
- `/ai:setup-gh-workflow [--lang en]`

Also fires automatically as part of `/ai:setup` when the project has a GitHub remote — silent skip on non-GH remotes; never asks for opt-in.

**Not this skill** — use [`to-issues`](../to-issues/SKILL.md) when you want to *break down a plan* into N stories. `setup-gh-workflow` scaffolds the templates + workflows themselves; `to-issues` populates them later. Use [`to-prd`](../to-prd/SKILL.md) in Idea mode when you want to park a single lead — that opens one issue + roadmap entry; this skill is the one-time platform setup.

## What it installs

| Artifact | Purpose |
| -------- | ------- |
| `.github/ISSUE_TEMPLATE/epic.md` | Epic: goal, done when, out of scope, DoD. Its stories hang under it as sub-issues |
| `.github/ISSUE_TEMPLATE/story.md` | Story template: Triage / Scope / Acceptance / DoR / DoD |
| `.github/ISSUE_TEMPLATE/task.md` | Small maintenance or a separate subtask: what, acceptance criteria, DoD |
| `.github/ISSUE_TEMPLATE/spike.md` | Time-boxed research template — adds Time-box + ADR-output DoD |
| `.github/ISSUE_TEMPLATE/bug.md` | Bug template: steps, expected, actual, where, acceptance criteria with a regression test, DoD |
| `.github/ISSUE_TEMPLATE/idea.md` | Not decided or started: what, why, when to pick up. No DoR/DoD |
| `.github/ISSUE_TEMPLATE/config.yml` | Disables blank issues; links to the project board when one is found, else carries no board link |
| `.github/workflows/dor-dod-enforcement.yml` | On close → check DoD, reopen if unchecked. On close of an epic (issue type Epic or Feature) → reopen it and comment its open sub-issues that lack a later label (`na-migratie` by default, repo variable `LATER_LABEL` overrides). The list has number and title, no board Status: `GITHUB_TOKEN` cannot read Projects boards. On `labeled status:in-progress` → check DoR, strip label if unchecked. |
| `.github/scripts/epic-open-sub-issues.sh` | The epic close check the workflow runs |
| `.github/workflows/auto-promote-ready.yml` | Backlog → Next on board when DoR all checked + priority (Priority issue field, or a `P[0-3]-*` label) + an `area/*` label set. Forward-only. |
| `.github/workflows/gitleaks.yml` | Blocks secrets *added* by the pushed range — not full history, which goes red forever on any pre-existing finding. `ai-kit-secrets-gate.sh` checks for this file. |
| `.github/workflows/quality-gate.yml` (Laravel only) | Laravel repo (composer.json requires `laravel/framework`): Pest arch presets (`tests/Arch/PresetsTest.php`) and Larastan. One baseline per tool: `.github/quality-gate/pest-arch-baseline.txt` and `phpstan-baseline.neon`. The baselines and the arch test are never overwritten, `--force` included. Only violations missing from a baseline fail. A minimal `phpstan.neon` when the app has none. The workflow header has the two commands that fill the baselines. |
| `.github/PULL_REQUEST_TEMPLATE.md` | DoR/DoD PR checklist — scaffolded only when absent from all three GitHub-honored paths |
| Branch protection on the default branch | `gh api PUT` — ≥1 approving review, no force-push, no deletion. A Laravel repo also gets `quality-gate` as a required status check. 403 → prints manual checklist, exits 0 |
| Labels (via `gh label create --force`) | Priority `P0-critical`…`P3-low` (skipped when the repo has a board) · epics `epic/core`, `epic/ux` · areas `area/backend`, `area/frontend`, `area/infra`, `area/docs` · flow `status:in-progress` (skipped when the repo has a board) · triage `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix` · later `na-migratie` (same name under `--lang en`; repo variable `LATER_LABEL` renames it, then create that label by hand) |

## Process

### 1. Run the bootstrap script

```bash
bin/setup-gh-workflow.sh /path/to/project              # Dutch templates (default)
bin/setup-gh-workflow.sh /path/to/project --lang en    # English templates
bin/setup-gh-workflow.sh /path/to/project --dry-run    # preview only
```

The script:

1. **Detects** the GitHub remote (`git remote get-url origin`). Silent exit if not `github.com`.
2. **Copies** templates + workflows from `context/templates/github/`. **Never overwrites** existing files — pass `--force` to opt in. A repo that still has `feature.md` gets one line saying `story.md` replaces it; nothing is renamed.
3. **Bulk-creates labels** via `gh label create --force` (idempotent — updates color/description on re-run). When the repo's open issues are on a Projects v2 board, it skips `P0-P3` and `status:in-progress` and prints one line why: the Priority field and the Doing column are the source there.
4. **Detects** existing GitHub Project for the repo owner (user or org); if found, resolves the Status field ID + the Next option ID via `gh api graphql`, substitutes them into `auto-promote-ready.yml`, puts the board URL in `config.yml`, and pins it as `.branches.board_url` in `.ai-kit-setup` when that marker exists and the key is unset (`ai-kit-issue-meta.sh` then uses that board). If no project board, prints the manual setup steps and drops the board link from `config.yml`.
5. **Scaffolds** `.github/PULL_REQUEST_TEMPLATE.md` — skipped when a template already sits at any of the three paths GitHub honors.
6. **Applies** branch protection on the default branch (≥1 approving review). A 403 means no admin scope: the script prints the exact `gh api PUT` command for an admin and exits 0. Drift warns, never breaks.

### 1b. Laravel repo: fill both baselines before the gate is required

The installer ships empty baselines. Without filled ones the gate is red on day 1 on every existing violation and gets switched off. So in a Laravel repo (composer.json `require` has `laravel/framework`), check for `vendor/` after step 1:

- **`vendor/` exists:** do the heavy-run check (global CLAUDE.md, the `ps` grep), wait if another run holds the machine, and fill both baselines in the app:
  ```bash
  nice -n 10 vendor/bin/phpstan analyse --generate-baseline
  COLUMNS=1000 nice -n 10 vendor/bin/pest tests/Arch --colors=never | grep -o "Expecting '.*" | sort -u > .github/quality-gate/pest-arch-baseline.txt
  ```
  Commit both baselines in the same commit as `quality-gate.yml`, so the first run of the required check already reads them.
- **`vendor/` missing:** tell the user that the baselines are still empty and that `composer install` is the next step. Do not commit or merge `quality-gate.yml` until `composer install` has run and both baselines are filled as above. Meanwhile other PRs wait on "quality-gate: Expected"; that is accepted.

A `warn: composer.json require-dev lacks <package>` line means the gate cannot run. Tell the user to add that package first.

### 2. Manual follow-ups the script prints

Two things the script intentionally does not do silently (config anti-pattern):

- **Project board creation** — the script never auto-creates a Project. If none exists, it prints:
  ```bash
  gh project create --owner <owner> --title "<repo> board"
  ```
  After creating it, add a Status field with options Backlog / Next / Doing / Blocked / Done, then re-run `setup-gh-workflow.sh` to substitute the resolved IDs.

- **`PROJECT_TOKEN` secret** — `auto-promote-ready.yml` needs a PAT (Personal Access Token classic with `project` + `repo` scope, OR fine-grained PAT with Projects:read+write + Issues:read + user-projects scope). `GITHUB_TOKEN` cannot touch Projects v2. The script prints:
  ```bash
  gh secret set PROJECT_TOKEN --repo <owner>/<repo>
  ```

### 3. Customize labels per project

`epic/core` and `epic/ux` ship as placeholders. Rename them per project — a story under an epic carries its `epic/*` label; a card without an epic has none.

`area/*` defaults cover backend / frontend / infra / docs. Adjust to your project's modules (e.g. the portal app uses `area/portal` / `area/partner` / `area/admin` / `area/backend`).

## After install

Every new issue must carry:

- A priority: the Priority issue field (Urgent / High / Medium / Low), or one `P[0-3]-*` label if the repo has no field.
- One `epic/*` label when it belongs to an epic.
- One or more `area/*` labels (where in the codebase).

To start work, move the card to Doing on the board. In a repo without a board, add `status:in-progress`. The DoR workflow strips the label if any DoR checkbox is unchecked. To close, every DoD checkbox the issue has must be ticked or the close workflow reopens the issue. An epic also needs its sub-issues closed, or labelled with the later label when they may land after it.

Issues already on the project board with all DoR checkboxes + a priority and an `area/*` label auto-promote Backlog → Next. Cards without a DoR (epic, task, bug, idea) do not auto-promote; move them by hand.

## Boundaries

- **Existing files never overwritten** — `--force` is opt-in. Bootstrap is safe on a repo that already has its own templates.
- **Silent skip on non-GitHub remotes** — GitLab / Bitbucket / no-remote projects get nothing.
- **No auto-project-create** — projects v2 needs a PAT secret; auto-create + auto-secret hides what the workflow needs. Detect-only, print manual steps.
- **Dutch templates default** — the portal app source language. English variant via `--lang en` flag.

## Flags

| Flag | Behaviour |
| ---- | --------- |
| `--lang nl` (default) | Dutch issue templates |
| `--lang en` | English issue templates |
| `--force` | Overwrite existing template + workflow files |
| `--dry-run` | Print actions, change nothing |
| `--no-labels` | Skip label creation (manual creation later) |
| `--no-project` | Skip project-board detection + placeholder substitution |
| `--no-pr-template` | Skip PR-template scaffold |
| `--no-protection` | Skip branch protection (leave the default branch unprotected) |
| `--quiet` | Only print errors |

## Outputs

- `.github/ISSUE_TEMPLATE/{epic,story,task,bug,spike,idea}.md` and `config.yml` in the project
- `.github/workflows/{dor-dod-enforcement,auto-promote-ready,gitleaks}.yml` in the project
- `.github/scripts/epic-open-sub-issues.sh` in the project
- Laravel repos: `.github/workflows/quality-gate.yml`, `.github/scripts/arch-baseline-check.sh`, `tests/Arch/PresetsTest.php`, both baselines, and `phpstan.neon` when absent
- Labels in the GitHub repo (idempotent)
- Substituted Project IDs in `auto-promote-ready.yml` + project board URL in `config.yml` if a project board exists
- `.github/PULL_REQUEST_TEMPLATE.md` when no PR template existed
- Branch protection on the default branch, or an admin fallback command when the PUT is refused
- Console reminders for PAT secret + manual project-board creation if needed
