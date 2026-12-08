#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/commit-guard.sh"

fire() {
  jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}, cwd: "/tmp"}' |
    bash "$HOOK" | jq -r 'select(.hookSpecificOutput.permissionDecision == "deny") | .hookSpecificOutput.permissionDecisionReason' 2>/dev/null || true
}

echo "=== commit-guard: deny ==="
# section: commit-guard-deny
for c in "git commit -a" "git commit -am \"msg\"" "git commit --all -m x" "git commit -av -m x" \
  "git commit -va -m x" "git commit -m x -a" "cd x && git commit -am y" "git status; git commit -a -m y" \
  "git -C sub commit -am y" "git -c user.name=x commit -a -m y" "FOO=1 git commit -am y" \
  "if true; then git commit -a; fi" "/usr/bin/git commit -am y"; do
  OUT=$(fire "$c")
  assert "deny, names stage by path: $c" 'grep -qF "commit-guard:" <<<"$OUT" && grep -qF "Stage by path" <<<"$OUT"'
done
for c in "git commit --no-verify -m x" "git push --no-verify" "git push origin main --no-verify" \
  "git commit -n -m x" "git add a && git commit -m x --no-verify" "git -C sub push --no-verify origin" \
  "git merge --no-verify feature"; do
  OUT=$(fire "$c")
  assert "deny, names fixing the hook: $c" 'grep -qF "commit-guard:" <<<"$OUT" && grep -qF "Fix the failing hook" <<<"$OUT"'
done

echo "=== commit-guard: allow ==="
# section: commit-guard-allow
for c in "git commit -m \"msg\"" "git commit -m \"fix -a flag\"" "git commit -m 'skip --no-verify here'" \
  "git add -A" "git add src/a.ts && git commit -m x" "git commit --amend" "git commit --amend --no-edit" \
  "git log --all" "git branch -a" "git push origin main" "git push -n origin main" \
  "git commit -F msg.txt" "git commit -C HEAD" "git commit -ma" "git commit -m -a" \
  "cd x && git commit -m y" "ls -a && git commit -m y" "echo git commit -a" "grep -- --no-verify file" \
  "git commit -m x -- -a" "pnpm test" \
  "git commit -uno -m x" "git commit -uall -m x" "git commit -Sabc123 -m x" "git merge --no-ff feature"; do
  OUT=$(fire "$c")
  assert "allow: $c" '[ -z "$OUT" ]'
done
set +e
EMPTY_OUT=$(bash "$HOOK" </dev/null 2>&1)
EMPTY_RC=$?
set -e
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$EMPTY_OUT" ]'

echo "=== commit-guard: plugin delivery ==="
# section: commit-guard-plugin
assert "hooks.json registers commit-guard once, on PreToolUse matcher Bash" \
  'python3 -c "
import json
d = json.load(open(\"$AIKIT/workflow/hooks/hooks.json\"))
hits = [(ev, b[\"matcher\"]) for ev, bs in d[\"hooks\"].items() for b in bs for h in b[\"hooks\"]
        if h[\"command\"] == \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/commit-guard.sh\"]
assert hits == [(\"PreToolUse\", \"Bash\")], hits
"'
assert "hook file is executable" '[ -x "$AIKIT/workflow/bin/hooks/commit-guard.sh" ]'

print_summary_and_exit
