#!/usr/bin/env bash
# Claude Code Stop hook: a lead reply that does not open with the ```yaml
# status block goes back to the model once, with the reason.
#
# lead-nudge.sh asks for the block on every prompt; prose alone got skipped
# on short and terse replies. The reply is the payload's last_assistant_message;
# absent or empty, the last assistant message in the transcript (one JSONL
# line per content block, grouped by message.id), its first text block. It
# must start with a ```yaml fence that holds `Doing:`.
# Passes without checking on: an empty payload, no jq or python3,
# stop_hook_active (the second try after a block, so no loop), no session_id,
# no role=lead claim, no reply text (tool calls only), no transcript, a user
# prompt after the last reply (transcript not flushed yet). Always exit 0.
# A block that passes is checked once more: a Needs-you count above 0 in
# last_assistant_message (never the transcript) needs the per-session marker
# question-gate.sh writes on AskUserQuestion, or the reply is blocked. That
# check is skipped without jq (python3 only), on a reply read from the
# transcript, and on a Needs-you line with no number.
# Every status block seen is kept in the session's recovery record
# (record_status in bin/lib/hook-common.sh), the second try after a block included.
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

again="$(read_field '.stop_hook_active')"
session="$(read_field '.session_id')"
[ -n "$session" ] || exit 0
# Parameter expansion, not dirname: the hook needs only the shell, cat, awk and jq or python3.
case "$0" in */*) here="${0%/*}" ;; *) here=. ;; esac
# shellcheck source=../lib/hook-common.sh
. "$here/../lib/hook-common.sh" 2>/dev/null || exit 0
# The turn is over: an agent call still without a launch result was refused or stopped.
command rm -f "${HOME}/.config/ai-kit/sessions/${session//[^A-Za-z0-9_-]/_}/agents"/pending.* 2>/dev/null
[ "$(claim_role "$session")" = lead ] || exit 0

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
  reply="$(last_reply "$transcript" "$tool")"
fi
[ -n "$reply" ] || exit 0
if has_status_block "$reply"; then
  record_status "$session" "$reply"
elif [ "$again" != true ]; then
  printf '%s\n' '{"decision":"block","reason":"Lead reply must open with the ```yaml status block (Doing / Where / Needs-you / Advice)"}'
  exit 0
fi
[ "$again" = true ] && exit 0
# question-gate.sh writes the marker only with jq; without it every open point would block.
[ "$tool" = jq ] || exit 0
count="$(needs_you_count "$msg")"
[ "${count:-0}" -gt 0 ] 2>/dev/null || exit 0
[ -e "${HOME}/.config/ai-kit/questions/${session//[^A-Za-z0-9_-]/_}" ] && exit 0
printf '%s\n' '{"decision":"block","reason":"Needs-you is above 0 but no question was asked this turn: ask each open point through AskUserQuestion in this same turn, recommended option first"}'
exit 0
