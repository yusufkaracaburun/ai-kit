#!/usr/bin/env bash
# Runs the arch tests and fails only on violations the baseline does not list.
# Usage: arch-baseline-check.sh <baseline-file> <command...>
# shortcut: Pest stops a preset at its first violation, so a baselined one hides later ones in that preset; split the preset into separate arch() tests when that bites.
set -uo pipefail

baseline="$1"
shift
if [ ! -r "$baseline" ]; then
  echo "baseline missing: $baseline" >&2
  exit 1
fi
out="$("$@" 2>&1)"
code=$?
printf '%s\n' "$out"
[ "$code" -eq 0 ] && exit 0

found="$(printf '%s\n' "$out" | grep -o "Expecting '.*" | sort -u)"
if [ -z "$found" ]; then
  echo "arch run failed (exit $code) without a violation line" >&2
  exit 1
fi
new="$(printf '%s\n' "$found" | grep -vxF -f "$baseline")"
if [ -n "$new" ]; then
  echo "new arch violations (not in $baseline):" >&2
  printf '%s\n' "$new" >&2
  exit 1
fi
echo "only baselined arch violations"
