#!/usr/bin/env bash
# shellcheck disable=SC2016
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

echo "=== setup-gh-workflow-quality-gate ==="
# Section: setup-gh-workflow-quality-gate
# A Laravel repo gets quality-gate.yml (Pest arch + Larastan) with one baseline
# per tool, and the gate becomes a required status check.

SCRIPT="$AIKIT/bin/setup-gh-workflow.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/stub-bin"
# Records the branch-protection payload the script PUTs.
cat > "$T/stub-bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *"--jq .default_branch"*) echo "master" ;;
  *"api -X PUT"*"protection"*) cat > "$PAYLOAD_FILE" ;;
esac
exit 0
STUB
chmod +x "$T/stub-bin/gh"

make_repo() {
  mkdir -p "$1"
  git -C "$1" init -q
  git -C "$1" remote add origin git@github.com:fake/proj.git
  printf '%s\n' "$2" > "$1/composer.json"
}
install() {
  PAYLOAD_FILE="$2" PATH="$T/stub-bin:$PATH" bash "$SCRIPT" "$1" --no-labels --no-project --quiet
}

LARAVEL="$T/laravel"
make_repo "$LARAVEL" '{"require":{"php":"^8.3","laravel/framework":"^12.0"}}'
install "$LARAVEL" "$T/laravel-payload.json"

# --- 1. Laravel template and baselines placed ----------------------------
assert "quality-gate.yml placed" '[ -f "$LARAVEL/.github/workflows/quality-gate.yml" ]'
assert "workflow runs Pest arch and Larastan" \
  'grep -q "arch-baseline-check.sh" "$LARAVEL/.github/workflows/quality-gate.yml" && grep -q "phpstan analyse" "$LARAVEL/.github/workflows/quality-gate.yml"'
assert "arch test uses the laravel and security presets" \
  'grep -q "preset()->laravel()" "$LARAVEL/tests/Arch/PresetsTest.php" && grep -q "preset()->security()" "$LARAVEL/tests/Arch/PresetsTest.php"'
assert "Pest arch baseline placed" '[ -f "$LARAVEL/.github/quality-gate/pest-arch-baseline.txt" ]'
assert "Larastan baseline placed" '[ -f "$LARAVEL/phpstan-baseline.neon" ]'
assert "minimal phpstan.neon includes the baseline" 'grep -q "phpstan-baseline.neon" "$LARAVEL/phpstan.neon"'

# --- 1b. Missing gate tools in require-dev get one warning line each -----
DEVS="$T/devs"
make_repo "$DEVS" '{"require":{"laravel/framework":"^12.0"},"require-dev":{"larastan/larastan":"^3.0"}}'
OUT="$(PAYLOAD_FILE=/dev/null PATH="$T/stub-bin:$PATH" bash "$SCRIPT" "$DEVS" --no-labels --no-project 2>&1)"
assert "warns about the missing pestphp/pest" 'echo "$OUT" | grep -q "require-dev.*pestphp/pest"'
assert "no warning for the present larastan/larastan" '! echo "$OUT" | grep -q "require-dev.*larastan/larastan"'
FULL="$T/full"
make_repo "$FULL" '{"require":{"laravel/framework":"^12.0"},"require-dev":{"larastan/larastan":"^3.0","pestphp/pest":"^4.0"}}'
OUT="$(PAYLOAD_FILE=/dev/null PATH="$T/stub-bin:$PATH" bash "$SCRIPT" "$FULL" --no-labels --no-project 2>&1)"
assert "both tools present: no require-dev warning" '! echo "$OUT" | grep -q "require-dev"'

# --- 2. Gate passes on a baselined violation, fails on a new one -----------
# A stub stands in for `vendor/bin/pest tests/Arch`: prints canned output, exits 1.
CHECK="$LARAVEL/.github/scripts/arch-baseline-check.sh"
KNOWN="Expecting 'App\\Models\\User' to use strict types."
NEW="Expecting 'App\\Http\\Foo' not to use 'env'."
printf '%s\n' "$KNOWN" > "$T/baseline.txt"
pest_stub() { printf '  FAILED  Tests\\Arch\\PresetsTest > laravel preset\n  %s\n  at app/Foo.php:3\n' "$1"; return 1; }
export -f pest_stub
gate() { RC=0; OUT="$(bash "$CHECK" "$T/baseline.txt" "$@" 2>&1)" || RC=$?; }
gate bash -c 'pest_stub "$0"' "$KNOWN"
assert "baselined violation: gate passes" '[ "$RC" -eq 0 ]'
gate bash -c 'pest_stub "$0"' "$NEW"
assert "new violation: gate fails and names it" '[ "$RC" -eq 1 ] && echo "$OUT" | grep -qF "$NEW"'
gate bash -c 'echo "PHP Fatal error"; exit 255'
assert "tool crash without a violation line: gate fails" '[ "$RC" -eq 1 ]'
gate true
assert "clean run: gate passes" '[ "$RC" -eq 0 ]'
RC=0; OUT="$(bash "$CHECK" "$T/no-such-baseline.txt" bash -c 'pest_stub "$0"' "$NEW" 2>&1)" || RC=$?
assert "missing baseline: gate fails closed and names the path" \
  '[ "$RC" -eq 1 ] && echo "$OUT" | grep -qF "baseline missing: $T/no-such-baseline.txt"'

# --- 3. The gate is a required status check -------------------------------
assert "protection payload requires the quality-gate check" \
  'python3 -c "import json,sys; c=json.load(open(sys.argv[1]))[\"required_status_checks\"]; sys.exit(0 if c[\"contexts\"]==[\"quality-gate\"] else 1)" "$T/laravel-payload.json"'
assert "quality-gate job name matches the required check" \
  'grep -q "^    name: quality-gate$" "$LARAVEL/.github/workflows/quality-gate.yml"'

# --- 4. A repo that is not Laravel gets no Laravel template ----------------
PLAIN="$T/plain"
make_repo "$PLAIN" '{"require":{"php":"^8.3","symfony/console":"^7.0"}}'
install "$PLAIN" "$T/plain-payload.json"
assert "non-Laravel repo: no quality-gate.yml" '[ ! -e "$PLAIN/.github/workflows/quality-gate.yml" ]'
assert "non-Laravel repo: no arch test or baselines" \
  '[ ! -e "$PLAIN/tests" ] && [ ! -e "$PLAIN/phpstan-baseline.neon" ] && [ ! -e "$PLAIN/.github/quality-gate" ]'
assert "non-Laravel repo: gitleaks still installed" '[ -f "$PLAIN/.github/workflows/gitleaks.yml" ]'
assert "non-Laravel repo: no required status check" \
  'grep -q "\"required_status_checks\":null" "$T/plain-payload.json"'

# --- 5. Re-running the install changes nothing -----------------------------
snapshot() { (cd "$1" && find . -path ./.git -prune -o -type f -print | sort | xargs shasum); }
echo "accepted: Expecting 'App\\Foo' to be final." > "$LARAVEL/.github/quality-gate/pest-arch-baseline.txt"
echo "// user ignoring()" >> "$LARAVEL/tests/Arch/PresetsTest.php"
BEFORE="$(snapshot "$LARAVEL")"
install "$LARAVEL" "$T/laravel-payload-2.json"
assert "second run leaves every file unchanged" '[ "$BEFORE" = "$(snapshot "$LARAVEL")" ]'
assert "second run sends the same protection payload" 'cmp -s "$T/laravel-payload.json" "$T/laravel-payload-2.json"'
PAYLOAD_FILE=/dev/null PATH="$T/stub-bin:$PATH" bash "$SCRIPT" "$LARAVEL" --no-labels --no-project --quiet --force
assert "--force never overwrites a baseline" \
  'grep -q "accepted:" "$LARAVEL/.github/quality-gate/pest-arch-baseline.txt"'
assert "--force never overwrites PresetsTest.php" \
  'grep -q "user ignoring()" "$LARAVEL/tests/Arch/PresetsTest.php"'

print_summary_and_exit
