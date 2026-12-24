---
name: tdd
description: Test-driven development with red-green-refactor loop. Use when user wants to build features or fix bugs using TDD, mentions "red-green-refactor", wants integration tests, or asks for test-first development.
---

# Test-Driven Development

Apply [`context-discipline.mini.md`](../../standards/rules/context-discipline.mini.md): `grep` for the system-under-test before reading; never `Read` test fixtures or large generated files into this context.

Apply [`grill-first.mini.md`](../../standards/rules/grill-first.mini.md) **before** writing the first failing test. If the user handed you an issue/PRD/spec, open with grill questions on scope, edge cases, detection logic, and override patterns — even when the source doc looks complete. Skip only if those questions were already answered in the same turn.

When an issue number is in play, move its card to `Doing` before the first failing test or the builder hand-off: `bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-issue-meta.sh" <issue> --status Doing`. A failure or "no board" note does not stop the work. In a lead session the `Card:` line of the builder brief moves it (`brief-gate.sh`), so skip the command there.

## Run mode

- **Claude Code:** when the change spans ≥3 files, or the caller wants the main context kept clean for review, delegate the whole red→green→refactor pass to the `builder` subagent via the Task tool with `subagent_type=ai:builder`. When this session's own claim says `role=lead` (the `role:` line in the frontmatter of `~/.config/ai-kit/claims/<session>.md`, read the way `lead-guard.sh` reads it), always delegate, whatever the file count: lead-guard denies inline Edit and Write for that role. Pass: the full Agent Brief in the shape of [`triage/AGENT-BRIEF.md`](../triage/AGENT-BRIEF.md) (summary, current and desired behaviour, key interfaces, Rule changed, the acceptance criteria agreed in Planning, Out of scope, test command and run budget, Decisions in force, the `Card:` line) plus the base SHA (`git rev-parse HEAD` at hand-off), never only the criteria and the test command. It returns a `## Changed` / `## Tests` report — read it here, then continue with Review.
- **Worktree for the builder:** create it yourself from the base SHA with `git worktree add -b <branch> .agents/worktrees/<name> <base>`, and pass its path in the brief as the worktree path. Do not use Agent `isolation: "worktree"`. It cuts from the default branch, not your HEAD, so on an epic branch the builder starts on the wrong base. A dev-server watch ignore for `.agents` must be anchored to the project root, not a `**/.agents/**` glob, or a dev server started in the worktree misses its edits. Never `cd` into the builder worktree yourself, as the harness then moves your primary working directory there; use absolute paths or `git -C <worktree>`.
- **Hosts without subagents:** run the loop below inline. The loop below is the canonical source of truth — `builder`'s system prompt mirrors it.

## Philosophy

**Core principle**: Tests should verify behavior through public interfaces, not implementation details. Code can change entirely; tests shouldn't.

**Good tests** exercise real code paths through a public interface, at the lowest layer that can catch the bug. They describe _what_ the system does, not _how_ it does it. A good test reads like a specification - "user can checkout with valid cart" tells you exactly what capability exists. These tests survive refactors because they don't care about internal structure.

**Bad tests** are coupled to implementation. They mock internal collaborators, test private methods, or verify through external means (like querying a database directly instead of using the interface). The warning sign: your test breaks when you refactor, but behavior hasn't changed. If you rename an internal function and tests fail, those tests were testing implementation, not behavior.

**Tautological tests** build the expected value with the formula the code itself uses, for example asserting an invoice total equals `price * qty` copied from the implementation. A bug in that formula then sits on both sides of the assertion. Write the expected value out yourself: a number you worked out by hand, or one the issue or a fixture states. Ideas from mattpocock/skills abeeaf9.

See [tests.md](tests.md) for examples and [mocking.md](mocking.md) for mocking guidelines.

## Anti-Pattern: Horizontal Slices

**DO NOT write all tests first, then all implementation.** This is "horizontal slicing" - treating RED as "write all tests" and GREEN as "write all code."

This produces **crap tests**:

- Tests written in bulk test _imagined_ behavior, not _actual_ behavior
- You end up testing the _shape_ of things (data structures, function signatures) rather than user-facing behavior
- Tests become insensitive to real changes - they pass when behavior breaks, fail when behavior is fine
- You outrun your headlights, committing to test structure before understanding the implementation

**Correct approach**: Vertical slices via tracer bullets. One test → one implementation → repeat. Each test responds to what you learned from the previous cycle. Because you just wrote the code, you know exactly what behavior matters and how to verify it.

```
WRONG (horizontal):
  RED:   test1, test2, test3, test4, test5
  GREEN: impl1, impl2, impl3, impl4, impl5

RIGHT (vertical):
  RED→GREEN: test1→impl1
  RED→GREEN: test2→impl2
  RED→GREEN: test3→impl3
  ...
```

## Workflow

### 1. Planning

When exploring the codebase, use the project's domain glossary so that test names and interface vocabulary match the project's language, and respect ADRs in the area you're touching.

Before writing any code:

- [ ] Confirm with user what interface changes are needed
- [ ] List each seam you will test at, lowest layer first, with one line on the bugs it would catch and the ones it would let through. A higher-layer seam names the gap it fills. Get the user's OK on that list before a test goes there; seams named in the Agent Brief's Key interfaces or acceptance criteria already count as agreed
- [ ] Identify opportunities for [deep modules](deep-modules.md) (small interface, deep implementation)
- [ ] Design interfaces for [testability](interface-design.md)
- [ ] List the behaviors to test (not implementation steps)
- [ ] Get user approval on the plan

Ask: "What should the public interface look like? Which behaviors are most important to test?"

**You can't test everything.** Confirm with the user exactly which behaviors matter most. Focus testing effort on critical paths and complex logic, not every possible edge case.

## Red-green-refactor loop

### 2. Tracer Bullet

Write ONE test that confirms ONE thing about the system:

```
RED:   Write test for first behavior → test fails
GREEN: Write minimal code to pass → test passes
```

This is your tracer bullet - proves the path works.

### 3. Incremental Loop

For each remaining behavior:

```
RED:   Write next test → fails
GREEN: Minimal code to pass → passes
```

Rules:

- One test at a time
- Read the RED failure — it must fail for the reason you intend; a test that fails on a missing import proves nothing
- Only enough code to pass current test
- Don't anticipate future tests
- Keep tests focused on observable behavior
- A bug visible without running the code (a type, a forbidden import) goes to a check the project already runs (type checker, linter, architecture test), not to a test per file; seeing that check fail is your RED. No such check, or it would miss a case: write the test. See the `testing-pyramid` rule
- Test at the lowest layer that can catch the bug; a higher-layer test fills a gap you can name and retests no lower-layer case
- No duplicate (every bug that fails it also fails another test) and no worthless test (no plausible bug fails it). An existing test that fails for this behaviour is your RED
- Before you change how the test tool builds state (its config, shared setup or database handling, not test data), read the tool's official docs for the installed version, follow them and name the page in your report; a home-made harness has none, say so
- Never get green by skipping or deleting a test, adding a retry, raising a timeout or loosening an assertion; report it instead. A test of behaviour the brief removes goes with it; name it in the report

### 4. Refactor

After all tests pass, look for refactor candidates (`~/.config/ai-kit/plugin-current/skills/tdd/refactoring.md`):

- [ ] Extract duplication
- [ ] Merge tests of this change that repeat the same setup and action; every assertion stays. A regression test and a permission, tenant, money or date rule keep their own named case
- [ ] Deepen modules (move complexity behind simple interfaces)
- [ ] Apply SOLID principles where natural
- [ ] Consider what new code reveals about existing code
- [ ] Run tests after each refactor step

**Never refactor while RED.** Get to GREEN first.

## 5. Review (required)

Before opening a PR, a human reviewer reads the diff. This step is **not
optional**. The defaults assume ≥2 devs (one writer, one reviewer); the
rule applies even when the project has only one
human contributor; solo-human-with-AI-writer still reads every diff before
merge. Route review through `/ai:review` (or its equivalent) so blockers
and security findings ≥ high surface before ship.

If the reviewer is the same human who wrote the tests, treat that as an
opt-in single-dev shortcut, not the default — document the cadence (e.g.
"reviewed within 48h", "AI-as-reviewer + weekly human sweep") so a second
dev arriving later can read the contract.

## Checklist Per Cycle

```
[ ] Test describes behavior, not implementation
[ ] Test uses public interface only
[ ] Test would survive internal refactor
[ ] Code is minimal for this test
[ ] No speculative features added
```
