#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

# ADR-0015: the plugin ships every universal always-on rule pre-emitted in
# workflow/rules/, and a SessionStart hook keeps ~/.claude/rules/ai-kit
# pointing there. Everything below runs against a throwaway HOME.
SYNC="$AIKIT/bin/sync-plugin-rules.sh"
HOOK="$AIKIT/bin/hooks/global-rules-link.sh"
TOGGLE="$AIKIT/bin/ai-kit-no-global-rules.sh"
RULES="$AIKIT/workflow/rules"

echo "=== sync-plugin-rules: payload matches standards/rules ==="
# section: global-rules-payload
SYNC_CHECK=0; bash "$SYNC" --check >/dev/null 2>&1 || SYNC_CHECK=$?
assert "workflow/rules is in sync with standards/rules (--check exits 0)" '[ "$SYNC_CHECK" -eq 0 ]'
EXPECTED=$(grep -l '^universal: true' "$AIKIT"/standards/rules/*.mini.md "$AIKIT"/standards/rules/feedback/*.mini.md \
  | xargs grep -l '^default_mode: always-on' | wc -l | tr -d ' ')
ACTUAL=$(find "$RULES" -name '*.md' | wc -l | tr -d ' ')
assert "one file per universal always-on rule ($EXPECTED)" '[ "$ACTUAL" = "$EXPECTED" ]'
assert "on-demand universal rule is not in the payload" '[ ! -f "$RULES/code-audit.md" ]'
assert "non-universal stack rule is not in the payload" '[ ! -f "$RULES/laravel-conventions.md" ]'
assert "paths: frontmatter passes through" 'head -2 "$RULES/semver.md" | grep -q "^paths:"'
assert "pathless rule has no frontmatter" '! head -1 "$RULES/pre-write-discipline.md" | grep -q "^---"'
assert "header carries the description" 'head -4 "$RULES/pre-write-discipline.md" | grep -q "ai-kit global rule (ADR-0015): Four gates"'
assert "no ai-kit frontmatter keys leak" '! grep -l "^universal:\|^default_mode:\|^weight:" "$RULES"/*.md | grep -q .'
QF="$AIKIT/standards/rules/quality-floor.mini.md"
assert "quality-floor exists in at most 60 lines" '[ -f "$QF" ] && [ "$(wc -l < "$QF")" -le 60 ]'
assert "quality-floor is universal, always-on and path-scoped to code files" 'grep -qx "universal: true" "$QF" && grep -qx "default_mode: always-on" "$QF" && grep "^paths:" "$QF" | grep -qF "\"**/*.sh\"" && grep "^paths:" "$QF" | grep -qF "\"**/*.php\"" && grep "^paths:" "$QF" | grep -qF "\"**/*.ts\""'
assert "quality-floor is in the global payload with its code paths" '[ -f "$RULES/quality-floor.md" ] && head -2 "$RULES/quality-floor.md" | grep "^paths:" | grep -qF "\"**/*.sh\""'
assert "quality-floor states severity once" '[ "$(grep -c "is a Blocker unless" "$QF")" -eq 1 ]'
assert "quality-floor pins the Severity sentence" 'grep -qF "**Severity.** A failed check is a Blocker unless the diff or the report states a reason that the reviewer confirms in the code or the brief; then it is a Suggestion." "$QF"'
assert "quality-floor leaves room under the 60-line cap" '[ "$(grep -vc "^paths:" "$QF")" -le 57 ]'
assert "quality-floor has no duplicate one-caller item" '! grep -qF "One caller, one interface" "$QF"'
assert "quality-floor has a See also line" 'grep -q "^## See also" "$QF" && grep -A3 "^## See also" "$QF" | grep -q "code-audit"'

echo "=== sync-plugin-rules: root resolves the same via bin/ and workflow/bin/ ==="
# section: global-rules-sync-paths
TMP_S=$(mktemp -d)
mkdir -p "$TMP_S/workflow/bin" "$TMP_S/standards" "$TMP_S/workflow/standards"
cp -R "$AIKIT/workflow/bin/sync-plugin-rules.sh" "$AIKIT/workflow/bin/lib" "$TMP_S/workflow/bin/"
cp -R "$AIKIT/standards/rules" "$TMP_S/standards/"
cp -R "$AIKIT/standards/rules" "$TMP_S/workflow/standards/"
ln -s workflow/bin "$TMP_S/bin"
(cd "$TMP_S" && bash workflow/bin/sync-plugin-rules.sh >/dev/null 2>&1) || true
assert "called as workflow/bin/: no stray workflow/workflow" '[ ! -e "$TMP_S/workflow/workflow" ]'
assert "called as workflow/bin/: stamps workflow/rules" '[ -f "$TMP_S/workflow/rules/pre-write-discipline.md" ]'
rm -rf "$TMP_S/workflow/rules"
(cd "$TMP_S" && bash bin/sync-plugin-rules.sh >/dev/null 2>&1) || true
assert "called as bin/: stamps workflow/rules" '[ -f "$TMP_S/workflow/rules/pre-write-discipline.md" ]'
rm -rf "$TMP_S"

echo "=== global-rules-link hook ==="
# section: global-rules-hook
TMP_H=$(mktemp -d)
export HOME="$TMP_H"
LINK="$TMP_H/.claude/rules/ai-kit"
PAYLOAD='{"session_id":"s1","cwd":"/x","hook_event_name":"SessionStart","source":"startup"}'
OUT=$(bash "$HOOK" <<<"$PAYLOAD")
assert "hook is silent" '[ -z "$OUT" ]'
assert "hook links ~/.claude/rules/ai-kit at the payload" '[ "$(readlink "$LINK")" = "$RULES" ]'
assert "linked rules are readable through the link" '[ -f "$LINK/pre-write-discipline.md" ]'

for agent in builder designer reviewer verifier; do
  # shellcheck disable=SC2016  # the backticks are Markdown, not a command
  CMD="$(grep -o '`find [^`]*rules/ai-kit[^`]*`' "$AIKIT/workflow/agents/$agent.md" | tr -d '`')" || true
  LISTED="$(cd "$TMP_H" && bash -c "$CMD" | grep -c 'ai-kit global rule' || true)"
  assert "$agent's rule listing reaches every rule behind the link" '[ "$LISTED" = "$EXPECTED" ]'
done

ln -sfn "$TMP_H/gone-version/rules" "$LINK"
bash "$HOOK" <<<"$PAYLOAD"
assert "stale link (old plugin version) is re-pointed" '[ "$(readlink "$LINK")" = "$RULES" ]'

rm -f "$LINK"; mkdir -p "$LINK"; : > "$LINK/mine.md"
bash "$HOOK" <<<"$PAYLOAD"
assert "a real directory in the way is never clobbered" '[ ! -L "$LINK" ] && [ -f "$LINK/mine.md" ]'
rm -rf "$LINK"

echo "=== global-rules-link resolves the newest plugin cache ==="
# section: global-rules-newest-cache
H_C=$(mktemp -d)
CACHE="$H_C/cache/any-marketplace/ai"
LINK_C="$H_C/.claude/rules/ai-kit"
for v in 2.4.2 2.5.0 latest; do mkdir -p "$CACHE/$v/bin/hooks" "$CACHE/$v/rules"; done
cp "$HOOK" "$CACHE/2.4.2/bin/hooks/global-rules-link.sh"
HOME="$H_C" CLAUDE_PLUGIN_ROOT="$CACHE/2.4.2" bash "$CACHE/2.4.2/bin/hooks/global-rules-link.sh" <<<"$PAYLOAD"
assert "old plugin's hook links the newest cache version" '[ "$(readlink "$LINK_C")" = "$(cd "$CACHE/2.5.0/rules" && pwd -P)" ]'
rm -rf "${CACHE:?}"/* "$LINK_C"
mkdir -p "$H_C/plugin/bin/hooks" "$H_C/plugin/rules"
cp "$HOOK" "$H_C/plugin/bin/hooks/global-rules-link.sh"
HOME="$H_C" CLAUDE_PLUGIN_ROOT="$H_C/plugin" bash "$H_C/plugin/bin/hooks/global-rules-link.sh" <<<"$PAYLOAD"
assert "empty cache falls back to the running plugin's rules" '[ "$(readlink "$LINK_C")" = "$(cd "$H_C/plugin/rules" && pwd -P)" ]'
rm -rf "$H_C"
assert "hooks.json registers global-rules-link on SessionEnd" 'jq -e ".hooks.SessionEnd[].hooks[].command | select(. == \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/global-rules-link.sh\")" "$AIKIT/workflow/hooks/hooks.json" >/dev/null'

echo "=== opt-out toggle ==="
# section: global-rules-optout
bash "$HOOK" <<<"$PAYLOAD"
bash "$TOGGLE" on >/dev/null
assert "toggle on writes the marker" '[ -f "$TMP_H/.config/ai-kit/no-global-rules" ]'
assert "toggle on removes the link" '[ ! -e "$LINK" ]'
bash "$HOOK" <<<"$PAYLOAD"
assert "hook respects the opt-out" '[ ! -e "$LINK" ]'
bash "$TOGGLE" off >/dev/null
bash "$HOOK" <<<"$PAYLOAD"
assert "toggle off: next hook run restores the link" '[ "$(readlink "$LINK")" = "$RULES" ]'

echo "=== doctor reports the link ==="
# section: global-rules-doctor
DOCTOR="$AIKIT/bin/ai-kit-doctor.sh"
P="$TMP_H/proj"; mkdir -p "$P/.claude"
doctor_line() { AI_KIT_ROOT="$AIKIT" bash "$DOCTOR" "$P" 2>&1 | grep -i "global rules" || true; }
bash "$HOOK" <<<"$PAYLOAD"
assert "doctor: no global channel → info, not warn" 'doctor_line | grep -q "^  info .*no global channel"'
mkdir -p "$TMP_H/.claude/plugins/cache/yusufkaracaburun/ai"   # plugin installed = global channel
assert "doctor: linked → ok with rule count" 'doctor_line | grep -qE "^  ok .*global rules linked.*\($EXPECTED rules"'
rm -f "$LINK"
assert "doctor: missing → warn" 'doctor_line | grep -q "^  warn .*missing"'
mkdir -p "$TMP_H/.config/ai-kit"
: > "$TMP_H/.config/ai-kit/no-globals"   # the skill-symlink opt-out must not hide the rules check
assert "doctor: still reported under the no-globals opt-out" 'doctor_line | grep -q "^  warn .*missing"'
rm -f "$TMP_H/.config/ai-kit/no-globals"
DOCTOR_PO="$(AI_KIT_ROOT="$AIKIT" bash "$DOCTOR" "$P" --project-only 2>&1 | grep -ci "global rules" || true)"
assert "doctor: --project-only skips the check" '[ "$DOCTOR_PO" = "0" ]'
printf '{"ai_kit_version":"1.94.0","branches":{"setup_mode":"project-only"}}\n' > "$P/.ai-kit-setup"
assert "doctor: a legacy project-only marker does not hide it (host loads the rules there too)" 'doctor_line | grep -q "^  warn .*missing"'
rm -f "$P/.ai-kit-setup"
FAKE_CACHE="$TMP_H/.claude/plugins/cache/yusufkaracaburun/ai"
mkdir -p "$FAKE_CACHE/2.4.2/rules" "$FAKE_CACHE/2.5.0/rules"
: > "$FAKE_CACHE/2.5.0/rules/r.md"
ln -sfn "$FAKE_CACHE/2.5.0/rules" "$LINK"
assert "doctor: link at a sibling cache version passes (rollback leaves a newer dir)" \
  'AI_KIT_ROOT="$FAKE_CACHE/2.4.2" bash "$DOCTOR" "$P" 2>&1 | grep -qE "^  ok .*global rules linked"'
rm -rf "${FAKE_CACHE:?}"/*
bash "$HOOK" <<<"$PAYLOAD"
bash "$TOGGLE" on >/dev/null
assert "doctor: opt-out marker → info" 'doctor_line | grep -q "^  info .*opted out"'
bash "$TOGGLE" off >/dev/null

echo "=== context-lean names the global set ==="
# section: global-rules-context-lean
bash "$HOOK" <<<"$PAYLOAD"
printf '# p\n' > "$P/CLAUDE.md"
LEAN_OUT="$(bash "$AIKIT/bin/ai-kit-context-lean.sh" "$P" 2>&1 || true)"
assert "context-lean prints one note for the global rules" 'echo "$LEAN_OUT" | grep -q "^note: [0-9]* global ai-kit rule(s), [0-9]* words"'

rm -rf "$TMP_H"
print_summary_and_exit
