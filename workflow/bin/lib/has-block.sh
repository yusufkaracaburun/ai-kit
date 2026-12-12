#!/usr/bin/env bash
# has_block <name> < text: a heading or label with text after its colon or a
# non-heading line below it. An empty heading does not count; "none" does, in
# any emphasis. A bold-led line is a heading when the bold ends the line, or
# when it is a label (starts with a letter, ends in ":"); "**2026-12-12:** x"
# and "**Note** x" are content.
# Sourced by bin/hooks/brief-gate.sh and bin/hooks/report-gate.sh.
has_block() {
  awk -v name="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" '
    function heading(l,  b, after) {
      if (l ~ /^[ \t]*#/) return 1
      if (!match(l, /^[ \t]*\*\*[^*]+\*\*/)) return 0
      b = substr(l, RSTART, RLENGTH); after = substr(l, RSTART + RLENGTH)
      if (after ~ /^[ \t]*$/) return 1
      return b ~ /^[ \t]*\*\*[ \t]*[A-Za-z]/ && (b ~ /:[ \t]*\*\*$/ || after ~ /^[ \t]*:/)
    }
    function is_none(l) { l = tolower(l); gsub(/[*_ \t]/, "", l); return l ~ /^none\.?$/ }
    pending && /^[ \t]*$/ { next }
    pending { if (is_none($0) || !heading($0)) { found = 1; exit } pending = 0 }
    {
      s = tolower($0); sub(/^[ \t#*>_-]*/, "", s)
      if (index(s, name) != 1) next
      rest = substr(s, length(name) + 1)
      if (rest ~ /^[*_ \t]*:/) {
        sub(/^[*_ \t]*:[*_ \t]*/, "", rest)
        if (rest ~ /[^ \t]/) { found = 1; exit }
        pending = 1
      } else if (rest ~ /^[*_ \t]*$/) pending = 1
    }
    END { exit !found }
  '
}
