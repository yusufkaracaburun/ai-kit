---
name: score
description: Score a layout, screen, component or copy 0-100 against a frozen yes/no checklist written blind, with evidence per item and two independent judge runs. Compares options or versions on the same checklist. Use when the user says "score this", "rate this 0-100", "geef een score", "score dit", "0-100", "/ai:score", or asks "which is better" or "welke is beter" about layouts, screens, components or copy.
---

# Score

Turn "score this 0-100" into a number that two runs agree on. A fixed checklist of yes/no items, written before anyone looks at the options, decides the score. The score is the pass rate. A number this flow did not produce is never called a score.

Claude Code only: the flow needs subagents. On a host without them, say "not scored".

## Not this skill

- **Build a screen and prove it matches a Paper frame or reference image** → [`design-to-code`](../design-to-code/SKILL.md).
- **Judge a code diff before merge** → [`review`](../review/SKILL.md).
- **Find bugs in a running app** → [`qa`](../qa/SKILL.md).

## Roles

- **Lead** (this session): inputs, item sources, self-review, letter mapping, merge, report text. Writes nothing in the project; lead-guard denies it.
- **Writer**: one `subagent_type=ai:explore` spawn. Writes the checklist items blind.
- **Collector**: a `general-purpose` spawn with model sonnet. Writes the files under `.agents/score/<slug>/`. One spawn freezes the checklist, returns its sha256 and renders the evidence; a second one, after the judges, writes the report and the mapping verbatim from the lead's text. It stops the dev server it started and removes the worktrees it created. `.agents/score/` is never committed: the collector adds it to the local exclude file when missing, never to a tracked file (see 4. Evidence).
- **Judges**: two `subagent_type=ai:judge` spawns in score mode.

Everything under `.agents/score/<slug>/` holds letters only, with two exceptions: `mapping-<run>.md` and `render.mjs`. Judges never get either. `<run>` is `<date>-<n>` for the n-th scoring that day, starting at `<date>-1`.

## 1. Inputs

- **Goal**: what this must do for the user, in one sentence. Not stated in this session yet → ask with `AskUserQuestion` before anything else. Never infer it from the options.
- **Options**: the versions to score (routes, components, files, copy). One option is allowed.
- **Context**: who uses it, on what device, where the owner works with it, with what data.
- **Slug**: a short name for the comparison.

## 2. Item sources

Locate them at runtime. Per source, the first dir that exists wins: the project, the user's skills, then the newest plugin cache copy:

```bash
C="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
score_src() { for d in ".claude/skills/$1" "$C/skills/$1" "$(find "$C/plugins/cache" -maxdepth 6 -type d -path "*/skills/$1" | sort -V | tail -1)"; do [ -n "$d" ] && [ -d "$d" ] && { echo "$d"; return; }; done; }
UI=$(score_src ui-ux-pro-max); MWG=$(score_src modern-web-guidance)
ls "$UI"/references/*.md; ls -d "$MWG"/guides/*/
ls "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}"/skills/{design-to-code,copywriter}/SKILL.md
```

Pass absolute file paths: every ui-ux-pro-max `references/*.md`; from modern-web-guidance `guides/accessibility/` (the WCAG source; no WCAG from memory) plus only the guide dirs that match the deliverable (for example `forms/`, `ui-components/`, `visual-design/`); from design-to-code its icons-and-states and Visual hierarchy items only, since the other items compare against a design reference; copywriter for copy. A source that is not installed is left out and named in the report.

## 3. Checklist

Spawn the writer with the goal, the context and the source paths. The brief says: read only these paths, do not open the project tree. The writer still runs in the project's working dir and only the brief fences it; the option-tuned check below is the backstop. Never pass the options, their paths, screenshots or which one anyone prefers. The writer returns 8 to 12 items:

| Field | Content |
| ----- | ------- |
| id | `C1`, `C2`, ... |
| question | one yes/no question |
| why | what it means for the user |
| source | the file (and section) it came from |
| method | **M** measured (`getBoundingClientRect`, `getComputedStyle`, axe, script output such as `wc -w`) or **J** judged on the saved artefact (screenshot or text) |
| threshold | the exact pass line, a number for M items, marked per entry or per set |
| cells | the kind of cell it applies to (viewport, data, state, theme) |
| gate | yes or no, filled by the lead |

An item with no source is dropped. At least half of the items are M when the deliverable is a UI.

**Lead self-review**, before any evidence:

- Merge items that test the same thing. Turn a J item into M wherever the DOM or a tool can answer it.
- Drop items only one option could meet by construction (option-tuned). You know the options; the writer did not.
- Fill the gate column, at most 3 yes: a failed gate means that option cannot win, whatever its score.
- Fix the test matrix from the goal and context, and map each item's cells onto it:
  - **Viewports**: where the deliverable is visible and where the owner works, plus the project's breakpoints. 375 and 1280 px only when none of that is known.
  - **Data**: realistic, and extreme (long names, amounts such as `€ 100.000.000.095,01`, empty lists and fields). Data that skews the layout counts only as a matrix cell.
  - **States**: the ones that exist for this deliverable (default, active, loading, error, empty).
  - **Themes**: when the project has more than one theme, theme is a dimension and every item's cells name it. The collector sets the theme the way the app does (for example `page.emulateMedia({ colorScheme })` or the project's theme class) and names the method in `manifest.md`.
  - Copy-only: one cell per locale or channel instead of viewports.
  - Cell ids are `<viewport>-<data>-<state>[-<theme>]`, for example `1280-extreme-loading-dark`; copy-only `<locale|channel>[-<data>]`. The lead writes the full cell list into the checklist.

After self-review the checklist still has 8 to 12 items and at least half M for a UI; below either limit, spawn the writer again for the missing items.

An item PASSes only when it passes in every cell it maps to; an undecidable or unreachable cell makes it FAIL. An M item's threshold is per entry or per set, as the writer states. Per entry: every visible entry meets it; zero visible entries is undecidable. Per set: a count, pairwise relation or gap over the visible entries (for example at most 1 visible primary action, same bottom y within 1px, no gap over N px), decided on zero entries too.

**Freeze**: the collector writes `.agents/score/<slug>/checklist.v<N>.md` (goal, matrix, items) and returns `shasum -a 256 <file> | cut -d' ' -f1`. The checklist does not change after this. Owner approval is not a gate; the owner can reject it in step 8.

## 4. Evidence

The lead labels the options with random neutral letters (X, Y, Z) and gives the collector the mapping. The collector writes and returns letters only.

- UI only: Playwright must already be in the project. Absent → stop with "not configured". Never add a dependency to the project, never fall back to `curl`. axe-core absent from the project → install a pinned `axe-core@4.14.1` with `npm i` in the collector's temp dir outside the repo, through the heavy-run wrapper; inject `<tmp>/node_modules/axe-core/axe.min.js` with `page.addScriptTag({ path })` after every navigation and record the axe version in `manifest.md`; a comparison uses the axe version recorded in the earlier run's manifest.md. Only when that fails are axe items undecidable, listed in the report.
- UI only: the app is served by the project's dev command, already running or started by the collector.
- The render script lives at `.agents/score/<slug>/render.mjs` and runs with `node`, outside `runs/`, so it is not hashed.
- Heavy runs share the machine's budget: `nice -n 10 bash "${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/ai-kit-heavy-run.sh" <cmd>`, max 2 workers. Exit 75 means the wrapper already waited its full time for room: rerun the same command right away (with loadmaster it keeps its place in line), at most 3 runs in total, then report it and stop. Give the Bash call `timeout: 600000` or run it in the background.
- Extreme-data cells use Playwright `page.route` mocks; when that cannot reach the cell, it is unreachable.
- Per cell, into `.agents/score/<slug>/runs/<run>/<letter>/<cell>/`, where `<cell>` is a cell id from the checklist: the screenshot, the axe output with every `url` field (the page URL) stripped and `helpUrl` kept (it points at the axe docs), and `measure.json`. The collector, who sees the DOM, picks the selector per M item per option per cell (a loading or error state may need another one) and records it in that cell's file:

```json
{ "<item id>": { "selector": "<css>", "entries": [{ "text": "", "aria": "<ariaSnapshot>", "visible": true,
  "box": { "x": 0, "y": 0, "w": 0, "h": 0 }, "<length prop>": { "px": 0 }, "<other prop>": { "value": "<computed>" } }] } }
```

- `visible` is true when `box.w` and `box.h` > 1, no `aria-hidden="true"` sits on the element or an ancestor, no ancestor has `[hidden]`, `visibility` is not hidden and `opacity` > 0. Pixels come from the DOM, never from a screenshot.
- Roles and accessible names come from `locator.nth(i).ariaSnapshot()` per entry (`aria`), never from `aria-label` or `innerText`. `page.accessibility` no longer exists in Playwright 1.64; on a Playwright older than 1.49, which added `ariaSnapshot`, name and role items are undecidable.
- Copy-only: per cell the text and the output of each M item's script (for example `wc.txt`), no browser.
- A cell that cannot be reached: `unreachable: <cell>` in `runs/<run>/<letter>/manifest.md`.
- Keep `.agents/score/` out of git through the local exclude file, which also works in a worktree: `x="$(git rev-parse --git-path info/exclude)"; mkdir -p "$(dirname "$x")"; grep -qxF '.agents/score/' "$x" 2>/dev/null || echo '.agents/score/' >> "$x"`.
- An older version is rendered from its commit SHA in a worktree under `.agents/worktrees/`, with its own dependency install through the lock.

## 5. Score

Spawn both judges in parallel. Each gets the checklist file, the evidence dir `.agents/score/<slug>/runs/<run>/`, the pin and the letters, in a different shuffled order per run. Neither gets the mapping, a self-score or the other judge's report.

Pin: `checklist <hash> · evidence <hash>`, with the evidence hash from:

```bash
(cd "<dir>" && test -n "$(find . -type f ! -name .DS_Store)" && find . -type f ! -name .DS_Store -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256) | shasum -a 256 | cut -d' ' -f1
```

An empty or missing dir prints `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` (the hash of nothing): stop. A judge reporting a pin mismatch: recompute, fix the evidence, rerun both judges. A judge also stops, without a score, on a checklist with more than 3 gates, outside 8 to 12 items, or with an item without a source: fix the checklist as a new version.

**Merge** the two runs per option and item: PASS only when both runs PASS. An item whose result differs between the runs is **unstable**: FAIL, listed, and rewritten in the next version. Undecidable is FAIL. Never average.

- Score per option = merged passed items / total items × 100. Equal weights.
- **Winner**: the highest score among options with no gate failure. A tie, or every option gated: no winner, say so. One option: report "meets all gates" or "does not meet <gate>".

## 6. Report

In chat, in letters:

1. Per option: score `n/N = <score>`, gate failures, unstable items, unreachable cells. The winner line.
2. Checklist path, version and hash. The matrix. Sources used and sources not installed.
3. One table per option: item id, question, run 1, run 2, merged, evidence path or value.
4. Fix list: every FAIL with what the evidence shows and what the threshold needs.

Then a second collector spawn writes that text verbatim to `.agents/score/<slug>/report-<run>.md` and the letter mapping to `.agents/score/<slug>/mapping-<run>.md`. Show the mapping in chat: `X = <option>`.

Never call a number a score unless this flow produced it. Otherwise say "not scored", or label it "estimate".

## 7. Versions

- Compare only scores with the same checklist hash. Show per item what flipped: FAIL to PASS, PASS to FAIL.
- Any unstable item or an owner "no" starts `checklist.v<N+1>.md`, while below the cap of 2 new versions per comparison: back to step 3, then rescore every option and deliverable version on v<N+1>. At the cap, hand the open items to the owner instead. A version made only to fix a checklist the judge rejected does not count toward the cap.
- The v<N+1> writer gets the v<N> item questions with the unstable ones marked, plus the owner's point, rewritten by the lead at goal level with no option names or letters.
- Never edit an item to raise a score. A changed item is a new version, written for the goal, not for an option.

## 8. Close

End with one `AskUserQuestion`: does this result match your judgement? Options: yes, or no with the item that is missing or wrong. Recommend "no, rescore on v<N+1>" when any item is unstable and the cap is not reached; at the cap, recommend handing the open items to the owner; otherwise yes.

Sources: TICK (arXiv 2410.03608) for yes/no checklists and pass-rate scores; Zheng et al. (arXiv 2306.05685) for position, verbosity and self-preference bias in LLM judges; Dawes, R. M. (1979), "The robust beauty of improper linear models in decision making", for unit weights rarely losing to fitted weights.
