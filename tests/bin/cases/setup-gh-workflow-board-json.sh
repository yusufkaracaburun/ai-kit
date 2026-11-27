#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "=== setup-gh-workflow-board-json ==="
# section: setup-gh-workflow-board-json
mkdir -p "$TMP/stub-bin" "$TMP/project"
( cd "$TMP/project" && git init -q && git remote add origin git@github.com:acme/demo.git )
# $1 = ok|fail|none for gh project list, gqlfail for the Status field query.
# Plain auth status fails, as it does with a second GitHub host in hosts.yml.
stub_gh() {
  cat > "$TMP/stub-bin/gh" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"auth status --hostname github.com"*) exit 0 ;;
  *"auth status"*) exit 1 ;;
  *"project list"*)
    if [ "$1" = fail ]; then
      echo "HTTP 401: Bad credentials (https://api.github.com/graphql)" >&2
      echo "second line" >&2
      exit 1
    fi
    [ "$1" != none ] || { echo '{"projects":[]}'; exit 0; }
    cat <<'JSON'
{"projects":[{"number":7,"title":"demo board ''' with a \\\\ backslash"}]}
JSON
    ;;
  *"api graphql"*)
    if [ "$1" = gqlfail ]; then
      echo "HTTP 502: Bad Gateway (https://api.github.com/graphql)" >&2
      echo "second line" >&2
      exit 1
    fi
    cat <<'JSON'
{"data":{"repositoryOwner":{"projectV2":{"id":"PVT_7","url":"https://github.com/orgs/acme/projects/7","field":{"id":"F1","options":[{"id":"O1","name":"Backlog"},{"id":"O2","name":"Next"},{"id":"O3","name":"Doing"}]}}}}}
JSON
    ;;
  *) exit 0 ;;
esac
STUB
  chmod +x "$TMP/stub-bin/gh"
}
setup_run() {
  PATH="$TMP/stub-bin:$PATH" bash "$AIKIT/bin/setup-gh-workflow.sh" "$TMP/project" \
    --dry-run --no-labels --no-protection --no-pr-template 2>&1 || true
}

stub_gh ok
assert "stub title carries ''' and a backslash" \
  '"$TMP/stub-bin/gh" project list | python3 -c "import json,sys; t=json.load(sys.stdin)[\"projects\"][0][\"title\"]; sys.exit(0 if chr(39)*3 in t and chr(92) in t else 1)"'
OUT="$(setup_run)"
assert "board JSON with ''' and a backslash parses" 'echo "$OUT" | grep -q "found project #7"'
assert "Status field resolves Backlog and Next" 'echo "$OUT" | grep -q "STATUS_FIELD_ID=F1 NEXT=O2 BACKLOG=O1"'
assert "board is looked up for a user or an org owner" 'grep -q "repositoryOwner(login" "$AIKIT/bin/setup-gh-workflow.sh" && ! grep -q "user(login" "$AIKIT/bin/setup-gh-workflow.sh"'

real_run() {
  PATH="$TMP/stub-bin:$PATH" bash "$AIKIT/bin/setup-gh-workflow.sh" "$TMP/project" \
    --no-labels --no-protection --no-pr-template 2>&1 || true
}
printf '{"branches":{"main":"master"},"kit":"x"}\n' > "$TMP/project/.ai-kit-setup"
OUT="$(real_run)"
assert "board URL from the reply lands in config.yml" 'grep -q "url: https://github.com/orgs/acme/projects/7" "$TMP/project/.github/ISSUE_TEMPLATE/config.yml"'
assert "workflow gets the Next option id" 'grep -q "NEXT_OPTION_ID: \"O2\"" "$TMP/project/.github/workflows/auto-promote-ready.yml" && ! grep -q "\"AI_KIT_" "$TMP/project/.github/workflows/auto-promote-ready.yml"'
assert "board URL pinned in .ai-kit-setup, other keys kept" '[ "$(jq -r .branches.board_url "$TMP/project/.ai-kit-setup")" = https://github.com/orgs/acme/projects/7 ] && [ "$(jq -r .branches.main "$TMP/project/.ai-kit-setup")" = master ] && [ "$(jq -r .kit "$TMP/project/.ai-kit-setup")" = x ]'
command rm -rf "$TMP/project/.github" "$TMP/project/.ai-kit-setup"
printf '{"branches":{}}\n' > "$TMP/marker-target"
chmod 640 "$TMP/marker-target"
ln -s "$TMP/marker-target" "$TMP/project/.ai-kit-setup"
OUT="$(real_run)"
assert "a symlinked marker stays a symlink and keeps its mode" '[ -L "$TMP/project/.ai-kit-setup" ] && [ "$(jq -r .branches.board_url "$TMP/marker-target")" = https://github.com/orgs/acme/projects/7 ] && [ "$(stat -f %Lp "$TMP/marker-target" 2>/dev/null || stat -c %a "$TMP/marker-target")" = 640 ]'
command rm -f "$TMP/project/.ai-kit-setup"
printf '{"branches":{"board_url":"https://github.com/users/acme/projects/1"}}\n' > "$TMP/project/.ai-kit-setup"
OUT="$(real_run)"
assert "a board_url already set is left alone" '[ "$(jq -r .branches.board_url "$TMP/project/.ai-kit-setup")" = https://github.com/users/acme/projects/1 ]'
command rm -rf "$TMP/project/.github" "$TMP/project/.ai-kit-setup"
OUT="$(real_run)"
assert "no marker: no .ai-kit-setup is created" '[ ! -e "$TMP/project/.ai-kit-setup" ]'
command rm -rf "$TMP/project/.github"

stub_gh fail
OUT="$(setup_run)"
assert "gh error shows gh's first stderr line" 'echo "$OUT" | grep -qF "HTTP 401: Bad credentials"'
assert "gh error does not print gh's later lines" '! echo "$OUT" | grep -q "second line"'
assert "gh error is not reported as no board" '! echo "$OUT" | grep -q "no existing project board"'

stub_gh none
OUT="$(PATH="$TMP/stub-bin:$PATH" bash "$AIKIT/bin/setup-gh-workflow.sh" "$TMP/project" --no-labels --no-protection --no-pr-template 2>&1 || true)"
assert "no board: the drop says a later board needs --force" 'echo "$OUT" | grep -q "a board added later needs --force to restore the link"'
assert "no board: config.yml carries no placeholder and no board link" '! grep -q "AI_KIT_PROJECT_BOARD_URL\|Project board" "$TMP/project/.github/ISSUE_TEMPLATE/config.yml" && grep -q "^blank_issues_enabled: false" "$TMP/project/.github/ISSUE_TEMPLATE/config.yml"'
command rm -rf "$TMP/project/.github"

stub_gh gqlfail
OUT="$(setup_run)"
assert "graphql error shows gh's first stderr line" 'echo "$OUT" | grep -qF "HTTP 502: Bad Gateway"'
assert "graphql error does not print gh's later lines" '! echo "$OUT" | grep -q "second line"'
assert "graphql error is not reported as a missing Status field" '! echo "$OUT" | grep -q "could not resolve Status field"'

print_summary_and_exit
