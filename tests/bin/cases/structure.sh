#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"


echo "=== skills-count ==="
# section: skills-count
assert "plugin payload carries the changelog" '[ -f "$AIKIT/workflow/CHANGELOG.md" ]'
assert "checkpoint skill exists" '[ -f "$AIKIT/workflow/skills/checkpoint/SKILL.md" ]'
assert "resume skill exists" '[ -f "$AIKIT/workflow/skills/resume/SKILL.md" ]'
assert "rename-housekeeping skill exists" '[ -f "$AIKIT/workflow/skills/rename-housekeeping/SKILL.md" ]'
WA="$AIKIT/workflow/skills/workflow-audit"
for f in SKILL.md brief-chain.md brief-delivery.md brief-evidence.md; do
  assert "workflow-audit has $f" "[ -f \"$WA/$f\" ]"
done
assert "workflow-audit spawns ai:explore" 'grep -q "subagent_type=ai:explore" "$WA/SKILL.md"'
assert "workflow-audit has no model pin" '! head -5 "$WA/SKILL.md" | grep -q "^model:"'
for s in checkpoint next; do
  assert "$s nudges a stale workflow audit" "grep -qF 'last workflow audit N days ago, run /ai:workflow-audit' \"$AIKIT/workflow/skills/$s/SKILL.md\""
done


echo "=== agents ==="
# section: agents
assert "explore exists" '[ -f "$AIKIT/workflow/agents/explore.md" ]'
assert "reviewer exists" '[ -f "$AIKIT/workflow/agents/reviewer.md" ]'
assert "qa-runner exists" '[ -f "$AIKIT/workflow/agents/qa-runner.md" ]'
assert "verifier exists" '[ -f "$AIKIT/workflow/agents/verifier.md" ]'
assert "builder exists" '[ -f "$AIKIT/workflow/agents/builder.md" ]'
assert "designer exists" '[ -f "$AIKIT/workflow/agents/designer.md" ]'
assert "judge exists" '[ -f "$AIKIT/workflow/agents/judge.md" ]'
assert "explore frontmatter name" 'head -5 "$AIKIT/workflow/agents/explore.md" | grep -q "^name: explore$"'
assert "explore frontmatter tools" 'head -5 "$AIKIT/workflow/agents/explore.md" | grep -q "^tools:"'
assert "explore frontmatter pins sonnet" 'head -5 "$AIKIT/workflow/agents/explore.md" | grep -qx "model: sonnet"'
assert "explore format keeps research in one folder per topic with an append-only candidate list" \
  'grep -q "\.agents/research/<topic>/candidates\.md" "$AIKIT/workflow/agents/explore.md" && grep -q "append-only" "$AIKIT/workflow/agents/explore.md" && grep -q "keeps its row and its reason" "$AIKIT/workflow/agents/explore.md"'
assert "explore writes only in the research topic folder" \
  'head -5 "$AIKIT/workflow/agents/explore.md" | grep -q "only writes .agents/research/<topic>/"'
assert "explore format limits the topic to one lowercase segment and writes nothing otherwise" \
  'grep -q "one path segment of lowercase letters, digits and hyphens" "$AIKIT/workflow/agents/explore.md" && grep -q "With any other topic, write nothing and say so in your Summary" "$AIKIT/workflow/agents/explore.md"'
assert "explore format resolves the research folder in the main checkout" \
  'grep -qF "\"\$(cd \"\$(git rev-parse --git-common-dir)/..\" && pwd)/.agents/research/<topic>/\"" "$AIKIT/workflow/agents/explore.md"'
assert "explore format says the folder is local and never staged or committed" \
  'grep -q "never stages or commits it" "$AIKIT/workflow/agents/explore.md"'
assert "reviewer frontmatter name" 'head -5 "$AIKIT/workflow/agents/reviewer.md" | grep -q "^name: reviewer$"'
assert "reviewer frontmatter pins opus" 'head -5 "$AIKIT/workflow/agents/reviewer.md" | grep -qx "model: opus"'
assert "qa-runner frontmatter name" 'head -5 "$AIKIT/workflow/agents/qa-runner.md" | grep -q "^name: qa-runner$"'
assert "qa-runner frontmatter tools" 'head -5 "$AIKIT/workflow/agents/qa-runner.md" | grep -q "^tools:"'
assert "qa-runner frontmatter pins sonnet" 'head -5 "$AIKIT/workflow/agents/qa-runner.md" | grep -qx "model: sonnet"'
assert "qa-runner states its model-pin reason" 'grep -q "^<!-- model-pin: " "$AIKIT/workflow/agents/qa-runner.md"'
assert "verifier frontmatter name" 'head -5 "$AIKIT/workflow/agents/verifier.md" | grep -q "^name: verifier$"'
assert "verifier frontmatter pins opus" 'head -5 "$AIKIT/workflow/agents/verifier.md" | grep -qx "model: opus"'
assert "builder frontmatter name" 'head -5 "$AIKIT/workflow/agents/builder.md" | grep -q "^name: builder$"'
assert "builder frontmatter tools" 'head -5 "$AIKIT/workflow/agents/builder.md" | grep -q "^tools:"'
assert "builder frontmatter pins opus" 'head -5 "$AIKIT/workflow/agents/builder.md" | grep -qx "model: opus"'
assert "designer frontmatter name" 'head -5 "$AIKIT/workflow/agents/designer.md" | grep -q "^name: designer$"'
assert "designer frontmatter pins opus" 'head -5 "$AIKIT/workflow/agents/designer.md" | grep -qx "model: opus"'
# No tools: line on purpose — designer inherits the Paper MCP tools when the host has them.
assert "designer frontmatter has no tools list" '! head -5 "$AIKIT/workflow/agents/designer.md" | grep -q "^tools:"'
assert "judge frontmatter name" 'head -5 "$AIKIT/workflow/agents/judge.md" | grep -q "^name: judge$"'
assert "judge frontmatter pins opus" 'head -5 "$AIKIT/workflow/agents/judge.md" | grep -qx "model: opus"'
assert "judge frontmatter is read-only" 'head -5 "$AIKIT/workflow/agents/judge.md" | grep -qx "tools: Read, Grep, Glob, Bash"'


echo "=== slash-commands ==="
# section: slash-commands
for cmd in doctor which status no-globals upgrade dedupe phase; do
  assert "$cmd command exists"     "[ -f \"$AIKIT/workflow/commands/$cmd.md\" ]"
  assert "$cmd has description"    "head -6 \"$AIKIT/workflow/commands/$cmd.md\" | grep -q '^description:'"
  assert "$cmd has allowed-tools"  "head -6 \"$AIKIT/workflow/commands/$cmd.md\" | grep -q '^allowed-tools:'"
done
for s in docs-sync next phase; do
  assert "$s has one surface, not a skill and a command" \
    "! { [ -f \"$AIKIT/workflow/skills/$s/SKILL.md\" ] && [ -f \"$AIKIT/workflow/commands/$s.md\" ]; }"
done


echo "=== review-skill-delegation ==="
# section: review-skill-delegation
assert "review skill mentions reviewer" 'grep -q "reviewer" "$AIKIT/workflow/skills/review/SKILL.md"'
assert "review skill mentions inline fallback" 'grep -q "Cursor / hosts without subagents" "$AIKIT/workflow/skills/review/SKILL.md"'
# The migrated skills (#3) each carry a Run mode block + name their subagent.
for s in qa diagnose to-issues; do
  assert "$s skill has a Run mode block" 'grep -q "^## Run mode" "$AIKIT/workflow/skills/'"$s"'/SKILL.md"'
done
assert "qa skill delegates to qa-runner" 'grep -q "qa-runner" "$AIKIT/workflow/skills/qa/SKILL.md"'
assert "review skill spawns verifier" 'grep -q "subagent_type=ai:verifier" "$AIKIT/workflow/skills/review/SKILL.md"'
assert "autonomous skill spawns verifier" 'grep -q "subagent_type=ai:verifier" "$AIKIT/workflow/skills/autonomous/SKILL.md"'
assert "autonomous stop conditions list verify-refuted" 'grep -q "exit-gate verify-refuted" "$AIKIT/workflow/skills/autonomous/SKILL.md"'
assert "diagnose skill delegates to explore" 'grep -q "explore" "$AIKIT/workflow/skills/diagnose/SKILL.md"'
assert "to-issues skill delegates to explore" 'grep -q "explore" "$AIKIT/workflow/skills/to-issues/SKILL.md"'
assert "tdd skill has a Run mode block" 'grep -q "^## Run mode" "$AIKIT/workflow/skills/tdd/SKILL.md"'
assert "tdd skill delegates to builder" 'grep -q "subagent_type=ai:builder" "$AIKIT/workflow/skills/tdd/SKILL.md"'
assert "autonomous skill names builder as the per-issue worker" 'grep -q "subagent_type=ai:builder" "$AIKIT/workflow/skills/autonomous/SKILL.md"'
assert "design-to-code skill has a Run mode block" 'grep -q "^## Run mode" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code skill delegates to designer" 'grep -q "subagent_type=ai:designer" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code skill delegates to verifier" 'grep -q "subagent_type=ai:verifier" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code skill delegates scoring to judge" 'grep -q "subagent_type=ai:judge" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code skill caps fix rounds at 2" 'grep -q "round 2 of 2" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
for item in "Render vs reference" "Layout" "Breakpoints" "Theme" "No overflow"; do
  assert "design-to-code checklist has render item: $item" "grep -q \"\\*\\*$item\\*\\*\" \"\$AIKIT/workflow/skills/design-to-code/SKILL.md\""
done
for item in "text" "tokens" "no hardcoded values" "icons and states"; do
  assert "design-to-code checklist has code item: $item" "grep -q \"\\*\\*$item\\*\\*\" \"\$AIKIT/workflow/skills/design-to-code/SKILL.md\""
done
assert "design-to-code ends every run with AskUserQuestion" 'grep -q "AskUserQuestion" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "score skill delegates scoring to judge" 'grep -q "subagent_type=ai:judge" "$AIKIT/workflow/skills/score/SKILL.md"'
assert "score skill writes the checklist blind via explore" 'grep -q "subagent_type=ai:explore" "$AIKIT/workflow/skills/score/SKILL.md"'
assert "score skill leaves evidence to a collector, not qa-runner" '! grep -q "qa-runner" "$AIKIT/workflow/skills/score/SKILL.md" && grep -q "general-purpose" "$AIKIT/workflow/skills/score/SKILL.md"'
assert "score skill counts an unstable item as FAIL" 'grep -q "\*\*unstable\*\*" "$AIKIT/workflow/skills/score/SKILL.md"'
assert "score skill and judge print the same full evidence hash command" 'c=$(grep -m1 "^(cd \"<dir>\" && test -n" "$AIKIT/workflow/skills/score/SKILL.md"); [ -n "$c" ] && grep -qF -- "$c" "$AIKIT/workflow/agents/judge.md"'
assert "judge has a score mode" 'grep -q "Score mode" "$AIKIT/workflow/agents/judge.md"'
assert "judge gives no partial credit" 'grep -q "No partial credit" "$AIKIT/workflow/agents/judge.md"'
assert "judge scores the lowest component" 'grep -q "lowest component" "$AIKIT/workflow/agents/judge.md"'
assert "judge stops at the round cap" 'grep -qF "STOP (cap reached, ask user)" "$AIKIT/workflow/agents/judge.md"'
assert "judge stops at round 2 or later" 'grep -qF "round 2 or later" "$AIKIT/workflow/agents/judge.md"'
assert "design-pin.sh pins untracked files" 'grep -q "git ls-files -o" "$AIKIT/workflow/bin/design-pin.sh"'
assert "design-to-code checklist has UX item: Clicks" 'grep -q "\*\*Clicks\*\*" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge and design-to-code support image reference mode" 'grep -q "\`image\`" "$AIKIT/workflow/agents/judge.md" && grep -q "\`image\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code names the overlay file" 'grep -q "\.agents/design-to-code\.overlay\.json" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
for key in bar tolerance breakpoints themes undesigned_states tasks units; do
  assert "design-to-code overlay lists key: $key" "grep -qF '\"$key\":' \"\$AIKIT/workflow/skills/design-to-code/SKILL.md\""
done
assert "missing overlay key fails as not configured" 'grep -q "not configured" "$AIKIT/workflow/agents/judge.md" && grep -q "not configured" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code requires a list_resources call to succeed" 'grep -q "\`list_resources\` call succeeds" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "default bar is 100 in judge and design-to-code" 'grep -q "default 100" "$AIKIT/workflow/agents/judge.md" && grep -q "every component ≥ 100" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge stops on a pin error without using a round" 'grep -q "no round used" "$AIKIT/workflow/agents/judge.md"'
assert "design-to-code guards against a self-referencing reference" 'grep -q "never under the unit.s \`paths\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code names the only does-not-apply cases" 'grep -qF "Empty \`undesigned_states\` means every state must be present; empty \`mask\`, \`visual.anchored\` or \`layout_exclude\` means nothing is masked, skipped or excluded. Only \`themes\` with one entry, and no task naming this unit, mean does not apply. Any other empty value is FAIL not configured." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code fixes the Clicks evidence line format" 'grep -qF "<n>. click <selector> → <url>" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge and design-to-code accept an approved snapshot" 'grep -q "approved_at" "$AIKIT/workflow/agents/judge.md" && grep -q "approved_at" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code skips Render vs reference when unchanged since approval" 'grep -q "unchanged since approval" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge checks the approved commit exists" 'grep -qF "git cat-file -e <approved_at>^{commit}" "$AIKIT/workflow/agents/judge.md"'
assert "design-to-code overlay tasks name their unit" 'grep -qF '"'"'"unit":'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code counts the mouse-only click path" 'grep -q "mouse-only path" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code overlay units can mask volatile fields" 'grep -qF '"'"'"mask": []'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -q "CSS selectors" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code pins unmasked reference files" 'grep -q "unmasked" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "approved-snapshot diff sees the working tree" '! grep -qF "<approved_at> HEAD" "$AIKIT/workflow/agents/judge.md" && ! grep -qF "<approved_at> HEAD" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "git diff <approved_at> -- <paths>" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code template has no empty approved_at" '! grep -qF '"'"'"approved_at": ""'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Clicks does not apply when no task names the unit" 'grep -qF "No task names this unit: Clicks does not apply" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "select(.unit==" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "only the user's accept sets approval, references or masks" 'grep -qF "Only the user'"'"'s accept in the closing \`AskUserQuestion\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qi "only the user.s accept" "$AIKIT/workflow/agents/judge.md"'
assert "undesigned_states is a closed list" 'grep -qF "\`hover\`, \`focus\`, \`active\`, \`loading\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF '"'"'["hover", "focus"]'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "multi-image sha runs from the repo root" 'grep -q "run from the repo root" "$AIKIT/workflow/agents/judge.md" && grep -q "run from the repo root" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-pin.sh pins the overlay without stored pins" 'grep -qF "jq -S '"'"'del(.units[].pin)'"'"'" "$AIKIT/workflow/bin/design-pin.sh"'
assert "Visual hierarchy b defines form controls" 'grep -qF "Buttons and links are not form controls" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "\`spinbutton\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "Measure popups and portals closed" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
D2C="$AIKIT/workflow/skills/design-to-code/SKILL.md"
assert "design-leads and design-to-code state one OK per module" \
  '! grep -q "with a user OK before the next" "$AIKIT/standards/rules/design-leads.mini.md" && grep -qF "one OK when the module closes, not one per screen" "$AIKIT/standards/rules/design-leads.mini.md" && grep -qF "one OK when the module closes, not one per screen" "$D2C"'
assert "design-to-code: designer, not the lead, produces measure.json and the evidence" \
  '! grep -q "The lead produces \`measure.json\`" "$D2C" && ! grep -q "the lead sets the flags" "$D2C" && ! grep -q "gathered in the main context" "$D2C" && grep -qF "\`designer\` produces \`measure.json\`" "$D2C"'
DESIGNER="$AIKIT/workflow/agents/designer.md"
assert "designer returns measure.json and the audit evidence" \
  '! grep -q "the caller audits and proves" "$DESIGNER" && awk "/^## Output/,/^## What not to do/" "$DESIGNER" | grep -q "^## Audit evidence" && awk "/^## Output/,/^## What not to do/" "$DESIGNER" | grep -qF "measure.json"'
assert "diagnose Phase 4 delegates instrumentation to builder" \
  'awk "/^## Phase 4/,/^## Phase 5/" "$AIKIT/workflow/skills/diagnose/SKILL.md" | grep -q "subagent_type=ai:builder"'
assert "triage reproduce delegates to a subagent" \
  '! grep -q "run tests or commands" "$AIKIT/workflow/skills/triage/SKILL.md" && grep -E "^[0-9]+\. \*\*Reproduce" "$AIKIT/workflow/skills/triage/SKILL.md" | grep -q "subagent_type=ai:explore"'
assert "Visual hierarchy b needs a named group" 'grep -qF "A group with no name is FAIL" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "spacing scale counts as a token only up to scale_max" 'grep -qF "only up to step 24 (6rem)" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF '"'"'"scale_max": 24'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "\`approved_at\`, \`mask\`, \`visual.anchored\`, \`layout_exclude\`, \`scale_max\` and \`visual.group_min_controls\` are optional; no item needs them" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge and design-to-code call design-pin.sh with measure.json" 'grep -qF "design-pin.sh\" <unit-id> <measure.json>" "$AIKIT/workflow/agents/judge.md" && grep -qF "design-pin.sh\" <unit-id> <measure.json>" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge Pin template is the design-pin.sh line verbatim" 'grep -qF "<the design-pin.sh line, verbatim>" "$AIKIT/workflow/agents/judge.md"'
assert "paper mode adds no frame id outside the pin line" '! grep -qF "frame id goes with it" "$AIKIT/workflow/agents/judge.md" && ! grep -qF "frame id goes with it" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "pin hashing is documented only in design-pin.sh" '! grep -qF "It hashes" "$AIKIT/workflow/agents/judge.md" && ! grep -qF "It hashes" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "measure.json schema lives once, in design-to-code" 'grep -qF '"'"'"group": "<nearest visual.group selector or null>"'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && ! grep -qF '"'"'"box":'"'"' "$AIKIT/workflow/agents/judge.md"'
assert "measure.json producer is named once" '! grep -qF "produced by the lead, produced by the lead" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && ! grep -qF "The lead produces \`measure.json\`, produced by the lead" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Layout fails a reference node missing from measure.json" 'grep -qF "no entry in \`measure.json\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Visual hierarchy a counts visible matches" 'grep -qF "at most 1 entry of \`visual.primary\` with \`visible: true\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && ! grep -qF "(\`box.w\` and \`box.h\` > 0)" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Visual hierarchy c defines numeric" 'grep -qF '"'"'^[-+]?[€$]?\s?[\d.,]+\s?%?$'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Visual hierarchy d defines a row" 'grep -qF "vertical box ranges overlap" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Visual hierarchy e measures visual.block gaps" 'grep -qF '"'"'"block":'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "x ranges overlap" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge and design-to-code leave an unreferenced redesign open" 'grep -qF "render open: user decides" "$AIKIT/workflow/agents/judge.md" && grep -qF "render open: user decides" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "measure.json schema stores non-length values" 'grep -qF '"'"'"value": "<computed string>"'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Visual hierarchy b leaves popover-only groups out of scope" 'grep -qF "only inside an open popover or portal are out of scope" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code ties render open to mode open" 'grep -qF '"'"'"mode": "open"'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge scores Render vs reference OPEN in open mode" 'grep -qF "Each item is PASS or FAIL, except Render vs reference when \`reference.mode\` is \`open\`: OPEN, left out of the total." "$AIKIT/workflow/agents/judge.md" && grep -qF "| PASS / FAIL / OPEN |" "$AIKIT/workflow/agents/judge.md"'
assert "only the user sets mode open" 'grep -qF "sets \`mode: \"open\"\`, \`approved_at\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "sets \`mode: \"open\"\`, \`approved_at\`" "$AIKIT/workflow/agents/judge.md"'
assert "Text in open mode checks static copy keys" 'grep -qF "In open mode Text checks that every static copy key has its literal in source or locale." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "measure.json stores a non-length length as value" 'grep -qF "a length property whose computed value is not a length (for example \`line-height: normal\`) uses \`value\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "group minimum is the overlay key group_min_controls" 'grep -qF '"'"'"group_min_controls": 2'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "holds \`visual.group_min_controls\` (default 2) or more form controls" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "a missing optional key means none or its default" 'grep -qF "A missing optional key means none (\`mask\`, \`visual.anchored\`, \`layout_exclude\`, \`approved_at\`) or its default (\`scale_max\`, \`visual.group_min_controls\`)." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "a missing required visual key fails its sub-check" 'grep -qF "A missing required \`visual\` key (\`primary\`, \`group\`, \`block\`, \`max_gap_px\`) fails that sub-check as not configured." "$AIKIT/workflow/skills/design-to-code/SKILL.md" && ! grep -qF "any other missing \`visual\` key" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "sub-check e skips the gap above a user-anchored block" 'grep -qF '"'"'"anchored": []'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "skips the gap between a match of \`visual.anchored\`, which must also match \`visual.block\`, and the nearest block above it whose x range overlaps" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "a \`mask\`, \`visual.anchored\` or \`layout_exclude\` entry" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "a \`mask\`, \`visual.anchored\` or \`layout_exclude\` entry" "$AIKIT/workflow/agents/judge.md"'
assert "measure.json covers visual.anchored" 'grep -qF "\`visual.block\`, \`visual.anchored\`, and every node the reference measures" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "measure.json records a fixed property set" 'grep -qF "margin-top, margin-right, margin-bottom, margin-left, padding-top, padding-right, padding-bottom, padding-left, row-gap, column-gap, border-top-left-radius, border-top-right-radius, border-bottom-right-radius, border-bottom-left-radius, font-size, line-height (lengths); color, background-color, font-weight, text-align (values); and \`box\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "Layout checks only this fixed set." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Layout never checks width and height" 'grep -qF "Width and height are layout results, not authored values: Layout never checks them, and only Visual hierarchy reads \`box\`." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "layout_exclude is a user-only optional key in the example" 'grep -qF '"'"'"layout_exclude": []'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "and lists the excluded selectors in its evidence" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "exclusion too wide" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "match count" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Visual hierarchy b counts only visible controls" 'grep -qF "b counts only entries with \`visible: true\`; an entry with \`visible: false\` and \`focusable: false\` (for example a 1x1 offscreen input) is skipped" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "hidden but focusable" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "measure.json entries carry visible and excluded flags" 'grep -qF '"'"'"visible": <bool>, "excluded": <bool>'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "the judge reads only these flags, never the DOM" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Layout skips invisible entries" 'grep -qF "Layout skips entries with \`excluded: true\`, exempts nodes inside an exclusion" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Clicks count from a cold start" 'grep -qF "Clicks count from a cold start: fixtures, seeded records, login, an auth session wherever it is stored, and defaults that ship in the code (autofocus, a default value) are allowed; drafts, autofill, localStorage and remembered selections are not." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "a named token needs 2 or more consumers" 'grep -qF "2 or more distinct source files" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "visual.group marks only groups of form controls" 'grep -qF "a section that holds only buttons or links carries no \`visual.group\`" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "token consumer count is a fixed git grep command" 'grep -qF "git grep --untracked -l -F -e '"'"'var(<token>)'"'"' -e '"'"'var(<token>,'"'"' -- '"'"'*.css'"'"'" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "consumer rule applies only to tokens this change adds" 'grep -qF "applies only to tokens this change adds; tokens that already existed at \`approved_at\` when it is set, otherwise at \`git merge-base HEAD origin/<default branch>\`, always count, and a new token for a size above \`scale_max\` may have one consumer" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF "see **no hardcoded values** for which named tokens count" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "utility-only tokens skip the consumer count" 'grep -qF "A token is utility-only (for example Tailwind \`max-w-md\`) only with zero \`var(<token>)\` hits plus a named utility class that resolves to it, shown in the evidence; it then skips the count and counts as a token. Otherwise the count stands." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Layout fails an invisible entry the reference shows" 'grep -qF "an entry with \`visible: false\` is FAIL when the reference shows that node at that width, else it is skipped" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "token declarations and comments are not consumers" 'grep -qF "A hit that is a token declaration (\`--y: var(--x)\`) or sits in a comment does not count; the judge lists the counted files in the evidence." "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-pin.sh exists and is executable" '[ -x "$AIKIT/workflow/bin/design-pin.sh" ]'
assert "judge and design-to-code compute the pin with design-pin.sh" 'grep -q "design-pin.sh" "$AIKIT/workflow/agents/judge.md" && grep -q "design-pin.sh" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "judge Bash scope names design-pin.sh" 'grep -q "^- \*\*Read-only.\*\*.*design-pin.sh" "$AIKIT/workflow/agents/judge.md"'
assert "judge and design-to-code take measured values from measure.json" 'grep -q "measure.json" "$AIKIT/workflow/agents/judge.md" && grep -q "measure.json" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF '"'"'"box":'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "approval never exempts Layout" 'grep -q "never Layout" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "no hardcoded values fails an arbitrary value on the scale" 'grep -q "arbitrary value that equals a scale step" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Text counts a runtime-built string by its render" 'grep -q "runtime-built string" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "Clicks max comes from the real path" 'grep -qF "Set \`max\` from the real path" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code checklist has Visual hierarchy" 'grep -q "\*\*Visual hierarchy\*\*" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -qF '"'"'"visual":'"'"' "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
for sub in "One primary action" "every form control sits inside a" "right-aligned" "Label baseline" "max_gap_px"; do
  assert "Visual hierarchy sub-check: $sub" "grep -qF \"$sub\" \"\$AIKIT/workflow/skills/design-to-code/SKILL.md\""
done
assert "design-to-code skill has a store flow with its fallback" 'grep -q "^### store" "$AIKIT/workflow/skills/design-to-code/SKILL.md" && grep -q "app-store-screenshots" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code skill has a Paper rules section" 'grep -q "^## Paper rules" "$AIKIT/workflow/skills/design-to-code/SKILL.md"'
assert "design-to-code, designer and judge carry no Pencil text" '! grep -rqiE "pencil|\.pen\b" "$AIKIT/workflow/skills/design-to-code" "$AIKIT/workflow/agents/designer.md" "$AIKIT/workflow/agents/judge.md"'


echo "=== agent-brief ==="
# section: agent-brief
SK="$AIKIT/workflow/skills"
AG="$AIKIT/workflow/agents"
for s in tdd autonomous design-to-code review; do
  assert "$s skill names triage/AGENT-BRIEF.md as the brief" "grep -qF 'triage/AGENT-BRIEF.md' \"\$SK/$s/SKILL.md\""
done
assert "builder Inputs list the full Agent Brief" 'sed -n "/^## Inputs from caller/,/^## Process/p" "$AG/builder.md" | grep -qF "triage/AGENT-BRIEF.md"'
for a in builder reviewer designer; do
  assert "$a names quality-floor as a mandatory read" "grep -qiF 'mandatory read: \`~/.claude/rules/ai-kit/quality-floor.md\`' \"\$AG/$a.md\""
done
assert "builder no longer points at refactoring.md next to this skill" '! grep -qF "refactoring.md\` next to this skill" "$AG/builder.md"'
assert "builder report gives per-criterion evidence" 'grep -q "^## Criteria" "$AG/builder.md"'
assert "builder report opens with outcome and next action, before ## Changed" 'sed -n "/^\`\`\`markdown/{n;p;q;}" "$AG/builder.md" | grep -q "^<outcome.*next action"'
for f in "$SK/review/SKILL.md" "$AG/reviewer.md"; do
  for item in '"not met" (a blocker)' 'outside the brief' 'quality-floor violation' 'Parity sweep' 'Leftovers'; do
    assert "${f##*/workflow/} checklist: $item" "grep -qF '$item' \"$f\""
  done
  assert "${f##*/workflow/} criteria have an unverified state" "grep -qF 'unverified (caller checks)' \"$f\""
  assert "${f##*/workflow/} severity points at quality-floor, not either-or" "! grep -qF 'Suggestion or Blocker per quality-floor' \"$f\""
  assert "${f##*/workflow/} takes the builder's report" "grep -qF \"the builder's report when present\" \"$f\""
  for h in '## Criteria' '## Parity'; do
    assert "${f##*/workflow/} output has $h before Blockers" "awk '/^$h\$/{h=NR} /^## Blockers\$/{b=NR} END{exit !(h && b && h<b)}' \"$f\""
  done
done
assert "AGENT-BRIEF example brief carries Test command and Decisions in force" '[ "$(grep -cF "**Test command:**" "$SK/triage/AGENT-BRIEF.md")" -ge 2 ] && [ "$(grep -cF "**Decisions in force:**" "$SK/triage/AGENT-BRIEF.md")" -ge 2 ]'
assert "review Pass line carries the Agent Brief" 'grep -q "Pass:.*Agent Brief" "$SK/review/SKILL.md"'
assert "reviewer reads the brief" 'sed -n "/^## Process/,/^## /p" "$AG/reviewer.md" | grep -q "Agent Brief"'
assert "tdd delegates for any size when role=lead" 'grep -qF "role=lead" "$SK/tdd/SKILL.md"'
assert "tdd names lead-guard as the role=lead enforcement" 'grep "role=lead" "$SK/tdd/SKILL.md" | grep -qF "lead-guard"'
assert "review Pass line pins the builder's report" 'grep -qF "and the builder'"'"'s report when present (its \`## Criteria\` lines are claims to check)" "$SK/review/SKILL.md"'
assert "reviewer Inputs pin the builder's report" 'grep -qF "**Builder'"'"'s report** — the builder'"'"'s report when present" "$AG/reviewer.md"'
for f in "$SK/review/SKILL.md" "$AG/reviewer.md"; do
  assert "${f##*/workflow/} Scope item names its severity" 'grep "Scope — any change outside the brief" "'"$f"'" | grep -qF "severity per the quality-floor Severity line"'
done
assert "reviewer falls back to the PR or issue text" 'grep -qF "review against the PR or issue text" "$AG/reviewer.md"'
assert "AGENT-BRIEF has Test command and Decisions in force" 'grep -qF "**Test command:**" "$SK/triage/AGENT-BRIEF.md" && grep -qF "**Decisions in force:**" "$SK/triage/AGENT-BRIEF.md" && grep -qF "docs/decisions.md" "$SK/triage/AGENT-BRIEF.md"'
assert "grill-with-docs appends decisions to docs/decisions.md" 'grep -qF "docs/decisions.md" "$SK/grill-with-docs/SKILL.md"'


echo "=== chain-seams ==="
# section: chain-seams
for s in to-issues to-prd exploratory-test triage; do
  assert "$s takes the issue body shape from triage/ISSUE-BODY.md" "grep -qE '\\((\.\./triage/)?ISSUE-BODY\.md\\)' \"\$SK/$s/SKILL.md\""
done
assert "ISSUE-BODY names the repo templates, the kit fallback and --body-file" 'grep -qF ".github/ISSUE_TEMPLATE/*.md" "$SK/triage/ISSUE-BODY.md" && grep -qF "plugin-current}/context/templates/github/ISSUE_TEMPLATE" "$SK/triage/ISSUE-BODY.md" && grep -qF -- "--body-file" "$SK/triage/ISSUE-BODY.md"'
assert "ISSUE-BODY states the proof rule with a good and a bad example" 'grep -q "^Good: .*(proof: " "$SK/triage/ISSUE-BODY.md" && grep -q "^Bad: " "$SK/triage/ISSUE-BODY.md" && grep -qF "INVEST" "$SK/triage/ISSUE-BODY.md"'
for f in to-issues/SKILL.md to-prd/SKILL.md triage/SKILL.md triage/AGENT-BRIEF.md; do
  assert "$f links the proof rule" "grep -qE 'ISSUE-BODY\.md#provable-checkboxes' \"\$SK/$f\""
done
assert "to-issues carries no issue body of its own" '! grep -qE "<issue-template>|^## (What to build|Acceptance criteria)" "$SK/to-issues/SKILL.md"'
assert "to-prd Idea mode carries no issue body of its own" '! grep -qE "^## (Pain|Proposed delivery|Why-not|Roadmap pointer)|house style" "$SK/to-prd/SKILL.md"'
assert "to-prd has Idea mode and no Defer mode" 'grep -q "^## Idea mode" "$SK/to-prd/SKILL.md" && ! grep -q "Defer mode" "$SK/to-prd/SKILL.md"'
assert "to-prd still triggers on defer, track and follow-up" 'sed -n 3p "$SK/to-prd/SKILL.md" | grep "defer this" | grep "track this for later" | grep -q "follow-up"'
for s in exploratory-test setup; do
  assert "$s marks its untemplated card" "grep -qF '<!-- card: other -->' \"\$SK/$s/SKILL.md\""
done
assert "a PRD takes epic.md's headings by reference, without a card marker" 'grep -qF "the headings of \`epic.md\` come first" "$SK/to-prd/SKILL.md" && ! grep -qE "card: other|^## (Goal|Done when|Out of scope|Definition of Done)" "$SK/to-prd/SKILL.md"'
assert "ISSUE-BODY applies the template's labels and title prefix" 'grep -qF "frontmatter labels and title prefix" "$SK/triage/ISSUE-BODY.md" && ! grep -qF "Default label: \`enhancement\`" "$SK/to-prd/SKILL.md"'
assert "autonomous skips an idea card instead of stopping on it" 'grep -qF "skip <n> idea-card" "$SK/autonomous/SKILL.md" && ! grep "brief-thin" "$SK/autonomous/SKILL.md" | grep -q "idea"'
# PyYAML is not guaranteed on the CI images: in a plain scalar ": " is the break strict parsers reject.
for f in "$SK"/*/SKILL.md "$AIKIT"/workflow/agents/*.md "$AIKIT"/workflow/commands/*.md; do
  # shellcheck disable=SC2034
  DESC="$(sed -n '2,/^---$/s/^description: //p' "$f")"
  assert "${f#"$AIKIT"/workflow/}: description is valid YAML" '[ -n "$DESC" ] && { [[ "$DESC" == [\"\>\|\'"'"']* ]] || ! grep -q ": " <<<"$DESC"; }'
done
assert "AGENT-BRIEF has a Posting section" 'grep -q "^## Posting" "$SK/triage/AGENT-BRIEF.md"'
assert "AGENT-BRIEF reads inputs from the repo, never a scratchpad" 'grep -q "^### Inputs from the repo, not from memory" "$SK/triage/AGENT-BRIEF.md" && grep -qF "scratchpad" "$SK/triage/AGENT-BRIEF.md"'
for s in to-issues to-prd; do
  assert "$s posts the Agent Brief comment with the label" "grep -qF 'post the \`## Agent Brief\` comment with the label' \"\$SK/$s/SKILL.md\" && grep -qF 'AGENT-BRIEF.md' \"\$SK/$s/SKILL.md\""
done
assert "ship brief sits next to the Agent Brief" '[ -f "$SK/triage/SHIP-BRIEF.md" ] && [ ! -d "$SK/_shared" ]'
for s in to-prd autonomous harvest diagnose; do
  assert "$s references the ship brief" "grep -qF 'triage/SHIP-BRIEF.md' \"\$SK/$s/SKILL.md\""
done
AUTO="$SK/autonomous/SKILL.md"
AUTO_Q="$AIKIT/workflow/bin/autonomous-queue.sh"
assert "autonomous queue reads the label from triage-labels.md" 'grep -qF "docs/agents/triage-labels.md" "$AUTO" && grep -qF "docs/agents/triage-labels.md" "$AUTO_Q" && grep -qF -- "--label \"\$READY_LABEL\"" "$AUTO_Q"'
SHIP="$SK/triage/SHIP-BRIEF.md"
assert "verifier checks a card box by box" 'grep -q "^## Card check" "$AG/verifier.md" && grep -qF "no evidence means NOT PROVEN" "$AG/verifier.md" && grep -qF "box names no proof" "$AG/verifier.md" && grep -qF "**POST-MERGE**" "$AG/verifier.md" && grep -q "^## Boxes" "$AG/verifier.md"'
assert "verifier stays read-only with one claim and one verdict for other callers" 'grep -qx "tools: Read, Grep, Glob, Bash" "$AG/verifier.md" && grep -qx "REFUTED | CONFIRMED | UNTESTABLE" "$AG/verifier.md" && grep -qF "Only when the caller passes a card" "$AG/verifier.md"'
assert "autonomous gates on an unproven box and lists the exit" 'grep -qF "| \`exit-gate dod-unproven" "$AUTO" && grep -qF -- "--status Blocked" "$AUTO" && grep -qF "never a closing keyword" "$AUTO" && grep -qF "no commit, no PR, no merge" "$AUTO"'
HANDOVER="$(sed -n '/Hand the card over\.\*\*/,/^7\. /p' "$AUTO")"
assert "autonomous takes a handed-over card out of the queue, with both labels read in the same call" 'grep -qF "READY_LABEL=\$(awk" <<<"$HANDOVER" && grep -qF "HUMAN_LABEL=\$(awk" <<<"$HANDOVER" && grep -qF -- "[ -n \"\$HUMAN_LABEL\" ]" <<<"$HANDOVER" && grep -qF -- "--remove-label \"\$READY_LABEL\"" <<<"$HANDOVER"'
assert "a failed label swap stops the run" 'grep -qF "exit-error label-swap-failed" <<<"$HANDOVER"'
assert "a refused tick is a listed ship stop" 'grep -F "exit-gate git-conflict" "$AUTO" | grep -qF "tick refused"'
assert "verifier box entries are a list, so a pipe in the text survives" '! grep -qF "| Status | Box |" "$AG/verifier.md" && grep -qE "^- PROVEN, NOT PROVEN" "$AG/verifier.md" && grep -qE "^  - box: .*verbatim" "$AG/verifier.md"'
assert "ship brief counts a pre-ticked box without evidence as open" 'grep -qF "ticked before you came counts as open" "$SHIP"'
assert "ship brief adds the merge SHA to the evidence comment" 'grep -qF "add the merge SHA and its evidence to the same comment" "$SHIP"'
assert "ship brief ticks proven boxes by script before the push" 'grep -qF "bin/ai-kit-tick-dod.sh" "$SHIP" && grep -qF "before the push or merge that closes a card" "$SHIP" && grep -qF "one evidence comment" "$SHIP"'
assert "ship brief writes Refs while a box is open, proves post-merge boxes and closes explicitly" 'grep -qF "A box stays open: no closing keyword." "$SHIP" && grep -qF "Post-merge boxes" "$SHIP" && grep -qF "gh issue close N" "$SHIP"'
assert "ship brief gates an epic the same way" 'grep -qF "also an epic, with its Done when and Definition of Done" "$SHIP"'
assert "the tick step is described once" '! grep -rqF "ai-kit-tick-dod" "$AIKIT/workflow/rules" "$AIKIT/workflow/standards/rules"'
assert "autonomous verifier gets staged and untracked new files" 'grep -qF "staged (\`A\`) or" "$AUTO" && grep -qF "untracked (\`??\`)" "$AUTO"'
assert "ship brief requires a review APPROVE on the staged tree" 'grep -qF "stage nothing beyond the reviewed paths" "$SK/triage/SHIP-BRIEF.md"'
assert "ship brief deletes a squash-merged branch with -D" 'grep -qF "git branch -D <branch>" "$SK/triage/SHIP-BRIEF.md" && grep -qF "says \`MERGED\`" "$SK/triage/SHIP-BRIEF.md" && grep -qF "git worktree remove <path>" "$SK/triage/SHIP-BRIEF.md"'
assert "ship brief checks headRefOid before -D and never forces a worktree remove" 'grep -qF "headRefOid" "$SK/triage/SHIP-BRIEF.md" && grep -qF "never \`--force\`" "$SK/triage/SHIP-BRIEF.md"'
assert "review: the lead stages by explicit path" 'grep -qF "the lead stages by explicit path" "$SK/review/SKILL.md"'
assert "autonomous has no exit-gate security row" '! grep -qF "exit-gate security" "$AUTO"'
assert "autonomous runs no git switch -c or gh pr create itself" '! grep -qF "git switch -c" "$AUTO" && ! grep -qF "gh pr create" "$AUTO"'
for s in review qa diagnose; do
  assert "$s names the builder brief" "grep -qF 'builder brief' \"\$SK/$s/SKILL.md\" && grep -qF 'subagent_type=ai:builder' \"\$SK/$s/SKILL.md\""
done
assert "qa has no inline fix-and-commit step" '! grep -qF "fix one issue, commit" "$SK/qa/SKILL.md" && ! grep -qF "run the fix loop here" "$SK/qa/SKILL.md"'
assert "diagnose has no inline apply-the-fix step" '! grep -qE "^[0-9]+\. Apply the fix" "$SK/diagnose/SKILL.md"'
D2C="$SK/design-to-code/SKILL.md"
assert "design-to-code runs reviewer on designer diffs before the judge" 'grep -qF "subagent_type=ai:reviewer" "$D2C" && grep -qF "before its judge" "$D2C"'
assert "design-to-code reviewer targets the uncommitted working tree" 'grep -qF "target \"working tree vs HEAD\"" "$D2C" && grep -qF "run build, review, score and prove inline" "$D2C"'
assert "design-to-code fixes drift frame first, then code" 'grep -qF "frame first, then code" "$D2C" && grep -qF "Drift is fixed frame-first." "$AIKIT/standards/rules/design-leads.mini.md"'
assert "design-to-code drops the stale mobile and quota lines" '! grep -qF "Mobile is not designed in Paper yet" "$D2C" && ! grep -qF "100 MCP calls per week" "$D2C" "$AG/designer.md"'
GF="$AIKIT/standards/rules/grill-first.mini.md"
for s in grill-with-docs validate-idea design-to-code score; do
  assert "grill-first phase table lists $s" "grep -E '^ +\\|' \"\$GF\" | grep -qF '\`$s\`'"
done
assert "grill-first names the real deployment-on-demand path" 'p=standards/rules/feedback/deployment-on-demand.mini.md; grep -qF "$p" "$GF" && [ -f "$AIKIT/$p" ]'


echo "=== plugin-manifest ==="
# section: plugin-manifest
PLUGIN_JSON="$AIKIT/workflow/.claude-plugin/plugin.json"
assert "plugin.json exists" '[ -f "$PLUGIN_JSON" ]'
assert "plugin.json is valid JSON" 'python3 -c "import json; json.load(open(\"$PLUGIN_JSON\"))"'
assert "plugin.json name is ai" 'python3 -c "import json; d=json.load(open(\"$PLUGIN_JSON\")); assert d[\"name\"]==\"ai\""'
assert "plugin.json has description" 'python3 -c "import json; d=json.load(open(\"$PLUGIN_JSON\")); assert d.get(\"description\")"'
assert "plugin.json has version" 'python3 -c "import json; d=json.load(open(\"$PLUGIN_JSON\")); assert d.get(\"version\")"'

# The marketplace catalog moved to the standalone yusufkaracaburun/marketplace
# repo on 2026-05-23 (closes #9). The in-repo `.claude-plugin/marketplace.json`
# must NOT come back — its presence would resurrect the legacy install path.
assert "in-repo marketplace.json is removed" '[ ! -f "$AIKIT/.claude-plugin/marketplace.json" ]'
assert "no .claude-plugin/ directory at repo root" '[ ! -d "$AIKIT/.claude-plugin" ]'

# plugin.json:version equals VERSION.
assert "VERSION/plugin.json version equality" \
  'bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1'


echo "=== sync-plugin-version-drift ==="
# section: sync-plugin-version-drift
# sync-plugin-version.sh stamps drift away.
#
# Against a throwaway root, never the repo. This block used to write
# `0.0.0-drift` into the real workflow/.claude-plugin/plugin.json and restore
# it three commands later, while run-all.sh dispatches cases four at a time.
# Any case invoking ai-kit-doctor.sh inside that window saw the corrupted
# manifest, got a warning, and exited 1 — which is the whole of #134. It read
# as an environment quirk because the window is milliseconds wide, it never
# reproduced when doctor was run on its own, and it landed on a different
# assertion each time depending on which doctor call happened to fall inside
# it. Shared mutable state in a parallel suite, not a platform divergence.
#
# resolve_ai_kit_root honours AI_KIT_ROOT ahead of script location, so a root
# holding just VERSION and the manifest is enough. No change to
# sync-plugin-version.sh, and no serialising the suite to make one test safe.
TMP_PLUGIN_ROOT=$(mktemp -d)
mkdir -p "$TMP_PLUGIN_ROOT/workflow/.claude-plugin"
cp "$AIKIT/VERSION" "$TMP_PLUGIN_ROOT/VERSION"
cp "$PLUGIN_JSON" "$TMP_PLUGIN_ROOT/workflow/.claude-plugin/plugin.json"

python3 -c "
import json
p='$TMP_PLUGIN_ROOT/workflow/.claude-plugin/plugin.json'
d=json.load(open(p))
d['version']='0.0.0-drift'
json.dump(d, open(p,'w'), indent=2)
open(p,'a').write('\n')
"
set +e
AI_KIT_ROOT="$TMP_PLUGIN_ROOT" bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1
SYNC_DRIFT_EXIT=$?
set -e
assert "sync-plugin-version --check detects drift" '[ "$SYNC_DRIFT_EXIT" -eq 1 ]'
AI_KIT_ROOT="$TMP_PLUGIN_ROOT" bash "$AIKIT/bin/sync-plugin-version.sh" >/dev/null
set +e
AI_KIT_ROOT="$TMP_PLUGIN_ROOT" bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1
SYNC_STAMP_EXIT=$?
set -e
assert "sync-plugin-version stamps drift away" '[ "$SYNC_STAMP_EXIT" -eq 0 ]'

# The repo's own manifest must be untouched throughout — that is the property
# the parallel suite depends on.
assert "the repo manifest was never mutated" \
  'bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1'
rm -rf "$TMP_PLUGIN_ROOT"


echo "=== plugin-hooks-resolve ==="
# section: plugin-hooks-resolve
BUNDLED_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "bundled hooks.json exists" '[ -f "$BUNDLED_JSON" ]'
assert "hooks.json is valid JSON" 'python3 -c "import json; json.load(open(\"$BUNDLED_JSON\"))"'
assert "hooks.json has PostToolUse Skill matcher" 'python3 -c "
import json
d=json.load(open(\"$BUNDLED_JSON\"))
e=d[\"hooks\"][\"PostToolUse\"][0]
assert e[\"matcher\"]==\"^Skill\$\"
assert e[\"hooks\"][0][\"command\"]==\"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/post-skill-log.sh\"
"'
assert "every hooks.json command is an executable file under workflow/" 'python3 -c "
import json, os
d=json.load(open(\"$BUNDLED_JSON\"))
cmds={h[\"command\"] for bs in d[\"hooks\"].values() for b in bs for h in b[\"hooks\"]}
bad=[c for c in cmds if not os.access(c.replace(\"\${CLAUDE_PLUGIN_ROOT}\", \"$AIKIT/workflow\"), os.X_OK)]
assert not bad, bad
"'
assert "no committed hook copies under workflow/hooks" '[ -z "$(find "$AIKIT/workflow/hooks" -name "*.sh")" ]'

# apply-sandcastle.sh overwrites the copied main.mts with main.ts.template, so
# the template is what users actually run. Re-vendoring one and not the other
# ships two different scaffolds; the manifest says so in prose, this enforces it.
assert "sandcastle main.ts.template byte-identical to main.mts" \
  'cmp -s "$AIKIT/orchestration/sandcastle/main.ts.template" "$AIKIT/orchestration/sandcastle/sequential-reviewer/main.mts"' 

# The --check family only catches drift in a mirror that EXISTS. workflow/
# had no orchestration/ at all for five releases, so nothing drifted and
# nothing complained — apply-sandcastle.sh just left an empty .sandcastle/
# and /ai:setup branch 8 reported success. The durable guard is behavioural:
# run the plugin-side script and require it to actually produce the scaffold.
TMP_SC=$(mktemp -d)
printf '{"name":"t"}' > "$TMP_SC/package.json"
bash "$AIKIT/workflow/bin/apply-sandcastle.sh" "$TMP_SC" >/dev/null 2>&1 || true
SC_FILES=$(find "$TMP_SC/.sandcastle" -type f 2>/dev/null | wc -l | tr -d ' ')
assert "plugin-side apply-sandcastle produces a non-empty scaffold" '[ "$SC_FILES" -ge 5 ]'
assert "plugin-side scaffold leaves no unresolved placeholders" \
  '! grep -rq "{{INSTALL_CMD}}\|{{COPY_TO_WORKTREE}}" "$TMP_SC/.sandcastle" 2>/dev/null'
rm -rf "$TMP_SC"
assert "workflow/context/templates/github exists in plugin" '[ -d "$AIKIT/workflow/context/templates/github" ]'
assert "workflow/bin/ai-kit-doctor.sh exists" '[ -x "$AIKIT/workflow/bin/ai-kit-doctor.sh" ]'
assert "plugin commands use CLAUDE_PLUGIN_ROOT" '! grep -lE "AI_KIT_ROOT.*\\\$HOME/\\.config/ai-kit/root.*}/bin/" "$AIKIT/workflow/commands/"*.md'



echo "=== VERSION ==="
# section: VERSION
assert "VERSION file" '[ -f "$AIKIT/VERSION" ]'


echo "=== eval-golden ==="
# section: eval-golden
# Each golden must satisfy its own rubric — catches drift where you weaken
# either the rubric or the golden without keeping them in sync.
if "$AIKIT/bin/eval-golden.sh" --validate-all > /tmp/eval-golden.out 2>&1; then
  GOLDEN_OK=true
else
  GOLDEN_OK=false
  echo "  (eval-golden.sh failures — see /tmp/eval-golden.out)"
  tail -20 /tmp/eval-golden.out
fi
assert "all goldens satisfy own rubric" '[ "$GOLDEN_OK" = true ]'

# A deliberately bad response must FAIL several checks — sanity for the
# rubric runner itself (catches the runner silently passing everything).
TMP_BAD_RESP=$(mktemp)
cat > "$TMP_BAD_RESP" <<'BADRESP'
---
id: cart-checkout
---

# Trivial response, hits none of the structural checks.

Some words here.
BADRESP
set +e
"$AIKIT/bin/eval-golden.sh" tdd cart-checkout "$TMP_BAD_RESP" > /tmp/eval-golden-bad.out 2>&1
BAD_EXIT=$?
set -e
assert "bad response fails (exit 1)" '[ "$BAD_EXIT" -eq 1 ]'
assert "bad response reports failed checks" 'grep -q "FAIL" /tmp/eval-golden-bad.out'
rm -f "$TMP_BAD_RESP"

# Coverage: each priority skill (to-prd, tdd) has a golden.
for prio in to-prd tdd; do
  assert "golden exists: $prio" '[ -f "$AIKIT/tests/eval/goldens/$prio"/*.md ] || ls "$AIKIT/tests/eval/goldens/$prio"/*.md >/dev/null 2>&1'
done


echo "=== eval-structure ==="
# section: eval-structure
if "$AIKIT/tests/bin/eval-structure.sh" > /tmp/eval-structure.out 2>&1; then
  STRUCT_OK=true
else
  STRUCT_OK=false
  echo "  (eval-structure.sh failures — see /tmp/eval-structure.out)"
  tail -20 /tmp/eval-structure.out
fi
assert "eval-structure clean" '[ "$STRUCT_OK" = true ]'


print_summary_and_exit
