# shellcheck shell=bash
# Shared by the lead-guard case files: a temp HOME with a lead and a build claim,
# and the helpers that fire the hook. Source after harness.sh, with $AIKIT set.

HOOK="$AIKIT/bin/hooks/lead-guard.sh"

# Claims are written by the real claim script, so a change to its frontmatter
# format breaks this test instead of silently disarming the guard.
TMP_H=$(mktemp -d)
export HOME="$TMP_H"
bash "$AIKIT/bin/ai-kit-claim.sh" --session lead1 set role=lead >/dev/null
bash "$AIKIT/bin/ai-kit-claim.sh" --session build1 set role=build >/dev/null

fire() {
  # fire <session_id> <tool_name> <tool_input-json> [agent_id] -> deny reason, empty if silent; cwd is the kit
  local agent=""
  [ -n "${4:-}" ] && agent=",\"agent_id\":\"$4\""
  bash "$HOOK" <<<"{\"session_id\":\"$1\",\"cwd\":\"$AIKIT\",\"tool_name\":\"$2\",\"tool_input\":$3$agent}" |
    jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true
}
bash_cmd() { fire lead1 Bash "{\"command\":\"$1\"}"; }
fire_agent_json() {
  # fire_agent_json <agent_id json literal>: lead Edit with that raw agent_id value
  bash "$HOOK" <<<"{\"session_id\":\"lead1\",\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"/repo/src/a.ts\"},\"agent_id\":$1}" |
    grep -o '"deny"' || true
}
export TMPDIR="$TMP_H/tmpdir/"

# Hook calls cost ~90 ms each, so the allow/deny lists run QJOBS at a time in
# the background; flush asserts them in call order. Flush before any fixture
# change or timing assert, so each call still sees the state it was written for.
Q="$TMP_H/q" QJOBS=4 QN=0 QDESC=() QWANT=()
mkdir -p "$Q"
queue() {
  # queue <desc> <empty|set> <fn> <arg>: OUT of `fn arg`, asserted at flush
  QN=$((QN + 1))
  QDESC[QN]=$1 QWANT[QN]=$2
  (set +e; "$3" "$4" >"$Q/$QN"; echo $? >"$Q/$QN.rc") &
  [ $((QN % QJOBS)) -ne 0 ] || wait
}
flush() {
  local i
  wait
  for ((i = 1; i <= QN; i++)); do
    [ "$(<"$Q/$i.rc")" -eq 0 ] || { echo "hook call failed: ${QDESC[i]}" >&2; exit 1; }
    OUT=$(<"$Q/$i")
    if [ "${QWANT[i]}" = empty ]; then assert "${QDESC[i]}" '[ -z "$OUT" ]'; else assert "${QDESC[i]}" '[ -n "$OUT" ]'; fi
  done
  QN=0
}
allow() { queue "allow: $1" empty bash_cmd "$1"; }
deny() { queue "deny: $1" set bash_cmd "$1"; }

raw() {
  # raw <command>: the command verbatim, cwd in $REPO, as a subagent when $AGENT is set
  jq -n --arg c "$1" --arg d "$REPO" --arg a "${AGENT:-}" \
    '{session_id: "lead1", tool_name: "Bash", cwd: $d, tool_input: {command: $c}} + (if $a == "" then {} else {agent_id: $a} end)' |
    bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty'
}
ok() { queue "allow: ${1:0:100}" empty raw "$1"; }
no() { queue "deny: ${1:0:100}" set raw "$1"; }
