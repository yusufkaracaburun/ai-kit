---
name: git-hygiene
description: Branch naming, Conventional Commits, PR conventions, merge strategy
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Git hygiene

Conventions for every commit, branch and PR; `/ai:to-issues` and `/ai:tdd` apply them unprompted.

## Branches

`feat/<area>-<desc>`, `fix/<area>-<desc>`, `chore/<area>-<desc>` (deps, CI, docs-only). No PR titles or bare ticket numbers as names, no deep slashes.

## Commits

Conventional Commits, imperative subject ≤ 72 chars, scope recommended:

```
<type>(<scope>): <subject>

<body — why, wrapped at 80; the diff already shows what>

<footers — Fixes #123, BREAKING CHANGE:, Co-Authored-By:>
```

Types: `feat`, `fix`, `chore`, `docs`, `refactor`, `test`, `ci`, `perf`. Never `--no-verify`; fix a failing hook at its cause, a wrong hook in its own commit.

**Stage by path, never `git commit -a` / `-am`.** `-a` sweeps in every modified tracked file, including work another session wrote; with more than one session open that is the normal state. Read `git diff --staged` before every commit.

**Issue keywords.** `closes`/`fixes`/`resolves` (and `fix`, `fixed`, `close`, `closed`, `resolve`, `resolved`) before `#N` close that issue on merge; the parser reads keyword + number, not your sentence, so "does not fix #134" still closed an issue. Reference without closing with `refs #N` / `see #N`; to close, put it on its own line.

## Pull requests

- Base: the project's main branch, or `epic/<name>` for a story of an epic.
- Project template if present; otherwise **Summary** (what + why), **Test plan** with before/after evidence (the test that failed and now passes, output, or a screenshot for a visual change), **Merge danger** (one-way or two-way door, and the blast radius), **Out of scope**. Door and blast radius from mattpocock/skills abeeaf9.
- Show the change in the body with the smallest view that makes it clear, also under a project template: changed text or copy gets a table (where, old, new); UI uses the before/after screenshot from the test plan; a changed flow, state machine or data shape gets a mermaid block; a refactor or backend change with no visible behaviour gets one line saying so, no picture.
- Diff ≤ 400 lines where possible; split into stories (`/ai:to-issues`). Link issues with `Fixes #N`. Title in the Conventional Commits form the squash commit will carry.

## Epic branches

For stories that only make sense reviewed together. `epic/<name>` is cut from main once; story branches keep their normal prefix and target it (`gh pr create --base epic/<name>`); the epic lands on main as one PR at the end. `/ai:to-issues` asks which model applies before publishing.

**Never merge a story into the epic branch locally.** Once its commits are in the base, GitHub refuses to open the PR (`422 There are no new commits between base branch and head branch`) and the story lands with no PR and no merge record. Push, open the PR against `epic/<name>`, merge there.

Review an epic in a worktree (`git worktree add .agents/worktrees/<name> epic/<name>`) and run a real `composer install` / `npm install` in it: a worktree shares only tracked files, and symlinked `vendor/` resolves Composer's autoload paths against the checkout it was built in, so the suite tests the *origin* tree and passes for the wrong reason. The same goes for node in any worktree under `.agents/worktrees/`: run a real `pnpm install` / `npm install` there (a heavy run, so it waits its turn) and never symlink `node_modules/` to another checkout, because a package-manager script can remove the modules dir through the link.

## Merge strategy

Squash + merge by default → one conventional commit on main. `rebase + merge` only when the branch's commits are individually clean and intentional. Plain merge commits only if the project chose them.

## Ask first

Force-push (even your own branch — paste the command, wait), pushing straight to main, `git reset --hard` / `git clean -fd` / `git checkout --` over uncommitted work (say what is lost), amending a published commit.

## Before commit

- [ ] Staged by path; `git diff --staged` read and contains only your change
- [ ] Branch name and commit subject follow the convention; body says why
- [ ] No `--no-verify`, no stray `fix`/`close`/`resolve` before a `#N`
- [ ] No secrets, no absolute user paths; tests pass locally
