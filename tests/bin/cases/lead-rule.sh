#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

RULE="$AIKIT/standards/rules/session-coordination.mini.md"
# The lead part runs from the "Lead role" bullet up to the first bullet after it that is not the lead's.
LEAD="$(awk '/^- \*\*Lead role\.\*\*/ {f=1} /^- "Who owns X"/ {f=0} f' "$RULE")"

echo "=== lead rule: size and shape ==="
# section: lead-rule-size
assert "lead part is found" '[ -n "$LEAD" ]'
assert "lead part is at most 700 words" '[ "$(wc -w <<<"$LEAD")" -le 700 ]'
# A lead bullet moved out of the range above would escape the word count.
# Exempt: bullets for every session that mention the lead (role list, hand-off to it, heavy-run queue).
lead_outside() {
  awk '/^- \*\*Lead role\.\*\*/ {f=1} /^- "Who owns X"/ {f=0} !f && /^- /' "$1" |
    grep -vE '^- (Register a claim|Keep the index empty|Heavy runs) ' |
    grep -iE '(^|[^[:alnum:]-])lead([^[:alnum:]]|$)' || true
}
assert "no bullet outside the lead part names the lead" '[ -z "$(lead_outside "$RULE")" ]'
for planted in "- The lead's own check runs." "- Lead: say it once." "- A note. The lead also merges."; do
  COPY="$(mktemp)"
  { cat "$RULE"; printf '%s\n' "$planted"; } >"$COPY"
  assert "planted lead bullet is caught: $planted" '[ -n "$(lead_outside "$COPY")" ]'
  command rm -f "$COPY"
done
for cp in "phase skill" "open, never as decided" "Checkpoint 1, brief out" "Checkpoint 2, report in" "Checkpoint 3, reply to the owner" "Ask or act"; do
  assert "lead part names: $cp" 'grep -qF -- "$cp" <<<"$LEAD"'
done
for hook in brief-gate.sh report-gate.sh lead-reply-check.sh question-gate.sh lead-guard.sh review-gate.sh; do
  assert "lead part names hook $hook" 'grep -qF -- "$hook" <<<"$LEAD"'
done

echo "=== lead rule: dropped statements ==="
# section: lead-rule-banned
for phrase in "asked once" "stop re-asking" "carried forward as a count" "/tmp/ak-" "never executes" "named by the user" "One change gets one ship brief" "commit subagent" "AskUserQuestion\` always" "installs in a throwaway worktree included"; do
  assert "rule no longer says: $phrase" '! grep -qF -- "$phrase" "$RULE"'
done

echo "=== lead rule: owner files ==="
# section: lead-rule-owners
assert "model policy is not repeated in the rule" '! grep -qF "CLAUDE_CODE_SUBAGENT_MODEL" "$RULE" && grep -qF "model-pin" "$RULE" && grep -qF "CLAUDE_CODE_SUBAGENT_MODEL" "$AIKIT/workflow/agents/builder.md"'
assert "guard gaps are not listed in the rule" '! grep -qF "kubectl" "$RULE" && grep -qF "kubectl apply" "$AIKIT/workflow/bin/hooks/lead-guard.sh"'
assert "ship-brief steps are not repeated in the rule" '! grep -qF "headRefOid" "$RULE" && grep -qF "headRefOid" "$AIKIT/workflow/skills/triage/SHIP-BRIEF.md"'
assert "rule does not claim the guard denies everything" '! grep -qF "denies the lead everything else" "$RULE"'

echo "=== lead rule: links resolve in the plugin ==="
# section: lead-rule-links
# The plugin root is workflow/; a link that leaves it is dead in the installed plugin.
SRC="$AIKIT/workflow/standards/rules/session-coordination.mini.md"
LINKS="$(grep -oE '\]\([^)#]+' "$SRC" | cut -c3-)"
assert "rule has links" '[ -n "$LINKS" ]'
while IFS= read -r link; do
  assert "link stays inside the plugin and resolves: $link" 'python3 -c "
import os, sys
root = os.path.realpath(sys.argv[1]); p = os.path.realpath(os.path.join(sys.argv[2], sys.argv[3]))
sys.exit(0 if p.startswith(root + os.sep) and os.path.isfile(p) else 1)" "$AIKIT/workflow" "$(dirname "$SRC")" "$link"'
done <<<"$LINKS"

print_summary_and_exit
