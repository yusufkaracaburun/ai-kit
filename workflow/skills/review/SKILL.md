---
name: review
description: Pre-merge code review on the current branch diff. Checks correctness, security, test coverage, and alignment with CONTEXT.md. Use before landing, opening a PR, or pre-release security checks.
---

# Code Review

Review the diff against the base branch before merge.

Read `CONTEXT.md` and relevant ADRs before the code; where they disagree, code says what happens, docs what was meant: report the gap. See [`context-discipline.mini.md`](../../standards/rules/context-discipline.mini.md).

## Run mode

- **Claude Code (preferred):** delegate the full review pass to the `reviewer` subagent via the Task tool with `subagent_type=ai:reviewer`. Pass: the Agent Brief (issue number or brief text, in the shape of [`triage/AGENT-BRIEF.md`](../triage/AGENT-BRIEF.md)) and the builder's report when present (its `## Criteria` lines are claims to check), base branch, target ref (default `HEAD`), mode (`daily` or `comprehensive`), security depth (`default` or `deep`). Run the verify pass below, return the adjusted report to the user, then discuss the verdict.
- **Cursor / hosts without subagents:** run the inline checklist below in the main context. The checklist below is the canonical source of truth — `reviewer`'s system prompt mirrors it.
- **Verify pass (Claude Code):** after `reviewer` returns and before you surface the verdict, spawn one `verifier` per item under **Blockers** and per high-severity item under **Security** — all in parallel, one Task call each with `subagent_type=ai:verifier`. Claim: "`<file:line>` — <finding> is a blocker"; pass the report excerpt as evidence. REFUTED → move the item to **Suggestions**, appending the verifier's one-line basis. CONFIRMED → stays. UNTESTABLE → stays, annotated "(verifier: untestable — <residual doubt>)". Then re-derive the verdict (APPROVE only with zero Blockers and zero high-severity Security items). Hosts without subagents: skip the pass and say so under Scope.
- **Approve (Claude Code):** only when the verify pass re-derives APPROVE, run `bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/hooks/review-gate.sh" --approve [<worktree>]`. It records the staged tree; earlier approvals in that worktree stay valid (the last 50). The `review-gate` hook denies a `git commit` of a tree with no approval, and checks a `git push` per pushed ref: the tree of each ref it names, or HEAD when it names none. Stage exactly what was reviewed first; in a `role=lead` session the lead stages by explicit path (`git add <file>...`, no directory; a deletion goes through a subagent), the builder's new files included, and then runs `--approve`. `--approve --skip "<reason>"` is a user-only override, logged to the git-dir's `ai-kit/gate-log`; never run it yourself. Cursor ships no hooks, so it has no gate.

For wide cross-file impact analysis where you don't need a full verdict, prefer `explore` (read-only sweep) over inline grepping.

## Process

1. **Scope** — identify changed files (`git diff --name-only` vs base branch).
2. **Understand** — read the Agent Brief (its acceptance criteria, Out of scope and Decisions in force), the `quality-floor` rule, and CONTEXT.md and relevant ADRs if they exist. No brief → say so under Scope and review against the PR or issue text.
3. **Review** for:
   - Correctness and edge cases
   - Security (injection, auth, secrets, unsafe defaults)
   - Test coverage for behaviour changes; an existing test, or a static check the project runs, that would fail if the change broke counts
   - Added or changed tests: each of these is a finding, severity per the quality-floor Severity line: a duplicate (name the test that already fails for every bug it catches); a worthless test (no plausible bug fails it; name one you tried); a higher-layer test that retests a lower-layer case or fills no gap you can name; changed test config, shared setup or database handling (not test data) that rebuilds costly state per test, departs from the tool's documented setup, or comes with a builder's report that names no docs page and gives no reason
   - Static check first: a new test that only repeats what the type checker or linter already proves is a Suggestion, not a duplicate Blocker
   - Merge: a new test that repeats the setup and action of an existing one belongs in that test, with every assertion (Suggestion). Not for a regression test or a permission, tenant, money or date rule: those keep their own named case
   - Hidden failure: a skipped or deleted test, new retry, longer timeout, or removed or looser assertion is a blocker, unless the brief or the code confirms the reason (a deleted duplicate: the test that stays)
   - Naming aligned with CONTEXT.md domain language
   - No drive-by refactors mixed with the stated change
   - Leftovers — an import, export or file that loses its last user in this diff or is added without one, or a new flag whose callers all pass the same value, is a Suggestion, unless another line here makes it a blocker (quality-floor YAGNI keeps its own severity). Check callers by import path and through re-exports, since a shared name proves nothing; skip what the framework loads by convention. Report, never delete
   - File-size threshold — a changed file crossing from <1000 to ≥1000 lines is a blocker unless justified
   - Acceptance criteria — every acceptance criterion in the brief gets `file:line` evidence, "not met" (a blocker), or "unverified (caller checks)" when proving it needs what the reviewer may not do, such as running the full suite or a live run (not a blocker)
   - Scope — any change outside the brief, or listed under its Out of scope, is a finding; severity per the quality-floor Severity line
   - Design floor — a quality-floor violation is a finding that cites the rule section (`quality-floor: <section>`); its severity follows the rule's Severity line
   - Parity sweep — name the nearest existing sibling screen or module and list each deviation from its pattern; severity follows the quality-floor Severity line
   - Rule copies — when the brief names a changed rule, grep for other computations and user-facing descriptions of it (backend and frontend); any left is a blocker
4. **Report** — blockers first, then suggestions. Be specific (file + line).
5. **Fix** — send blockers to a builder brief (`subagent_type=ai:builder`); the lead never fixes them. The fix runs only its affected tests; the full suite runs once, after APPROVE ([`triage/SHIP-BRIEF.md`](../triage/SHIP-BRIEF.md)). Re-review the new diff before approving.

## Security deep pass

Run when the user asks for a security audit, before production deploys, or for periodic reviews.

| Mode | When | Bar |
| ---- | ---- | --- |
| Daily | Pre-merge on changed files | Report only high-confidence issues |
| Comprehensive | Monthly or pre-release | Full repo scan |

Checklist:

1. **Secrets** — scan for API keys, tokens, passwords in code and recent git history.
2. **Dependencies** — run dependency audit via lockfile (`pnpm audit`, `npm audit`, `yarn npm audit`, `composer audit`) — see `docs/agents/dev-environment.md`; flag critical/high CVEs.
3. **Auth & access** — verify auth boundaries on changed endpoints; no privilege escalation paths.
4. **Input validation** — injection (SQL, XSS, command), path traversal on new inputs.
5. **OWASP Top 10** — focus on items relevant to the change set.
6. **STRIDE sketch** — for new external surfaces: spoofing, tampering, repudiation, info disclosure, DoS, elevation.

Add security findings under **Blockers** or a separate **Security** section with severity.

## Output format

```markdown
## Scope
- Base: <branch>
- Target: <ref>
- Mode: <daily|comprehensive>
- Files: <count>
- Security depth: <default|deep>

## Criteria
- <acceptance criterion from the brief> — met, `path/to/file.ext:n`
- <acceptance criterion from the brief> — not met (also listed under Blockers)
- <acceptance criterion from the brief> — unverified (caller checks): <what needs running>
- ...

## Parity
- Sibling: `path/to/nearest/screen-or-module` (or "none of the same kind")
- <deviation> — confirmed reason (Suggestion) | no confirmed reason (Blocker), per the quality-floor Severity line
- ...

## Blockers
- `path/to/file.ext:42` — <one-line description>
- ...

## Security
- `path/to/file.ext:n` — **<severity>** <one-line description>
- (deep mode: `package@version` — **<severity>** CVE-XXXX-NNNNN)
- ...

## Suggestions
- `path/to/file.ext:n` — <one-line description>
- ...

## Verdict
APPROVE | REQUEST CHANGES
```
