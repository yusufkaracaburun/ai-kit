---
name: optimize
description: Measure, remove in rounds, test, and show the difference for dead code, unused packages or a slow Docker build. Refuses to run without a baseline number and refuses to delete what it cannot prove unused. Use when the user says "clean up dead code", "remove unused packages", "speed up the Docker build", "shrink the image", "optimize the repo", "ruim op", "dode code opruimen", "ongebruikte packages", or "/ai:optimize".
---

# Optimize

Own one measured reduction: take a baseline, remove what the evidence proves unused, rescan until only documented exceptions remain, run the suite again and report the difference in numbers.

## Not this skill

- **Find and judge problems without changing anything** → [`audit-architecture`](../audit-architecture/SKILL.md).
- **Fix one finding from an audit report, one commit per finding** → [`audit-fix`](../audit-fix/SKILL.md). It refuses paths outside the finding, so it cannot follow the orphans a removal creates. That is why this skill exists.
- **Leftovers in a diff you are about to merge** → [`review`](../review/SKILL.md).
- **A slow query or page** → [`diagnose`](../diagnose/SKILL.md).
- **Test quality** (pyramid shape, worthless or duplicate tests): out of scope until the repo has a mutation score.

## Modes

Pick one per run. The user names it, or ask with `AskUserQuestion`, the mode the user's words point to first and marked recommended.

| Mode | Removes | Baseline number |
| ---- | ------- | --------------- |
| `dead-code` | unused exports, files, methods, constant flags, bash or JS scripts without a caller | lines of code (`cloc` or `git ls-files \| xargs wc -l`) |
| `deps` | unused npm and Composer packages, duplicate lockfile entries | package count from the manifest and the lockfile |
| `docker` | cache-busting layer order, build-only files in the final image | image size (`docker image ls`), cold build time (`docker build --no-cache`) and warm build time after a one-line source edit |

A new mode needs a baseline number and a real repo that needed it. Bundle size and suite duration are not modes yet.

## Heavy runs

Every full suite, production build, image build and dependency install runs through the machine's heavy-run budget:

```bash
bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-heavy-run.sh" <cmd>
```

Exit 75 means the machine's budget for heavy runs is still full: run the same command again right away (with loadmaster it keeps your place in line), at most 3 runs in total, then report it and stop. Run the suite in the project's own image, or with its locale and services. A suite run in the wrong environment fails for the wrong reason and every comparison after it is false.

## The five steps

### 1. Baseline

Work on a clean branch (`chore/<area>-<desc>`) or in a git worktree of its own under `.agents/worktrees/<name>` inside the project. Never on the main branch with uncommitted work, never in a checkout another session uses. A worktree needs its own real dependency install, through the lock; never symlink `vendor/` or `node_modules/` to another checkout.

Record before touching anything:

- The mode's number from the table above.
- The full suite: the names of the failing tests and the assertion count, not only the exit code.
- The static checks the project runs (type check, linter, PHPStan or Larastan, `tsc --noEmit`).

No number, no run. If you cannot measure the baseline, stop and say why. A red baseline is recorded as it is, never fixed in this run; it becomes the reference the after-run is compared against.

### 2. Evidence per candidate

Read the project's keep list first: `CLAUDE.md`, `AGENTS.md`, `docs/adr/`, `docs/decisions.md`, vendored folders, anything marked generated or locked. Those paths are off limits.

Then gather evidence for each candidate from a tool that resolves references. A name search alone is never evidence. Note the tool and its output line for every candidate you remove.

Never add a scan tool to the manifest or lockfile: it changes the number you are measuring. Run it ad hoc: `npx` for JS, and for PHP a scratch directory outside the repo (`composer require --working-dir=<tmp>`, through the lock). `shipmonk/dead-code-detector` is a PHPStan extension: run it with a temporary `phpstan.neon` outside the repo that includes the project's config and the extension's `rules.neon`. If it cannot run or is not allowed, ask with `AskUserQuestion`, or use the compiler's own reference data. Never fall back to a name search.

- JS and TS: `knip` for unused files, exports and packages. `madge --orphans` finds orphan files only, not unused exports.
- PHP: core PHPStan finds unused private members and unreachable code only. For unused public methods use `shipmonk/dead-code-detector`; it does not know Laravel conventions, so check its output against the framework-loaded trap below. `composer-unused` for packages.
- Framework: its own listing (`php artisan route:list`, `event:list`, `schedule:list`).
- Docker: which layer rebuilds after which edit. Edit one source file, rebuild, and read which steps miss the cache.

Before removing anything, show one table (candidate, evidence tool and line, size) and the expected gain, and ask once with `AskUserQuestion`: "remove these N" first and marked recommended. Each later round asks again with `AskUserQuestion`, showing only that round's new candidates.

### 3. Remove in rounds

Remove the proven candidates, then rescan with the same tools. In `docker` mode a round is one layer change, measured again before the next. A removal often orphans its own callees: a helper only the deleted controller used shows up dead in round 2, not round 1. Keep going until a rescan finds nothing but documented exceptions. Count the rounds. Stop after 5 rounds and report what the rescan still finds.

Never run `docker builder prune` or `docker system prune`: the build cache is shared, and pruning wipes every project's cache on the machine. Use `--no-cache` on the one build instead.

Run the static checks after each round. A round that turns them red is undone before the next one starts.

### 4. Compare

Run the full suite and the builds again, through the lock, in the same environment as the baseline. Compare failing test names and assertion counts with the baseline, not only exit codes. Explain every difference:

- A test that failed before and still fails: unchanged, say so.
- A new failure: the removal broke something. Put the candidate back first and rerun; if the failure goes away, name the test that depends on the candidate and keep it. Report it as a failure either way, never call the run done.
- `deps` mode: list every version that changed in the production dependency tree after a removal or dedupe (`npm ls --all --omit=dev`, `pnpm ls --prod --depth Infinity`, `composer show --no-dev`, before and after).
- Fewer assertions: find the cause, never assume it. (a) A test that asserts once per source file now sees fewer files. (b) A new failure stopped a test before its later assertions. (c) A test was removed with the code; name it and say whether the code it covered is also gone.

### 5. Report

Use the format below. Then hand off.

## Stack traps

Each of these looked dead to a scan and was not.

- **Framework-loaded code.** Commands loaded from a configured directory, observers, `prunable()`, `withValidator()`, Eloquent relations, routes, service provider entries, build entrypoints. Nothing imports them; the framework calls them by convention. A raw scan once flagged 1,124 lines of working commands. Check the framework's listing before you call it dead.
- **Name collisions.** Two ways round. A live method looks unused when its callers are taken for something else with the same name: a test's `->paid()` dismissed as a factory state call got a live method deleted. A dead method looks used when another class has a live method of the same name. Resolve every call by class and type, not by string.
- **Barrel re-exports and router files.** A default re-exported through an `index.ts` or registered in a router reads as unused to some tools. In one run 3 of 4 such reports were false. Follow the re-export to its real importer.
- **Single-file components** (`.vue`, `.astro`, `.svelte`). A TypeScript-only scan cannot see their imports. Report, do not delete.
- **Peer dependencies.** A package no file names can still be a required peer of another package (3 of 4 checked in one run). Check `peerDependencies` of every installed package before removing it.
- **Package discovery.** A Composer package registers itself through `extra.laravel` in its own `vendor/<pkg>/composer.json`, with no `use` statement in the app. The app's `extra.laravel.dont-discover` turns that off. Check both, or `bootstrap/cache/packages.php`, before removing it.
- **Scripts.** No trace in the Makefile, CI, `package.json` or `composer.json` scripts, cron, Dockerfile or docs can still mean someone runs it by hand. Report, do not delete.
- **Used outside this repo.** Exports of a published package or SDK, a public HTTP or CLI contract, and references by string: class names in config, Inertia page names, Blade components, route or job names in strings, JSON or YAML. Nothing in this repo's suite catches these. Report, do not delete, unless the user names the consumers and they are checked.
- **Environment.** A suite run outside the project's image, locale or services fails for reasons unrelated to the removal. Match the environment first.

## Refuse

- **No baseline.** Do not remove anything until step 1 has a number and a suite result.
- **Cannot prove unused.** Single-file components, scripts with no trace, peer dependencies, discovered packages and code used outside this repo are listed under "Not removed, unproven". The user decides; this skill does not.
- **Locked, vendored or keep-listed paths.** Skip and name the rule that protects them.
- **Out of mode.** A finding outside the chosen mode (a slow query, a weak test) goes under "Noticed", not into the diff.

## Report format

```markdown
## Optimize: <mode>

| Measure | Baseline | After | Difference |
| ------- | -------- | ----- | ---------- |
| <lines / packages / image size / build time> | | | |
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

### Not checked
- <what this run did not measure or scan, and why>

### Commits
- <commit subject>: <files>, by round or by area, sized to the project's commit rules
```

A new failing test means the report opens with that failure, not with the savings.

## Hand-off

This skill changes files and stops. It never commits, pushes, merges, deploys or deletes a branch. Group the diff into commits that fit the project's rules (files per commit, diff size), by round or by area, and list them in the report. Hand the diff to the project's normal flow: [`review`](../review/SKILL.md), then the project's ship steps.
