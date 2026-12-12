#!/usr/bin/env bash
# Report agent configuration that sits below the repo root.
#
# Claude Code loads .claude/rules, .claude/skills and a CLAUDE.md in a
# subdirectory only after the session reads or edits a file there. A session
# started at the root that only delegates never loads them. A nested CLAUDE.md
# on its own is fine (that is its purpose) and is not reported.
#
# Exit codes:
#   0 — clean (nothing nested)
#   1 — warning (nested rules, skills or a second .ai-kit-setup)
#
# Report-only. Never edits. Symlinked subdirectories are not followed and
# directory names with a newline are not supported.
set -uo pipefail

PROJECT_PATH="${1:-$PWD}"
PROJECT_PATH="${PROJECT_PATH%/}"
LOADS="none load until the session reads or edits a file below"
cd "$PROJECT_PATH" || exit 2

warned=0
while IFS= read -r hit; do
  rel="${hit#./}"
  sub="${rel%/.claude/*}/"
  case "$rel" in
    */.claude/rules)
      total=0; pathless=0
      while IFS= read -r f; do
        total=$((total + 1))
        grep -q '^paths:' < <(sed -n '2,/^---$/p' "$f") || pathless=$((pathless + 1))
      done < <(find "./$rel" -name '*.md' \( -type f -o -type l \))
      echo "WARN: $rel — $total rule file(s) ($pathless without paths:), $LOADS $sub."
      echo "  Fix: move them to the root .claude/rules/; prefix every existing paths: entry with $sub and give pathless code rules one."
      ;;
    */.claude/skills)
      names="$(find "./$rel" -mindepth 1 -maxdepth 1 \( -type d -o -type l \) -exec basename {} \; | sort | tr '\n' ' ')"
      echo "WARN: $rel — skills: ${names% }; $LOADS $sub."
      echo "  Fix: move them to the root .claude/skills/."
      ;;
    *)
      echo "WARN: $rel — second setup marker; a session started at the root reads only the root one."
      echo "  Fix: keep one setup marker at the root."
      ;;
  esac
  warned=1
done < <(
  # shortcut: any dir named fixtures is skipped as test data; narrow to -path '*/tests/*fixtures' if a real package uses that name.
  find . -mindepth 1 \
    \( -path ./.claude -o -path ./.ai-kit-setup -o -path '*/.agents/worktrees' -o -path '*/.claude/worktrees' \
       -o -name node_modules -o -name vendor -o -name .git -o -name dist -o -name build -o -name fixtures \) -prune \
    -o \( -path '*/.claude/rules' -o -path '*/.claude/skills' -o -name .ai-kit-setup \) -print -prune | sort)

if [ "$warned" -eq 0 ]; then
  echo "nested-config: no rules, skills or setup marker below the root — clean."
  exit 0
fi
exit 1
