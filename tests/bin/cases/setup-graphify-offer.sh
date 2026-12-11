#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

echo "=== setup-graphify-offer ==="
# /ai:setup Branch 2e offers graphify only on large repos (#219); the
# recommend-tools graphify glue covers refresh and stack fit (#220).

SETUP_SKILL="$AIKIT/workflow/skills/setup/SKILL.md"
RECOMMEND_SKILL="$AIKIT/workflow/skills/recommend-tools/SKILL.md"

BRANCH_2E=$(awk '/^### Branch 2e/{f=1;next} /^### /{f=0} f' "$SETUP_SKILL")
GRAPHIFY_WIRE=$(awk '/^\*\*graphify:\*\*/{f=1;next} /^\*\*caveman:\*\*/{f=0} f' "$RECOMMEND_SKILL")
GRAPHIFY_FIT=$(grep '^- \*\*graphify\*\*' "$RECOMMEND_SKILL")

assert "setup and recommend-tools no longer offer rtk" \
  '! grep -qiw rtk "$SETUP_SKILL" "$RECOMMEND_SKILL"'

assert "Branch 2e gates graphify on roughly 500 code files" \
  'echo "$BRANCH_2E" | grep -q "500 code files"'
assert "Branch 2e graphify points at the recommend-tools glue" \
  'echo "$BRANCH_2E" | grep -q "recommend-tools/SKILL.md"'
assert "Branch 2e graphify first build pins claude-cli" \
  'echo "$BRANCH_2E" | grep -qF "graphify . --backend claude-cli"'
assert "Branch 2e graphify count applies the stack-fit gate" \
  'echo "$BRANCH_2E" | grep -q "\.astro"'

assert "recommend-tools graphify glue offers graphify hook install" \
  'echo "$GRAPHIFY_WIRE" | grep -q "graphify hook install"'
assert "graphify hook install described as post-commit/post-checkout" \
  'echo "$GRAPHIFY_WIRE" | grep -q "post-commit.*post-checkout"'

assert "graphify fit rule rates weak on unparsed languages (.astro named)" \
  'echo "$GRAPHIFY_FIT" | grep -q "\.astro"'

assert "graphify fit rule checks the prompted marker before re-asking" \
  'echo "$GRAPHIFY_FIT" | grep -q "branches.universal_companions_prompted"'

print_summary_and_exit
