#!/usr/bin/env bash
# Resolve ai-kit installation root.
# Priority: AI_KIT_ROOT env → script location (bin/..) → ~/.config/ai-kit/root
#
# Script-location beats the global config file: when a bin/ script knows its
# own path, that authoritative — otherwise running `bash bin/foo.sh` in a dev
# clone resolves to the global install and silently uses the wrong libraries.

resolve_ai_kit_root() {
  local script_bin_dir="${1:-}"

  if [ -n "${AI_KIT_ROOT:-}" ] && [ -d "$AI_KIT_ROOT" ]; then
    cd "$AI_KIT_ROOT" && pwd
    return 0
  fi

  if [ -n "$script_bin_dir" ] && [ -d "$script_bin_dir" ]; then
    local resolved
    resolved="$(cd "$script_bin_dir/.." && pwd)"
    sync_plugin_current_link "$resolved"
    echo "$resolved"
    return 0
  fi

  local config="${HOME}/.config/ai-kit/root"
  if [ -f "$config" ]; then
    local from_config
    from_config="$(tr -d '[:space:]' < "$config")"
    if [ -n "$from_config" ] && [ -d "$from_config" ]; then
      cd "$from_config" && pwd
      return 0
    fi
  fi

  echo "ai-kit root not found. Set AI_KIT_ROOT or run install-global.sh" >&2
  return 1
}

# The plugin cache path carries the ai-kit version (.../ai/1.43.1), so a
# `/plugin update` deletes it and orphans every project symlink bootstrap
# pointed there directly (#114). Refresh a stable indirection symlink on
# every plugin-mode resolution instead — bootstrap-project.sh links project
# skills/agents/commands through it, so the next ai-kit invocation after an
# update repoints one symlink and heals every project, with no project-side
# action required.
sync_plugin_current_link() {
  local resolved_root="$1"
  case "$resolved_root" in
    */plugins/cache/*)
      local link="${HOME}/.config/ai-kit/plugin-current"
      mkdir -p "$(dirname "$link")"
      ln -sfn "$resolved_root" "$link"
      ;;
  esac
}

# ADR-0012: does *some* global channel already serve ai-kit skills
# without this project's involvement — the plugin (Claude Code only,
# cache dir only exists once actually installed) or the legacy
# symlink-install (`~/.config/ai-kit/root`, written only by
# install-global.sh)? Read-only fact, no side effects, no behavior change
# yet — phase (b) of the setup_mode decomposition.
global_channel_available() {
  plugin_serves_skills && return 0
  [ -f "${HOME}/.config/ai-kit/root" ] && return 0
  return 1
}

# The Claude Code plugin is installed, so it serves ai-kit skills.
plugin_serves_skills() {
  [ -d "${HOME}/.claude/plugins/cache/yusufkaracaburun/ai" ]
}

# ADR-0015: Claude Code already loads ai-kit's universal rules from the
# ~/.claude/rules/ai-kit link, unless the machine opted out.
global_rules_served() {
  [ -L "${HOME}/.claude/rules/ai-kit" ] && [ -d "${HOME}/.claude/rules/ai-kit/" ] \
    && [ ! -f "${HOME}/.config/ai-kit/no-global-rules" ]
}

# Is $1 a symlink into ai-kit's skills (plugin-current, this marketplace's cache
# or the clone in ~/.config/ai-kit/root)? A dead link is judged by its raw
# target, a live one by where it resolves.
aikit_skill_link() {
  local link="$1" target pc root real
  [ -L "$link" ] || return 1
  pc="${HOME}/.config/ai-kit/plugin-current"
  target="$(cd "$link" 2>/dev/null && pwd -P)" || target="$(readlink "$link")"
  case "$target" in
    "$pc"/*|*/plugins/cache/yusufkaracaburun/ai/*/skills|*/plugins/cache/yusufkaracaburun/ai/*/skills/*) return 0 ;;
  esac
  root="$(tr -d '[:space:]' < "${HOME}/.config/ai-kit/root" 2>/dev/null)"
  for root in "$pc" ${root:+"$root"}; do
    real="$(cd "$(resolve_primitives_root "$root")/skills" 2>/dev/null && pwd -P)" || continue
    case "$target" in "$real"|"$real"/*) return 0 ;; esac
  done
  return 1
}

# Cursor and Copilot have no plugin channel; both read ~/.agents/skills. True once
# it holds a live ai-kit skill link — the project .cursor/skills is then redundant.
cursor_global_holds_skills() {
  local link
  for link in "${HOME}/.agents/skills"/*; do
    [ -e "$link" ] && aikit_skill_link "$link" && return 0
  done
  return 1
}

aikit_hosts_file() { echo "${HOME}/.config/ai-kit/hosts"; }

aikit_host_valid() {
  case "$1" in claude|cursor|copilot|codex|gemini) return 0 ;; esac
  return 1
}

# Comma-separated hosts on stdin, one token per line on stdout. awk 1 ends the
# last line, so `read` keeps a host from a file saved without a trailing newline.
aikit_host_tokens() { tr ',' '\n' | tr -d '[:blank:]\r' | awk 1; }

# Hosts ai-kit serves on this machine, one per line: the hosts file (written
# by /ai:setup or install-global.sh) or, without it, detected.
aikit_hosts() {
  local f t
  f="$(aikit_hosts_file)"
  if [ -f "$f" ]; then
    while read -r t; do
      aikit_host_valid "$t" && echo "$t"
    done < <(aikit_host_tokens < "$f")
    return 0
  fi
  [ -d "${HOME}/.claude" ] && echo claude
  [ -d "${HOME}/.cursor" ] && echo cursor
  if [ -d "${HOME}/.copilot" ] || [ -d "${AIKIT_VSCODE_APP:-/Applications/Visual Studio Code.app}" ]; then
    echo copilot
  fi
  return 0
}

# Cursor, Copilot, Codex and Gemini all read ~/.agents/skills. Without a hosts
# file an existing ~/.agents counts too, as it did before the file existed.
aikit_agents_skills_wanted() {
  grep -qxE 'cursor|copilot|codex|gemini' <<<"$(aikit_hosts)" && return 0
  [ ! -f "$(aikit_hosts_file)" ] && [ -d "${HOME}/.agents" ]
}

# Writes nothing unless every token in $1 is a known host.
write_aikit_hosts() {
  local hosts t
  hosts="$(printf '%s' "$1" | tr -d '[:blank:]')"
  if [ -z "$hosts" ]; then
    echo "hosts: empty answer, nothing written" >&2
    return 1
  fi
  while read -r t; do
    if [ -z "$t" ]; then
      echo "hosts: empty host name, nothing written (use claude,cursor,copilot,codex,gemini)" >&2
      return 1
    fi
    if ! aikit_host_valid "$t"; then
      echo "hosts: unknown host '$t', nothing written (use claude,cursor,copilot,codex,gemini)" >&2
      return 1
    fi
  done < <(aikit_host_tokens <<<"$hosts")
  mkdir -p "$(dirname "$(aikit_hosts_file)")"
  printf '%s\n' "$hosts" > "$(aikit_hosts_file)"
}

write_ai_kit_root_config() {
  local root="$1"
  mkdir -p "${HOME}/.config/ai-kit"
  printf '%s\n' "$(cd "$root" && pwd)" > "${HOME}/.config/ai-kit/root"
}

# Where do skills/, agents/, commands/, hooks/ live?
# Dev clone: $AIKIT/workflow/<dir>
# Plugin install: $AIKIT/<dir>  (the workflow/ subdir IS the plugin root)
resolve_primitives_root() {
  local root="$1"
  if [ -d "$root/workflow/skills" ]; then
    echo "$root/workflow"
  else
    echo "$root"
  fi
}

# Read ai-kit version from VERSION (dev clone) or plugin.json (plugin install).
resolve_ai_kit_version() {
  local root="$1"
  if [ -f "$root/VERSION" ]; then
    tr -d '[:space:]' < "$root/VERSION"
  elif [ -f "$root/.claude-plugin/plugin.json" ]; then
    python3 -c "import json; print(json.load(open('$root/.claude-plugin/plugin.json'))['version'])"
  else
    echo "unknown"
  fi
}
