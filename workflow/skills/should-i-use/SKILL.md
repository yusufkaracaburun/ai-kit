---
name: should-i-use
description: Assess whether a tool, library, repo, URL, article, pasted text, or image is worth adopting in the current project. Produces a structured verdict — vendor, wire, adopt-as-pattern, adopt and delete ours, trial, or ignore — with status check, value, cohesion impact, and a recommendation. Use when the user shares a tool / repo / link / screenshot and asks "should I use this", "beoordeel dit", "wat vind je hiervan", "is dit iets voor ons", or whether something belongs in the project.
---

# should-i-use

Evaluate a candidate — a tool, library, repo, URL, article, pasted text, or image —
for adoption in the **current project**. Produce one structured verdict. Be a
critical advisor, not a hype amplifier: most candidates do not belong.

## Input

The candidate arrives in any form. Normalise it first:

- **Repo / tool** — resolve the default branch first
  (`gh api repos/<owner>/<repo> --jq .default_branch`), then fetch the README
  from it. Never assume `main`: a repo whose default branch is a working branch
  will serve you a stale `main`, and you will assess a version nobody installs.
  Record the HEAD SHA; every later claim is about that commit. Note language,
  runtime, dependencies, licence.
  If the tool is already installed locally, diff the install against that SHA
  before assessing. They drift.
  If the candidate bundles multiple items (skills, agents, rules, commands),
  enumerate every item against a literal directory/file listing before writing
  any count or per-item claim. A narrative read of the README undercounts —
  it misses the item nobody's prose mentioned.
- **URL / article** — fetch it. Extract what the thing *is*, not the author's enthusiasm.
- **Pasted text** — read it as given.
- **Image** — read it visually; identify the tool, architecture, or screenshot shown.

If the candidate is ambiguous, ask one clarifying question before assessing —
never guess what it is.

**Check for a missing half.** If the candidate delegates part of its job to a
companion ("apply the X skill", "requires Y"), you were handed a system and
shown one piece. Ask for the rest before judging: a verdict on half a system is
a verdict on the wrong thing.

**Run the dedupe ecosystem check first** (`/ai:dedupe`, Surface 5), before any
verdict, and report what it found. If the kit or an installed plugin already
covers the candidate's area, say so and name it.

## Two tracks — check both when the candidate is tooling-shaped

Every candidate gets **Track B**. Only candidates whose value is "helps
AI-assisted coding" — a skill, plugin, MCP server, hook recipe, rule pack, or
companion tool — also get **Track A**. A business-logic dependency (an ORM, a
date library, a payment SDK) never gets Track A; ai-kit does not catalog those
— go straight to Track B for those. Converse case: an "AI agent framework" or
similar SDK the *project* would consume as an application dependency (its own
users talk to it) is still business-logic-only here — Track A is about tools
that help the coding agent build the project, not tools the project embeds for
its own end users.

**cwd is never the signal for which track to skip.** Before collapsing Track A
and Track B because the session happens to be running from ai-kit's own repo,
ask explicitly: is this candidate about ai-kit's *own* build/release tooling
(a linter for its bash scripts, a CI action for its test suite), or is it
catalog/companion-shaped — something a *consuming* project would install (a
skill, plugin, agent-harness, hook pack, rule pack, MCP server)? Only the
former collapses Track A and Track B into one verdict, because Track B's
target genuinely is ai-kit itself there. The latter — most candidates arriving
via this skill — never collapses: Track B must still be run against the real
consuming project(s) ai-kit is deployed in (surface them from memory, the
user's known projects, or ask), read directly, never assumed from ai-kit's own
tree or from what those projects contained last time you looked. A candidate
can fail Track A (wrong for ai-kit's own catalog) and still need a real Track
B verdict for downstream use, and the reverse.

**Track A — does ai-kit's own catalog have a gap?** ai-kit is not "wherever
this skill happens to be running" — it is a fixed, separate project, reachable
via `$AI_KIT_ROOT` from any repo (`bin/lib/ai-kit-root.sh` resolves it: env var
→ script location → `~/.config/ai-kit/root`). Its job is to equip *every other
project* at setup time, so a gap in its own catalogs
(`$AI_KIT_ROOT/standards/external/companions.json`, `plugins.json`,
`mcp-servers.json`, `hooks-patterns.json`, `subagents.json`) is worth fixing
even when the repo you're evaluating from doesn't personally need the
candidate. Run this **before** writing any "wrong repo, Ignore" verdict — grep
those files for the candidate's category, don't assume from memory. Two
independent questions, always both:

1. Is the *specific candidate* worth ai-kit adopting (licence, pricing,
   maturity — the six-part verdict below, applied to ai-kit as the project)?
2. Does ai-kit's catalog have a **gap** in that category that a *different*,
   better-fitting tool could fill — regardless of (1)'s answer? A candidate can
   fail (1) and still surface a real (2).

If `$AI_KIT_ROOT` cannot be resolved (a pure plugin-cache install with no
global clone), say so explicitly and skip Track A rather than silently
omitting it.

**Track B — does the current project (or you, personally) have the problem?**
Answer this before anything else on this track. If the project does not have
the problem, the candidate's licence, maturity and cohesion cost do not
matter, and the work you do on them is wasted.

Four questions, in order. Stop at the first one you cannot answer.

1. **Where does it hurt here?** Name the pain in this repo, not in general. If
   you cannot, the answer is Ignore and you are done.
2. **Where would it fire?** Give paths and counts from this repo, never
   categories. "This is a Laravel project so a Laravel tool fits" is true of
   every Laravel project. "21 Mail classes and 153 Blade templates carry
   customer-facing text" is true of this one.
3. **Who would run it?** A role that exists here. If the honest answer is "the
   person, in any repo", the scope is personal and the project should not carry
   it.
4. **What does it cost here?** Always-on context budget, install footprint,
   maintenance, and what it adds to the number of things a newcomer must learn.

**"No signal" has two different causes.** Either the project genuinely lacks
the pattern, or your detection method — an existing scorer, a grep, a tool
you're used to trusting — doesn't recognise that pattern yet. Confirm which
one before writing Ignore: check by hand (grep the repo's real content)
rather than trusting an existing signal list. A missing signal *type* is a
tooling gap worth flagging, not proof the project has no signal.

**No verdict without a path or a count from this project.** A verdict built
only from the candidate's own README is a verdict about the candidate, not
about whether you should use it.

Read the repo to answer these: stack, size, brownfield versus greenfield, and
the tooling already in place (`package.json`, configs, `AGENTS.md` /
`CLAUDE.md`, installed skills). A candidate that fits a 300-file brownfield
repo can be pure noise in a 5-file greenfield one.

**Trial before a positive verdict.** A trial is one real task in the
consuming repo, in a worktree there, with one metric chosen before the run,
compared against today's way. README text, vendor benchmarks and "looks like
X" are not evidence. The same goes for objections: "this could collide with
X" is a hypothesis until you run it. Verify a downloaded binary's checksum
first, run it in a scratch dir, and remove what the trial installed.

**Ceiling before trial.** For a candidate whose value is lower cost or fewer
tokens, first work out what share of total spend its target is: the token
classes from ccusage, and the volume of the thing it compresses from the
transcripts. A tool that compresses something worth 6% of spend cannot save
more than 6%. State the ceiling in the verdict.

**Budget.** One real task and one agent run (builder or designer) per trial,
without asking. Anything above that (several runs, a paid API, a
machine-wide install, a device or simulator) is not yours to spend: the
verdict is **Trial** with a cost estimate, and the user decides.

If a trial is blocked (a sandbox guard, infra you don't have), say so, mark
the objection **Untested**, and hand the user the smallest repro they could
run (exact commands, exact signal to look for). A blocked test is never a
settled reason to Ignore.

This applies as much to claims about **this project's own mechanisms** as to
the candidate's. "X is redundant, we already do Y" is a testable claim about
Y's actual behaviour — grep the delivery code, check the config, run the
thing Y is supposed to run — not a given fact you can assume from a rule's
name, its frontmatter label, or its stated intent. An Ignore that rests on an
untested "already covered" is the same failure as an Adopt that rests on an
untested benchmark.

**Re-asked candidate: advance the evidence, don't restate the verdict.** If
`plugins-excluded.json` / `VETTING.md` already has an entry for this
candidate, re-reading it is the start of the pass, not the end. Check the
HEAD SHA and version against upstream now — re-verify every claim that
carries a specific number or specific behaviour, don't assume the old
snapshot still holds. Then look at what the old entry left **Untested**: that
is the actual to-do for this pass. A second verdict that repeats the same
untested objection in the same words is not a re-verification, it is a copy.

## The six-part verdict

When only Track B applies, produce one verdict. When both tracks apply, produce
**two** — labelled `Track A (ai-kit)` and `Track B (<this project>)` — they are
allowed to differ, and often should: Track A can Ignore while Track B Wires, or
the reverse.

Produce exactly these, as a compact structured block — tables over prose:

1. **What it is** — one paragraph. Problem it solves, runtime / dependencies,
   licence. Follow the licence to its source rather than stopping at the
   `LICENSE` file: packaged work often carries terms the wrapper does not
   restate, and a permissive header on copyleft-derived text is the failure you
   are looking for. Say which parts of the thing each licence covers.
2. **Status** — already present in this project? Overlaps with something already
   installed? Name the overlap explicitly.

   Check overlap by **derivation**, not only by name. Two things with different
   names can be the same material: grep the candidate's most distinctive
   artefacts (its word lists, its examples, its rule numbering) against the
   repo. A proven copy (same source or a fork) already inside under another
   name is an Ignore, and the easiest to miss. Anything that only overlaps
   goes to a trial against ours.

   Name the **scope** the value hangs on:

   | Scope | Value hangs on | Belongs |
   | ----- | -------------- | ------- |
   | project | this repo's stack or shape | per-project wiring, signal-gated |
   | person | whoever is working, in any repo | their own global install |
   | one-off | a task that ends | run it, wire nothing |

   One-off vs person: would you reach for this again next week, in an
   unrelated repo? Yes → person; no → one-off. Don't default to one-off just
   because today's invocation looks like a single task.

   Scope decides the verdict as often as category does. A great tool at the
   wrong scope is noise in every repo that did not ask for it.
3. **Added value** — the evidence from Track B's four questions (or Track A's
   gap-check), carried into the verdict: the paths, the counts, the role. If you cannot
   restate the value using something found in this repo, the value is generic
   marketing copy and you should say that instead.
4. **Decision** — pick one:

   | Verdict | When |
   | ------- | ---- |
   | **Vendor** | Rare. Only if the thing is small, license-clean, and must live in-repo. Carries maintenance + drift cost. |
   | **Wire** | Install from upstream; the project keeps only integration glue. Default for real external tools. |
   | **Adopt as pattern** | It is an idea or template, not a package — reimplement it natively and credit the source. |
   | **Adopt and delete ours** | It does what one of our own skills or scripts does, and the trial shows it is at least as good. Wire it, remove ours. |
   | **Trial** | No trial yet, or one above budget. Give the plan: repo, task, metric, baseline, cost. |
   | **Ignore** | Without a trial, only on hard facts: licence, abandoned, wrong platform, security, no named pain in the consuming repo (Track B q1), a proven copy of something the kit already has (same source or a fork), or a measured cost ceiling under 2% of spend. A tool that only does something similar to ours, or "no added value", needs a trial; it can end in Adopt and delete ours. |

   Vendor, Wire and both Adopt verdicts need a filled **Trial block**; without
   one the verdict is Trial:

   | repo | task | metric | baseline | result | date | re-measure date |
   | ---- | ---- | ------ | -------- | ------ | ---- | --------------- |

5. **Cohesion impact** — honest. More tools ≠ higher quality. A good tool in the
   wrong category *lowers* coherence. Flag scope-creep and accumulation.
6. **Recommendation** — one clear call, the next concrete step, and a question
   back to the user.

## Two reframes to apply

- **"Wire, don't vendor."** Owning someone else's source = licence + maintenance +
  version drift. Prefer integration glue that points at the upstream.
- **"Score" is not completeness.** Adding things does not raise a project's
  quality score. The score that matters: does *this* project get measurably
  better. Separate that from any imagined "more = better" metric.

## Record the verdict

A verdict that lives only in a chat transcript gets re-litigated. Before you
finish, write it where this project keeps decisions, and say where you put it.

- **Adopt** (vendor, wire, or pattern) — run the project's vetting bar first if
  it has one, and record the result. In ai-kit that is
  `standards/external/VETTING.md`, whose criteria include a licence check, a
  marketing-versus-code parity check, a maturity check, a pinned provenance
  SHA, and a security scan. The Trial block goes in the row's `TRIAL:` line;
  the suite fails a positive row without it.
- **Every Adopt** opens a `/ai:to-prd` Idea-mode issue dated 14 days out,
  naming the usage metric: Skill calls from the `post-skill-log` hook, or the
  tool's own log. At the re-measure, 0 uses means add a nudge (hook or skill
  wiring) or reverse the verdict.
- **Ignore** — record the reason next to the candidate's name, not just the
  verdict. Six months on, "we looked at this and said no" is worth nothing;
  "this is `unslop` under another name, already in two of our files" stops the
  next person re-adopting it. In ai-kit that is
  `standards/external/plugins-excluded.json`. Tag each objection **Confirmed**
  (you ran the test) or **Untested** (you could not, and said why) so the next
  pass knows what is still owed instead of re-parking the same unproven claim.

When the project has no such place, say so and propose one rather than
inventing a file nobody will read.

**Track A verdicts are recorded in ai-kit's repo, not the current one.** If you
were invoked from a different project, default to queuing it — the same
`/ai:to-prd` Idea-mode path (label `catalog-candidate`) `recommend-tools` already uses
for an ADOPT-shaped finding — rather than editing `VETTING.md` /
`plugins-excluded.json` directly. Only edit `$AI_KIT_ROOT` in place when the
user explicitly asks for it done now, `$AI_KIT_ROOT` resolved to a real git
working copy (`git -C "$AI_KIT_ROOT" rev-parse --git-dir` succeeds — a plain
plugin-cache install has no `.git` at all and cannot be committed to), and you
confirm the user has push rights there — do not assume the current project's
session carries them over.

## Output discipline

- Lead with the verdict, then the evidence. The user wants the call, not a tour.
- Wrong-category candidates: say so plainly, even if the thing is excellent on
  its own terms.
- If you genuinely cannot decide without the user choosing scope (e.g. greenfield
  vs brownfield intent), ask one question — do not hedge the whole verdict.
