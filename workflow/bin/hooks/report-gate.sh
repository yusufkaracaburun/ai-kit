#!/usr/bin/env bash
# Claude Code SubagentStop hook: an explore, builder or designer report (bare
# type or with a plugin prefix, any case, the host's built-in Explore included)
# that lacks a required section goes back to the subagent once (ADR-0021).
# Required sections come from bin/lib/report-sections.sh; a section counts only
# with content under it, "none" included. Form only: it does not judge content.
#
# A builder or designer report that stops early passes without its section:
# its first line is "Blocked: <reason>", "Blocked on <thing>" or "Question:
# <text>" (none, n/a, nothing, no, - or ? do not count), or its first heading is
# "Blocked", "Blocked / unverified" or "Question".
#
# Reads the payload (session_id, agent_type, last_assistant_message,
# stop_hook_active, agent_transcript_path). With an empty message it judges the
# last assistant text in agent_transcript_path, the subagent's own transcript
# (transcript_path is the lead's). Passes on stop_hook_active, any other type,
# an empty message without a readable agent_transcript_path or without text in
# its last assistant message, and a session without a role=lead claim
# (bin/ai-kit-claim.sh). Always exits 0; fails open (silent) without jq or on a
# payload that does not parse. Wired in workflow/hooks/hooks.json: plugin agents
# cannot carry hooks in their own frontmatter.
set -uo pipefail

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0
field() { jq -r "$1 // empty | strings" <<<"$payload" 2>/dev/null; }

[ "$(jq -r '.stop_hook_active == true' <<<"$payload" 2>/dev/null)" = true ] && exit 0
session="$(field .session_id)"
[ -n "$session" ] || exit 0
lib="$(cd "$(dirname "$0")" && pwd)/../lib"
# shellcheck source=../lib/hook-common.sh
. "$lib/hook-common.sh" 2>/dev/null || exit 0
[ "$(claim_role "$session")" = "lead" ] || exit 0

# shellcheck source=../lib/report-sections.sh
. "$lib/report-sections.sh" 2>/dev/null || exit 0
# shellcheck source=../lib/has-block.sh
. "$lib/has-block.sh" 2>/dev/null || exit 0

type="$(field .agent_type)"
sections="$(report_sections "$type")"
[ -n "$sections" ] || exit 0
msg="$(field .last_assistant_message)"
if [ -z "$msg" ]; then
  tr="$(field .agent_transcript_path)"
  [ -n "$tr" ] && [ -r "$tr" ] && msg="$(last_reply "$tr" jq)"
fi
[ -n "$msg" ] || exit 0

# early_stop < report: the first line reads "Blocked: <reason>", "Blocked on <x>" or "Question: <text>",
# or the first heading is "Blocked", "Blocked / ..." or "Question"; a reason of none, n/a, nothing, no, - or ? does not count.
early_stop() {
  awk '
    function body(l) { l = tolower(l); sub(/^[ \t#>*_-]*/, "", l); sub(/[ \t\r]+$/, "", l); return l }
    function line_mark(l,  r) {
      l = body(l)
      if (l ~ /^blocked[ \t]+on[ \t]+[^ \t]/) return 1
      if (!match(l, /^(blocked|question)[*_ \t]*:[*_ \t]*/)) return 0
      r = substr(l, RLENGTH + 1); gsub(/[*_. \t]/, "", r)
      return r !~ /^(none|n\/a|nothing|no|-+|\?+)?$/
    }
    function head_mark(l) { return body(l) ~ /^(blocked|question)[*_ \t]*(\/.*)?$/ }
    /^[ \t\r]*$/ { next }
    !seen { seen = 1; if (line_mark($0)) { hit = 1; exit } }
    /^[ \t]*#+[ \t]/ { hit = head_mark($0); exit }
    END { exit !hit }
  '
}
case "$(printf '%s' "${type##*:}" | tr '[:upper:]' '[:lower:]')" in
  builder|designer) early_stop <<<"$msg" && exit 0 ;;
esac

what() {
  case "$1" in
    Dropped) echo "a table of the candidates you looked at and did not pick, columns candidate, reason, evidence; write \"none\" when you dropped nothing" ;;
    Tests) echo "the exact test command you ran and the runner's pass/fail count line verbatim, or \"none run\" with the reason when you stopped before running tests" ;;
    "Audit evidence") echo "the screenshot paths, measure.json path and Paper output paths, or what was not captured and why" ;;
  esac
}

missing=()
while IFS= read -r s; do
  has_block "$s" <<<"$msg" || missing+=("\"$s\" ($(what "$s"))")
done <<<"$sections"
[ "${#missing[@]}" -eq 0 ] && exit 0

list="$(printf '%s; ' "${missing[@]}")"
reason="report-gate: this $type report is missing required section(s): ${list%; }. Add each as a \"## \" heading with content under it; \"none\" is valid content, an empty heading is not. Then return the whole report again, not only the added section."
jq -n --arg r "$reason" '{decision: "block", reason: $r}'
exit 0
