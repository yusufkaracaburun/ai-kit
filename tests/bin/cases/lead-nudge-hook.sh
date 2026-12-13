#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/lead-nudge.sh"
LINE='Lead reply: open with the status block in a ```yaml fence, keys Doing / Where / Needs-you (count) / Advice. Invoke the phase skill, do not only name it. Three checkpoints: brief out carries "Decisions in force" and "Earlier research" (brief-gate.sh); report in needs its section (report-gate.sh), and you open the evidence of each dropped candidate yourself; reply to the owner asks every open point through AskUserQuestion this turn, recommended option first, the recommendation also in Advice (lead-reply-check.sh). Ask only for a choice that is the owner'"'"'s; act on the rest of the asked task. The block opens every reply, one-word replies ("ok", "bedankt") included; terse or caveman voice does not drop it.'

TMP_H=$(mktemp -d)
export HOME="$TMP_H"
unset CLAUDE_CONFIG_DIR  # a real config dir would leak live peers in
bash "$AIKIT/bin/ai-kit-claim.sh" --session lead1 set role=lead >/dev/null
bash "$AIKIT/bin/ai-kit-claim.sh" --session build1 set role=build >/dev/null

fire() {
  # fire <session_id> <prompt> -> hook stdout
  python3 -c 'import json,sys; print(json.dumps({"session_id": sys.argv[1], "prompt": sys.argv[2]}))' "$1" "$2" |
    bash "$HOOK" 2>/dev/null || true
}

echo "=== lead-nudge: lead prompts ==="
# section: lead-nudge-fires
OUT=$(fire lead1 "wat is de status van de PR")
assert "lead + normal prompt prints the line" '[ "$OUT" = "$LINE" ]'
OUT=$(fire lead1 "ok")
assert "lead + one-word prompt prints the line" '[ "$OUT" = "$LINE" ]'
assert "rule says a terse voice keeps the block" 'grep -qF "terse replies included" "$AIKIT/standards/rules/session-coordination.mini.md"'
assert "nudge says terse voice keeps the block" '[[ "$OUT" == *"caveman voice does not drop it"* ]]'
assert "nudge names the yaml fence" '[[ "$OUT" == *'"'"'```yaml'"'"'* ]]'
OUT=$(fire lead1 "!git status")
assert "lead + shell escape is silent" '[ -z "$OUT" ]'
for p in "/ai:tdd" "<cross-session-message from=\"p\">x</cross-session-message>" "<agent-message from=\"b\">x</agent-message>" "<task-notification>x</task-notification>"; do
  OUT=$(fire lead1 "$p")
  assert "lead + skill, peer or relayed prompt nudges: ${p:0:20}" '[ "$OUT" = "$LINE" ]'
done

echo "=== lead-nudge: matches the rule ==="
# section: lead-nudge-rule
RULE="$AIKIT/standards/rules/session-coordination.mini.md"
KEYS="$(awk '/^[ \t]*```yaml/ {f=1; next} f && /^[ \t]*```/ {exit} f {sub(/^[ \t]*/, ""); sub(/:.*/, ""); print}' "$RULE")"
assert "rule template has the four status keys" '[ "$(tr "\n" " " <<<"$KEYS")" = "Doing Where Needs-you Advice " ]'
for key in $KEYS; do
  assert "nudge names status key $key" '[[ "$LINE" == *"$key"* ]]'
done
for cp in "brief out" "report in" "reply to the owner" "phase skill"; do
  assert "rule and nudge name checkpoint: $cp" 'grep -qF -- "$cp" "$RULE" && [[ "$LINE" == *"$cp"* ]]'
done
for hook in brief-gate.sh report-gate.sh lead-reply-check.sh; do
  assert "rule and nudge name hook $hook" 'grep -qF -- "$hook" "$RULE" && [[ "$LINE" == *"$hook"* ]]'
done
for phrase in "asked once" "stop re-asking" "/tmp/ak-" "never executes" 'model "sonnet"' "yourself (report-gate.sh)"; do
  assert "nudge no longer says: $phrase" '[[ "$LINE" != *"$phrase"* ]]'
done

echo "=== lead-nudge: not lead ==="
# section: lead-nudge-silent
OUT=$(fire build1 "wat is de status")
assert "role=build is silent" '[ -z "$OUT" ]'
OUT=$(fire noclaim "wat is de status")
assert "no claim is silent" '[ -z "$OUT" ]'

echo "=== lead-nudge: no role ==="
# section: lead-nudge-no-role
bash "$AIKIT/bin/ai-kit-claim.sh" --session norole1 set repo=demo >/dev/null
OUT=$(fire norole1 "wat is de status")
assert "no role, no live peers is silent" '[ -z "$OUT" ]'
mkdir -p "$TMP_H/.claude/sessions"
printf '{"pid":%s,"sessionId":"peer1","cwd":"/x","name":"peer","status":"idle","updatedAt":1}\n' $$ \
  > "$TMP_H/.claude/sessions/$$.json"
OUT=$(fire norole1 "jij bent lead")
assert "no role + live peer asks to register" '[[ "$OUT" == "No role in your ai-kit claim"*"set role="*"role=lead." ]]'
OUT=$(fire build1 "wat is de status")
assert "role=build stays silent with live peer" '[ -z "$OUT" ]'

echo "=== lead-nudge: re-points plugin-current after /reload-plugins ==="
# section: lead-nudge-plugin-current
CACHE="$TMP_H/.claude/plugins/cache/m/ai"
mkdir -p "$CACHE/1.0.0" "$CACHE/2.0.0/bin" "$CACHE/3.0.0"
cp -R "$AIKIT/bin/hooks" "$AIKIT/bin/lib" "$CACHE/2.0.0/bin/"
CACHE="$(cd "$CACHE" && pwd -P)"
PC="$TMP_H/.config/ai-kit/plugin-current"
mkdir -p "${PC%/*}" && ln -sfn "$CACHE/1.0.0" "$PC"
HOOK="$CACHE/2.0.0/bin/hooks/lead-nudge.sh" fire build1 "x" >/dev/null
assert "a newer plugin's hook re-points a stale plugin-current" '[ "$(readlink "$PC")" = "$CACHE/2.0.0" ]'
ln -sfn "$CACHE/3.0.0" "$PC"
HOOK="$CACHE/2.0.0/bin/hooks/lead-nudge.sh" fire build1 "x" >/dev/null
assert "an older plugin's hook leaves a newer plugin-current alone" '[ "$(readlink "$PC")" = "$CACHE/3.0.0" ]'
mkdir -p "$TMP_H/other/2.0.0" && ln -sfn "$TMP_H/other/2.0.0" "$PC"
HOOK="$CACHE/2.0.0/bin/hooks/lead-nudge.sh" fire build1 "x" >/dev/null
assert "the same version on another path does not flip plugin-current" '[ "$(readlink "$PC")" = "$TMP_H/other/2.0.0" ]'

echo "=== lead-nudge: failure safety ==="
# section: lead-nudge-safety
set +e
EMPTY_OUT=$(bash "$HOOK" </dev/null 2>&1)
EMPTY_RC=$?
STUB="$TMP_H/stub"
mkdir -p "$STUB"
for t in bash cat awk; do ln -s "$(command -v "$t")" "$STUB/$t"; done
NOTOOL_OUT=$(PATH="$STUB" bash "$HOOK" <<<'{"session_id":"lead1","prompt":"hi"}' 2>&1)
NOTOOL_RC=$?
set -e
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$EMPTY_OUT" ]'
assert "no jq or python3 exits 0 silent" '[ "$NOTOOL_RC" -eq 0 ] && [ -z "$NOTOOL_OUT" ]'
rm -rf "$TMP_H"

echo "=== lead-nudge: plugin delivery ==="
# section: lead-nudge-plugin
HOOKS_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "hooks.json registers lead-nudge on UserPromptSubmit" \
  'python3 -c "
import json
d = json.load(open(\"$HOOKS_JSON\"))
cmds = [h[\"command\"] for b in d[\"hooks\"][\"UserPromptSubmit\"] for h in b[\"hooks\"]]
assert \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/lead-nudge.sh\" in cmds, cmds
"'

print_summary_and_exit
