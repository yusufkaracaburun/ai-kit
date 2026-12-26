#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"
# shellcheck source=../lib/ps-shim.sh
source "$AIKIT/tests/bin/lib/ps-shim.sh"

CLAIM="$AIKIT/bin/ai-kit-claim.sh"
HOOKS="$AIKIT/bin/hooks"

# Throwaway HOME: the session registry, the claims and the records are all faked there.
TMP_H=$(mktemp -d)
export HOME="$TMP_H" XDG_STATE_HOME="$TMP_H/state" XDG_CACHE_HOME="$TMP_H/cache"
unset CLAUDE_CONFIG_DIR AI_KIT_SESSION_ID CLAUDE_ENV_FILE
export CLAUDE_CODE_ENTRYPOINT=cli
REG="$TMP_H/.claude/sessions"
CLAIMS="$TMP_H/.config/ai-kit/claims"
RECORDS="$TMP_H/.config/ai-kit/sessions"
mkdir -p "$REG"
APP="$(mkdir -p "$TMP_H/demo-app" && cd -P "$TMP_H/demo-app" && pwd)"
OTHER="$(mkdir -p "$TMP_H/demo-api" && cd -P "$TMP_H/demo-api" && pwd)"
git -C "$APP" init -q -b main
git -C "$OTHER" init -q -b main
echo '{}' > "$APP/.ai-kit-setup"

# Only children still running: a pid already waited for may belong to someone else by now.
cleanup() { jobs -pr | xargs kill 2>/dev/null || true; wait 2>/dev/null || true; rm -rf "$TMP_H"; }
trap cleanup EXIT

# up <session> <name>: a live session with its own process; down <session>: kill it, as a crash does.
up() {
  sleep 600 &
  LAST_PID=$!
  echo "$LAST_PID" >> "$TMP_H/pids"
  printf '{"pid":%s,"sessionId":"%s","cwd":"%s","kind":"interactive","entrypoint":"cli","name":"%s","status":"idle","updatedAt":%s000}\n' \
    "$LAST_PID" "$1" "$APP" "$2" "$(date +%s)" > "$REG/$1.json"
}
down() {
  local pid
  pid="$(sed 's/.*"pid":\([0-9]*\).*/\1/' "$REG/$1.json")"
  grep -qx "$pid" < <(jobs -pr) && kill "$pid"
  wait "$pid" 2>/dev/null || true
  rm -f "$REG/$1.json"
}
# hook <script> <json>: the hook under macOS' own bash, as the plugin runs on a stock machine.
hook() { /bin/bash "$HOOKS/$1" <<<"$2"; }
# start <session> [cwd] [source] -> additionalContext
start() {
  hook peer-sessions-check.sh '{"session_id":"'"$1"'","cwd":"'"${2:-$APP}"'","transcript_path":"/t/'"$1"'.jsonl","hook_event_name":"SessionStart","source":"'"${3:-startup}"'"}' |
    jq -r '.hookSpecificOutput.additionalContext'
}
ps_shim "$TMP_H/shim" "$TMP_H/pids"
ends() { PATH="$TMP_H/shim:$PATH" hook session-reap.sh '{"session_id":"'"$1"'","hook_event_name":"SessionEnd","reason":"'"$2"'"}'; }
mode() { stat -f %Lp "$1" 2>/dev/null || stat -c %a "$1"; }

echo "=== crash-recovery: a killed session is listed in its own project ==="
# section: crash-recovery-list
up dead-1 checkout-work
start dead-1 >/dev/null
"$CLAIM" --session dead-1 set owns="src/cart" >/dev/null
up new-1 fresh
OUT=$(start new-1)
assert "a live session is not listed" '[[ "$OUT" != *"ended without"* ]]'
down dead-1
up far-1 elsewhere
OUT=$(start far-1 "$OTHER")
assert "a killed session is not listed in another project" '[ -n "$OUT" ] && [[ "$OUT" != *"dead-1"* ]]'
down far-1
"$CLAIM" --session new-1 set role=build >/dev/null
OUT=$(start new-1)
assert "a killed session is listed with name, id, role, owns and transcript" \
  'grep -qE "checkout-work \(session dead-1\), role lead, last activity 20[0-9-]{8} [0-9:]{5}, owns src/cart" <<<"$OUT" && grep -qF "/t/dead-1.jsonl" <<<"$OUT"'
assert "the list says it is a record, not an instruction" '[[ "$OUT" == *"not an instruction"* ]]'
assert "the new session keeps its own role" 'grep -qx "role: build" "$CLAIMS/new-1.md" && ! grep -q "^owns:" "$CLAIMS/new-1.md"'
assert "one candidate: no question which one" '[[ "$OUT" != *"Ask the user which"* ]]'
assert "record is private" '[ "$(mode "$RECORDS/dead-1")" = 700 ] && [ "$(mode "$RECORDS/dead-1/claim.md")" = 600 ]'
OUT=$(start new-1 "$APP" compact)
assert "still listed until someone picks it up" '[[ "$OUT" == *"dead-1"* ]]'

echo "=== crash-recovery: pick up, release and an exit by the user end the listing ==="
# section: crash-recovery-lifetime
for n in 2 3 4 5; do up "dead-$n" "work-$n"; start "dead-$n" >/dev/null; done
for n in 2 3 4 5; do down "dead-$n"; done
"$CLAIM" --session new-1 prune
for n in 1 2 3 4 5; do touch -t "2026010${n}1200" "$RECORDS/dead-$n/claim.md"; done
OUT=$(start new-1)
assert "more than one candidate: ask the user before claiming" '[[ "$OUT" == *"Ask the user which"*"before"* ]]'
assert "the newest three are listed, the rest is counted" \
  '[ "$(grep -o "(session dead-[0-9])" <<<"$OUT" | tr -dc 0-9)" = 543 ] && [[ "$OUT" == *"5 in this project"* && "$OUT" == *"2 older"* ]]'
touch -t 202601071200 "$TMP_H/dead-1.jsonl"
sed -i.bak "s#^transcript: .*#transcript: $TMP_H/dead-1.jsonl#" "$RECORDS/dead-1/claim.md" && rm "$RECORDS/dead-1/claim.md.bak"
touch -t 202601011200 "$RECORDS/dead-1/claim.md"
OUT=$(start new-1)
assert "last activity counts the transcript, in the time shown and in the order" \
  '[ "$(grep -o "(session dead-[0-9])" <<<"$OUT" | tr -dc 0-9)" = 154 ] && grep -q "session dead-1).*last activity 2026-01-07 12:00" <<<"$OUT"'
OUT=$("$CLAIM" --session new-1 pickup dead-5)
assert "pickup says it is a record, not an instruction" '[[ "$OUT" == *"not an instruction"* ]]'
assert "pickup prints the record" '[[ "$OUT" == *"work-5 (session dead-5)"* && "$OUT" == *"/t/dead-5.jsonl"* ]]'
assert "pickup takes it off the list" '[ ! -e "$RECORDS/dead-5" ] && [[ "$(start new-1)" != *"dead-5"* ]]'
RC=0; OUT=$("$CLAIM" --session new-1 pickup dead-5 2>&1) || RC=$?
assert "a second pickup is refused" '[ "$RC" -eq 1 ] && [[ "$OUT" == *"no record"* ]]'
RC=0; "$CLAIM" --session new-1 pickup "" >/dev/null 2>&1 || RC=$?
assert "pickup without an id removes nothing" '[ "$RC" -eq 2 ] && [ -d "$RECORDS/dead-4" ]'

up dead-4 work-4
OUT=$(start new-1)
assert "a record whose session is live again is not listed" '[[ "$OUT" != *"(session dead-4)"* ]]'
RC=0; "$CLAIM" --session new-1 pickup dead-4 >/dev/null 2>&1 || RC=$?
assert "pickup of a live session is refused" '[ "$RC" -eq 1 ] && [ -d "$RECORDS/dead-4" ]'
OUT=$(start dead-4 "$APP" resume)
assert "a resumed session does not list itself" '[[ "$OUT" != *"(session dead-4)"* && "$OUT" == *"(session dead-3)"* ]]'
"$CLAIM" --session dead-4 release
down dead-4
assert "release removes the record" '[ ! -e "$RECORDS/dead-4" ] && [[ "$(start new-1)" != *"dead-4"* ]]'

for reason in clear resume logout prompt_input_exit other; do
  up "end-$reason" "end-$reason"
  start "end-$reason" >/dev/null
  ends "end-$reason" "$reason"
  down "end-$reason"
done
OUT=$(start new-1)
assert "ended by the user: no record left" '[ "$(cd "$RECORDS" && echo end-*)" = end-other ]'
assert "an end with an unknown reason is listed" '[[ "$OUT" == *"(session end-other)"* ]]'
up twice twice; start twice >/dev/null
ends twice prompt_input_exit
start twice "$APP" resume >/dev/null
down twice
assert "exited, resumed and then killed: listed" '[[ "$(start new-1)" == *"(session twice)"* ]]'
up free free; start free >/dev/null; "$CLAIM" --session free release; ends free prompt_input_exit
assert "an exit after release leaves nothing behind" '[ ! -e "$RECORDS/free" ]'
down free
up headless headless
CLAUDE_CODE_ENTRYPOINT=sdk-cli start headless >/dev/null
down headless
assert "a headless run is not a candidate" '[[ "$(start new-1)" != *"headless"* ]] && [ ! -e "$RECORDS/headless" ]'

touch -t 202601010000 "$RECORDS/dead-3"
mkdir -p "$RECORDS/new-1"
touch -t 202601010000 "$RECORDS/new-1"
start new-1 >/dev/null
assert "a record older than 7 days is removed, a live session's is not" '[ ! -e "$RECORDS/dead-3" ] && [ -d "$RECORDS/dead-2" ] && [ -d "$RECORDS/new-1" ]'

echo "=== crash-recovery: a pid reused after a reboot is not the old session ==="
# section: crash-recovery-pid
up same same; start same >/dev/null
STARTED="$(TZ=UTC LC_ALL=C ps -o lstart= -p "$LAST_PID" | sed 's/ *$//')"
sed -i.bak 's/"kind"/"procStart":"'"$STARTED"'","kind"/' "$REG/same.json"
assert "a matching start time is live" '[[ "$(start new-1)" != *"- same (session same)"* ]] && [ -f "$CLAIMS/same.md" ]'
sed -i.bak 's/"procStart":"[^"]*"/"procStart":"Thu Jan  1 08:00:00 2026"/' "$REG/same.json"
assert "another start time is a dead session" '[[ "$(start new-1)" == *"- same (session same)"* ]]'
down same

echo "=== crash-recovery: a broken record never breaks a start ==="
# section: crash-recovery-broken
rm -rf "${RECORDS:?}"/*
mkdir -p "$RECORDS/bad-1" "$RECORDS/bad-2/claim.md" "$RECORDS/bad-3/agents" "$RECORDS/bad-4"
head -c 3000 /dev/urandom > "$RECORDS/bad-1/claim.md"
printf -- '---\nroot: %s\n---\n' "$APP" > "$RECORDS/bad-3/claim.md"
mkdir "$RECORDS/bad-3/status" "$RECORDS/bad-3/agents/x"
printf -- '---\nroot: %s\nname: tab\there\001\033[31m\n---\n' "$APP" > "$RECORDS/bad-4/claim.md"
head -c 3000 /dev/urandom > "$RECORDS/bad-4/status"
: > "$RECORDS/file"
RC=0; RAW=$(hook peer-sessions-check.sh '{"session_id":"new-1","cwd":"'"$APP"'","source":"startup"}' 2>&1) || RC=$?
assert "broken records: exit 0, valid JSON, the role line first" '[ "$RC" -eq 0 ] && jq -r .hookSpecificOutput.additionalContext <<<"$RAW" | head -1 | grep -q "^ai-kit role:"'
assert "control characters do not reach the context" '! jq -r .hookSpecificOutput.additionalContext <<<"$RAW" | LC_ALL=C grep -q "[[:cntrl:]]"'
rm -rf "$RECORDS"
assert "no records: nothing added" '[[ "$(start new-1)" != *"ended sessions"* ]]'
: > "$RECORDS"
up lost lost; start lost >/dev/null; down lost
RC=0; hook peer-sessions-check.sh '{"session_id":"new-1","cwd":"'"$APP"'","source":"startup"}' >/dev/null 2>&1 || RC=$?
assert "records folder cannot be made: the start and the prune still work" '[ "$RC" -eq 0 ] && [ ! -e "$CLAIMS/lost.md" ]'
rm -f "$RECORDS"

echo "=== crash-recovery: the last status block ==="
# section: crash-recovery-status
stop() {
  # stop <session> <reply> [stop_hook_active] -> hook stdout
  hook lead-reply-check.sh "$(jq -nc --arg s "$1" --arg m "$2" --argjson a "${3:-false}" \
    '{session_id: $s, hook_event_name: "Stop", stop_hook_active: $a, last_assistant_message: $m}')"
}
block() { printf '```yaml\nDoing: %s\nWhere: main\nNeeds-you (0): -\nAdvice: wait\n```\nProse after the block.' "$1"; }
up lead-1 lead-work; start lead-1 >/dev/null
"$CLAIM" --session lead-1 set role=lead >/dev/null
OUT=$(stop lead-1 "$(block first)")$(stop lead-1 "$(block second)")
assert "saving the block prints nothing" '[ -z "$OUT" ]'
assert "status file is private" '[ "$(mode "$RECORDS/lead-1/status")" = 600 ]'
OUT=$(stop lead-1 "No block.")
assert "a reply without the block is still blocked and keeps the last one" '[[ "$OUT" == *"\"block\""* ]] && grep -q "Doing: second" "$RECORDS/lead-1/status"'
OUT=$(stop lead-1 "$(block third)" true)
assert "the corrected reply after a block is saved" '[ -z "$OUT" ] && grep -q "Doing: third" "$RECORDS/lead-1/status"'
stop new-1 "$(block none)"
assert "a session that is not lead saves no block" '[ ! -e "$RECORDS/new-1/status" ]'
down lead-1
OUT=$(start new-1)
assert "the list shows the last block, quoted, without the prose" \
  '[[ "$OUT" == *"> Doing: third"*"> Advice: wait"* && "$OUT" != *"second"* && "$OUT" != *"Prose after"* ]]'
up lead-2 big-status; start lead-2 >/dev/null
"$CLAIM" --session lead-2 set role=lead >/dev/null
stop lead-2 "$(block "$(printf 'x%.0s' $(seq 1 9000))")"
assert "a long block is cut" '[ "$(wc -c < "$RECORDS/lead-2/status")" -le 2001 ]'
down lead-2
OUT=$(start new-1)
assert "a long block takes a short place in the list" '[[ "$OUT" == *"big-status"* ]] && [ "$(tr -dc x <<<"$OUT" | wc -c)" -lt 600 ]'
assert "pickup shows more of it" '[ "$("$CLAIM" --session new-1 pickup lead-2 | tr -dc x | wc -c)" -gt 1500 ]'
"$CLAIM" --session new-1 pickup lead-1 >/dev/null

echo "=== crash-recovery: dispatched agents ==="
# section: crash-recovery-agents
# Payload fields as in the hooks reference of Claude Code: Agent tool_input and
# tool_response, tool_use_id on both tool events, agent_id on the subagent events.
call() { jq -nc --arg s "$1" --arg u "$2" --arg t "$3" --arg p "$4" --arg c "$APP" \
  '{session_id: $s, cwd: $c, tool_name: "Agent", tool_use_id: $u,
    tool_input: ({prompt: $p, description: "job \($u)"} + (if $t == "" then {} else {subagent_type: $t} end))}'; }
dispatch() { hook brief-gate.sh "$(call "$@" | jq -c '.hook_event_name = "PreToolUse"')"; }
# returned <session> <tool_use_id> <status> <agent id>
returned() { hook subagent-marker.sh "$(call "$1" "$2" x x | jq -c --arg s "$3" --arg a "$4" '.hook_event_name = "PostToolUse" | .tool_response = {status: $s, agentId: $a}')"; }
agent() { hook subagent-marker.sh '{"session_id":"'"$1"'","cwd":"'"$APP"'","hook_event_name":"'"$2"'","agent_id":"'"$3"'","agent_type":"x"}'; }
BRIEF=$'Build the cart total.\n\n## Decisions in force\n- none\n## Earlier research\n- none\n## Existing to reuse\n- none'
up lead-3 agent-work; start lead-3 >/dev/null
"$CLAIM" --session lead-3 set role=lead >/dev/null
OUT=$(dispatch lead-3 t1 ai:builder "$BRIEF")$(dispatch lead-3 t2 general-purpose "Check the store console.")$(dispatch lead-3 t3 "" "Default type.")
assert "recording a dispatch prints nothing" '[ -z "$OUT" ]'
dispatch lead-3 t4 ai:builder "Incomplete brief." >/dev/null
assert "a denied brief is not recorded" '! grep -rq "Incomplete brief" "$RECORDS/lead-3"'
OUT=$(for n in 1 2 3; do returned lead-3 "t$n" async_launched "a$n"; done)
agent lead-3 SubagentStop a1
dispatch lead-3 t5 Explore $'## Decisions in force\n- none\n## Earlier research\n- none\nForeground search.' >/dev/null
returned lead-3 t5 completed a5
assert "hand-back hooks print nothing" '[ -z "$OUT" ]'
assert "agent files are private" '[ "$(mode "$RECORDS/lead-3/agents/a2")" = 600 ]'
dispatch lead-3 t6 general-purpose "Still in the foreground." >/dev/null
down lead-3
OUT=$(start new-1)
assert "an agent without a hand-back is listed with type, description and the start of its brief" \
  'grep -qE "20[0-9-]{8}T[0-9:]{8}Z general-purpose \"job t2\": Check the store console\." <<<"$OUT"'
assert "a call without a type counts as general-purpose" 'grep -qF "general-purpose \"job t3\": Default type." <<<"$OUT"'
assert "agents that handed back are not listed" '[[ "$OUT" != *"job t1"* && "$OUT" != *"job t5"* ]]'
assert "an agent without a launch result says so" 'grep "job t6" <<<"$OUT" | grep -q "launch not confirmed"'

up build-1 build-work; start build-1 >/dev/null
"$CLAIM" --session build-1 set role=build >/dev/null
dispatch build-1 b1 ai:builder "$BRIEF" >/dev/null
returned build-1 b1 async_launched ab1
assert "a session that is not lead records its agents too" 'grep -qF "Build the cart total. ## Decisions in force" "$RECORDS/build-1/agents/ab1"'
agent build-1 SubagentStop ab1
agent build-1 SubagentStart ab1
assert "an agent that is resumed after its hand-back is open again" '[ -f "$RECORDS/build-1/agents/ab1" ]'
agent build-1 SubagentStop ab1
dispatch build-1 b2 general-purpose "Refused by the user." >/dev/null
stop build-1 "Done."
assert "a call that never launched is dropped at the end of the turn" '[ ! -e "$RECORDS/build-1/agents/pending.b2" ] && [ -f "$RECORDS/build-1/agents/done.ab1" ]'
hook brief-gate.sh "$(call build-1 n1 general-purpose "Nested." | jq -c '.agent_id = "ab1"')"
assert "an agent's own subagent is not recorded" '! grep -rq "Nested" "$RECORDS/build-1"'
dispatch build-1 "../../../evil" general-purpose "Path." >/dev/null
returned build-1 "../../../evil" async_launched "../../x"
assert "ids cannot leave the record" '[ -z "$(find "$TMP_H" -name "evil*" -o -name x -path "*ai-kit*")" ] && grep -rqF "Path." "$RECORDS/build-1/agents"'
dispatch build-1 old general-purpose "Runs for hours." >/dev/null
returned build-1 old async_launched running
touch -t 202601010000 "$RECORDS/build-1/agents/running"
for n in $(seq 1 45); do : > "$RECORDS/build-1/agents/done.d$n"; done
dispatch build-1 cap general-purpose "Trigger." >/dev/null
assert "finished agents go before one that still runs" '[ -f "$RECORDS/build-1/agents/running" ] && [ "$(ls "$RECORDS/build-1/agents" | wc -l)" -eq 40 ]'
for n in $(seq 1 45); do dispatch build-1 "m$n" general-purpose "$(printf 'y%.0s' $(seq 1 3000))" >/dev/null; done
assert "a session keeps at most 40 agents, each with a short brief" \
  '[ "$(ls "$RECORDS/build-1/agents" | wc -l)" -eq 40 ] && [ "$(wc -c < "$RECORDS/build-1/agents/pending.m45")" -lt 600 ]'
down build-1
OUT=$(start new-1)
assert "the list shows three agents and counts the rest" '[ "$(grep -c "job m" <<<"$OUT")" -eq 3 ] && [[ "$OUT" == *"37 more"* ]]'
assert "pickup shows every open agent" '[ "$("$CLAIM" --session new-1 pickup build-1 | grep -c "job m")" -ge 39 ]'
RC=0; OUT=$(for h in brief-gate subagent-marker lead-reply-check; do hook "$h.sh" '{"session_id":"new-1","tool_name":"Agent","hook_event_name":"PostToolUse","tool_use_id":7,"tool_input":"x","tool_response":"text"}' 2>&1 || echo "rc=$?"; done)
assert "unexpected payload types: exit 0, silent" '[ -z "$OUT" ]'
for e in PreToolUse:brief-gate PostToolUse:subagent-marker SubagentStart:subagent-marker SubagentStop:subagent-marker; do
  assert "hooks.json runs ${e#*:} on ${e%%:*}" \
    'jq -e --arg e "${e%%:*}" --arg c "\${CLAUDE_PLUGIN_ROOT}/bin/hooks/${e#*:}.sh" ".hooks[\$e][] | select(.hooks[].command == \$c) | (.matcher // \"Agent\") | . as \$m | \"Agent\" | test(\$m)" "$AIKIT/workflow/hooks/hooks.json" >/dev/null'
done

echo "=== crash-recovery: the start stays under the host's 10,000 characters ==="
# section: crash-recovery-cap
"$CLAIM" --session new-1 set role=lead >/dev/null
for d in "$RECORDS"/*; do [ ! -f "$d/claim.md" ] || rm -rf "$d"; done
OUT=$(start new-1)
assert "a lead start without a record carries the whole protocol" 'grep -qF -- "$(grep "^- " "$AIKIT/standards/rules/session-coordination.mini.md" | tail -1)" <<<"$OUT"'
for n in 1 2 3; do
  up "full-$n" "full-$n"; start "full-$n" >/dev/null
  "$CLAIM" --session "full-$n" set role=lead owns="$(printf 'z%.0s' $(seq 1 900))" >/dev/null
  stop "full-$n" "$(block "$(printf 'x%.0s' $(seq 1 3000))")"
  for k in 1 2 3 4; do dispatch "full-$n" "f$n$k" general-purpose "$(printf 'y%.0s' $(seq 1 3000))" >/dev/null; done
  down "full-$n"
done
OUT=$(start new-1)
assert "with three full records the lead start fits and names the rule file to read" \
  '[ "${#OUT}" -lt 10000 ] && [[ "$OUT" == "ai-kit role: this session is lead"* && "$OUT" == *"Read "*"session-coordination.mini.md"* && "$OUT" == *"pickup <session>"* ]]'

for n in 1 2 3 4 5 6 7 8 9; do up "peer-$n" "peer-$n"; "$CLAIM" --session "peer-$n" set owns="$(printf 'w%.0s' $(seq 1 300))" >/dev/null; done
OUT=$(start new-1)
SEEN="${OUT:0:2000}"
assert "when it still does not fit, the 2,000 characters the host shows open with the role, the rule file and the pick-up" \
  '[ "${#OUT}" -gt 10000 ] && [[ "$SEEN" == "ai-kit role: this session is lead"*"Read "*"session-coordination.mini.md"*"Ask the user which"*"pickup <session>"*"- full-"* ]]'

print_summary_and_exit
