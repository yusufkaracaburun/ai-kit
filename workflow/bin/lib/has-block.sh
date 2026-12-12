#!/usr/bin/env bash
# has_block <name> < text: a heading or label with text after it, or a content
# line below it. An empty heading does not count, nor does a horizontal rule;
# "none" does, in any emphasis. A markdown heading or a label of a brief block
# name (or <name>) in any shape (bold, italic, bulleted, numbered, with or
# without a colon) ends the block above. Below a label, a bold-led line is a
# heading when the bold ends the line or when it is a label (starts with a
# letter, ends in ":"); "**2026-12-12:** x" and "**Note** x" are content.
# block_text <name> < text: the lines of every <name> block, its label line
# included, up to the next markdown heading or block label.
# Sourced by bin/hooks/brief-gate.sh and bin/hooks/report-gate.sh.
has_block() { _block "$1" has; }
block_text() { _block "$1" text; }

_block() {
  awk -v name="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" -v mode="$2" '
    BEGIN { n = split("decisions in force|earlier research|existing to reuse", names, "|"); names[++n] = name }
    function mdheading(l) { return l ~ /^[ \t]*#+([ \t]|$)/ }
    function heading(l,  b, after) {
      if (mdheading(l)) return 1
      if (!match(l, /^[ \t]*\*\*[^*]+\*\*/)) return 0
      b = substr(l, RSTART, RLENGTH); after = substr(l, RSTART + RLENGTH)
      if (after ~ /^[ \t]*$/) return 1
      return b ~ /^[ \t]*\*\*[ \t]*[A-Za-z]/ && (b ~ /:[ \t]*\*\*$/ || after ~ /^[ \t]*:/)
    }
    function is_none(l) { l = tolower(l); gsub(/[*_ \t]/, "", l); return l ~ /^none\.?$/ }
    # label(l): the block name the line labels, "" when none; sets rest to text after the label.
    function label(l,  s, i, r, emph) {
      s = tolower(l)
      while (sub(/^([ \t]+|#+|>|[-*+][ \t]|[0-9]+[.)][ \t])/, "", s)) ;
      emph = match(s, /^[*_]+/); if (emph) s = substr(s, RLENGTH + 1)
      for (i = 1; i <= n; i++) {
        if (index(s, names[i]) != 1) continue
        r = substr(s, length(names[i]) + 1)
        if (r ~ /^[*_ \t]*:/) { sub(/^[*_ \t]*:[*_ \t]*/, "", r); rest = r; return names[i] }
        if (r ~ /^[*_ \t]*$/ || (mdheading(l) && r ~ /^[^a-z0-9-]/)) { rest = ""; return names[i] }
        if (emph && r ~ /^[*_]+[ \t]/) { sub(/^[*_ \t]+/, "", r); rest = r; return names[i] }
      }
      return ""
    }
    { sub(/\r$/, "") }
    (k = label($0)) != "" {
      inb = pending = 0
      if (k != name) next
      inb = 1
      if (mode == "text") { print; next }
      if (rest ~ /[^ \t]/) { found = 1; exit }
      pending = 1; next
    }
    mode == "text" { if (mdheading($0)) inb = 0; else if (inb) print; next }
    pending && (/^[ \t]*$/ || /^[ \t]*([-*_][ \t]*)([-*_][ \t]*)([-*_][ \t]*)+$/) { next }
    pending { if (is_none($0) || !heading($0)) { found = 1; exit } pending = 0 }
    END { if (mode == "has") exit !found }
  '
}
