#!/usr/bin/env bash
# Print one line with what a project's test runs cost over the last 7 days.
#
# Usage:
#   ai-kit-test-cost.sh [path]
#
# Reads the history loadmaster keeps of every run started through
# ai-kit-heavy-run.sh. Shows cost, not cause. Prints nothing and exits 0 when
# there is no history, no python3 or no test run for this project, and also
# when a loadmaster update changes the format of its history.
#
# Undercount: for tests started through `docker exec` or `docker compose` the
# history holds the CPU time of the docker client, not of the container. Test
# scripts under another name (run-all.sh) are not recognised as tests.
set -uo pipefail

PROJECT_PATH="${1:-$PWD}"
HISTORY="${LOADMASTER_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/loadmaster}/history.jsonl"
[ -r "$HISTORY" ] && [ -d "$PROJECT_PATH" ] && command -v python3 >/dev/null 2>&1 || exit 0

common="$(git -C "$PROJECT_PATH" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
case "$common" in
  */.git) root="${common%/.git}" ;;
  *) root="$(git -C "$PROJECT_PATH" rev-parse --show-toplevel 2>/dev/null)" || root="$PROJECT_PATH" ;;
esac

python3 - "$HISTORY" "$root" 2>/dev/null <<'PY'
import json, os, re, sys, time

# Not HEAVY_TOOLS from lib/heavy-run-match.sh: that also matches builds and installs.
RUNNERS = {"pest", "paratest", "phpunit", "vitest", "jest", "pytest"}
RUNNERS_WITH_TEST = {"playwright", "patrol", "maestro", "xcodebuild"}
SCRIPT_TOOLS = {"npm", "pnpm", "yarn", "bun", "composer", "artisan", "flutter", "make", "dotnet"}
GRADLE_TEST = r"(.*:)?(test(?!Classes)([A-Z]\w*)?|connected\w*Test)"
SHELLS = {"sh", "bash", "zsh"}
INSTALLS = {"install", "i", "ci", "add", "require"}
VALUE_OPTIONS = {"-C", "--dir", "--prefix", "--workspace", "--filter", "-F", "--cwd", "--working-dir"}
TOOL_VALUE_OPTIONS = {"npm": {"-w"}, "composer": {"-d"}}


def tool(token):
    return re.sub(r"\.(phar|mjs|js)$", "", os.path.basename(token))


def script_test(name, rest):
    """The name of a `test` script, False for another script, None to look further."""
    value_options = VALUE_OPTIONS | TOOL_VALUE_OPTIONS.get(name, set())
    unknown_option = False
    rest = iter(rest)
    for token in rest:
        if token in value_options:
            next(rest, None)
        elif token.startswith("-"):
            unknown_option = unknown_option or "=" not in token
        elif token in ("run", "run-script"):
            continue
        elif re.fullmatch(r"test(:[\w.:-]{1,40})?", token):
            # The token can be that option's value, so a secret.
            return f"{name} test" if unknown_option else f"{name} {token}"
        elif token in ("exec", "dlx", "x") or tool(token) in RUNNERS | RUNNERS_WITH_TEST:
            return None
        else:
            return False
    return False


def test_name(tokens):
    """A name built from known tools and `test` scripts only: arguments can hold secrets."""
    shell = False
    for i, token in enumerate(tokens):
        rest = tokens[i + 1:]
        name = tool(token)
        if shell and re.fullmatch(r"-\w*c", token) and rest:
            for part in re.split(r"&&|\|\||[;|\n]", rest[0]):
                words = re.sub(r"[\"'()]", " ", part).split()
                found = test_name(words) if words[:1] != ["cd"] else None
                if found:
                    return found
        if token.startswith("-") or "=" in token or (" " in token and token[0] != "/"):
            continue
        if token in INSTALLS:
            return None
        if name in SHELLS:
            shell = True
        elif name == "node" and "--test" in rest:
            return "node --test"
        elif name in RUNNERS:
            return name
        elif name in RUNNERS_WITH_TEST:
            return f"{name} test" if "test" in rest else None
        elif name in ("gradle", "gradlew"):
            tasks = [t for before, t in zip([token] + rest, rest) if before not in ("-x", "--exclude-task")]
            return "gradle test" if any(re.fullmatch(GRADLE_TEST, t) for t in tasks) else None
        elif name in SCRIPT_TOOLS:
            found = script_test(name, rest)
            if found is not None:
                return found or None
    return None


def cost(runs, cpu_ms):
    return f"{runs} run{'' if runs == 1 else 's'}, {cpu_ms / 3600000:.1f} CPU hours"


history, root = sys.argv[1], os.path.realpath(sys.argv[2])
since = (time.time() - 7 * 86400) * 1000
inside, totals = {}, {}
with open(history, encoding="utf-8", errors="replace") as lines:
    for line in lines:
        try:
            run = json.loads(line)
            cwd, command, cpu_ms = run["args"][0], run["args"][1:], run["cpu_ms"] + 0
            if run["queued_at"] < since or not run["dir"].endswith("lib/heavy-run"):
                continue
            if cwd not in inside:
                inside[cwd] = os.path.join(os.path.realpath(cwd), "").startswith(os.path.join(root, ""))
            name = test_name(command) if inside[cwd] else None
        except (ValueError, KeyError, IndexError, TypeError, AttributeError, RecursionError):
            continue
        if name:
            runs, cpu = totals.get(name, (0, 0))
            totals[name] = (runs + 1, cpu + cpu_ms)

if totals:
    name, (runs, cpu) = max(totals.items(), key=lambda item: item[1][1])
    print(f"Test cost, last 7 days: {cost(*map(sum, zip(*totals.values())))}."
          f" Costliest: {name} ({cost(runs, cpu)})")
PY
exit 0
