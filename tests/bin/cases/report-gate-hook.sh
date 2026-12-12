#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/report-gate.sh"

TMP_H=$(mktemp -d)
trap 'rm -rf "$TMP_H"' EXIT
export HOME="$TMP_H"
CLAIMS="$TMP_H/.config/ai-kit/claims"
mkdir -p "$CLAIMS"
printf -- '---\nrole: lead\n---\n' > "$CLAIMS/lead1.md"
printf -- '---\nrole: build\n---\n' > "$CLAIMS/build1.md"

EXPLORE=$'## Summary\nFound it.\n\n## Findings\n- a.sh:3\n\n## Dropped\n| Candidate | Reason | Evidence |\n|---|---|---|\n| b.sh | older | b.sh:1 |\n\n## Files inspected\n- a.sh\n\n## Confidence: high\nchecked both.'
BUILDER=$'Done, green.\n\n## Changed\n a.sh | 2 +-\n\n## Tests\n./t.sh\n  PASS: 4  FAIL: 0\n\n## Noticed, not done\n- none'
DESIGNER=$'## Design sources\nnone\n\n## Changed\n- a.tsx:1\n\n## Verified\nshot.png matches\n\n## Audit evidence\n- shot.png\n\n## Noticed, not done\n- none'

# fire <agent_type> <message> [stop_hook_active] [session] -> block reason, empty on pass
fire() {
  jq -nc --arg t "$1" --arg m "$2" --argjson a "${3:-false}" --arg s "${4:-lead1}" \
    '{session_id: $s, hook_event_name: "SubagentStop", agent_type: $t, last_assistant_message: $m, stop_hook_active: $a}' |
    bash "$HOOK" | jq -r 'select(.decision == "block") | .reason' 2>/dev/null || true
}

echo "=== report-gate: block ==="
# section: report-gate-block
OUT=$(fire explore "${EXPLORE/\#\# Dropped*\#\# Files/## Files}")
assert "explore without Dropped blocks" '[[ "$OUT" == *"\"Dropped\""* ]]'
assert "explore reason says what Dropped holds" '[[ "$OUT" == *"candidate, reason, evidence"* ]] && [[ "$OUT" == *"\"none\""* ]]'
OUT=$(fire explore "${EXPLORE/| b.sh | older | b.sh:1 |/}")
assert "a Dropped table with only its header row still counts (header is content)" '[ -z "$OUT" ]'
OUT=$(fire explore $'## Summary\nx\n## Dropped\n## Files inspected\n- a')
assert "an empty Dropped heading blocks" '[[ "$OUT" == *"\"Dropped\""* ]]'
OUT=$(fire builder "${BUILDER/\#\# Tests*\#\# Noticed/## Noticed}")
assert "builder without Tests blocks" '[[ "$OUT" == *"\"Tests\""* ]]'
OUT=$(fire designer "${DESIGNER/\#\# Audit evidence*\#\# Noticed/## Noticed}")
assert "designer without Audit evidence blocks" '[[ "$OUT" == *"\"Audit evidence\""* ]]'
for t in Explore ai:explore AI:Builder ai:designer; do
  OUT=$(fire "$t" "No sections.")
  assert "agent type $t is checked" '[ -n "$OUT" ]'
done
OUT=$(fire builder "No sections.")
assert "reason asks for the whole report again" '[[ "$OUT" == *"whole report"* ]]'
assert "builder reason accepts none run with the reason" '[[ "$OUT" == *"\"none run\" with the reason"* ]]'
RAW=$(jq -nc '{session_id: "lead1", agent_type: "builder", last_assistant_message: "x"}' | bash "$HOOK")
assert "block output is decision block with a reason" '[ "$(jq -r .decision <<<"$RAW")" = block ] && [ -n "$(jq -r .reason <<<"$RAW")" ]'

echo "=== report-gate: pass ==="
# section: report-gate-pass
OUT=$(fire explore "${EXPLORE/| Candidate*b.sh:1 |/none}")
assert "none is valid" '[ -z "$OUT" ]'
OUT=$(fire explore $'## Summary\nx\n\n**Dropped:** none')
assert "a bold Dropped label with none passes" '[ -z "$OUT" ]'
OUT=$(fire builder "$BUILDER")
assert "builder with Tests passes" '[ -z "$OUT" ]'
OUT=$(fire designer "$DESIGNER")
assert "designer with Audit evidence passes" '[ -z "$OUT" ]'
RAW=$(jq -nc '{session_id: "lead1", agent_type: "builder", last_assistant_message: "x", stop_hook_active: true}' | bash "$HOOK"; echo "rc=$?")
assert "stop_hook_active true passes, so a report goes back at most once" '[ "$RAW" = "rc=0" ]'
OUT=$(fire explore $'## Summary\nx\n\n## Dropped\n**none**\n\n## Files inspected\n- a')
assert "a Dropped heading with bold none passes" '[ -z "$OUT" ]'
OUT=$(fire explore $'## Dropped\n_None._')
assert "an italic None. passes" '[ -z "$OUT" ]'
OUT=$(fire explore $'## Dropped\n**2026-12-12:** old tool, see a.md:3\n**2026-12-11:** other, see b.md:1')
assert "a Dropped block of bold-dated lines passes" '[ -z "$OUT" ]'
OUT=$(fire explore $'## Dropped\n**Note** nothing fit')
assert "a bold word with text after it is content" '[ -z "$OUT" ]'
OUT=$(fire builder "No sections." false build1)
assert "a role=build session passes" '[ -z "$OUT" ]'
OUT=$(fire builder "No sections." false nosuch)
assert "a session without a claim passes" '[ -z "$OUT" ]'
OUT=$(fire builder "No sections." false lead1)
assert "a role=lead session blocks" '[ -n "$OUT" ]'
STOPS=($'Blocked: the base SHA differs (abc vs def).' $'## Blocked\nThe frame is missing.' $'**Question:** which frame is the target?' $'Not done, tests not run.\n\n## Blocked / unverified\n- base SHA differs'
  'Blocked on the missing frame.' 'Question: which frame is the target?' $'## Question\nWhich frame?')
for m in "${STOPS[@]}"; do
  for t in builder ai:designer; do
    OUT=$(fire "$t" "$m")
    assert "$t early stop passes without its section: ${m:0:30}" '[ -z "$OUT" ]'
  done
done
OUT=$(fire builder $'Done, green.\n\n## Changed\n- a\n\nBlocked: none')
assert "a Blocked line that is neither the first line nor the first heading does not exempt" '[ -n "$OUT" ]'
OUT=$(fire explore 'Blocked: no topic.')
assert "an explore report is not exempted by an early-stop marker" '[ -n "$OUT" ]'
for m in 'Blocked: n/a' 'Blocked: N/A.' 'Blocked: nothing' 'Blocked: No.' 'Blocked: -' 'Question: none' 'Question: nothing.' 'Question: ?' 'Question: -' \
  'Blocked: none' '**Blocked**: none' 'Blocked by nothing, all done.' 'Question answered: yes, frame A.' $'Done.\n\n## Question for later\n- naming'; do
  OUT=$(fire builder "$m")
  assert "not an early stop, sent back: ${m:0:30}" '[[ "$OUT" == *"\"Tests\""* ]]'
done
OUT=$(fire builder $'Done.\n\n## Tests-only notes\n- flaky')
assert "a heading with a hyphen right after the section name is not that section" '[[ "$OUT" == *"\"Tests\""* ]]'
OUT=$(fire builder 'Blockedness is fine.')
assert "a word that only starts with the marker does not exempt" '[ -n "$OUT" ]'
assert "header names the subagent transcript fallback" 'sed -n "2,25p" "$AIKIT/workflow/bin/hooks/report-gate.sh" | grep -q "agent_transcript_path"'
for t in reviewer judge verifier qa-runner general-purpose ai:reviewer; do
  OUT=$(fire "$t" "No sections.")
  assert "agent type $t passes" '[ -z "$OUT" ]'
done

echo "=== report-gate: subagent transcript ==="
# section: report-gate-transcript
# transcript <file> <last text>: a subagent transcript in the host's JSONL shape, one line per content block.
transcript() {
  {
    jq -nc '{type: "user", message: {role: "user", content: "the brief"}}'
    jq -nc '{type: "assistant", message: {id: "m1", role: "assistant", content: [{type: "tool_use", id: "t", name: "Bash", input: {}}]}}'
    jq -nc '{type: "user", message: {role: "user", content: [{type: "tool_result", tool_use_id: "t", content: "ok"}]}}'
    jq -nc --arg t "$2" '{type: "assistant", message: {id: "m2", role: "assistant", content: [{type: "text", text: $t}]}}'
  } > "$1"
}
# fire_tr <agent_type> <agent_transcript_path> -> block reason, empty on pass
fire_tr() {
  jq -nc --arg t "$1" --arg p "$2" \
    '{session_id: "lead1", hook_event_name: "SubagentStop", agent_type: $t, last_assistant_message: "", agent_transcript_path: $p, stop_hook_active: false}' |
    bash "$HOOK" | jq -r 'select(.decision == "block") | .reason' 2>/dev/null || true
}
transcript "$TMP_H/bare.jsonl" "No sections."
transcript "$TMP_H/full.jsonl" "$BUILDER"
OUT=$(fire_tr builder "$TMP_H/bare.jsonl")
assert "an empty message is judged from the subagent transcript: missing section goes back" '[[ "$OUT" == *"\"Tests\""* ]]'
OUT=$(fire_tr builder "$TMP_H/full.jsonl")
assert "an empty message with a transcript report that has the section passes" '[ -z "$OUT" ]'
OUT=$(fire_tr builder "$TMP_H/nosuch.jsonl")
assert "an empty message with no readable transcript passes" '[ -z "$OUT" ]'

echo "=== report-gate: fail open ==="
# section: report-gate-safety
for p in 'not json' '' '{"session_id":"lead1","agent_type":"builder"}' '{"session_id":"lead1","agent_type":"builder","last_assistant_message":""}' '{"session_id":"lead1","agent_type":5,"last_assistant_message":"x"}'; do
  RAW=$(printf '%s' "$p" | bash "$HOOK" 2>&1; echo "rc=$?")
  assert "silent pass: ${p:0:40}" '[ "$RAW" = "rc=0" ]'
done
NOJQ="$TMP_H/nojq"
mkdir -p "$NOJQ"
for b in bash cat awk tr; do ln -sf "$(command -v "$b")" "$NOJQ/$b"; done
RAW=$(printf '%s' '{"session_id":"lead1","agent_type":"builder","last_assistant_message":"x"}' | PATH="$NOJQ" "$NOJQ/bash" "$HOOK" 2>&1; echo "rc=$?")
assert "without jq: silent pass" '[ "$RAW" = "rc=0" ]'

echo "=== report-gate: one list, three formats ==="
# section: report-gate-formats
# shellcheck source=../../../workflow/bin/lib/report-sections.sh
source "$AIKIT/workflow/bin/lib/report-sections.sh"
for t in explore builder designer; do
  names="$(report_sections "$t")"
  assert "$t has at least one required section" '[ -n "$names" ]'
  while IFS= read -r n; do
    assert "$t format names required section \"$n\" as a heading" 'grep -qx "## $n" "$AIKIT/workflow/agents/$t.md"'
  done <<<"$names"
done
assert "builder requires Tests" '[ "$(report_sections builder)" = Tests ]'
assert "designer requires Audit evidence" '[ "$(report_sections designer)" = "Audit evidence" ]'
assert "explore requires Dropped" '[ "$(report_sections explore)" = Dropped ]'
assert "explore format defines Dropped as candidate, reason, evidence with none valid" \
  'grep -q "| Candidate | Reason | Evidence |" "$AIKIT/workflow/agents/explore.md" && grep -qi "\"none\"" <(sed -n "/^## Dropped/,/^## Files/p" "$AIKIT/workflow/agents/explore.md")'

echo "=== report-gate: plugin delivery ==="
# section: report-gate-plugin
assert "hooks.json registers report-gate on SubagentStop" \
  'jq -e '"'"'[.hooks.SubagentStop[].hooks[].command] | index("${CLAUDE_PLUGIN_ROOT}/bin/hooks/report-gate.sh")'"'"' "$AIKIT/workflow/hooks/hooks.json" >/dev/null'
assert "no agent file carries its own hooks" '! grep -l "^hooks:" "$AIKIT"/workflow/agents/*.md'

print_summary_and_exit
