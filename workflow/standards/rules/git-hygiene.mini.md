---
name: git-hygiene
description: Branch naming, Conventional Commits, issue keywords, merge strategy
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

**Branches:** `feat/<area>-<desc>`, `fix/<area>-<desc>`, `chore/<area>-<desc>` (deps, CI, docs-only). No PR titles or bare ticket numbers as names, no deep slashes.

**Commits:** Conventional Commits, imperative subject ≤ 72 chars, scope recommended:

```
<type>(<scope>): <subject>

<body: why, wrapped at 80; the diff already shows what>

<footers: Fixes #123, BREAKING CHANGE:, Co-Authored-By:>
```

Types: `feat`, `fix`, `chore`, `docs`, `refactor`, `test`, `ci`, `perf`. Stage by path and read `git diff --staged` before every commit; the commit guard denies `git commit -a`/`-am` and `--no-verify`. Fix a failing hook at its cause. No absolute user paths in committed files.

**Issue keywords.** `closes`/`fixes`/`resolves` (and `fix`, `fixed`, `close`, `closed`, `resolve`, `resolved`) before `#N` close that issue on merge; the parser reads keyword + number, not your sentence, so "does not fix #134" still closed an issue. Reference without closing with `refs #N` / `see #N`; to close, put it on its own line.

**PRs and merge:** title in the Conventional Commits form the squash commit will carry; body, size and base per the ship brief (`triage/SHIP-BRIEF.md`), epic branches per `/ai:to-issues`. Squash + merge by default; rebase + merge only for individually clean commits; merge commits only if the project chose them.

**Worktrees:** run a real `composer install` / `pnpm install` there (a heavy run). Never symlink `vendor/` or `node_modules/` to another checkout: the suite then tests the origin tree, and a package script can delete modules through the link.

**Ask first:** force-push (even your own branch: paste the command, wait), pushing straight to main, `git reset --hard` / `git clean -fd` / `git checkout --` over uncommitted work (say what is lost), amending a published commit.
