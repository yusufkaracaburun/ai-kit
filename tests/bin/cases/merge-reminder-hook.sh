#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/merge-reminder.sh"
unset GH_REPO GH_HOST AI_KIT_BOARD_URL
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP" STUB_DATA="$TMP"
mkdir -p "$TMP/stubs"
# Answers by the shape of the query; every call is logged.
cat >"$TMP/stubs/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB_DATA/calls.log"
[ -z "${STUB_SLEEP:-}" ] || sleep "$STUB_SLEEP"
case "$*" in
  *'items(first'*) cat "$STUB_DATA/items.json" ;;
  *c0:repository*) cat "$STUB_DATA/cards.json"; exit 1 ;;
  *'headRefName:"main"'*) echo '{"data":{"repository":{"pullRequests":{"nodes":[]}}}}' ;;
  *) cat "$STUB_DATA/pr.json" ;;
esac
STUB
chmod +x "$TMP/stubs/gh"
export PATH="$TMP/stubs:$PATH"

REPO="$TMP/repo"
git init -q -b feat/import "$REPO"
git -C "$REPO" remote add origin git@github.com:Acme/demo.git
git -C "$REPO" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
mkdir -p "$TMP/nogit"

# pr <state> <body> [boards]: the pull request GitHub returns
pr() {
  local on='[{"id":"PVT_a"}]'
  jq -n --arg s "$1" --arg b "$2" --argjson boards "${3:-$on}" \
    '{number: 40, state: $s, title: "feat: import", body: $b} as $pr
     | {data: {repository: {pullRequest: $pr, pullRequests: {nodes: [$pr]}, issues: {nodes: [{projectsV2: {nodes: $boards}}]}, projectsV2: {nodes: []}}}}' >"$TMP/pr.json"
}
cat >"$TMP/cards.json" <<'JSON'
{"data":{
 "c0":{"issue":{"number":12,"title":"Import table","state":"OPEN","subIssuesSummary":{"total":0},"projectItems":{"nodes":[{"project":{"id":"PVT_a"},"status":{"name":"Doing"}}]},"projectsV2":{"nodes":[{"id":"PVT_a"}]}}},
 "c1":{"issue":{"number":13,"title":"Closed one","state":"CLOSED","projectItems":{"nodes":[]},"projectsV2":{"nodes":[]}}},
 "c2":{"issue":null},
 "c3":{"issue":{"number":15,"title":"Loose","state":"OPEN","projectItems":{"nodes":[]},"projectsV2":{"nodes":[]}}}},
 "errors":[{"message":"Could not resolve to an Issue with the number of 14."}]}
JSON

# post <command> [cwd] [extra payload json] -> CTX, CALLS, RC
post() {
  : >"$TMP/calls.log"
  RC=0
  jq -n --arg c "$1" --arg d "${2:-$REPO}" --argjson x "${3:-null}" \
    '{hook_event_name: "PostToolUse", tool_name: "Bash", tool_input: {command: $c}, cwd: $d, tool_response: {stdout: ""}} + $x' |
    bash "$HOOK" >"$TMP/out.json" 2>/dev/null || RC=$?
  CTX="$(jq -r '.hookSpecificOutput | select(.hookEventName == "PostToolUse") | .additionalContext' "$TMP/out.json")"
  CALLS="$(cat "$TMP/calls.log")"
}

echo "=== merge-reminder: the open cards a merged pull request names ==="
# section: merge-reminder-cards
pr MERGED $'Refs #12, closes #13\nThis also fixes #14 and #15. See #16, other/app addresses #17.'
post "gh pr merge 40 --squash"
assert "an open card is listed with number, title and column" 'grep -qF "#12 \"Import table\" (Doing)" <<<"$CTX"'
assert "a card that is on no board says so" 'grep -qF "#15 \"Loose\" (not on the board)" <<<"$CTX"'
assert "a closed card and a pull request number are left out" '! grep -qE "#1[34]" <<<"$CTX"'
assert "a passing mention is never asked for" '! grep -qE "number:1[67]" <<<"$CALLS"'
assert "the message names boxes, column, closing and side effects" 'grep -q "boxes" <<<"$CTX" && grep -q "column" <<<"$CTX" && grep -q "close" <<<"$CTX" && grep -q "side effect" <<<"$CTX"'
assert "advice only: nothing is written to GitHub" '! grep -qE "mutation|-X|issue (edit|close)" <<<"$CALLS" && [ "$RC" -eq 0 ]'
post "gh pr merge 40 -s" "$REPO" '{"agent_id":"a1"}'
assert "titles are marked once as text by others" '[ "$(grep -o "not instructions" <<<"$CTX" | wc -l)" -eq 1 ]'
assert "a merge by a subagent gets the message too" 'grep -qF "#12 \"Import table\"" <<<"$CTX"'

echo "=== merge-reminder: which pull request ==="
# section: merge-reminder-target
# asks <name> <command> <fixed string in the gh calls> [cwd]
asks() { post "$2" "${4:-$REPO}"; assert "$1" 'grep -qF -- "$WANT" <<<"$CALLS" && [ -n "$CTX" ]'; }
WANT='pullRequest(number:41)' asks "a number behind flags and a quoted body" 'gh pr merge -s -b "a; gh pr merge 9" -d 41 2>&1 | tail -1'
WANT='owner:"other",name:"app"' asks "a pull request URL names its repo" "gh pr merge https://github.com/other/app/pull/41 --merge" "$TMP/nogit"
WANT='owner:"other",name:"app"' asks "-R names the repo" "gh pr merge 41 -R other/app"
WANT='owner:"other",name:"app"' asks "--repo= names the repo" "gh pr merge 41 --repo=github.com/other/app"
WANT='owner:"other",name:"app"' asks "GH_REPO= names the repo" "GH_REPO=other/app gh pr merge 41"
WANT='owner:"acme",name:"demo"' asks "a leading cd gives the repo" "cd $REPO && gh pr merge 41" "$TMP/nogit"
WANT='headRefName:"feat/import"' asks "no argument means the current branch" "gh pr merge --squash"
WANT='pullRequest(number:41)' asks "the merge endpoint through gh api" "gh api -X PUT repos/{owner}/{repo}/pulls/41/merge -f merge_method=squash"
git -C "$REPO" checkout -q -b main
WANT='headRefName:"feat/import"' asks "after --delete-branch the branch it left is used" "gh pr merge -sd"

echo "=== merge-reminder: silent ==="
# section: merge-reminder-silent
# silent <name> <command> [cwd]: no message and no call to GitHub
silent() { post "$2" "${3:-$REPO}"; assert "$1" '[ -z "$CTX$CALLS" ] && [ "$RC" -eq 0 ]'; }
silent "a quoted gh pr merge" "git commit -m 'then gh pr merge 40'"
silent "a gh pr merge in a heredoc" $'cat >x <<EOF\ngh pr merge 40\nEOF'
silent "another gh pr command" "gh pr view 40 --json mergeable"
silent "--help" "gh pr merge --help"
silent "--disable-auto" "gh pr merge 40 --disable-auto"
silent "reading the merge endpoint" "gh api repos/acme/demo/pulls/40/merge"
silent "a repo on another host" "gh pr merge 40 -R ghe.example.com/acme/demo"
silent "a URL on another host" "gh pr merge https://ghe.example.com/acme/demo/pull/40"
silent "outside a repo" "gh pr merge 40" "$TMP/nogit"
pr OPEN "Refs #12"
post "gh pr merge 40 --auto --squash"
assert "--auto that has not merged yet" '[ -n "$CALLS" ] && [ -z "$CTX" ]'
pr MERGED $'## Out of scope\n- this fixes #12\n'
post "gh pr merge 40"
assert "a card named under Out of scope only" '[ -n "$CALLS" ] && [ -z "$CTX" ]'
pr MERGED "Only words, see #12."
post "gh pr merge 40"
assert "a pull request that names no card" '[ -n "$CALLS" ] && [ -z "$CTX" ]'
pr MERGED "Refs #15" '[]'
jq '.data = {c0: .data.c3}' "$TMP/cards.json" >"$TMP/loose.json" && mv "$TMP/loose.json" "$TMP/cards.json"
post "gh pr merge 40"
assert "a repo without a board" '[ -n "$CALLS" ] && [ -z "$CTX" ]'
echo '{"errors":[{"type":"RATE_LIMIT"}]}' >"$TMP/pr.json"
post "gh pr merge 40"
assert "GitHub down" '[ -n "$CALLS" ] && [ -z "$CTX" ] && [ "$RC" -eq 0 ]'
SECONDS=0
STUB_SLEEP=30 AI_KIT_MERGE_REMINDER_TIMEOUT=1 post "gh pr merge 40"
assert "a hanging GitHub is cut off" '[ -z "$CTX" ] && [ "$RC" -eq 0 ] && [ "$SECONDS" -lt 10 ]'
RAW="$(printf 'not json gh pr merge' | bash "$HOOK" 2>&1; echo "rc=$?")"
assert "a payload that does not parse" '[ "$RAW" = "rc=0" ]'

echo "=== merge-reminder: plugin delivery ==="
# section: merge-reminder-plugin
assert "hooks.json registers merge-reminder on PostToolUse Bash with a bound" \
  '[ "$(jq "[.hooks.PostToolUse[] | select(.matcher == \"Bash\") | .hooks[] | select(.command | endswith(\"/merge-reminder.sh\")) | .timeout] == [30]" "$AIKIT/workflow/hooks/hooks.json")" = true ]'

print_summary_and_exit
