---
name: checkpoint
description: "Write a session-continuation memo so the next session can resume. Default writes to project auto-memory (pairs with /ai:resume); --to tmp writes a redacted transfer briefing to $TMPDIR for another agent, machine, or teammate; --mid-session when staying in the session. Use before /clear, before pausing, when wrapping up, or when handing work off. NOT a way to shrink context: it writes a memo to disk — only /compact and /clear free context. Just want a smaller context? Run /compact."
argument-hint: "[slug] [--to memory|tmp] [--mid-session] [--also-housekeeping] [--skip-housekeeping]"
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Grep
  - Glob
---

<objective>
Write a structured session-continuation memo so the next session (you, another
agent, or a teammate) can resume without context-recovery overhead.

You are NOT clearing context. You are NOT auto-running /clear or /compact.
You write the memo, briefly confirm where it landed, and stop. The user runs
/clear (or /compact, or simply leaves) themselves — except in `--mid-session`
mode, where there is no clear at all.
</objective>

<other_skills_in_this_space>

- **`/ai:checkpoint`** (this skill) — default `--to memory` writes to the
  user's auto-memory folder (`~/.claude/.../memory/project/`), for *future
  you* in the same project; pairs with `/ai:resume`. `--to tmp` writes a
  transfer briefing to `$TMPDIR` for another agent, machine, or teammate,
  with redaction always-on.
- **`precompact-checkpoint-nudge` hook** (opt-in, `standards/external/hooks-patterns.json`)
  — a `PreCompact` hook that warns, non-blockingly, when a compaction is
  about to fire with uncommitted work and no recent checkpoint memo. It
  cannot invoke this skill itself (checkpoint is a skill, not a script) or
  block the compaction — only nudge. Offered per-project via
  `/ai:recommend-tools`, never auto-wired.

</other_skills_in_this_space>

<args>

Parse the slash arguments before anything else:

- `[slug]` (positional) — 2-5 word kebab-case topic. If absent, derive from the
  conversation.
- `--to memory|tmp` — destination. Default `memory`.
- `--mid-session` — the user explicitly stays in this conversation, so do not
  suggest `/clear`. This writes the memo as insurance against an abrupt end; it
  does **not** shrink the context. If the user's actual goal was a smaller
  context, tell them to run `/compact` after this.
- `--also-housekeeping` — after writing the memo, also **auto-apply** the safe,
  idempotent fixes surfaced by the §7 housekeeping run. Off by default (the
  default is no run at all).
- `--skip-housekeeping` — skip the §7 housekeeping run entirely; fall back to the
  cheap "Before clear, consider:" nudge. Use for trivial or cost-sensitive
  sessions. Mutually exclusive with `--also-housekeeping`.

If `--to` value is anything other than `memory` or `tmp`, stop and ask. Never
silently default away from an explicit user choice.

</args>

<process>

## 1. Branch on `--to`

- **`--to memory`** (default): follow §2-§7 below — write to project
  auto-memory, update MEMORY.md, fire docs-sync nudge.
- **`--to tmp`**: see [`transfer-briefing.md`](transfer-briefing.md) for the
  full procedure — write a transfer briefing to `$TMPDIR`, with redaction
  always-on. No MEMORY.md update, no docs-sync nudge.

## 2. Locate the project memory folder

The auto-memory system prompt typically surfaces the path. Otherwise derive
it: replace `/` with `-` in the absolute working directory, prefix with `-`,
then build `$HOME/.claude/projects/<encoded>/memory/`.

Edge cases:

- **Memory folder missing**: tell the user the auto-memory system is not
  initialised for this project — `--to memory` only makes sense when there
  is already a memory folder. Suggest they enable auto-memory first, or
  re-run with `--to tmp`.
- **Not a git repo**: that is fine. Skip the git-derived fields in the
  memo (`Branch`, `commits ahead`) and note "(no git)" so the next session
  knows to expect no SHAs.

## 3. Gather what to capture

Look at the conversation to extract — without re-running expensive tool calls:

- **Branch / phase** — git branch (`git branch --show-current`), and which
  numbered phase or task-ID the session was working on (T-5.5, Phase 7, etc.).
- **Done this session** — completed atomic units. Prefer concrete artefacts:
  commit SHAs from `git log <branch> ^master --oneline | head`; tasks marked
  `completed` via TaskList.
- **Open / next** — what was about to be done when the user invoked
  /ai:checkpoint. Be specific: "T-5.6 enrollments port — start by reading
  frontend/src/features/admin/pages/enrollments/index.tsx".
- **Blockers / mid-state** — uncommitted changes (`git status --short`),
  failed tests, lint errors the user accepted as "fix later", unresolved
  questions, plan deviations not yet documented.
- **Continuation hints** — exact file paths, line numbers, decision points
  the next session needs. The bar: a fresh Claude reading only the memo
  + `MEMORY.md` should be able to resume in one prompt.

If something is genuinely unknown ("unclear if X works"), write that — the
memo is a checkpoint, not a marketing brochure.

## 4. Write the memo

**Path:** `<memory_dir>/project/session-checkpoint-<YYYY-MM-DD>-<short-slug>.md`

Where `<short-slug>` is from the positional arg or a 2-5 word kebab-case
summary of the session (`portal-admin-activities-port`, `seo-meta-fix`, etc.).

**Slug collisions on the same day**:

- Same slug, same topic → overwrite. One checkpoint per sub-topic per day.
- Same slug, *different* topic → pick a more specific slug. Do NOT silently
  overwrite an unrelated checkpoint.
- Multiple parallel topics in one session → write multiple checkpoints, one
  per topic. Each gets its own slug + its own `MEMORY.md` index line.

**Frontmatter:**

```markdown
---
name: Session checkpoint — <one-line topic>
description: <one sentence: what state the project is in after this session>
type: project
---
```

**Body sections** (skip empty ones, never pad):

```markdown
## Where we are
- Branch: `<branch>` (off <base>, <N> commits ahead) — or `(no git)`
- Phase / task: <T-x.y or phase name>

## Done this session
- <concrete artefact 1> (<commit-sha>)
- <concrete artefact 2>
- ...

## Open / next
- <next concrete step with file paths>
- ...

## Blockers / mid-state
- <uncommitted files, failed tests, deferred decisions, etc.>

## Continuation hint for next Claude
<3-6 lines: what to read first, where the work resumes,
which architectural decisions are already locked, what the user wants
verified or still ambiguous.>

## Housekeeping
<populated by §7 — omit entirely when --skip-housekeeping or nothing applied>
- Score: <N>/100
- hygiene: <one-line summary or "clean">
- docs-sync: <one-line summary or "clean">
- Applied: <fixes auto-applied with --also-housekeeping, else "none (no run)">
- Needs approval: <items left for the user, or "none">
```

Keep it scannable: bullets > paragraphs, exact paths > prose, file:line
> "the X module".

## 5. Update `MEMORY.md` index — and auto-flag stale entries

Add one line to `<memory_dir>/MEMORY.md` under a `## Session checkpoints`
section (create the section if it doesn't exist; create the file itself
if it doesn't exist either — frontmatter is not required for `MEMORY.md`):

```markdown
- [<topic> — <date>](project/session-checkpoint-<date>-<slug>.md) — <one-line hook>
```

**While you are in there, auto-flag stale entries.** Read each existing line
under `## Session checkpoints` and take the linked file's `Branch:` field.
Skip entries where that field is `(no git)` or already `[stale]` — nothing
to re-check. One call covers every remaining line:

```bash
git for-each-ref --format='%(refname:short)' refs/heads
```

A branch present in that list is alive; skip it. Only for a branch absent
from it, confirm there is no remote copy: `git ls-remote --exit-code --heads
origin <branch>`. Prepend `[stale]` only when both checks fail:

```markdown
- [stale] [<topic> — <date>](project/...) — <one-line hook>
```

Do not delete stale lines — `/ai:resume` skips them but they remain visible
history. If the user explicitly asks to prune stale entries, do that as a
separate action.

Keep `MEMORY.md` lean — the file is loaded into every conversation, so
each checkpoint line stays one-liner.

## 6. Self-check before confirming

Before printing "Checkpoint saved", silently verify the memo is useful:

- The body contains at least `## Where we are` AND `## Open / next`.
- Total body bullets across all sections ≥ 3.
- At least one concrete reference: a commit SHA (`[0-9a-f]{7,}`),
  a file path with extension, or a `file:line` reference.

If any check fails, regenerate the sparse sections — do NOT ship a hollow
memo. A hollow checkpoint is worse than no checkpoint because it gives
false confidence that the session was captured.

## 7. Housekeeping run, confirm, stop

**Default = no hygiene run.** The full `ai-kit-hygiene.sh` report is ~5,700
tokens and `/ai:checkpoint` is a snapshot, not an audit; running it on every
checkpoint costs more than it finds. Honour the flags from `<args>`:

**Default and `--skip-housekeeping`** — skip the run; just fire the cheap
cross-cue nudge and go to the confirm print:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-docs-sync-nudge.sh" "<project_path>" --context=checkpoint
```

Show its output to the user verbatim in your reply; the user does not see the
tool result. Silent when nothing applies.

Then list the cards whose column on the project board does not match the work.
Show them to the user as a table: first in plain words what each card is and why
it matters, then its column and the evidence, with the ticket number in its own
column. Leave out a note that there is no project board or no github.com origin:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-board-drift.sh" "<project_path>"
```

Only in the ai-kit repo (`workflow/skills/workflow-audit/` exists): when the date in the newest `docs/audits/workflow-audit-<date>.md` filename is over 30 days old, print one line: `last workflow audit N days ago, run /ai:workflow-audit`; when no such file exists, print `no workflow audit yet, run /ai:workflow-audit`.

**`--also-housekeeping`** — run both checks read-only and capture the
output, applying the same applicability gates the nudge used:

```bash
# /ai:hygiene  — only when an .ai-kit-setup marker exists in the project
bash "${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-hygiene.sh" "<project_path>"
# /ai:docs-sync — only when the project has a docs/ dir, any *.md, or >1 local branch
bash "${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-docs-sync.sh" "<project_path>" --no-prompt
```

(The same `bin/lib/applicability.sh` functions decide each; if neither applies,
run nothing and omit the `## Housekeeping` section.) Fold the results into the
memo's `## Housekeeping` section (§4): the hygiene `Score: N/100`, a one-line
summary per check, and an explicit **Applied** vs **Needs approval** split.
Also print the workflow-audit line from the default branch above when it applies.
Then run the test-cost line and show it to the user verbatim when it prints one:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/bin/ai-kit-test-cost.sh" "<project_path>"
```

- **`--also-housekeeping`:** apply the safe, idempotent fixes now —
  dead-link removal from `MEMORY.md`, empty-dir `rmdir`, finished-work branch
  cleanup. Anything risky (ai-kit version bumps, hook-wiring drift, content
  rewrites) is **never** auto-applied — surface it under "Needs approval" as a
  single closing question, not separate skill-runs.

Then print: "Checkpoint saved: `<relative-path>`. You can run /clear
(or /compact) now."

In `--mid-session` mode: same memo + housekeeping, but print:

```
Checkpoint saved (mid-session): <relative-path>

This did NOT shrink your context — it wrote a memo to disk. To actually free
context: run /compact (keeps the thread) or /clear + /ai:resume (if the context
is polluted with junk a summary would carry forward).

Continue in this session — focus on the next 1-3 items from Open/next; defer
the rest to the doc.
```

Say it plainly. A user who reads "mid-session compaction" and keeps working in
a context that never got smaller has been misled by this skill.

## 8. `--to tmp` path — transfer briefing

This path replaces §2-§7. See [`transfer-briefing.md`](transfer-briefing.md)
for the full procedure (locate prior artefacts, pick the temp path, write
the briefing, redact, self-check, print the path).

</process>

<style>

- The memo (either target) is for a reader with zero conversation history.
  Write so it reads cold: no "as discussed", no "you remember", no implicit
  references.
- Cite SHAs and file paths. Don't paraphrase them into prose.
- Don't capture chitchat, dead ends, or rabbit holes that did not change
  the project state. Capture state changes only.
- If the session was tiny (1-2 commits, no new decisions), say so and
  point at the commit messages instead of duplicating them.

### Example — what good and bad look like (memory target)

**GOOD:**

```markdown
## Done this session
- Ported activities list to new tenant-admin layout (commit `38794c4`).
  Replaces `ComingSoonShell` at `portal/app/tenant-admin/admin/(protected)/activities/page.tsx`.
- Added filter chips + URL-state sync (`38794c4` + `9a1f0c2`).

## Open / next
- T-5.6 enrollments port — start by reading
  `frontend/src/features/admin/pages/enrollments/index.tsx` (~line 124).
- Decide whether to extract `<FilterChips>` to shared/ — defer until
  enrollments port confirms the second use site.
```

**BAD** (vague, no anchors, hollow):

```markdown
## Done this session
- Made progress on the admin section
- Fixed some stuff with the filters
- Discussed the next steps

## Open / next
- Continue with the porting work
- Look at the other pages too
```

The bad version triggers the self-check failure (no SHAs, no paths, fewer
than 3 concrete references). Regenerate it instead of shipping it.

</style>

<output>

**`--to memory`:**

```
Checkpoint saved → <path>
MEMORY.md updated (stale entries auto-flagged: <N>).
Next session: /ai:resume — or read that file + MEMORY.md and pick up from
"Open / next".

You can run /clear (or /compact) now.
```

**`--to tmp`:**

```
Handoff briefing saved → <path>
Redacted: secrets, absolute home paths, PII.
Next session on the receiving end: read that file + run /ai:resume.

You can run /clear now (or copy the file off the machine first).
```

In `--mid-session` mode, swap the trailing "/clear" line for: "This did not
shrink your context — run `/compact` to do that. Then continue in this session:
work the next 1-3 items in focus."

</output>
