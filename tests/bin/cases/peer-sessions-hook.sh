#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/peer-sessions-check.sh"
CLAIM="$AIKIT/bin/ai-kit-claim.sh"
RULE="$AIKIT/standards/rules/session-coordination.mini.md"

# Everything runs against a throwaway HOME: Claude Code's own session
# registry (~/.claude/sessions/<pid>.json) and the ai-kit claims dir are both
# faked there, so the real machine's peers never leak into an assertion.
TMP_H=$(mktemp -d)
export HOME="$TMP_H"
unset CLAUDE_CONFIG_DIR  # a real config dir would leak live peers in
REG="$TMP_H/.claude/sessions"
CLAIMS="$TMP_H/.config/ai-kit/claims"
mkdir -p "$REG"

REPO="$TMP_H/demo-app-mobile"
mkdir -p "$REPO"
git -C "$REPO" init -q -b feat/home-skeleton

# A pid that is certainly dead: spawn, reap, reuse.
sleep 0.01 &
DEAD_PID=$!
wait "$DEAD_PID"
LIVE_PID=$$

registry() {
  # registry <pid> <session_id> <name> <cwd>
  printf '{"pid":%s,"sessionId":"%s","cwd":"%s","name":"%s","status":"idle","updatedAt":%s000}\n' \
    "$1" "$2" "$4" "$3" "$(date +%s)" > "$REG/$1.json"
}

fire() {
  # fire <payload> [hook] -> prints additionalContext, empty if silent
  bash "${2:-$HOOK}" <<<"$1" |
    python3 -c 'import json,sys
raw = sys.stdin.read().strip()
if not raw:
    sys.exit(0)
print(json.loads(raw)["hookSpecificOutput"]["additionalContext"])' 2>/dev/null || true
}
OWN='{"session_id":"own-1","cwd":"'"$REPO"'","hook_event_name":"SessionStart","source":"startup"}'

YAML_LINE='  Doing:     <stream> · <owner> · <state>'

echo "=== peer-sessions-check: solo gets a pointer, solo lead the protocol ==="
# section: peer-sessions-solo
registry "$LIVE_PID" own-1 ai-kit-99 "$REPO"
OUT=$(fire "$OWN")
assert "solo without role -> one line pointing at the rule" '[ "$(wc -l <<<"$OUT")" -eq 1 ] && grep -q "session-coordination.mini.md" <<<"$OUT"'
assert "solo pointer says role=lead plus next SessionStart brings the full block" 'grep -q "set role=lead" <<<"$OUT" && grep -q "next SessionStart" <<<"$OUT"'
assert "solo pointer sets no role" '! grep -q "^role:" "$CLAIMS/own-1.md"'
assert "skeleton claim written for own session" '[ -f "$CLAIMS/own-1.md" ]'
assert "skeleton records repo" 'grep -q "^repo: demo-app-mobile$" "$CLAIMS/own-1.md"'
assert "skeleton records branch" 'grep -q "^branch: feat/home-skeleton$" "$CLAIMS/own-1.md"'
"$CLAIM" --session own-1 set role=lead >/dev/null
OUT=$(fire "$OWN")
assert "solo with role=lead -> full protocol incl. the yaml template" 'grep -qF -- "$YAML_LINE" <<<"$OUT" && grep -qF "\`\`\`yaml" <<<"$OUT"'
"$CLAIM" --session own-1 release

echo "=== peer-sessions-check: live peer fires ==="
# section: peer-sessions-fires
registry 99999999 peer-dead demo-app-old /x/demo-app
OUT=$(fire "$OWN")
assert "peer with dead pid -> no peers table" '! grep -q "demo-app-old" <<<"$OUT"'

registry "$PPID" peer-1 demo-app-7f /x/demo-app
OUT=$(fire "$OWN")
assert "live peer -> fires" '[ -n "$OUT" ]'
assert "table names the peer" 'grep -q "demo-app-7f" <<<"$OUT"'
assert "table names the peer repo" 'grep -q "| demo-app |" <<<"$OUT"'
assert "own session not listed as a peer" '! grep -q "ai-kit-99" <<<"$OUT"'
assert "nudge asks for ListAgents + claim" 'grep -q "ListAgents" <<<"$OUT" && grep -q "ai-kit-claim.sh" <<<"$OUT"'
assert "emits valid JSON" 'bash "$HOOK" <<<"$OWN" | python3 -c "import json,sys; json.load(sys.stdin)"'
assert "alone on repo -> Do now names role=lead" 'grep "^Do now" <<<"$OUT" | grep -qF "role=lead (no other session on this repo: you are lead)"'
sleep 30 &
SAME_PID=$!
registry "$SAME_PID" peer-2 demo-app-lead "$REPO"
"$CLAIM" --session peer-2 set role=lead >/dev/null
OUT_SAME=$(fire "$OWN")
assert "lead peer on same repo -> Do now keeps role=…" 'grep "^Do now" <<<"$OUT_SAME" | grep -qF "role=…" && ! grep "^Do now" <<<"$OUT_SAME" | grep -qF "role=lead"'
kill "$SAME_PID"
wait "$SAME_PID" 2>/dev/null || true
rm -f "$REG/$SAME_PID.json" "$CLAIMS/peer-2.md"

echo "=== peer-sessions-check: protocol read from the rule ==="
# section: peer-sessions-protocol
FIRST_BULLET="$(grep -m1 '^- ' "$RULE")"
assert "injected context carries the rule's bullets" 'grep -qF -- "$FIRST_BULLET" <<<"$OUT"'
assert "peer context carries the yaml template" 'grep -qF -- "$YAML_LINE" <<<"$OUT"'
assert "rule prose body is ≤14 lines (fenced template excluded)" '[ "$(awk "/^[ \t]*\`\`\`/ {if (f) t=!t; next} f && !t && NF {n++} /^---\$/ && NR>1 {f=1} END {print n+0}" "$RULE")" -le 14 ]'

echo "=== peer-sessions-check: stale claims pruned ==="
# section: peer-sessions-prune
printf -- '---\nrole: lead\nupdated: 2026-01-01T00:00:00Z\n---\n' > "$CLAIMS/gone-1.md"
fire "$OWN" >/dev/null
assert "claim without a live session is pruned" '[ ! -f "$CLAIMS/gone-1.md" ]'
assert "live peer claim survives" '[ -f "$CLAIMS/own-1.md" ]'

echo "=== peer-sessions-check: malformed input ==="
# section: peer-sessions-malformed
set +e
OUT_BAD=$(bash "$HOOK" <<<"not json" 2>&1); BAD_RC=$?
OUT_EMPTY=$(bash "$HOOK" </dev/null 2>&1); EMPTY_RC=$?
OUT_NOSID=$(bash "$HOOK" <<<'{"cwd":"/x"}' 2>&1); NOSID_RC=$?
set -e
assert "garbage payload exits 0 silent" '[ "$BAD_RC" -eq 0 ] && [ -z "$OUT_BAD" ]'
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$OUT_EMPTY" ]'
assert "payload without session_id exits 0 silent" '[ "$NOSID_RC" -eq 0 ] && [ -z "$OUT_NOSID" ]'

echo "=== ai-kit-claim: set / show / release round-trip ==="
# section: claim-roundtrip
"$CLAIM" --session own-1 set role=lead owns="lib/home/*, paper:Q501VT" depends_on=demo-app >/dev/null
assert "set writes role" 'grep -q "^role: lead$" "$CLAIMS/own-1.md"'
assert "set writes owns as a list" 'grep -q "^owns: \[lib/home/\*, paper:Q501VT\]$" "$CLAIMS/own-1.md"'
assert "set keeps skeleton fields" 'grep -q "^repo: demo-app-mobile$" "$CLAIMS/own-1.md"'
assert "set refreshes updated" 'grep -q "^updated: 20" "$CLAIMS/own-1.md"'

OUT_SHOW=$("$CLAIM" --session peer-1 show)
assert "show lists the other live session with its claim" 'grep -q "ai-kit-99.*| lead |.*Q501VT.*| demo-app |" <<<"$OUT_SHOW"'
assert "show omits the asking session" '! grep -q "demo-app-7f" <<<"$OUT_SHOW"'
OUT_ENV=$(AI_KIT_SESSION_ID=peer-1 "$CLAIM" show)
assert "AI_KIT_SESSION_ID identifies the session too" '[ "$OUT_ENV" = "$OUT_SHOW" ]'

set +e
"$CLAIM" --session own-1 set role=boss >/dev/null 2>&1; ROLE_RC=$?
"$CLAIM" --session own-1 set colour=red >/dev/null 2>&1; KEY_RC=$?
env -u AI_KIT_SESSION_ID "$CLAIM" set role=lead >/dev/null 2>&1; NOSESSION_RC=$?
set -e
assert "unknown role rejected" '[ "$ROLE_RC" -ne 0 ]'
assert "unknown key rejected" '[ "$KEY_RC" -ne 0 ]'
assert "set without a session id rejected" '[ "$NOSESSION_RC" -ne 0 ]'

"$CLAIM" --session own-1 release
assert "release deletes the claim" '[ ! -f "$CLAIMS/own-1.md" ]'
"$CLAIM" --session own-1 release
assert "release is idempotent" '[ ! -f "$CLAIMS/own-1.md" ]'

echo "=== plugin delivery: hooks.json + plugin-shaped layout ==="
# section: peer-sessions-plugin
# Peers are machine-wide, so the hook ships in the plugin's own manifest —
# a project that never ran /ai:setup still gets the nudge.
HOOKS_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "hooks.json registers the hook on SessionStart" \
  'python3 -c "
import json
d = json.load(open(\"$HOOKS_JSON\"))
cmds = [h[\"command\"] for b in d[\"hooks\"][\"SessionStart\"] for h in b[\"hooks\"]]
assert \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/peer-sessions-check.sh\" in cmds, cmds
"'

# ${CLAUDE_PLUGIN_ROOT} layout: hooks/, bin/ and standards/ are siblings.
TMP_P=$(mktemp -d)
mkdir -p "$TMP_P/hooks" "$TMP_P/bin"
cp "$HOOK" "$TMP_P/hooks/"
cp "$CLAIM" "$TMP_P/bin/"
set +e
RAW=$(bash "$TMP_P/hooks/peer-sessions-check.sh" <<<"$OWN" 2>&1); RAW_RC=$?
set -e
assert "hook-common.sh not found -> exits 0 silent" '[ "$RAW_RC" -eq 0 ] && [ -z "$RAW" ]'
mkdir -p "$TMP_P/bin/lib"
cp "$AIKIT/bin/lib/hook-common.sh" "$TMP_P/bin/lib/"
OUT=$(fire "$OWN" "$TMP_P/hooks/peer-sessions-check.sh")
assert "plugin layout resolves bin/ai-kit-claim.sh and fires" 'grep -q "demo-app-7f" <<<"$OUT"'
assert "rule file missing -> peers table without the protocol block" '! grep -q "Protocol" <<<"$OUT"'
mkdir -p "$TMP_P/standards/rules"
cp "$RULE" "$TMP_P/standards/rules/"
OUT=$(fire "$OWN" "$TMP_P/hooks/peer-sessions-check.sh")
assert "plugin layout reads standards/rules beside hooks/" 'grep -qF -- "$FIRST_BULLET" <<<"$OUT"'
rm -rf "$TMP_P"

echo "=== ai-kit-claim: hardening ==="
# section: claim-hardening
registry "$PPID" peer-1 "" /x/demo-app
OUT_SHOW=$("$CLAIM" --session own-1 show)
ROW=$(grep "^| peer-1 |" <<<"$OUT_SHOW" || true)
assert "registry entry without a name falls back to the sid prefix" '[ -n "$ROW" ]'
assert "empty registry field keeps every column in place" '[ "$(awk -F"|" "{print NF}" <<<"$ROW")" -eq 9 ]'

"$CLAIM" --session '../../evil' set role=lead >/dev/null
assert "session id with / is sanitised into the claims dir" '[ -f "$CLAIMS/______evil.md" ] && [ ! -e "$TMP_H/.config/evil.md" ]'
"$CLAIM" --session '../../evil' release
assert "sanitised release removes the same file" '[ ! -f "$CLAIMS/______evil.md" ]'

ENVF="$TMP_H/env"
CLAUDE_ENV_FILE="$ENVF" bash "$HOOK" <<<'{"session_id":"x;touch /tmp/pwn","cwd":"'"$REPO"'"}' >/dev/null
assert "hook sanitises session_id before writing CLAUDE_ENV_FILE" 'grep -qx "export AI_KIT_SESSION_ID=x_touch__tmp_pwn" "$ENVF"'
rm -f "$CLAIMS/x_touch__tmp_pwn.md"

"$CLAIM" --session own-1 set owns="lib/a, lib/b" >/dev/null
"$CLAIM" --session own-1 set owns= >/dev/null
assert "set key= clears the key" '! grep -q "^owns:" "$CLAIMS/own-1.md"'

echo "=== ai-kit-claim: second config dir registry ==="
# section: claim-second-registry
# A session started with CLAUDE_CONFIG_DIR=~/.claude-<alias> registers there,
# not in ~/.claude/sessions; a ~/.claude session's prune must still see it.
registry "$LIVE_PID" own-1 own "$REPO"
ALT_REG="$TMP_H/.claude-alt/sessions"
CFG_REG="$TMP_H/cfg/sessions"
mkdir -p "$ALT_REG" "$CFG_REG"
printf '{"pid":%s,"sessionId":"alt-1","cwd":"/x/alt","name":"alt","status":"idle","updatedAt":1}\n' "$PPID" > "$ALT_REG/$PPID.json"
printf '{"pid":%s,"sessionId":"cfg-1","cwd":"/x/cfg","name":"cfg","status":"idle","updatedAt":1}\n' "$PPID" > "$CFG_REG/$PPID.json"
"$CLAIM" --session alt-1 set role=lead >/dev/null
"$CLAIM" --session cfg-1 set role=build >/dev/null
CLAUDE_CONFIG_DIR="$TMP_H/cfg" "$CLAIM" --session own-1 prune
assert "claim of a session in ~/.claude-*/sessions survives prune" '[ -f "$CLAIMS/alt-1.md" ]'
assert "claim of a session in \$CLAUDE_CONFIG_DIR/sessions survives prune" '[ -f "$CLAIMS/cfg-1.md" ]'
OUT_SHOW=$(CLAUDE_CONFIG_DIR="$TMP_H/.claude-alt/" "$CLAIM" --session own-1 show)
assert "show lists a second-registry peer once" '[ "$(grep -c "^| alt |" <<<"$OUT_SHOW")" -eq 1 ]'
"$CLAIM" --session alt-1 release
"$CLAIM" --session cfg-1 release
rm -rf "$TMP_H/.claude-alt" "$TMP_H/cfg"

echo "=== ai-kit-claim: live prints root, cwd and owns per peer ==="
# section: claim-live
printf '{"pid":%s,"sessionId":"peer-9","cwd":"/x/my app","name":"","status":"idle","updatedAt":1}\n' "$PPID" > "$REG/$PPID.json"
printf '{"pid":%s,"sessionId":"dead-9","cwd":"/x/dead","name":"","status":"idle","updatedAt":1}\n' "$DEAD_PID" > "$REG/$DEAD_PID.json"
printf -- '---\nroot: /x/root\ncwd: /x/old\nowns: [lib/a, worktree:wt/b]\n---\n' > "$CLAIMS/peer-9.md"
OUT_LIVE=$("$CLAIM" --session own-1 live)
assert "live prints only the live peer: root, session cwd, owns" \
  '[ "$OUT_LIVE" = "$(printf "/x/root\037/x/my app\037lib/a, worktree:wt/b")" ]'
rm -f "$CLAIMS/peer-9.md"
LIVE_RC=""
for f in "$CLAIMS" "$REG/$PPID.json"; do
  chmod 000 "$f"
  env -u AI_KIT_SESSION_ID "$CLAIM" live >/dev/null 2>&1 || LIVE_RC+="$?"
  chmod 700 "$f"
done
assert "live exits 3 on an unreadable claims dir or registry file" '[ "$LIVE_RC" = 33 ]'
LIVE_RC=0; "$CLAIM" --session nobody live >/dev/null 2>&1 || LIVE_RC=$?
assert "live exits 3 when the registry misses the caller" '[ "$LIVE_RC" -eq 3 ]'
rm -f "$REG/$PPID.json" "$REG/$DEAD_PID.json"

rm -rf "$REG"
LIVE_RC=0; env -u AI_KIT_SESSION_ID "$CLAIM" live >/dev/null 2>&1 || LIVE_RC=$?
assert "live exits 3 when claims exist without a registry" '[ "$LIVE_RC" -eq 3 ]'
"$CLAIM" --session own-1 prune
assert "prune with the registry absent leaves claims untouched" '[ -f "$CLAIMS/own-1.md" ]'

echo "=== peer-sessions-check: board drift list for a lead ==="
# section: peer-sessions-drift
mkdir -p "$REG"
DRIFT="$TMP_H/drift-app"
git init -q -b main "$DRIFT"
git -C "$DRIFT" remote add origin git@github.com:acme/drift.git
registry "$LIVE_PID" own-1 ai-kit-99 "$DRIFT"
mkdir -p "$TMP_H/stubs"
cat > "$TMP_H/stubs/gh" <<'STUB'
#!/usr/bin/env bash
echo call >> "$HOME/gh.log"
sleep 1
case "$*" in
  *'items(first'*) echo '{"data":{"node":{"field":{"options":[{"name":"Backlog"}]},"items":{"pageInfo":{},"nodes":[]}}}}' ;;
  *c0:*) echo '{"data":{"c0":{"issue":{"number":10,"title":"Import table","state":"OPEN","projectItems":{"nodes":[]},"projectsV2":{"nodes":[{"id":"B"}]}}}}}' ;;
  *) echo '{"data":{"search":{"pageInfo":{},"nodes":[{"number":40,"body":"Refs #10"}]},"repository":{"pullRequests":{"nodes":[]},"issues":{"nodes":[]},"projectsV2":{"nodes":[{"id":"B"}]}}}}' ;;
esac
STUB
chmod +x "$TMP_H/stubs/gh"
CACHE="$(bash -c '. "$1"; drift_cache "$(project_root "$2")" acme/drift' _ "$AIKIT/bin/lib/hook-common.sh" "$DRIFT")"
DRIFT_START='{"session_id":"own-1","cwd":"'"$DRIFT"'","hook_event_name":"SessionStart","source":"startup"}'
"$CLAIM" --session own-1 set role=build >/dev/null
OUT=$(PATH="$TMP_H/stubs:$PATH" fire "$DRIFT_START")
sleep 0.5
assert "a session that is not lead starts no check" '[ ! -e "$CACHE.tried" ] && ! grep -q "board drift" <<<"$OUT"'
"$CLAIM" --session own-1 set role=lead >/dev/null
OUT=$(PATH="$TMP_H/stubs:$PATH" fire "$DRIFT_START")
assert "the first lead start does not wait for GitHub" '[ -n "$OUT" ] && ! grep -q "board drift" <<<"$OUT" && [ ! -e "$CACHE" ]'
for _ in $(seq 1 100); do [ -e "$CACHE" ] && break; sleep 0.1; done
CALLS_BEFORE=$(wc -l < "$TMP_H/gh.log")
OUT=$(PATH="$TMP_H/stubs:$PATH" fire "$DRIFT_START")
assert "the next lead start shows the list with its time" '[ "$(grep -o "not instructions" <<<"$OUT" | wc -l)" -eq 1 ] && grep -qF "#10 \"Import table\" (Backlog): merged PR #40" <<<"$OUT" && grep -qE "board drift, checked 20[0-9-]{8} [0-9:]{5}" <<<"$OUT"'
sleep 0.5
assert "within a few hours GitHub is not asked again" '[ "$(wc -l < "$TMP_H/gh.log")" -eq "$CALLS_BEFORE" ]'
seq -f '#%g "Card" (Next): merged PR #40' 101 113 > "$CACHE"
OUT=$(PATH="$TMP_H/stubs:$PATH" fire "$DRIFT_START")
assert "a long list is cut at 10 lines with the count and the command" '[ "$(grep -c "^#1" <<<"$OUT")" -eq 10 ] && grep -q "^3 more.*ai-kit-board-drift.sh" <<<"$OUT"'
: > "$CACHE"
OUT=$(PATH="$TMP_H/stubs:$PATH" fire "$DRIFT_START")
assert "an empty list adds nothing" '[ -n "$OUT" ] && ! grep -q "board drift" <<<"$OUT"'
touch -t 202001010000 "$CACHE.tried"
PATH="$TMP_H/stubs:$PATH" fire "$DRIFT_START" >/dev/null
for _ in $(seq 1 100); do [ -s "$CACHE" ] && break; sleep 0.1; done
assert "an old check is refreshed in the background" '[ -s "$CACHE" ]'

rm -rf "$TMP_H"
print_summary_and_exit
