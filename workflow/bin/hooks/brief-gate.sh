#!/usr/bin/env bash
# Claude Code PreToolUse hook on the spawn tool (Agent, and Task as an alias):
# a lead's brief (claim role=lead, bin/ai-kit-claim.sh) to builder, designer or
# explore, bare or with a plugin prefix, must carry the blocks "Decisions in
# force" and "Earlier research"; builder and designer also need "Existing to
# reuse" (ADR-0021). "none" is a valid entry. A build or design brief must also
# name the rule files in nested .claude/rules/ directories, or say per directory
# "<dir>: none apply", because a lead at the repo root never loads them.
# Each .agents/research/ path in the "Earlier research" block must exist in the
# repo or its main checkout; a ".." segment never counts. Form only: it does not judge whether the entries are true or complete.
#
# One denial names every missing part. Other subagent types, non-lead sessions
# and spawns from inside a subagent pass. Always exits 0; fails open (silent)
# without jq or on a payload that does not parse.
# Wired in workflow/hooks/hooks.json.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0
field() { jq -r "$1 // empty | strings" <<<"$payload" 2>/dev/null; }

[ -n "$(field .agent_id)" ] && exit 0
session="$(field .session_id)"
[ -n "$session" ] || exit 0
claim="${HOME}/.config/ai-kit/claims/${session//[^A-Za-z0-9_-]/_}.md"
[ -f "$claim" ] || exit 0
role="$(awk '
  NR==1 && /^---$/ { fm=1; next }
  fm && /^---$/ { exit }
  fm && index($0, "role: ") == 1 { print substr($0, 7); exit }
' "$claim" 2>/dev/null)"
[ "$role" = "lead" ] || exit 0

type="$(field .tool_input.subagent_type)"
case "$(printf '%s' "${type##*:}" | tr '[:upper:]' '[:lower:]')" in
  builder|designer) blocks=("Decisions in force" "Earlier research" "Existing to reuse"); build=1 ;;
  explore) blocks=("Decisions in force" "Earlier research"); build=0 ;;
  *) exit 0 ;;
esac
prompt="$(field .tool_input.prompt)"
# shellcheck source=../lib/has-block.sh
. "$(cd "$(dirname "$0")" && pwd)/../lib/has-block.sh" 2>/dev/null || exit 0

what() {
  case "$1" in
    "Decisions in force") echo "the recorded decisions that bind this task" ;;
    "Earlier research") echo "files on the topic, dropped candidates with the reason, what the lead looked at itself" ;;
    *) echo "the screen or code being replaced, the shared components, the project rule files for the target directory" ;;
  esac
}

missing=()
for b in "${blocks[@]}"; do
  has_block "$b" <<<"$prompt" || missing+=("\"$b\" ($(what "$b"))")
done

re_escape() { printf '%s' "$1" | sed 's/[][\.*^$+?(){}|]/\\&/g'; }
# names <path>: brief lines naming path whole or under the repo root, not as the tail of a longer path.
names() {
  grep -E "(^|[^[:alnum:]_./-]|$roots)$(re_escape "$1")([^[:alnum:]_/-]|\$)" <<<"$prompt"
}

cwd="$(field .cwd)"; cwd="${cwd:-$PWD}"
root=""
cdup="$(git -C "$cwd" rev-parse --show-cdup 2>/dev/null)" && root="$(cd "$cwd/$cdup" 2>/dev/null && pwd)" || root=""
[ -n "$root" ] && roots="$(re_escape "$root/")|$(re_escape "$(cd "$root" && pwd -P)/")"

notfound=()
if [ -n "$root" ]; then
  # Research lives in the main checkout, shared by its linked worktrees.
  main="$(cd "$cwd" && cd "$(git rev-parse --git-common-dir)/.." 2>/dev/null && pwd)" || main="$root"
  inside="$roots|$(re_escape "$main/")|$(re_escape "$(cd "$main" && pwd -P)/")"
  while IFS= read -r p; do
    p="${p%[.:]}"
    if grep -qE '(^|/)\.\.(/|$)' <<<"$p"; then notfound+=("$p"); continue; fi
    case "$p" in
      /*) grep -qE "^($inside)" <<<"$p" && [ -e "$p" ] || notfound+=("$p") ;;
      *) [ -e "$root/$p" ] || [ -e "$main/$p" ] || notfound+=("$p") ;;
    esac
  done < <(
    # The "Earlier research" block: its heading or label line up to the next heading or bold label, bulleted or not.
    awk '
      { s = tolower($0); sub(/^[ \t#*>_-]*/, "", s) }
      inblock && (/^[ \t]*#/ || /^[ \t]*([-*+][ \t]+)?\*\*[A-Za-z][^*]*(:\*\*|\*\*[ \t]*:)/) { exit }
      inblock { print; next }
      index(s, "earlier research") == 1 && substr(s, 17) ~ /^[*_ \t]*(:|$)/ { inblock = 1; print }
    ' <<<"$prompt" | grep -oE "[^][[:space:]\`\"'()<>,;|]*\.agents/research/[^][[:space:]\`\"'()<>,;|]*" | sort -u)
fi

unnamed=()
# Outside a repo, or with the repo at HOME, the scan would walk unrelated projects.
if [ "$build" -eq 1 ] && [ -n "$root" ] &&
   [ "$(cd "$root" && pwd -P)" != "$(cd "$HOME" 2>/dev/null && pwd -P)" ]; then
  while IFS= read -r dir; do
    dir="${dir#./}"
    files=()
    while IFS= read -r f; do files+=("${f#./}"); done < <(cd "$root" && find "./$dir" -name '*.md' \( -type f -o -type l \) 2>/dev/null | sort)
    [ "${#files[@]}" -gt 0 ] || continue
    covered=0
    for f in "${files[@]}"; do [ -n "$(names "$f")" ] && covered=1 && break; done
    [ "$covered" -eq 0 ] && grep -qiw 'none' <<<"$(names "$dir")" && covered=1
    [ "$covered" -eq 0 ] && unnamed+=("${files[@]}")
  done < <(
    # Same prune list as bin/ai-kit-nested-config.sh.
    cd "$root" && find . -mindepth 1 \
      \( -path ./.claude -o -path '*/.agents/worktrees' -o -path '*/.claude/worktrees' \
         -o -name node_modules -o -name vendor -o -name .git -o -name dist -o -name build -o -name fixtures \) -prune \
      -o -path '*/.claude/rules' -print -prune 2>/dev/null | sort)
fi

[ "${#missing[@]}" -eq 0 ] && [ "${#notfound[@]}" -eq 0 ] && [ "${#unnamed[@]}" -eq 0 ] && exit 0

reason="brief-gate: this lead brief to $type is not complete."
if [ "${#missing[@]}" -gt 0 ]; then
  list="$(printf '%s; ' "${missing[@]}")"
  reason+=" Missing or empty block(s): ${list%; }. Add each as a heading or label with at least one entry; \"none\" is a valid entry."
fi
if [ "${#notfound[@]}" -gt 0 ]; then
  list="$(printf '%s, ' "${notfound[@]}")"
  reason+=" Research file(s) under \"Earlier research\" not found in this repo: ${list%, }. Fix the path relative to the repo root, or create it first, or drop the entry."
fi
if [ "${#unnamed[@]}" -gt 0 ]; then
  list="$(printf '%s, ' "${unnamed[@]}")"
  reason+=" Nested rule files not named: ${list%, }. Under \"Existing to reuse\", name the ones that apply, or write \"<dir>/.claude/rules: none apply\" per directory."
fi
jq -n --arg r "$reason" \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
exit 0
