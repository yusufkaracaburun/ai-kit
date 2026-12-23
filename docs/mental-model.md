# Mental model

How the 33 skills fit together, plus the 7 subagents and 9 slash commands they call. Read this once; refer back when picking the right skill (or subagent, or command) for a turn.

For "what is a skill vs a subagent vs a slash command?" see [glossary.md](glossary.md). For "I want to add X — which primitive?" see [primitives.md](primitives.md).

## The lifecycle loop

```
   ┌─→ IDEATION      grill-with-docs · to-prd · validate-idea
   │      │
   │      ▼
   │   DEVELOPMENT   to-issues → triage → tdd
   │      │
   │      ▼
   │   TESTING       review · qa · diagnose · score
   │      │
   │      ▼
   │   DEPLOYMENT    (project release procedure)
   │      │
   │      ▼
   │   OPS & REVIEW  retro · checkpoint · workflow-audit
   │      │
   └──────┘

   Cross-cutting:   setup · recommend-rules · recommend-tools · optimize
```

## Which skill, when

| You are about to … | Use this skill |
| ------------------ | -------------- |
| Stress-test a plan against `CONTEXT.md` and ADRs, updating them as decisions land | `grill-with-docs` |
| Turn a vague idea into a PRD | `to-prd` |
| Shatter a plan / PRD into N independently-grabbable tracer-bullet issues | `to-issues` |
| Move incoming issues through triage states, ready for an agent | `triage` |
| Build a feature via red-green-refactor | `tdd` |
| Build a screen from a design file and prove the code matches it | `design-to-code` |
| Rebuild an existing site's pages as local code | `clone-website` |
| Get a second pass on a diff before PR | `review` |
| Smoke-test a running web app | `qa` |
| Hunt a hard bug or perf regression | `diagnose` |
| Score or compare layouts, screens or copy 0-100 on a frozen checklist | `score` |
| Cut dead code, unused packages, slow Docker layers, a slow or bloated test suite or an overloaded laptop, measured before and after | `optimize` |
| Close a sprint or cycle | `retro` |
| Audit the kit workflow and compare with the previous run | `workflow-audit` |
| Transfer briefing to another machine / agent / teammate | `checkpoint --to tmp` |
| Configure ai-kit in a new repo | `setup` |
| Save session state for `/clear`, resume later | `checkpoint` ↔ `resume` |
| Context is big and you want to keep working | `/compact` — not `checkpoint`, which writes a memo without shrinking context |
| Recommend canonical rules for the detected stack | `recommend-rules` |
| Wire optional companion tools (graphify, caveman) | `recommend-tools` |
| Capture ONE surfaced lead as an idea — one issue + one roadmap paragraph (not for breaking down planned work; use `to-issues` for that) | `to-prd` (Idea mode) |
| Drain a `ready-for-agent` queue end-to-end (spike) | `autonomous` |

## Subagents (Claude Code only)

| You are running … | Delegate to … |
| ----------------- | -------------- |
| `review` skill on Claude Code | `reviewer` (full pre-merge review with structured markdown report; pinned to `opus` with a `model-pin` reason) |
| `qa` skill on Claude Code | `qa-runner` (full QA pass, web only — Playwright/CLI tests, structured findings report; large browser output stays isolated) |
| A blocker from `review`, or the "acceptance criteria met" claim before `autonomous` ships | `verifier` (adversarial check of one claim — REFUTED / CONFIRMED / UNTESTABLE, verdict only; pinned to `opus` with a `model-pin` reason) |
| `design-to-code` audit, after each build or fix round | `judge` (scores a deliverable against a fixed yes/no checklist with evidence per item, lowest component is the score, at most 2 fix rounds, verdict and fix list only; pinned to `opus` with a `model-pin` reason) |
| `score` skill | `judge` (score mode, two parallel runs) + `explore` (blind checklist writer) + general-purpose collector |
| `tdd` skill on Claude Code, change spans ≥3 files; `autonomous` per issue | `builder` (whole red→green→refactor pass against the acceptance criteria; returns a Changed/Tests report opening with the diff stat and the verbatim test count, takes heavy runs only when the brief grants them, never commits or discards work; pinned to `opus` with a `model-pin` reason) |
| `design-to-code` build flow, one per frame | `designer` (UI from a design frame against the project's own tokens and components; Design sources / Changed / States / Verified report, never commits; Paper design mode when the brief makes the Paper design the deliverable; pinned to `opus` with a `model-pin` reason) |
| Codebase walk from `diagnose`, `to-issues` | `explore` (read-only sweeps, ≤300 lines, structured return; pinned to `sonnet` with a `model-pin` reason) |
| Cross-file impact analysis from any other skill | `explore` |

Subagents are Claude Code-only. Cursor and other hosts fall back to the inline checklist inside the calling skill — single source of truth.

## Slash commands (IDE-native diagnostics)

| You want to … | Use this slash command |
| ------------- | ----------------------- |
| Check ai-kit install health from inside the chat | `/ai:doctor` |
| Route an intent to the right skill | `/ai:which "<your intent>"` |
| Show project ai-kit status (version, marker, drift) | `/ai:status` |
| Toggle the global-check opt-out | `/ai:no-globals on\|off\|status` |
| Re-stamp the project marker after pulling new ai-kit | `/ai:upgrade` |
| Capture an idea in one shot (issue + roadmap entry) | `/ai:to-prd idea "<lead>"` |

Slash commands wrap `bin/ai-kit-*.sh` scripts. They're optional — you can always run the underlying script directly.

## Dependencies between skills

- `tdd` reads ADRs in the area you're touching (uses domain glossary from `CONTEXT.md`).
- `review` checks alignment with `CONTEXT.md` and recent ADRs — it expects them to exist.
- `retro` reads usage-stats (opt-in) from `bin/usage-stats.sh` to ground questions in observed behaviour.
- `diagnose` builds its feedback loop *first*; everything else is mechanical.

## The three habits the kit encodes

1. **Vertical slices over horizontal.** One test → one impl → repeat. Don't write all tests then all code. Encoded in `tdd`.
2. **Build the feedback loop first.** A failing test, a curl, a Playwright script — *something* that gives pass/fail in seconds. Encoded in `diagnose`.
3. **Make decisions visible.** Domain in `CONTEXT.md`, decisions in `docs/adr/`, agent config in `docs/agents/`. The skills lean on these; if they're missing, the skills get vaguer.

## What ai-kit deliberately does NOT do

- It does not run code for you.
- It does not auto-commit (each skill suggests; you approve).
- It does not send anything to the network (the opt-in usage log is local-only).
- It does not lock you to a stack — there are no curated lists of "good" frameworks. `dev-environment.md` is filled from your repo's detected tooling.
- It does not impose a methodology — Scrum and Kanban are both supported as optional Tier B.

See [architecture.md](architecture.md) for how primitives reach the host, [eval.md](eval.md) for how to verify the skills haven't drifted, and the [examples](../.examples/) for setup walkthroughs.
