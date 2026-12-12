#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

NESTED="$AIKIT/bin/ai-kit-nested-config.sh"
HYG="$AIKIT/bin/ai-kit-hygiene.sh"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/aikit-nested-config.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

echo "=== ai-kit-nested-config: agent config below the repo root ==="
# section: ai-kit-nested-config

# Clean repo: root config only → no finding, exit 0.
mkdir -p "$TMP/clean/.claude/rules" "$TMP/clean/.claude/skills/foo" "$TMP/clean/src"
echo "x" > "$TMP/clean/.claude/rules/a.md"
echo "{}" > "$TMP/clean/.ai-kit-setup"
OUT_CLEAN="$("$NESTED" "$TMP/clean" 2>&1)" && RC_CLEAN=0 || RC_CLEAN=$?
assert "nested-config exits 0 on a clean repo" '[ "$RC_CLEAN" -eq 0 ]'
assert "nested-config prints no WARN on a clean repo" '! grep -q "WARN" <<< "$OUT_CLEAN"'

# Nested rules: 3 files, 2 without paths:.
R="$TMP/nested/apps/api/.claude/rules"
mkdir -p "$R" "$TMP/nested/apps/web/.claude/skills/deploy" "$TMP/nested/apps/web/.claude/skills/seed"
printf -- '---\npaths:\n  - "src/**"\n---\nbody\n' > "$R/scoped.md"
printf -- '---\ndescription: x\n---\nbody\n' > "$R/one.md"
echo "body" > "$R/two.md"
echo "{}" > "$TMP/nested/.ai-kit-setup"
echo "{}" > "$TMP/nested/apps/api/.ai-kit-setup"
OUT="$("$NESTED" "$TMP/nested" 2>&1)" && RC=0 || RC=$?
assert "nested-config exits 1 when nested config exists" '[ "$RC" -eq 1 ]'
assert "nested rules reported with file count and pathless count" 'grep -q "WARN: apps/api/.claude/rules — 3 rule file(s) (2 without paths:), none load until the session reads or edits a file below apps/api/" <<< "$OUT"'
assert "nested skills reported with skill names" 'grep -q "WARN: apps/web/.claude/skills — skills: deploy seed" <<< "$OUT"'
assert "second setup marker reported" 'grep -q "WARN: apps/api/.ai-kit-setup — second setup marker" <<< "$OUT"'
assert "root setup marker not reported" '! grep -q "WARN: .ai-kit-setup" <<< "$OUT"'
assert "skills finding says when they load" 'grep -q "skills: deploy seed; none load until the session reads or edits a file below apps/web/" <<< "$OUT"'
assert "rules fix prefixes existing paths: with the real subdirectory" 'grep -q "Fix: move them to the root .claude/rules/; prefix every existing paths: entry with apps/api/ and give pathless code rules one." <<< "$OUT"'
assert "finding names the fix for the marker" 'grep -q "keep one setup marker at the root" <<< "$OUT"'

# Dependency dirs, build output and worktrees are skipped.
S="$TMP/skip"
for d in node_modules/pkg vendor/pkg dist build .git/x .agents/worktrees/wt .claude/worktrees/wt tests/fixtures/f; do
  mkdir -p "$S/$d/.claude/rules"
  echo "x" > "$S/$d/.claude/rules/r.md"
  echo "{}" > "$S/$d/.ai-kit-setup"
done
OUT_SKIP="$("$NESTED" "$S" 2>&1)" && RC_SKIP=0 || RC_SKIP=$?
assert "nested-config skips deps, build output, worktrees and fixtures" '[ "$RC_SKIP" -eq 0 ]'
assert "nested-config prints no WARN for skipped dirs" '! grep -q "WARN" <<< "$OUT_SKIP"'

# Relative root path: per-hit counts still read the right directory.
OUT_REL="$(cd "$TMP" && "$NESTED" nested 2>&1)" || true
assert "relative root still counts rule files" 'grep -q "3 rule file(s) (2 without paths:)" <<< "$OUT_REL"'

# Root given as a symlink: the scan must still descend.
mkdir -p "$TMP/real/pkg/.claude/rules"
echo "x" > "$TMP/real/pkg/.claude/rules/r.md"
ln -s "$TMP/real" "$TMP/link"
OUT_LINK="$("$NESTED" "$TMP/link" 2>&1)" && RC_LINK=0 || RC_LINK=$?
assert "symlinked root is scanned" '[ "$RC_LINK" -eq 1 ] && grep -q "WARN: pkg/.claude/rules" <<< "$OUT_LINK"'

# Root whose own name is on the prune list: the start point is never pruned.
mkdir -p "$TMP/build/pkg/.claude/rules"
echo "x" > "$TMP/build/pkg/.claude/rules/r.md"
OUT_BUILD="$("$NESTED" "$TMP/build" 2>&1)" && RC_BUILD=0 || RC_BUILD=$?
assert "root named build is scanned" '[ "$RC_BUILD" -eq 1 ] && grep -q "WARN: pkg/.claude/rules" <<< "$OUT_BUILD"'

# Root path with glob characters: the root's own .claude and marker stay unreported.
B="$TMP/my[app]"
mkdir -p "$B/.claude/rules" "$B/pkg/.claude/skills/s1"
echo "x" > "$B/.claude/rules/r.md"
echo "{}" > "$B/.ai-kit-setup"
OUT_BR="$("$NESTED" "$B" 2>&1)" && RC_BR=0 || RC_BR=$?
assert "root with brackets reports only the nested skills" '[ "$RC_BR" -eq 1 ] && [ "$(grep -c "^WARN" <<< "$OUT_BR")" -eq 1 ] && grep -q "WARN: pkg/.claude/skills" <<< "$OUT_BR"'

echo ""
echo "=== hygiene integration: nested-config section ==="
SKIPS=(--skip-doctor --skip-dedupe --skip-symmetry --skip-memory --skip-repo-skills --skip-context-lean --skip-secrets-gate --skip-test-ci --skip-tsc-incremental --skip-upstream-drift)
OUT_HYG="$("$HYG" "$TMP/nested" "${SKIPS[@]}" 2>&1)" || true
assert "hygiene runs nested-config section" 'grep -q "=== nested-config" <<< "$OUT_HYG"'
assert "hygiene scores 95 with only the nested-config warning" 'grep -q "^Score: 95/100$" <<< "$OUT_HYG"'
assert "hygiene recipe names nested-config" 'grep -q "resolve warning in nested-config" <<< "$OUT_HYG"'
OUT_HYG_SKIP="$("$HYG" "$TMP/nested" "${SKIPS[@]}" --skip-nested-config 2>&1)"
assert "hygiene --skip-nested-config drops the section" '! grep -q "=== nested-config" <<< "$OUT_HYG_SKIP"'

# Without its lib the script must fail, never report clean.
mkdir -p "$TMP/nolib"
cp "$AIKIT/workflow/bin/ai-kit-nested-config.sh" "$TMP/nolib/"
OUT_NOLIB="$(bash "$TMP/nolib/ai-kit-nested-config.sh" "$TMP/clean" 2>&1)" && RC_NOLIB=0 || RC_NOLIB=$?
assert "nested-config without its lib exits 2" '[ "$RC_NOLIB" -eq 2 ]'
assert "nested-config without its lib prints one message and no clean verdict" '[ "$(wc -l <<< "$OUT_NOLIB" | tr -d " ")" -eq 1 ] && ! grep -q "clean" <<< "$OUT_NOLIB"'

print_summary_and_exit
