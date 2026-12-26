#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

SCRIPT="$AIKIT/bin/ai-kit-board-drift.sh"
unset GH_HOST AI_KIT_BOARD_URL AI_KIT_SESSION_ID XDG_CACHE_HOME CLAUDE_CONFIG_DIR
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP" STUB_DATA="$TMP"
CLAIMS="$TMP/.config/ai-kit/claims"
mkdir -p "$TMP/stubs" "$CLAIMS" "$TMP/.claude/sessions"
cat >"$TMP/stubs/gh" <<'STUB'
#!/usr/bin/env python3
"""GitHub with one board: answers each query from board.json and the issue numbers asked for."""
import json, os, re, sys, time
data = os.environ["STUB_DATA"]
query = sys.argv[-1]
with open(data + "/calls.log", "a") as log:
    log.write(query + "\n")
time.sleep(int(os.environ.get("STUB_SLEEP", "0")))
if os.environ.get("STUB_DOWN"):
    sys.exit("gh: HTTP 502")
world = json.load(open(data + "/board.json"))
options = lambda b: {"options": [{"name": n} for n in world.get("columns_of", {}).get(b, world["columns"])]}
board = [{"id": b, "field": options(b)} for b in world["boards"]]
cards = {int(n): c for n, c in world["cards"].items()}
# {board: column} of a card; "on" names them one by one.
places = lambda c: {} if c.get("absent") else c.get("on") or {b: c.get("column") for b in world["boards"]}
status = lambda column: {"name": column} if column else None
on_boards = lambda c: {"nodes": [{"id": b, "field": options(b)} for b in places(c)]}
if "items(first" in query:
    asked = re.search(r'node\(id:"(\w+)"', query)[1]
    items = [{"content": {"number": n, "subIssuesSummary": {"total": c.get("subs", 0)}, "projectsV2": on_boards(c)}, "status": status(places(c)[asked])}
             for n, c in cards.items() if c.get("state", "OPEN") == "OPEN" and asked in places(c) and places(c)[asked] not in ("Backlog", "Todo")]
    out = {"node": {"field": options(asked), "items": {"pageInfo": {"hasNextPage": False}, "nodes": items}}}
elif "c0:" in query:
    out = {}
    for alias, number in re.findall(r"(c\d+):.*?number:(\d+)", query):
        c = cards.get(int(number))
        out[alias] = {"issue": c and {"number": int(number), "title": c["title"], "state": c.get("state", "OPEN"),
            "projectItems": {"nodes": [] if c.get("hidden") else [{"project": {"id": b, "field": options(b)}, "status": status(col)} for b, col in places(c).items()]},
            "projectsV2": on_boards(c)}}
else:
    out = {"search": {"pageInfo": {"hasNextPage": False}, "nodes": world["merged"]},
           "pin": {"projectV2": board[0] if board else None},
           "repository": {"pullRequests": {"nodes": world["open"]}, "projectsV2": {"nodes": board},
                          "issues": {"nodes": [{"projectsV2": {"nodes": [{"id": b} for b in on]}} for on in world.get("newest", [world["boards"]])]}}}
print(json.dumps({"data": out}))
STUB
chmod +x "$TMP/stubs/gh"
export PATH="$TMP/stubs:$PATH"

REPO="$TMP/demo"
git init -q -b main "$REPO"
git -C "$REPO" remote add origin https://github.com/Acme/demo.git
git -C "$REPO" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init

# world <merged PR body> [open PRs json] [boards json]
CARDS='{
  "10":{"title":"Import table","column":"Backlog"}, "11":{"title":"Export","column":"Next"},
  "12":{"title":"No column"}, "13":{"title":"Loose","absent":true},
  "14":{"title":"In review","column":"Blocked"}, "15":{"title":"Shipped","column":"Backlog","state":"CLOSED"},
  "16":{"title":"Hidden backlog","column":"Backlog","hidden":true}, "17":{"title":"Hidden next","column":"Next","hidden":true},
  "18":{"title":"Finished","column":"Next"}, "19":{"title":"Rest is planned","column":"Next"}}'
world() {
  local none='[]' one='["PVT_a"]'
  jq -n --arg b "$1" --argjson o "${2:-$none}" --argjson boards "${3:-$one}" --argjson c "$CARDS" \
    '{merged: [{number: 40, body: $b}], open: $o, boards: $boards, cards: $c, columns: ["Backlog", "Next", "Doing"]}' >"$TMP/board.json"
}
drift() {
  : >"$TMP/calls.log"
  RC=0
  OUT="$(bash "$SCRIPT" "${1:-$REPO}" 2>"$TMP/err")" || RC=$?
  NOTICES="$(grep -c "not instructions" <<<"$OUT")" || true
  OUT="$(grep -v "not instructions" <<<"$OUT")" || true
  ERR="$(cat "$TMP/err")" CALLS="$(cat "$TMP/calls.log")"
}

echo "=== board-drift: merged pull requests ==="
# section: board-drift-merged
world $'Refs #10, #11, #12 and closes #18, refs #19\n- refs #13\n* **Fixes** https://github.com/acme/demo/issues/16\n1. resolves acme/demo#17\nRefs #14\nCloses #15'
drift
assert "one line per card with number, title, column and evidence, none for a card on Next that is only named with refs" '[ "$OUT" = "#10 \"Import table\" (Backlog): merged PR #40
#12 \"No column\" (no status): merged PR #40
#13 \"Loose\" (not on the board): merged PR #40
#16 \"Hidden backlog\" (Backlog): merged PR #40
#17 \"Hidden next\" (Next): merged PR #40
#18 \"Finished\" (Next): merged PR #40" ] && [ "$RC" -eq 0 ] && [ -z "$ERR" ]'
assert "three calls to GitHub, none of them a write" '[ "$(wc -l <<<"$CALLS")" -eq 3 ] && ! grep -q mutation <<<"$CALLS"'
assert "the search asks for the last 7 days" 'grep -qE "is:merged merged:>=20[0-9-]{8}T" <<<"$CALLS"'
world "Refs #11"
jq '.merged += [{number: 41, body: "Closes #11"}]' "$TMP/board.json" >"$TMP/w.json" && mv "$TMP/w.json" "$TMP/board.json"
drift
assert "a card on Next is listed once one of its pull requests closes it" '[ "$OUT" = "#11 \"Export\" (Next): merged PR #40, merged PR #41" ]'
world $'This also closes #10.\nSee #11\nRefs other/app#12\n<!--\nCloses #13\n-->\n```\nCloses #10\n```\n## Out of scope\n- Refs #11\n### Later\nText\n\n**Out of scope:**\nCloses #16\n\nBuiten scope\n- refs #17'
drift
assert "mid-line, see, other repo, comment, code and out-of-scope mentions do not count" '[ -z "$OUT$ERR" ] && [ "$RC" -eq 0 ]'
world $'## Out of scope\n- Refs #11\n\n## Issues\nRefs #10'
drift
assert "a heading after Out of scope counts again" '[ "$OUT" = "#10 \"Import table\" (Backlog): merged PR #40" ]'

CARDS='{"16":{"title":"Hidden","column":"Todo","hidden":true},"18":{"title":"Seen","column":"Todo"},"19":{"title":"Planned","column":"Todo"},
  "20":{"title":"Idle","column":"In Progress"}}'
world $'Closes #16, #18, refs #19'
jq '.columns = ["Todo", "In Progress", "Done"]' "$TMP/board.json" >"$TMP/todo.json" && mv "$TMP/todo.json" "$TMP/board.json"
drift
assert "on a board without the kit's columns Todo counts as Next and In Progress as Doing" '[ "$(grep "^#" <<<"$OUT")" = "#16 \"Hidden\" (Todo): merged PR #40
#18 \"Seen\" (Todo): merged PR #40" ] && grep -qF "1 (#20)" <<<"$OUT"'
assert "its Todo column is not read through" 'grep -qF -- "-status:Backlog,Todo" <<<"$CALLS"'
jq '.columns = ["Todo", "Backlog", "Next", "In Progress", "Doing"]' "$TMP/board.json" >"$TMP/todo.json" && mv "$TMP/todo.json" "$TMP/board.json"
jq '.cards["18"].column = "Todo" | del(.cards["16"])' "$TMP/board.json" >"$TMP/todo.json" && mv "$TMP/todo.json" "$TMP/board.json"
drift
assert "beside the kit's own columns Todo and In Progress are left alone" '[ -z "$OUT$ERR" ]'

echo "=== board-drift: two boards, the one ai-kit-issue-meta.sh would move the card on ==="
# section: board-drift-two-boards
CARDS='{"10":{"title":"In step","on":{"PVT_a":"Backlog","PVT_b":"Doing"}}, "11":{"title":"Behind","on":{"PVT_a":"Doing","PVT_b":"Backlog"}},
  "12":{"title":"Only on a","on":{"PVT_a":"Next"}}, "13":{"title":"Hidden","hidden":true,"on":{"PVT_a":"Backlog","PVT_b":"Doing"}}}'
world "Refs #10, #11, #13, closes #12" '[]' '["PVT_a","PVT_b"]'
jq '.newest = [["PVT_a"],["PVT_b"],["PVT_a","PVT_b"],["PVT_b"]]' "$TMP/board.json" >"$TMP/w.json" && mv "$TMP/w.json" "$TMP/board.json"
drift
assert "the board most newest issues are on gives the column, else the only board of the card" '[ "$(grep "^#" <<<"$OUT")" = "#11 \"Behind\" (Backlog): merged PR #40
#12 \"Only on a\" (Next): merged PR #40" ]'
assert "Doing on the other board does not count as Doing" 'grep -qF "2 (#10, #13)" <<<"$OUT"'
jq '.columns_of = {"PVT_b": ["Todo", "Done"]}' "$TMP/board.json" >"$TMP/w.json" && mv "$TMP/w.json" "$TMP/board.json"
drift
assert "a board without a Doing column is passed over" 'grep -qF "#10 \"In step\" (Backlog)" <<<"$OUT" && ! grep -q "^#11" <<<"$OUT"'

echo "=== board-drift: titles ==="
# section: board-drift-titles
CARDS="$(jq -n --arg t $'Say "done"\n#99 \e[31mrow\xe2\x80\xae '"$(printf 'x%.0s' $(seq 1 200))" '{"10": {title: $t, column: "Backlog"}}')"
world "Refs #10"
drift
WANT="#10 \"Say 'done' #99 [31mrow $(printf 'x%.0s' $(seq 1 200))"
assert "a title is quoted, on one line, without control characters, at most 80 long" '[ "$(wc -l <<<"$OUT")" -eq 1 ] && [ "$OUT" = "${WANT:0:82}...\" (Backlog): merged PR #40" ]'
assert "the list says once that titles are text by others" '[ "$NOTICES" -eq 1 ]'

echo "=== board-drift: worktrees ==="
# section: board-drift-worktrees
CARDS='{"2078":{"title":"Table","column":"Backlog"},"2079":{"title":"Rows","column":"Next"},"2080":{"title":"Cells","column":"Backlog"}}'
world "none"
git -C "$REPO" worktree add -q -b feat/table "$REPO/.agents/worktrees/i2078-table"
git -C "$REPO" worktree add -q -b agent/issue-2079-rows "$REPO/.agents/worktrees/rows"
git -C "$REPO" worktree add -q -b 2080-cells "$REPO/.agents/worktrees/2026-12-23-cells"
drift
assert "a worktree folder or its branch names the card" '[ "$OUT" = "#2078 \"Table\" (Backlog): worktree i2078-table
#2079 \"Rows\" (Next): branch agent/issue-2079-rows
#2080 \"Cells\" (Backlog): branch 2080-cells" ]'
assert "a date in a folder name is not a card" '! grep -q "number:2026" <<<"$CALLS"'
OUT_MAIN="$OUT"
drift "$REPO/.agents/worktrees/rows"
assert "the list is the same from a linked worktree" '[ "$OUT" = "$OUT_MAIN" ]'
for w in i2078-table rows 2026-12-23-cells; do git -C "$REPO" worktree remove "$REPO/.agents/worktrees/$w"; done

echo "=== board-drift: Doing ==="
# section: board-drift-doing
CARDS='{"20":{"title":"Idle","column":"Doing"},"21":{"title":"Idle too","column":"Doing"},"22":{"title":"Epic","column":"Doing","subs":3},
  "23":{"title":"In a PR","column":"Doing"},"24":{"title":"PR branch","column":"Doing"},"25":{"title":"Worktree","column":"Doing"},"26":{"title":"Claimed","column":"Doing"}}'
world "none" '[{"title":"feat: x","body":"part of #23","headRefName":"feat/i24-x"}]'
git -C "$REPO" worktree add -q -b i25-x "$REPO/.agents/worktrees/x"
printf '{"pid":%s,"sessionId":"s1","cwd":"%s","name":"a"}\n' "$$" "$REPO" >"$TMP/.claude/sessions/$$.json"
printf -- '---\nroot: %s\nowns: [src/import, #26]\n---\n' "$REPO" >"$CLAIMS/s1.md"
AI_KIT_SESSION_ID=s1 drift
assert "idle Doing cards share one summary line, without epics" \
  '[ "$(wc -l <<<"$OUT")" -eq 1 ] && grep -qF "2 (#20, #21)" <<<"$OUT" && grep -q "Not an error" <<<"$OUT" && [ "$RC" -eq 0 ]'
chmod 000 "$CLAIMS/s1.md"
drift
chmod 600 "$CLAIMS/s1.md"
assert "claims that cannot be read give no Doing line" '[ -z "$OUT" ]'
git -C "$REPO" worktree remove "$REPO/.agents/worktrees/x"

echo "=== board-drift: nothing to list ==="
# section: board-drift-quiet
CARDS='{"10":{"title":"Import table","column":"Backlog"}}'
CACHE="$(bash -c '. "$1"; drift_cache "$2" acme/demo' _ "$AIKIT/bin/lib/hook-common.sh" "$REPO")"
world "Refs #10"
drift
assert "a finished check is kept for the session start" '[ -n "$OUT" ] && [ "$(cat "$CACHE")" = "$OUT" ] && [ "$NOTICES" -eq 1 ] && [ -f "$CACHE.tried" ]'
STUB_DOWN=1 drift
assert "GitHub down: exit 0, one note, the last list stays" '[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ "$(wc -l <<<"$ERR")" -eq 1 ] && grep -q "HTTP 502" <<<"$ERR" && [ -s "$CACHE" ]'
SECONDS=0
STUB_SLEEP=30 AI_KIT_BOARD_DRIFT_TIMEOUT=1 drift
assert "a hanging GitHub is cut off with a note" '[ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ "$SECONDS" -lt 10 ] && grep -q "timed out" <<<"$ERR"'
world "Refs #10" '[]' '[]'
drift
assert "no board: exit 0, one note, an empty list" '[ "$RC" -eq 0 ] && [ -z "$OUT" ] && grep -q "no project board" <<<"$ERR" && [ ! -s "$CACHE" ]'
echo '{"branches":{"board_url":"https://github.com/orgs/acme/projects/3"}}' >"$REPO/.ai-kit-setup"
world "Refs #10"
drift
assert "a pinned board is the one that is read" 'grep -qF "login:\"acme\"" <<<"$CALLS" && grep -qF "projectV2(number:3)" <<<"$CALLS" && [ -n "$OUT" ]'
world "nothing"
drift
assert "all in step: no output at all" '[ "$RC" -eq 0 ] && [ -z "$OUT$ERR" ] && [ ! -s "$CACHE" ]'
for r in one two; do
  git clone -q --bare "$REPO" "$TMP/bare/$r.git"
  git -C "$TMP/bare/$r.git" remote set-url origin "https://github.com/acme/$r.git"
done
find "$(dirname "$CACHE")" -type f -delete
drift "$TMP/bare/one.git"
drift "$TMP/bare/two.git"
assert "two bare repos side by side keep a list each" '[ "$(find "$(dirname "$CACHE")" -name "*.tried" | wc -l)" -eq 2 ]'
git init -q "$TMP/ghe"
git -C "$TMP/ghe" remote add origin https://ghe.example.com/acme/demo.git
drift "$TMP/ghe"
assert "another host is never called" '[ "$RC" -eq 0 ] && [ -z "$OUT$CALLS" ] && [ -n "$ERR" ]'
mkdir -p "$TMP/nogh"
for b in bash cat dirname git perl python3 tr cksum cut mkdir; do ln -s "$(command -v "$b")" "$TMP/nogh/$b"; done
RAW="$(PATH="$TMP/nogh" bash "$SCRIPT" "$REPO" 2>&1; echo "rc=$?")"
assert "without gh: one note, exit 0" 'grep -q "gh" <<<"$RAW" && grep -q "^rc=0$" <<<"$RAW" && [ "$(wc -l <<<"$RAW")" -eq 2 ]'

print_summary_and_exit
