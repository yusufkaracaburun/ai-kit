#!/usr/bin/env bash
# Run a heavy command (a full test suite, a production build or a dependency
# install) under the machine's heavy-run budget: loadmaster's weighted queue
# when it is installed (last paragraph), otherwise the one-slot lock below,
# so two agents never run one at the same time.
#
#   ai-kit-heavy-run.sh <cmd> [args...]
#
# The lock is the directory ~/.config/ai-kit/heavy-run.lock (mkdir is atomic),
# with a holder file: PID, repo, command. Held: poll every 2 s for up to
# AI_KIT_HEAVY_WAIT seconds (default 600, 0 = refuse at once), then exit 75
# naming the holder. Waiting holds no lock, so killing a waiter is safe. A
# dead PID counts as free, so a wrapper killed with SIGKILL (no trap runs) is
# taken over by the next run. A missing holder counts as held for a minute,
# then as free. A heavy run started without this wrapper (a process whose
# args match AI_KIT_HEAVY_PS_RE, default HEAVY_PS_RE from
# lib/heavy-run-match.sh; outside this wrapper's own process tree) counts as
# held too. Exits with the command's exit code. heavy-run-gate.sh points here.
# On both paths the command starts under nice -n 10.
#
# With loadmaster on PATH (https://github.com/ktanaka101/loadmaster) the lock
# is not used: the run joins loadmaster's machine-wide queue as the task
# heavy_task names in lib/heavy-run/.loadmaster.toml, and starts when its
# weight fits the machine's capacity and no running task holds a resource it
# needs (the test database), so runs that fit together run side by side.
# AI_KIT_HEAVY_WAIT is then the longest wait in line (default 540, under
# the 600 s a Bash call may take); exit 75 keeps the place for 120 s, and
# the same command run again from the same directory resumes it. A heavy run
# started outside the wrapper is not counted there; loadmaster starts jobs
# with fewer cores while CPU is busy outside its queue. It keeps the caller's
# directory and command line in its history file, so no secrets in argv.
set -uo pipefail

[ $# -gt 0 ] || { echo "usage: ai-kit-heavy-run.sh <cmd> [args...]" >&2; exit 2; }

lock="$HOME/.config/ai-kit/heavy-run.lock"
mkdir -p "${lock%/*}"
top="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
# shellcheck source=lib/heavy-run-match.sh
. "$(dirname "$0")/lib/heavy-run-match.sh"

loadmaster="${AI_KIT_HEAVY_LOADMASTER-$(command -v loadmaster 2>/dev/null)}"
if [ -n "$loadmaster" ]; then
  export LOADMASTER_MAX_WAIT="${AI_KIT_HEAVY_WAIT:-540}"
  from="$PWD"
  cd "$(dirname "$0")/lib/heavy-run" || exit 125
  exec "$loadmaster" run "$(heavy_task "$*")" -- "$from" nice -n 10 "$@"
fi

heavy_re="${AI_KIT_HEAVY_PS_RE:-$HEAVY_PS_RE}"
busy() { echo "heavy-run: $1; not started, retry when it is done." >&2; exit 75; }
take() {
  mkdir "$lock" 2>/dev/null &&
    printf '%s\n%s\n%s\n' "$$" "${top##*/}" "$*" >"$lock/holder"
}

foreign() {
  ps -Ao pid=,ppid=,args= 2>/dev/null | ME=$$ RE="$heavy_re" FREE="$HEAVY_PS_FREE_RE" awk '
    { up[$1] = $2; p = $1; $1 = $2 = ""; args[p] = substr($0, 3) }
    END {
      for (p = ENVIRON["ME"]; p > 1; p = up[p]) mine[p] = 1
      for (p in args) {
        for (q = p; q > 1 && q != ENVIRON["ME"]; q = up[q]) ;
        if (p in mine || q == ENVIRON["ME"] || args[p] !~ ENVIRON["RE"] || args[p] ~ ENVIRON["FREE"]) continue
        printf "%s%s (pid %s)", (n++ ? ", " : ""), args[p], p
      }
    }'
}

clear_of_foreign() {
  hits="$(foreign)"
  [ -z "$hits" ] && return
  command rm -rf "$lock"
  why="heavy run outside the lock: $hits"; return 1
}

acquire() {
  if take "$@"; then clear_of_foreign; return; fi
  pid='' repo='' held=''
  { read -r pid; read -r repo; read -r held; } 2>/dev/null <"$lock/holder"
  if [ -n "$pid" ]; then
    kill -0 "$pid" 2>/dev/null && { why="lock held by ${repo:-?} running '${held:-?}' (pid $pid)"; return 1; }
  elif [ -n "$(find "$lock" -maxdepth 0 -mmin -1 2>/dev/null)" ]; then
    why="another run is taking the lock right now"; return 1
  fi
  # The rename lets only one of several runs clear the same stale lock.
  # shortcut: a clearer that renames after another clearer already re-took the lock moves a live lock; upgrade to a holder re-check after the rename if that is ever seen.
  command mv "$lock" "$lock.stale.$$" 2>/dev/null || { why="another run is clearing a stale lock"; return 1; }
  command rm -rf "$lock.stale.$$"
  take "$@" || { why="another run took the lock just now"; return 1; }
  clear_of_foreign
}

limit="${AI_KIT_HEAVY_WAIT:-600}"
until acquire "$@"; do
  [ "$SECONDS" -lt "$limit" ] || busy "$why"
  [ -n "${told:-}" ] || { echo "heavy-run: $why; waiting up to ${limit}s." >&2; told=1; }
  sleep 2
done

trap 'command rm -rf "$lock"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

nice -n 10 "$@"
exit $?
