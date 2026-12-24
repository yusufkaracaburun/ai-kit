# Writing Agent Briefs

An agent brief is a structured comment posted on a GitHub issue when it moves to `ready-for-agent`. It is the authoritative specification that an AFK agent will work from. The original issue body and discussion are context — the agent brief is the contract.

## Principles

### Durability over precision

The issue may sit in `ready-for-agent` for days or weeks. The codebase will change in the meantime. Write the brief so it stays useful even as files are renamed, moved, or refactored.

- **Do** describe interfaces, types, and behavioral contracts
- **Do** name specific types, function signatures, or config shapes that the agent should look for or modify
- **Don't** reference file paths — they go stale
- **Don't** reference line numbers
- **Don't** assume the current implementation structure will remain the same

### Behavioral, not procedural

Describe **what** the system should do, not **how** to implement it. The agent will explore the codebase fresh and make its own implementation decisions.

- **Good:** "The `SkillConfig` type should accept an optional `schedule` field of type `CronExpression`"
- **Bad:** "Open src/types/skill.ts and add a schedule field on line 42"
- **Good:** "When a user runs `/ai:triage` with no arguments, they should see a summary of issues needing attention"
- **Bad:** "Add a switch statement in the main handler function"

### Complete acceptance criteria

The agent needs to know when it's done. Every agent brief must have concrete, testable acceptance criteria. Each criterion should be independently verifiable and names its proof ([provable checkboxes](ISSUE-BODY.md#provable-checkboxes)).

- **Good:** "Running `gh issue list --label needs-triage` returns issues that have been through initial classification (proof: that command's output)"
- **Bad:** "Triage should work correctly"

### Unreproduced bugs and device behaviour

A bug that triage could not reproduce, with its cause read from the code only, gets no prescribed fix. Its first criterion is to show the bug through `diagnose`. For behaviour that exists only on a device (native layout, keyboard, insets and the like), the proof is a measurement on the device or an emulator, and a unit test is a guard only, because a test that feeds the code's own formula passes while the device still shows the bug.

### Explicit scope boundaries

State what is out of scope. This prevents the agent from gold-plating or making assumptions about adjacent features.

### Rule changes reach every copy

When **Rule changed** names a rule, add two acceptance criteria, each with the grep terms to use: every user-facing description of the rule (labels, explainers, emails, help text) is updated, and no other backend or frontend computation of the old rule is left.

### Inputs from the repo, not from memory

Read the test command from the repo before writing it down: `composer.json` scripts and whether it requires `pestphp/pest` or only `phpunit/phpunit`, `package.json` scripts, or a `Makefile`, `justfile` or CI config. Data the builder needs (fixtures, source tables, example figures) goes in the issue body or a committed file; a session scratchpad path never goes in a brief, because a later session cannot read it.

### Decisions quoted, not paraphrased

Decisions in force are lines copied from the project's `docs/decisions.md`, which `grill-with-docs` appends to. Quote only the lines that bear on this issue. No file or no relevant line → write "none".

### One brief for every worker

This template is the only brief shape. `tdd`, `autonomous` and `design-to-code` pass the whole brief to `builder` and `designer`, and `review` passes the same brief to `reviewer`, which checks every acceptance criterion and the Out of scope list against the diff.

Workers delete, move and copy with `command rm -f`, `command mv -f` and `command cp -f`. An interactive shell alias (`rm -i`) waits for a prompt nobody answers and hangs the run.

## Posting

Any skill that sets `ready-for-agent` (`triage`, `to-issues`, `to-prd`) posts the brief in this order, so no issue ever carries the label without its brief:

1. `gh issue create` without the label, or use the existing issue.
2. `gh issue comment <n> --body-file <brief.md>`, the comment starting with the literal `## Agent Brief`. To read it back: `gh issue view <n> --json comments -q '.comments[-1].body'` (`--comments` with `--json` fails).
3. `gh issue edit <n> --add-label <label>`, the label string `docs/agents/triage-labels.md` maps to the role.

A brief that cannot be written from the context at hand means no label: route the issue to `needs-info` instead.

## Template

```markdown
## Agent Brief

**Card:** #<issue>, or `none` when no issue covers the work. In a github.com repo a lead's build or design brief needs this line, and it moves the card to Doing
**Category:** bug / enhancement
**Summary:** one-line description of what needs to happen

**Current behavior:**
Describe what happens now. For bugs, this is the broken behavior.
For enhancements, this is the status quo the feature builds on.

**Desired behavior:**
Describe what should happen after the agent's work is complete.
Be specific about edge cases and error conditions.

**Key interfaces:**
- `TypeName` — what needs to change and why
- `functionName()` return type — what it currently returns vs what it should return
- Config shape — any new configuration options needed

**Rule changed:** none | <rule>: <old> → <new>

**Acceptance criteria:**
- [ ] Specific, testable criterion 1 (proof: ...)
- [ ] Specific, testable criterion 2 (proof: ...)
- [ ] Specific, testable criterion 3 (proof: ...)

**Out of scope:**
- Thing that should NOT be changed or addressed in this issue
- Adjacent feature that might seem related but is separate

**Test command:**
the project's own command, read from the repo (e.g. `pnpm test`, `composer test`), plus the run budget: the tests of what the change touches. The one full suite run comes after review (`triage/SHIP-BRIEF.md`); name any other heavy run you grant

**Base SHA:** `git rev-parse HEAD` at hand-off; required when the builder works in a worktree or on a non-default branch
**Worktree path:** absolute path of the worktree the lead created; required when the builder works in a worktree

**Decisions in force:**
- YYYY-MM-DD: <decision copied verbatim from docs/decisions.md> (source: <grill topic/issue>)
```

## Examples

### Good agent brief (bug)

```markdown
## Agent Brief

**Category:** bug
**Summary:** Skill description truncation drops mid-word, producing broken output

**Current behavior:**
When a skill description exceeds 1024 characters, it is truncated at exactly
1024 characters regardless of word boundaries. This produces descriptions
that end mid-word (e.g. "Use when the user wants to confi").

**Desired behavior:**
Truncation should break at the last word boundary before 1024 characters
and append "..." to indicate truncation.

**Key interfaces:**
- The `SkillMetadata` type's `description` field — no type change needed,
  but the validation/processing logic that populates it needs to respect
  word boundaries
- Any function that reads SKILL.md frontmatter and extracts the description

**Rule changed:** none

**Acceptance criteria:**
- [ ] Descriptions under 1024 chars are unchanged (proof: unit test)
- [ ] Descriptions over 1024 chars are truncated at the last word boundary
      before 1024 chars (proof: unit test)
- [ ] Truncated descriptions end with "..." (proof: unit test)
- [ ] The total length including "..." does not exceed 1024 chars (proof: unit test)

**Out of scope:**
- Changing the 1024 char limit itself
- Multi-line description support

**Test command:**
`bash tests/bin/cases/<touched>.sh`; no full suite

**Decisions in force:**
- none
```

### Good agent brief (enhancement)

```markdown
## Agent Brief

**Category:** enhancement
**Summary:** Add `.out-of-scope/` directory support for tracking rejected feature requests

**Current behavior:**
When a feature request is rejected, the issue is closed with a `wontfix` label
and a comment. There is no persistent record of the decision or reasoning.
Future similar requests require the maintainer to recall or search for the
prior discussion.

**Desired behavior:**
Rejected feature requests should be documented in `.out-of-scope/<concept>.md`
files that capture the decision, reasoning, and links to all issues that
requested the feature. When triaging new issues, these files should be
checked for matches.

**Key interfaces:**
- Markdown file format in `.out-of-scope/` — each file should have a
  `# Concept Name` heading, a `**Decision:**` line, a `**Reason:**` line,
  and a `**Prior requests:**` list with issue links
- The triage workflow should read all `.out-of-scope/*.md` files early
  and match incoming issues against them by concept similarity

**Rule changed:** none

**Acceptance criteria:**
- [ ] Closing a feature as wontfix creates/updates a file in `.out-of-scope/` (proof: triage run on a test issue)
- [ ] The file includes the decision, reasoning, and link to the closed issue (proof: that file)
- [ ] If a matching `.out-of-scope/` file already exists, the new issue is
      appended to its "Prior requests" list rather than creating a duplicate (proof: second run)
- [ ] During triage, existing `.out-of-scope/` files are checked and surfaced
      when a new issue matches a prior rejection (proof: triage output)

**Out of scope:**
- Automated matching (human confirms the match)
- Reopening previously rejected features
- Bug reports (only enhancement rejections go to `.out-of-scope/`)
```

### Bad agent brief

```markdown
## Agent Brief

**Summary:** Fix the triage bug

**What to do:**
The triage thing is broken. Look at the main file and fix it.
The function around line 150 has the issue.

**Files to change:**
- src/ai:triage/handler.ts (line 150)
- src/types.ts (line 42)
```

This is bad because:
- No category
- Vague description ("the triage thing is broken")
- References file paths and line numbers that will go stale
- No acceptance criteria
- No scope boundaries
- No description of current vs desired behavior
