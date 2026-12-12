#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/peer-sessions-check.sh"
CLAIM="$AIKIT/bin/ai-kit-claim.sh"

# Throwaway HOME: fake session registry and claims dir, no real peers leak in.
TMP_H=$(mktemp -d)
export HOME="$TMP_H"
unset CLAUDE_CONFIG_DIR AI_KIT_SESSION_ID CLAUDE_ENV_FILE
export CLAUDE_CODE_ENTRYPOINT=cli
REG="$TMP_H/.claude/sessions"
CLAIMS="$TMP_H/.config/ai-kit/claims"
mkdir -p "$REG"

REPO_A="$TMP_H/demo-app"
REPO_B="$TMP_H/demo-api"
REPO_C="$TMP_H/demo-web"
for r in "$REPO_A" "$REPO_B" "$REPO_C"; do mkdir -p "$r"; git -C "$r" init -q -b main; echo '{}' > "$r/.ai-kit-setup"; done

PIDS=()
registry() {
  # registry <session_id> <name> <cwd>: a live session backed by its own sleeper
  sleep 300 &
  LAST_PID=$!
  PIDS+=("$!")
  printf '{"pid":%s,"sessionId":"%s","cwd":"%s","name":"%s","status":"idle","updatedAt":%s000}\n' \
    "$!" "$1" "$3" "$2" "$(date +%s)" > "$REG/$!.json"
}
cleanup() { kill "${PIDS[@]}" 2>/dev/null || true; wait 2>/dev/null; rm -rf "$TMP_H"; }
trap cleanup EXIT

start() {
  # start <session_id> <cwd> -> additionalContext
  bash "$HOOK" <<<'{"session_id":"'"$1"'","cwd":"'"$2"'","hook_event_name":"SessionStart","source":"startup"}' |
    python3 -c 'import json,sys
raw = sys.stdin.read().strip()
if raw:
    print(json.loads(raw)["hookSpecificOutput"]["additionalContext"])' 2>/dev/null || true
}
field() { sed -n "s/^$2: //p" "$CLAIMS/$1.md" 2>/dev/null | head -1; }

registry h1 head-app "$REPO_A"
H1_PID=$LAST_PID
registry a1 api-app "$REPO_B"
registry w1 web-app "$REPO_C"
W1_PID=$LAST_PID
for s in h1:"$REPO_A" a1:"$REPO_B" w1:"$REPO_C"; do start "${s%%:*}" "${s#*:}" >/dev/null; done

echo "=== claim-link: link records the head lead on every claim ==="
# section: claim-link-link
"$CLAIM" --session h1 link a1 w1 >/dev/null
assert "head lead's claim lists the linked sessions" '[ "$(field h1 linked)" = "[a1,w1]" ]'
assert "each linked claim names the head lead's session" '[ "$(field a1 head_lead)" = h1 ] && [ "$(field w1 head_lead)" = h1 ]'
assert "each linked claim names the head lead readably" '[ "$(field a1 head_lead_name)" = head-app ] && [ "$(field w1 head_lead_name)" = head-app ]'
assert "linking keeps the linked session's role" '[ "$(field a1 role)" = lead ]'
"$CLAIM" --session h1 link a1 >/dev/null
assert "linking a session twice lists it once" '[ "$(field h1 linked)" = "[a1,w1]" ]'

echo "=== claim-link: link refuses a session without a live claim ==="
# section: claim-link-refuse
ERR=$("$CLAIM" --session h1 link a1 ghost 2>&1 >/dev/null) && RC=0 || RC=$?
assert "unknown session -> non-zero exit" '[ "$RC" -ne 0 ]'
assert "unknown session -> message names it" 'grep -q "ghost" <<<"$ERR" && grep -q "no live claim" <<<"$ERR"'
printf -- '---\nrepo: x\n---\n' > "$CLAIMS/dead1.md"
"$CLAIM" --session h1 link dead1 >/dev/null 2>&1 && RC=0 || RC=$?
assert "claim of a session not in the registry -> refused" '[ "$RC" -ne 0 ]'
assert "a refused link changes nothing" '[ "$(field h1 linked)" = "[a1,w1]" ] && [ -z "$(field dead1 head_lead)" ]'
"$CLAIM" --session a1 set head_lead=x >/dev/null 2>&1 && RC=0 || RC=$?
assert "set refuses a link key and changes nothing" '[ "$RC" -ne 0 ] && [ "$(field a1 head_lead)" = h1 ]'

echo "=== claim-link: show and the session-start context ==="
# section: claim-link-context
SHOW=$("$CLAIM" --session a1 show)
assert "linked session's show names its head lead" 'grep -qF "head lead is head-app (session h1)" <<<"$SHOW"'
OUTH=$(start h1 "$REPO_A")
OUTA=$(start a1 "$REPO_B")
assert "linked session's context names the head lead on the line after the role line" 'sed -n 2p <<<"$OUTA" | grep -qF "head lead is head-app (session h1)" && sed -n 2p <<<"$OUTA" | grep -qF "Lead: head-app"'
assert "head lead's context lists its linked sessions after the role line" 'sed -n 2p <<<"$OUTH" | grep -qF "api-app (session a1)" && sed -n 2p <<<"$OUTH" | grep -qF "web-app (session w1)"'
assert "link lines are not repeated inside the peers table" '[ "$(grep -c "ai-kit link:" <<<"$OUTA")" -eq 1 ]'

echo "=== claim-link: unlink ==="
# section: claim-link-unlink
"$CLAIM" --session h1 unlink w1 >/dev/null
assert "unlink removes the session from the head lead's list" '[ "$(field h1 linked)" = "[a1]" ]'
assert "unlink removes the head lead from the session's claim" '[ -z "$(field w1 head_lead)" ] && [ -z "$(field w1 head_lead_name)" ]'
OUTW=$(start w1 "$REPO_C")
assert "unlinked session's context names no head lead" '! grep -q "ai-kit link:" <<<"$OUTW"'
"$CLAIM" --session h1 link w1 >/dev/null
"$CLAIM" --session w1 unlink >/dev/null
assert "unlink without ids removes the caller's own link" '[ -z "$(field w1 head_lead)" ] && [ "$(field h1 linked)" = "[a1]" ]'
"$CLAIM" --session h1 unlink a1 >/dev/null
assert "unlinking the last session leaves no list" '! grep -q "^linked:" "$CLAIMS/h1.md"'

echo "=== claim-link: a session has one head lead ==="
# section: claim-link-relink
registry h2 second-head "$REPO_A"
start h2 "$REPO_A" >/dev/null
"$CLAIM" --session h1 link a1 w1 >/dev/null
"$CLAIM" --session h2 link a1 >/dev/null
assert "relinking under a second head lead drops it from the first's list" '[ "$(field h1 linked)" = "[w1]" ] && [ "$(field a1 head_lead)" = h2 ]'
SHOW=$("$CLAIM" --session h1 show)
assert "the first head lead's show no longer names the relinked session" '! grep "ai-kit link:" <<<"$SHOW" | grep -q "api-app"'
"$CLAIM" --session h2 unlink a1 >/dev/null
"$CLAIM" --session h1 unlink w1 >/dev/null
"$CLAIM" --session h2 release
"$CLAIM" --session h1 link a1 >/dev/null
"$CLAIM" --session h1 release
SHOW=$("$CLAIM" --session a1 show)
assert "show before prune names no released head lead" '! grep -q "ai-kit link:" <<<"$SHOW"'
start h1 "$REPO_A" >/dev/null
"$CLAIM" --session a1 unlink >/dev/null

echo "=== claim-link: a released or dead claim is no longer linked ==="
# section: claim-link-release
"$CLAIM" --session h1 link a1 w1 >/dev/null
"$CLAIM" --session w1 release
SHOW=$("$CLAIM" --session h1 show)
assert "show before prune does not name a released linked session" '! grep "ai-kit link:" <<<"$SHOW" | grep -q "web-app"'
assert "release by a linked session drops it from the head lead's list at once" '[ "$(field h1 linked)" = "[a1]" ]'
"$CLAIM" --session h1 prune
assert "released claim stays off the head lead's list after prune" '[ "$(field h1 linked)" = "[a1]" ]'
registry h3 third-head "$REPO_A"
start h3 "$REPO_A" >/dev/null
"$CLAIM" --session h3 link a1 >/dev/null
"$CLAIM" --session h3 release
assert "release by a head lead clears head_lead on its linked claims at once" '[ -z "$(field a1 head_lead)" ] && [ -z "$(field a1 head_lead_name)" ]'
"$CLAIM" --session h1 link a1 >/dev/null
registry w1 web-app "$REPO_C"
W1_PID2=$LAST_PID
start w1 "$REPO_C" >/dev/null
"$CLAIM" --session h1 link w1 >/dev/null
kill "$W1_PID" "$W1_PID2" 2>/dev/null; wait "$W1_PID" "$W1_PID2" 2>/dev/null || true
SHOW=$("$CLAIM" --session h1 show)
assert "show does not list a dead session as linked" '! grep "ai-kit link:" <<<"$SHOW" | grep -q "web-app"'
"$CLAIM" --session h1 prune
assert "dead session drops from the head lead's list at prune" '[ "$(field h1 linked)" = "[a1]" ]'
kill "$H1_PID" 2>/dev/null; wait "$H1_PID" 2>/dev/null || true
SHOW=$("$CLAIM" --session a1 show)
assert "show names no head lead whose session is dead" '! grep -q "ai-kit link:" <<<"$SHOW"'
"$CLAIM" --session a1 prune
assert "dead head lead's name drops from the linked claim at prune" '[ -z "$(field a1 head_lead)" ] && [ -z "$(field a1 head_lead_name)" ]'

echo "=== claim-link: a claim value never becomes a path outside the claims dir ==="
# section: claim-link-paths
registry x1 path-app "$REPO_A"
start x1 "$REPO_A" >/dev/null
printf -- '---\nrepo: x\nlinked: [../evil]\n---\n' > "$CLAIMS/x1.md"
printf -- '---\nhead_lead: x1\nhead_lead_name: path-app\n---\n' > "$CLAIMS/../evil.md"
cp "$CLAIMS/../evil.md" "$TMP_H/evil.before"
"$CLAIM" --session x1 release
assert "release leaves a file outside the claims dir byte-identical" 'cmp -s "$CLAIMS/../evil.md" "$TMP_H/evil.before"'

print_summary_and_exit
