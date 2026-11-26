#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

echo "=== verify-setup skips consumer checks on the kit repo (#319) ==="

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
VERSION="$(tr -d '[:space:]' <"$AIKIT/VERSION")"

mkdir -p "$TMP/kit/workflow/skills" "$TMP/kit/standards/rules" "$TMP/kit/bin" "$TMP/consumer" "$TMP/lookalike/workflow/skills"
touch "$TMP/kit/bin/emit-rules.sh"
for d in kit consumer lookalike; do
  printf '# Notes\n' >"$TMP/$d/CLAUDE.md"
  printf '{"ai_kit_version": "%s", "branches": {"bootstrap": true}}\n' "$VERSION" >"$TMP/$d/.ai-kit-setup"
done

RC=0; OUT="$(bash "$AIKIT/bin/verify-setup.sh" "$TMP/kit" --strict 2>&1)" || RC=$?
assert "kit repo: no FAIL lines" '! grep -q "^FAIL:" <<<"$OUT"'
assert "kit repo: exit 0" '[ "$RC" -eq 0 ]'

OUT="$(bash "$AIKIT/bin/verify-setup.sh" "$TMP/consumer" --strict 2>&1 || true)"
assert "consumer without workflow/skills: skills dirs still checked" 'grep -q "FAIL: .claude/skills present" <<<"$OUT"'

OUT="$(bash "$AIKIT/bin/verify-setup.sh" "$TMP/lookalike" --strict 2>&1 || true)"
assert "workflow/skills without the kit source tree, mode-less marker: still a consumer" 'grep -q "FAIL: .claude/skills present" <<<"$OUT"'

print_summary_and_exit
