#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"


echo "=== recommend-rules-cache ==="
# section: recommend-rules-cache
# Isolate the cache dir per-test so we don't clobber a real ~/.cache entry.
CACHE_XDG="$(mktemp -d)"
CACHE_HELPER="$AIKIT/bin/recommend-rules-cache.sh"

KEY_LARAVEL="$(XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" key "$AIKIT/tests/fixtures/architecture-laravel")"
KEY_FSD="$(XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" key "$AIKIT/tests/fixtures/architecture-fsd")"
KEY_LARAVEL2="$(XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" key "$AIKIT/tests/fixtures/architecture-laravel")"
assert "cache key is 64-char sha256 hex" '[[ "$KEY_LARAVEL" =~ ^[0-9a-f]{64}$ ]]'
assert "cache key stable across runs" '[ "$KEY_LARAVEL" = "$KEY_LARAVEL2" ]'
assert "cache key differs by stack" '[ "$KEY_LARAVEL" != "$KEY_FSD" ]'

set +e
XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" read "$KEY_LARAVEL" >/dev/null 2>&1
MISS_EXIT=$?
set -e
assert "cache miss when empty" '[ "$MISS_EXIT" -ne 0 ]'

echo '{"candidates":[{"name":"laravel-boost","url":"x"}],"ts":1}' | \
  XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" write "$KEY_LARAVEL"
HIT_OUT="$(XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" read "$KEY_LARAVEL")"
assert "cache hit after write" 'echo "$HIT_OUT" | grep -q "laravel-boost"'
assert "cache hit is valid JSON" 'echo "$HIT_OUT" | python3 -c "import json,sys; json.load(sys.stdin)"'

# Backdate the file past the TTL — should now miss.
CACHE_FILE="$(XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" path "$KEY_LARAVEL")"
touch -t 202001010000 "$CACHE_FILE"
set +e
XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" read "$KEY_LARAVEL" >/dev/null 2>&1
STALE_EXIT=$?
set -e
assert "cache miss when older than TTL" '[ "$STALE_EXIT" -ne 0 ]'
# But a long --ttl recovers it.
assert "--ttl override revives stale entry" 'XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" read "$KEY_LARAVEL" --ttl 999999 | grep -q "laravel-boost"'

# --no-cache short-circuits both directions.
set +e
XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" read "$KEY_LARAVEL" --no-cache --ttl 999999 >/dev/null 2>&1
NC_EXIT=$?
set -e
assert "--no-cache forces miss" '[ "$NC_EXIT" -ne 0 ]'
echo '{"candidates":[]}' | XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" write "$KEY_LARAVEL" --no-cache
assert "--no-cache write is a no-op" 'XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" read "$KEY_LARAVEL" --ttl 999999 | grep -q "laravel-boost"'

# Invalid JSON must be rejected, not persisted.
set +e
echo 'not json' | XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" write "${KEY_LARAVEL}-bad" 2>/dev/null
BAD_EXIT=$?
set -e
assert "write rejects invalid JSON" '[ "$BAD_EXIT" -ne 0 ]'
assert "rejected JSON not persisted" '[ ! -f "$(XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" path "${KEY_LARAVEL}-bad")" ]'

# clear <key> wipes a single entry.
XDG_CACHE_HOME="$CACHE_XDG" "$CACHE_HELPER" clear "$KEY_LARAVEL"
assert "clear removes entry" '[ ! -f "$CACHE_FILE" ]'

rm -rf "$CACHE_XDG"


echo "=== recommend-rules ==="
# section: recommend-rules
REC_TMP=$(mktemp -d)
cp -R "$AIKIT/tests/fixtures/architecture-laravel/." "$REC_TMP/"
printf '{"require":{"laravel/framework":"^12.0"}}' > "$REC_TMP/composer.json"
JSON_REC="$("$AIKIT/bin/recommend-rules.sh" "$REC_TMP" --json)"
assert "recommend: universal rule (git-hygiene) scored" 'echo "$JSON_REC" | grep -q "\"name\": \"git-hygiene\""'
assert "recommend: universal rule (context-discipline) scored" 'echo "$JSON_REC" | grep -q "\"name\": \"context-discipline\""'
assert "recommend: score is integer" 'echo "$JSON_REC" | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(isinstance(r[\"score\"], int) for r in d[\"recommendations\"])"'
assert "recommend: results sorted desc" 'echo "$JSON_REC" | python3 -c "import json,sys; d=json.load(sys.stdin); s=[r[\"score\"] for r in d[\"recommendations\"]]; assert s == sorted(s, reverse=True)"'
assert "recommend: quoted frameworks list matches (laravel-conventions)" \
  'echo "$JSON_REC" | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"laravel-conventions\"]; assert r and \"framework match: laravel\" in r[0][\"reason\"], d"'
assert "recommend: detected backend maps to backend architecture" \
  'echo "$JSON_REC" | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"laravel-conventions\"]; assert r and \"architecture match: backend\" in r[0][\"reason\"], d"'
assert "recommend: backend alone does not surface prisma" \
  'echo "$JSON_REC" | python3 -c "import json,sys; d=json.load(sys.stdin); assert not any(x[\"name\"]==\"prisma\" for x in d[\"recommendations\"]), d"'
rm -rf "$REC_TMP"
FSD_TMP=$(mktemp -d)
cp -R "$AIKIT/tests/fixtures/architecture-fsd/." "$FSD_TMP/"
assert "recommend: frontend alone does not surface framework rules" \
  '"$AIKIT/bin/recommend-rules.sh" "$FSD_TMP" --json | python3 -c "import json,sys; d=json.load(sys.stdin); n={x[\"name\"] for x in d[\"recommendations\"]}; assert not n & {\"flutter-conventions\",\"astro-conventions\",\"react-rsc\",\"worker-fronts-static-site\"}, n"'
echo '{"dependencies":{"react":"^19.0.0"}}' > "$FSD_TMP/package.json"
assert "recommend: detected frontend maps to frontend architecture" \
  '"$AIKIT/bin/recommend-rules.sh" "$FSD_TMP" --json | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"ui-states\"]; assert r and \"architecture match: frontend\" in r[0][\"reason\"], d"'
rm -rf "$FSD_TMP"

# design-leads: .pen files are an archive (Paper replaced Pencil), so they no
# longer yield a framework. A UI framework is what surfaces the rule.
PEN_TMP=$(mktemp -d); mkdir "$PEN_TMP/.pencil"; : > "$PEN_TMP/design.pen"; : > "$PEN_TMP/.pencil/app.pen"
assert "detect: .pen files yield no pencil framework" \
  '"$AIKIT/bin/detect-tooling.sh" "$PEN_TMP" --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert \"pencil\" not in d[\"frameworks\"], d"'
assert "recommend: .pen files do not surface design-leads" \
  '"$AIKIT/bin/recommend-rules.sh" "$PEN_TMP" --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert not any(x[\"name\"]==\"design-leads\" for x in d[\"recommendations\"]), d"'
rm -rf "$PEN_TMP"
UI_TMP=$(mktemp -d); echo '{"dependencies":{"react":"^19.0.0"}}' > "$UI_TMP/package.json"
assert "recommend: react project surfaces design-leads" \
  '"$AIKIT/bin/recommend-rules.sh" "$UI_TMP" --json | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"design-leads\"]; assert r and \"framework match: react\" in r[0][\"reason\"], d"'
rm -rf "$UI_TMP"

# UI rules reach a plain project of each stack, without a features/ or Pages/ layout.
# Args: label, manifest file, manifest body, expected UI rules (sorted).
assert_ui_rules() {
  local dir
  dir="$(mktemp -d)"
  printf '%s\n' "$3" > "$dir/$2"
  UI_WANT="$4"
  UI_GOT="$("$AIKIT/bin/recommend-rules.sh" "$dir" | awk '{print $1}' \
    | grep -xE 'a11y|design-tokens|public-surface|responsive-layout|ui-states' | sort | xargs || true)"
  assert "recommend: $1 gets $4" '[ "$UI_GOT" = "$UI_WANT" ]'
  rm -rf "$dir"
}
assert_ui_rules "Astro" package.json '{"dependencies":{"astro":"^5.0.0"}}' \
  "a11y design-tokens public-surface responsive-layout ui-states"
assert_ui_rules "Next" package.json '{"dependencies":{"next":"^16.0.0","react":"^19.0.0"}}' \
  "a11y design-tokens public-surface responsive-layout ui-states"
assert_ui_rules "Vite+React" package.json '{"dependencies":{"react":"^19.0.0"},"devDependencies":{"vite":"^7.0.0"}}' \
  "a11y design-tokens responsive-layout ui-states"
assert_ui_rules "Vue" package.json '{"dependencies":{"vue":"^3.0.0"}}' \
  "a11y design-tokens responsive-layout ui-states"
assert_ui_rules "Laravel Blade" composer.json '{"require":{"laravel/framework":"^12.0"}}' \
  "a11y design-tokens public-surface responsive-layout ui-states"
assert_ui_rules "Flutter" pubspec.yaml "$(printf 'dependencies:\n  flutter:\n    sdk: flutter')" \
  "design-tokens ui-states"


echo "=== recommend-tools ==="
# section: recommend-tools
# Strip Coolify env vars so dev-machine values don't bleed into fixtures.
unset COOLIFY_URL COOLIFY_TOKEN COOLIFY_API_KEY
TOOLS_TMP=$(mktemp -d)
cp -R "$AIKIT/tests/fixtures/architecture-laravel/." "$TOOLS_TMP/"
touch "$TOOLS_TMP/pint.json" "$TOOLS_TMP/.env"
JSON_TOOLS="$("$AIKIT/bin/recommend-tools.sh" "$TOOLS_TMP" --json)"
assert "recommend-tools: context7 surfaced (laravel framework match)" 'echo "$JSON_TOOLS" | grep -q "\"name\": \"context7\""'
assert "recommend-tools: laravel-pint surfaced (file + framework)" 'echo "$JSON_TOOLS" | grep -q "\"name\": \"laravel-pint\""'
assert "recommend-tools: block-env-edits surfaced (.env present)" 'echo "$JSON_TOOLS" | grep -q "\"name\": \"block-env-edits\""'
assert "recommend-tools: score is integer" 'echo "$JSON_TOOLS" | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(isinstance(r[\"score\"], int) for r in d[\"recommendations\"])"'
assert "recommend-tools: kind in {mcp,hook,plugin,subagent,paas}" 'echo "$JSON_TOOLS" | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(r[\"kind\"] in (\"mcp\",\"hook\",\"plugin\",\"subagent\",\"paas\") for r in d[\"recommendations\"])"'
assert "recommend-tools: sorted desc by score" 'echo "$JSON_TOOLS" | python3 -c "import json,sys; d=json.load(sys.stdin); s=[r[\"score\"] for r in d[\"recommendations\"]]; assert s == sorted(s, reverse=True)"'
assert "recommend-tools: laravel-boost plugin surfaced (laravel framework match)" 'echo "$JSON_TOOLS" | grep -q "\"name\": \"laravel-boost\""'
assert "recommend-tools: claude-mem plugin surfaced (universal)" 'echo "$JSON_TOOLS" | grep -q "\"name\": \"claude-mem\""'
assert "recommend-tools: claude-code-guide subagent surfaced (universal)" 'echo "$JSON_TOOLS" | grep -q "\"name\": \"claude-code-guide\""'
assert "recommend-tools: --kind subagent filter works" '"$AIKIT/bin/recommend-tools.sh" "$TOOLS_TMP" --kind subagent --json | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(r[\"kind\"]==\"subagent\" for r in d[\"recommendations\"]); assert len(d[\"recommendations\"])>0"'

JSON_MCP="$("$AIKIT/bin/recommend-tools.sh" "$TOOLS_TMP" --json --kind mcp)"
assert "recommend-tools --kind mcp: only mcp" 'echo "$JSON_MCP" | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(r[\"kind\"]==\"mcp\" for r in d[\"recommendations\"]) and len(d[\"recommendations\"])>0"'

JSON_HOOK="$("$AIKIT/bin/recommend-tools.sh" "$TOOLS_TMP" --json --kind hook)"
assert "recommend-tools --kind hook: only hooks" 'echo "$JSON_HOOK" | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(r[\"kind\"]==\"hook\" for r in d[\"recommendations\"]) and len(d[\"recommendations\"])>0"'

JSON_PLUGIN="$("$AIKIT/bin/recommend-tools.sh" "$TOOLS_TMP" --json --kind plugin)"
assert "recommend-tools --kind plugin: only plugins" 'echo "$JSON_PLUGIN" | python3 -c "import json,sys; d=json.load(sys.stdin); assert all(r[\"kind\"]==\"plugin\" for r in d[\"recommendations\"]) and len(d[\"recommendations\"])>0"'
rm -rf "$TOOLS_TMP"

# #102: a components.json with the shadcn schema → shadcn MCP recommended.
SHADCN_TMP=$(mktemp -d)
printf '{"$schema":"https://ui.shadcn.com/schema.json","style":"new-york"}' > "$SHADCN_TMP/components.json"
JSON_SHADCN_MCP="$("$AIKIT/bin/recommend-tools.sh" "$SHADCN_TMP" --json --kind mcp)"
assert "recommend-tools: components.json surfaces shadcn MCP (#102)" \
  'echo "$JSON_SHADCN_MCP" | python3 -c "import json,sys; d=json.load(sys.stdin); assert \"shadcn\" in [r[\"name\"] for r in d[\"recommendations\"]]"'
rm -rf "$SHADCN_TMP"

# dependencies signal: declared packages in composer.json / package.json score their
# catalog entry. Regression guard — the signal shipped in 14 of 23 MCP entries but had
# no handler, so every dependency-only entry silently scored zero.
DEP_PHP=$(mktemp -d)
printf '{"require":{"php":"^8.4","predis/predis":"^2.0"}}' > "$DEP_PHP/composer.json"
JSON_DEP_PHP="$("$AIKIT/bin/recommend-tools.sh" "$DEP_PHP" --json --kind mcp)"
assert "deps: composer require surfaces redis MCP" \
  'echo "$JSON_DEP_PHP" | python3 -c "import json,sys; d=json.load(sys.stdin); assert \"redis\" in [r[\"name\"] for r in d[\"recommendations\"]]"'
assert "deps: redis scored via dep signal, not another" \
  'echo "$JSON_DEP_PHP" | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"redis\"][0]; assert \"dep:predis/predis\" in r[\"reason\"], r[\"reason\"]"'
assert "deps: bare php constraint is not treated as a package" \
  'echo "$JSON_DEP_PHP" | python3 -c "import json,sys; d=json.load(sys.stdin); assert not any(\"dep:php\" in r[\"reason\"] for r in d[\"recommendations\"])"'
rm -rf "$DEP_PHP"

DEP_JS=$(mktemp -d)
printf '{"dependencies":{"puppeteer":"^23.0.0"}}' > "$DEP_JS/package.json"
JSON_DEP_JS="$("$AIKIT/bin/recommend-tools.sh" "$DEP_JS" --json --kind mcp)"
assert "deps: package.json surfaces puppeteer MCP" \
  'echo "$JSON_DEP_JS" | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"puppeteer\"][0]; assert \"dep:puppeteer\" in r[\"reason\"], r[\"reason\"]"'
rm -rf "$DEP_JS"

# A catalog entry ending in "/" is a namespace prefix, so @sentry/react must match "@sentry/".
DEP_PREFIX=$(mktemp -d)
printf '{"devDependencies":{"@sentry/react":"^8.0.0"}}' > "$DEP_PREFIX/package.json"
JSON_DEP_PREFIX="$("$AIKIT/bin/recommend-tools.sh" "$DEP_PREFIX" --json --kind mcp)"
assert "deps: namespace prefix matches scoped package" \
  'echo "$JSON_DEP_PREFIX" | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"sentry\"][0]; assert \"dep:@sentry/\" in r[\"reason\"], r[\"reason\"]"'
rm -rf "$DEP_PREFIX"

# Exact names must not match on substring — "redis" must not fire for "redis-om".
DEP_NEG=$(mktemp -d)
printf '{"dependencies":{"redis-om":"^0.4.0"}}' > "$DEP_NEG/package.json"
JSON_DEP_NEG="$("$AIKIT/bin/recommend-tools.sh" "$DEP_NEG" --json --kind mcp)"
assert "deps: exact name does not match on substring" \
  'echo "$JSON_DEP_NEG" | python3 -c "import json,sys; d=json.load(sys.stdin); assert not any(\"dep:redis\" in r[\"reason\"] for r in d[\"recommendations\"])"'
rm -rf "$DEP_NEG"

# content signal: a literal substring in project markdown scores its entry.
# Ships with diagram-design gated on ```mermaid — a repo that already draws
# diagrams is the only honest signal for recommending a diagram renderer.
CONTENT_TMP=$(mktemp -d)
printf '# docs\n\n```mermaid\nflowchart TD\n  A --> B\n```\n' > "$CONTENT_TMP/README.md"
JSON_CONTENT="$("$AIKIT/bin/recommend-tools.sh" "$CONTENT_TMP" --json --kind plugin)"
assert "content: mermaid block surfaces diagram-design plugin" \
  'echo "$JSON_CONTENT" | python3 -c "import json,sys; d=json.load(sys.stdin); r=[x for x in d[\"recommendations\"] if x[\"name\"]==\"diagram-design\"][0]; assert \"content:\" in r[\"reason\"], r[\"reason\"]"'
rm -rf "$CONTENT_TMP"

NO_CONTENT_TMP=$(mktemp -d)
printf '# plain readme, no diagrams\n' > "$NO_CONTENT_TMP/README.md"
JSON_NO_CONTENT="$("$AIKIT/bin/recommend-tools.sh" "$NO_CONTENT_TMP" --json --kind plugin)"
assert "content: without mermaid block diagram-design stays absent" \
  'echo "$JSON_NO_CONTENT" | python3 -c "import json,sys; d=json.load(sys.stdin); assert not any(r[\"name\"]==\"diagram-design\" for r in d[\"recommendations\"])"'
rm -rf "$NO_CONTENT_TMP"

EMPTY_TMP=$(mktemp -d)
JSON_EMPTY="$("$AIKIT/bin/recommend-tools.sh" "$EMPTY_TMP" --json)"
assert "recommend-tools empty stack: universal hooks still surfaced" 'echo "$JSON_EMPTY" | grep -q "\"name\": \"block-lockfile-edits\""'
assert "recommend-tools empty stack: pre-write-gate hook surfaced (#101)" 'echo "$JSON_EMPTY" | grep -q "\"name\": \"pre-write-gate\""'
assert "recommend-tools empty stack: universal plugins still surfaced" 'echo "$JSON_EMPTY" | grep -q "\"name\": \"claude-mem\""'
assert "recommend-tools empty stack: universal MCP (context7) still surfaced" 'echo "$JSON_EMPTY" | grep -q "\"name\": \"context7\""'
assert "recommend-tools empty stack: only universal MCPs surface (context7), no stack-specific MCPs" 'echo "$JSON_EMPTY" | python3 -c "import json,sys; d=json.load(sys.stdin); mcp_names = [r[\"name\"] for r in d[\"recommendations\"] if r[\"kind\"]==\"mcp\"]; assert mcp_names == [\"context7\"], f\"expected only context7, got {mcp_names}\""'
rm -rf "$EMPTY_TMP"

assert "recommend-tools: rejects unknown --kind" '! "$AIKIT/bin/recommend-tools.sh" "$AIKIT" --kind bogus >/dev/null 2>&1'


echo "=== recommend-tools-paas ==="
# section: recommend-tools-paas
# Strip Coolify env vars so dev-machine values don't bleed into fixtures.
unset COOLIFY_URL COOLIFY_TOKEN COOLIFY_API_KEY

PAAS_SELF=$(mktemp -d)
echo "FROM alpine" > "$PAAS_SELF/Dockerfile"
echo "version: '3'" > "$PAAS_SELF/compose.yaml"
JSON_PAAS_SELF="$("$AIKIT/bin/recommend-tools.sh" "$PAAS_SELF" --json --kind paas)"
assert "paas: coolify surfaced on self-host (Dockerfile+compose)" 'echo "$JSON_PAAS_SELF" | grep -q "\"name\": \"coolify\""'
assert "paas: coolify scored via deploy_shape signal" 'echo "$JSON_PAAS_SELF" | python3 -c "import json,sys; d=json.load(sys.stdin); coolify=[r for r in d[\"recommendations\"] if r[\"name\"]==\"coolify\"][0]; assert \"deploy:self-host\" in coolify[\"reason\"], coolify[\"reason\"]"'
JSON_MCP_SELF="$("$AIKIT/bin/recommend-tools.sh" "$PAAS_SELF" --json --kind mcp)"
assert "mcp: coolify MCP surfaced on self-host (second-order)" 'echo "$JSON_MCP_SELF" | grep -q "\"name\": \"coolify\""'
rm -rf "$PAAS_SELF"

PAAS_SLS=$(mktemp -d)
echo '{}' > "$PAAS_SLS/vercel.json"
JSON_PAAS_SLS="$("$AIKIT/bin/recommend-tools.sh" "$PAAS_SLS" --json --kind paas)"
assert "paas: no paas recommended on serverless (vercel.json)" 'echo "$JSON_PAAS_SLS" | python3 -c "import json,sys; d=json.load(sys.stdin); assert d[\"recommendations\"]==[], d[\"recommendations\"]"'
JSON_MCP_SLS="$("$AIKIT/bin/recommend-tools.sh" "$PAAS_SLS" --json --kind mcp)"
assert "mcp: no Coolify MCP on serverless" 'echo "$JSON_MCP_SLS" | python3 -c "import json,sys; d=json.load(sys.stdin); assert not any(r[\"name\"]==\"coolify\" for r in d[\"recommendations\"])"'
rm -rf "$PAAS_SLS"

PAAS_COOLIFY=$(mktemp -d)
mkdir "$PAAS_COOLIFY/.coolify"
JSON_PAAS_C="$("$AIKIT/bin/recommend-tools.sh" "$PAAS_COOLIFY" --json --kind paas)"
assert "paas: .coolify marker triggers self-host + coolify recommendation" 'echo "$JSON_PAAS_C" | python3 -c "import json,sys; d=json.load(sys.stdin); coolify=[r for r in d[\"recommendations\"] if r[\"name\"]==\"coolify\"][0]; assert \"deploy:self-host\" in coolify[\"reason\"] and \"file:.coolify\" in coolify[\"reason\"], coolify[\"reason\"]"'
rm -rf "$PAAS_COOLIFY"

PAAS_ENV=$(mktemp -d)
echo "FROM alpine" > "$PAAS_ENV/Dockerfile"
echo "version: '3'" > "$PAAS_ENV/compose.yaml"
JSON_PAAS_ENV="$(env COOLIFY_API_KEY=test "$AIKIT/bin/recommend-tools.sh" "$PAAS_ENV" --json --kind paas)"
assert "paas: COOLIFY_API_KEY env adds env signal" 'echo "$JSON_PAAS_ENV" | python3 -c "import json,sys; d=json.load(sys.stdin); coolify=[r for r in d[\"recommendations\"] if r[\"name\"]==\"coolify\"][0]; assert \"env:COOLIFY_API_KEY\" in coolify[\"reason\"], coolify[\"reason\"]"'
rm -rf "$PAAS_ENV"

TMP_LINK=$(mktemp -d)
"$AIKIT/bin/bootstrap-project.sh" --minimal --link-all "$TMP_LINK"
assert "link-all .claude symlink" '[ -L "$TMP_LINK/.claude/skills" ]'
assert "link-all symlink" '[ -L "$TMP_LINK/.cursor/skills" ]'
rm -rf "$TMP_LINK"

TMP_MERGE=$(mktemp -d)
# Empty HOME: an installed ai-kit plugin makes bootstrap skip the skill merge.
NO_PLUGIN_HOME=$(mktemp -d)
cp -R "$AIKIT/tests/fixtures/brownfield-custom-skills/.cursor" "$TMP_MERGE/"
HOME="$NO_PLUGIN_HOME" "$AIKIT/bin/bootstrap-project.sh" --minimal --merge-skills "$TMP_MERGE"
assert "merge keeps custom skill" '[ -d "$TMP_MERGE/.cursor/skills/my-custom-skill" ] || [ -L "$TMP_MERGE/.cursor/skills/my-custom-skill" ]'
assert "merge adds setup" '[ -e "$TMP_MERGE/.cursor/skills/setup" ]'
assert "merge adds .claude/skills/setup" '[ -e "$TMP_MERGE/.claude/skills/setup" ]'
rm -rf "$TMP_MERGE"

TMP_NO_SK=$(mktemp -d)
"$AIKIT/bin/bootstrap-project.sh" --minimal --no-skills "$TMP_NO_SK"
assert "no-skills AGENTS.md" '[ -f "$TMP_NO_SK/AGENTS.md" ]'
assert "no-skills skips .claude/skills" '[ ! -e "$TMP_NO_SK/.claude/skills" ]'
assert "no-skills skips .agents/skills" '[ ! -e "$TMP_NO_SK/.agents/skills" ]'
assert "no-skills skips .cursor/skills" '[ ! -e "$TMP_NO_SK/.cursor/skills" ]'
rm -rf "$TMP_NO_SK"

TMP_NO_AG=$(mktemp -d)
HOME="$NO_PLUGIN_HOME" "$AIKIT/bin/bootstrap-project.sh" --minimal --no-agents --no-commands "$TMP_NO_AG"
assert "--no-agents skips .claude/agents" '[ ! -e "$TMP_NO_AG/.claude/agents" ]'
assert "--no-commands skips .claude/commands" '[ ! -e "$TMP_NO_AG/.claude/commands" ]'
assert "--no-commands skips .cursor/commands" '[ ! -e "$TMP_NO_AG/.cursor/commands" ]'
assert "no-agents/no-commands still links skills" '[ -d "$TMP_NO_AG/.claude/skills" ]'
rm -rf "$TMP_NO_AG" "$NO_PLUGIN_HOME"


print_summary_and_exit
