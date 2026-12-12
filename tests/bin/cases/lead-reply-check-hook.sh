#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/lead-reply-check.sh"

TMP_H=$(mktemp -d)
export HOME="$TMP_H"
bash "$AIKIT/bin/ai-kit-claim.sh" --session lead1 set role=lead >/dev/null
bash "$AIKIT/bin/ai-kit-claim.sh" --session build1 set role=build >/dev/null

BLOCK='```yaml\nDoing: review · builder · running\nWhere: master\nNeeds-you (0): -\nAdvice: wait\n```\nDone.'

# Transcript lines in Claude Code's shape: one JSONL line per content block.
user() { printf '{"type":"user","message":{"role":"user","content":"%s"}}\n' "$1"; }
text() { printf '{"type":"assistant","message":{"id":"%s","role":"assistant","content":[{"type":"text","text":"%s"}]}}\n' "$1" "$2"; }
tool() { printf '{"type":"assistant","message":{"id":"%s","role":"assistant","content":[{"type":"tool_use","id":"t","name":"Bash","input":{}}]}}\n' "$1"; }
think() { printf '{"type":"assistant","message":{"id":"%s","role":"assistant","content":[{"type":"thinking","thinking":"x"}]}}\n' "$1"; }
result() { printf '{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"t","content":"ok"}]}}\n'; }

fire() {
  # fire <session_id> <transcript file> [stop_hook_active] -> hook stdout
  python3 -c 'import json,sys; print(json.dumps({"session_id": sys.argv[1], "transcript_path": sys.argv[2], "hook_event_name": "Stop", "stop_hook_active": sys.argv[3] == "true"}))' \
    "$1" "$2" "${3:-false}" | bash "$HOOK" 2>/dev/null || true
}
fire_msg() {
  # fire_msg <session_id> <last_assistant_message> <transcript file> [stop_hook_active] -> hook stdout
  python3 -c 'import json,sys; print(json.dumps({"session_id": sys.argv[1], "last_assistant_message": sys.argv[2].replace("\\n", "\n"), "transcript_path": sys.argv[3], "hook_event_name": "Stop", "stop_hook_active": sys.argv[4] == "true"}))' \
    "$1" "$2" "$3" "${4:-false}" | bash "$HOOK" 2>/dev/null || true
}
decision() { python3 -c 'import json,sys; print(json.loads(sys.stdin.read())["decision"])' <<<"$1" 2>/dev/null || true; }

T="$TMP_H/t"
mkdir -p "$T"
{ user "ok"; text m1 "Klaar."; } > "$T/bare.jsonl"
{ user "ok"; text m1 "$BLOCK"; } > "$T/block.jsonl"
{ user "ok"; text m1 '```yaml\nWhere: master\n```\nDone.'; } > "$T/nodoing.jsonl"
{ user "go"; text m1 "$BLOCK"; tool m1; result; think m2; text m2 "Builder klaar."; } > "$T/late.jsonl"
{ user "go"; tool m1; result; think m2; text m2 "$BLOCK"; } > "$T/thinkfirst.jsonl"
{ user "go"; text m1 "Start."; tool m1; result; tool m2; } > "$T/toolonly.jsonl"
{ user "ok"; text m1 "Klaar."; user "nog een"; } > "$T/unflushed.jsonl"

echo "=== lead-reply-check: lead replies ==="
# section: lead-reply-check-blocks
OUT=$(fire lead1 "$T/bare.jsonl")
assert "lead reply without the block is blocked" '[ "$(decision "$OUT")" = block ]'
assert "block reason names the yaml status block" '[[ "$OUT" == *'"'"'open with the ```yaml status block (Doing / Where / Needs-you / Advice)'"'"'* ]]'
OUT=$(fire lead1 "$T/nodoing.jsonl")
assert "yaml fence without Doing: is blocked" '[ "$(decision "$OUT")" = block ]'
OUT=$(fire lead1 "$T/late.jsonl")
assert "final message without the block is blocked" '[ "$(decision "$OUT")" = block ]'

# section: lead-reply-check-passes
OUT=$(fire lead1 "$T/block.jsonl")
assert "lead reply opening with the block passes" '[ -z "$OUT" ]'
OUT=$(fire lead1 "$T/thinkfirst.jsonl")
assert "thinking line before the block text passes" '[ -z "$OUT" ]'
OUT=$(fire lead1 "$T/toolonly.jsonl")
assert "final message with only tool calls passes" '[ -z "$OUT" ]'
OUT=$(fire lead1 "$T/unflushed.jsonl")
assert "user prompt after the last reply (not flushed yet) passes" '[ -z "$OUT" ]'

echo "=== lead-reply-check: last_assistant_message ==="
# section: lead-reply-check-payload
OUT=$(fire_msg lead1 "Klaar." "$T/block.jsonl")
assert "payload reply without the block is blocked, transcript ignored" '[ "$(decision "$OUT")" = block ]'
OUT=$(fire_msg lead1 "$BLOCK" "$T/bare.jsonl")
assert "payload reply with the block passes, transcript ignored" '[ -z "$OUT" ]'
OUT=$(fire_msg lead1 "" "$T/bare.jsonl")
assert "empty payload reply falls back to the transcript" '[ "$(decision "$OUT")" = block ]'

echo "=== lead-reply-check: head-lead link line ==="
# section: lead-reply-check-link
OUT=$(fire_msg lead1 '```yaml\nDoing: review · builder · running\nWhere: master\nLead: head-app\nNeeds-you (0): -\nAdvice: wait\n```\nDone.' "$T/bare.jsonl")
assert "linked session's block with the Lead line passes" '[ -z "$OUT" ]'
OUT=$(fire_msg lead1 "$BLOCK" "$T/bare.jsonl")
assert "block without the Lead line passes" '[ -z "$OUT" ]'
OUT=$(fire_msg lead1 '```yaml\nDoing: x\nLead: head-app\nNeeds-you: 1 (release go)\n```' "$T/block.jsonl")
assert "Lead line does not hide an open Needs-you count" '[ "$(decision "$OUT")" = block ]'

echo "=== lead-reply-check: Needs-you without a question ==="
# section: lead-reply-check-needs-you
OPEN='```yaml\nDoing: review · builder · running\nWhere: master\nNeeds-you: 2 open: release go, copy\nAdvice: ship\n```\nDone.'
MARK="$TMP_H/.config/ai-kit/questions/lead1"
OUT=$(fire_msg lead1 "$OPEN" "$T/block.jsonl")
assert "blocks open points without a question" '[ "$(decision "$OUT")" = block ]'
assert "open-points reason names the interactive question tool" '[[ "$OUT" == *AskUserQuestion* ]]'
OUT=$(fire_msg lead1 '```yaml\nDoing: x\nNeeds-you: 1 (release go)\n```' "$T/block.jsonl")
assert "count followed by text is blocked" '[ "$(decision "$OUT")" = block ]'
OUT=$(fire_msg lead1 '```yaml\nDoing: x\nNeeds-you (3): a, b, c\n```' "$T/block.jsonl")
assert "count in parentheses is blocked" '[ "$(decision "$OUT")" = block ]'
mkdir -p "$(dirname "$MARK")"
: > "$MARK"
OUT=$(fire_msg lead1 "$OPEN" "$T/block.jsonl")
rm -f "$MARK"
assert "passes with marker" '[ -z "$OUT" ]'
for n in 'Needs-you: 0' 'Needs-you: none' 'Needs-you (0): -' 'Needs-you: -'; do
  OUT=$(fire_msg lead1 '```yaml\nDoing: x\n'"$n"'\n```\nNeeds-you: 2 in prose' "$T/block.jsonl")
  assert "passes when nothing is open ($n)" '[ -z "$OUT" ]'
done
OUT=$(fire_msg build1 "$OPEN" "$T/block.jsonl")
assert "open points without the lead role pass" '[ -z "$OUT" ]'
OUT=$(fire_msg lead1 "$OPEN" "$T/block.jsonl" true)
assert "open points with stop_hook_active pass" '[ -z "$OUT" ]'
{ user "ok"; text m1 "$OPEN"; } > "$T/open.jsonl"
OUT=$(fire lead1 "$T/open.jsonl")
assert "open points read from the transcript only pass" '[ -z "$OUT" ]'
OUT=$(fire_msg "" "$OPEN" "$T/block.jsonl")
assert "open points without a session id pass" '[ -z "$OUT" ]'

echo "=== lead-reply-check: guards ==="
# section: lead-reply-check-guards
OUT=$(fire lead1 "$T/bare.jsonl" true)
assert "stop_hook_active passes" '[ -z "$OUT" ]'
OUT=$(fire build1 "$T/bare.jsonl")
assert "role=build passes" '[ -z "$OUT" ]'
OUT=$(fire noclaim "$T/bare.jsonl")
assert "no claim passes" '[ -z "$OUT" ]'
OUT=$(fire lead1 "$T/missing.jsonl")
assert "missing transcript passes" '[ -z "$OUT" ]'
set +e
EMPTY_OUT=$(bash "$HOOK" </dev/null 2>&1)
EMPTY_RC=$?
STUB="$TMP_H/stub"
mkdir -p "$STUB"
for t in bash cat awk; do ln -s "$(command -v "$t")" "$STUB/$t"; done
NOTOOL_OUT=$(PATH="$STUB" bash "$HOOK" <<<'{"session_id":"lead1","transcript_path":"'"$T/bare.jsonl"'"}' 2>&1)
NOTOOL_RC=$?
set -e
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$EMPTY_OUT" ]'
assert "no jq or python3 exits 0 silent" '[ "$NOTOOL_RC" -eq 0 ] && [ -z "$NOTOOL_OUT" ]'
if command -v jq >/dev/null 2>&1; then
  JQ_DIR="$TMP_H/nojq"
  mkdir -p "$JQ_DIR"
  for t in bash cat awk python3; do ln -s "$(command -v "$t")" "$JQ_DIR/$t"; done
  PY_OUT=$(python3 -c 'import json,sys; print(json.dumps({"session_id": "lead1", "transcript_path": sys.argv[1], "stop_hook_active": False}))' "$T/bare.jsonl" |
    PATH="$JQ_DIR" bash "$HOOK" 2>/dev/null || true)
  assert "python3 fallback blocks the same reply" '[ "$(decision "$PY_OUT")" = block ]'
  PY_OUT=$(python3 -c 'import json,sys; print(json.dumps({"session_id": "lead1", "last_assistant_message": "Klaar.", "transcript_path": sys.argv[1]}))' "$T/block.jsonl" |
    PATH="$JQ_DIR" bash "$HOOK" 2>/dev/null || true)
  assert "python3 fallback reads last_assistant_message" '[ "$(decision "$PY_OUT")" = block ]'
  PY_OUT=$(python3 -c 'import json,sys; print(json.dumps({"session_id": "lead1", "last_assistant_message": sys.argv[2].replace("\\n", "\n"), "transcript_path": sys.argv[1]}))' "$T/block.jsonl" "$OPEN" |
    PATH="$JQ_DIR" bash "$HOOK" 2>/dev/null || true)
  assert "open points without jq pass (no marker is ever written)" '[ -z "$PY_OUT" ]'
fi
rm -rf "$TMP_H"

echo "=== lead-reply-check: header ==="
# section: lead-reply-check-header
HEAD_TXT="$(sed -n '2,25p' "$AIKIT/workflow/bin/hooks/lead-reply-check.sh")"
for c in "empty payload" "no session_id" "no jq or python3" "without jq" "no number"; do
  assert "header lists the pass case: $c" '[[ "$HEAD_TXT" == *"$c"* ]]'
done

assert "role and transcript come from the shared lib, no own copy" \
  '! grep -qF "index(\$0, \"role: \")" "$AIKIT/workflow/bin/hooks/lead-reply-check.sh" && ! grep -q "def prompt" "$AIKIT/workflow/bin/hooks/lead-reply-check.sh" && grep -q "hook-common.sh" "$AIKIT/workflow/bin/hooks/lead-reply-check.sh"'

echo "=== lead-reply-check: plugin delivery ==="
# section: lead-reply-check-plugin
HOOKS_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "hooks.json registers lead-reply-check on Stop" \
  'python3 -c "
import json
d = json.load(open(\"$HOOKS_JSON\"))
cmds = [h[\"command\"] for b in d[\"hooks\"][\"Stop\"] for h in b[\"hooks\"]]
assert \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/lead-reply-check.sh\" in cmds, cmds
"'

print_summary_and_exit
