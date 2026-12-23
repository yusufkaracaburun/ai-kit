#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

echo "=== plugin-links ==="
# section: plugin-links
# The installed plugin root is workflow/ alone. Scanning a copy of it makes a
# link that leaves workflow/ (into docs/, or through the root standards/
# symlink) as dead here as it is for a plugin user. The scanner skips links in
# code fences, which exempts the illustration in grill-with-docs/CONTEXT-FORMAT.md.
T="$(mktemp -d)"
trap 'command rm -rf "$T"' EXIT
command cp -R "$AIKIT/workflow" "$T/ai"
RC=0
OUT="$(bash "$AIKIT/bin/ai-kit-docs-sync-dead-links.sh" "$T/ai" --no-prompt 2>&1)" || RC=$?
[ "$RC" -eq 0 ] || echo "$OUT"
assert "every relative link under workflow/ resolves in the installed plugin" '[ "$RC" -eq 0 ]'

print_summary_and_exit
