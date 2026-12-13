#!/usr/bin/env bash
# Claude Code UserPromptSubmit hook: remind a lead session of the reply contract,
# and a session without a role to register one while peers are live.
# Always exits 0. Silent without jq or python3, on purpose.

set -uo pipefail

payload="$(cat 2>/dev/null || true)"

# /reload-plugins runs this hook from the new version but leaves plugin-current on the old one.
{
  own="$(cd "${0%/*}/../.." && pwd -P)"
  cur="$(readlink "${HOME}/.config/ai-kit/plugin-current")"
  new="${own##*/}" old="${cur##*/}" semver='^[0-9]+\.[0-9]+\.[0-9]+$'
  if [[ $new =~ $semver && $old =~ $semver && $new != "$old" ]] &&
    [ "$(printf '%s\n' "$old" "$new" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" = "$new" ]; then
    # shellcheck source=../lib/ai-kit-root.sh
    . "${0%/*}/../lib/ai-kit-root.sh" && sync_plugin_current_link "$own"
  fi
} 2>/dev/null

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

session="$(read_field '.session_id')"
[ -n "$session" ] || session="${AI_KIT_SESSION_ID:-}"
[ -z "$session" ] && exit 0
# question-gate.sh marks a turn that asked an interactive question; a new prompt starts a new turn.
command rm -f "${HOME}/.config/ai-kit/questions/${session//[^A-Za-z0-9_-]/_}" 2>/dev/null
[ -f "${HOME}/.config/ai-kit/claims/${session//[^A-Za-z0-9_-]/_}.md" ] || exit 0
hook_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../lib/hook-common.sh
. "$hook_dir/../lib/hook-common.sh" 2>/dev/null || exit 0
role="$(claim_role "$session")"

prompt="$(read_field '.prompt')"
[ -z "$prompt" ] && exit 0
# A `!` shell escape gets no reply; every other prompt does, skills and peer messages included.
case "$prompt" in
  !*) exit 0 ;;
esac

if [ "$role" != "lead" ]; then
  [ -z "$role" ] || exit 0
  # SessionStart asks for a role once; a session that skipped it never got this nudge.
  claim_sh=""
  for cand in "$hook_dir/../bin/ai-kit-claim.sh" "$hook_dir/../ai-kit-claim.sh"; do
    [ -x "$cand" ] && { claim_sh="$(cd "$(dirname "$cand")" && pwd)/ai-kit-claim.sh"; break; }
  done
  [ -n "$claim_sh" ] || exit 0
  grep -q '^| .* ago |$' < <("$claim_sh" --session "$session" show 2>/dev/null) || exit 0
  echo "No role in your ai-kit claim while peer sessions are live: run \`$claim_sh set role=<lead|build|design|e2e|review> owns=…\` now. If the user named this session lead, that is role=lead."
  exit 0
fi

echo 'Lead reply: open with the status block in a ```yaml fence, keys Doing / Where / Needs-you (count) / Advice. Invoke the phase skill, do not only name it. Three checkpoints: brief out carries "Decisions in force" and "Earlier research" (brief-gate.sh); report in needs its section (report-gate.sh), and you open the evidence of each dropped candidate yourself; reply to the owner asks every open point through AskUserQuestion this turn, recommended option first, the recommendation also in Advice (lead-reply-check.sh). Ask only for a choice that is the owner'"'"'s; act on the rest of the asked task. The block opens every reply, one-word replies ("ok", "bedankt") included; terse or caveman voice does not drop it.'
exit 0
