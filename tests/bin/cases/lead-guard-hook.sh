#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"
# shellcheck source=../lib/lead-guard.sh
source "$AIKIT/tests/bin/lib/lead-guard.sh"

echo "=== lead-guard: file edits ==="
# section: lead-guard-edits
OUT=$(fire lead1 Edit '{"file_path":"/repo/src/a.ts"}')
assert "lead Edit on a repo file is denied" '[ -n "$OUT" ]'
assert "reason names lead-guard and the tool" 'grep -q "lead-guard" <<<"$OUT" && grep -q "Edit" <<<"$OUT"'
OUT=$(fire build1 Edit '{"file_path":"/repo/src/a.ts"}')
assert "role=build is silent" '[ -z "$OUT" ]'
OUT=$(fire noclaim Edit '{"file_path":"/repo/src/a.ts"}')
assert "no claim file is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write "{\"file_path\":\"$HOME/.claude/projects/p/memory/note.md\"}")
assert "Write under \$HOME/.claude is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write '{"file_path":"/tmp/x"}')
assert "Write to /tmp is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write '{"file_path":"/private/tmp/x"}')
assert "Write to /private/tmp is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write "{\"file_path\":\"${TMPDIR}memo.md\"}")
assert "Write under \$TMPDIR is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write "{\"file_path\":\"$AIKIT/_temp/review.md\"}")
assert "Write under <repo>/_temp is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write "{\"file_path\":\"$AIKIT/src/_temp/x.php\"}")
assert "Write under a nested _temp is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Write '{"file_path":"/elsewhere/_temp/x"}')
assert "Write under a _temp outside the repo is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/my_temp/x.md"}')
assert "Edit under a dir only ending in _temp is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Write '{"file_path":"/repo/.agents/memory/project/note.md"}')
assert "Write under .agents/memory is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write '{"file_path":"/repo/.planning/plan.md"}')
assert "Write under .planning is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/.claude/settings.json"}')
assert "Edit of project .claude/settings.json is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Write '{"file_path":"/repo/.claude/settings.local.json"}')
assert "Write of .claude/settings.local.json is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":".claude/settings.json"}')
assert "Edit of relative .claude/settings.json is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/src/settings.json"}')
assert "Edit of a settings.json outside .claude is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/.claude/hooks/x.sh"}')
assert "Edit of other files under .claude is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/workflow/bin/foo.sh"}')
assert "Edit of a source script is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/.agents/worktrees/w/src/a.ts"}')
assert "Edit of code in an .agents worktree is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/src/memory/cache.ts"}')
assert "Edit of src/memory code is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 Edit '{"file_path":"/Users/x/.claude/projects/p/memory/note.md"}')
assert "Edit under another user's .claude is denied" '[ -n "$OUT" ]'
assert "agent_id null counts as main thread" '[ -n "$(fire_agent_json null)" ]'
assert "agent_id empty counts as main thread" '[ -n "$(fire_agent_json "\"\"")" ]'
assert "agent_id set is a subagent" '[ -z "$(fire_agent_json "\"x\"")" ]'
OUT=$(fire lead1 NotebookEdit '{"notebook_path":"/repo/n.ipynb"}')
assert "NotebookEdit on a repo notebook is denied" '[ -n "$OUT" ]'

echo "=== lead-guard: Bash ==="
# section: lead-guard-bash
OUT=$(bash_cmd "git status")
assert "git status is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "git commit -am x")
assert "git commit -am is denied" '[ -n "$OUT" ] && grep -q "Bash" <<<"$OUT"'
assert "Bash deny points memo writes at the Write tool" 'grep -q "Write tool" <<<"$OUT" && grep -q ".agents/memory" <<<"$OUT"'
assert "Bash deny names <repo>/_temp as a temp dir" 'grep -qF "<repo>/_temp" <<<"$OUT"'
assert "non-kill deny carries no TaskStop hint" '! grep -q "TaskStop" <<<"$OUT"'
for k in "kill 123" "pkill -f vitest" "git status && killall node"; do
  OUT=$(bash_cmd "$k")
  assert "deny of '$k' points at TaskStop" 'grep -qF "Stopping your own background task? Use TaskStop with its task id." <<<"$OUT"'
done
OUT=$(bash_cmd "git status && git push -f origin main && git log")
assert "compound deny quotes the rejected segment" '[[ $OUT == "lead-guard: Rejected segment: \`git push -f origin main\` is work. Hand it to a subagent"* ]] && ! grep -qF "\`git status" <<<"$OUT"'
OUT=$(bash_cmd 'git status && git push -f origin `git branch --show-current`')
assert "quoted segment carries no backtick of its own" '[ "$(sed "s/.*Rejected segment: //; s/ is work\..*//" <<<"$OUT" | tr -cd "\`" | wc -c | tr -d " ")" -eq 2 ]'
assert "the deny of that rejected push stays under 2000 characters" '[ "${#OUT}" -lt 2000 ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/src/a.ts"}')
assert "a file edit deny opens with the tool and the way forward" '[[ $OUT == "lead-guard: Edit is work. Hand it to a subagent"* ]]'
NOJQ="$TMP_H/nojq"
mkdir -p "$NOJQ"
for t in bash cat awk sed tr grep git perl python3 dirname mktemp rm env head wc cut sort; do
  command -v "$t" >/dev/null && ln -sf "$(command -v "$t")" "$NOJQ/$t"
done
OUT=$(PATH="$NOJQ" bash "$HOOK" <<<'{"session_id":"lead1","tool_name":"Bash","tool_input":{"command":"git status && git push -f\torigin"}}')
assert "no-jq deny with a tab in the segment is valid JSON" '[ "$(jq -r .hookSpecificOutput.permissionDecision <<<"$OUT")" = deny ]'
MANY="$(printf 'git status; %.0s' $(seq 1000))git push -f"
START=$SECONDS
OUT=$(bash_cmd "$MANY")
assert "12 KB command with 1000 separators still denies within 15s" '[ -n "$OUT" ] && [ $((SECONDS - START)) -lt 15 ]'
OUT=$(fire lead1 Edit '{"file_path":"/repo/src/a.ts"}')
assert "Edit deny carries no Write-tool hint" '[ -n "$OUT" ] && ! grep -q "Write tool" <<<"$OUT"'
OUT=$(bash_cmd "flutter test")
assert "flutter test is denied" '[ -n "$OUT" ]'
OUT=$(bash_cmd "sed -n 1,5p f")
assert "sed -n is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "sed -i 's/a/b/' f")
assert "sed -i is denied" '[ -n "$OUT" ]'
OUT=$(bash_cmd "cmd 2>/dev/null")
assert "2>/dev/null is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "cmd 2>&1 | grep x")
assert "2>&1 is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "echo x > f")
assert "redirect to a file is denied" '[ -n "$OUT" ]'
OUT=$(bash_cmd "asc apps list")
assert "asc list is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "asc apps update --name y")
assert "asc update is denied" '[ -n "$OUT" ]'
OUT=$(bash_cmd "gh pr view 12")
assert "gh pr view is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "gh pr create --fill")
assert "gh pr create is silent" '[ -z "$OUT" ]'
OUT=$(bash_cmd "bash bin/ai-kit-claim.sh show")
assert "ai-kit-claim.sh is silent" '[ -z "$OUT" ]'

allow "ps -Ao args | grep -E 'pest|paratest|gradle' | grep -v grep"
allow "cat tests/Pest.php"
allow "git log -S kill"
allow "git stash list"
allow "git branch"
allow "git diff --stat"
allow "gh issue list"
allow "gh pr status"
allow "gh api repos/o/r/pulls"
allow "cat > \$TMPDIR/memo.md"
allow "cat > \${TMPDIR}memo.md"
allow "cat >> ${TMPDIR}memo.md"
allow "echo x > /tmp/x"
allow "echo x >> /private/tmp/x"
deny "./vendor/bin/pest"
deny "XDEBUG_MODE=off ./vendor/bin/pest --parallel"
deny "cd app && ./gradlew test"
deny "npx jest"
deny "kill 123"
deny "git stash"
deny "git stash pop"
deny "git clean -fd"
deny "git checkout -- src/a.ts"
deny "git branch -D old"
allow "git branch -d old"
deny "git add src/a.ts"
deny "rm notes.txt"
deny "composer install"
deny "composer update"
deny "composer require foo/bar"
deny "make"
deny "gh api -X POST repos/o/r/issues"
deny "gh api --method PATCH repos/o/r"
deny "gh pr comment 12 --body x"
deny "gh pr review 12 --approve"
allow "gh issue comment 3 --body x"
deny "echo x >> notes.md"
allow "printf 'x' >> ~/.claude/projects/foo/memory/MEMORY.md"
allow "echo w >> $HOME/.claude/projects/foo/memory/MEMORY.md"
allow "echo y >> \\\"\$HOME/.claude/projects/foo/memory/MEMORY.md\\\""
allow "cat > .agents/memory/project/note.md <<'EOF'"
deny "echo z >> src/app.ts"
deny "echo z > README.md"
allow "export PATH=/opt/bin:\$PATH; cd /repo; npx wrangler whoami; npx wrangler deployments list; npx wrangler d1 list; npx wrangler r2 bucket list; npx wrangler kv namespace list; grep -nE 'crons|triggers' wrangler.jsonc"
allow "npm ls"
allow "pnpm audit"
allow "yarn outdated"
allow "npx wrangler --version"
deny "cd x && npx wrangler deploy"
deny "npx expo run:ios"
deny "npm run build"
deny "pnpm install"
deny "npx wrangler whoami; npx wrangler deploy"
allow "curl -s https://example.com"
allow "curl -X GET https://example.com"
deny "curl -X POST https://example.com"
deny "curl --request DELETE https://example.com"
deny "curl -d a=1 https://example.com"
deny "curl --data-raw x https://example.com"
deny "curl -F f=@a https://example.com"
deny "wget --post-data=x https://example.com"
deny "http PUT example.com"
allow "http "
deny "npm run status"
deny "npm create vite"
allow "npm --version"
deny "npx wrangler deploy --version"
deny "npm run build -- --help"
deny "npm audit --fix"
deny "npm audit fix"
deny "curl -sd a=1 https://example.com"
deny "curl -da=1 https://example.com"
deny "curl --json {} https://example.com"
deny "http example.com name=x"
deny "https example.com count:=1"
deny "http example.com file@a.txt"
allow "http example.com Accept:application/json"
allow "curl -fsSL https://example.com"
allow "curl -D - https://example.com"
deny "perl -pi -e 's/a/b/' f"
deny "perl -i.bak -pe 's/a/b/' f"
allow "perl -ne 'print if /x/' f"
allow "perl -Ilib -e 'print 1'"
deny "python3 -c 'open(\\\"f\\\", \\\"w\\\").write(\\\"x\\\")'"
deny "node -e 'require(\\\"fs\\\").writeFileSync(\\\"f\\\", \\\"x\\\")'"
allow "python3 -c 'import json,sys; print(json.load(sys.stdin)[\\\"a\\\"])' < f.json"
allow "node -e 'console.log(process.version)'"
allow "python3 -c 'print(1)' | grep remove"
allow "python3 -c 'import sqlite3; c = sqlite3.connect(\\\"db\\\"); print(c.execute(\\\"SELECT 1\\\").fetchall())'"
deny "node -e \\\"fs.rmSync('x')\\\""
deny "touch f"
deny "mkdir -p d"
deny "ln -s a b"
allow "ls -ln"
deny "git switch main"
allow "git tag v1.0"
allow "git tag -a v1.0 -m x"
deny "git tag -d v1.0"
allow "git tag"
allow "git tag -l"
deny "git revert HEAD"
deny "git apply p.diff"
allow "git apply --check p.diff"
deny "git am p.patch"
deny "git -C /x commit -am a"
deny "git -c user.name=a commit"
deny "git -C a -C b push"
deny "cd r && git -C x add f"
allow "git -C x status"
allow "git -c core.pager=cat diff"
deny "/usr/bin/git -C x commit"
deny "git --no-pager commit"
deny "git -P commit"
allow "git --no-pager log"
deny "command rm -f x"
deny "command git commit"
allow "command -v git"
deny "wrangler deploy"
allow "wrangler whoami"
deny "gplay upload --track internal"
allow "gplay tracks list"
deny "pytest"
deny "python3 -m pytest"
deny "cargo test"
allow "cargo --version"
deny "go test ./..."
allow "go version"
# the review skill's main thread runs this under role=lead, so lead-guard must not block it
allow "bash bin/review-gate.sh --approve"
flush

echo "=== lead-guard: coordination rights ==="
# section: lead-guard-coordination
REPO="$TMP_H/repo" OUTSIDE="$TMP_H/outside" SCRATCH="$TMP_H/tmpdir/s"
mkdir -p "$REPO/docs/sub" "$REPO/.agents/memory" "$OUTSIDE" "$SCRATCH/d" "$REPO/src/tests" "$REPO/tests/Unit" "$REPO/test"
touch "$REPO/src/a.ts" "$REPO/src/a.test.ts" "$REPO/src/b.spec.ts" "$REPO/tests/Unit/FooTest.php" "$REPO/test/widget_test.dart" "$SCRATCH/xTest.php" "$SCRATCH/x.test.ts"
ln -s "$SCRATCH/x.test.ts" "$REPO/src/link.test.ts"
git -C "$REPO" init -q
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$REPO" worktree add -q "$TMP_H/wt" 2>/dev/null
git -C "$OUTSIDE" init -q
ln -s "$REPO" "$SCRATCH/link"
touch "$REPO/a.md" "$REPO/docs/b.md" "$SCRATCH/f"

# a variable is blamed only when the segment passes with a literal in its place
for c in 'mkdir -p $S/notes' 'cat a > ${S}/x' 'S=/tmp/a; rm $S/x' 'S=/tmp/a; mkdir $S/y; rm $S/x' 'bash -c "$CMD"' 'git add $W/a.ts' 'git -C $W add a.md' 'git -C "$W" commit -m x' 'echo "$(rm $S/x)"'; do
  OUT=$(raw "$c")
  assert "refused for its variable, so the deny says use a literal path: $c" '[[ $OUT == "lead-guard: Rejected "*" is work. "*"use a literal path"* ]] && [[ ${OUT%%use a literal path*} != *subagent* ]]'
done
assert "the last case names the substitution" '[[ $OUT == *"substitution: \`rm \$S/x\`"* ]]'
OUT=$(raw 'S=/tmp/a; mkdir $S/y; git push -f')
assert "a segment that passes through an earlier VAR=path is not the one blamed" '[[ $OUT == *"Rejected segment: \`git push -f\`"* ]]'
OUT=$(raw 'echo "$(git push -f)"')
assert "a rejected substitution opens the deny" '[[ $OUT == "lead-guard: Rejected command substitution: \`git push -f\` is work. Hand it"* ]]'
for c in 'git reset --hard $REV' '$S/run-all.sh' 'S=/repo; mkdir $S/x' 'rm -rf $HOME/src' 'git add -A $W'; do
  OUT=$(raw "$c")
  assert "work with or without a variable gets no literal-path advice: $c" '[[ $OUT == "lead-guard: Rejected segment: "*" is work. Hand it to a subagent"* ]]'
done

# writes through Bash inside the memo and temp dirs
ok "echo x > $SCRATCH/f"
ok 'echo x >>/tmp/f 2>/private/tmp/err'
ok 'echo x >> "$HOME/.claude/n.md"'
ok 'mkdir -p ${TMPDIR}n && cd ${TMPDIR}n && touch a b && rm -f a'
ok "sed -i '' 's/a/b/' /tmp/f"
ok "sed -i.bak -e 's|/x|/y|g' ~/.claude/n.md"
ok "cp $REPO/a.md /tmp/a.md"
ok 'cp -R ../x/*.md /tmp/d/'
ok 'cp /tmp/a "/tmp/b c"'
no 'command rm -f src/a'
ok "/usr/bin/sed -i '' '/^## x/a\\
- y; w src/z
' /tmp/f"
no "sed -i '' '/x/a\\
y
w src/z
' /tmp/f"
ok 'rm -rf /tmp/a/b && rm -f .agents/memory/old.md ~/.claude/n.md .planning/x'
ok 'rm --recursive /tmp/a/b'
for a in -r -R -fr -rf --recursive '-f -R'; do
  no "rm $a .agents/memory/d"
done
no 'rm -r ~/.claude/d'
no 'rm -r /tmp/a .planning/d'
for a in 'echo x | tee /tmp/a' 'mv /tmp/a /tmp/b' 'chmod +x /tmp/a' 'ln -s /tmp/a /tmp/b' 'command rm -f /tmp/a' 'S=/tmp/x; rm $S/y'; do no "$a"; done
ok "cd $SCRATCH; rm -f old.md; echo x > new.md"
ok "(cd $SCRATCH && rm -f old.md)"
ok 'cat > .agents/memory/n.md'
no 'rm /tmp/../etc/x'
no 'echo x > /tmp/../etc/x'
no 'echo x > /tmp/$UNKNOWN'
no 'echo x > /tmp/$(date +%s)'
no 'cp /tmp/a docs/a.md'
no 'cp /tmp/a "docs/a b.md"'
no 'mv docs/a.md /tmp/a.md'
no 'rm "/tmp/a" "src/b"'
no 'rm /tmp/a src/b'
no 'cp -t src /tmp/a /tmp/b'
no 'tee /tmp/a src/b'
no 'touch /tmp/a src/b'
no 'mkdir -p /tmp/a src/b'
no 'chmod +x src/a.sh'
no 'ln -s /repo/src /tmp/l'
no 'ln -s ../x /tmp/l'
no "sed -i '' 's/a/b/' src/a"
no "sed -i 's/a/b/w src/x' /tmp/a"
no "sed -i '1e git push -f' /tmp/a"
no "sed -i 's/a/b/e' /tmp/a"
no 'rm -rf /tmp'
no 'rm -rf "$TMPDIR"'
no 'rm -rf /private/tmp/.'
no 'rm -rf /tmp/*'
no 'rm -rf ~/.claude'
no 'rm -rf .planning'
no 'rm -rf .agents/memory/'
no 'rm /tmp/{a,../etc/b}'
no 'rm /tmp/`pwd`'
no 'rm -rf /tmp/$X/y'
no 'S=/tmp/x; read S; rm -rf $S/y'
no 'false && S=/tmp/x; rm -rf $S/y'
# <repo>/_temp holds review and jury input, so it counts as a temp dir
mkdir -p "$REPO/_temp"
ln -s "$OUTSIDE" "$REPO/src/_temp"
ok 'echo x > _temp/r.md'
ok "echo x >> $REPO/_temp/r.md"
ok "sed -i '' 's/a/b/' _temp/r.md"
ok 'mkdir -p _temp/jury && touch _temp/jury/a.md'
ok 'cp src/a.ts _temp/a.ts'
ok 'rm -rf _temp/jury'
no 'rm -rf _temp'
no 'echo x > _temp/../src/a.ts'
no 'echo x > my_temp/a'
# a _temp symlinked out of the repo is no temp dir
no 'echo x > src/_temp/a'
mkdir -p "$REPO/lib/_temp" "$OUTSIDE/_temp"
no 'echo x > lib/_temp/x.php'
no "echo x > $OUTSIDE/_temp/x"
for a in "chdir $REPO" "pushd $REPO" "alias x=y" "eval x" "source /tmp/x" ". /tmp/x" "command cd $REPO" "builtin cd $REPO" "HOME=$REPO" "export TMPDIR=$REPO" "read HOME"; do
  no "cd $SCRATCH; $a; rm a"
done
no "HOME=$REPO; rm \$HOME/.claude/x"
no "read HOME; rm ~/.claude/x"
no "export TMPDIR=$REPO; echo x > \$TMPDIR/x"
no 'S=/repo/src; rm -rf $S/y'
no 'false &&
S=/tmp/x; rm -rf $S/y'
no "false && # c
cd $SCRATCH; rm a"
no "cd /tmp && rm -rf *"
no "touch /tmp/a; echo \"it's\"; git push -f; echo \"it's\""
no "touch /tmp/a; echo it\\'s
git push -f
echo \\'"
no 'tee /tmp/x >(bash)'
no 'mv /tmp/a/* /tmp/b'
no "git -C $REPO -C /x add a.md"
no 'HOME=/repo; rm ~/.claude/x'
no 'cd src && rm a'
no "false && cd $SCRATCH; rm a"
no "cd $SCRATCH/none; rm a"
no "cd $SCRATCH || rm a"
no "cd $SCRATCH | rm a"
no "(cd $SCRATCH); rm a"
no "cd $SCRATCH && cd - && rm a"
no "cd $SCRATCH && pushd $REPO; rm a"
no "f() { cd $REPO; }; cd $SCRATCH; f; rm a"
no "echo x > $SCRATCH/link/a.md"
no "rm -rf $SCRATCH/link/docs"
no "touch $SCRATCH/d/x && git commit -am x"
no "touch /tmp/a \$'\\'' ; git push -f ; echo '"
no "# it's
touch /tmp/a; git push -f; echo 'x'"
no 'echo x > /tmp/a; git push -f'
no 'cp /tmp/a /tmp/b
git push -f'
ok "grep -c 'x
rm y' /tmp/a"
flush

# coordination docs at the repo root
doc() { jq -n --arg t "$1" --arg f "$2" --arg d "$REPO" '{session_id: "lead1", tool_name: $t, cwd: $d, tool_input: {file_path: $f}}' | bash "$HOOK"; }
for f in CONTEXT.md docs/decisions.md docs/roadmap.md; do
  for t in Edit Write MultiEdit; do
    OUT=$(doc $t "$REPO/$f")
    assert "$t $f is silent" '[ -z "$OUT" ]'
  done
  OUT=$(doc Edit "$TMP_H/wt/$f")
  assert "Edit $f in a worktree is silent" '[ -z "$OUT" ]'
  OUT=$(doc Edit "$OUTSIDE/$f")
  assert "Edit $f in another repo is denied" '[ -n "$OUT" ]'
done
for f in README.md docs/b.md docs/sub/CONTEXT.md docs/docs/roadmap.md docs/../CONTEXT.md decisions.md \
  docs/adr/sub/0002-x.md docs/adr/0002-x.txt docs/sub/docs/adr/0002-x.md docs/adr/../../CHANGELOG.md CHANGELOG.txt \
  src/a.ts tests/bin/cases/a.sh .claude/rules/a.md workflow/skills/a/SKILL.md; do
  OUT=$(doc Edit "$REPO/$f")
  assert "Edit $f is denied" '[ -n "$OUT" ]'
done
# a changelog git tracks at any depth of the session's repo, ADRs directly under docs/adr at its root
mkdir -p "$REPO/docs/adr" "$REPO/workflow" "$REPO/.claude/rules" "$OUTSIDE/docs/adr" "$OUTSIDE/workflow"
touch "$REPO/CHANGELOG.md" "$REPO/workflow/CHANGELOG.md" "$OUTSIDE/CHANGELOG.md" "$OUTSIDE/workflow/CHANGELOG.md"
git -C "$REPO" add CHANGELOG.md workflow/CHANGELOG.md
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q -m changelog
git -C "$OUTSIDE" add CHANGELOG.md workflow/CHANGELOG.md
git -C "$TMP_H/wt" reset -q --hard "$(git -C "$REPO" rev-parse HEAD)"
for f in .claude/rules/CHANGELOG.md docs/CHANGELOG.md; do
  OUT=$(doc Write "$REPO/$f")
  assert "Write of an untracked $f is denied" '[ -n "$OUT" ]'
done
touch "$REPO/.claude/rules/CHANGELOG.md"
git -C "$REPO" add .claude/rules/CHANGELOG.md
for t in Edit Write; do
  OUT=$(doc $t "$REPO/.claude/rules/CHANGELOG.md")
  assert "$t of a changelog that is only staged is denied" '[ -n "$OUT" ]'
done
for f in CHANGELOG.md workflow/CHANGELOG.md docs/adr/0001-x.md; do
  for t in Edit Write MultiEdit; do
    OUT=$(doc $t "$REPO/$f")
    assert "$t $f is silent" '[ -z "$OUT" ]'
  done
  OUT=$(doc Edit "$TMP_H/wt/$f")
  assert "Edit $f in a worktree is silent" '[ -z "$OUT" ]'
  OUT=$(doc Edit "$OUTSIDE/$f")
  assert "Edit $f in another repo is denied" '[ -n "$OUT" ]'
done
OUT=$(doc NotebookEdit "$REPO/docs/adr/0001-x.md")
assert "NotebookEdit of an ADR is denied" '[ -n "$OUT" ]'
ln -s "$OUTSIDE" "$REPO/out"
OUT=$(doc Edit "$REPO/out/CHANGELOG.md")
assert "Edit of a changelog through a symlinked dir is denied" '[ -n "$OUT" ]'
ln -s a.md "$REPO/CONTEXT.md"
OUT=$(doc Edit "$REPO/CONTEXT.md")
assert "Edit of a symlinked CONTEXT.md is denied" '[ -n "$OUT" ]'
# an append to a lead file passes; an overwrite or another target stays work
ok "cat >> docs/decisions.md <<'EOF'
- 2026-12-12: a decision
EOF"
ok 'echo x >> docs/roadmap.md'
ok "printf '%s\n' x >> $REPO/docs/adr/0001-x.md"
ok 'echo x >> CHANGELOG.md'
for a in 'echo x > docs/roadmap.md' 'echo x >> README.md' 'echo x >> docs/sub/CONTEXT.md' 'echo x >> docs/CHANGELOG.md' \
  'echo x >> docs/../CONTEXT.md' "echo x >> $OUTSIDE/CONTEXT.md" 'echo x >> docs/decisions.md > src/a.ts' \
  'echo x >> docs/decisions.md; git push -f'; do
  no "$a"
done
flush
ln -s ../src/a.ts "$REPO/docs/roadmap.md"
no 'echo x >> docs/roadmap.md'
flush

# git add with literal files
mkdir -p "$REPO/olddir"
touch "$REPO/old.md" "$REPO/olddir/x.md" "$TMP_H/wt/w.md"
git -C "$REPO" add old.md olddir/x.md
git -C "$REPO" -c user.name=t -c user.email=t@t commit -q -m old old.md olddir/x.md
rm -r "$REPO/old.md" "$REPO/olddir"
ok 'git add a.md docs/b.md'
ok 'git add old.md'
no 'git add olddir'
ok "git -C $TMP_H/wt add w.md"
ok "git -C $REPO add -- a.md"
ok "cd $REPO && git add \"a.md\" 'docs/b.md'"
no 'git add gone.md'
for a in . docs docs/ '*.md' "'*.md'" ':/a.md' -A '-- -A' '"$F"' '$(ls)' '`ls`' '' '--'; do
  no "git add $a"
done
no 'git add ~/a.md'
no 'git -C rel add a.md'
no "git -C $REPO add docs"
no "git -C \$R add a.md"
ok 'git add a.md && git commit -m x'
no 'GIT_DIR=/x git add a.md'
no 'cd nowhere; git add a.md'

# clean up without force
ok 'git worktree remove .agents/worktrees/w'
ok 'git branch -d a feat/b'
no 'git worktree remove -f .agents/worktrees/w'
no 'git worktree remove .agents/worktrees/w -f'
no 'git worktree remove "$W"'
no 'git branch -D a'
no 'git branch -df a'
no 'git branch -d a --force'
no 'git branch -M a'
no 'git branch -f a HEAD'
ok 'git branch -m a'
ok 'git branch -vv --merged'
no 'git branch --delete --force a'
no 'git branch -d $(git branch)'

# ship rights: commit, push, pull requests, issue close, one test file, lint, release
ok 'git commit -m x'
ok 'git commit -s -m "fix(x): y; rm -rf src"'
ok "git commit -m \"\$(cat <<'EOF'
feat(x): y

make it so; rm -rf src
EOF
)\""
ok "git commit -F - <<'EOF'
feat(x): y; git push -f
EOF"
ok 'git commit -F /tmp/msg.txt'
ok 'COMMIT_INTENT=multi-scope git commit -F /tmp/msg.txt'
for a in 'SHELLOPTS=noexec git commit -m x' 'HUSKY=0 git commit -F /tmp/m' 'GIT_INDEX_FILE=x git commit -m x' \
  'COMMIT_INTENT=x git push --force' 'COMMIT_INTENT=x git commit -a -m x' 'X=$(touch src/a) git commit -m x'; do
  no "$a"
done
ok "git -C $REPO commit -m x"
ok 'git add a.md && git commit -m x && git push'
for a in 'git push' 'git push -u origin HEAD' 'git push origin main v1.2.3' 'git push --follow-tags' 'git push origin "main"' "git push my-fork_2.x 'main'" \
  'git push origin origin/master:refs/heads/epic/x' 'git push origin HEAD:refs/heads/a' 'git push origin "a:b"'; do ok "$a"; done
for a in 'git commit -a -m x' 'git commit --all -m x' 'git commit -m x a.md' 'git commit -m x -- a.md' 'git commit --amend --no-edit' \
  'git commit --no-verify -m x' 'git commit -m $X' 'git commit -m x -o a.md' 'git commit -m "$(git push -f)"' \
  'git push -f' 'git push --force' 'git push --force-with-lease' 'git push origin +main' 'git push origin --delete x' \
  'git push origin :x' 'git push -d origin x' 'git push --mirror' 'git push --prune origin' 'git push origin $B' 'git push --no-verify' \
  'git push origin "+main"' "git push origin '+main'" 'git push origin "main" "+x"' \
  'git push origin main:' 'git push origin a:b:c' 'git push origin +origin/master:refs/heads/x' 'git push -f origin origin/master:refs/heads/x' \
  'git push https://example.com/r.git main' 'git push ext::sh main' "git push 'ext::sh' main" 'git push "-f"' \
  'git push origin/x main'; do
  no "$a"
done
ok 'gh pr create --fill'
ok "gh pr create -t x --body \"\$(cat <<'EOF'
one; git push -f
EOF
)\""
ok 'gh pr merge 3 --squash'
ok 'gh issue close 3 --reason completed'
for a in 'gh pr merge 3 --squash --delete-branch' 'gh pr merge 3 -sd' 'gh pr merge 3 -d' 'gh pr merge 3 --admin' 'gh pr merge 3 && git push -f'; do no "$a"; done
for a in 'bash tests/bin/cases/lead-guard-hook.sh' './tests/bin/cases/lead-guard-hook.sh' 'shellcheck -S warning bin/a.sh' \
  'bash bin/release.sh minor --bump-marketplace' 'bash bin/ai-kit-issue-meta.sh 3 --status Doing'; do ok "$a"; done
for a in './tests/bin/run-all.sh' 'bash tests/bin/run-all.sh' 'nice -n 10 bin/ai-kit-heavy-run.sh ./tests/bin/run-all.sh' \
  'bash "$HOME/.config/ai-kit/plugin-current/bin/ai-kit-heavy-run.sh" pnpm build' 'bin/deploy.sh' 'bash scripts/deploy-prod.sh' \
  'dep deploy production' 'vendor/bin/dep deploy' 'firebase deploy' 'fly deploy' 'kamal deploy' 'netlify deploy --prod' 'vercel deploy --prod' \
  'git push && ./deploy' 'bash -x tests/bin/run-all.sh' 'bash -c ./tests/bin/run-all.sh' 'bash -c "./tests/bin/run-all.sh"' \
  'nice -10 ./tests/bin/run-all.sh' 'env A=1 ./tests/bin/run-all.sh' 'env ./tests/bin/run-all.sh' 'time ./tests/bin/run-all.sh' \
  'nohup ./tests/bin/run-all.sh' 'timeout 600 ./tests/bin/run-all.sh' 'nohup bin/ai-kit-heavy-run.sh pnpm build' \
  'timeout -k 5 60s bin/ai-kit-heavy-run.sh pnpm build' 'timeout -s KILL 10m ./tests/bin/run-all.sh' 'timeout --signal=KILL --foreground 10m ./tests/bin/run-all.sh' 'env bin/deploy.sh' 'time fly deploy' 'gh workflow run release.yml'; do
  no "$a"
done
# reads that only quote a deploy or suite name
for a in 'grep -n "x; deploy" a.md' 'rg "|deploy" .' 'echo "a|deploy"' "grep -rn 'run-all.sh' tests" 'gh workflow list'; do ok "$a"; done

# the project's own checks: one test file, lint or type check, release
for a in 'vitest run src/a.test.ts' 'npx vitest run src/a.test.ts --reporter=dot' 'pnpm vitest run src/a.test.ts' \
  'pnpm exec vitest run src/b.spec.ts' "npx vitest run 'src/a.test.ts'" 'yarn jest src/a.test.ts --ci' 'bunx jest src/a.test.ts' \
  'bun x jest --runInBand src/a.test.ts' 'node_modules/.bin/jest src/a.test.ts' "npx jest $REPO/src/a.test.ts" \
  'vendor/bin/pest tests/Unit/FooTest.php' './vendor/bin/phpunit tests/Unit/FooTest.php' 'pest tests/Unit/FooTest.php --compact' \
  'php artisan test tests/Unit/FooTest.php' 'flutter test --no-pub test/widget_test.dart' 'dart test test/widget_test.dart' 'cd src && npx vitest run a.test.ts'; do ok "$a"; done
for a in 'npx vitest run' 'npx vitest src/a.test.ts' 'npx vitest run src/a.test.ts --watch' 'npx vitest run src/a.test.ts src/b.spec.ts' \
  "npx vitest run 'src/*.test.ts'" 'npx vitest run $F' 'npx vitest run src/a.ts' 'npx vitest run src/gone.test.ts' \
  'npx vitest run "$(ls src/*.test.ts | head -1)"' 'npx jest' 'vendor/bin/pest' 'php artisan test' \
  'php artisan test --filter=FooTest' 'php artisan test --filter FooTest' 'flutter test test/widget_test.dart' 'dart test' \
  'npx vitest run src/../src/a.test.ts' "vendor/bin/phpunit $SCRATCH/xTest.php" "cd $SCRATCH && npx vitest run x.test.ts" 'php artisan migrate' \
  'npx -y vitest run src/a.test.ts' 'npx vitest@latest run src/a.test.ts' 'npx pest tests/Unit/FooTest.php' \
  'vendor/bin/vitest run src/a.test.ts' 'npm exec vitest run src/a.test.ts' 'XDEBUG_MODE=off vendor/bin/pest tests/Unit/FooTest.php' \
  'npx vitest run src/a.test.ts && npm test' 'npx vitest run src/a.test.ts > src/out.txt' 'npx vitest run src/a.test.ts | tee src/out.txt' \
  'nice -n 10 npx vitest run src/a.test.ts'; do
  no "$a"
done
for a in 'npx eslint src/a.ts src/b.spec.ts' 'eslint .' 'pnpm eslint --max-warnings=0 src' 'npx tsc --noEmit' \
  'tsc --noEmit -p tsconfig.app.json' 'npx prettier --check src' 'vendor/bin/pint --test' \
  'vendor/bin/phpstan analyse --memory-limit=1G src' 'flutter analyze' 'pnpm lint' 'pnpm run typecheck' \
  'npm run lint' 'yarn lint' 'yarn run typecheck' 'bun run lint'; do ok "$a"; done
for a in 'npx eslint --fix src' 'npx eslint $DIR' 'npx tsc' 'npx prettier --write src' 'prettier --check -w src' \
  'vendor/bin/pint' 'vendor/bin/phpstan analyse --generate-baseline' 'vendor/bin/phpstan' 'flutter analyze --watch' \
  'pnpm lint --fix' 'pnpm run lint:fix' 'npm lint' 'npx eslint src && npx eslint --fix src'; do
  no "$a"
done
for a in 'gh release create v1.2.0 --title "v1.2.0" --notes-file notes.md dist/app.zip' 'git tag v1.2.0' \
  'git tag -a v1.2.0 -m "Release v1.2.0"' 'git push origin --tags' 'npx release-it' 'npx release-it minor --ci'; do ok "$a"; done
for a in 'gh release create $TAG' 'gh release create v1 --notes "$(git log)"' 'gh release delete v1' 'git tag -d v1.2.0' \
  'git tag --force v1.2.0' 'git tag v1.2.0 HEAD~1' 'npx release-it --no-git.requireCleanWorkingDir' 'npx release-it 2.0.0'; do
  no "$a"
done
# end-to-end runs, builds and installs, bare and behind a wrapper
for a in 'npx playwright test' 'playwright test' 'patrol test' 'maestro test f.yaml' 'vite build' 'npx next build' 'astro build' \
  'flutter build ios' 'npm run build' 'pnpm install' 'yarn add x' 'bun install' 'npm ci' \
  'nice -n 10 npx playwright test' 'env CI=1 npx playwright test' 'time pnpm exec playwright test' 'timeout 600 npx playwright test' \
  'bash -c "npx playwright test"' "sh -c 'pnpm build'" 'nice patrol test' 'env maestro test f.yaml' 'nohup pnpm install' \
  'nice -n 10 npm run build' 'time vite build' 'env next build' 'timeout 60 astro build' 'nice flutter build ios' \
  'bash -c "flutter build apk"' 'time composer install' 'nice -n 10 vendor/bin/pest' 'env npx vitest'; do
  no "$a"
done
for a in 'npx wrangler whoami' 'pnpm why' 'composer show' 'grep -n "vite build" a.md' 'cat vitest.config.ts'; do ok "$a"; done
# bun scripts, more installs and builds, shell -c bodies, wrapper flags, release reach
for a in 'bun run lint --fix' 'bun lint --fix' 'bun lint' 'bun run lint -- --fix' 'bun run lint:fix' 'bun run format' 'bun update' 'bun remove x' \
  'bun upgrade' 'composer up' 'composer upgrade' 'turbo run build' 'nx run app:build' 'sh -c "cd app && pnpm install"' \
  'bash -c "echo hi; pnpm build"' 'bash -c "echo hi && npx playwright test"' "bash -c 'X=1 pnpm install'" "sh -c 'nice pnpm install'" \
  "bash -c '  pnpm install'" 'bash -c "ai-kit-heavy-run.sh pnpm lint"' 'bash -c "npx vitest run src/a.test.ts"' \
  'env -i pnpm install' 'env -u X pnpm build' "env 'X=1' pnpm install" 'time -p pnpm build' 'nice --adjustment=10 pnpm install' \
  'gh release create v1 -R o/r' 'gh release create v1 --repo o/r' 'gh release create v1 --repo=o/r' 'gh release create v1 --target abc123' \
  'gh release create v1 --target=abc123' 'gh release create v1 -F /etc/notes.md' 'gh release create v1 --notes-file ../n.md' \
  'gh release create v1 --notes-file=/tmp/n.md' 'gh release create v1 /etc/passwd' 'gh release create v1 dist/../../x.zip'; do
  no "$a"
done
ok 'gh release create v1 -F notes.md dist/app.zip'
# a package manager flag with a value behind a wrapper; a test file linked out of the repo
for a in 'nice -n 10 pnpm --filter web build' 'nice -n 10 pnpm --filter web install' 'nice -n 10 pnpm --filter web test' \
  'nice -n 10 pnpm --filter web exec vitest run' 'nice -n 10 pnpm -C web install' 'nice -n 10 pnpm --dir web build' \
  'nice -n 10 npm --prefix web run build' 'nice -n 10 yarn workspace web build' 'env CI=1 pnpm --filter web build' \
  'time pnpm --filter web build' 'npx vitest run src/link.test.ts'; do
  no "$a"
done
for a in 'pnpm list' 'npm ls' 'pnpm why' 'nice -n 10 pnpm list' 'env CI=1 npm ls' 'time pnpm audit'; do ok "$a"; done
# an assignment in front of or between wrappers
for a in 'CI=1 nice pnpm --filter web install' 'CI=1 nice -n 10 pnpm --filter web exec vitest run' \
  'CI=1 timeout 600 npm --prefix web run build' 'X=1 time pnpm --filter web build' 'CI=1 nice -n 10 pnpm --filter web build' \
  'nice CI=1 pnpm --filter web build' 'env CI=1 nice pnpm -C web install' 'CI=1 nice npx playwright test' \
  'CI=1 nice composer install' 'X=1 time vendor/bin/pest'; do
  no "$a"
done
for a in 'CI=1 pnpm list' 'CI=1 nice -n 10 pnpm list'; do ok "$a"; done

# issue cards
ok 'gh issue create --title "x; y" --body-file /tmp/b.md'
ok "gh issue edit 3 --add-label 'a (b)'"
ok 'gh issue comment 3 --body "see $X and \`code\`"'
ok 'gh issue comment 3 --body "$(cat /tmp/b.md)"'
ok "gh issue create -t x --body \"\$(cat <<'EOF'
one; git push -f
EOF
)\""
for a in 'delete 3' 'transfer 3 o/r' 'lock 3' 'unlock 3'; do no "gh issue $a"; done
no 'gh issue comment 3 --body "$(git push -f)"'
no 'gh issue comment 3 --body "`git push -f`"'
no 'gh issue comment 3 --body $(git push -f)'
no 'gh issue comment 3 --body x && git push -f'
no 'gh issue comment 3 --body x > src/a'
no 'gh issue comment 3 --delete-last'
no 'gh issue comment 3 --delete-last=true --yes'
no 'gh issue comment 3 "--delete-last"'
ok 'gh issue comment 3 --edit-last --body x'
ok 'GH_HOST=github.com gh issue comment 3 -R acme/repo --body-file /tmp/b.md'
ok 'GH_HOST=github.com gh issue create -t x --body-file /tmp/b.md'
ok 'GH_HOST=github.com gh pr merge 3'
ok 'GH_HOST=github.com gh issue close 3'
for a in 'GH_HOST=evil.example gh issue comment 3 --body-file /tmp/b.md' \
  'GH_HOST="github.com" gh issue comment 3 --body-file /tmp/b.md' 'PATH=/tmp/x gh issue comment 3 --body-file /tmp/b.md' \
  'GH_CONFIG_DIR=/tmp/x gh issue comment 3 --body-file /tmp/b.md' 'GH_HOST=github.com GH_HOST=github.com gh issue comment 3 --body-file /tmp/b.md' \
  'GH_HOST=github.com.evil.example gh issue comment 3 --body x' 'XGH_HOST=github.com gh issue comment 3 --body x' \
  'GH_HOST=github.com GH_TOKEN=x gh issue comment 3 --body x' 'GH_HOST=github.com command gh issue comment 3 --body x' \
  'GH_HOST=github.com gh issue comment 3 --body-file /tmp/b.md && git push -f'; do no "$a"; done
no 'gh pr comment 3 --body x'
ok 'gh pr merge 3'
ok 'gh release create v1'
no 'gh repo edit'
no "gh issue create --body \"\$(cat <<'EOF'
x
EOF
git push -f
EOF
)\""

# gh api GET and heredoc bodies
ok 'gh api -X GET repos/o/r'
ok 'gh api --method GET search/issues -f q=x'
no 'gh api -X GET -X POST repos/o/r'
no 'gh api -XPOST repos/o/r'
no 'gh api --method=PATCH repos/o/r'
ok 'gh api repos/o/foo-x'
no 'gh api -X DELETE repos/o/r -f "a= -X GET"'
no 'gh api -X GET a; gh api -X POST b'
ok "cat <<'EOF'
git push -f
it's \"x
rm -rf src
echo > src/a
EOF"
ok 'cat > /tmp/x <<EOF
git commit -m x
EOF
ls'
ok "cat >> /tmp/x <<-'EOF' | wc -l
	kill 1
	EOF"
ok "gh issue create -t x -F - <<'EOF'
git push -f
EOF"
no "cat > src/a <<'EOF'
x
EOF"
no 'cat <<EOF
$(git push -f)
EOF'
no 'cat <<EOF
`git push -f`
EOF'
no 'cat <<EOF
x
EOF
git push -f'
for sh in 'bash <<EOF' 'python3 - <<EOF' "bash <<'EOF'" 'cat <<EOF | bash' "cat <<'EOF' 2>&1 | bash" 'cat <<EOF &> /tmp/x | bash' 'gh alias import - <<EOF' 'cat <<EOF | sort --compress-program=sh' 'cat <<EOF |' '$SHELL <<EOF' './x <<EOF' 'bash <(cat <<EOF' 'cat <<EOF > >(bash)'; do
  no "$sh
git push -f
EOF
"
done
# an unquoted heredoc runs its backticks, quotes or not
no 'python3 - <<EOF
print("run `make x` now")
EOF'
ok "python3 - <<'EOF'
print(\"run \`make x\` now\")
EOF"
no '{
cat <<EOF
git push -f
EOF
} 2>&1 | bash'
no '$(
cat <<EOF
git push -f
EOF
)'
no 'echo hi # <<EOF
git push -f
EOF'
no '(( x = 1<<EOF ))
git push -f
EOF'
no "cat <<A <<B
A
cat <<X
B
git push -f
X"
no 'cat <<EOF-1
EOF-1
git push -f
EOF'
no 'cat <<\EOF
EOF
git push -f'

# single-quoted printf/echo text is data
MEMO="$HOME/.claude/projects/p/memory/notes.md"
# shellcheck disable=SC2016
ok "printf '%s\n' '- row text with \`a && b\`, (parens), > and \$? inside' >> $MEMO"
ok "echo 'a > b; c | d' >> $MEMO"
# shellcheck disable=SC2016
for a in "echo 'x' && git push -f" "printf '%s' 'x' > src/app.js" "printf '%s' '>' > src/app.js" \
  "printf '%s' \"a && git push -f\" && git push -f" 'echo `git push -f`' "echo 'unterminated && git push -f" \
  "printf 'a'\\''b' && git push -f" "echo \"a > b\" >> $MEMO" "cat 'a > b' >> $MEMO" "echo 'a > b' > src/app.js"; do no "$a"; done
ok "gh issue comment 1 --body 'x && git push -f'"
flush

# coordination forms the audit of denied lead calls asked for
for a in 'open -a "Brave Browser" "https://x.test/a?b=1&c=2"' 'open -a Safari file:///tmp/r.html' "open -a 'Google Chrome' docs/report.html" \
  'open https://x.test'; do ok "$a"; done
for a in 'open -a Simulator' 'open -a Herd https://x.test' 'open -a "Brave Browser" file:///x.sh' 'open -a Brave' \
  'open -a Safari https://x.test src/a'; do no "$a"; done
# a variable assigned to a temp or memo path in the same call
ok "S=$SCRATCH/v; mkdir -p \$S; cat > \$S/f <<EOF
x
EOF"
ok 'S=/private/tmp/x; echo x > ${S}/y; touch $S/z; sed -i "" "s/a/b/" $S/y'
for a in 'echo x > $S/y' 'S=/repo/src; echo x > $S/y' 'S=/tmp/x; read S; echo x > $S/y' 'S=/tmp/x; S=src; echo x > $S/y' \
  '(S=/tmp/x); echo x > $S/y' 'false && S=/tmp/x; echo x > $S/y' 'S=/tmp/x; cd $S; rm y' \
  'RANDOM=/tmp/x; echo x > $RANDOM/y' 'IFS=/; S=/tmp/x; echo x > $S/y' 'UID=/tmp/x; echo x > $UID/y'; do no "$a"; done
# any sed or perl script on one memo file
ok "sed -i '' '/^## x/,/^## y/{/z/d;}' ~/.claude/projects/p/memory/MEMORY.md"
ok "perl -0pi -e 's/a\\n/b/g; s{x}{y}' .agents/memory/n.md"
ok "perl -pi -e 's/x/y/' ~/.claude/n.md"
for a in "perl -pi -e 's/x/y/' ~/.claude/n.md src/a" "perl -pi -e 's/x/y/' src/a" "sed -i '' '/x/{d;}' ~/.claude/n.md src/a" \
  "sed -i '' '1e git push -f' /tmp/a" "perl -pi -e 's/x/y/' /tmp/a" "sed -i '' 's/x/y/w src/app.js' .agents/memory/n.md" \
  "sed -i '' '/x/{e git push -f
}' ~/.claude/n.md" "perl -pie 'tools/x.pl' .agents/memory/n.md" \
  "sed -i '' 's/a/b/i;w src/x' .agents/memory/n.md" "sed -i '' 's/.*/date/ie' .agents/memory/n.md" "sed -i '' 's/[/]/x/;w src/x' .agents/memory/n.md"; do no "$a"; done
ok "sed -i '' 's/[/]/x/i' .agents/memory/n.md"
# research notes in the session's repo
mkdir -p "$REPO/.agents/research/t"
ok 'mkdir -p .agents/research/t2 && echo x > .agents/research/t2/n.md'
for a in 'echo x > .agents/research/t/n.sh' 'echo x > .agents/research/t/sub/n.md' "echo x > $OUTSIDE/.agents/research/t/n.md"; do no "$a"; done
# gh writes a lead makes while coordinating
for a in 'gh api -X POST repos/o/r/issues/12/sub_issues -F sub_issue_id=345' 'gh api --method POST /repos/o/r/issues/12/sub_issues -f sub_issue_id=345' \
  'gh issue reopen 3' 'env -u GH_TOKEN gh issue comment 3 --body x'; do ok "$a"; done
for a in 'gh api -X POST repos/o/r/issues/12/comments -f body=x' 'gh api -X DELETE repos/o/r/issues/12/sub_issues -F sub_issue_id=345' \
  'gh api -X POST repos/o/r/issues/12/sub_issues -F sub_issue_id=345 -F replace_parent=true' 'env -u GH_TOKEN git push -f'; do no "$a"; done
# read-only artisan and D1 queries
for a in 'php artisan route:list --path=api --json' 'php artisan migrate:status' 'php artisan about --only=environment' \
  'npx wrangler d1 execute app --remote --command "SELECT id FROM users; "' "pnpm exec wrangler d1 execute app --local --json --command ' select 1'" \
  'bunx wrangler d1 execute app --remote --command "select count(*) from t"'; do ok "$a"; done
for a in 'php artisan migrate' 'php artisan route:cache' 'php artisan tinker' \
  'npx wrangler d1 execute app --remote --command "DELETE FROM users"' 'npx wrangler d1 execute app --remote --command "SELECT 1; DROP TABLE t"' \
  'npx wrangler d1 execute app --remote --file q.sql' 'npx wrangler d1 execute app --command "SELECT 1"'; do no "$a"; done
flush
# a second account's memo dir counts only through its link into ~/.claude/projects
mkdir -p "$HOME/.claude/projects/p/memory" "$HOME/.claude-hazarfan"
ln -s "$HOME/.claude/projects" "$HOME/.claude-hazarfan/projects"
HZ="$HOME/.claude-hazarfan/projects/p/memory/MEMORY.md"
OUT=$(doc Write "$HZ")
assert "Write to a linked second-account memo is silent" '[ -z "$OUT" ]'
ok "echo x >> $HZ"
OUT=$(doc Write "$HOME/.claude-hazarfan/settings.json")
assert "Write to a second-account file outside the memo dirs is denied" '[ -n "$OUT" ]'
OUT=$(doc Write "$REPO/.agents/research/t/notes.md")
assert "Write to a research note in the session repo is silent" '[ -z "$OUT" ]'
for f in "$REPO/.agents/research/t/sub/x.md" "$REPO/.agents/research/t/x.sh" "$OUTSIDE/.agents/research/t/x.md"; do
  OUT=$(doc Write "$f")
  assert "Write to $f is denied" '[ -n "$OUT" ]'
done
flush
rm "$HOME/.claude-hazarfan/projects" && mkdir -p "$HOME/.claude-hazarfan/projects/p/memory"
OUT=$(doc Write "$HZ")
assert "Write to an unlinked second-account memo is denied" '[ -n "$OUT" ]'
no "echo x >> $HZ"
flush
rm -rf "$HOME/.claude-hazarfan"

# size: 300 KB, judged before the hook could time out
big() { perl -e 'print $ARGV[0] x $ARGV[1]' -- "$1" "$2"; }
for c in "cat > /tmp/x <<'EOF'
$(big 'git commit it
' 22000)
EOF" "$(big 'rm /tmp/a/b; ' 23000)" "$(big 'echo hi; ' 33000)" "gh issue comment 1 -b '$(big 'a; b (c) ' 33000)'"; do
  jq -n --rawfile c <(printf %s "$c") '{session_id: "lead1", tool_name: "Bash", cwd: "/tmp", tool_input: {command: $c}}' >"$TMP_H/big.json"
  SECONDS=0
  bash "$HOOK" <"$TMP_H/big.json" >/dev/null
  assert "a 300 KB command is judged in time (${c:0:20})" '[ "$SECONDS" -le 2 ]'
done
C="$(big 'echo hi; ' 9000)git push -f"
OUT=$(raw "$C")
assert "deny: ${C:0:100}" '[ -n "$OUT" ]'
assert "deny names the coordination rights" 'grep -q "git add" <<<"$OUT" && grep -q "gh issue" <<<"$OUT"'
assert "deny names the ship rights" '(for s in "never makes work" "git commit" "git push without force" "gh pr create" "gh pr merge" "close" "docs/adr" "CHANGELOG.md" "one test case file" "shellcheck" "release script" "full suite" "deploy"; do grep -qF "$s" <<<"$OUT" || exit 1; done)'
assert "deny names the project checks" '(for s in "one test file" "php artisan test" "flutter test --no-pub" "eslint" "tsc --noEmit" "prettier --check" "pint --test" "lint or typecheck script" "gh release create" "git tag" "release-it" "end-to-end runs, builds, installs"; do grep -qF "$s" <<<"$OUT" || exit 1; done)'
assert "deny drops the artisan filter form" '! grep -qF -- "--filter" <<<"$OUT"'

echo "=== lead-guard: design + browser ==="
# section: lead-guard-mcp
PAPER_WRITES=$(grep -oE 'mcp__paper__[a-z_]+' "$HOOK" | sort -u | tr '\n' ' ')
assert "lead-guard lists the 16 Paper write tools" '[ "$(wc -w <<<"$PAPER_WRITES")" -eq 16 ]'
OUT=$(fire lead1 mcp__paper__create_artboard '{}')
assert "mcp__paper__create_artboard is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 mcp__paper__write_html '{}')
assert "paper deny names Paper and ai:designer" 'grep -q "Paper" <<<"$OUT" && grep -q "ai:designer" <<<"$OUT"'
for t in get_screenshot get_jsx; do
  OUT=$(fire lead1 "mcp__paper__$t" '{}')
  assert "paper $t is silent" '[ -z "$OUT" ]'
done
OUT=$(fire lead1 mcp__claude-in-chrome__computer '{"action":"screenshot"}')
assert "chrome computer screenshot is silent" '[ -z "$OUT" ]'
OUT=$(fire lead1 mcp__claude-in-chrome__computer '{"action":"screenshot_x"}')
assert "chrome computer screenshot_x is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 mcp__claude-in-chrome__browser_batch '{"action":"screenshot"}')
assert "chrome browser_batch is denied" '[ -n "$OUT" ]'
OUT=$(fire lead1 mcp__claude-in-chrome__navigate '{}')
assert "chrome navigate is denied" '[ -n "$OUT" ]'
assert "reason counts browser actions and package runners as work" 'grep -q "browser actions and package runners count as work" <<<"$OUT"'

echo "=== lead-guard: failure safety ==="
# section: lead-guard-safety
set +e
EMPTY_OUT=$(bash "$HOOK" </dev/null 2>&1)
EMPTY_RC=$?
JUNK_OUT=$(echo 'not json' | bash "$HOOK" 2>&1)
JUNK_RC=$?
set -e
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$EMPTY_OUT" ]'
assert "malformed payload exits 0 silent" '[ "$JUNK_RC" -eq 0 ] && [ -z "$JUNK_OUT" ]'
rm -rf "$TMP_H"

echo "=== lead-guard: plugin delivery ==="
# section: lead-guard-plugin
HOOKS_JSON="$AIKIT/workflow/hooks/hooks.json"
assert "hooks.json registers lead-guard on PreToolUse for every guarded tool" \
  'python3 -c "
import json, re, sys
d = json.load(open(\"$HOOKS_JSON\"))
b = [b for b in d[\"hooks\"][\"PreToolUse\"] if any(h[\"command\"] == \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/lead-guard.sh\" for h in b[\"hooks\"])]
assert len(b) == 1, b
for t in [\"Edit\", \"Write\", \"MultiEdit\", \"NotebookEdit\", \"Bash\", \"mcp__claude-in-chrome__computer\"] + sys.argv[1:]:
    assert re.fullmatch(b[0][\"matcher\"], t), t
for t in [\"mcp__pencil__execute\", \"mcp__paper__get_screenshot\"]:
    assert not re.fullmatch(b[0][\"matcher\"], t), t
" $PAPER_WRITES'

print_summary_and_exit
