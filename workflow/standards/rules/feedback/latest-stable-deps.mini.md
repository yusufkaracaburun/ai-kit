---
name: latest-stable-deps
description: When adding or upgrading a dependency, use the latest stable release the project accepts; in production-phase repos pair the bump with a migration plan
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
paths: ["**/package.json", "**/composer.json", "**/pubspec.yaml", "**/requirements*.txt", "**/pyproject.toml", "**/Gemfile", "**/go.mod", "**/Cargo.toml", "**/*.lock", "**/pnpm-lock.yaml", "**/package-lock.json"]
weight: medium
repo_age_min_years: 0
---

# Latest stable deps

When you add a dependency, or an upgrade is the task, use the latest
stable release that the project's runtime and peers accept, not whatever version is mentioned in a
six-month-old blog post or your training-data snapshot. Stable means
released, not a release-candidate / alpha / nightly.

## Why

The default LLM failure mode here is "freeze a dep at training-data
version". The named version often:

- has known CVEs the upstream has since patched,
- references APIs that have since been renamed or removed,
- pins the project to an EOL release line.

A one-line check against the upstream registry costs ~5 seconds and
prevents a deferred upgrade later.

In **production-phase** projects this rule changes shape: latest stable
is still the target, but the bump lands with a migration plan and an
explicit window — not in a drive-by commit. The phase is set in
`.ai-kit-setup` under `branches.lifecycle`; see
[`project-lifecycle.mini.md`](../project-lifecycle.mini.md) for the
matrix.

## How to apply

This rule loads when a manifest or lockfile is touched. An install run straight from Bash (`npm install foo@^2`, `composer require foo:^1`) never touches one first — read the manifest before choosing a version, so the rule is in front of you.

1. **Before declaring a version, check the registry.**
   - npm: `npm view <pkg> version`
   - PyPI: `pip index versions <pkg>` (or `pip install <pkg>==` and read
     the error)
   - Composer: `composer show <pkg> --available | head`
   - Cargo: `cargo search <pkg> --limit 1`
2. **Quote the actual version** in the manifest. Write the range the way the
   manifest already writes its ranges; a bump for one fix takes the smallest
   version that has the fix.
3. **In production phase**, file the bump as its own PR (or its own
   commit) with a one-line migration note: breaking changes since the
   previous version, runtime/SDK assumptions touched, smoke-test plan.
4. **Avoid pre-release tags** unless the user asked for them
   (`-rc.*`, `-alpha.*`, `-beta.*`, `-nightly`).

## When to skip

- The user explicitly pinned the version with a reason ("stay on 4.x,
  5.x changed the validator").
- The repo has a documented dep-pinning policy (a lockfile policy doc,
  Dependabot config that gates major bumps, etc.) — follow the policy.
- Pre-release software is the upstream's only available channel for the
  feature you need; document the choice in the PR.

## See also

- [`project-lifecycle.mini.md`](../project-lifecycle.mini.md) — phase
  matrix for dep-bump conservatism.
- [`twelve-factor.mini.md`](../twelve-factor.mini.md) — dependency
  isolation principle.
