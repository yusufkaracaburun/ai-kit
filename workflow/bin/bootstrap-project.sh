#!/usr/bin/env bash
set -euo pipefail

SCRIPT_BIN="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib/ai-kit-root.sh
source "$SCRIPT_BIN/lib/ai-kit-root.sh"
# shellcheck source=lib/link-primitives.sh
source "$SCRIPT_BIN/lib/link-primitives.sh"
AIKIT="$(resolve_ai_kit_root "$SCRIPT_BIN")"
PRIMITIVES="$(resolve_primitives_root "$AIKIT")"
# Route project skill/agent/command links through the stable plugin-current
# indirection (see sync_plugin_current_link, refreshed above by
# resolve_ai_kit_root) instead of the version-pinned plugin cache path, so a
# later `/plugin update` doesn't brick every project's links (#114).
case "$AIKIT" in
  */plugins/cache/*)
    PRIMITIVES="$(resolve_primitives_root "${HOME}/.config/ai-kit/plugin-current")"
    ;;
esac

COPY_SKILLS=false
MINIMAL=true
NO_SKILLS=false
NO_AGENTS=false
NO_COMMANDS=false
SKILLS_MODE="merge-skills"
WITH_MCP=false
EMIT_RULES=true
SETUP_GH_WORKFLOW=true
GH_WORKFLOW_LANG="nl"

usage() {
  echo "Usage: $0 [--minimal] /path/to/project [options]"
  echo ""
  echo "Options:"
  echo "  --minimal       Install ai-kit skeleton only (default)"
  echo "  --merge-skills  Symlink ai-kit skills individually (default; preserves custom skills; skipped when the Claude Code plugin serves skills)"
  echo "  --link-all      Symlink entire skills dir to ai-kit (greenfield / explicit replace)"
  echo "  --copy-skills   Copy skills into project instead of symlink"
  echo "  --no-skills     Skip .agents/skills, .claude/skills and .cursor/skills (use global install only)"
  echo "  --no-agents     Skip .claude/agents (Claude Code subagents)"
  echo "  --no-commands   Skip .claude/commands and .cursor/commands (slash commands)"
  echo "  --with-mcp      Copy baseline .cursor/mcp.json.template to .cursor/mcp.json (opt-in)"
  echo "  --no-rules      Skip emit-rules.sh (no canonical rules in this project)"
  echo "  --no-gh-workflow  Skip GH workflow setup (issue templates + DoR/DoD enforcement + auto-promote)"
  echo "  --gh-lang=en|nl Language for issue templates (default: nl)"
  echo ""
  echo "Configures Claude Code (.claude/skills + legacy .agents/skills) and Cursor (.cursor/skills)."
  echo "Full setup via /ai:setup in the agent."
  exit 1
}

TARGET=""

while [ $# -gt 0 ]; do
  case "$1" in
    --minimal) MINIMAL=true; shift ;;
    --merge-skills) SKILLS_MODE="merge-skills"; shift ;;
    --link-all) SKILLS_MODE="link-all"; shift ;;
    --copy-skills) COPY_SKILLS=true; SKILLS_MODE="link-all"; shift ;;
    --no-skills) NO_SKILLS=true; shift ;;
    --no-agents) NO_AGENTS=true; shift ;;
    --no-commands) NO_COMMANDS=true; shift ;;
    --with-mcp) WITH_MCP=true; shift ;;
    --no-rules) EMIT_RULES=false; shift ;;
    --no-gh-workflow) SETUP_GH_WORKFLOW=false; shift ;;
    --gh-lang=*) GH_WORKFLOW_LANG="${1#*=}"; shift ;;
    --gh-lang) GH_WORKFLOW_LANG="$2"; shift 2 ;;
    -h | --help) usage ;;
    -*)
      echo "Unknown option: $1" >&2
      usage
      ;;
    *)
      if [ -n "$TARGET" ]; then
        echo "Unexpected argument: $1" >&2
        usage
      fi
      TARGET="$1"
      shift
      ;;
  esac
done

if [ -z "$TARGET" ]; then
  usage
fi

if [ ! -d "$TARGET" ]; then
  echo "Creating $TARGET"
  mkdir -p "$TARGET"
fi

TARGET="$(cd "$TARGET" && pwd)"
CURSOR_BEFORE=false
[ -d "$TARGET/.cursor" ] && CURSOR_BEFORE=true
TPL="$AIKIT/context/templates"
if [ ! -d "$TPL" ]; then
  echo "template dir not found: $TPL (reinstall ai-kit or set AI_KIT_ROOT)" >&2
  exit 1
fi

if [ ! -f "$TARGET/AGENTS.md" ]; then
  command cp "$TPL/AGENTS.md.template" "$TARGET/AGENTS.md"
  echo "Created AGENTS.md"
fi

if [ ! -f "$TARGET/CLAUDE.md" ]; then
  command cp "$TPL/CLAUDE.md.template" "$TARGET/CLAUDE.md"
  echo "Created CLAUDE.md"
fi

mkdir -p "$TARGET/docs/agents"
# Agile workflow + triage-label mapping. verify-setup.sh checks both; without
# this copy they were verified but never produced. /ai:setup branch 9 fills in
# the framework section, branch 5 edits the label mapping. Only docs a skill
# reads are written; grill-with-docs creates CONTEXT.md on its first term.
for f in docs/agents/workflow.md docs/agents/triage-labels.md; do
  if [ -f "$TPL/$f" ]; then
    command cp -n "$TPL/$f" "$TARGET/$f" 2>/dev/null || true
  else
    echo "warn: template file not found: $TPL/$f" >&2
  fi
done

# Agent worktrees: .agents/worktrees (protocol) and .claude/worktrees (Claude
# Code isolation). Runner configs need their own exclude; /ai:doctor checks.
GITIGNORE="$TARGET/.gitignore"
for line in .agents/worktrees/ .claude/worktrees/; do
  grep -qxF -- "$line" "$GITIGNORE" 2>/dev/null && continue
  [ -s "$GITIGNORE" ] && [ -n "$(tail -c1 "$GITIGNORE")" ] && echo >> "$GITIGNORE"
  echo "$line" >> "$GITIGNORE"
  echo "Added $line to .gitignore"
done

if [ "$NO_SKILLS" = true ]; then
  echo "Skipped project skill links (--no-skills; use global ~/.claude/skills and ~/.agents/skills)"
elif [ "$SKILLS_MODE" = "link-all" ]; then
  link_skills_all "$TARGET/.claude" ".claude/skills" "$PRIMITIVES" "$COPY_SKILLS"
  link_skills_all "$TARGET/.agents" ".agents/skills" "$PRIMITIVES" "$COPY_SKILLS"
elif plugin_serves_skills; then
  echo "Skipped .claude/skills and .agents/skills merge (the Claude Code plugin serves ai-kit skills)"
else
  merge_skills "$TARGET/.claude" ".claude/skills" "$PRIMITIVES"
  merge_skills "$TARGET/.agents" ".agents/skills" "$PRIMITIVES"
fi

if [ "$NO_SKILLS" = false ]; then
  CURSOR_GLOBAL=false
  case "$AIKIT" in
    */plugins/cache/*)
      if [ "$COPY_SKILLS" = false ] && aikit_agents_skills_wanted; then
        install_dir_to "$PRIMITIVES/skills" "${HOME}/.agents/skills" >/dev/null
        cursor_global_holds_skills && CURSOR_GLOBAL=true
      fi
      ;;
  esac
  if [ "$CURSOR_GLOBAL" = true ]; then
    echo "Cursor skills served from ~/.agents/skills (project .cursor/skills skipped)"
  elif [ "$SKILLS_MODE" = "link-all" ]; then
    link_skills_all "$TARGET/.cursor" ".cursor/skills" "$PRIMITIVES" "$COPY_SKILLS"
  else
    merge_skills "$TARGET/.cursor" ".cursor/skills" "$PRIMITIVES"
  fi
fi

if [ "$NO_AGENTS" = true ]; then
  echo "Skipped project subagent links (--no-agents)"
else
  merge_agents "$TARGET/.claude" ".claude/agents" "$PRIMITIVES"
fi

if [ "$NO_COMMANDS" = true ]; then
  echo "Skipped project slash command links (--no-commands)"
else
  merge_commands "$TARGET/.claude" ".claude/commands" "$PRIMITIVES"
  merge_commands "$TARGET/.cursor" ".cursor/commands" "$PRIMITIVES"
fi

if [ "$WITH_MCP" = true ]; then
  if [ -f "$TARGET/.cursor/mcp.json" ] || [ -f "$TARGET/.mcp.json" ] || [ -f "$TARGET/.vscode/mcp.json" ]; then
    echo "Skipped mcp.json copy (existing MCP config detected)"
  elif [ -f "$TPL/.cursor/mcp.json.template" ]; then
    command cp "$TPL/.cursor/mcp.json.template" "$TARGET/.cursor/mcp.json"
    echo "Created .cursor/mcp.json (baseline — uncomment servers you want)"
  fi
fi

# ADR-0015: the global channel serves universal rules to Claude Code; Cursor
# has none, so it gets the full set, but only in a repo that already used it.
if [ "$EMIT_RULES" = true ]; then
  echo ""
  CLAUDE_RULE_SET=all
  global_rules_served && CLAUDE_RULE_SET=stack
  "$AIKIT/bin/emit-rules.sh" "$TARGET" --agents claude-code --set "$CLAUDE_RULE_SET" \
    || echo "warn: emit-rules.sh failed (non-fatal)"
  if [ "$CURSOR_BEFORE" = true ]; then
    "$AIKIT/bin/emit-rules.sh" "$TARGET" --agents cursor --set all --no-index \
      || echo "warn: emit-rules.sh failed (non-fatal)"
  fi
fi

# Tier-A: GH workflow hygiene (issue templates + DoR/DoD enforcement +
# auto-promote Backlog to Next). The script silent-skips on non-GitHub remotes,
# so it is safe to call unconditionally. Opt-out via --no-gh-workflow.
if [ "$SETUP_GH_WORKFLOW" = true ]; then
  echo ""
  "$AIKIT/bin/setup-gh-workflow.sh" "$TARGET" --lang "$GH_WORKFLOW_LANG" --quiet \
    || echo "warn: setup-gh-workflow.sh failed (non-fatal)"
fi

echo ""
echo "Bootstrap complete: $TARGET"
echo "Run /ai:setup to configure dev environment, Docker, tracker, and agile workflow."
