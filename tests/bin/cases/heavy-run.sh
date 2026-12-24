#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

WRAP="$AIKIT/bin/ai-kit-heavy-run.sh"
HOOK="$AIKIT/bin/hooks/heavy-run-gate.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
mkdir -p "$HOME"
LOCK="$HOME/.config/ai-kit/heavy-run.lock"
# Other heavy runs on this machine must not decide these asserts.
export AI_KIT_HEAVY_PS_RE='aikit-fake-heavy'
# The lock tests run as on a machine without loadmaster.
export AI_KIT_HEAVY_LOADMASTER=''

echo "=== heavy-run: wrapper ==="
# section: heavy-run-wrapper
set +e
bash "$WRAP" bash -c 'echo ran >"$1"; [ -d "$2" ]' _ "$TMP/ran" "$LOCK"
RC=$?
set -e
assert "free lock: command runs while the lock is held" '[ "$RC" -eq 0 ] && [ -f "$TMP/ran" ]'
assert "free lock: lock dir gone afterwards" '[ ! -e "$LOCK" ]'
set +e
bash "$WRAP" bash -c 'exit 3'
RC=$?
set -e
assert "failing command: wrapper returns its exit code" '[ "$RC" -eq 3 ]'
assert "failing command: lock dir gone afterwards" '[ ! -e "$LOCK" ]'
# The kernel caps niceness (macOS 20, Linux 19), so compare against nice itself.
EXPECT_NICE=$(nice -n 10 sh -c 'ps -o nice= -p $$' | tr -d ' ')
RUN_NICE=$(bash "$WRAP" sh -c 'ps -o nice= -p $$' | tr -d ' ')
assert "lock path: the command runs at nice 10" '[ "$RUN_NICE" -eq "$EXPECT_NICE" ]'

mkdir -p "$LOCK"
printf '%s\n%s\n%s\n' "$$" otherrepo "pnpm test" >"$LOCK/holder"
rm -f "$TMP/ran"
set +e
START=$SECONDS
OUT=$(AI_KIT_HEAVY_WAIT=0 bash "$WRAP" touch "$TMP/ran" 2>&1)
RC=$?
set -e
assert "live holder, AI_KIT_HEAVY_WAIT=0: exit 75 at once" '[ "$RC" -eq 75 ] && [ $((SECONDS - START)) -lt 2 ]'
assert "live holder: message names repo, command and pid" \
  'grep -q otherrepo <<<"$OUT" && grep -q "pnpm test" <<<"$OUT" && grep -q "$$" <<<"$OUT"'
assert "live holder: command not run" '[ ! -e "$TMP/ran" ]'
assert "live holder: lock left in place" '[ -f "$LOCK/holder" ]'

set +e
START=$SECONDS
OUT=$(AI_KIT_HEAVY_WAIT=2 bash "$WRAP" touch "$TMP/ran" 2>&1)
RC=$?
set -e
assert "live holder past the wait limit: exit 75 after waiting" '[ "$RC" -eq 75 ] && [ $((SECONDS - START)) -ge 1 ]'
assert "live holder past the wait limit: waiting line and refusal name the holder" \
  'grep -q "waiting" <<<"$OUT" && grep -q "not started" <<<"$OUT" && grep -q otherrepo <<<"$OUT"'
assert "live holder past the wait limit: command not run" '[ ! -e "$TMP/ran" ]'

sleep 2 &
SHORT=$!
printf '%s\n%s\n%s\n' "$SHORT" otherrepo "pnpm test" >"$LOCK/holder"
set +e
OUT=$(AI_KIT_HEAVY_WAIT=10 bash "$WRAP" bash -c 'touch "$1"; exit 4' _ "$TMP/ran" 2>&1)
RC=$?
set -e
wait "$SHORT" || true
assert "holder exits within the limit: wrapper waits, runs, returns the command's exit" \
  '[ "$RC" -eq 4 ] && [ -f "$TMP/ran" ] && [ ! -e "$LOCK" ]'
assert "holder exits within the limit: one waiting line names the holder" \
  '[ "$(grep -c "waiting" <<<"$OUT")" -eq 1 ] && grep -q "pid $SHORT" <<<"$OUT"'
rm -f "$TMP/ran"
mkdir -p "$LOCK"
printf '%s\n%s\n%s\n' "$$" otherrepo "pnpm test" >"$LOCK/holder"

true &
DEAD=$!
wait "$DEAD"
printf '%s\n%s\n%s\n' "$DEAD" otherrepo "pnpm test" >"$LOCK/holder"
set +e
bash "$WRAP" touch "$TMP/ran"
RC=$?
set -e
assert "dead holder: lock taken and command run" '[ "$RC" -eq 0 ] && [ -f "$TMP/ran" ] && [ ! -e "$LOCK" ]'

mkdir -p "$LOCK"
rm -f "$TMP/ran"
set +e
AI_KIT_HEAVY_WAIT=0 bash "$WRAP" touch "$TMP/ran" 2>/dev/null
RC=$?
set -e
assert "fresh lock dir without holder file counts as held" '[ "$RC" -eq 75 ] && [ ! -e "$TMP/ran" ] && [ -d "$LOCK" ]'
touch -t 202601010000 "$LOCK"
bash "$WRAP" touch "$TMP/ran"
assert "lock dir without holder older than a minute counts as free" '[ -f "$TMP/ran" ] && [ ! -e "$LOCK" ]'
assert "stale takeover leaves no .stale dir behind" '[ -z "$(ls -d "$LOCK".stale.* 2>/dev/null)" ]'

mkdir -p "$LOCK"
echo "$$" >"$LOCK/holder"
set +e
OUT=$(AI_KIT_HEAVY_WAIT=0 bash "$WRAP" true 2>&1)
set -e
assert "holder with only a pid still names it" 'grep -q "pid $$" <<<"$OUT"'
rm -rf "$LOCK"

rm -f "$TMP/ran"
(exec -a "vendor/bin/pest --parallel" sleep 30) &
FAKE=$!
set +e
OUT=$(AI_KIT_HEAVY_PS_RE='' AI_KIT_HEAVY_WAIT=0 bash "$WRAP" touch "$TMP/ran" 2>&1)
RC=$?
set -e
kill "$FAKE" 2>/dev/null; wait "$FAKE" 2>/dev/null || true
assert "heavy run outside the lock (default pattern): exit 75, names the process" \
  '[ "$RC" -eq 75 ] && grep -q "pest --parallel" <<<"$OUT" && grep -q "pid $FAKE" <<<"$OUT"'
assert "heavy run outside the lock: command not run, no lock left" '[ ! -e "$TMP/ran" ] && [ ! -e "$LOCK" ]'

for argv in "node $TMP/node_modules/.bin/playwright test" "php vendor/bin/paratest" "node $TMP/node_modules/.bin/vite build" \
  "pnpm install --frozen-lockfile" "/bin/sh ./gradlew assembleDebug"; do
  (exec -a "$argv" sleep 30) &
  FAKE=$!
  set +e
  OUT=$(AI_KIT_HEAVY_PS_RE='' AI_KIT_HEAVY_WAIT=0 bash "$WRAP" true 2>&1)
  RC=$?
  set -e
  kill "$FAKE" 2>/dev/null; wait "$FAKE" 2>/dev/null || true
  assert "runner in command position counts as a heavy run: $argv" '[ "$RC" -eq 75 ] && grep -q "pid $FAKE" <<<"$OUT"'
done
# Another real heavy run on this machine may still refuse; these only assert the fake is not named.
for argv in "npm exec @playwright/mcp@latest" "node $TMP/node_modules/.bin/mcp-server-playwright" \
  "java -Xmx512m -cp $TMP/gradle-daemon-main-8.9.jar org.gradle.launcher.daemon.bootstrap.GradleDaemon 8.9" \
  "tail -f $TMP/storage/logs/pest-run.log" "node $TMP/node_modules/.bin/playwright show-report" "vite --port 3000" \
  "pnpm test" "vitest" "node $TMP/node_modules/.bin/jest --watch"; do
  (exec -a "$argv" sleep 30) &
  FAKE=$!
  set +e
  OUT=$(AI_KIT_HEAVY_PS_RE='' AI_KIT_HEAVY_WAIT=0 bash "$WRAP" true 2>&1)
  set -e
  kill "$FAKE" 2>/dev/null; wait "$FAKE" 2>/dev/null || true
  assert "not counted as a heavy run process: $argv" '! grep -q "pid $FAKE" <<<"$OUT"'
done
rm -rf "$LOCK"

mkdir -p "$LOCK"
touch -t 202601010000 "$LOCK"
(exec -a "aikit-fake-heavy" sleep 30) &
FAKE=$!
set +e
OUT=$(AI_KIT_HEAVY_WAIT=0 bash "$WRAP" touch "$TMP/ran" 2>&1)
RC=$?
set -e
kill "$FAKE" 2>/dev/null; wait "$FAKE" 2>/dev/null || true
assert "stale lock takeover still checks for a heavy run outside the lock" \
  '[ "$RC" -eq 75 ] && [ ! -e "$TMP/ran" ] && grep -q "pid $FAKE" <<<"$OUT" && [ ! -e "$LOCK" ]'
rm -rf "$LOCK"

(exec -a "aikit-fake-heavy" sleep 2) &
FAKE=$!
set +e
OUT=$(AI_KIT_HEAVY_WAIT=10 bash "$WRAP" touch "$TMP/ran" 2>&1)
RC=$?
set -e
wait "$FAKE" 2>/dev/null || true
assert "heavy run outside the lock ends within the limit: one waiting line, then the command runs" \
  '[ "$RC" -eq 0 ] && [ -f "$TMP/ran" ] && [ "$(grep -c "waiting" <<<"$OUT")" -eq 1 ] && grep -q "pid $FAKE" <<<"$OUT"'
rm -f "$TMP/ran"

set +e
bash -c 'AI_KIT_HEAVY_WAIT=0 bash "$1" bash -c "touch \"\$1\"; : aikit-fake-heavy" _ "$2"; : aikit-fake-heavy' _ "$WRAP" "$TMP/ran"
RC=$?
set -e
assert "own process tree (caller and command) is not a foreign heavy run" '[ "$RC" -eq 0 ] && [ -f "$TMP/ran" ]'
rm -f "$TMP/ran"

echo "=== heavy-run: loadmaster ==="
# section: heavy-run-loadmaster
STUB="$TMP/loadmaster"
cat >"$STUB" <<'STUBEOF'
#!/usr/bin/env bash
{ pwd -P; echo "$LOADMASTER_MAX_WAIT"; printf '%s\n' "$@"; } >"$STUB_OUT"
exit 7
STUBEOF
chmod +x "$STUB"
export STUB_OUT="$TMP/stub.out"
mkdir -p "$TMP/caller"
set +e
(cd "$TMP/caller" && AI_KIT_HEAVY_LOADMASTER="$STUB" bash "$WRAP" pnpm vitest run --maxWorkers=3)
RC=$?
set -e
assert "loadmaster on PATH: the wrapper returns loadmaster's exit code" '[ "$RC" -eq 7 ]'
assert "loadmaster: started from the kit's task directory, no lock taken" \
  '[ "$(sed -n 1p "$STUB_OUT")" = "$(cd "$AIKIT/bin/lib/heavy-run" && pwd -P)" ] && [ ! -e "$LOCK" ]'
assert "loadmaster: runs the task for the command, with the caller's directory and the command under nice 10 after --" \
  '[ "$(sed -n "3,\$p" "$STUB_OUT" | tr "\n" " ")" = "run js -- $(cd "$TMP/caller" && pwd) nice -n 10 pnpm vitest run --maxWorkers=3 " ]'
assert "loadmaster: waits 540 s in line by default" '[ "$(sed -n 2p "$STUB_OUT")" = 540 ]'
(cd "$TMP/caller" && AI_KIT_HEAVY_WAIT=30 AI_KIT_HEAVY_LOADMASTER="$STUB" bash "$WRAP" true) || true
assert "loadmaster: AI_KIT_HEAVY_WAIT sets the wait in line" '[ "$(sed -n 2p "$STUB_OUT")" = 30 ]'

# shellcheck source=../../../bin/lib/heavy-run-match.sh
. "$AIKIT/bin/lib/heavy-run-match.sh"
PHP='/x/Library/Application Support/Herd/bin/php84'
for pair in "pnpm vitest run|js" "node_modules/.bin/jest|js" "npx playwright test|e2e" "vendor/bin/pest --parallel|suite" \
  "pnpm test|suite" "pnpm build|light" "pnpm run ci|suite" "pnpm install --frozen-lockfile|install" \
  "pnpm --filter web install|install" "npm ci|install" \
  "xcodebuild -scheme App|device" "./gradlew assembleDebug|device" "maestro test flows|device" \
  "./vendor/bin/pest|php" "$PHP -d memory_limit=2G vendor/bin/pest --filter X|php" "php84 artisan test --compact|php" \
  "env XDEBUG_MODE=off php -d memory_limit=1G vendor/bin/phpunit --filter A|B|php" \
  "$PHP artisan test --parallel --processes=4|suite" "vendor/bin/pest -p|suite" "vendor/bin/pest --processes=4|suite" \
  "vendor/bin/paratest|suite" "vendor/bin/pest --mutate|suite" "vendor/bin/infection|suite" "php artisan dusk|suite" \
  "pytest -q -p no:cacheprovider|pytest" "/x/.venv/bin/python -m pytest -q|pytest" "uv run python3.12 -m pytest|pytest" \
  "uv run --frozen pytest|pytest" "pytest -n auto|suite" "python -m pytest -n4|suite" "pytest --numprocesses=4|suite" \
  "env PYTEST_ADDOPTS=-n4 pytest|suite" \
  "npx astro build --outDir dist|light" "./node_modules/.bin/next build|light" "pnpm exec vite build|light" \
  "node node_modules/vite/bin/vite.js build|light" "npm run build -w apps/web|light" "pnpm --filter web build:spa|light" \
  "npm --prefix /x/app run build|light" "pnpm -r build|suite" "pnpm --filter ./apps/* build|suite" \
  "npm run build --workspaces|suite" "pnpm -r test build|suite" "npm run build:docker|suite" "npm run build:ios|suite" "pnpm build:native|suite" \
  "npm run build:web|light" "pnpm --filter web --filter docs build|suite" "pnpm -F web -F docs build|suite" \
  "pytest --workers 4|suite" "pytest --tests-per-worker=2|suite" "pytest --parallel|suite" \
  "node scripts/run-tests.mjs|suite" "node e2e/run.mjs|suite" "node scripts/pest.mjs|suite" "node shoot.mjs dist-test|light" \
  "npm run build-only|suite" "npx turbo build|suite" \
  "node .tmp/shots.mjs dist out|light" "/x/Application Support/node shots.mjs|light" "node --test src/a.test.mjs|suite" \
  "node node_modules/.bin/vitest run|js" "node node_modules/.bin/playwright test|e2e" "node node_modules/.bin/tsc|suite" \
  "node /x/corepack/pnpm.cjs test|suite" "node .yarn/releases/yarn-4.1.0.cjs test|suite" \
  "node node_modules/vitest/vitest.mjs run|suite" "node stryker.js run|suite" "node with-env.mjs vendor/bin/pest --parallel|suite" \
  "composer test|suite" "composer test:parallel|suite" "make test|suite" \
  "docker compose exec app php artisan test|suite" "./vendor/bin/sail artisan test|suite" "ssh host vendor/bin/pest|suite" \
  "node run.mjs docker compose exec app php artisan test|suite" \
  "bash -c cd app && npm run build|suite" "bash -c vendor/bin/pest|suite" "npm run build && npm test|suite" \
  "php artisan test; npm test|suite" "node a.mjs | tail -3|suite" "bash /x/run.sh php artisan test|suite" \
  "/x/run.sh vendor/bin/pest|suite"; do
  assert "'${pair%|*}' runs as task ${pair##*|}" '[ "$(heavy_task "${pair%|*}")" = "${pair##*|}" ]'
  assert "task ${pair##*|} is defined" 'grep -qx "\[tasks\.${pair##*|}\]" "$AIKIT/bin/lib/heavy-run/.loadmaster.toml"'
done
mkdir -p "$TMP/call er"
for task in install js e2e php pytest light suite device; do
  HOP=$(python3 -c 'import sys, tomllib, subprocess
cmd = tomllib.load(open(sys.argv[1], "rb"))["tasks"][sys.argv[2]]["cmd"]
sys.exit(subprocess.call(cmd + sys.argv[3:]))' "$AIKIT/bin/lib/heavy-run/.loadmaster.toml" "$task" "$TMP/call er" sh -c 'pwd -P; echo "$1"' _ "a b")
  assert "task $task runs the command in the caller's directory with its arguments intact" \
    '[ "$HOP" = "$(cd "$TMP/call er" && pwd -P)"$'"'"'\n'"'"'"a b" ]'
done
for task in install js; do
  assert "task $task weighs 4 cores" \
    '[ "$(python3 -c "import sys, tomllib; print(tomllib.load(open(sys.argv[1], \"rb\"))[\"tasks\"][sys.argv[2]][\"weight\"])" "$AIKIT/bin/lib/heavy-run/.loadmaster.toml" "$task")" = 4 ]'
done
assert "task e2e weighs 3 cores" \
  '[ "$(python3 -c "import sys, tomllib; print(tomllib.load(open(sys.argv[1], \"rb\"))[\"tasks\"][\"e2e\"][\"weight\"])" "$AIKIT/bin/lib/heavy-run/.loadmaster.toml")" = 3 ]'
assert "php and pytest weigh 1 core, light weighs 2, and only php and e2e hold the one test database" \
  'python3 -c "
import sys, tomllib
d = tomllib.load(open(sys.argv[1], \"rb\"))
t = d[\"tasks\"]
assert [t[n][\"weight\"] for n in (\"php\", \"pytest\", \"light\")] == [1, 1, 2]
assert d[\"resources\"] == {\"test-db\": {\"capacity\": 1}}
assert {n: v[\"uses\"] for n, v in t.items() if \"uses\" in v} == {n: {\"test-db\": 1} for n in (\"php\", \"e2e\")}
" "$AIKIT/bin/lib/heavy-run/.loadmaster.toml"'
if command -v loadmaster >/dev/null 2>&1; then
  assert "the installed loadmaster accepts the task file" \
    '(cd "$AIKIT/bin/lib/heavy-run" && LOADMASTER_STATE_DIR="$TMP/lm-state" loadmaster check >/dev/null 2>&1)'
fi

echo "=== heavy-run: gate hook ==="
# section: heavy-run-gate
fire() {
  jq -n --arg c "$1" '{tool_name: "Bash", tool_input: {command: $c}, cwd: "/tmp"}' |
    bash "$HOOK" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true
}
for c in "pnpm test" "cd app && composer test" "vendor/bin/pest" "npm run test" "php artisan test" \
  "npx vitest run" "(cd app; yarn test)" "FOO=1 ./vendor/bin/phpunit" "git status; ./gradlew build"; do
  OUT=$(fire "$c")
  assert "deny with the wrapper path: $c" 'grep -qF "$WRAP" <<<"$OUT"'
done
for c in "pnpm --filter web test" "pnpm -C app test" "npm --prefix app test" "timeout 600 pnpm test" \
  "timeout 10m vendor/bin/pest" "cd x && $WRAP pnpm test; pnpm test"; do
  OUT=$(fire "$c")
  assert "deny with the wrapper path: $c" 'grep -qF "$WRAP" <<<"$OUT"'
done
for c in "vite build" "npx vite build" "pnpm exec next build" "./node_modules/.bin/astro build" "pnpm vite build" \
  "pnpm build" "yarn build" "npm run build" "bun run build" "pnpm -C app build" \
  "pnpm install --frozen-lockfile" "pnpm i" "npm ci" "npm install" "npm i" "yarn install" "bun install" \
  "npm --prefix app ci" "cd app && pnpm install" "pnpm build --filter web" "npm run build -- -t x"; do
  OUT=$(fire "$c")
  assert "deny build or install with the wrapper path: $c" 'grep -qF "$WRAP" <<<"$OUT"'
done
OUT=$(fire "cd app && composer test")
assert "deny echoes the full command with only the heavy segment wrapped" \
  'grep -qF "Rerun as: cd app && $WRAP composer test" <<<"$OUT"'
for pair in "if true; then pnpm test; fi|if true; then $WRAP pnpm test; fi" \
  "for x in a; do pnpm test; done|for x in a; do $WRAP pnpm test; done" \
  "{ pnpm test; }|{ $WRAP pnpm test; }" "! pnpm test|! $WRAP pnpm test" \
  "timeout 600 pnpm test|$WRAP timeout 600 pnpm test"; do
  OUT=$(fire "${pair%%|*}")
  assert "deny wraps right before the command: ${pair%%|*}" 'grep -qF "Rerun as: ${pair#*|}" <<<"$OUT"'
done
OUT=$(fire "FOO=1 pnpm test 2>&1 | tail -3")
assert "deny keeps env assignments in front of the wrapper" \
  'grep -qF "Rerun as: FOO=1 $WRAP pnpm test 2>&1 | tail -3" <<<"$OUT"'
ESCAPED_QUOTE_LOAD_CHECK=$(cat <<'EOF'
grep -rE "operations\[ *[\"'\`][A-Za-z.]+_[0-9]+" src | grep -v types/api.d.ts; echo "criterion1 exit=$?"; ps -Ao args | grep -E 'pes[t]|paratest|phpunit|playwright|patrol|maestro|xcodebuild|gradle' | grep -v grep; echo "load-check done"
EOF
)
OUT=$(fire 'echo "a\"b'"'"'c"; pnpm test')
assert "deny after an escaped quote inside double quotes" \
  'grep -qF "Rerun as: echo \"a\\\"b'"'"'c\"; $WRAP pnpm test" <<<"$OUT"'
for c in "$WRAP pnpm test" "cd app && $WRAP composer test" "$WRAP vendor/bin/pest" \
  "vendor/bin/pest --filter Foo" "vendor/bin/pest --filter=Foo" "pnpm vitest run src/a.test.ts" \
  "pnpm test -t name" "vendor/bin/pest tests/Feature/FooTest.php" "npx playwright test e2e/login.spec.ts" \
  "pnpm --filter web test --filter Foo" "npx playwright install" "npx playwright install --with-deps chromium" \
  "npx playwright show-report" "npx playwright codegen" "vitest --version" "xcodebuild -version" \
  "xcodebuild -workspace App.xcworkspace -list" "xcodebuild -list" "git status" "ls" "git commit -m 'run pnpm test; then jest'" "grep -r vitest package.json" "pnpm test:unit" \
  'git commit -m "run pnpm test"' "$ESCAPED_QUOTE_LOAD_CHECK" \
  "vite" "pnpm vite" "npx vite --port 3000" "next dev" "npx next dev" "astro dev" "tsc --noEmit" \
  "pnpm exec tsc --noEmit" "eslint ." "npx eslint ." "pnpm add zod" "pnpm build:css" "$WRAP pnpm install" \
  "composer build" "php artisan build"; do
  OUT=$(fire "$c")
  assert "allow: $c" '[ -z "$OUT" ]'
done
for c in $'git commit -F - <<\'EOF\'\nfix: run npm install\n\npnpm test\nEOF' $'cat <<\'EOF\'\npnpm build\nEOF' \
  $'cat <<-EOF\n\tpnpm test\n\tEOF' $'cat <<"END" >x\nnpm ci\nEND\necho ok' \
  $'echo $((1<<x)); cat <<EOF\npnpm test\nEOF'; do
  OUT=$(fire "$c")
  assert "allow heredoc body: ${c%%$'\n'*}" '[ -z "$OUT" ]'
done
for c in $'cat <<EOF\nnpm ci\nEOF\npnpm install' $'pnpm test <<EOF\nx\nEOF' $'cat <<-EOF\n\tx\n\tEOF\nnpm ci' \
  $'cat <<EOF\nit\'s\nEOF\npnpm test; echo \'x\'' $'cat <<EOF\na"b\nEOF\npnpm test "x"' \
  $'echo "a <<b"\npnpm test' $'git commit -m "use x<<y"\npnpm test' $'echo $((1<<2))\npnpm test' \
  $'echo $((1<<x))\npnpm test' $'x=$(( a << b ))\nnpm ci' \
  $'# Don\'t build yet\ncd \'my app\' && pnpm install' '[[ $x == #* ]]; pnpm test' 'n=$(( $(pnpm test 2>&1 | grep -c FAIL) + 0 ))'; do
  OUT=$(fire "$c")
  assert "deny outside heredoc body: ${c//$'\n'/ / }" 'grep -qF "$WRAP" <<<"$OUT"'
done
for c in 'bash -c "pnpm test"' "sh -c 'pnpm test'" "bash -lc 'cd app && pnpm test' _" "xargs pnpm test" \
  "ls | xargs pnpm test" "nohup pnpm test &" "echo \$'a\\'b'; pnpm test; echo 'x'" $'pnpm \\\ntest' \
  "echo it\\'s; pnpm test; echo 'x'"; do
  OUT=$(fire "$c")
  assert "deny launcher, ANSI-C quote or continuation: ${c//$'\n'/ / }" 'grep -qF "$WRAP" <<<"$OUT"'
done
for c in "echo a\\; pnpm test" 'bash -c "echo pnpm test"' "git commit -m \"bash -c 'pnpm test'\"" \
  "echo \$'pnpm test'" $'echo a \\\n  b'; do
  OUT=$(fire "$c")
  assert "allow: ${c//$'\n'/ / }" '[ -z "$OUT" ]'
done
set +e
EMPTY_OUT=$(bash "$HOOK" </dev/null 2>&1)
EMPTY_RC=$?
set -e
assert "empty payload exits 0 silent" '[ "$EMPTY_RC" -eq 0 ] && [ -z "$EMPTY_OUT" ]'
PLUGIN_OUT=$(jq -n '{tool_input: {command: "pnpm test"}}' | bash "$AIKIT/workflow/bin/hooks/heavy-run-gate.sh" |
  jq -r '.hookSpecificOutput.permissionDecisionReason // empty')
assert "plugin path resolves the wrapper in bin/" \
  'grep -qF "$AIKIT/workflow/bin/ai-kit-heavy-run.sh pnpm test" <<<"$PLUGIN_OUT"'

echo "=== heavy-run: disk search ==="
# section: heavy-run-disk-search
for c in 'find /' 'find / -name a.php' 'find ~ -name a' 'find ~/ -name a' 'find $HOME -name a' 'find "$HOME" -name a' \
  'find ${HOME}/ -name a' 'find "${HOME}" -name a' 'find /Users -name a' 'find /Users/ -name a' 'find /Users/name -name a' \
  'find /Users/name/ -name a' 'find /home -name a' 'find /home/name -name a' 'find . / -name a' 'find ~/x ~ -name a' \
  'find -L / -name a' 'find -H -x / -name a' 'find -P -E / -name a' 'find -LE / -name a' 'find -- / -name a' \
  'find / -maxdepth 4 -name a' 'find / -maxdepth 12 -name a' 'find / -name a # -maxdepth 2' \
  'find / -path /proc -prune -o -type f -name "a.php" -print' '/usr/bin/find / -name a' 'cd x && find / -name a' \
  'ls x 2>&1 | head; f=$(find / -name a.php -path "*b*" 2>/dev/null | head -1); echo $f' \
  'cat ~/.a/b.md 2>/dev/null || find / -name b.md 2>/dev/null | head -1 | xargs cat' \
  "sh -c 'find / -name a'" 'bash -lc "cd x; find ~ -name a"' 'sudo find / -name a' 'nice -n 10 find / -name a' \
  'timeout 60 find / -name a' 'timeout -k 5 60 find / -name a' 'env A=1 find / -name a' 'sudo -u x find / -name a' \
  $'ls # note\nfind / -name a' $'ls # a; b\nfind / -name a'; do
  OUT=$(fire "$c")
  assert "deny disk search: ${c//$'\n'/ / }" '[[ $OUT == "disk-search: "* ]]'
done
assert "disk search denial names the reason and the cheaper searches" \
  'grep -q "several cores.*disk images.*queue" <<<"$OUT" && grep -q "project.*mdfind -name.*-maxdepth 3" <<<"$OUT"'
for c in 'find . -name a' 'find -name a' 'find ~/.claude/rules/ai-kit/ -name "*.md"' 'find ~/Sites/x -name a' 'find $HOME/x -name a' \
  'find /opt -name a' 'find /Users/name/x -name a' 'find / -maxdepth 3 -name a' 'find ~ -maxdepth 1' \
  'find . -path / -prune -o -print' 'find . -newer /' 'find . -name a # not /' \
  'pkill -f "find / -name a.py"' "echo 'find / -name a'" 'git commit -m "x; find / -name a"' 'grep -rn "find /" .' \
  "grep 'f=\"\$(find / -name a)\"' x" 'echo "x \$(find / -name a)"' '# find / -name a' 'command -v find /' \
  $'cat <<\'EOF\' >x\nfind / -name a\nEOF' $'git commit -m "$(cat <<\'EOF\'\nfix: x\n\nfind / -name a\nEOF\n)"' \
  $'cat <<\'EOF\' > s.sh\nf="$(find / -name a)"\nEOF' \
  $'gh issue create --body "$(cat <<\'EOF\'\nx\n\nf="$(find / -name a)"\nEOF\n)"' 'echo "$(date); find / is slow"' \
  'ssh h "x=$(whoami); find / -name a"' 'ssh h "cd $(pwd) && find / -name a"' 'docker exec c sh -c "echo $(id -u); find / -name a"' \
  $'ssh host <<\'EOF\'\nfind / -name a\nEOF' "ssh host 'find / -name a'" 'ssh host find / -name a' \
  "ssh host 'f=\"\$(find / -name a)\"'" 'docker exec x find / -name a' "docker exec x sh -c 'find / -name a'" \
  'docker run --rm x find / -name a'; do
  OUT=$(fire "$c")
  assert "allow search: ${c//$'\n'/ / }" '[ -z "$OUT" ]'
done

echo "=== heavy-run: plugin delivery ==="
# section: heavy-run-plugin
assert "hooks.json registers heavy-run-gate once, on PreToolUse matcher Bash" \
  'python3 -c "
import json
d = json.load(open(\"$AIKIT/workflow/hooks/hooks.json\"))
hits = [(ev, b[\"matcher\"]) for ev, bs in d[\"hooks\"].items() for b in bs for h in b[\"hooks\"]
        if h[\"command\"] == \"\${CLAUDE_PLUGIN_ROOT}/bin/hooks/heavy-run-gate.sh\"]
assert hits == [(\"PreToolUse\", \"Bash\")], hits
"'
assert "no agent or skill still carries the ps heavy-run check" \
  '! grep -rlE "ps -Ao args \| grep" "$AIKIT/workflow/agents" "$AIKIT/workflow/skills"'

print_summary_and_exit
