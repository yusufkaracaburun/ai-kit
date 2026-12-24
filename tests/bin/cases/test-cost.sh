#!/usr/bin/env bash
# ai-kit-test-cost.sh: what a project's test runs cost over the last 7 days,
# read from loadmaster's history.
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

COST="$AIKIT/bin/ai-kit-test-cost.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
unset LOADMASTER_STATE_DIR XDG_STATE_HOME
HISTORY="$HOME/.local/state/loadmaster/history.jsonl"
mkdir -p "${HISTORY%/*}"
APP="$TMP/app"
NOW="$(date +%s)"
HOUR=3600000

reset() { : >"$HISTORY"; }
# entry <age in days> <cpu_ms> <exit code> <cwd> <cmd...>
entry() {
  local age="$1" cpu="$2" code="$3" cwd="$4"
  shift 4
  jq -nc --arg task "${TASK:-suite}" --argjson at "$(((NOW - age * 86400) * 1000))" --argjson cpu "$cpu" --argjson code "$code" \
    '{task: $task, dir: "/kit/bin/lib/heavy-run", checkout: "/kit", queued_at: $at,
      cpu_ms: $cpu, exit_code: $code, outcome: "exited", args: $ARGS.positional}' \
    --args -- "$cwd" nice -n 10 "$@" >>"$HISTORY"
}

git init -q -b main "$APP"
git -C "$APP" -c user.email=t@t.t -c user.name=t commit -q --allow-empty -m init
git -C "$APP" worktree add -q "$APP/.agents/worktrees/live" -b live
mkdir -p "$APP/api" "$TMP/app-mobile"

echo "=== scope-and-window ==="
entry 1 "$HOUR" 0 "$APP" vendor/bin/pest
entry 1 "$HOUR" 1 "$APP/api" vendor/bin/pest --filter=X
entry 6 "$HOUR" 0 "$APP/.agents/worktrees/live" pnpm exec vitest run
entry 1 "$HOUR" 0 "$APP/.agents/worktrees/gone" ./vendor/bin/pest
entry 1 "$HOUR" 0 "$TMP/app-mobile" vendor/bin/pest
entry 8 "$HOUR" 0 "$APP" vendor/bin/pest
WANT="Test cost, last 7 days: 4 runs, 4.0 CPU hours. Costliest: pest (3 runs, 3.0 CPU hours)"
OUT="$(bash "$COST" "$APP")"
assert "counts checkout, subdirectory, live and deleted worktree, failed run" '[ "$OUT" = "$WANT" ]'
OUT="$(bash "$COST" "$APP/.agents/worktrees/live")"
assert "from a linked worktree: resolves to the main checkout" '[ "$OUT" = "$WANT" ]'
OUT="$(cd "$APP/api" && bash "$COST")"
assert "no path: uses the current directory's checkout" '[ "$OUT" = "$WANT" ]'
OUT="$(bash "$COST" "$TMP/app-mobile")"
assert "a folder without git counts its own runs only" \
  '[ "$OUT" = "Test cost, last 7 days: 1 run, 1.0 CPU hours. Costliest: pest (1 run, 1.0 CPU hours)" ]'

reset
TASK=php entry 1 "$HOUR" 0 "$APP" vendor/bin/pest
TASK=pytest entry 1 "$HOUR" 0 "$APP" pytest -q
OUT="$(bash "$COST" "$APP")"
assert "a test counts whatever loadmaster task it ran as" 'grep -q ": 2 runs, 2.0 CPU hours" <<<"$OUT"'

echo "=== command-names ==="
# names <want> <cmd...>: the line names the command <want>, or stays empty.
names() {
  local want="$1"
  shift
  reset
  entry 1 "$HOUR" 0 "$APP" "$@"
  OUT="$(bash "$COST" "$APP")"
  if [ -n "$want" ]; then
    WANT="Test cost, last 7 days: 1 run, 1.0 CPU hours. Costliest: $want (1 run, 1.0 CPU hours)"
  else
    WANT=""
  fi
  assert "${want:-not a test}: $*" '[ "$OUT" = "$WANT" ]'
}
names "vitest" node node_modules/vitest/vitest.mjs run
names "jest" timeout 300 pnpm -C admin exec jest src/a.test.ts
names "pytest" python -m pytest -q
names "node --test" node --test scripts/a.test.mjs
names "playwright test" npx playwright test --workers=1
names "pnpm test" pnpm -w test
names "npm test" npm -w apps/web test
names "npm test:dist" npm --prefix web run test:dist
names "composer test" "/x/App Support/bin/php" "/x/App Support/bin/composer" test
names "artisan test" php artisan test --compact
names "flutter test" flutter test --no-pub
names "make test" make -C api -d test
names "" patrol build
names "npm test" npm --workspace apps/web test
names "npm test" bash -c '(cd api && npm test)'
names "gradle test" ./gradlew :app:connectedAndroidTest
names "gradle test" gradle testDebugUnitTest --stacktrace
names "" ./gradlew build -x test
names "" ./gradlew assembleAndroidTest
names "npm test" bash -c 'cd /x/pest && npm test 2>&1 | tail -5'
names "npm test:unit" bash -c 'cd "$1" && shift && exec "$@"' x npm run test:unit
names "" pip install -q pytest
names "" node shots.mjs dist-test
names "" pnpm run latest

SECRET=hunter2
names "" npm run "test:$SECRET \$(x)"
names "" env API_TOKEN=/x/pest printenv
names "npm test" npm --otp "test:$SECRET" publish

reset
entry 1 1000 0 "$APP" npm test
entry 1 1000 0 "$APP" npm test -- a
entry 1 "$HOUR" 0 "$APP" vendor/bin/pest
OUT="$(bash "$COST" "$APP")"
assert "costliest goes by CPU time, not by run count" 'echo "$OUT" | grep -q "Costliest: pest (1 run"'

echo "=== history-quirks ==="
reset
{
  echo 'not json'
  echo '[]'
  awk 'BEGIN { while (i++ < 200000) printf "["; print "" }'
  echo '{"args": []}'
  jq -nc --arg cwd "$APP" --argjson at "$((NOW * 1000))" \
    '{dir: "/kit/bin/lib/heavy-run", queued_at: $at, args: [$cwd, "npm", "test"], outcome: "gave_up"}'
  jq -nc --arg cwd "$APP" --argjson at "$((NOW * 1000))" \
    '{dir: $cwd, queued_at: $at, cpu_ms: 3600000, args: ["npm", "test"]}'
  jq -nc --arg cwd "$APP" --argjson at "$((NOW * 1000))" \
    '{dir: "/kit/bin/lib/heavy-run", queued_at: $at, cpu_ms: 3600000, args: [$cwd, "npm", "test"]}'
  printf '{"args": ["cut off'
} >>"$HISTORY"
OUT="$(bash "$COST" "$APP" 2>&1)"
assert "bad lines, a run that never started and a run outside the wrapper are skipped" \
  '[ "$OUT" = "Test cost, last 7 days: 1 run, 1.0 CPU hours. Costliest: npm test (1 run, 1.0 CPU hours)" ]'

mkdir -p "$TMP/state" "$TMP/xdg/loadmaster"
cp "$HISTORY" "$TMP/state/history.jsonl"
cp "$HISTORY" "$TMP/xdg/loadmaster/history.jsonl"
rm "$HISTORY"
RC=0; NONE="$(bash "$COST" "$APP" 2>&1)" || RC=$?
assert "no history file: silent, exit 0" '[ "$RC" -eq 0 ] && [ -z "$NONE" ]'
STATE="$(LOADMASTER_STATE_DIR="$TMP/state" bash "$COST" "$APP")"
assert "LOADMASTER_STATE_DIR is honoured" '[ "$STATE" = "$OUT" ]'
XDG="$(XDG_STATE_HOME="$TMP/xdg" bash "$COST" "$APP")"
assert "XDG_STATE_HOME is honoured" '[ "$XDG" = "$OUT" ]'
mkdir -p "$TMP/no-python"
ln -s "$(command -v git)" "$TMP/no-python/git"
RC=0; NONE="$(PATH="$TMP/no-python" LOADMASTER_STATE_DIR="$TMP/state" "$BASH" "$COST" "$APP" 2>&1)" || RC=$?
assert "no python3: silent, exit 0" '[ "$RC" -eq 0 ] && [ -z "$NONE" ]'

echo "=== performance ==="
reset
entry 1 "$HOUR" 0 "$APP" pnpm exec vitest run src/a.test.ts src/b.test.ts
awk '{ for (i = 0; i < 10000; i++) print }' "$HISTORY" >"$TMP/big" && mv "$TMP/big" "$HISTORY"
TIMEFORMAT=%3R
ELAPSED_S="$( { time bash "$COST" "$APP" >"$TMP/out"; } 2>&1 )"
ELAPSED_MS=$(( 10#${ELAPSED_S/./} ))
OUT="$(cat "$TMP/out")"
echo "  10,000 lines: ${ELAPSED_MS}ms"
assert "10,000 lines are read in under a second" \
  '[ "$ELAPSED_MS" -lt 1000 ] && echo "$OUT" | grep -q "10000 runs"'

print_summary_and_exit
