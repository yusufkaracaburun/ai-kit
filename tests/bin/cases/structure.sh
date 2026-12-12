#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"


echo "=== agents ==="
# section: agents
for pin in explore:sonnet qa-runner:sonnet reviewer:opus verifier:opus builder:opus designer:opus judge:opus; do
  assert "${pin%%:*} pins model ${pin#*:}" "head -5 \"\$AIKIT/workflow/agents/${pin%%:*}.md\" | grep -qx 'model: ${pin#*:}'"
done
# No tools: line on purpose — designer inherits the Paper MCP tools when the host has them.
assert "designer frontmatter has no tools list" '! head -5 "$AIKIT/workflow/agents/designer.md" | grep -q "^tools:"'
assert "judge frontmatter is read-only" 'head -5 "$AIKIT/workflow/agents/judge.md" | grep -qx "tools: Read, Grep, Glob, Bash"'


echo "=== slash-commands ==="
# section: slash-commands
for s in docs-sync next phase; do
  assert "$s has one surface, not a skill and a command" \
    "! { [ -f \"$AIKIT/workflow/skills/$s/SKILL.md\" ] && [ -f \"$AIKIT/workflow/commands/$s.md\" ]; }"
done


echo "=== review-skill-delegation ==="
# section: review-skill-delegation
assert "design-pin.sh exists and is executable" '[ -x "$AIKIT/workflow/bin/design-pin.sh" ]'


echo "=== chain-seams ==="
# section: chain-seams
SK="$AIKIT/workflow/skills"
# PyYAML is not guaranteed on the CI images: in a plain scalar ": " is the break strict parsers reject.
for f in "$SK"/*/SKILL.md "$AIKIT"/workflow/agents/*.md "$AIKIT"/workflow/commands/*.md; do
  # shellcheck disable=SC2034
  DESC="$(sed -n '2,/^---$/s/^description: //p' "$f")"
  assert "${f#"$AIKIT"/workflow/}: description is valid YAML" '[ -n "$DESC" ] && { [[ "$DESC" == [\"\>\|\'"'"']* ]] || ! grep -q ": " <<<"$DESC"; }'
done
GF="$AIKIT/standards/rules/grill-first.mini.md"
assert "grill-first names the real deployment-on-demand path" 'p=standards/rules/feedback/deployment-on-demand.mini.md; grep -qF "$p" "$GF" && [ -f "$AIKIT/$p" ]'


echo "=== plugin-manifest ==="
# section: plugin-manifest
PLUGIN_JSON="$AIKIT/workflow/.claude-plugin/plugin.json"
assert "plugin.json exists" '[ -f "$PLUGIN_JSON" ]'
assert "plugin.json is valid JSON" 'python3 -c "import json; json.load(open(\"$PLUGIN_JSON\"))"'
assert "plugin.json name is ai" 'python3 -c "import json; d=json.load(open(\"$PLUGIN_JSON\")); assert d[\"name\"]==\"ai\""'
assert "plugin.json has description" 'python3 -c "import json; d=json.load(open(\"$PLUGIN_JSON\")); assert d.get(\"description\")"'
assert "plugin.json has version" 'python3 -c "import json; d=json.load(open(\"$PLUGIN_JSON\")); assert d.get(\"version\")"'

# The marketplace catalog moved to the standalone yusufkaracaburun/marketplace
# repo on 2026-05-23 (closes #9). The in-repo `.claude-plugin/marketplace.json`
# must NOT come back — its presence would resurrect the legacy install path.
assert "in-repo marketplace.json is removed" '[ ! -f "$AIKIT/.claude-plugin/marketplace.json" ]'
assert "no .claude-plugin/ directory at repo root" '[ ! -d "$AIKIT/.claude-plugin" ]'

# plugin.json:version equals VERSION.
assert "VERSION/plugin.json version equality" \
  'bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1'


echo "=== sync-plugin-version-drift ==="
# section: sync-plugin-version-drift
# sync-plugin-version.sh stamps drift away.
#
# Against a throwaway root, never the repo. This block used to write
# `0.0.0-drift` into the real workflow/.claude-plugin/plugin.json and restore
# it three commands later, while run-all.sh dispatches cases four at a time.
# Any case invoking ai-kit-doctor.sh inside that window saw the corrupted
# manifest, got a warning, and exited 1 — which is the whole of #134. It read
# as an environment quirk because the window is milliseconds wide, it never
# reproduced when doctor was run on its own, and it landed on a different
# assertion each time depending on which doctor call happened to fall inside
# it. Shared mutable state in a parallel suite, not a platform divergence.
#
# resolve_ai_kit_root honours AI_KIT_ROOT ahead of script location, so a root
# holding just VERSION and the manifest is enough. No change to
# sync-plugin-version.sh, and no serialising the suite to make one test safe.
TMP_PLUGIN_ROOT=$(mktemp -d)
mkdir -p "$TMP_PLUGIN_ROOT/workflow/.claude-plugin"
cp "$AIKIT/VERSION" "$TMP_PLUGIN_ROOT/VERSION"
cp "$PLUGIN_JSON" "$TMP_PLUGIN_ROOT/workflow/.claude-plugin/plugin.json"

python3 -c "
import json
p='$TMP_PLUGIN_ROOT/workflow/.claude-plugin/plugin.json'
d=json.load(open(p))
d['version']='0.0.0-drift'
json.dump(d, open(p,'w'), indent=2)
open(p,'a').write('\n')
"
set +e
AI_KIT_ROOT="$TMP_PLUGIN_ROOT" bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1
SYNC_DRIFT_EXIT=$?
set -e
assert "sync-plugin-version --check detects drift" '[ "$SYNC_DRIFT_EXIT" -eq 1 ]'
AI_KIT_ROOT="$TMP_PLUGIN_ROOT" bash "$AIKIT/bin/sync-plugin-version.sh" >/dev/null
set +e
AI_KIT_ROOT="$TMP_PLUGIN_ROOT" bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1
SYNC_STAMP_EXIT=$?
set -e
assert "sync-plugin-version stamps drift away" '[ "$SYNC_STAMP_EXIT" -eq 0 ]'

# The repo's own manifest must be untouched throughout — that is the property
# the parallel suite depends on.
assert "the repo manifest was never mutated" \
  'bash "$AIKIT/bin/sync-plugin-version.sh" --check >/dev/null 2>&1'
rm -rf "$TMP_PLUGIN_ROOT"


echo "=== plugin-hooks-resolve ==="
# section: plugin-hooks-resolve
BUNDLED_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "bundled hooks.json exists" '[ -f "$BUNDLED_JSON" ]'
assert "hooks.json is valid JSON" 'python3 -c "import json; json.load(open(\"$BUNDLED_JSON\"))"'
assert "hooks.json has PostToolUse Skill matcher" 'python3 -c "
import json
d=json.load(open(\"$BUNDLED_JSON\"))
e=d[\"hooks\"][\"PostToolUse\"][0]
assert e[\"matcher\"]==\"^Skill\$\"
assert e[\"hooks\"][0][\"command\"]==\"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/post-skill-log.sh\"
"'
assert "every hooks.json command is an executable file under workflow/" 'python3 -c "
import json, os
d=json.load(open(\"$BUNDLED_JSON\"))
cmds={h[\"command\"] for bs in d[\"hooks\"].values() for b in bs for h in b[\"hooks\"]}
bad=[c for c in cmds if not os.access(c.replace(\"\${CLAUDE_PLUGIN_ROOT}\", \"$AIKIT/workflow\"), os.X_OK)]
assert not bad, bad
"'
assert "no committed hook copies under workflow/hooks" '[ -z "$(find "$AIKIT/workflow/hooks" -name "*.sh")" ]'

# apply-sandcastle.sh overwrites the copied main.mts with main.ts.template, so
# the template is what users actually run. Re-vendoring one and not the other
# ships two different scaffolds; the manifest says so in prose, this enforces it.
assert "sandcastle main.ts.template byte-identical to main.mts" \
  'cmp -s "$AIKIT/orchestration/sandcastle/main.ts.template" "$AIKIT/orchestration/sandcastle/sequential-reviewer/main.mts"' 

# The --check family only catches drift in a mirror that EXISTS. workflow/
# had no orchestration/ at all for five releases, so nothing drifted and
# nothing complained — apply-sandcastle.sh just left an empty .sandcastle/
# and /ai:setup branch 8 reported success. The durable guard is behavioural:
# run the plugin-side script and require it to actually produce the scaffold.
TMP_SC=$(mktemp -d)
printf '{"name":"t"}' > "$TMP_SC/package.json"
bash "$AIKIT/workflow/bin/apply-sandcastle.sh" "$TMP_SC" >/dev/null 2>&1 || true
SC_FILES=$(find "$TMP_SC/.sandcastle" -type f 2>/dev/null | wc -l | tr -d ' ')
assert "plugin-side apply-sandcastle produces a non-empty scaffold" '[ "$SC_FILES" -ge 5 ]'
assert "plugin-side scaffold leaves no unresolved placeholders" \
  '! grep -rq "{{INSTALL_CMD}}\|{{COPY_TO_WORKTREE}}" "$TMP_SC/.sandcastle" 2>/dev/null'
rm -rf "$TMP_SC"
assert "workflow/context/templates/github exists in plugin" '[ -d "$AIKIT/workflow/context/templates/github" ]'
assert "workflow/bin/ai-kit-doctor.sh exists" '[ -x "$AIKIT/workflow/bin/ai-kit-doctor.sh" ]'
assert "plugin commands use CLAUDE_PLUGIN_ROOT" '! grep -lE "AI_KIT_ROOT.*\\\$HOME/\\.config/ai-kit/root.*}/bin/" "$AIKIT/workflow/commands/"*.md'



echo "=== VERSION ==="
# section: VERSION
assert "VERSION file" '[ -f "$AIKIT/VERSION" ]'


echo "=== eval-golden ==="
# section: eval-golden
# Each golden must satisfy its own rubric — catches drift where you weaken
# either the rubric or the golden without keeping them in sync.
if "$AIKIT/bin/eval-golden.sh" --validate-all > /tmp/eval-golden.out 2>&1; then
  GOLDEN_OK=true
else
  GOLDEN_OK=false
  echo "  (eval-golden.sh failures — see /tmp/eval-golden.out)"
  tail -20 /tmp/eval-golden.out
fi
assert "all goldens satisfy own rubric" '[ "$GOLDEN_OK" = true ]'

# A deliberately bad response must FAIL several checks — sanity for the
# rubric runner itself (catches the runner silently passing everything).
TMP_BAD_RESP=$(mktemp)
cat > "$TMP_BAD_RESP" <<'BADRESP'
---
id: cart-checkout
---

# Trivial response, hits none of the structural checks.

Some words here.
BADRESP
set +e
"$AIKIT/bin/eval-golden.sh" tdd cart-checkout "$TMP_BAD_RESP" > /tmp/eval-golden-bad.out 2>&1
BAD_EXIT=$?
set -e
assert "bad response fails (exit 1)" '[ "$BAD_EXIT" -eq 1 ]'
assert "bad response reports failed checks" 'grep -q "FAIL" /tmp/eval-golden-bad.out'
rm -f "$TMP_BAD_RESP"

# Coverage: each priority skill (to-prd, tdd) has a golden.
for prio in to-prd tdd; do
  assert "golden exists: $prio" '[ -f "$AIKIT/tests/eval/goldens/$prio"/*.md ] || ls "$AIKIT/tests/eval/goldens/$prio"/*.md >/dev/null 2>&1'
done


echo "=== eval-structure ==="
# section: eval-structure
if "$AIKIT/tests/bin/eval-structure.sh" > /tmp/eval-structure.out 2>&1; then
  STRUCT_OK=true
else
  STRUCT_OK=false
  echo "  (eval-structure.sh failures — see /tmp/eval-structure.out)"
  tail -20 /tmp/eval-structure.out
fi
assert "eval-structure clean" '[ "$STRUCT_OK" = true ]'


print_summary_and_exit
