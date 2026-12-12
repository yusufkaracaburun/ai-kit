#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/question-gate.sh"
NUDGE="$AIKIT/bin/hooks/lead-nudge.sh"

TMP_H=$(mktemp -d)
trap 'rm -rf "$TMP_H"' EXIT
export HOME="$TMP_H"
unset CLAUDE_CONFIG_DIR
MARKS="$TMP_H/.config/ai-kit/questions"

# q <header> <first label> [second label] -> one question object
q() {
  jq -nc --arg h "$1" --arg a "$2" --arg b "${3:-Other}" \
    '{question: ("Pick for " + $h + "?"), header: $h, multiSelect: false,
      options: [{label: $a, description: "x"}, {label: $b, description: "y"}]}'
}

# fire <session_id> <question json>... -> deny reason, empty on pass
fire() {
  local s="$1"; shift
  printf '%s\n' "$@" | jq -sc --arg s "$s" \
    '{session_id: $s, hook_event_name: "PreToolUse", tool_name: "AskUserQuestion", tool_input: {questions: .}}' |
    bash "$HOOK" | jq -r 'select(.hookSpecificOutput.permissionDecision == "deny") | .hookSpecificOutput.permissionDecisionReason' 2>/dev/null || true
}

echo "=== question-gate: deny ==="
# section: question-gate-deny
OUT=$(fire s1 "$(q Scope "One PR")")
assert "denies an unmarked first option, reason names the header" '[[ "$OUT" == *"Scope"* ]] && [[ "$OUT" == *"(Recommended)"* ]]'
assert "deny writes no marker" '[ ! -e "$MARKS/s1" ]'
OUT=$(fire s1 "$(q Scope "One PR" "Two PRs (Recommended)")")
assert "mark on second option denies" '[[ "$OUT" == *"Scope"* ]]'
OUT=$(fire s1 "$(q Scope "One PR (Recommended)")" "$(q Trigger "On save")")
assert "two questions, second unmarked: names only the second header" '[[ "$OUT" == *"Trigger"* ]] && [[ "$OUT" != *"Scope"* ]]'
OUT=$(fire s1 "$(q Scope "One PR")" "$(q Trigger "On save")")
assert "two failing questions: names both headers" '[[ "$OUT" == *"Scope"* ]] && [[ "$OUT" == *"Trigger"* ]]'
assert "session without a role claim still denies" '[ ! -f "$TMP_H/.config/ai-kit/claims/s1.md" ] && [ -n "$OUT" ]'

echo "=== question-gate: pass ==="
# section: question-gate-pass
RAW=$(printf '%s\n' "$(q Scope "One PR (Recommended)")" | jq -sc '{session_id: "s2", tool_name: "AskUserQuestion", tool_input: {questions: .}}' | bash "$HOOK"; echo "rc=$?")
assert "English mark passes silently, exit 0" '[ "$RAW" = "rc=0" ]'
assert "pass writes the marker for that session" '[ -f "$MARKS/s2" ]'
assert "no marker for another session" '[ ! -e "$MARKS/s1" ] && [ ! -e "$MARKS/s3" ]'
RAW=$(printf '%s\n' "$(q Scope "Eén PR (Aanbevolen)")" | jq -sc '{session_id: "s3", tool_name: "AskUserQuestion", tool_input: {questions: .}}' | bash "$HOOK"; echo "rc=$?")
assert "Dutch mark passes silently, exit 0" '[ "$RAW" = "rc=0" ]'
assert "Dutch pass writes the marker" '[ -f "$MARKS/s3" ]'
OUT=$(fire "a/../b" "$(q Scope "One PR (Recommended — reversible)")")
assert "session id is sanitized into one file name" '[ -z "$OUT" ] && [ -f "$MARKS/a____b" ]'

echo "=== question-gate: marker cleared on next prompt ==="
# section: question-gate-clear
python3 -c 'import json; print(json.dumps({"session_id": "s2", "prompt": "ok"}))' | bash "$NUDGE" >/dev/null 2>&1 || true
assert "prompt-submit hook removes the session's marker" '[ ! -e "$MARKS/s2" ]'
assert "prompt-submit hook leaves another session's marker" '[ -f "$MARKS/s3" ]'

echo "=== question-gate: fail open ==="
# section: question-gate-safety
for p in 'not json' '{"session_id":"s4","tool_name":"AskUserQuestion","tool_input":{"questions":[]}}' \
  '{"tool_name":"AskUserQuestion","tool_input":{"questions":[{"header":"H","options":[{"label":"x"}]}]}}' \
  '{"session_id":"s4","tool_name":"AskUserQuestion","tool_input":{"questions":[{"header":"H","options":["x","y"]}]}}' ''; do
  RAW=$(printf '%s' "$p" | bash "$HOOK" 2>&1; echo "rc=$?")
  assert "silent pass, no marker: ${p:0:40}" '[ "$RAW" = "rc=0" ] && [ ! -e "$MARKS/s4" ]'
done

echo "=== question-gate: plugin delivery ==="
# section: question-gate-plugin
HOOKS_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "hooks.json registers question-gate on the AskUserQuestion matcher" \
  'jq -e '"'"'[.hooks.PreToolUse[] | select(.matcher == "^AskUserQuestion$") | .hooks[].command] | index("${CLAUDE_PLUGIN_ROOT}/bin/hooks/question-gate.sh")'"'"' "$HOOKS_JSON" >/dev/null'

print_summary_and_exit
