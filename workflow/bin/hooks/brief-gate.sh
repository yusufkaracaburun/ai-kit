#!/usr/bin/env bash
# Claude Code PreToolUse hook on the spawn tool (Agent, and Task as an alias):
# a lead's brief (claim role=lead, bin/ai-kit-claim.sh) to builder, designer or
# explore, bare or with a plugin prefix, must carry the blocks "Decisions in
# force" and "Earlier research"; builder and designer also need "Existing to
# reuse" (ADR-0021). "none" is a valid entry. A build or design brief must also
# name the rule files in nested .claude/rules/ directories, or say per directory
# "<dir>: none apply", because a lead at the repo root never loads them.
# Each .agents/research/ path in the "Earlier research" block (up to the next
# heading or block label; a path may hold spaces) must exist in the repo or its
# main checkout; a ".." segment never counts. A topic's candidates.md, or a path after
# "write", "append" or "output to" ("write it to <path>"), is output and may not exist yet. Form only: it does not judge
# whether the entries are true or complete. An explore denial also asks for a
# "## Dropped" section, which bin/hooks/report-gate.sh requires of the report.
#
# In a repo with its origin on github.com a build or design brief also needs a line
# "Card: #N" (more after a comma; owner/repo#N or an issue URL works too) or
# "Card: none". The first such line counts. Once the brief is accepted, each card
# moves to Doing through bin/ai-kit-issue-meta.sh, within one time limit for all.
# A failed or late move never holds the brief back: the session gets the command
# to run by hand. No board: no message.
#
# One denial names every missing part. Other subagent types, non-lead sessions
# and spawns from inside a subagent pass. Every call that passes, except one from
# inside a subagent, is noted in the session's recovery record (agent_dispatched
# in bin/lib/hook-common.sh); subagent-marker.sh notes the launch and the hand-back.
# Always exits 0; fails open (silent)
# without jq or on a payload that does not parse.
# Wired in workflow/hooks/hooks.json.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0
field() { jq -r "$1 // empty | strings" <<<"$payload" 2>/dev/null; }

[ -n "$(field .agent_id)" ] && exit 0
session="$(field .session_id)"
[ -n "$session" ] || exit 0
lib="$(cd "$(dirname "$0")" && pwd)/../lib"
# shellcheck source=../lib/hook-common.sh
. "$lib/hook-common.sh" 2>/dev/null || exit 0
# A call that passes goes into the session's recovery record; a denied one was never dispatched.
pass() { (agent_dispatched "$payload"); }
[ "$(claim_role "$session")" = "lead" ] || { pass; exit 0; }

type="$(field .tool_input.subagent_type)"
case "$(printf '%s' "${type##*:}" | tr '[:upper:]' '[:lower:]')" in
  builder|designer) blocks=("Decisions in force" "Earlier research" "Existing to reuse"); build=1 ;;
  explore) blocks=("Decisions in force" "Earlier research"); build=0; explore=1 ;;
  *) pass; exit 0 ;;
esac
prompt="$(field .tool_input.prompt)"
prompt="${prompt//$'\r'/}"
# shellcheck source=../lib/has-block.sh
. "$lib/has-block.sh" 2>/dev/null || exit 0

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
  grep -E "(^|[^[:alnum:]_./-]|$roots)(\./)?$(re_escape "$1")([^[:alnum:]_/-]|\$)" <<<"$prompt"
}

cwd="$(field .cwd)"; cwd="${cwd:-$PWD}"
root=""
cdup="$(git -C "$cwd" rev-parse --show-cdup 2>/dev/null)" && root="$(cd "$cwd/$cdup" 2>/dev/null && pwd)" || root=""
[ -n "$root" ] && roots="$(re_escape "$root/")|$(re_escape "$(cd "$root" && pwd -P)/")"

# The main checkout, which holds the research folder (same resolution as workflow/agents/explore.md):
# a submodule's own working dir, the parent of a normal .git, else this worktree's root (a bare repo).
main_checkout() {
  local common wt
  common="$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
  if wt="$(git --git-dir="$common" config core.worktree 2>/dev/null)"; then (cd "$common" && cd "$wt" && pwd)
  elif [ "${common##*/}" = .git ]; then dirname "$common"
  else printf '%s\n' "$root"
  fi
}

# found <path>: an existing research path inside the repo or its main checkout, without a ".." segment.
# Builtins only: it runs once per word of the text after a missing path.
dotdot='(^|/)\.\.(/|$)'
found() {
  [[ $1 =~ $dotdot ]] && return 1
  case "$1" in
    /*) [[ $1 =~ $inside ]] && [ -e "$1" ] ;;
    *) [ -e "$root/$1" ] || [ -e "$main/$1" ] ;;
  esac
}

# is_output <path>: a file the subagent is to create, a topic's candidates.md or a path
# right after the verb "write" or "append", or "output to" ("write the report to <path>").
is_output() {
  local l re="(^|[^a-z])((write|append)( (it|the|a|your) [a-z ]{0,30})? (to|into|in|at)?|output to) *[\`\"']?$"
  [[ $1 =~ (^|/)\.agents/research/[^/]+/candidates\.md$ ]] && return 0
  while IFS= read -r l; do
    [[ $l == *"$1"* ]] || continue
    shopt -s nocasematch
    [[ ${l%%"$1"*} =~ $re ]] && { shopt -u nocasematch; return 0; }
    shopt -u nocasematch
  done <<<"$research"
  return 1
}

notfound=()
if [ -n "$root" ]; then
  main="$(main_checkout)" && [ -n "$main" ] || main="$root"
  main_p="$(cd "$main" && pwd -P)"
  inside="^($roots|$(re_escape "$main/")|$(re_escape "$main_p/"))"
  research="$(block_text "Earlier research" <<<"$prompt")"
  # Repo prefixes go first, so an absolute path whose repo path holds a space reads as relative.
  for pre in "$(cd "$root" && pwd -P)/" "$root/" "$main_p/" "$main/"; do research="${research//"$pre"/}"; done
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    # A path may hold spaces: any run of up to 40 leading words that exists passes, stopping at a
    # word that ends in ":" (the cap keeps long prose linear). A missing one is named up to its
    # last word with a "/".
    read -ra words <<<"$c"
    p=""; name=""; n=0
    for w in "${words[@]}"; do
      found "${p:+$p }${w%[.:,]}" && continue 2
      p="${p:+$p }$w"
      { [ -z "$name" ] || [[ $w == */* ]]; } && name="$p"
      [[ $w == *: ]] && break
      n=$((n + 1)); [ "$n" -ge 40 ] && break
    done
    name="${name%[.:,]}"
    is_output "$name" || notfound+=("$name")
  done < <({
    grep -oE '`[^`]*\.agents/research/[^`]*`|"[^"]*\.agents/research/[^"]*"' <<<"$research" | sed 's/^.//; s/.$//'
    sed -E 's/`[^`]*`//g; s/"[^"]*"//g' <<<"$research" |
      awk -v re="[^ \t'()<>,;|]*\\.agents/research/" '{ gsub(re, "\n&"); print }' |
      grep -oE "[^][[:space:]\`\"'()<>,;|]*\.agents/research/[^][\`\"'()<>,;|]*"
  } | sort -u)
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
    # shellcheck disable=SC2154 # nested_prune comes from hook-common.sh
    cd "$root" && find . -mindepth 1 "${nested_prune[@]}" -o -path '*/.claude/rules' -print -prune 2>/dev/null | sort)
fi

# read_cards <text after the label>: fills cards; fails unless it is "none" or a list of issues.
# extra=1 when a number follows that is not in the comma list.
read_cards() {
  local v="${1//[*\`]/}" ref='^[[:space:],]*(#[1-9][0-9]*|[A-Za-z0-9._-]+/[A-Za-z0-9._-]+#[1-9][0-9]*|https://github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/issues/[1-9][0-9]*)([/?#][^[:space:],]*)?'
  cards=()
  [[ $v =~ ^[[:space:]_]*[Nn][Oo][Nn][Ee]([^[:alnum:]]|$) ]] && return 0
  while [[ $v =~ $ref ]]; do
    cards+=("${BASH_REMATCH[1]}")
    v="${v:${#BASH_REMATCH[0]}}"
  done
  [ "${#cards[@]}" -gt 0 ] || return 1
  [[ $v =~ \#[0-9] ]] && { extra=1; return 1; }
  [[ ! $v =~ ^[[:alnum:]_] ]]
}

cards=() card_line="" slug="" extra=""
if [ "$build" -eq 1 ] && [ -n "$root" ] && slug="$(github_slug "$root")"; then
  label='^[[:space:]]*([-*+][[:space:]]+|[0-9]+[.)][[:space:]]+)?[*_]*[Cc][Aa][Rr][Dd][*_]*:[*_]*(.*)$'
  while IFS= read -r l; do
    [[ $l =~ $label ]] && read_cards "${BASH_REMATCH[2]}" && { card_line=1; break; }
  done < <(grep -i 'card' <<<"$prompt")
else
  card_line=1
fi

if [ "${#missing[@]}" -eq 0 ] && [ "${#notfound[@]}" -eq 0 ] && [ "${#unnamed[@]}" -eq 0 ] && [ -n "$card_line" ]; then
  pass
  # hooks.json cancels the hook at 25s and drops its output.
  limit="${AI_KIT_BRIEF_CARD_TIMEOUT:-15}" start=$SECONDS message=""
  for card in ${cards[@]+"${cards[@]}"}; do
    [[ $card != \#* ]] || card="$slug$card"
    left=$((limit - (SECONDS - start))) said="out of time"
    [ "$left" -le 0 ] || said="$(cd "$root" && GH_HOST=github.com run_limited "$left" bash "$lib/../ai-kit-issue-meta.sh" "$card" --status Doing 2>&1)"
    # A clean move prints only its summary.
    rest="$(grep -v '^issue-meta: #[0-9]* set .*Status Doing' <<<"$said")"
    [[ $said == *"Status Doing"* && -z $rest ]] && continue
    case "$rest" in
      *"no board found"*) ;;
      *" is closed, not moved"*) message+="card $card is closed, so it was not moved to Doing. Check the Card: line."$'\n' ;;
      *"has no Status option"*) message+="card $card did not move to Doing (${rest//$'\n'/; })."$'\n' ;;
      *) message+="card $card did not fully move to Doing (${rest//$'\n'/; }). Run by hand: bash \"$(cd "$lib/.." && pwd)/ai-kit-issue-meta.sh\" $card --status Doing"$'\n' ;;
    esac
  done
  [ -z "$message" ] || jq -n --arg c "brief-gate: ${message%$'\n'}" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $c}}'
  exit 0
fi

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
if [ -z "$card_line" ] && [ -n "$extra" ]; then
  reason+=" The \"Card:\" line has another issue number after its list. Put every issue in the list (\"Card: #<issue>, #<issue>\") or take the other number off that line."
elif [ -z "$card_line" ]; then
  reason+=" No card line. Add one of these at the start of a line: \"Card: #<issue>\" with the issue this work belongs to (several: \"Card: #<issue>, #<issue>\"), or \"Card: none\"."
fi
[ "${explore:-0}" -eq 1 ] && reason+=" Also ask for a \"## Dropped\" section in the report: the report gate sends an explore report without one back once."
jq -n --arg r "$reason" \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
exit 0
