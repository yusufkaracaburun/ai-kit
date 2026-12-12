#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/brief-gate.sh"

TMP_H=$(mktemp -d)
trap 'rm -rf "$TMP_H"' EXIT
export HOME="$TMP_H"
unset CLAUDE_CONFIG_DIR
CLAIMS="$TMP_H/.config/ai-kit/claims"
mkdir -p "$CLAIMS"
printf -- '---\nrole: lead\n---\n' > "$CLAIMS/lead1.md"
printf -- '---\nrole: build\n---\n' > "$CLAIMS/build1.md"

REPO="$TMP_H/repo"
mkdir -p "$REPO/src"

DEC=$'## Decisions in force\n- none'
RES=$'## Earlier research\n- none'
REUSE=$'## Existing to reuse\n- none'

# fire <session> <tool> <subagent_type> <prompt> [cwd] -> deny reason, empty on pass
fire() {
  jq -nc --arg s "$1" --arg t "$2" --arg a "$3" --arg p "$4" --arg c "${5:-$REPO}" \
    '{session_id: $s, cwd: $c, hook_event_name: "PreToolUse", tool_name: $t,
      tool_input: {subagent_type: $a, prompt: $p, description: "x"}}' |
    bash "$HOOK" | jq -r 'select(.hookSpecificOutput.permissionDecision == "deny") | .hookSpecificOutput.permissionDecisionReason' 2>/dev/null || true
}

echo "=== brief-gate: deny ==="
# section: brief-gate-deny
OUT=$(fire lead1 Agent builder "Build it.
$RES
$REUSE")
assert "denies a brief without decisions" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" != *"Earlier research"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$REUSE")
assert "denies a brief without earlier research" '[[ "$OUT" == *"Earlier research"* ]] && [[ "$OUT" != *"Decisions in force"* ]]'
OUT=$(fire lead1 Agent explore "Look around.")
assert "one denial names both missing blocks" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" == *"Earlier research"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES")
assert "brief gate denies a build brief without Existing to reuse" '[[ "$OUT" == *"Existing to reuse"* ]]'
OUT=$(fire lead1 Agent designer "Design it.
$RES")
assert "designer denial names every missing block" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" == *"Existing to reuse"* ]] && [[ "$OUT" != *"Earlier research"* ]]'
OUT=$(fire lead1 Task builder "Build it.")
assert "tool name Task is checked" '[[ "$OUT" == *"Decisions in force"* ]]'
for t in ai:builder ai:designer ai:explore designer explore Explore ai:Builder; do
  OUT=$(fire lead1 Agent "$t" "No blocks.")
  assert "subagent type $t is checked" '[[ "$OUT" == *"Earlier research"* ]]'
done
OUT=$(fire lead1 Agent explore $'## Decisions in force\n## Earlier research\n- none')
assert "a heading directly followed by the next heading is an empty block" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" != *"\"Earlier research\""* ]]'
OUT=$(fire lead1 Agent explore $'**Decisions in force:**\n\n**Earlier research:** none')
assert "an empty bold label before the next label is denied" '[[ "$OUT" == *"Decisions in force"* ]]'
OUT=$(fire lead1 Agent explore $'**Decisions in force:**\n**Earlier research:**\n- none')
assert "a bold label directly followed by the next bold label is empty" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" != *"\"Earlier research\""* ]]'
OUT=$(fire lead1 Agent explore $'## Decisions in force\n- none\n## Earlier research')
assert "a heading at the end of the brief is an empty block" '[[ "$OUT" == *"Earlier research"* ]]'
OUT=$(fire lead1 Agent explore $'Decisions in force are not relevant here.\nEarlier research: none')
assert "a sentence that starts with the block name does not count" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" != *"\"Earlier research\""* ]]'
OUT=$(fire lead1 Agent builder "Build it.")
assert "denial says what an Earlier research entry is" '[[ "$OUT" == *"files on the topic, dropped candidates with the reason, what the lead looked at itself"* ]]'
assert "denial says what an Existing to reuse entry is" '[[ "$OUT" == *"the screen or code being replaced, the shared components, the project rule files for the target directory"* ]]'
assert "denial keeps none as a valid entry" '[[ "$OUT" == *"\"none\" is a valid entry"* ]]'

echo "=== brief-gate: pass ==="
# section: brief-gate-pass
RAW=$(jq -nc --arg p "Build it.
$DEC
$RES
$REUSE" --arg c "$REPO" '{session_id: "lead1", cwd: $c, tool_name: "Agent", tool_input: {subagent_type: "builder", prompt: $p}}' | bash "$HOOK"; echo "rc=$?")
assert "none is valid: exit 0, no output" '[ "$RAW" = "rc=0" ]'
OUT=$(fire lead1 Agent explore $'## Decisions in force\n**none**\n## Earlier research\n**2026-12-12:** text\n**2026-12-11:** more')
assert "bold none and bold-dated lines count as content" '[ -z "$OUT" ]'
OUT=$(fire lead1 Task ai:builder $'Build it.\n**Decisions in force:**\n- none\n**Earlier research:** none\n**Existing to reuse:** none')
assert "bold-label blocks pass" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
$RES")
assert "explore does not need Existing to reuse" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent ai:ship "Commit and push.")
assert "another subagent type passes without blocks" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent general-purpose "Run the CLI.")
assert "general-purpose passes without blocks" '[ -z "$OUT" ]'
OUT=$(fire build1 Agent builder "Build it.")
assert "a session with another role passes" '[ -z "$OUT" ]'
OUT=$(fire nobody Agent builder "Build it.")
assert "a session without a role claim passes" '[ -z "$OUT" ]'
OUT=$(jq -nc '{session_id: "lead1", agent_id: "a1", tool_name: "Agent", tool_input: {subagent_type: "builder", prompt: "x"}}' | bash "$HOOK")
assert "a spawn from inside a subagent passes" '[ -z "$OUT" ]'

echo "=== brief-gate: nested rules ==="
# section: brief-gate-nested
NESTED="$TMP_H/nested"
mkdir -p "$NESTED/.claude/rules" "$NESTED/apps/web/.claude/rules" "$NESTED/apps/api/src"
git init -q "$NESTED"
: > "$NESTED/.claude/rules/root.md"
: > "$NESTED/apps/web/.claude/rules/ui.md"
: > "$NESTED/apps/web/.claude/rules/testing.md"
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
$REUSE" "$NESTED")
assert "nested rules not named: denied, lists the files" '[[ "$OUT" == *"apps/web/.claude/rules/ui.md"* ]] && [[ "$OUT" == *"apps/web/.claude/rules/testing.md"* ]] && [[ "$OUT" != *"root.md"* ]]'
OUT=$(fire lead1 Agent designer "Design it.
$DEC
$RES
## Existing to reuse
- apps/web/.claude/rules/ui.md" "$NESTED")
assert "a brief naming a nested rule file passes" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
## Existing to reuse
- apps/web/.claude/rules: none apply" "$NESTED")
assert "a brief stating none apply for the directory passes" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
## Existing to reuse
- see apps/web/.claude/rules later" "$NESTED")
assert "naming the directory without none is denied" '[[ "$OUT" == *"ui.md"* ]]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
$RES" "$NESTED")
assert "explore ignores nested rules" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
$REUSE" "$NESTED/apps/api/src")
assert "a cwd below the root still finds nested rules" '[[ "$OUT" == *"ui.md"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
## Existing to reuse
- apps/web/.claude/rules: nonetheless the ui rule is nonexistent" "$NESTED")
assert "none apply must match the word, not nonetheless or nonexistent" '[[ "$OUT" == *"ui.md"* ]]'
ANCH="$TMP_H/anchored"
mkdir -p "$ANCH/pkg/.claude/rules" "$ANCH/apps/pkg/.claude/rules"
git init -q "$ANCH"
: > "$ANCH/pkg/.claude/rules/a.md"
: > "$ANCH/apps/pkg/.claude/rules/a.md"
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
## Existing to reuse
- apps/pkg/.claude/rules/a.md" "$ANCH")
assert "a rule path inside a longer path does not cover another dir" '[[ "$OUT" == *"pkg/.claude/rules/a.md"* ]] && [[ "$OUT" != *"apps/pkg/.claude/rules/a.md"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
## Existing to reuse
- $ANCH/apps/pkg/.claude/rules/a.md
- pkg/.claude/rules/a.md." "$ANCH")
assert "absolute paths and a path before a full stop count as named" '[ -z "$OUT" ]'
NOGIT="$TMP_H/workspace"
mkdir -p "$NOGIT/other/.claude/rules"
: > "$NOGIT/other/.claude/rules/x.md"
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
$REUSE" "$NOGIT")
assert "a cwd outside a git repo skips the nested rule scan" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent builder "Build it." "$NOGIT")
assert "outside a git repo the block checks still run" '[[ "$OUT" == *"Existing to reuse"* ]]'
HREPO="$TMP_H/homerepo"
mkdir -p "$HREPO/.config/ai-kit/claims" "$HREPO/proj/.claude/rules"
cp "$CLAIMS/lead1.md" "$HREPO/.config/ai-kit/claims/"
: > "$HREPO/proj/.claude/rules/y.md"
git init -q "$HREPO"
OUT=$(HOME="$HREPO" fire lead1 Agent builder "Build it.
$DEC
$RES
$REUSE" "$HREPO/proj")
assert "a git root equal to HOME skips the nested rule scan" '[ -z "$OUT" ]'
OUT=$(HOME="$HREPO" fire lead1 Agent builder "Build it." "$HREPO/proj")
assert "with the root at HOME the block checks still run" '[[ "$OUT" == *"Decisions in force"* ]]'

EMPTY="$TMP_H/empty"
mkdir -p "$EMPTY/pkg/.claude/rules"
git init -q "$EMPTY"
RAW=$(jq -nc --arg p "$DEC
$RES
$REUSE" --arg c "$EMPTY" '{session_id: "lead1", cwd: $c, tool_name: "Agent", tool_input: {subagent_type: "builder", prompt: $p}}' |
  "$(command -v /bin/bash || command -v bash)" "$HOOK" 2>&1; echo "rc=$?")
assert "an empty nested rules dir passes silently, also on bash 3.2" '[ "$RAW" = "rc=0" ]'

echo "=== brief-gate: research files ==="
# section: brief-gate-research
RS="$TMP_H/research"
mkdir -p "$RS/.agents/research/topic" "$RS/src"
: > "$RS/.agents/research/topic/candidates.md"
git init -q "$RS"
OUT=$(fire lead1 Agent builder "Build it.
$DEC
## Earlier research
- .agents/research/topic/gone.md: first round
$REUSE" "$RS")
assert "denies a missing research file" '[[ "$OUT" == *".agents/research/topic/gone.md"* ]] && [[ "$OUT" != *"candidates.md"* ]]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- \`.agents/research/topic/candidates.md\`, read first." "$RS")
assert "passes an existing file" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent designer "Design it.
$DEC
**Earlier research:** $RS/.agents/research/topic/candidates.md
$REUSE" "$RS/src")
assert "an absolute path inside the repo passes, also from a cwd below the root" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- $TMP_H/elsewhere/.agents/research/x.md" "$RS")
assert "an absolute path outside the repo is not found" '[[ "$OUT" == *"elsewhere/.agents/research/x.md"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
## Earlier research
- .agents/research/topic/gone.md" "$RS")
assert "one denial names a missing block and a missing research file" '[[ "$OUT" == *"Decisions in force"* ]] && [[ "$OUT" == *"Existing to reuse"* ]] && [[ "$OUT" == *"gone.md"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
## Existing to reuse
- .agents/research/topic/gone.md" "$RS")
assert "a research path outside the Earlier research block is not checked" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- docs/notes/missing.md" "$RS")
assert "a path outside .agents/research is not checked" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- .agents/research/topic/gone.md" "$NOGIT")
assert "a cwd outside a git repo skips the research check" '[ -z "$OUT" ]'
assert "the fix hint offers to create the file" '[[ "$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- .agents/research/topic/gone.md" "$RS")" == *"or create it first"* ]]'
mkdir -p "$TMP_H/outside"
: > "$TMP_H/outside/secret.txt"
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- .agents/research/../../../outside/secret.txt" "$RS")
assert "a relative research path with a .. segment is not found" '[[ "$OUT" == *"outside/secret.txt"* ]]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- $RS/.agents/research/../../../outside/secret.txt" "$RS")
assert "an absolute research path with a .. segment is not found" '[[ "$OUT" == *"outside/secret.txt"* ]]'
OUT=$(fire lead1 Agent builder "Build it.
$DEC
## Earlier research
- none
- **Existing to reuse:** .agents/research/topic/gone.md" "$RS")
assert "a bullet label ends the Earlier research block" '[ -z "$OUT" ]'
git -C "$RS" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
git -C "$RS" worktree add -q "$TMP_H/rs-wt" 2>/dev/null
mkdir -p "$TMP_H/rs-wt/sub"
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- .agents/research/topic/candidates.md" "$TMP_H/rs-wt/sub")
assert "a file only in the main checkout passes for a brief from a linked worktree" '[ -z "$OUT" ]'
OUT=$(fire lead1 Agent explore "Look.
$DEC
## Earlier research
- .agents/research/topic/gone.md" "$TMP_H/rs-wt")
assert "a file in neither the worktree nor the main checkout is denied" '[[ "$OUT" == *"gone.md"* ]]'

echo "=== brief-gate: skipped dirs and timing ==="
# section: brief-gate-prune
BIG="$TMP_H/big"
for d in node_modules/pkg vendor/lib dist build .git/x .agents/worktrees/w .claude/worktrees/w tests/fixtures/f; do
  mkdir -p "$BIG/$d/.claude/rules"
  : > "$BIG/$d/.claude/rules/skip.md"
done
mkdir -p "$BIG/node_modules/many" "$BIG/src/many"
git init -q "$BIG"
(cd "$BIG/node_modules/many" && for i in $(seq 1 2500); do : > "f$i.js"; done)
(cd "$BIG/src/many" && for i in $(seq 1 2500); do : > "f$i.ts"; done)
S=$(perl -MTime::HiRes=time -e 'print time')
OUT=$(fire lead1 Agent builder "Build it.
$DEC
$RES
$REUSE" "$BIG")
E=$(perl -MTime::HiRes=time -e 'print time')
assert "dependency, build, worktree and fixture dirs are skipped" '[ -z "$OUT" ]'
assert "search over 5,000 files finishes within one second" 'perl -e "exit(($E - $S) < 1 ? 0 : 1)"'

echo "=== brief-gate: fail open ==="
# section: brief-gate-safety
for p in 'not json' '' '{"session_id":"lead1","tool_name":"Agent"}' '{"session_id":"lead1","tool_name":"Agent","tool_input":{"subagent_type":5,"prompt":"x"}}'; do
  RAW=$(printf '%s' "$p" | bash "$HOOK" 2>&1; echo "rc=$?")
  assert "silent pass: ${p:0:40}" '[ "$RAW" = "rc=0" ]'
done
NOJQ="$TMP_H/nojq"
mkdir -p "$NOJQ"
for b in bash cat awk; do ln -sf "$(command -v "$b")" "$NOJQ/$b"; done
RAW=$(printf '%s' '{"session_id":"lead1","tool_name":"Agent","tool_input":{"subagent_type":"builder","prompt":"x"}}' | PATH="$NOJQ" "$NOJQ/bash" "$HOOK" 2>&1; echo "rc=$?")
assert "without jq: silent pass" '[ "$RAW" = "rc=0" ]'

echo "=== brief-gate: plugin delivery ==="
# section: brief-gate-plugin
HOOKS_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "hooks.json registers brief-gate on the Agent and Task matcher" \
  'jq -e '"'"'[.hooks.PreToolUse[] | select(.matcher == "^(Agent|Task)$") | .hooks[].command] | index("${CLAUDE_PLUGIN_ROOT}/bin/hooks/brief-gate.sh")'"'"' "$HOOKS_JSON" >/dev/null'

assert "brief-gate entry has a 5 second timeout" \
  '[ "$(jq '"'"'.hooks.PreToolUse[] | select(.matcher == "^(Agent|Task)$") | .hooks[0].timeout'"'"' "$HOOKS_JSON")" = 5 ]'

print_summary_and_exit
