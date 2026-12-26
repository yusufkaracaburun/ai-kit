#!/usr/bin/env bash
# Claude Code SessionStart + SessionEnd hook: kill what a dead session left
# running.
#
# Depends on AI_KIT_SESSION_ID, which peer-sessions-check.sh exports through
# CLAUDE_ENV_FILE, so everything a session starts carries its id in its env.
# A target has ppid 1, this user's uid, and AI_KIT_SESSION_ID in its env
# (read with `ps -E`) naming either the ending session (SessionEnd) or a
# session with no live entry in any registry (~/.claude/sessions,
# $CLAUDE_CONFIG_DIR/sessions, ~/.claude-*/sessions; both events). Any
# registry unreadable, or none present: only the ending session. No readable env: never a target.
# Never a target either: a process whose executable lies in an app bundle under
# /Applications or ~/Applications, such as Docker Desktop and its helpers, since an
# app started from a session carries its id too. An app in another folder is not covered.
# Accepted side effect: a script run by a runtime inside such a bundle, for example
# Xcode's python3, is spared too.
# TERM, then KILL whatever is alive ~2s later; each kill is logged to
# ${XDG_STATE_HOME:-~/.local/state}/ai-kit/session-reap.log.
#
# Runs on SessionStart source=startup and on SessionEnd unless reason is
# clear/resume. On an end by the user (reason clear, resume, logout or
# prompt_input_exit) it also marks the session's recovery record as ended, see
# bin/ai-kit-claim.sh. Silent, always exit 0. Ships in workflow/hooks/hooks.json.

set -uo pipefail

payload="$(cat 2>/dev/null || true)"
[ -z "$payload" ] && exit 0

read_field() {
  if command -v jq >/dev/null 2>&1; then
    jq -r "$1 // empty" <<<"$payload" 2>/dev/null
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import sys, json
try:
    d = json.loads(sys.stdin.read())
except Exception:
    sys.exit(0)
v = d.get(sys.argv[1].lstrip(".")) if isinstance(d, dict) else None
print(v if isinstance(v, str) else "")' "$1" <<<"$payload" 2>/dev/null
  fi
}

# Same reader as bin/ai-kit-claim.sh: flat single-line JSON from Claude Code.
registry_get() {
  sed -n 's/.*"'"$1"'":"\{0,1\}\([^",}]*\)"\{0,1\}.*/\1/p' "$2" 2>/dev/null | head -1
}

# Zombies count as gone: their parent reaps them, there is nothing to kill.
alive() {
  [ $# -gt 0 ] || return 0
  ps -o pid=,stat= -p "$(IFS=,; echo "$*")" 2>/dev/null | awk '$2 !~ /^Z/ {print $1}'
}

# reap <pid>...: KILL what is still alive ~2s after its TERM.
reap() {
  local left i
  [ $# -gt 0 ] || return 0
  for i in 1 2 3 4 5 6 7 8 9 10; do
    left="$(alive "$@")"
    [ -n "$left" ] || return 0
    sleep 0.2
  done
  # shellcheck disable=SC2086
  kill -KILL $left 2>/dev/null
}

# in_app <path>: an executable in an app bundle under /Applications or ~/Applications.
in_app() {
  case "$1" in
    /Applications/*.app/*|"$HOME"/Applications/*.app/*|"$home_p"/Applications/*.app/*) return 0 ;;
  esac
  return 1
}

# pick <pid> <lines "pid text">: REPLY = that pid's text, or empty.
pick() {
  REPLY=""
  case $'\n'"$2" in *$'\n'"$1 "*) ;; *) return ;; esac
  REPLY=$'\n'"$2"
  REPLY="${REPLY#*$'\n'"$1 "}"
  REPLY="${REPLY%%$'\n'*}"
}

# sweep <event> <ending sid or empty>
sweep() {
  local event="$1" ending="$2" reg f pid live="" scan=0 log targets sid pids=() home_p list names files name
  # Same registry set as bin/ai-kit-claim.sh registry_dirs.
  # shortcut: a config dir outside ~/.claude, ~/.claude-* and our own
  # CLAUDE_CONFIG_DIR is not seen; list it here once such a setup exists.
  for reg in "$HOME/.claude/sessions" ${CLAUDE_CONFIG_DIR:+"$CLAUDE_CONFIG_DIR/sessions"} "$HOME"/.claude-*/sessions; do
    [ -d "$reg" ] || continue
    # One unreadable registry hides live sessions: reap only the ending one.
    if ! [ -r "$reg" ] || ! [ -x "$reg" ]; then
      scan=0 live=""
      break
    fi
    [ "$scan" = 1 ] || live=" $(read_field '.session_id') "
    scan=1
    for f in "$reg"/*.json; do
      [ -f "$f" ] || continue
      pid="$(registry_get pid "$f")"
      { [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; } && live+="$(registry_get sessionId "$f") "
    done
  done
  [ "$scan" = 1 ] || [ -n "$ending" ] || return 0

  # question-gate.sh markers, one file per session id.
  for f in "$HOME/.config/ai-kit/questions"/*; do
    [ -f "$f" ] || continue
    sid="${f##*/}"
    if [ "$sid" = "$ending" ]; then
      command rm -f "$f"
    elif [ "$scan" = 1 ]; then
      case "$live" in *" $sid "*) ;; *) command rm -f "$f" ;; esac
    fi
  done

  # ps -E appends the env after the args; the last marker on the line wins.
  targets="$(ps -A -Eww -o pid=,ppid=,uid=,command= 2>/dev/null |
    awk -v uid="$(id -u)" -v ending="$ending" -v live="$live" -v scan="$scan" '
      $2 == 1 && $3 == uid {
        sid = ""; rest = $0
        while (match(rest, /AI_KIT_SESSION_ID=[A-Za-z0-9_-]+/)) {
          sid = substr(rest, RSTART + 18, RLENGTH - 18); rest = substr(rest, RSTART + RLENGTH)
        }
        if (sid != "" && (sid == ending || (scan && index(live, " " sid " ") == 0))) print $1, sid
      }')"
  [ -n "$targets" ] || return 0

  log="${XDG_STATE_HOME:-$HOME/.local/state}/ai-kit/session-reap.log"
  mkdir -p "$(dirname "$log")" 2>/dev/null
  home_p="$(cd -P "$HOME" 2>/dev/null && pwd)"
  list="$(cut -d' ' -f1 <<<"$targets" | paste -sd, -)"
  # comm, not command: the command line carries the env, secrets included.
  names="$(ps -o pid=,comm= -p "$list" 2>/dev/null | sed 's/^ *//')"
  # lsof names the file that runs; comm is only the name the process gave itself, so it
  # counts for a pid lsof does not answer. One call for all: SessionEnd allows 1.5 seconds.
  files="$(PATH="$PATH:/usr/sbin" lsof -a -p "$list" -d txt -Fpn 2>/dev/null |
    awk '/^p/ { p = substr($0, 2) } /^n/ && !seen[p]++ { print p, substr($0, 2) }')"
  while read -r pid sid; do
    pick "$pid" "$names"; name="$REPLY"
    pick "$pid" "$files"
    in_app "${REPLY:-$name}" && continue
    kill -TERM "$pid" 2>/dev/null || continue
    pids+=("$pid")
    printf '%s %s %s %s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$event" "$pid" "$sid" "$name" >> "$log" 2>/dev/null
  done <<<"$targets"
  reap ${pids[@]+"${pids[@]}"}
}

# The user ended it, so `ai-kit-claim.sh prune` keeps no recovery record. /clear and
# /resume go on under another session id. Reason "other" also covers a kill: no marker.
mark_ended() {
  local sid
  sid="$(read_field '.session_id')"
  sid="${sid//[^A-Za-z0-9_-]/_}"
  [ -n "$sid" ] && [ -f "$HOME/.config/ai-kit/claims/$sid.md" ] || return 0
  (umask 077 && mkdir -p "$HOME/.config/ai-kit/sessions/$sid" && : > "$HOME/.config/ai-kit/sessions/$sid/ended") 2>/dev/null
}

case "$(read_field '.hook_event_name')" in
  SessionStart) [ "$(read_field '.source')" = startup ] && sweep SessionStart "" ;;
  SessionEnd)
    reason="$(read_field '.reason')"
    case "$reason" in clear|resume|logout|prompt_input_exit) mark_ended ;; esac
    case "$reason" in
      clear|resume) ;;
      *) sweep SessionEnd "$(read_field '.session_id')" ;;
    esac ;;
esac
exit 0
