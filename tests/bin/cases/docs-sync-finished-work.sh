#!/usr/bin/env bash
# Integration test for /ai:docs-sync — finished-work section (#94).
#
# Covers (per #94 acceptance criteria):
#   - section appears after repo-hygiene
#   - merged-branch detection (excludes default + currently-checked-out)
#   - strict closes/fixes/resolves regex (no fuzzy "addresses #N" / "see #N")
#   - local-branch-delete is group-confirmable
#   - remote-branch-delete is INDIVIDUAL per item (no batch flag exists)
#   - gh issue close is INDIVIDUAL per item (no batch flag exists)
#   - non-git repo → section skips cleanly
#   - --skip-finished-work flag bypasses the section
#   - gh not authenticated → closable-issues sub-check skips with warning
#   - merged branches in linked worktrees are reported, never removed
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

DRIVER="$AIKIT/bin/ai-kit-docs-sync.sh"
FINISHED="$AIKIT/bin/ai-kit-docs-sync-finished-work.sh"

echo "=== artefacts-exist ==="
assert "finished-work script exists + executable" '[ -x "$FINISHED" ]'

echo "=== no-flags-no-batch-allowed ==="
# Belt-and-braces: scan the helper script source for unintended batch flags.
assert "no --yes-all flag in source" \
  '! grep -F -q "\-\-yes-all" "$FINISHED"'
assert "no --batch flag in source" \
  '! grep -F -q "\-\-batch" "$FINISHED"'
assert "remote delete prompts per branch (loops over MERGED_BRANCHES inside ask block)" \
  'awk "/Also delete REMOTE branch/" "$FINISHED" | grep -q "origin/\$b"'
assert "issue close prompts per issue (loops over CLOSABLE_ISSUES inside ask block)" \
  'awk "/Close issue #/" "$FINISHED" | grep -q "\\\$issue_num"'

echo "=== non-git-skip ==="
TMP_NOGIT=$(mktemp -d)
TMP_GIT=""
TMP_ACCEPT=""
TMP_REGEX=""
TMP_SKIP=""
cleanup() {
  for d in "$TMP_NOGIT" "$TMP_GIT" "$TMP_ACCEPT" "$TMP_REGEX" "$TMP_SKIP"; do
    [ -n "$d" ] && rm -rf "$d"
  done
}
trap cleanup EXIT
OUTPUT_NOGIT="$(bash "$DRIVER" "$TMP_NOGIT" --skip-dead-links --skip-repo-hygiene --no-prompt 2>&1 || true)"
RC_NOGIT=$(bash "$DRIVER" "$TMP_NOGIT" --skip-dead-links --skip-repo-hygiene --no-prompt >/dev/null 2>&1; echo $?)
assert "non-git repo exits 0 from finished-work" '[ "$RC_NOGIT" = "0" ]'
assert "non-git output mentions 'not a git repo — skipped'" \
  'echo "$OUTPUT_NOGIT" | grep -q "not a git repo"'

echo "=== git-with-merged-branches ==="
TMP_GIT=$(mktemp -d)
(
  cd "$TMP_GIT"
  git init -q -b master
  git config user.email "test@example.com"
  git config user.name "Test"
  echo "init" > R.md
  git add R.md
  git commit -q -m "init"
  for n in 1 2; do
    git checkout -q -b "feature/merged-$n"
    echo "f" > "f$n.txt"
    git add "f$n.txt"
    git commit -q -m "f$n"
    git checkout -q master
    git merge -q --no-ff "feature/merged-$n" -m "merge $n"
  done
  git checkout -q -b "feature/unmerged"
  echo "u" > u.txt
  git add u.txt
  git commit -q -m "u"
  git checkout -q master
) >/dev/null 2>&1
OUTPUT_GIT="$(bash "$DRIVER" "$TMP_GIT" --skip-dead-links --skip-repo-hygiene --no-prompt 2>&1 || true)"
RC_GIT=$(bash "$DRIVER" "$TMP_GIT" --skip-dead-links --skip-repo-hygiene --no-prompt >/dev/null 2>&1; echo $?)
assert "git repo with merged branches exits 1" '[ "$RC_GIT" = "1" ]'
assert "default branch detected as master" \
  'echo "$OUTPUT_GIT" | grep -q "default branch: master"'
assert "feature/merged-1 reported" \
  'echo "$OUTPUT_GIT" | grep -q "feature/merged-1"'
assert "feature/merged-2 reported" \
  'echo "$OUTPUT_GIT" | grep -q "feature/merged-2"'
assert "feature/unmerged NOT reported" \
  '! echo "$OUTPUT_GIT" | grep -q "feature/unmerged"'
assert "default (master) NOT reported in merged list" \
  '! echo "$OUTPUT_GIT" | grep -qE "^    master"'

echo "=== current-branch-excluded ==="
# Already on feature/merged-1? Check master first then switch.
git -C "$TMP_GIT" checkout feature/merged-1 >/dev/null 2>&1 || true
OUT_CUR="$(bash "$DRIVER" "$TMP_GIT" --skip-dead-links --skip-repo-hygiene --no-prompt 2>&1 || true)"
assert "currently checked-out merged branch is excluded from list" \
  '! echo "$OUT_CUR" | grep -qE "^    feature/merged-1"'
git -C "$TMP_GIT" checkout master >/dev/null 2>&1 || true

echo "=== accept-deletes-local-only ==="
TMP_ACCEPT=$(mktemp -d)
(
  cd "$TMP_ACCEPT"
  git init -q -b master
  git config user.email "test@example.com"
  git config user.name "Test"
  echo "init" > R.md
  git add R.md
  git commit -q -m "init"
  git checkout -q -b "feature/delete-me"
  echo "d" > d.txt
  git add d.txt
  git commit -q -m "d"
  git checkout -q master
  git merge -q --no-ff "feature/delete-me" -m "merge"
) >/dev/null 2>&1
# AUTO_YES is test-only; remote delete + gh close are skipped because there's no remote.
AI_KIT_DOCS_SYNC_TEST_AUTO_YES=1 bash "$FINISHED" "$TMP_ACCEPT" >/dev/null 2>&1 || true
BRANCHES_AFTER="$(git -C "$TMP_ACCEPT" branch --format='%(refname:short)')"
assert "feature/delete-me deleted on AUTO_YES accept" \
  '! echo "$BRANCHES_AFTER" | grep -qx "feature/delete-me"'
assert "master kept" \
  'echo "$BRANCHES_AFTER" | grep -qx "master"'

echo "=== regex-strictness ==="
TMP_REGEX=$(mktemp -d)
# Test the strict closes/fixes/resolves regex in isolation against synthetic
# PR bodies — no GH calls needed.
PYTEST="$(cat <<'PY'
import re
pat = re.compile(r"(?<![A-Za-z])(?:closes|fixes|resolves)\s+#(\d+)", re.IGNORECASE)
cases = [
    ("closes #42",      ["42"]),
    ("Fixes #7",        ["7"]),
    ("RESOLVES #999",   ["999"]),
    ("closes #1, fixes #2", ["1", "2"]),
    ("addresses #5",    []),
    ("see #5",          []),
    ("for #5",          []),
    ("preclosesnp #1",  []),
    ("closesss #1",     []),
]
for body, want in cases:
    got = pat.findall(body)
    assert got == want, f"FAIL: {body!r} → {got!r} != {want!r}"
print("regex-ok")
PY
)"
assert "strict closes/fixes/resolves regex passes" \
  '[ "$(python3 -c "$PYTEST")" = "regex-ok" ]'

echo "=== skip-flag ==="
TMP_SKIP=$(mktemp -d)
(
  cd "$TMP_SKIP"
  git init -q -b master
  git config user.email "test@example.com"
  git config user.name "Test"
  echo "x" > x; git add x; git commit -q -m "x"
  git checkout -q -b "feature/will-be-merged"
  echo "y" > y; git add y; git commit -q -m "y"
  git checkout -q master
  git merge -q --no-ff "feature/will-be-merged" -m "m"
) >/dev/null 2>&1
RC_SKIP=$(bash "$DRIVER" "$TMP_SKIP" --skip-dead-links --skip-repo-hygiene --skip-finished-work --no-prompt >/dev/null 2>&1; echo $?)
assert "--skip-finished-work bypasses section (exit 0)" '[ "$RC_SKIP" = "0" ]'

echo "=== gh-auth-hostname ==="
# Plain auth status fails, as it does with a second GitHub host in hosts.yml.
TMP_GHAUTH=$(mktemp -d)
mkdir -p "$TMP_GHAUTH/stub-bin" "$TMP_GHAUTH/repo"
(
  cd "$TMP_GHAUTH/repo"
  git init -q -b master
  git config user.email "test@example.com"
  git config user.name "Test"
  echo "x" > x; git add x; git commit -q -m "x"
) >/dev/null 2>&1
cat > "$TMP_GHAUTH/stub-bin/gh" <<'STUB'
#!/usr/bin/env bash
# Real gh wants -R OWNER/REPO; a filesystem path must fail.
prev=""
for a in "$@"; do
  if [ "$prev" = "-R" ] || [ "$prev" = "--repo" ]; then
    case "$a" in /*|.*|"~"*) exit 1 ;; esac
  fi
  prev="$a"
done
case "$*" in
  *"auth status --hostname github.com"*) exit 0 ;;
  *"auth status"*) exit 1 ;;
  *"pr list"*) echo '[{"number":9,"body":"closes #5","url":"https://example.test/pr/9"}]' ;;
  *"issue view 5"*"state"*) echo OPEN ;;
  *"issue view 5"*"title"*) echo "stub issue" ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$TMP_GHAUTH/stub-bin/gh"
OUT_GHAUTH="$(PATH="$TMP_GHAUTH/stub-bin:$PATH" bash "$FINISHED" "$TMP_GHAUTH/repo" --no-prompt 2>&1 || true)"
assert "gh auth pinned to github.com: closable issue listed" 'echo "$OUT_GHAUTH" | grep -qF "#5"'
rm -rf "$TMP_GHAUTH"

echo "=== squash-merged-branches ==="
# A squash merge leaves the branch outside `git branch --merged`; gh knows its PR merged.
TMP_SQ=$(mktemp -d)
mkdir -p "$TMP_SQ/stub-bin" "$TMP_SQ/repo"
(
  cd "$TMP_SQ/repo"
  git init -q -b master
  git config user.email "test@example.com"
  git config user.name "Test"
  echo "x" > x; git add x; git commit -q -m "x"
  for b in feature/squashed feature/squashed-ahead feature/tagged feature/open; do
    git checkout -q -b "$b" master
    echo "$b" > "${b#feature/}.txt"; git add .; git commit -q -m "$b"
    git checkout -q master
  done
  git merge -q --squash feature/squashed; git commit -q -m "squash"
  git merge -q --squash feature/squashed-ahead; git commit -q -m "squash ahead"
  git merge -q --squash feature/tagged; git commit -q -m "squash tagged"
  git checkout -q -b feature/plain
  echo "p" > p.txt; git add p.txt; git commit -q -m "p"
  git checkout -q master
  git merge -q --no-ff feature/plain -m "merge plain"
  git checkout -q -b release/1.0
  git checkout -q -b epic/x
  git checkout -q master
) >/dev/null 2>&1
SQ_OID="$(git -C "$TMP_SQ/repo" rev-parse feature/squashed)"
AHEAD_OID="$(git -C "$TMP_SQ/repo" rev-parse feature/squashed-ahead)"
TAG_OID="$(git -C "$TMP_SQ/repo" rev-parse feature/tagged)"
git -C "$TMP_SQ/repo" checkout -q feature/squashed-ahead
echo "later" > "$TMP_SQ/repo/later.txt"
git -C "$TMP_SQ/repo" add later.txt
git -C "$TMP_SQ/repo" -c user.email=t@example.com -c user.name=T commit -q -m "after merge"
git -C "$TMP_SQ/repo" checkout -q feature/tagged
git -C "$TMP_SQ/repo" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m "after merge"
git -C "$TMP_SQ/repo" tag feature/tagged "$TAG_OID"
git -C "$TMP_SQ/repo" checkout -q master
cat > "$TMP_SQ/stub-bin/gh" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"auth status"*) exit 0 ;;
  *"--head feature/squashed-ahead"*) echo "$AHEAD_OID" ;;
  *"--head feature/squashed"*) echo "$SQ_OID" ;;
  *"--head feature/tagged"*) echo "$TAG_OID" ;;
  *"--head release/1.0"*) echo "$SQ_OID" ;;
  *"--head epic/x"*) echo "$SQ_OID" ;;
  *"--head"*) : ;;
  *"pr list"*) echo '[]' ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$TMP_SQ/stub-bin/gh"
OUT_SQ="$(PATH="$TMP_SQ/stub-bin:$PATH" bash "$FINISHED" "$TMP_SQ/repo" --no-prompt 2>&1 || true)"
assert "squash-merged branch listed with git branch -D" \
  'echo "$OUT_SQ" | grep -E "^    feature/squashed " | grep -qF "git branch -D"'
assert "plain-merged branch listed with git branch -d" \
  'echo "$OUT_SQ" | grep -E "^    feature/plain " | grep -qF "git branch -d"'
assert "branch with commits after its merged PR NOT listed" \
  '! echo "$OUT_SQ" | grep -qE "^    feature/squashed-ahead "'
assert "branch without merged PR NOT listed" \
  '! echo "$OUT_SQ" | grep -qE "^    feature/open "'
assert "release/* NOT listed" \
  '! echo "$OUT_SQ" | grep -qE "^    release/"'
assert "epic/* NOT listed" \
  '! echo "$OUT_SQ" | grep -qE "^    epic/"'
assert "branch ahead of merged PR NOT listed when a same-named tag points at the PR head" \
  '! echo "$OUT_SQ" | grep -qE "^    feature/tagged "'
PATH="$TMP_SQ/stub-bin:$PATH" AI_KIT_DOCS_SYNC_TEST_AUTO_YES=1 bash "$FINISHED" "$TMP_SQ/repo" >/dev/null 2>&1 || true
SQ_AFTER="$(git -C "$TMP_SQ/repo" branch --format='%(refname:short)')"
assert "squash-merged branch deleted on accept" '! echo "$SQ_AFTER" | grep -qx "feature/squashed"'
assert "plain-merged branch deleted on accept" '! echo "$SQ_AFTER" | grep -qx "feature/plain"'
assert "open branch kept on accept" 'echo "$SQ_AFTER" | grep -qx "feature/open"'

echo "=== squash-merged-no-gh ==="
printf '#!/usr/bin/env bash\nexit 1\n' > "$TMP_SQ/stub-bin/gh"
git -C "$TMP_SQ/repo" branch -q -f feature/squashed "$SQ_OID"
git -C "$TMP_SQ/repo" branch -q feature/plain-again master
OUT_NOGH="$(PATH="$TMP_SQ/stub-bin:$PATH" bash "$FINISHED" "$TMP_SQ/repo" --no-prompt 2>&1 || true)"
assert "gh unauthenticated: squash-merged branch NOT listed" \
  '! echo "$OUT_NOGH" | grep -qE "^    feature/squashed "'
assert "gh unauthenticated: warn line still printed" \
  'echo "$OUT_NOGH" | grep -qF "gh not available or not authenticated"'

echo "=== delete-error-surfaced ==="
# With HEAD on a branch that lacks the merged one, `git branch -d` refuses it.
(
  cd "$TMP_SQ/repo"
  git checkout -q -b feature/plain2 master
  echo "q" > q.txt; git add q.txt; git commit -q -m "q"
  git checkout -q master
  git merge -q --no-ff feature/plain2 -m "merge plain2"
  git checkout -q -b elsewhere master~3
) >/dev/null 2>&1
OUT_DELERR="$(PATH="$TMP_SQ/stub-bin:$PATH" AI_KIT_DOCS_SYNC_TEST_AUTO_YES=1 bash "$FINISHED" "$TMP_SQ/repo" 2>&1 || true)"
assert "failed delete shows git's error" \
  'echo "$OUT_DELERR" | grep -F "feature/plain2" | grep -qi "not fully merged"'
rm -rf "$TMP_SQ"

echo "=== merged-worktrees ==="
# Claims and the session registry are read from HOME; fake both.
TMP_WT="$(cd -P "$(mktemp -d)" && pwd)"
WT_REPO="$TMP_WT/repo"
WT="$WT_REPO/.agents/worktrees"
WT_HOME="$TMP_WT/home"
mkdir -p "$TMP_WT/stub-bin" "$WT_REPO" "$WT_HOME/.claude/sessions" "$WT_HOME/.config/ai-kit/claims"
sleep 0.01 &
WT_DEAD_PID=$!
wait "$WT_DEAD_PID"
wt_session() {
  # wt_session <pid> <session> <cwd> [owns]
  printf '{"pid":%s,"sessionId":"%s","cwd":"%s","name":"%s","status":"idle","updatedAt":1}\n' \
    "$1" "$2" "$3" "$2" > "$WT_HOME/.claude/sessions/$2.json"
  [ -z "${4:-}" ] || printf -- '---\nroot: %s\ncwd: %s\nowns: [%s]\n---\n' "$WT_REPO" "$3" "$4" \
    > "$WT_HOME/.config/ai-kit/claims/$2.md"
}
wt_run() {
  # wt_run <cwd> <args...>
  local dir="$1"; shift
  (cd "$dir" && env -u CLAUDE_CONFIG_DIR AI_KIT_SESSION_ID="${WT_SESSION:-}" HOME="$WT_HOME" \
    PATH="$TMP_WT/stub-bin:$PATH" AI_KIT_DOCS_SYNC_TEST_AUTO_YES="${WT_YES:-0}" bash "$FINISHED" "$@" 2>&1)
}
(
  cd "$WT_REPO"
  git init -q -b master
  git config user.email "test@example.com"
  git config user.name "Test"
  printf '.agents/\n.env\n' > .gitignore; git add .; git commit -q -m "init"
  for n in merged dirty untracked locked claimed claimed-file claimed-branch glob-a cwd stale own; do
    git worktree add -q -b "feat/$n" "$WT/$n" master
  done
  git worktree add -q -b feat/spaced "$WT/with space" master
  git worktree add -q -b release/9 "$WT/release" master
  git worktree add -q -b epic/y "$WT/epic" master
  for d in "$WT"/*; do
    echo "$d" > "$d/$(basename "$d").txt"
    git -C "$d" add .; git -C "$d" commit -q -m "work"
    git merge -q --no-ff "$(git -C "$d" branch --show-current)" -m "merge"
  done
  for n in squashed squashed-ahead live; do
    git worktree add -q -b "feat/$n" "$WT/$n" master
    echo "$n" > "$WT/$n/$n.txt"; git -C "$WT/$n" add .; git -C "$WT/$n" commit -q -m "$n"
  done
  git merge -q --squash feat/squashed; git commit -q -m "squash"
  git merge -q --squash feat/squashed-ahead; git commit -q -m "squash ahead"
  git worktree add -q -b feat/fresh "$WT/fresh" master
  # Cut from a merged branch, so its tip is not on master's own line.
  git worktree add -q -b feat/fresh-stacked "$WT/fresh-stacked" feat/merged
  git commit -q --allow-empty -m "master moves on"
  git worktree add -q -b feat/fresh-synced "$WT/fresh-synced" feat/fresh
  git -C "$WT/fresh-synced" merge -q --ff-only master
  git commit -q --allow-empty -m "master moves on again"
  echo more >> "$WT/dirty/dirty.txt"
  echo new > "$WT/untracked/new.txt"
  git worktree lock "$WT/locked"
  echo x > "$WT/merged/.env"
  ln -s "$WT/merged/.env" "$WT/squashed/.env"
) >/dev/null 2>&1
WT_SQ_OID="$(git -C "$WT_REPO" rev-parse feat/squashed)"
WT_AHEAD_OID="$(git -C "$WT_REPO" rev-parse feat/squashed-ahead)"
git -C "$WT/squashed-ahead" commit -q --allow-empty -m "after merge"
cat > "$TMP_WT/stub-bin/gh" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"--head feat/squashed-ahead "*) echo "$WT_AHEAD_OID" ;;
  *"--head feat/squashed "*) echo "$WT_SQ_OID" ;;
  *"--head"*) : ;;
  *"pr list"*) echo '[]' ;;
esac
STUB
chmod +x "$TMP_WT/stub-bin/gh"
wt_session "$$" peer-1 "$WT_REPO" "docs/x, worktree:.agents/worktrees/claimed, .agents/worktrees/claimed-file/lib/*, branch:feat/claimed-branch, .agents/worktrees/glob*"
wt_session "$$" peer-2 "$WT/cwd"
wt_session "$WT_DEAD_PID" dead-1 "$WT_REPO" "worktree:.agents/worktrees/stale"
wt_session "$$" own-1 "$WT_REPO" "worktree:.agents/worktrees/own"

OUT_WT="$(WT_SESSION=own-1 wt_run "$WT_REPO" "$WT_REPO" --no-prompt)" || true
wt_listed() { grep -qF "    feat/$1: " <<<"$OUT_WT"; }
assert "section counts merged, spaced, squashed, stale and own" 'grep -qF "Merged worktrees (5), run from $WT_REPO:" <<<"$OUT_WT"'
assert "merged worktree listed with its path" 'grep -qxF "    feat/merged: $WT/merged" <<<"$OUT_WT"'
assert "merged worktree gets remove + branch -d" \
  'grep -qF "git worktree remove $WT/merged && git branch -d feat/merged" <<<"$OUT_WT"'
assert "squash-merged worktree gets branch -D" \
  'grep -qF "git worktree remove $WT/squashed && git branch -D feat/squashed" <<<"$OUT_WT"'
assert "ignored .env named, a symlinked one not" \
  '[ "$(grep -F "also deletes" <<<"$OUT_WT")" = "      also deletes ignored file: .env" ]'
assert "worktree claimed by a dead session listed" 'wt_listed stale'
assert "worktree claimed by the calling session listed" 'wt_listed own'
assert "live unmerged worktree stays silent (#145)" '! grep -qF "feat/live" <<<"$OUT_WT"'
for n in squashed-ahead dirty untracked locked claimed claimed-file claimed-branch glob-a cwd fresh fresh-stacked fresh-synced; do
  assert "feat/$n worktree NOT listed" '! wt_listed "$n"'
done
assert "release, epic and default worktrees NOT listed" '! grep -qE "^    (release/|epic/|master)" <<<"$OUT_WT"'

OUT_WT="$(wt_run "$WT/merged" "$WT_REPO" --no-prompt)" || true
assert "worktree the caller stands in NOT listed" '! wt_listed merged && wt_listed squashed'
OUT_WT="$(wt_run "$TMP_WT" "$WT/merged" --no-prompt)" || true
assert "worktree given as project NOT listed" '! wt_listed merged && wt_listed squashed'

OUT_WT="$(WT_SESSION=unregistered wt_run "$WT_REPO" "$WT_REPO" --no-prompt)" || true
assert "unreadable claim data: no worktree listed, and it says so" \
  '! wt_listed merged && grep -qF "peer claims unreadable" <<<"$OUT_WT"'

WT_BEFORE="$(git -C "$WT_REPO" worktree list)"
OUT_WT="$(WT_YES=1 wt_run "$WT_REPO" "$WT_REPO")" || true
assert "accept-all prompts for nothing and removes nothing" \
  '[ "$(git -C "$WT_REPO" worktree list)" = "$WT_BEFORE" ] && wt_listed merged && ! grep -qE "deleted|KEPT|Delete|FAILED" <<<"$OUT_WT"'

WT_CMD="$(grep -F "git branch -d feat/spaced" <<<"$OUT_WT")" || true
(cd "$WT_REPO" && eval "$WT_CMD") >/dev/null 2>&1 || true
assert "printed command works for a path with a space" \
  '[ -n "$WT_CMD" ] && [ ! -e "$WT/with space" ] && ! git -C "$WT_REPO" show-ref --verify --quiet refs/heads/feat/spaced'

git -C "$WT_REPO" worktree remove "$WT/own"
git -C "$WT_REPO" checkout -q feat/own
# Sessions sitting in the main checkout would hide it as claimed.
rm -f "$WT_HOME/.claude/sessions/"*.json
git -C "$WT_REPO" worktree add -q -b feat/outside "$TMP_WT/outside" master 2>/dev/null
OUT_WT="$(wt_run "$TMP_WT/outside" "$TMP_WT/outside" --no-prompt)" || true
assert "main checkout on a merged branch NOT listed from a linked worktree" '! wt_listed own && wt_listed merged'
rm -rf "$TMP_WT"

print_summary_and_exit
