---
name: optimize
description: Measure and cut dead code, packages, Docker images, test suites and laptop load. Refuses without a baseline number. Use when the user says "clean up dead code", "remove unused packages", "speed up the Docker build", "shrink the image", "tests are slow", "too many tests", "lint rules instead of tests", "laptop overloaded", "ruim op", "dode code", "ongebruikte packages", "te veel tests", "tests zijn traag", "laptop overbelast", "Docker gebruikt te veel geheugen", or "/ai:optimize".
---

# Optimize

Own one measured reduction: take a baseline, change what the evidence supports, measure again and report the difference.

## Not this skill

- **Find and judge problems without changing anything** → [`audit-architecture`](../audit-architecture/SKILL.md).
- **Fix one finding from an audit report, one commit per finding** → [`audit-fix`](../audit-fix/SKILL.md). It cannot follow the orphans a removal creates.
- **Leftovers in a diff you are about to merge** → [`review`](../review/SKILL.md).
- **A slow query or page, or one failing or flaky test** → [`diagnose`](../diagnose/SKILL.md). A slow or bloated suite is mode `tests`.
- **Writing missing tests** → [`tdd`](../tdd/SKILL.md).

## Modes

Pick one per run. The user names it, or ask with `AskUserQuestion`, the likeliest mode first and marked recommended.

| Mode | Reduces | Baseline number |
| ---- | ------- | --------------- |
| `dead-code` | unused exports, files, methods, constant flags, bash or JS scripts without a caller | lines of code (`cloc` or `git ls-files \| xargs wc -l`) |
| `deps` | unused npm and Composer packages, duplicate lockfile entries | package count from the manifest and the lockfile |
| `docker` | cache-busting layer order, build-only files in the final image | image size (`docker image ls`), cold build time (`docker build --no-cache`) and warm build time after a one-line source edit |
| `tests` | costly test setup, duplicate and worthless tests, tests a type or lint rule replaces, needless full runs | wall and CPU time of one full run, test and assertion counts |
| `machine` | load, memory, Docker memory, disk on this computer | load, memory pressure, swap activity, Docker memory and disk |

For `tests` also read [TESTS.md](TESTS.md), which fills in the five steps. For `machine` follow [MACHINE.md](MACHINE.md) instead of the five steps. Open neither for another mode.

A new mode needs a baseline number and a real repo or machine that needed it.

## Heavy runs

Every full suite, production build, image build and dependency install runs through the machine's heavy-run budget:

```bash
bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-heavy-run.sh" <cmd>
```

Exit 75 means the budget is still full: run the same command again right away, at most 3 runs in total, then report it and stop. Run the suite in the project's own image, or with its locale and services: elsewhere it fails for the wrong reason and the comparison is false.

## The five steps

### 1. Baseline

Work on a clean branch (`chore/<area>-<desc>`) or in a git worktree of its own under `.agents/worktrees/<name>` inside the project. Never on the main branch with uncommitted work, never in a checkout another session uses. A worktree needs its own real dependency install, never a symlink to another checkout.

Record before touching anything:

- The mode's number from the table above.
- The full suite: the names of the failing tests and the assertion count, not only the exit code. A saved full run of this commit in this environment counts. Vitest and Jest print no assertion total: count the `expect` calls and label it a source count.
- `docker` mode instead: the built image starts and passes its health check or smoke command. Run the full suite only when it runs inside that image.
- The static checks the project runs (type check, linter, PHPStan or Larastan, `tsc --noEmit`).

If you cannot measure the baseline, stop and say why. A red baseline is recorded as it is, never fixed in this run; it is the reference for the after-run.

### 2. Evidence per candidate

Read the project's keep list first: `CLAUDE.md`, `AGENTS.md`, `docs/adr/`, `docs/decisions.md`, vendored folders, anything marked generated or locked. Those paths are off limits.

Then gather evidence for each candidate from a tool that resolves references, and note the tool and its output line. A name search alone is never evidence.

Never add a scan tool to the manifest or lockfile: it changes the number you are measuring. Run it ad hoc: `npx` for JS, and for PHP a scratch directory outside the repo (`composer require --working-dir=<tmp>`). `shipmonk/dead-code-detector` is a PHPStan extension: run it with a temporary `phpstan.neon` outside the repo that includes the project's config and the extension's `rules.neon`, and analyse `src` and `tests` together. If it cannot run or is not allowed, ask with `AskUserQuestion`, or use the compiler's own reference data.

- JS and TS: `knip` for unused files, exports and packages.
- PHP: core PHPStan finds unused private members and unreachable code only. For unused public methods use `shipmonk/dead-code-detector`. It switches on its Laravel and Eloquent conventions only when it finds those Composer dependencies: from a scratch directory, set `shipmonkDeadCode.usageProviders.<name>.enabled: true`. Its list has gaps, so still check the framework-loaded trap below. `composer-unused` for packages.
- Framework: its own listing (`php artisan route:list`, `event:list`, `schedule:list`).
- Docker: which layer rebuilds after which edit. Edit one source file, rebuild, and read which steps miss the cache.

Before removing anything, show one table (candidate, evidence tool and line, size) and the expected gain, and ask with `AskUserQuestion`: "remove these N" first and marked recommended. Each later round asks again, showing only its new candidates.

### 3. Remove in rounds

Remove the proven candidates, then rescan with the same tools. In `docker` mode a round is one layer change, measured again before the next. A removal often orphans its own callees, which show up dead only in the next round. Keep going until a rescan finds nothing but documented exceptions. Stop after 5 rounds and report what the rescan still finds.

Never prune to win a build measurement: the build cache is shared by every project on the machine. Use `--no-cache` on the one build instead. Only `machine` mode may prune the build cache, after the owner's GO; no mode runs `docker system prune`.

Run the static checks after each round. A round that turns them red is undone before the next one starts.

### 4. Compare

Run what the baseline ran again, once, on the final tree and in the same environment. Compare failing test names and assertion counts, not only exit codes. Explain every difference:

- Failed before and still fails: unchanged, say so.
- A new failure: the removal broke something. Put the candidate back first and rerun; if the failure goes away, name the test that depends on the candidate and keep it. Report it as a failure either way, never call the run done.
- `deps` mode: list every version that changed in the production dependency tree after a removal or dedupe (`npm ls --all --omit=dev`, `pnpm ls --prod --depth Infinity`, `composer show --no-dev`, before and after).
- Fewer assertions: find the cause, never assume it. (a) A test that asserts once per source file now sees fewer files. (b) A new failure stopped a test before its later assertions. (c) A test was removed with the code; name it and say whether the code it covered is also gone.

### 5. Report

Format below, then hand off.

## Stack traps

For `dead-code` and `deps`. Each of these looked dead to a scan and was not.

- **Framework-loaded code.** Commands loaded from a configured directory, observers, `prunable()`, `withValidator()`, Eloquent relations, routes, service provider entries, build entrypoints. Nothing imports them. Check the framework's listing before you call it dead.
- **Name collisions.** A live method looks unused when its callers are taken for something else with the same name: a test's `->paid()` dismissed as a factory state call got a live method deleted. A dead method looks used when another class has a live method of the same name. Resolve every call by class and type, not by string.
- **Barrel re-exports and router files.** A default re-exported through an `index.ts` or registered in a router reads as unused to some tools. In one run 3 of 4 such reports were false. Follow the re-export to its real importer.
- **Single-file components** (`.vue`, `.astro`, `.svelte`). A TypeScript-only scan cannot see their imports. Report, do not delete.
- **Peer dependencies.** A package no file names can still be a required peer of another package (3 of 4 checked in one run). Check `peerDependencies` of every installed package before removing it.
- **Package discovery.** A Composer package registers itself through `extra.laravel` in its own `vendor/<pkg>/composer.json`, with no `use` statement in the app. The app's `extra.laravel.dont-discover` turns that off. Check both, or `bootstrap/cache/packages.php`, before removing it.
- **Scripts.** No trace in the Makefile, CI, `package.json` or `composer.json` scripts, cron, Dockerfile or docs can still mean someone runs it by hand. Report, do not delete.
- **Used outside this repo.** Exports of a published package or SDK, a public HTTP or CLI contract, and references by string: class names in config, Inertia page names, Blade components, route or job names in strings, JSON or YAML. Nothing in this repo's suite catches these. Report, do not delete, unless the user names the consumers and they are checked.

## Refuse

- **No baseline.** Change nothing until step 1 has its numbers and results.
- **Cannot prove unused.** Everything the stack traps say to report goes under "Not removed, unproven". The user decides; this skill does not.
- **Locked, vendored or keep-listed paths.** Skip and name the rule that protects them.
- **Out of mode.** A finding outside the chosen mode (a slow query, a missing test) goes under "Noticed", not into the diff.

## Report format

```markdown
## Optimize: <mode>

| Measure | Baseline | After | Difference |
| ------- | -------- | ----- | ---------- |
| <the mode's number> | | | |
| Failing tests | <n>: <names> | <n>: <names> | <new or fixed, by name> |
| Assertions | | | |
| Static checks | <pass/fail per check> | | |
| Production versions changed (`deps`) | | | <package: old to new> |

Rounds: <n>. Round <k> found <what> after round <k-1> removed <what>.

### Removed
- `path` or `package`: <tool and its evidence line>

### Kept on purpose
- `path`: <why: framework-loaded, keep list entry, peer dependency, ...>

### Not removed, unproven
- `path`: <why it cannot be proven unused>

### Noticed
- <finding outside this mode, not fixed>

### Not checked
- <what this run did not measure or scan, and why>

### Commits
- <commit subject>: <files>
```

A new failing test means the report opens with that failure, not with the savings.

## Hand-off

This skill changes files and stops. It never commits, pushes, merges, deploys or deletes a branch. Group the diff into commits by round or by area, sized to the project's rules, list them in the report, and hand the diff to [`review`](../review/SKILL.md) and then the project's ship steps.
