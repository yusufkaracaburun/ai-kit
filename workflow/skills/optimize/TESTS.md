# Mode `tests`

Make a suite cheaper without losing a bug it can catch. Work in this order: find the cost, fix the setup, prune, cut needless runs. They replace the rescan loop of step 3. Skip a round with nothing to win, with its number. Each round gets its own diff, numbers and proposed commit; the next starts from the committed result.

## 1. Baseline

One full run on the untouched commit:

```bash
bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-heavy-run.sh" /usr/bin/time -p <suite command>
```

`time` goes inside the wrapper, or the wait in the queue counts as wall time. When the suite runs in a container, run `time` inside it: outside, it measures the client only.

Put the commit SHA and a run id in every measurement file name and refuse to overwrite (`set -o noclobber`). Keep the machine awake (`caffeinate -i` on macOS).

Record:

- Wall time, CPU time, worker count.
- Tests, assertions and test files, per layer (unit, integration, end-to-end).
- The slowest files. Pest and `php artisan test`: `--profile`. PHPUnit: `--log-junit <file>`. Vitest: `--reporter=json`.
- Setup versus test body.
  - Vitest prints it on the `Duration` line; compare the shares, because the parts add up over parallel workers.
  - PHP: count how often migrations, seeders and tenant creation run in one full run, and time an empty test on the same base class.
- Cost over time: `ai-kit-test-cost.sh` when present, otherwise `loadmaster report --since 7d --args <project path>` (`--dir` misses wrapped runs).

## 2. Setup

Read the test tool's official docs for the **installed** version before you change its config, fixtures or database handling, and follow the setup they recommend. A departure from it needs a measured reason.

**Before the first run with a changed database setup,** clear the config cache and print the connection and database name the tests really use. `RefreshDatabase` runs `migrate:fresh`, which drops every table there. Not a database made only for tests: stop and ask the owner.

Causes that proved costly:

- **Costly state rebuilt per test.** Migrations, seeds or a tenant built in `setUp`. Build it once per run or worker, and isolate each test with a transaction or a copy. In Laravel, `RefreshDatabase` migrates once and wraps each test in a transaction.
- **A browser environment for plain unit files.** Give files that touch no DOM the `node` environment, through `projects`.
- **More workers than the machine has room for.** Measure two or three worker counts.

From Vitest 5, `vitest doctor` measures other pools, isolation and worker counts. Use the heavy-run wrapper. Its advice can lower isolation: see Refuse.

### One database per tenant (Laravel)

The `stancl/tenancy` v3 docs rule out `RefreshDatabase` and in-memory SQLite for multi-database tenancy and create a tenant in `setUp()`, which runs every tenant migration per test. Use a template: build one throw-away tenant per process through the real creation pipeline, keep its database content, roll the tenant back, and give every tenant a test creates a copy. **The project owns this code; it is not a feature of the package or the framework.**

Proven in one app, on in-memory SQLite with its own copy code: 141 s to 45 s with 4 processes, green with files shuffled twice and methods shuffled once. Tell the owner first that the project owns this code and that it is untried on MySQL and PostgreSQL. Conditions:

1. Build the template before any test code runs. Otherwise the first test's frozen clock or config leaks into every copy.
2. Keep three guard tests: a copy equals (schema and seeded rows) a really created database, creating a tenant queues nothing, building the template leaves nothing behind. See the first one fail once; it can end up comparing the template with itself.
3. Give each checkout and each parallel worker its own names for the template and the copies, and drop only names with that prefix.
4. `tearDown` swallows no errors, or it hides leaks such as a leftover mock.
5. No test relies on fresh `created_at` or `updated_at` values in seeded rows: copies carry the template's.
6. Green in normal order and in random order.

### Proof for a setup round

The same tests and the same assertion count as the baseline, green in normal order and in at least two random orders with the seeds in the report. PHPUnit and Pest: `--order-by=random --random-order-seed=<n>`. In the app above `--parallel` shuffled only files; shuffle methods in a separate run without it. Vitest: `--sequence.shuffle.files --sequence.shuffle.tests --sequence.seed=<n>`. A test that fails only in random order shares state: fix the cause, or put the setup change back.

## 3. Prune

**Duplicate:** every bug that fails this test also fails one named surviving test. A test that catches even one bug more is a keep. A survivor stays: it has a `KEEP` row, ran and passed in the baseline, and is not skipped. After merging the agents' lists, and after every change to them, check that no survivor is itself on the delete or move list. Two tests that name each other: keep one.
**Worthless:** no plausible bug makes it fail (static presence, a constant, a CSS class or copy without a branch, a mock that checks itself).
**Wrong layer:** a higher-layer test that repeats lower-layer cases and fills no gap (wiring, real database, browser, permissions between parts). Delete it when a lower test survives it, otherwise move it down: write the lower test, see it fail on the bug, then delete the higher one.
**Static check:** the bug is visible in the code without running it, so a type, a lint rule, an architecture test, or a route or config check catches it for the whole code base. A database constraint is not one: it fails only when code runs.
**Merge:** same setup and same action, other assertions: one test, which saves the setup. Same body three or more times with other values: a dataset, which saves lines, not CPU. Small test files that load the same modules and share their mocks: one file, where the runner pays per file. Not when one failure would hide an unrelated behaviour, when the second action runs on state the first changed, or when the name of a regression test would disappear; a permission, tenant, money or date rule keeps its own named case. A merge keeps every assertion: list the assertions before and after.

**Hard keep, never deleted in this mode, also when it looks like a duplicate:** money, rights and tenant isolation, payments, request shape (the arguments of an outgoing call), error mapping, cache invalidation.

1. **Audit, read-only.** Split the files over agents, about 100 each. One row per test, dataset row or `it.each` case:

   | Test | Layer | Verdict | Reason from the body |
   | ---- | ----- | ------- | -------------------- |
   | `path`, name | unit | `KEEP` | catches: <specific bug> |
   | `path`, name | integration | `DUPLICATE` | survivor: <path, name>; bug tried: <bug> |
   | `path`, name | unit | `WORTHLESS` | bugs tried that do not fail it: <list> |
   | `path`, name | end-to-end | `MOVE DOWN` | lower layer that can catch it: <layer> |
   | `path`, name | unit | `STATIC CHECK` | check: <tool, rule>; bug it still misses: <bug or none> |
   | `path`, name | unit | `MERGE` | into: <path, name>; shared setup and action: <which>; assertions before and after: <list> |

   The reason comes from the setup and the assertions, never from the test name. Send back every row that has no reason or only rephrases the name. Unsure is a keep.
2. **Independent check of every row that is not `KEEP`.** A second agent that did not make the list gets the rows without the first agent's argument, opens the tests and checks each row against the hard-keep list. It looks for:
   - `DUPLICATE`: one bug that only the candidate catches.
   - `WORTHLESS`: one plausible bug that fails it, a missing route or a broken view included.
   - `MOVE DOWN`: wiring, real database, browser or permissions that the lower layer cannot see.
   - `STATIC CHECK`: one bug that the test catches and the check misses.
   - `MERGE`: one of the "not when" cases above, or an assertion that is lost.

   Found one, or not sure: keep. No second agent available: report all rows as unproven and delete none.
3. **Break sample, before deleting.** Take 10 duplicates, or 10% when that is more, or all when there are fewer, the riskiest first. For each, break the code on purpose and run only the candidate and its survivor. Both must fail. The candidate passes: the break proves nothing, pick another. The survivor passes: keep the candidate, and re-check every row with that survivor or auditor. Undo each break by hand and check that `git diff` shows no source change.
4. **Owner approves.** Show the list and the expected gain, and ask as step 2 of the skill says.
5. **Delete or merge** by syntax tree or by hand, never by regex. Then remove the `describe` blocks this leaves empty (one with only hooks counts: Vitest fails it), and the imports, helpers and fixtures only those tests used. The type check or linter must report nothing new.
6. **Compare.** Coverage of the source files the deleted tests exercised, measured before step 5 and again after it, from targeted runs limited to those files. A line or branch lost: put its test back. Exception, because a static check runs no code: after a `STATIC CHECK` delete a lost line, never a branch, may stay lost when the second agent finds no bug there that only the test caught. Then one full run. Did it fail? Rerun only the failing files and report both outcomes. A pass on the rerun is not green until the cause is named.

### Static checks instead of tests

1. Start with the checks the project already runs: which rules are off, ignored or in a baseline, and which tests repeat what they prove.
2. Prefer an existing rule of an installed tool, read in its docs. Write a custom rule only when it replaces a group of tests.
3. Name the bug the check still misses. If the test catches it, the test stays.
4. Turn the check on in the project's gate. Old violations go into a baseline or a separate change. Then, for every test it replaces, plant that test's bug in the code it covers: the test and the check must both fail, with ignores and baseline active. Undo it as in step 3. Only then remove the tests, through steps 2, 4, 5 and 6 above.

## 4. Needless runs

Find everything that starts the full suite: git hooks (`git config core.hooksPath`, `.husky/`, `lefthook.yml`), `package.json` and `composer.json` scripts that call it, CI workflows, agent instructions and briefs. In CI, a branch with both a `push` and a `pull_request` trigger runs twice per commit (`gh run list --json event,headSha,workflowName`).

Policy: a builder runs the tests of what it touches (`vitest related --run <files>`, `pest --filter`). The full suite runs once, on the final tree before the merge, and again after the merge only when the main branch moved in between.

Show what stops being checked when a trigger goes, and let the owner choose per trigger. Check first whether branch protection requires it: a required check that never runs blocks every merge. At least one full run must remain between a change and the main branch.

## Refuse as a speed fix

- Skipping a test, or deleting one because it fails or is slow.
- A retry or a longer timeout.
- A weaker or removed assertion.
- Lower isolation (`isolate: false`, a shared database, no reset) without the random-order proof above.
- More workers than the machine's cap, or a run outside the heavy-run wrapper.

A flaky test found on the way is reported, not removed: hand it to [`diagnose`](../diagnose/SKILL.md).

## Report rows

Add these to the skill's report table:

| Measure | Baseline | After | Difference |
| ------- | -------- | ----- | ---------- |
| Wall time, CPU time (workers) | | | |
| Tests, assertions, files | | | |
| Tests per layer | | | |
| Setup: migrations, seeds or environments per run | | | |
| Coverage of the touched source (prune) | | | |
| Full runs per week, per trigger | | <expected, measured later> | |

And below it: the random-order seeds, the docs page followed, the break sample (bugs tried, survivors that failed), rows put back by the second agent, **every deleted duplicate with its survivor by name**, every worthless test with the bugs tried, every moved test with its new lower test, every merged test with its assertions before and after, and every new check with the tests it replaced and its run time.
