#!/usr/bin/env bash
# Claude Code PreToolUse hook on AskUserQuestion: denies the call when the
# first option of any question has neither "(Recommended" nor "(Aanbevolen" in
# its label, and names those questions' headers. On a pass it touches
# ~/.config/ai-kit/questions/<session_id> ("asked this turn"); lead-nudge.sh
# removes it on the next prompt and the lead Stop check reads it.
#
# Not marker-gated, not role-gated: the rule holds in every session. Always
# exits 0; fails open (silent, no marker) without jq, on a payload that does
# not parse, without a session id, or when a first option has no string label.
# Wired in workflow/hooks/hooks.json.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0
session="$(jq -r '.session_id // empty | strings' <<<"$payload" 2>/dev/null)"
[ -n "$session" ] || exit 0

unmarked="$(jq -r '
  .tool_input.questions
  | if type != "array" or length == 0 then error("skip") else . end
  | map(if (.options[0].label | type) == "string" then . else error("skip") end)
  | map(select(.options[0].label | (contains("(Recommended") or contains("(Aanbevolen")) | not)
        | "\"" + (.header // .question // "?") + "\"")
  | join(", ")
' <<<"$payload" 2>/dev/null)" || exit 0

if [ -n "$unmarked" ]; then
  jq -n --arg r "question-gate: the first option of $unmarked has no recommended mark. Put the option you would pick first and suffix its label \"(Recommended)\", or \"(Aanbevolen)\" in a Dutch session." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
fi

marks="${HOME}/.config/ai-kit/questions"
mkdir -p "$marks" 2>/dev/null && : > "$marks/${session//[^A-Za-z0-9_-]/_}" 2>/dev/null
exit 0
