#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/search-delegation-check.sh"

# The hook must fire on wide sweeps and stay silent on narrow ones. If it fired
# on every Grep it would inject more context than it saves — that distinction is
# the whole point, so it is what these cases pin down.
fire() {
  # fire <project_dir> <payload_json> -> prints additionalContext, empty if silent
  CLAUDE_PROJECT_DIR="$1" bash "$HOOK" <<<"$2" |
    python3 -c 'import json,sys
raw = sys.stdin.read().strip()
if not raw:
    sys.exit(0)
print(json.loads(raw)["hookSpecificOutput"]["additionalContext"])' 2>/dev/null || true
}

echo "=== search-delegation-check: wide vs narrow ==="
# section: search-delegation-check
TMP_H=$(mktemp -d)
# Older markers carry no search_delegation_hook field; the hook fires for them.
echo '{"branches": {}}' > "$TMP_H/.ai-kit-setup"

OUT=$(fire "$TMP_H" '{"tool_name":"Bash","tool_input":{"command":"grep -r foo ."}}')
assert "bash grep fires" '[ -n "$OUT" ]'

OUT=$(fire "$TMP_H" '{"tool_name":"Bash","tool_input":{"command":"rg pattern"}}')
assert "bash rg fires" '[ -n "$OUT" ]'

for c in "echo x | grep y" "grep -c foo path/file.md" "grep -nE 'a|b' wrangler.jsonc"; do
  OUT=$(fire "$TMP_H" "$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$c")")
  assert "non-recursive grep silent: $c" '[ -z "$OUT" ]'
done

for c in "grep -rn foo src/" "grep -Rin foo ."; do
  OUT=$(fire "$TMP_H" "$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]}}))' "$c")")
  assert "sweep fires: $c" '[ -n "$OUT" ]'
done

bash_fire() { fire "$TMP_H" "$(jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}}')"; }
for c in "git log --flag x" "echo back again" "echo 'use rg here'" 'git commit -m "find the ag word; rg x"' \
  $'cat <<EOF\nrg pattern\nfind .\ngrep -r x .\nEOF' "command -v rg" "echo grep -r foo" "cat docs/ack notes" \
  "gh issue create --title x --body 'use \`rg\` here'" "git commit -m 'docs: say \`rg foo\` is slow'" \
  'git commit -m "docs: say \`find\` is slow"' $'cat <<\'EOF\'\nUse `rg` or `find`\nEOF'; do
  OUT=$(bash_fire "$c")
  assert "no search command, silent: ${c//$'\n'/ }" '[ -z "$OUT" ]'
done
for c in "ls; find . -name x" "cd src && ag foo" 'x=$(fd foo)' 'x=`rg foo`' 'echo `rg foo`' "X=1 timeout 5 /usr/bin/rg foo" $'ls\nack foo' "ls | xargs grep -rn foo"; do
  OUT=$(bash_fire "$c")
  assert "a search command in the call fires: ${c//$'\n'/ }" '[ -n "$OUT" ]'
done

OUT=$(fire "$TMP_H" '{"tool_name":"Bash","tool_input":{"command":"ls -la"}}')
assert "bash ls silent" '[ -z "$OUT" ]'

OUT=$(fire "$TMP_H" '{"tool_name":"Grep","tool_input":{"pattern":"x"}}')
assert "Grep without path fires (wide sweep)" '[ -n "$OUT" ]'

OUT=$(fire "$TMP_H" '{"tool_name":"Grep","tool_input":{"pattern":"x","path":"src/auth"}}')
assert "Grep with path is silent (already scoped)" '[ -z "$OUT" ]'

OUT=$(fire "$TMP_H" '{"tool_name":"Glob","tool_input":{"pattern":"**/*.ts"}}')
assert "Glob without path fires" '[ -n "$OUT" ]'

OUT=$(fire "$TMP_H" '{"tool_name":"Grep","agent_id":"x","tool_input":{"pattern":"x"}}')
assert "inside a subagent (agent_id set) is silent" '[ -z "$OUT" ]'

set +e
bash "$HOOK" </dev/null >/dev/null 2>&1
EMPTY_RC=$?
set -e
assert "empty payload exits clean" '[ "$EMPTY_RC" -eq 0 ]'

echo "=== search-delegation-check: message switches on graphify ==="
OUT=$(fire "$TMP_H" '{"tool_name":"Grep","tool_input":{"pattern":"x"}}')
assert "no graph -> delegate-to-subagent message" 'grep -q "sub-agent" <<<"$OUT"'

mkdir -p "$TMP_H/graphify-out"
echo '{}' > "$TMP_H/graphify-out/graph.json"
OUT=$(fire "$TMP_H" '{"tool_name":"Grep","tool_input":{"pattern":"x"}}')
assert "graph present -> graphify message" 'grep -q "graphify query" <<<"$OUT"'
rm -rf "$TMP_H"

echo "=== search-delegation-check: hint once per session ==="
GH=$(mktemp -d)
echo '{"branches": {}}' > "$GH/.ai-kit-setup"
mkdir -p "$GH/graphify-out"
echo '{}' > "$GH/graphify-out/graph.json"
GTMP=$(mktemp -d)
gfire() {
  # gfire <session_id> <command> -> additionalContext or empty
  TMPDIR="$GTMP" fire "$GH" "$(python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","session_id":sys.argv[1],"tool_input":{"command":sys.argv[2]}}))' "$1" "$2")"
}
OUT=$(gfire s1 "jq . x.json")
assert "non-search command gets no graphify hint" '! grep -q "graphify query" <<<"$OUT"'
gfire s1 "git commit -m 'docs: say \`find\` is slow'" >/dev/null
OUT=$(gfire s1 "grep -rn foo .")
assert "first sweep in session gets graphify hint, also after prose that names a search tool" 'grep -q "graphify query" <<<"$OUT"'
OUT=$(gfire s1 "grep -rn foo .")
assert "second sweep in same session gets no graphify hint" '! grep -q "graphify query" <<<"$OUT"'
OUT=$(gfire s2 "grep -rn foo .")
assert "new session gets graphify hint again" 'grep -q "graphify query" <<<"$OUT"'
mv "$GH/graphify-out" "$GH/graph-off"
OUT=$(gfire s3 "grep -rn foo .")
assert "without a graph the first sweep in a session gets the hint" 'grep -q "sub-agent" <<<"$OUT"'
OUT=$(gfire s3 "find . -name x")
assert "without a graph the second sweep in that session gets none" '[ -z "$OUT" ]'
mv "$GH/graph-off" "$GH/graphify-out"
GOUT=$(mktemp -d)
mkdir -p "$GOUT/tmp/ai-kit-search-hint-x"
TMPDIR="$GOUT/tmp" fire "$GH" '{"tool_name":"Bash","session_id":"x/../../escaped","tool_input":{"command":"grep -rn foo ."}}' >/dev/null
assert "session_id with ../ writes no file outside TMPDIR" '[ ! -e "$GOUT/escaped" ]'
rm -rf "$GH" "$GTMP" "$GOUT"

echo "=== search-delegation-check: marker gate ==="
# section: search-delegation-gate
SWEEP='{"tool_name":"Grep","tool_input":{"pattern":"x"}}'
NOMARK=$(mktemp -d)
OUT=$(fire "$NOMARK" "$SWEEP")
assert "silent without .ai-kit-setup" '[ -z "$OUT" ]'
SKIP=$(mktemp -d)
"$AIKIT/bin/write-setup-marker.sh" "$SKIP" --search-delegation-hook=skipped >/dev/null
OUT=$(fire "$SKIP" "$SWEEP")
assert "silent when marker says skipped" '[ -z "$OUT" ]'

echo "=== search-delegation-check: plugin delivery ==="
# section: search-delegation-plugin
assert "hooks.json registers search-delegation on PreToolUse(Bash|Grep|Glob)" \
  'python3 -c "
import json
d = json.load(open(\"$AIKIT/workflow/hooks/hooks.json\"))
b = [b for b in d[\"hooks\"][\"PreToolUse\"] if any(h[\"command\"] == \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/search-delegation-check.sh\" for h in b[\"hooks\"])]
assert len(b) == 1 and b[0][\"matcher\"] == \"Bash|Grep|Glob\", b
"'
rm -rf "$NOMARK" "$SKIP"

print_summary_and_exit
