#!/usr/bin/env bash
# Diagnose ai-kit setup health: env, global install, project (if given).
# Exit 0 = all green; 1 = warnings; 2 = errors (fix before continuing).
#
# Note: -e is intentionally omitted — this is a diagnostic that must walk
# every check even when an earlier one fails. The exit code is computed
# from collected warning/error counters at the end, not from per-check
# short-circuits. Do not "fix" the missing -e.
set -uo pipefail

SCRIPT_BIN="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib/ai-kit-root.sh
source "$SCRIPT_BIN/lib/ai-kit-root.sh"
# shellcheck source=lib/setup-marker.sh
source "$SCRIPT_BIN/lib/setup-marker.sh"
# shellcheck source=lib/settings-hooks.sh
source "$SCRIPT_BIN/lib/settings-hooks.sh"
AIKIT="$(resolve_ai_kit_root "$SCRIPT_BIN")"
KIT_VERSION="$(resolve_ai_kit_version "$AIKIT")"

usage() {
  echo "Usage: $0 [path] [--project-only|--check-global]"
  echo ""
  echo "Diagnoses ai-kit env + (optionally) global install + project."
  echo ""
  echo "Mode detection:"
  echo "  --project-only    skip global-install checks (project-scoped install)"
  echo "  --check-global    force global-install checks even if marker says project-only"
  echo "  (none)            read setup_mode from <path>/.ai-kit-setup; default to checking"
}

MODE="auto"
TARGET=""
for arg in "$@"; do
  case "$arg" in
    -h|--help) usage; exit 0 ;;
    --project-only) MODE="project-only" ;;
    --check-global) MODE="check-global" ;;
    -*) echo "Unknown flag: $arg" >&2; usage; exit 2 ;;
    *)
      if [ -n "$TARGET" ]; then echo "Unexpected arg: $arg" >&2; usage; exit 2; fi
      TARGET="$arg"
      ;;
  esac
done

# `/ai:doctor` with no argument runs from the project — a cwd that carries a
# repo or an ai-kit marker is the project. Without this the project section
# is silently skipped and "all green" says nothing about the hooks.
if [ -z "$TARGET" ] && [ "$MODE" != "check-global" ] && { [ -d .git ] || [ -d .claude ] || [ -f .ai-kit-setup ]; }; then
  TARGET="$PWD"
fi

WARN=0
ERR=0
ok()   { echo "  ok    $*"; }
info() { echo "  info  $*"; }
warn() { echo "  warn  $*"; WARN=$((WARN + 1)); }
err()  { echo "  ERR   $*"; ERR=$((ERR + 1)); }

echo "ai-kit doctor"
echo "  root  $AIKIT (v$KIT_VERSION)"
echo ""

echo "Env"
if [ -n "${AI_KIT_ROOT:-}" ]; then
  if [ "$AI_KIT_ROOT" = "$AIKIT" ]; then
    ok "AI_KIT_ROOT matches resolved root"
  else
    warn "AI_KIT_ROOT=$AI_KIT_ROOT but resolved root is $AIKIT"
  fi
else
  if [ -f "$HOME/.config/ai-kit/root" ]; then
    _root_cfg="$(tr -d '[:space:]' < "$HOME/.config/ai-kit/root")"
    if [ -d "$_root_cfg" ]; then
      ok "AI_KIT_ROOT unset; fallback ~/.config/ai-kit/root works"
    else
      # A versioned plugin-cache path goes stale on every /plugin update;
      # the plugin-current symlink does not.
      warn "\$HOME/.config/ai-kit/root points at $_root_cfg (missing) — run: printf '%s\\n' \"\$HOME/.config/ai-kit/plugin-current\" > \"\$HOME/.config/ai-kit/root\""
    fi
  else
    # Script-location fallback resolved AIKIT successfully — globals are
    # optional, so this is advisory, not a warning. Counting it as a warn
    # caused project-only setups to exit 1 even when fully functional.
    info "AI_KIT_ROOT unset; using script-location fallback ($AIKIT). Run install-global.sh for global skill links if desired."
  fi
fi

if command -v python3 >/dev/null 2>&1; then
  ok "python3 available ($(python3 --version 2>&1))"
else
  err "python3 not on PATH — marker/upgrade/status scripts will fail"
fi
echo ""

HOSTS="$(aikit_hosts)"
if [ -f "$(aikit_hosts_file)" ]; then
  echo "Hosts (~/.config/ai-kit/hosts)"
  while read -r t; do
    [ -z "$t" ] || aikit_host_valid "$t" || warn "unknown host '$t' in ~/.config/ai-kit/hosts, ignored (use claude,cursor,copilot,codex,gemini)"
  done < <(aikit_host_tokens < "$(aikit_hosts_file)")
else
  echo "Hosts (detected)"
fi
for h in claude cursor copilot codex gemini; do
  if grep -qx "$h" <<<"$HOSTS"; then ok "$h installed"; else info "$h not used"; fi
done
CLAUDE_HOST=false
grep -qx claude <<<"$HOSTS" && CLAUDE_HOST=true

# A plugin cannot set env, so unset here means general-purpose subagents run on
# the lead's model (Opus) for every sweep.
subagent_model_in() {
  python3 -c 'import json,sys; sys.exit(0 if (json.load(open(sys.argv[1])).get("env") or {}).get("CLAUDE_CODE_SUBAGENT_MODEL") else 1)' "$1" 2>/dev/null
}
if [ "$CLAUDE_HOST" = true ]; then
  if [ -n "${CLAUDE_CODE_SUBAGENT_MODEL:-}" ] || subagent_model_in "$HOME/.claude/settings.json" \
    || { [ -n "$TARGET" ] && { subagent_model_in "$TARGET/.claude/settings.json" \
      || subagent_model_in "$TARGET/.claude/settings.local.json"; }; }; then
    ok "CLAUDE_CODE_SUBAGENT_MODEL set"
  else
    warn "CLAUDE_CODE_SUBAGENT_MODEL unset, general-purpose subagents run on the lead's model; run /ai:setup or add \"env\": {\"CLAUDE_CODE_SUBAGENT_MODEL\": \"sonnet\"} to .claude/settings.json"
  fi
fi
echo ""

# One line per dead symlink: the link, the target it lost, and a remedy
# that fits the case. A same-named file surviving elsewhere under the root
# means the target moved (Laravel Boost renaming .ai/ to .agents/, say)
# and the link can be repointed; nothing found means the link is dead
# weight. `ln -sfn` rather than rm + ln — rm is aliased interactive on
# many macs, where a pasted rm + ln recipe stalls on the prompt.
broken_link_detail() {
  local link="$1" root="$2" target replacement
  target="$(readlink "$link" 2>/dev/null || echo '<unreadable>')"
  replacement="$(find "$root" \
    \( -name .git -o -name node_modules -o -name vendor \) -prune -o \
    \( -type f -o -type d \) -name "$(basename "$link")" -print 2>/dev/null | head -2)"
  if [ "$(printf '%s' "$replacement" | grep -c . )" -eq 1 ]; then
    echo "${link#$root/} -> $target (dead; repoint: ln -sfn \"$replacement\" \"$link\")"
  else
    echo "${link#$root/} -> $target (dead, no unique replacement under $root; remove: rm -f \"$link\")"
  fi
}

# Decide whether to check globals.
#   1. CLI flags always win.
#   2. If a project marker has setup_mode=project-only, skip.
#   3. If a project marker has any OTHER setup_mode (solo-both, solo-global,
#      brownfield) — project explicitly opted into globals, so CHECK them even
#      if the machine has opted out. (Project intent beats machine preference.)
#      Exception: with the plugin installed, "globals" are served by the plugin,
#      not by ~/.claude/skills symlinks — a machine opt-out then means what it
#      says, whatever the project's setup_mode.
#   4. Otherwise (no project context, or marker has no setup_mode), respect
#      the machine-wide opt-out marker if present.
#   5. Otherwise, check globals as normal.
EFFECTIVE_MODE="$MODE"
SKIP_REASON=""
HAS_PROJECT_MODE=false
if [ "$EFFECTIVE_MODE" = "auto" ] && [ -n "$TARGET" ] && [ -f "$TARGET/.ai-kit-setup" ]; then
  setup_mode="$(marker_get "$TARGET/.ai-kit-setup" branches.setup_mode)" || exit 1
  if [ -n "$setup_mode" ]; then
    HAS_PROJECT_MODE=true
    if [ "$setup_mode" = "project-only" ]; then
      EFFECTIVE_MODE="project-only"
      SKIP_REASON="setup-mode is project-only (globals not required)"
    fi
  fi
fi
if [ "$EFFECTIVE_MODE" = "auto" ] && { [ "$HAS_PROJECT_MODE" = false ] || [ -d "$HOME/.claude/plugins/cache/yusufkaracaburun/ai" ]; } && [ -f "${HOME}/.config/ai-kit/no-globals" ]; then
  EFFECTIVE_MODE="project-only"
  SKIP_REASON="machine opt-out via ${HOME}/.config/ai-kit/no-globals"
fi

if [ "$EFFECTIVE_MODE" = "project-only" ]; then
  echo "Global install"
  echo "  info  skipped — ${SKIP_REASON:-setup-mode is project-only (globals not required)}"
  echo ""
else
  echo "Global install"
  GLOBAL_DIRS=()
  [ "$CLAUDE_HOST" = true ] && GLOBAL_DIRS+=("$HOME/.claude/skills")
  aikit_agents_skills_wanted && GLOBAL_DIRS+=("$HOME/.agents/skills")
  for d in ${GLOBAL_DIRS[@]+"${GLOBAL_DIRS[@]}"}; do
    if [ -d "$d" ]; then
      count="$(find "$d" -mindepth 1 -maxdepth 1 \( -type d -o -type l \) 2>/dev/null | wc -l | tr -d ' ')"
      aikit_links="$(find "$d" -mindepth 1 -maxdepth 1 -type l -exec readlink {} \; 2>/dev/null | grep -c "$AIKIT" || true)"
      if [ "$aikit_links" -gt 0 ]; then
        ok "$d — $count entries ($aikit_links linked to this ai-kit)"
      else
        warn "$d — $count entries but none link to $AIKIT (run install-global.sh, or use --project-only)"
      fi
    else
      warn "$d absent — run install-global.sh, or use --project-only if you don't want globals"
    fi
  done
  for d in "$HOME/.claude/skills" "$HOME/.agents/skills" "$HOME/.cursor/skills" "$HOME/.cursor/commands"; do
    [ -d "$d" ] || continue
    dead=()
    while IFS= read -r l; do
      [ -n "$l" ] && dead+=("$l")
    done < <(find "$d" -mindepth 1 -maxdepth 1 -type l ! -exec test -e {} \; -print 2>/dev/null)
    [ "${#dead[@]}" -gt 0 ] || continue
    warn "$d: ${#dead[@]} broken symlink(s), run install-global.sh to reclaim them"
    for l in "${dead[@]}"; do
      info "    $(broken_link_detail "$l" "$d")"
    done
  done
  echo ""
fi

echo "Plugin install"
PLUGIN_MANIFEST="$(resolve_primitives_root "$AIKIT")/.claude-plugin/plugin.json"
if [ -f "$PLUGIN_MANIFEST" ]; then
  PLUGIN_VER="$(python3 -c "import json; print(json.load(open('$PLUGIN_MANIFEST')).get('version','?'))" 2>/dev/null || echo "?")"
  if [ "$PLUGIN_VER" = "$KIT_VERSION" ]; then
    ok "plugin manifest present and matches VERSION ($PLUGIN_VER)"
  else
    warn "plugin manifest version $PLUGIN_VER != VERSION $KIT_VERSION (run sync-plugin-version.sh)"
  fi
else
  info "no plugin manifest at $PLUGIN_MANIFEST (plugin distribution skipped)"
fi

# Global rules (ADR-0015): ~/.claude/rules/ai-kit must point at the rules/
# payload of a version in the same plugin cache as this doctor; the hook
# re-points it at the newest at SessionStart and SessionEnd. The host loads
# ~/.claude/rules whatever a project's legacy setup_mode says (ADR-0012), so
# only the explicit --project-only flag skips this; the machine-wide
# no-globals opt-out is about skill symlinks, the hook ignores it, so the
# link is still reported under it.
GLOBAL_RULES_LINK="$HOME/.claude/rules/ai-kit"
GLOBAL_RULES_DIR="$(resolve_primitives_root "$AIKIT")/rules"
if [ "$MODE" = "project-only" ] || [ "$CLAUDE_HOST" = false ]; then
  :
elif ! global_channel_available; then
  info "global rules: no global channel on this machine (plugin not installed) — universal rules come from the project's .claude/rules"
elif [ -f "$HOME/.config/ai-kit/no-global-rules" ]; then
  info "global rules opted out ($AIKIT/bin/ai-kit-no-global-rules.sh off to resume)"
elif [ -e "$GLOBAL_RULES_LINK" ] && [ ! -L "$GLOBAL_RULES_LINK" ]; then
  warn "global rules: $GLOBAL_RULES_LINK is a real directory, not ai-kit's link — move it aside so the SessionStart hook can link the plugin's rules/"
elif [ -L "$GLOBAL_RULES_LINK" ]; then
  GLOBAL_RULES_TARGET="$(readlink "$GLOBAL_RULES_LINK")"
  if ! global_rules_served; then
    warn "global rules: $GLOBAL_RULES_LINK dangles ($GLOBAL_RULES_TARGET gone) — the next session start re-points it"
  elif [[ "$GLOBAL_RULES_DIR" == */plugins/cache/* && "$(cd "$GLOBAL_RULES_TARGET" && pwd -P)" != "$(cd "$GLOBAL_RULES_DIR/../.." && pwd -P)"/* ]]; then
    warn "global rules: $GLOBAL_RULES_LINK points at $GLOBAL_RULES_TARGET, outside the plugin cache; the next session start re-points it"
  else
    # A dev-clone doctor accepts a link into the plugin cache: the hook owns
    # the target, and only the plugin's own doctor knows the current version.
    ok "global rules linked — $GLOBAL_RULES_LINK → $GLOBAL_RULES_TARGET ($(find "$GLOBAL_RULES_TARGET/" -name '*.md' | wc -l | tr -d ' ') rules load in every session)"
  fi
else
  warn "global rules: $GLOBAL_RULES_LINK missing — start one Claude Code session with the plugin active (SessionStart hook links it), or: ln -sfn \"$GLOBAL_RULES_DIR\" \"$GLOBAL_RULES_LINK\""
fi

# ~/.agents/skills serves Cursor and Copilot; install_dir_to never overwrites a
# foreign entry there (Cursor mirrors its built-in review), so that name stays the host's.
# Info, not warn: Cursor puts its review back after every removal, so the user cannot fix it.
if cursor_global_holds_skills; then
  for entry in "$(resolve_primitives_root "$AIKIT")/skills"/*/; do
    name="$(basename "$entry")"
    dest="$HOME/.agents/skills/$name"
    if { [ -e "$dest" ] || [ -L "$dest" ]; } && ! aikit_skill_link "$dest"; then
      info "$name shadowed — ~/.agents/skills/$name is not ai-kit's, so Cursor and Copilot load that one instead"
    fi
  done
fi

# Detect a marketplace-installed ai-kit plugin coexisting with the
# symlink-install. Both work, but skill resolution gets confusing if the
# plugin and the symlinks point at different ai-kit clones.
#
# The marketplace dir is keyed by marketplace name (`yusufkaracaburun`),
# not plugin name — there is no `.../marketplaces/ai-kit` and never has
# been since the v3.0 rename (ADR-0004) moved the plugin from `ai-kit` to
# `ai@yusufkaracaburun`. The cache dir IS keyed by plugin name and only
# exists once the plugin is actually installed (not just the marketplace
# added), so it's the correct "is the plugin installed" signal.
INSTALLED_PLUGIN="$HOME/.claude/plugins/cache/yusufkaracaburun/ai"
if [ -d "$INSTALLED_PLUGIN" ] && [ "$EFFECTIVE_MODE" != "project-only" ]; then
  if [ -d "$HOME/.claude/skills" ]; then
    GLOBAL_AI_LINKS="$(find "$HOME/.claude/skills" -mindepth 1 -maxdepth 1 -type l -exec readlink {} \; 2>/dev/null | grep -c "$AIKIT" || true)"
    if [ "$GLOBAL_AI_LINKS" -gt 0 ]; then
      warn "both plugin ($INSTALLED_PLUGIN) and symlink-install ($HOME/.claude/skills) active — pick one channel for updates (ai-kit-no-globals.sh on suppresses globals)"
    fi
  fi
fi
echo ""

echo "Audit-architecture extensions"
# Orphan-extension check: if an audit-architecture/extensions/<stack>.md is
# on disk without the core audit-architecture/SKILL.md present, the extension
# loader will never see it (or worse — load it against a missing core).
# Warn so the install can be repaired before the next audit run.
# Use resolve_primitives_root so plugin-mode installs (skills at AIKIT/skills)
# are covered the same as dev-clone (skills at AIKIT/workflow/skills).
_audit_ext_root="$(resolve_primitives_root "$AIKIT")/skills"
if [ -d "$_audit_ext_root" ]; then
  _core_present=true
  [ -f "$_audit_ext_root/audit-architecture/SKILL.md" ] || _core_present=false
  _ext_count=0
  while IFS= read -r ext_skill; do
    [ -z "$ext_skill" ] && continue
    _ext_count=$((_ext_count + 1))
    _ext_name="audit-architecture-$(basename "$ext_skill" .md)"
    if [ "$_core_present" = false ]; then
      warn "orphan extension: $_ext_name present but core audit-architecture/ skill missing"
    fi
  done < <(find "$_audit_ext_root/audit-architecture/extensions" -mindepth 1 -maxdepth 1 -type f -name '*.md' 2>/dev/null)
  if [ "$_ext_count" -eq 0 ]; then
    info "no audit-architecture extensions bundled"
  elif [ "$_core_present" = true ]; then
    ok "audit-architecture core + $_ext_count extension(s) present"
  fi
else
  info "workflow/skills/ absent — audit-extension check skipped"
fi
echo ""

echo "Workflow text drift"
# Lint workflow/skills/**/*.md + workflow/commands/**/*.md for team-size
# "solo" / "single dev" / "single developer" tokens. Excludes lines that
# also carry the install-layout vocabulary `setup_mode=solo-*` (parent grill
# Branch 1 of ai-kit #52). Regression guardrail against future drift after
# the parent sweep. Always warn (yellow), never error.
_workflow_lint_root="$AIKIT"
if [ ! -d "$_workflow_lint_root/workflow/skills" ] && [ ! -d "$_workflow_lint_root/workflow/commands" ]; then
  info "workflow/ directories absent at $_workflow_lint_root — lint skipped"
else
  # Exclusions:
  #   - setup_mode / solo-both / solo-global / [solo- → install-layout vocab
  #     (parent grill Branch 1 — different axis, must remain documented)
  #   - solo-human                                      → rule-discussion idiom
  #   - single-dev shortcut                             → anti-pattern naming
  #   - / solo /                                        → project-shape bullet idiom
  #   - solo-lint:allow                                 → explicit per-line opt-out
  _hits="$(grep -rniE '\b(solo|single[ -]dev|single[ -]developer)\b' \
    "$_workflow_lint_root/workflow/skills" \
    "$_workflow_lint_root/workflow/commands" \
    2>/dev/null \
    | grep -viE 'setup_mode|solo-both|solo-global|\[solo-|solo-human|single-dev shortcut|/ solo /|solo-lint:allow' \
    || true)"
  if [ -z "$_hits" ]; then
    ok "no team-size solo/single-dev token in workflow/skills + workflow/commands"
  else
    _count="$(printf '%s\n' "$_hits" | wc -l | tr -d ' ')"
    warn "team-size solo/single-dev string in workflow/ ($_count hit$([ "$_count" = 1 ] || echo s) — the defaults assume 2 devs: one writer, one reviewer)"
    # Surface up to 3 hits so the user can see where to look without grep-ing.
    printf '%s\n' "$_hits" | head -3 | while IFS= read -r line; do
      info "    $line"
    done
    if [ "$_count" -gt 3 ]; then
      info "    … $((_count - 3)) more — re-run with: grep -rniE '\\\\b(solo|single[ -]dev|single[ -]developer)\\\\b' workflow/skills workflow/commands | grep -viE 'setup_mode|solo-both|solo-global|\\\\[solo-'"
    fi
  fi
fi
echo ""

if [ -n "$TARGET" ]; then
  if [ ! -d "$TARGET" ]; then
    err "Project path not a directory: $TARGET"
  else
    TARGET="$(cd "$TARGET" && pwd)"
    echo "Project: $TARGET"

    # Directories ai-kit writes into: */skills carries bootstrap-project.sh's
    # symlinks, */rules carries emit-rules.sh output. Both are scanned for
    # dead links — the rules directories were not, so the links ai-kit itself
    # emits went unchecked.
    for d in .claude/skills .agents/skills .cursor/skills .claude/rules .cursor/rules; do
      p="$TARGET/$d"
      if [ ! -d "$p" ]; then
        # */rules exists only once emit-rules.sh has run; a --no-rules project
        # legitimately has none, so absence there is not a finding.
        # .claude/skills and .agents/skills are pure duplication once ai-kit
        # is installed as a Claude Code plugin — the plugin already serves
        # /ai:* — so their absence is the healthy config, not a finding
        # (#114). Cursor has no plugin channel: .cursor/skills is redundant
        # only once ~/.agents/skills holds ai-kit's skills.
        #
        # ADR-0012 phase (d): global_channel_available is a machine fact
        # (is the plugin installed anywhere on this machine), not "is THIS
        # doctor invocation's own $AIKIT a plugin-cache path" — the old
        # `case "$AIKIT" in */plugins/cache/*)` check answered the wrong
        # question and missed the common case of running doctor from a dev
        # clone while the plugin is separately installed and active.
        case "$d" in
          */rules) ;;
          .claude/skills | .agents/skills)
            if global_channel_available; then
              info "$d absent — served by the ai-kit plugin"
            else
              warn "$d absent (run bootstrap-project.sh)"
            fi
            ;;
          *)
            if cursor_global_holds_skills; then
              info "$d absent — served by ~/.agents/skills"
            else
              warn "$d absent (run bootstrap-project.sh)"
            fi
            ;;
        esac
        continue
      fi
      entries="$(find "$p" -mindepth 1 -maxdepth 1 ! -name '.*' 2>/dev/null | wc -l | tr -d ' ')"
      broken_links=()
      while IFS= read -r l; do
        [ -n "$l" ] && broken_links+=("$l")
      done < <(find "$p" -mindepth 1 -maxdepth 1 -type l ! -exec test -e {} \; -print 2>/dev/null)
      if [ "${#broken_links[@]}" -gt 0 ]; then
        err "$d — ${#broken_links[@]} broken symlink(s)"
        for l in "${broken_links[@]}"; do
          info "    $(broken_link_detail "$l" "$TARGET")"
        done
      elif [ "$entries" -eq 0 ]; then
        warn "$d empty"
      else
        ok "$d — $entries entries resolve"
      fi
    done

    # Weaker signal: dead links in agent directories ai-kit does not own —
    # .junie/ belongs to Laravel Boost, for instance. They still cost the
    # agent whatever the target held, but repairing them is the owning tool's
    # call, so this warns and never errors.
    dot_dirs=()
    while IFS= read -r d; do
      [ -n "$d" ] && dot_dirs+=("$d")
    done < <(find "$TARGET" -mindepth 1 -maxdepth 1 -type d -name '.*' ! -name '.git' 2>/dev/null)
    unowned_links=()
    if [ "${#dot_dirs[@]}" -gt 0 ]; then
      while IFS= read -r l; do
        [ -z "$l" ] && continue
        case "${l#$TARGET/}" in
          .claude/skills/*|.agents/skills/*|.cursor/skills/*|.claude/rules/*|.cursor/rules/*) continue ;;
        esac
        unowned_links+=("$l")
      # `worktrees` is pruned alongside node_modules/vendor: git worktrees under
      # .claude/worktrees/ are transient scratch space for agent runs (and are
      # gitignored). They carry test fixtures with deliberately broken symlinks,
      # so scanning them reports a live agent's fixtures as project rot. (#145)
      done < <(find "${dot_dirs[@]}" \( -name node_modules -o -name vendor -o -name worktrees \) -prune -o \
        -type l ! -exec test -e {} \; -print 2>/dev/null)
    fi
    if [ "${#unowned_links[@]}" -gt 0 ]; then
      warn "${#unowned_links[@]} broken symlink(s) in agent directories ai-kit does not own"
      for l in "${unowned_links[@]}"; do
        info "    $(broken_link_detail "$l" "$TARGET")"
      done
    fi

    if [ -f "$TARGET/.ai-kit-setup" ]; then
      mver="$(marker_get "$TARGET/.ai-kit-setup" ai_kit_version '?')" || exit 1
      if [ "$mver" = "$KIT_VERSION" ]; then
        ok ".ai-kit-setup version matches ($mver)"
      else
        warn ".ai-kit-setup version $mver != ai-kit $KIT_VERSION — run ai-kit-upgrade.sh"
      fi
    else
      warn ".ai-kit-setup absent — /ai:setup not yet run"
    fi

    # The plugin's hooks.json serves these hooks (#205); a copy an older
    # /ai:setup left in the project fires next to it and never gets fixes.
    for _script in "${PLUGIN_HOOK_SCRIPTS[@]}"; do
      if [ -f "$TARGET/.claude/hooks/$_script" ]; then
        warn "stale project copy of ${_script%.sh} hook, run /ai:upgrade"
      fi
    done

    # vitest, jest, eslint flat config and tsc do not read .gitignore; without an
    # exclude they pick up files from a parallel worktree (#266).
    if [ -f "$TARGET/package.json" ]; then
      echo ""
      echo "Worktree excludes"
      for _tool in vitest jest eslint tsc; do
        _cfg="" _lead=""
        case "$_tool" in
          vitest)
            for _f in "$TARGET"/vitest.config.* "$TARGET"/vite.config.*; do
              [ -f "$_f" ] || continue
              case "$_f" in */vite.config.*) grep -qE '(^|[^[:alnum:]_])test[[:space:]]*:' "$_f" || continue ;; esac
              _cfg="$_f"; break
            done
            _snip='test: { exclude: [...configDefaults.exclude, ".agents/**", ".claude/**"] }' ;;
          jest)
            for _f in "$TARGET"/jest.config.*; do [ -f "$_f" ] && { _cfg="$_f"; break; }; done
            [ -n "$_cfg" ] || { grep -qE '"jest"[[:space:]]*:[[:space:]]*\{' "$TARGET/package.json" && _cfg="$TARGET/package.json"; }
            _lead='(<rootDir>)?/?'
            _snip='testPathIgnorePatterns: ["/node_modules/", "/.agents/", "/.claude/"]' ;;
          eslint)
            for _f in "$TARGET"/eslint.config.*; do [ -f "$_f" ] && { _cfg="$_f"; break; }; done
            _snip='{ ignores: [".agents/**", ".claude/worktrees/**"] }' ;;
          tsc)
            [ -f "$TARGET/tsconfig.json" ] && _cfg="$TARGET/tsconfig.json"
            _snip='"exclude": ["node_modules", ".agents", ".claude"]' ;;
        esac
        [ -n "$_cfg" ] || continue
        _missing=""
        for _d in agents claude; do
          grep -qE "[\"']$_lead\\.$_d(/worktrees)?/?(\\*\\*)?[\"']" "$_cfg" || _missing="$_missing${_missing:+ and }.$_d/worktrees"
        done
        if [ -z "$_missing" ]; then
          ok "$_tool excludes agent worktrees (${_cfg#"$TARGET"/})"
        else
          warn "$_tool picks up $_missing, add to ${_cfg#"$TARGET"/}: $_snip"
        fi
      done
    fi

    # ------------------------------------------------------------------
    # Single-dev drift — 3 checks. ai-kit issue #69 (parent #52).
    # All warn-only; never raise to error. Each gated on its preconditions
    # so local-only / fresh / non-admin / non-git repos see no false drift.
    # ------------------------------------------------------------------
    echo ""
    echo "Single-dev drift"
    if ! git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1; then
      info "skipped — not a git repo"
    else
      _gh_remote_url="$(git -C "$TARGET" remote get-url origin 2>/dev/null || true)"
      case "$_gh_remote_url" in
        *github.com*) _is_gh=true ;;
        *) _is_gh=false ;;
      esac

      # Check 1 — PR template absent (GH repos only).
      if [ "$_is_gh" = true ]; then
        _pr_tpl_found=false
        for p in "$TARGET/.github/PULL_REQUEST_TEMPLATE.md" \
                 "$TARGET/.github/pull_request_template.md" \
                 "$TARGET/docs/pull_request_template.md"; do
          [ -f "$p" ] && _pr_tpl_found=true
        done
        if [ "$_pr_tpl_found" = false ]; then
          warn "PR template missing at any honored .github path — run /ai:setup-gh-workflow"
        else
          ok "PR template present"
        fi
      else
        info "PR template check skipped — non-GitHub remote"
      fi

      # Check 2 — branch-protection off (requires gh + admin scope).
      if [ "$_is_gh" = true ] && command -v gh >/dev/null 2>&1 && gh auth status --hostname github.com >/dev/null 2>&1; then
        _owner_repo="$(printf '%s' "$_gh_remote_url" | sed -E 's#.*github\.com[:/]([^/]+/[^/]+)(\.git)?$#\1#' | sed 's/\.git$//')"
        _default_branch="$(gh api "repos/$_owner_repo" --jq .default_branch 2>/dev/null || echo "master")"
        # 200 → protected; 404 → not protected (drift); 403 → refused (skip, cause unknown).
        if _http_out="$(gh api "repos/$_owner_repo/branches/$_default_branch/protection" 2>&1 >/dev/null)"; then
          ok "branch-protection enabled on $_default_branch"
        else
          case "$_http_out" in
            *"HTTP 404"*|*"Not Found"*|*"Branch not protected"*|*"404:"*)
              warn "branch-protection off on $_owner_repo branch $_default_branch — run /ai:setup-gh-workflow"
              ;;
            *"HTTP 403"*|*"Forbidden"*|*"403:"*)
              info "branch-protection check skipped, the API refused (HTTP 403): $(printf '%s\n' "$_http_out" | head -1)"
              ;;
            *)
              info "branch-protection check inconclusive ($(printf '%s\n' "$_http_out" | head -1 | grep . || echo "no error output"))"
              ;;
          esac
        fi
      elif [ "$_is_gh" = true ]; then
        info "branch-protection check skipped — gh CLI not authenticated"
      else
        info "branch-protection check skipped — non-GitHub remote"
      fi

      # Check 3 — single-committer in last 30 days (>5 commits gate).
      if [ "$_is_gh" = true ]; then
        _commit_count="$(git -C "$TARGET" log --since=30.days --oneline 2>/dev/null | wc -l | tr -d ' ')"
        if [ "${_commit_count:-0}" -ge 5 ]; then
          _author_count="$(git -C "$TARGET" log --since=30.days --format=%ae 2>/dev/null | sort -u | wc -l | tr -d ' ')"
          if [ "${_author_count:-0}" -le 1 ]; then
            # One committer is a fact about the repo, not something documentation
            # can change — so the check tests the mitigation instead: is there a
            # written review practice that supplies the second pass? Grepping the
            # files the warning names keeps its own advice true; before this the
            # warning pointed at CLAUDE.md and never opened it, so following it
            # changed nothing and the hygiene score stayed capped.
            _cadence=false
            for _f in "$TARGET/CLAUDE.md" "$TARGET/AGENTS.md"; do
              [ -f "$_f" ] || continue
              if grep -qiE 'reviewer cadence|/ai:review|second pass|ai-as-reviewer|human sweep' "$_f" 2>/dev/null; then
                _cadence=true
                break
              fi
            done
            if [ "$_cadence" = true ]; then
              ok "single committer in last 30d ($_commit_count commits) — reviewer cadence documented"
            else
              warn "single-committer in last 30d ($_commit_count commits, 1 author) and no reviewer cadence documented — add one to CLAUDE.md or AGENTS.md (e.g. \"run /ai:review before a release\" or \"weekly human sweep\")"
            fi
          else
            ok "$_author_count distinct committers in last 30d"
          fi
        else
          info "committer check skipped — fewer than 5 commits in last 30d"
        fi
      fi
    fi
  fi
  echo ""
fi

if [ "$ERR" -gt 0 ]; then
  echo "Summary: $ERR error(s), $WARN warning(s) — fix errors before continuing"
  exit 2
elif [ "$WARN" -gt 0 ]; then
  echo "Summary: $WARN warning(s) — usable, but follow the suggested fixes"
  exit 1
else
  echo "Summary: all green"
  exit 0
fi
