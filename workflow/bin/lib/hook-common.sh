#!/usr/bin/env bash
# Shared by the hooks in bin/hooks/, bin/ai-kit-nested-config.sh and bin/ai-kit-board-drift.sh.

# claim_role <session_id>: the role in that session's claim (bin/ai-kit-claim.sh); empty without one.
claim_role() {
  awk '
    NR==1 && /^---$/ { fm=1; next }
    fm && /^---$/ { exit }
    fm && index($0, "role: ") == 1 { print substr($0, 7); exit }
  ' "${HOME}/.config/ai-kit/claims/${1//[^A-Za-z0-9_-]/_}.md" 2>/dev/null
}

# record_dir <session_id>: the session's recovery record (layout: bin/ai-kit-claim.sh), made private when missing.
record_dir() {
  local d="${HOME}/.config/ai-kit/sessions/${1//[^A-Za-z0-9_-]/_}"
  (umask 077 && mkdir -p "$d/agents") 2>/dev/null && printf '%s\n' "$d"
}

# record_status <session_id> <reply>: keep the reply's leading status block, without its fence.
record_status() {
  local d text
  d="$(record_dir "$1")" || return 0
  text="$(awk '/^[[:space:]]*```/ { if (open) exit; open = 1; next } open' <<<"$2")"
  (umask 077 && printf '%s\n' "${text:0:2000}" > "$d/status.tmp" && command mv -f "$d/status.tmp" "$d/status")
} 2>/dev/null

# Agent files in <record>/agents/, one line each (time, type, description, start of the brief):
#   pending.<tool_use_id>  dispatched, no launch result yet
#   <agent_id>             running; the launch result ties the two ids together
#   done.<agent_id>        handed back; kept because the host can resume an agent
# agent_dispatched <PreToolUse payload>: a call on the spawn tool that the hook lets through.
agent_dispatched() {
  local d id f
  id="$(jq -r '.tool_use_id | strings' <<<"$1")"
  id="${id//[^A-Za-z0-9_-]/_}"
  [ -n "$id" ] && d="$(record_dir "$(jq -r '.session_id | strings' <<<"$1")")/agents" && cd "$d" || return 0
  (umask 077 && jq -r 'def cut($n): (strings // "")[0:$n] | gsub("\\s+"; " ");
    "\(now | todate) \(.tool_input.subagent_type // "general-purpose" | cut(60)) \"\(.tool_input.description | cut(100))\": \(.tool_input.prompt | cut(300))"
  ' <<<"$1" > "pending.$id")
  # Finished agents go first, then the oldest.
  # shellcheck disable=SC2010,SC2012 # our own file names; ls is the portable sort on time
  { ls -t | grep -v '^done\.'; ls -t | grep '^done\.'; } | tail -n +41 | while IFS= read -r f; do command rm -f "$f"; done
} 2>/dev/null

# agent_event <PostToolUse, SubagentStart or SubagentStop payload>: move an agent file to its next state.
agent_event() {
  local event sid use status id
  # Tabs would collapse on an empty field.
  IFS=$'\x1f' read -r event sid use status id < <(jq -r '[.hook_event_name, .session_id, .tool_use_id,
    (.tool_response | objects | .status) // "", .agent_id // (.tool_response | objects | .agentId) // ""]
    | map(strings // "") | join("\u001f")' <<<"$1")
  use="${use//[^A-Za-z0-9_-]/_}" id="${id//[^A-Za-z0-9_-]/_}"
  [ -n "$sid" ] && cd "${HOME}/.config/ai-kit/sessions/${sid//[^A-Za-z0-9_-]/_}/agents" || return 0
  case "$event" in
    PostToolUse)
      if [ "$status" = async_launched ] && [ -n "$id" ]; then command mv -f "pending.$use" "$id"
      else command rm -f "pending.$use"; fi ;;
    SubagentStart) [ ! -f "done.$id" ] || command mv -f "done.$id" "$id" ;;
    SubagentStop) [ -z "$id" ] || command mv -f "$id" "done.$id" ;;
  esac
} 2>/dev/null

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

# run_limited <seconds> <command>...: runs it in its own process group, killed as a whole at the
# limit (exit 124). perl, not timeout(1): macOS ships no coreutils.
run_limited() {
  # shellcheck disable=SC2016
  perl -e 'my $t = shift; my $p = fork // exit 1; if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
    $SIG{ALRM} = sub { kill "TERM", -$p; print "timed out after ${t}s\n"; exit 124 };
    alarm $t; waitpid $p, 0; exit $? >> 8' "$@"
}

# call_dir <command> <cwd>: the directory a Bash call works in: its leading literal cd, else cwd.
call_dir() {
  local to re="^[[:space:]]*cd[[:space:]]+(\"([^\"\$\`\\]+)\"|'([^']+)'|([^][:space:]\"'\$\`\;&|()<>*?[]+))[[:space:]]*(&&|;|"$'\n'")"
  if [[ $1 =~ $re ]]; then
    to="${BASH_REMATCH[2]}${BASH_REMATCH[3]}${BASH_REMATCH[4]}"
    [[ $to == \~/* ]] && to="$HOME${to#\~}"
    [[ $to == /* ]] || to="$2/$to"
    [ -d "$to" ] && { printf '%s\n' "$to"; return; }
  fi
  printf '%s\n' "$2"
}

# github_slug <dir>: owner/name in lower case of an origin on github.com; fails for any other host.
# shortcut: an SSH host alias (git@github-work:owner/name) counts as another host; resolve it with `ssh -G` if a repo needs it.
github_slug() {
  local url re='^([a-z+]+://)?([^/@]+@)?(www\.)?github\.com(:[0-9]+/|[:/])/*([a-z0-9._-]+/[a-z0-9._-]+)$'
  url="$(git -C "$1" remote get-url origin 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  url="${url%/}" url="${url%.git}"
  [[ $url =~ $re ]] && printf '%s\n' "${BASH_REMATCH[5]}"
}

# project_root <dir>: physical path of the main checkout, one for all its linked worktrees; <dir> outside a repo.
project_root() {
  local root
  root="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" && root="$(dirname "$root")" || root="$1"
  (cd -P "$root" 2>/dev/null && pwd) || printf '%s\n' "$root"
}

# drift_cache <project root> <owner/name>: where ai-kit-board-drift.sh keeps its last list; <path>.tried marks
# the last attempt. The root alone is not enough: bare repos in one folder share it.
drift_cache() { printf '%s/ai-kit/board-drift/%s\n' "${XDG_CACHE_HOME:-$HOME/.cache}" "$(printf %s "$1 $2" | cksum | cut -d' ' -f1)"; }
