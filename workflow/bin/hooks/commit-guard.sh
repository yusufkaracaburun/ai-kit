#!/usr/bin/env bash
# Claude Code PreToolUse hook on Bash: denies `git commit -a` / `--all` (also
# in a short-flag group like -am or -va) and `--no-verify` on git commit, push
# or merge, plus `git commit -n`, its short form. Each segment of a chain is
# checked; quoted text is masked, so a commit message naming -a passes.
#
# Known holes: `bash -c "git commit -a"`, abbreviated long options
# (`--no-verif`), `--no-verify=<value>`, `git -c core.hooksPath=... commit`
# and a script that commits internally pass. Humans are covered
# by the CI gate, not here.
#
# Not marker-gated: the rule holds in every repo. Always exits 0; fails open
# (silent) without jq or perl. Wired in workflow/hooks/hooks.json.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload" 2>/dev/null)"
[ -z "$cmd" ] && exit 0

command -v perl >/dev/null 2>&1 || exit 0
hook_dir="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=../lib/shell-mask.sh
. "$hook_dir/../lib/shell-mask.sh" 2>/dev/null || exit 0
masked="$(mask_shell <<<"$cmd")"

deny() {
  jq -n --arg r "commit-guard: $1" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}
deny_all() { deny "git commit -a stages every modified tracked file, also another session's work. Stage by path (git add <path>), then git commit without -a."; }
deny_no_verify() { deny "--no-verify skips the git hooks. Fix the failing hook at its cause, or fix a wrong hook in its own commit."; }

check() {
  local -a w
  local i=1 sub a j c
  read -r -a w <<<"$1"
  [[ ${w[0]} == git || ${w[0]} == */git ]] || return 0
  while [ "$i" -lt "${#w[@]}" ]; do
    case "${w[i]}" in
      -C|-c|--git-dir|--work-tree|--namespace) i=$((i + 2)) ;;
      -*) i=$((i + 1)) ;;
      *) break ;;
    esac
  done
  sub="${w[i]:-}"
  [[ $sub == commit || $sub == push || $sub == merge ]] || return 0
  for ((i = i + 1; i < ${#w[@]}; i++)); do
    a="${w[i]}"
    case "$a" in
      --) return 0 ;;
      --no-verify) deny_no_verify ;;
      --all) [ "$sub" = commit ] && deny_all ;;
      --*) ;;
      -?*)
        [ "$sub" = commit ] || continue
        for ((j = 1; j < ${#a}; j++)); do
          c="${a:j:1}"
          case "$c" in
            a) deny_all ;;
            n) deny_no_verify ;;
            u|S) break ;;
            m|F|c|C|t)
              [ "$j" -eq $((${#a} - 1)) ] && i=$((i + 1))
              break ;;
          esac
        done ;;
    esac
  done
}

split_re=$'^([^;&|()\n]*)([;&|()\n]*)'
left="$masked"
while [ -n "$left" ]; do
  [[ $left =~ $split_re ]]
  seg="${BASH_REMATCH[1]}"
  left="${left:$((${#BASH_REMATCH[1]} + ${#BASH_REMATCH[2]}))}"
  while [[ $seg =~ $SHELL_PREFIX_RE ]]; do seg="${BASH_REMATCH[3]}"; done
  [[ $seg == *[![:space:]]* ]] && check "$seg"
done
exit 0
