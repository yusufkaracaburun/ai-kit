#!/usr/bin/env bash
# Claude Code hook on Bash for `gh issue create`, both events:
#   PreToolUse   denies a body that lacks the H2 headings of every .md template
#                in the repo's .github/ISSUE_TEMPLATE, or that it cannot read.
#                Where an epic template exists it also denies a story, task
#                or bug without --parent or a `<!-- parent: none -->` line. A body line `<!-- card: other -->`
#                passes.
#   PostToolUse  puts each new github.com issue on its repo's board in
#                Backlog through ai-kit-issue-meta.sh --only-unset, with the
#                type of the matched template. An issue without a type that is
#                already on a board is left alone. A failure is a message
#                with the issue URL, never a block.
#
# The template checks let a create in another repo (--repo, a leading cd),
# GH_REPO= in the call and `--web` through; the board step takes them all.
# lib/issue-card.pl holds the parsing for both events, and the known holes.
#
# The template checks are off by default: they fire only where .ai-kit-setup
# has branches.issue_card_hook = wired and the repo has .md templates with
# headings. The board step runs in every repo. Always exits 0; fails open
# without jq or perl (silent) and past the 2s parser alarm (a message).
# Wired in workflow/hooks/hooks.json.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"
[[ $payload =~ gh([[:space:]]|\\[nt])+issue([[:space:]]|\\[nt])+(create|new) ]] || exit 0
command -v jq >/dev/null 2>&1 && command -v perl >/dev/null 2>&1 || exit 0
cmd="$(jq -r '.tool_input.command // empty' <<<"$payload" 2>/dev/null)"
[[ $cmd =~ gh[[:space:]]+issue[[:space:]]+(create|new) ]] || exit 0
post=""
[ "$(jq -r '.hook_event_name // empty' <<<"$payload" 2>/dev/null)" != PostToolUse ] || post=1

# Marker, then templates; no body is parsed before both are there.
cwd="$(jq -r '.cwd // empty' <<<"$payload" 2>/dev/null)"
dir="${cwd:-$PWD}"
cd_re="^[[:space:]]*cd[[:space:]]+(\"([^\"\$\`\\]+)\"|'([^']+)'|([^][:space:]\"'\$\`\;&|()<>*?[]+))[[:space:]]*(&&|;|"$'\n'")"
if [[ $cmd =~ $cd_re ]]; then
  to="${BASH_REMATCH[2]}${BASH_REMATCH[3]}${BASH_REMATCH[4]}"
  [[ $to == \~/* ]] && to="$HOME${to#\~}"
  [[ $to == /* ]] || to="$dir/$to"
  [ -d "$to" ] && dir="$to"
fi
HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
card="" templates=()
# shellcheck source=../lib/setup-marker.sh
top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" &&
  . "$HOOK_DIR/../lib/setup-marker.sh" 2>/dev/null && marker_hook_on "$top" issue-card skipped &&
  templates=("$top"/.github/ISSUE_TEMPLATE/*.md) && [ -f "${templates[0]}" ] && [[ $cmd != *GH_REPO=* ]] && card=1
[ -n "$card$post" ] || exit 0
# shellcheck source=../lib/shell-mask.sh
. "$HOOK_DIR/../lib/shell-mask.sh" 2>/dev/null || exit 0

origin="$(git -C "${top:-/nonexistent}" remote get-url origin 2>/dev/null)"
origin="${origin%/}" origin="${origin%.git}"
[[ $origin =~ ([^/:]+/[^/]+)$ ]] && origin="$(tr '[:upper:]' '[:lower:]' <<<"${BASH_REMATCH[1]}")" || origin=""
not_checked() {
  echo "issue-card: the parser failed or timed out, this gh issue create was not checked" >&2
  exit 0
}
# URL="$(gh issue create ...)" is read as URL=$(gh issue create ...).
unwrap='BEGIN { alarm 2 } s/"\$\((?=\s*gh\s+issue\s)((?:[^()"\x27]++|"[^"]*+"|\x27[^\x27]*+\x27)*+)\)"/\$($1)/g'
masked="$(perl -0777 -pe "$unwrap" <<<"$cmd" | mask_shell)" || not_checked
found=""
[ -z "$card" ] || found="$(perl "$HOOK_DIR/../lib/issue-card.pl" "$SHELL_PREFIX_RE" "$dir" "$origin" "${templates[@]}" <<<"$masked")" || not_checked

# card_type <template>: the issue type its file name stands for, empty if unknown
card_type() {
  case "${1##*/}" in
    epic.*) echo Epic ;;
    story.*) echo Story ;;
    bug.*) echo Bug ;;
    task.*|spike.*|idea.*) echo Task ;;
  esac
}

has_epic=""
[ -f "$top/.github/ISSUE_TEMPLATE/epic.md" ] || [ -f "$top/.github/ISSUE_TEMPLATE/epic.en.md" ] && has_epic=1
reasons="" types=() parents=()
while IFS=$'\x1f' read -r kind file detail parent any_parent; do
  type=""
  case "$kind" in
    '') continue ;;
    ok) type="$(card_type "$file")" ;;
    unreadable) reasons+="issue-card [unreadable]: cannot read the body of this gh issue create: $detail. Write the body to a file in an earlier call and pass its literal path, for example: gh issue create --title \"Title\" --body-file /tmp/issue-body.md"$'\n' ;;
    missing) reasons+="issue-card [missing headings]: the body lacks $detail. Closest template: ${file#"$top"/}. Keep every ## heading of one template in .github/ISSUE_TEMPLATE, then create the issue again."$'\n' ;;
  esac
  # a missing-headings card is judged by its closest template; an unreadable one has none
  [[ -n $has_epic && -z $any_parent && ${file##*/} =~ ^(story|task|bug)\. ]] &&
    reasons+="issue-card [no parent]: a $(card_type "$file") card in a repo with epics hangs under an epic. Add --parent <epic>: the epic of the area it touches, else the repo's maintenance epic. Only when no epic fits, put the line <!-- parent: none --> in the body."$'\n'
  types+=("$type") parents+=("$parent")
done <<<"$found"

if [ -z "$post" ]; then
  [ -z "$reasons" ] || jq -n --arg r "${reasons%$'\n'}" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
fi

# Only creates outside quotes and heredocs count; each prints its URL as a line of its own.
creates="$(grep -oE 'gh[[:space:]]+issue[[:space:]]+(create|new)([[:space:]]|$)' <<<"$masked" | wc -l | tr -d ' ')"
[ "$creates" -gt 0 ] || exit 0
urls=() repos=() other_hosts=0
stdout="$(jq -r '.tool_response | if type == "object" then .stdout // empty else empty end' <<<"$payload" 2>/dev/null)"
url_re='^https://([A-Za-z0-9.-]+)/([A-Za-z0-9._-]+/[A-Za-z0-9._-]+)/issues/[0-9]+$'
while IFS= read -r line; do
  line="${line%$'\r'}"
  [[ $line =~ $url_re ]] || continue
  if [ "${BASH_REMATCH[1]}" != github.com ]; then
    other_hosts=$((other_hosts + 1))
  elif [[ " ${urls[*]-} " != *" $line "* ]]; then
    urls+=("$line") repos+=("$(tr '[:upper:]' '[:lower:]' <<<"${BASH_REMATCH[2]}")")
  fi
done <<<"$stdout"
# The parser's types pair with this repo's URLs in order, so only a full match gets them.
own=0
for r in ${repos[@]+"${repos[@]}"}; do [ "$r" != "$origin" ] || own=$((own + 1)); done
[ "$own" -eq "${#types[@]}" ] || types=() parents=()

# Runs a command in its own process group, killed as a whole at the limit.
# shellcheck disable=SC2016
limit='my $t = shift; my $p = fork // exit 1; if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
  $SIG{ALRM} = sub { kill "TERM", -$p; print "issue-meta: timed out after ${t}s\n"; exit 124 };
  alarm $t; waitpid $p, 0; exit $? >> 8'
out="" spent=$SECONDS j=0
if [ $((${#urls[@]} + other_hosts)) -ne "$creates" ]; then
  out="found $((${#urls[@]} + other_hosts)) issue URLs for $creates gh issue create; nothing set. Run ai-kit-issue-meta.sh <url> --status Backlog on each new issue."
else
  for i in "${!urls[@]}"; do
    # hooks.json cancels the hook at 60s and drops its output.
    ((SECONDS - spent < 35)) || { out+="out of time, nothing set on ${urls[i]}"$'\n'; continue; }
    extra=()
    if [ "${#types[@]}" -gt 0 ] && [ "${repos[i]}" = "$origin" ]; then
      extra=(${types[j]:+--type "${types[j]}"} ${parents[j]:+--parent "${parents[j]}"})
      j=$((j + 1))
    else
      # projectItems misses a card on another owner's board; issue-meta's add then returns that card.
      on="$(perl -e "$limit" "${AI_KIT_GH_TIMEOUT:-10}" gh issue view "${urls[i]}" --json projectItems --jq '.projectItems | length' 2>/dev/null)"
      [[ $on =~ ^[1-9] ]] && continue
    fi
    out+="${urls[i]}: $(perl -e "$limit" "${AI_KIT_ISSUE_CARD_TIMEOUT:-20}" bash "$HOOK_DIR/../ai-kit-issue-meta.sh" "${urls[i]}" --only-unset --status Backlog \
      ${extra[@]+"${extra[@]}"} 2>&1)"$'\n'
  done
fi
[ -z "${out//$'\n'/}" ] || jq -n --arg c "issue-card: ${out%$'\n'}" \
  '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $c}}'
exit 0
