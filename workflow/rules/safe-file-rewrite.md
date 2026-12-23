---
paths: ["**/*.sh"]
---
<!-- ai-kit global rule (ADR-0015): Never redirect into a file you are reading; a pipeline's exit status hides upstream failure and the redirect truncates the target before you notice -->
<!-- Source: standards/rules/feedback/safe-file-rewrite.mini.md — re-stamp with bin/sync-plugin-rules.sh -->


# Safe file rewrite

`cmd "$f" | filter > "$f"` destroys `$f`. So does the two-step version
that looks safer:

```bash
grep -v "$line" "$f" | awk '...' > /tmp/out && cat /tmp/out > "$f"   # WRONG
```

A pipeline exits with the status of its **last** command. If `grep`
fails, `awk` still reads empty input and exits 0, the `&&` proceeds, and
`cat` writes nothing over the original. Exit 0, file gone.

## Why

Two failure modes compound, and each is silent on its own.

- **Hidden upstream failure.** `set -o pipefail` fixes the pipeline case.
  Not a brace group left of `&&` or in `if`: `set -e` is off there and
  only the last command's status counts.
- **Option-eating patterns.** A pattern starting with `-` is parsed as a
  flag. `grep -vxF "- item"` fails on ugrep and some BSD builds
  with "invalid option". Always pass `--` before user-shaped data.

## How to apply

```bash
set -euo pipefail                          # pipefail is the half people forget

f="$(realpath "$f")"                       # mv would replace a symlink
tmp="$(mktemp "$f.XXXXXX")"                # same directory, so mv is atomic
trap 'rm -f "$tmp"' EXIT                   # add to an existing EXIT trap, do not replace it
command cp -fp "$f" "$tmp"                 # keep the mode; mktemp makes 600
grep -v -- "$pattern" "$f" > "$tmp"        # -- stops option parsing
[ -s "$tmp" ] || { echo "refusing to write empty $f" >&2; exit 1; }
command mv -f "$tmp" "$f"                  # replace only after the guard
```

Validate the format rather than just non-emptiness when the file has one
(`jq empty`, `python3 -c 'import json...'`). And for editing a
known-shape file, prefer an `Edit`-style targeted replace or a `python3`
read-modify-write over a shell pipeline: it fails loudly and never
half-writes.

## When to skip

- Appending (`>> "$f"`) — no truncation risk.
- Generating a file from scratch where empty output is a legitimate result.
- A pipeline already validating its output before it commits, as
  `bin/recommend-rules-cache.sh` does with a JSON parse.

## See also

- `standards/rules/feedback/bsd-sed-word-boundary.mini.md` — the other
  silent shell-portability failure.
