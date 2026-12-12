#!/usr/bin/env bash
# Claude Code Stop hook: a lead reply that does not open with the ```yaml
# status block goes back to the model once, with the reason.
#
# lead-nudge.sh asks for the block on every prompt; prose alone got skipped
# on short and terse replies. The reply is the payload's last_assistant_message;
# absent or empty, the last assistant message in the transcript (one JSONL
# line per content block, grouped by message.id), its first text block. It
# must start with a ```yaml fence that holds `Doing:`.
# Passes on: stop_hook_active (one retry, no loop), no role=lead claim, no
# reply text (tool calls only), no transcript, a user prompt after the last
# reply (transcript not flushed yet), no jq or python3. Always exit 0.
# A block that passes is checked once more: a Needs-you count above 0 in
# last_assistant_message (never the transcript) needs the per-session marker
# question-gate.sh writes on AskUserQuestion, or the reply is blocked.
# Ships in workflow/hooks/hooks.json.

set -uo pipefail

payload="$(cat 2>/dev/null || true)"
[ -z "$payload" ] && exit 0

if command -v jq >/dev/null 2>&1; then
  tool=jq
elif command -v python3 >/dev/null 2>&1; then
  tool=python3
else
  exit 0
fi

read_field() {
  if [ "$tool" = jq ]; then
    jq -r "$1 // empty" <<<"$payload" 2>/dev/null
  else
    python3 -c 'import sys, json
try:
    d = json.loads(sys.stdin.read())
except Exception:
    sys.exit(0)
v = d.get(sys.argv[1].lstrip(".")) if isinstance(d, dict) else None
print(str(v).lower() if isinstance(v, bool) else v if isinstance(v, str) else "")' "$1" <<<"$payload" 2>/dev/null
  fi
}

[ "$(read_field '.stop_hook_active')" = true ] && exit 0
session="$(read_field '.session_id')"
[ -n "$session" ] || exit 0
claim="${HOME}/.config/ai-kit/claims/${session//[^A-Za-z0-9_-]/_}.md"
[ -f "$claim" ] || exit 0
role="$(awk '
  NR==1 && /^---$/ { fm=1; next }
  fm && /^---$/ { exit }
  fm && index($0, "role: ") == 1 { print substr($0, 7); exit }
' "$claim" 2>/dev/null)"
[ "$role" = lead ] || exit 0

# First text block of the last assistant message; empty when it has none or a
# user prompt follows it (transcript not flushed yet).
last_reply_from_transcript() {
  if [ "$tool" = jq ]; then
    jq -nr '
      def prompt: .type == "user" and (.isMeta | not) and
        ((.message.content | type) == "string" or ([.message.content[]? | select(.type == "text")] | length > 0));
      reduce (inputs | objects) as $l ({id: null, text: null, after: false};
        if $l.type == "assistant" then
          (if $l.message.id != .id then {id: $l.message.id, text: null, after: false} else . end)
          | if .text == null then .text = ([$l.message.content[]? | select(.type == "text") | .text] | first) else . end
        elif ($l | prompt) then .after = true
        else . end)
      | select(.text != null and (.after | not)) | .text
    ' "$transcript" 2>/dev/null
  else
    python3 -c 'import json, sys
cur, text, after = None, None, False
for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
    try:
        l = json.loads(line)
    except Exception:
        continue
    if not isinstance(l, dict):
        continue
    msg = l.get("message") if isinstance(l.get("message"), dict) else {}
    content = msg.get("content")
    blocks = content if isinstance(content, list) else []
    if l.get("type") == "assistant":
        if msg.get("id") != cur:
            cur, text, after = msg.get("id"), None, False
        if text is None:
            text = next((b.get("text") for b in blocks if isinstance(b, dict) and b.get("type") == "text"), None)
    elif l.get("type") == "user" and not l.get("isMeta") and (
            isinstance(content, str) or any(isinstance(b, dict) and b.get("type") == "text" for b in blocks)):
        after = True
if text is not None and not after:
    print(text)' "$transcript" 2>/dev/null
  fi
}

# Exit 0 when the text opens with a ```yaml fence that holds a Doing: line.
has_status_block() {
  printf '%s\n' "$1" | awk '
    BEGIN { rc = 1 }
    !open { if ($0 ~ /^[[:space:]]*$/) next; if ($0 !~ /^[[:space:]]*```yaml/) exit; open = 1; next }
    /^[[:space:]]*```/ { exit }
    /^[[:space:]]*Doing:/ { rc = 0; exit }
    END { exit rc }'
}

# Count on the status block's Needs-you line; empty when the line has no number.
needs_you_count() {
  printf '%s\n' "$1" | awk '
    !open { if ($0 ~ /^[[:space:]]*```yaml/) open = 1; next }
    /^[[:space:]]*```/ { exit }
    /^[[:space:]]*Needs-you/ { sub(/^[[:space:]]*Needs-you[ (:]*/, ""); if (match($0, /^[0-9]+/)) print substr($0, 1, RLENGTH); exit }'
}

msg="$(read_field '.last_assistant_message')"
reply="$msg"
if [ -z "$reply" ]; then
  transcript="$(read_field '.transcript_path')"
  [ -f "$transcript" ] || exit 0
  reply="$(last_reply_from_transcript)"
fi
[ -n "$reply" ] || exit 0
if ! has_status_block "$reply"; then
  printf '%s\n' '{"decision":"block","reason":"Lead reply must open with the ```yaml status block (Doing / Where / Needs-you / Advice)"}'
  exit 0
fi
# question-gate.sh writes the marker only with jq; without it every open point would block.
[ "$tool" = jq ] || exit 0
count="$(needs_you_count "$msg")"
[ "${count:-0}" -gt 0 ] 2>/dev/null || exit 0
[ -e "${HOME}/.config/ai-kit/questions/${session//[^A-Za-z0-9_-]/_}" ] && exit 0
printf '%s\n' '{"decision":"block","reason":"Needs-you is above 0 but no question was asked this turn: ask each open point through AskUserQuestion in this same turn, recommended option first"}'
exit 0
