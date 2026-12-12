#!/usr/bin/env bash
# Shared by the hooks in bin/hooks/ and by bin/ai-kit-nested-config.sh.

# claim_role <session_id>: the role in that session's claim (bin/ai-kit-claim.sh); empty without one.
claim_role() {
  awk '
    NR==1 && /^---$/ { fm=1; next }
    fm && /^---$/ { exit }
    fm && index($0, "role: ") == 1 { print substr($0, 7); exit }
  ' "${HOME}/.config/ai-kit/claims/${1//[^A-Za-z0-9_-]/_}.md" 2>/dev/null
}

# last_reply <transcript> <jq|python3>: the first text block of the last assistant
# message in a host JSONL transcript; empty when it has none or a user prompt
# follows it (transcript not flushed yet).
last_reply() {
  if [ "$2" = jq ]; then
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
    ' "$1" 2>/dev/null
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
    print(text)' "$1" 2>/dev/null
  fi
}

# find(1) arguments that skip dependency, build, worktree and fixture dirs: find . -mindepth 1 "${nested_prune[@]}" -o ...
# shortcut: any dir named fixtures is skipped as test data; narrow to -path '*/tests/*fixtures' if a real package uses that name.
# shellcheck disable=SC2034
nested_prune=(
  \( -path ./.claude -o -path ./.ai-kit-setup -o -path '*/.agents/worktrees' -o -path '*/.claude/worktrees'
     -o -name node_modules -o -name vendor -o -name .git -o -name dist -o -name build -o -name fixtures \) -prune
)
