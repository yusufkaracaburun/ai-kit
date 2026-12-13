#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/review-gate.sh"
# The kit repo carries its own marker; a session's project dir must not gate these fixtures.
unset CLAUDE_PROJECT_DIR

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL="$TMP/gitconfig"
git config --global user.email t@t
git config --global user.name t
git config --global init.defaultBranch main

fire() {
  # fire <cwd> <command> -> deny reason, empty if silent
  jq -n --arg c "$2" --arg d "$1" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' |
    bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true
}

R="$TMP/repo"
mkdir -p "$R"
git -C "$R" init -q
echo '{"branches": {}}' >"$R/.ai-kit-setup"
echo a >"$R/a.txt"
git -C "$R" add .
git -C "$R" commit -qm init
echo b >"$R/b.txt"
git -C "$R" add b.txt

echo "=== review-gate: commit ==="
# section: review-gate-commit
OUT=$(fire "$R" "git commit -m x")
assert "commit without a marker is denied" '[ -n "$OUT" ]'
assert "reason names /ai:review and the staged tree" \
  'grep -q "/ai:review" <<<"$OUT" && grep -q "$(git -C "$R" write-tree | cut -c1-7)" <<<"$OUT"'
OUT=$(fire "$R" "git status && git log -m")
assert "other git commands are silent" '[ -z "$OUT" ]'
OUT=$(fire "$R" "echo 'git commit -m x'")
assert "quoted git commit is silent" '[ -z "$OUT" ]'
bash "$HOOK" --approve "$R" >/dev/null
assert "approve appends the staged tree as the marker's last entry" \
  '[ "$(tail -1 "$R/.git/ai-kit/review-ok" | cut -d" " -f1)" = "$(git -C "$R" write-tree)" ]'
OUT=$(fire "$R" "git commit -m x")
assert "commit of the approved tree is silent" '[ -z "$OUT" ]'
OUT=$(fire "$R" "git -c core.editor=true --no-pager commit -m 'a; b'")
assert "commit with global options of the approved tree is silent" '[ -z "$OUT" ]'
echo c >"$R/c.txt"
git -C "$R" add c.txt
OUT=$(fire "$R" "git commit -m x")
assert "an extra git add makes the approval stale" '[ -n "$OUT" ]'
OUT=$(fire "$R" "git -c a.b=c --no-pager commit -m x")
assert "commit with global options of a stale tree is denied" '[ -n "$OUT" ]'
assert "deny names the user-only skip override" 'grep -q -- "--skip" <<<"$OUT"'

echo "=== review-gate: skip ==="
# section: review-gate-skip
bash "$HOOK" --approve --skip "hotfix, reviewer down" "$R" >/dev/null
OUT=$(fire "$R" "git commit -m x")
assert "commit after --approve --skip is silent" '[ -z "$OUT" ]'
assert "skip appends date, tree and reason to gate-log" \
  'grep -qE "^[0-9T:Z-]+ $(git -C "$R" write-tree) hotfix, reviewer down$" "$R/.git/ai-kit/gate-log"'
assert "skip reason lands on the marker's last entry" 'tail -1 "$R/.git/ai-kit/review-ok" | grep -q "^$(git -C "$R" write-tree) .*hotfix, reviewer down$"'

echo "=== review-gate: commit outside the index ==="
# section: review-gate-commit-all
for c in "git commit -am x" "git commit --all -m x" "git commit -m x a.txt" "git commit -i -m x a.txt" \
  "git commit --only -m x" "git commit -m x -- a.txt" "git commit -sam x"; do
  OUT=$(fire "$R" "$c")
  assert "approved tree, still denied: $c" 'grep -q "stage explicitly, then /ai:review" <<<"$OUT"'
done
HEREDOC_CMD="git commit -m \"\$(cat <<'EOF'
fix: a; b && git push

Body, with a.txt and -a.
EOF
)\""
for c in "git commit -sm x" "git commit -F msg.txt" "git commit -C HEAD" "git commit --amend --no-edit" \
  "git commit --author=x -m y" "git commit -mfoo" "$HEREDOC_CMD"; do
  OUT=$(fire "$R" "$c")
  assert "approved tree, silent: ${c%%$'\n'*}" '[ -z "$OUT" ]'
done
OUT=$(fire "$R" "git commit -m x 2>&1 | tail -3")
assert "redirects after the commit are not pathspecs" '[ -z "$OUT" ]'

echo "=== review-gate: push ==="
# section: review-gate-push
git -C "$R" commit -qm gated
OUT=$(fire "$R" "git push -u origin main")
assert "push after a gated commit is silent" '[ -z "$OUT" ]'
echo d >"$R/d.txt"
git -C "$R" add d.txt
OUT=$(fire "$R" "git push")
assert "push checks HEAD, not unreviewed staged work" '[ -z "$OUT" ]'
git -C "$R" commit -qm ungated
OUT=$(fire "$R" "git push")
assert "push of an unreviewed HEAD tree is denied" '[ -n "$OUT" ] && grep -q "/ai:review" <<<"$OUT"'
for c in "git push origin -d feat" "git push --delete origin feat"; do
  OUT=$(fire "$R" "$c")
  assert "branch delete is silent: $c" '[ -z "$OUT" ]'
done

echo "=== review-gate: worktrees ==="
# section: review-gate-worktree
W="$TMP/wt"
git -C "$R" worktree add -q "$W" -b wt
echo w >"$W/w.txt"
git -C "$W" add w.txt
bash "$HOOK" --approve "$W" >/dev/null
OUT=$(fire "$W" "git commit -m x")
assert "worktree approval unlocks that worktree" '[ -z "$OUT" ]'
OUT=$(fire "$R" "git -C $W commit -m x")
assert "git -C <worktree> commit reads the worktree marker" '[ -z "$OUT" ]'
OUT=$(fire "$TMP" "git -C wt commit -m x")
assert "relative -C resolves against cwd" '[ -z "$OUT" ]'
OUT=$(fire "$TMP" "git -C repo commit -m x")
assert "relative -C to the main repo is denied" '[ -n "$OUT" ]'
OUT=$(fire "$R" "cd $W && git commit -m x")
assert "leading cd <worktree> && commit reads the worktree marker" '[ -z "$OUT" ]'
OUT=$(fire "$R" "git commit -m x")
assert "main repo stays denied after a worktree approval" '[ -n "$OUT" ]'
OUT=$(fire "$W" "git -C $R commit -m x")
assert "git -C <main> from the worktree is denied" '[ -n "$OUT" ]'

echo "=== review-gate: forms the hook cannot vouch for ==="
# section: review-gate-hardening
H="$TMP/hard"
O="$TMP/other"
P="$TMP/plain"
mkdir -p "$P"
for x in "$H" "$O"; do
  git init -q "$x"
  echo '{"branches": {}}' >"$x/.ai-kit-setup"
  echo a >"$x/a"
  git -C "$x" add .
  git -C "$x" commit -qm i
done
echo b >"$H/b"
git -C "$H" add b
plain="run git -C /literal/absolute/path commit, no cd"
OUT=$(CLAUDE_PROJECT_DIR="$H" fire "$P" 'git -C "$WT" commit -m x')
assert "unsure target outside a repo cwd is judged by CLAUDE_PROJECT_DIR" 'grep -q "$plain" <<<"$OUT"'
OUT=$(fire "$P" 'git -C "$WT" commit -m x')
assert "unsure target with no gated project is silent" '[ -z "$OUT" ]'
for c in "git -C \"$H\" commit -m x" "git -C '$H' commit -m x" "cd '$H' && git commit -m x" \
  "cd \"$H\" && git commit -m x" "(cd $H && git commit -m x)" "pushd $H && git commit -m x"; do
  OUT=$(fire "$P" "$c")
  assert "unapproved, denied from outside a repo: $c" '[ -n "$OUT" ]'
done
OUT=$(fire "$O" "git -C \"$H\" commit -m x")
assert "unapproved, denied from another repo" '[ -n "$OUT" ]'
for c in 'git -C "$WT" commit -m x' 'cd $WT && git commit -m x' 'git -C `pwd` commit -m x' \
  "git -C ~nobody commit -m x" "git -C $TMP/missing commit -m x" "cd $P && git -C REPO commit -m x" \
  "GIT_DIR=.git git commit -m x" "git --git-dir=.git commit -m x" "git --work-tree . commit -m x" \
  'git -C "" commit -m x'; do
  OUT=$(fire "$O" "$c")
  assert "unsure target, denied with the plain form: $c" 'grep -q "$plain" <<<"$OUT"'
done
for c in "bash -c \"git commit -m x\"" "zsh -lc 'cd x; git push'"; do
  OUT=$(fire "$H" "$c")
  assert "shell wrapper denied: $c" 'grep -q "run git directly, not through a shell wrapper" <<<"$OUT"'
done
OUT=$(CLAUDE_PROJECT_DIR="$P" fire "$H" "bash -c 'git commit -m x'")
assert "wrapper denied when cwd is gated but CLAUDE_PROJECT_DIR is not" 'grep -q "shell wrapper" <<<"$OUT"'
OUT=$(fire "$H" "bash -c 'echo hi'")
assert "shell wrapper without git commit is silent" '[ -z "$OUT" ]'
for c in "(git commit -m x)" "{ git commit -m x; }" "env git commit -m x" "command git commit -m x" \
  "time git commit -m x" "! git commit -m x" "if true; then git commit -m x; fi" "eval git commit -m x" \
  'echo $(git commit -m x)' "git -P commit -m x" "git  commit -m x" \
  "/usr/bin/git commit -m x" "sudo git commit -m x" "git commit -m x &" \
  "xargs git commit -m x" "COMMIT_INTENT=multi-scope git commit -F /tmp/m"; do
  OUT=$(fire "$H" "$c")
  assert "unapproved, wrapped form denied: $c" '[ -n "$OUT" ]'
done

bash "$HOOK" --approve "$H" >/dev/null
echo c >"$H/c"
for c in "git add c && git commit -m x" "git rm a; git commit -m x" "git stash && git commit -m x" \
  "git -C $H add c && git -C $H commit -m x"; do
  OUT=$(fire "$H" "$c")
  assert "staging in the same command denied: $c" 'grep -q "stage in a separate command, then /ai:review" <<<"$OUT"'
done
for c in "git -C \"$H\" commit -m x" "cd '$H' && git commit -m x"; do
  OUT=$(fire "$O" "$c")
  assert "approved, quoted plain path from another repo is silent: $c" '[ -z "$OUT" ]'
done
for c in "git commit -m x && git push" "git commit -m x && git push -u origin HEAD"; do
  OUT=$(fire "$H" "$c")
  assert "approved, commit then push in one command is silent: $c" '[ -z "$OUT" ]'
done
for c in "git pull --rebase && git push" "git rebase main; git push" "git merge x && git push"; do
  OUT=$(fire "$H" "$c")
  assert "push after a HEAD move in the same command denied: $c" 'grep -q "rebase, pull or merge" <<<"$OUT"'
done
CC_HEREDOC="git commit -m \"\$(cat <<'EOF'
fix(x): quote \"y\" and a | b; c && d

git commit -a -m nope
Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)\""
OUT=$(fire "$H" "$CC_HEREDOC")
assert "Claude Code heredoc commit of the approved tree is silent" '[ -z "$OUT" ]'
OUT=$(fire "$H" "${CC_HEREDOC/git commit -a -m nope/run bash -c \"git push\" later}")
assert "heredoc body naming a shell wrapper is silent" '[ -z "$OUT" ]'
for c in "git switch -c feat/x && git commit -m x" "git checkout -b feat/x && git commit -m x"; do
  OUT=$(fire "$H" "$c")
  assert "new branch keeps the index, approved commit silent: $c" '[ -z "$OUT" ]'
done
OUT=$(fire "$H" "git checkout -b feat/x origin/main && git commit -m x")
assert "new branch from another start point is denied" '[ -n "$OUT" ]'
OUT=$(fire "$H" "git add c && $CC_HEREDOC")
assert "heredoc commit after git add in the same command is denied" '[ -n "$OUT" ]'
for c in 'git commit -m "a \" b" -a' "git commit --message=x --all" "git commit -m 'it'\"'\"'s' -a"; do
  OUT=$(fire "$H" "$c")
  assert "approved tree, still denied: $c" 'grep -q "stage explicitly, then /ai:review" <<<"$OUT"'
done
STDIN_HEREDOC="git commit -F- <<'EOF' && git push origin main
fix: it doesn't break
EOF"
STDIN_HEREDOC_SEPS="git commit -F- <<'EOF' && git push origin main
fix: a; b | c, it's fine
EOF"
CASE_ARM="cd $H; t=\$(git write-tree); echo \$t; case \$t in abc*) git commit -m \"\$(cat <<'EOF'
refactor(x): body with a ; and the server's value
EOF
)\" && git rev-parse HEAD && git push origin main 2>&1 | tail -5;; *) echo MISMATCH;; esac"
for c in "$STDIN_HEREDOC" "$STDIN_HEREDOC_SEPS" "$CASE_ARM"; do
  OUT=$(fire "$H" "$c")
  assert "approved, heredoc commit then push is silent: ${c#*$'\n'}" '[ -z "$OUT" ]'
done
git -C "$H" add c
OUT=$(fire "$H" "$STDIN_HEREDOC")
assert "unapproved, stdin heredoc commit then push is denied" 'grep -q "staged tree .* has no APPROVE" <<<"$OUT"'
OUT=$(fire "$H" "$CASE_ARM")
assert "unapproved, commit inside a case arm is denied" 'grep -q "staged tree .* has no APPROVE" <<<"$OUT"'
OUT=$(fire "$H" "bash \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/review-gate.sh\" --approve && git commit -m x")
assert "approve and commit in one call: deny says to approve in its own call" \
  'grep -q "Run the approve step as its own call, then commit or push." <<<"$OUT"'

echo "=== review-gate: approved-tree list ==="
# section: review-gate-list
L="$TMP/list"
git init -q "$L"
echo '{"branches": {}}' >"$L/.ai-kit-setup"
LM="$L/.git/ai-kit/review-ok"
TREES=()
for i in $(seq 1 51); do
  echo "$i" >"$L/f"
  git -C "$L" add f
  TREES+=("$(git -C "$L" write-tree)")
  bash "$HOOK" --approve "$L" >/dev/null
done
assert "51 approvals keep the newest 50" '[ "$(wc -l <"$LM" | tr -d " ")" = 50 ]'
assert "the oldest approval is dropped" '! grep -q "^${TREES[0]}" "$LM" && grep -q "^${TREES[1]} " "$LM"'
OUT=$(fire "$L" "git commit -m x")
assert "commit of the newest approved tree is silent" '[ -z "$OUT" ]'
echo 2 >"$L/f"
git -C "$L" add f
OUT=$(fire "$L" "git commit -m x")
assert "commit of an older approved tree is silent" '[ -z "$OUT" ]'
OUT=$(bash "$HOOK" --approve "$L")
assert "approve stdout names the staged tree it approved" '[ "$OUT" = "review-gate: approved staged (index) tree ${TREES[1]:0:7} (review APPROVE)" ]'
assert "re-approving an old tree moves it to the end, no duplicate" \
  '[ "$(tail -1 "$LM" | cut -d" " -f1)" = "${TREES[1]}" ] && [ "$(grep -c "^${TREES[1]}" "$LM")" = 1 ] && [ "$(wc -l <"$LM" | tr -d " ")" = 50 ]'
echo 1 >"$L/f"
git -C "$L" add f
T1="${TREES[0]}"
printf '%s\n%s\n' "$T1" "2026-01-01T00:00:00Z review APPROVE" >"$LM"
OUT=$(fire "$L" "git commit -m x")
assert "an old two-line marker still approves its tree" '[ -z "$OUT" ]'
echo 3 >"$L/f"
git -C "$L" add f
bash "$HOOK" --approve "$L" >/dev/null
assert "approve converts an old marker and keeps its tree" \
  '[ "$(wc -l <"$LM" | tr -d " ")" = 2 ] && grep -qx "$T1" "$LM" && ! grep -q "^2026-01-01" "$LM"'
echo 1 >"$L/f"
git -C "$L" add f
OUT=$(fire "$L" "git commit -m x")
assert "the converted tree still approves a commit" '[ -z "$OUT" ]'
for m in "${T1:0:7} x" "a$T1 x" "${T1}0 x" "x $T1" ""; do
  printf '%s\n' "$m" >"$LM"
  OUT=$(fire "$L" "git commit -m x")
  assert "marker line '${m:0:12}...' does not approve" '[ -n "$OUT" ]'
done
: >"$LM"
OUT=$(fire "$L" "git commit -m x")
assert "an empty marker denies" '[ -n "$OUT" ]'

echo "=== review-gate: push checks each pushed ref ==="
# section: review-gate-push-refs
S="$TMP/ship"
git init -q "$S"
echo '{"branches": {}}' >"$S/.ai-kit-setup"
echo base >"$S/base.txt"
git -C "$S" add base.txt
git -C "$S" commit -qm base
for b in a b c d; do
  git -C "$S" switch -qc "$b" main
  echo "$b" >"$S/$b.txt"
  git -C "$S" add "$b.txt"
  [ "$b" = d ] || bash "$HOOK" --approve "$S" >/dev/null
  git -C "$S" commit -qm "$b"
done
git -C "$S" tag -a -m v v1.0.0 a
git -C "$S" switch -qc e main
named="name each branch"
for c in "git push origin a" "git push origin a b c" \
  "git push origin :gone" "git push origin -d gone" \
  "git push -o ci.skip origin a" "git push --push-option ci.skip origin a" "git push --force-with-lease origin a" "git push --force-with-lease=a:abc origin a" \
  "git push -u origin a" "git push origin a v1.0.0" \
  "git push --no-verify -fu origin +a:main 2>&1 | tail -3" "git push origin a 2>&1" \
  "git push origin a > $TMP/out" "git push origin a>/dev/null"; do
  OUT=$(fire "$S" "$c")
  assert "unreviewed HEAD, push of reviewed refs is silent: $c" '[ -z "$OUT" ]'
done
OUT=$(fire "$TMP" "git -C $S push origin a")
assert "git -C <dir> push of a reviewed ref is silent" '[ -z "$OUT" ]'
OUT=$(fire "$S" "git push origin a d")
assert "push of a reviewed and an unreviewed ref is denied, naming the ref" \
  'grep -q "ref d " <<<"$OUT" && grep -q "$(git -C "$S" rev-parse "d^{tree}" | cut -c1-7)" <<<"$OUT"'
for c in "git push" "git push origin" "git push -u origin"; do
  OUT=$(fire "$S" "$c")
  assert "unreviewed HEAD, push without refspec is denied: $c" 'grep -q "HEAD tree .* has no APPROVE" <<<"$OUT"'
done
for c in ">/dev/null git push origin" "2>/dev/null git push origin" "echo a && >x git push origin" \
  "> /dev/null git push origin" "&>x git push origin" ">>log git push origin" \
  "2>/dev/null >x git push origin" "FOO=1 >x git push origin" "env FOO=1 >x git push origin"; do
  OUT=$(fire "$S" "$c")
  assert "a leading redirect does not hide the git push: $c" 'grep -q "HEAD tree .* has no APPROVE" <<<"$OUT"'
done
for c in "x=1 >y git commit -m x" ">x>y git commit -m x"; do
  OUT=$(fire "$S" "$c")
  assert "a leading redirect does not hide the git commit: $c" 'grep -q "staged tree .* has no APPROVE" <<<"$OUT"'
done
OUT=$(fire "$S" "git status &&>x git commit -am x")
assert "a redirect glued to && does not hide the git commit" 'grep -q "stage explicitly, then /ai:review" <<<"$OUT"'
for c in "echo hi >/dev/null" "> git push origin" ">xgit push origin"; do
  OUT=$(fire "$S" "$c")
  assert "a redirect target is not a git command: $c" '[ -z "$OUT" ]'
done
git -C "$S" switch -q c
DSHA="$(git -C "$S" rev-parse d)"
for c in "git push origin $DSHA:refs/heads/x" "git push origin d" "git push origin +d:main" "git push origin HEAD~1:main" \
  "git push --repo=x origin d" "git push origin d>/dev/null" \
  "git push origin d 2>&1" "git push origin d>>$TMP/out" "git push origin a 2>&1 d" "git push origin a >&2 d" \
  "git push origin a &> /dev/null d" "git push origin a >| /dev/null d"; do
  OUT=$(fire "$S" "$c")
  assert "reviewed HEAD, push of an unreviewed ref is denied: $c" 'grep -q "has no APPROVE" <<<"$OUT"'
done
for c in "git push --all" "git push --mirror origin" "git push --branches origin" "git push origin 'refs/heads/*:refs/heads/*'" \
  "git push origin refs/heads/*" 'git push origin "$B"' 'git push origin $(git branch --show-current)' "git push origin nosuch" \
  "git push --frobnicate origin a" "git push -x origin a" "git push -- origin a" "git push origin :" "git push origin +:"; do
  OUT=$(fire "$S" "$c")
  assert "reviewed HEAD, push the gate cannot read is denied: $c" 'grep -q "$named" <<<"$OUT"'
done
git -C "$S" branch 'q"x' d
git -C "$S" branch "ünï" d
for c in 'git push origin q"x' "git push origin ünï"; do
  OUT=$(fire "$S" "$c")
  assert "deny for an odd ref name is valid JSON: $c" 'grep -q "has no APPROVE" <<<"$OUT"'
done
OUT=$(fire "$S" "git commit -m x && git push origin d")
assert "commit then a push of another unreviewed ref is denied" 'grep -q "ref d " <<<"$OUT"'
for c in "git commit -m x && git push origin c" "git commit -m x && git push origin HEAD"; do
  OUT=$(fire "$S" "$c")
  assert "commit then push of the current branch is silent: $c" '[ -z "$OUT" ]'
done
git init -q --bare "$TMP/remote.git"
git -C "$S" remote add origin "$TMP/remote.git"
git -C "$S" push -q origin main
OUT=$(fire "$S" "git push origin origin/main:refs/heads/epic/x")
assert "push of a tree the remote already has is silent, no approval needed" '[ -z "$OUT" ]'
OUT=$(fire "$S" "git push other origin/main:refs/heads/epic/x")
assert "a tree only another remote tracks is still denied" 'grep -q "has no APPROVE" <<<"$OUT"'
OUT=$(fire "$S" "git push origin d:refs/heads/epic/x")
assert "push of an unreviewed local branch to a new branch is denied" 'grep -q "ref d " <<<"$OUT"'
git -C "$S" push -q origin d
OUT=$(fire "$S" "git push origin origin/d:main")
assert "a tree the remote has, pushed over an existing branch with another tree, is denied" 'grep -q "has no APPROVE" <<<"$OUT"'
OUT=$(fire "$S" "git push origin origin/main:main")
assert "a push of a remote tree onto an existing branch is denied, even a no-op" 'grep -q "has no APPROVE" <<<"$OUT"'
for c in "git push origin origin/d:heads/main" "git push origin origin/d:refs/tags/v9" "git push origin origin/d:tags/v9"; do
  OUT=$(fire "$S" "$c")
  assert "a remote tree pushed to a ref that is not a plain new branch is denied: $c" 'grep -q "has no APPROVE" <<<"$OUT"'
done
git -C "$S" update-ref -d refs/remotes/origin/main
OUT=$(fire "$S" "git push origin origin/d:main")
assert "a remote tree pushed over an existing branch with no local tracking ref is denied" 'grep -q "has no APPROVE" <<<"$OUT"'
git -C "$S" tag td d
OUT=$(fire "$S" "git push origin td:newname")
assert "a tag whose tree the remote has, pushed to a new name, is denied" 'grep -q "has no APPROVE" <<<"$OUT"'
OUT=$(fire "$S" "git push origin origin/d:refs/heads/epic/y")
assert "a remote tree pushed to a new branch still passes without a tracking ref of main" '[ -z "$OUT" ]'
git -C "$S" push -q origin v1.0.0
for c in "git push origin +origin/d:refs/heads/epic/z" "git push origin origin/d:v1.0.0" "git push origin origin/d:epic/z"; do
  OUT=$(fire "$S" "$c")
  assert "a remote tree passes only as <remote>/<branch>:refs/heads/<new>: $c" 'grep -q "has no APPROVE" <<<"$OUT"'
done
git init -q --bare "$TMP/empty.git"
git -C "$S" remote set-url origin "$TMP/empty.git"
git -C "$S" remote set-url --push origin "$TMP/remote.git"
OUT=$(fire "$S" "git push origin origin/d:refs/heads/main")
assert "the new-branch check asks the push URL, not the fetch URL" 'grep -q "has no APPROVE" <<<"$OUT"'
git -C "$S" config --unset remote.origin.pushurl
git -C "$S" remote set-url origin "$TMP/remote.git"
git -C "$S" remote set-url --add --push origin "$TMP/remote.git"
git -C "$S" remote set-url --add --push origin "$TMP/empty.git"
OUT=$(fire "$S" "git push origin origin/d:refs/heads/epic/w")
assert "a remote with two push URLs gets no pass" 'grep -q "has no APPROVE" <<<"$OUT"'
git -C "$S" config --unset-all remote.origin.pushurl
for c in "git -c remote.origin.pushurl=$TMP/remote.git push origin origin/d:refs/heads/epic/w" \
  "GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=remote.origin.pushurl GIT_CONFIG_VALUE_0=$TMP/remote.git git push origin origin/d:refs/heads/epic/w"; do
  OUT=$(fire "$S" "$c")
  assert "config set on the push command gets no pass: $c" 'grep -q "has no APPROVE" <<<"$OUT"'
done
OUT=$(fire "$S" "git push origin origin/d:refs/heads/epic/w")
assert "the plain new-branch form still passes after the push-URL checks" '[ -z "$OUT" ]'
OUT=$(fire "$S" "git remote set-url --push origin $TMP/empty.git && git push origin origin/d:refs/heads/epic/v")
assert "a remote-tree push with another command in the same call gets no pass" 'grep -q "has no APPROVE" <<<"$OUT"'
OUT=$(fire "$S" "git -c alias.p=push p origin d")
assert "an alias set on the git call is denied" 'grep -q "alias" <<<"$OUT"'
for c in "git --config-env k.x=E push origin d" "git --config-env=k.x=E push origin d"; do
  OUT=$(fire "$S" "$c")
  assert "a --config-env global does not hide the push: $c" 'grep -q "ref d .*has no APPROVE" <<<"$OUT"'
done

echo "=== review-gate: marker gate and failure safety ==="
# section: review-gate-safety
N="$TMP/nomarker"
git init -q "$N"
echo n >"$N/n.txt"
git -C "$N" add n.txt
OUT=$(fire "$N" "git commit -m x")
assert "repo without .ai-kit-setup is silent" '[ -z "$OUT" ]'
echo '{"branches": {"review_gate_hook": "skipped"}}' >"$N/.ai-kit-setup"
OUT=$(fire "$N" "git commit -m x")
assert "review_gate_hook skipped is silent" '[ -z "$OUT" ]'
echo '{"branches": {"review_gate_hook": "wired"}}' >"$N/.ai-kit-setup"
OUT=$(fire "$N/" "git commit -m x")
assert "review_gate_hook wired fires" '[ -n "$OUT" ]'
bash "$AIKIT/bin/write-setup-marker.sh" "$N" --review-gate-hook=skipped >/dev/null 2>&1 || true
assert "write-setup-marker records --review-gate-hook" \
  '[ "$(jq -r .branches.review_gate_hook "$N/.ai-kit-setup")" = skipped ]'
mkdir -p "$TMP/plain"
OUT=$(fire "$TMP/plain" "git commit -m x")
assert "outside a repo is silent" '[ -z "$OUT" ]'
set +e
EMPTY_OUT=$(bash "$HOOK" </dev/null 2>&1)
EMPTY_RC=$?
JUNK_OUT=$(echo 'not json' | bash "$HOOK" 2>&1)
JUNK_RC=$?
set -e
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$EMPTY_OUT" ]'
assert "malformed payload exits 0 silent" '[ "$JUNK_RC" -eq 0 ] && [ -z "$JUNK_OUT" ]'
fire32() {
  jq -n --arg c "$2" --arg d "$1" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' |
    /bin/bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true
}
B32="$TMP/bare"
git init -q "$B32"
echo '{"branches": {}}' >"$B32/.ai-kit-setup"
echo x >"$B32/x"
git -C "$B32" add x
for c in "git commit" "git commit && git push"; do
  OUT=$(fire32 "$B32" "$c")
  assert "/bin/bash, unreviewed index, denied: $c" 'grep -q "staged tree .* has no APPROVE" <<<"$OUT"'
done
bash "$HOOK" --approve "$B32" >/dev/null
OUT=$(fire32 "$B32" "git commit")
assert "/bin/bash, approved index, bare git commit is silent" '[ -z "$OUT" ]'
LONG="$(printf 'echo abcdefgh; %.0s' $(seq 1000))git push origin nosuch"
START=$SECONDS
OUT=$(fire32 "$B32" "$LONG")
assert "/bin/bash, a 15 KB command with 1000 separators is checked within 15 s" \
  'grep -q "name each branch" <<<"$OUT" && [ $((SECONDS - START)) -le 15 ]'

echo "=== review-gate: lead-guard lets the lead approve ==="
# section: review-gate-lead
export HOME="$TMP/home"
bash "$AIKIT/bin/ai-kit-claim.sh" --session lead1 set role=lead >/dev/null
lead() {
  jq -n --arg t "$1" --argjson i "$2" '{session_id: "lead1", tool_name: $t, tool_input: $i}' |
    bash "$AIKIT/bin/hooks/lead-guard.sh" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true
}
OUT=$(lead Bash '{"command": "bash \"${CLAUDE_PLUGIN_ROOT:-$HOME/.config/ai-kit/plugin-current}/bin/hooks/review-gate.sh\" --approve"}')
assert "lead may run review-gate.sh --approve" '[ -z "$OUT" ]'
OUT=$(lead Bash '{"command": "echo x > .git/ai-kit/review-ok"}')
assert "lead may not write the marker by redirect" '[ -n "$OUT" ]'
OUT=$(lead Write '{"file_path": "/repo/.git/ai-kit/review-ok"}')
assert "lead may not Write under .git/" '[ -n "$OUT" ]'

echo "=== review-gate: the kit dogfoods the gate ==="
# section: review-gate-kit-repo
assert "the kit's own marker enables review-gate" \
  '[ -f "$AIKIT/.ai-kit-setup" ] && (. "$AIKIT/bin/lib/setup-marker.sh" && marker_hook_on "$AIKIT" review-gate wired)'

echo "=== review-gate: plugin delivery ==="
# section: review-gate-plugin
assert "hooks.json registers review-gate once, on PreToolUse matcher Bash" \
  'python3 -c "
import json
d = json.load(open(\"$AIKIT/workflow/hooks/hooks.json\"))
hits = [(ev, b[\"matcher\"]) for ev, bs in d[\"hooks\"].items() for b in bs for h in b[\"hooks\"]
        if h[\"command\"] == \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/review-gate.sh\"]
assert hits == [(\"PreToolUse\", \"Bash\")], hits
"'

print_summary_and_exit
