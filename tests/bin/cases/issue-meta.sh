#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

TMP_IM=$(mktemp -d)
mkdir -p "$TMP_IM/stubs"
cat > "$TMP_IM/stubs/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_DATA/calls.log"
# A child that outlives gh and holds stdout, as a gh update check or credential helper can.
[ -z "${STUB_ORPHAN:-}" ] || sleep "$STUB_ORPHAN" &
[ -z "${STUB_FAIL:-}" ] || { echo "HTTP 403: Resource not accessible" >&2; echo "second line" >&2; exit 1; }
case "$*" in
  *updateProjectV2ItemFieldValue*) [ -z "${STUB_SLEEP:-}" ] || sleep "$STUB_SLEEP"; [ -z "${STUB_FAIL_STATUS:-}" ] || { echo "HTTP 403: Resource not accessible" >&2; exit 1; }; echo '{"data":{}}' ;;
  *addProjectV2ItemById*) [ -z "${STUB_FAIL_ADD:-}" ] || { echo "HTTP 403: Resource not accessible" >&2; exit 1; }; cat "$STUB_DATA/add.json" 2>/dev/null || echo '{"data":{}}' ;;
  *setIssueFieldValue*) echo '{"data":{}}' ;;
  *contents/.ai-kit-setup*) cat "$STUB_DATA/remote-setup.json" 2>/dev/null || { echo "HTTP 404: Not Found" >&2; exit 1; } ;;
  *'projectV2(number'*) cat "$STUB_DATA/pin.json" 2>/dev/null || { echo "HTTP 404: Could not resolve to a ProjectV2" >&2; exit 1; } ;;
  *sub_issues*) [ -z "${STUB_FAIL_LINK:-}" ] || { echo "HTTP 422: Validation Failed" >&2; exit 1; }; echo '{}' ;;
  *issueTypes*) cat "$STUB_DATA/meta.json" ;;
  *'parent{'*) [ -z "${STUB_FAIL_PARENT:-}" ] || { echo "HTTP 502: Bad Gateway" >&2; exit 1; }; cat "$STUB_DATA/parent-status.json" 2>/dev/null || echo '{"data":{"repository":{"issue":{"parent":null}}}}' ;;
  *issueFieldValues*) cat "$STUB_DATA/parent.json" ;;
  "api -X PATCH "*|"api -X POST "*|"api -X PUT "*|"api -X DELETE "*) echo '{}' ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$TMP_IM/stubs/gh"
(cd "$TMP_IM" && git init -q && git remote add origin git@github.com:acme/demo.git)

write_meta() {
  local types="$1" fields="$2" projects="$3" own="${4:-}" more="${5:-false}" items="${6:-}" boards="${7:-}" linked="${8:-}"
  cat > "$TMP_IM/meta.json" <<JSON
{"data":{"repository":{
  "issueTypes":{"nodes":[$types]},
  "issueFields":{"nodes":[$fields]},
  "issues":{"nodes":[$projects]},
  "projectsV2":{"nodes":[$linked]},
  "issue":{"id":"I_new","databaseId":9001,"url":"https://github.com/acme/demo/issues/1","labels":{"nodes":[$own],"pageInfo":{"hasNextPage":$more}},"issueFieldValues":{"nodes":[$own]},"projectItems":{"nodes":[$items]},"projectsV2":{"nodes":[$boards]}}}}}
JSON
}
TYPES='{"id":"IT_t","name":"Task"},{"id":"IT_b","name":"Bug"},{"id":"IT_f","name":"Feature"}'
PRIO='{"id":"F_prio","name":"Priority","options":[{"id":"O_u","name":"Urgent"},{"id":"O_h","name":"High"},{"id":"O_m","name":"Medium"},{"id":"O_l","name":"Low"}]},{},{"id":"F_eff","name":"Effort","options":[{"id":"O_eh","name":"High"}]}'
BOARDS='{"projectsV2":{"nodes":[{"id":"PVT_a"}]}},{"projectsV2":{"nodes":[{"id":"PVT_b"}]}},{"projectsV2":{"nodes":[{"id":"PVT_b"},{"id":"PVT_a"}]}},{"projectsV2":{"nodes":[{"id":"PVT_b"}]}}'

RC=0
run_meta() {
  rm -f "$TMP_IM/calls.log"; touch "$TMP_IM/calls.log"
  RC=0
  OUT="$(cd "$TMP_IM" && STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "${META_BIN:-$AIKIT/bin}/ai-kit-issue-meta.sh" "$@" 2>&1)" || RC=$?
  CALLS="$(cat "$TMP_IM/calls.log")"
}

echo "=== ai-kit-issue-meta: type, explicit priority, board ==="
write_meta "$TYPES" "$PRIO" "$BOARDS"
run_meta 42 --type Feature --priority High
assert "issue-meta: exit 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: sets issue type via REST" 'echo "$CALLS" | grep -q "api -X PATCH repos/{owner}/{repo}/issues/42 -f type=Feature"'
assert "issue-meta: sets Priority option High" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "fieldId=F_prio" && echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_h"'
assert "issue-meta: adds to board most open issues are on" 'echo "$CALLS" | grep "addProjectV2ItemById" | grep -q "projectId=PVT_b"'
assert "issue-meta: no label when field exists" '! echo "$CALLS" | grep -q "labels\[\]"'
assert "issue-meta: summary joins with comma and space" 'echo "$OUT" | grep -q "#42 set type Feature, Priority High, board$"'

echo ""
echo "=== ai-kit-issue-meta: priority inherited from parent, else Medium ==="
echo '{"data":{"repository":{"issue":{"labels":{"nodes":[]},"issueFieldValues":{"nodes":[{"name":"High","field":{"name":"Effort"}},{"name":"Urgent","field":{"name":"Priority"}}]}}}}}' > "$TMP_IM/parent.json"
run_meta 43 --type Task --parent 40
assert "issue-meta: inherits parent Priority Urgent" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_u"'
assert "issue-meta: parent looked up by number" 'echo "$CALLS" | grep "issueFieldValues" | grep -q "number=40"'

echo '{"data":{"repository":{"issue":{"labels":{"nodes":[]},"issueFieldValues":{"nodes":[]}}}}}' > "$TMP_IM/parent.json"
run_meta 44 --type Task --parent 40
assert "issue-meta: parent without Priority gives Medium" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_m"'

run_meta https://github.com/acme/demo/issues/45 --type Bug
assert "issue-meta: no priority or parent gives Medium" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_m"'
assert "issue-meta: URL resolves owner, repo and number" 'echo "$CALLS" | grep -q "api -X PATCH repos/acme/demo/issues/45 -f type=Bug"'
run_meta https://github.com/acme/demo/issues/55 --type Task --parent 40
assert "issue-meta: bare parent uses the URL issue's repo" 'echo "$CALLS" | grep "number=40" | grep -q "owner=acme -F name=demo"'

echo ""
echo "=== ai-kit-issue-meta: no Priority field falls back to P label ==="
write_meta "$TYPES" "" "$BOARDS"
echo '{"data":{"repository":{"issue":{"labels":{"nodes":[{"name":"P1-high"}]},"issueFieldValues":{"nodes":[]}}}}}' > "$TMP_IM/parent.json"
run_meta 46 --type Task --parent 40
assert "issue-meta: no field exits 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: no field adds inherited P label" 'echo "$CALLS" | grep -q "api -X POST repos/{owner}/{repo}/issues/46/labels -f labels\[\]=P1-high"'
assert "issue-meta: no field says so" 'echo "$OUT" | grep -q "no Priority field or no High option"'
assert "issue-meta: no field skips setIssueFieldValue" '! echo "$CALLS" | grep -q setIssueFieldValue'

run_meta 47 --type Task --priority Low
assert "issue-meta: no field maps Low to P3-low" 'echo "$CALLS" | grep -q "labels\[\]=P3-low"'
assert "issue-meta: fallback label created with its labels.json colour before it is added" \
  'echo "$CALLS" | grep -n "" | grep -E "api -X POST repos/\{owner\}/\{repo\}/labels -f name=P3-low -f color=0E8A16" | cut -d: -f1 | {
    read -r made; [ -n "$made" ] && [ "$made" -lt "$(echo "$CALLS" | grep -n "issues/47/labels" | cut -d: -f1)" ]; }'

echo ""
echo "=== ai-kit-issue-meta: existing priority is kept unless explicit ==="
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"Low","field":{"name":"Priority"}}'
run_meta 52 --type Bug
assert "issue-meta: existing Priority field kept" '! echo "$CALLS" | grep -q setIssueFieldValue'
run_meta 53 --type Bug --priority High
assert "issue-meta: explicit priority overrides existing" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_h"'
write_meta "$TYPES" "" "$BOARDS" '{"name":"P0-critical"}'
run_meta 54 --type Bug
assert "issue-meta: existing P label kept" '! echo "$CALLS" | grep -q "labels\[\]"'
write_meta "$TYPES" "" "$BOARDS" '{"name":"P0-critical"},{"name":"area-x"}'
run_meta 56 --type Bug --priority Low
assert "issue-meta: new P label replaces the old one" 'echo "$CALLS" | grep "api -X PUT repos/{owner}/{repo}/issues/56/labels" | grep "labels\[\]=area-x" | grep "labels\[\]=P3-low" | grep -vq "P0-critical"'
assert "issue-meta: P label replace is one write" '[ "$(echo "$CALLS" | grep -c "issues/56/labels")" -eq 1 ]'
write_meta "$TYPES" "" "$BOARDS" '{"name":"P1-custom"},{"name":"P2-medium"}'
run_meta 59 --type Bug --priority Low
assert "issue-meta: replace keeps a P lookalike, drops the old P label" 'echo "$CALLS" | grep "api -X PUT repos/{owner}/{repo}/issues/59/labels" | grep "labels\[\]=P1-custom" | grep "labels\[\]=P3-low" | grep -vq "P2-medium"'
write_meta "$TYPES" "" "$BOARDS" '{"name":"P1-custom"}'
run_meta 60 --type Bug --priority Low
assert "issue-meta: a P lookalike alone adds, never replaces" '! echo "$CALLS" | grep -q "api -X PUT" && echo "$CALLS" | grep -q "api -X POST repos/{owner}/{repo}/issues/60/labels -f labels\[\]=P3-low$"'
write_meta "$TYPES" "" "$BOARDS" '{"name":"P0-critical"},{"name":"area-x"}' true
run_meta 58 --type Bug --priority Low
assert "issue-meta: more labels than one page adds, never replaces" '! echo "$CALLS" | grep -q "api -X PUT" && echo "$CALLS" | grep -q "api -X POST repos/{owner}/{repo}/issues/58/labels -f labels\[\]=P3-low$" && echo "$OUT" | grep -q "old P label left"'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"P1-high"}'
run_meta 57 --type Bug
assert "issue-meta: P label migrates to the Priority field" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_h"'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"P1"}'
run_meta 61 --type Bug
assert "issue-meta: bare P1 label maps to High" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_h"'

echo ""
echo "=== ai-kit-issue-meta: Epic and Story types with their fallbacks ==="
write_meta "$TYPES,"'{"id":"IT_e","name":"Epic"},{"id":"IT_s","name":"Story"}' "$PRIO" "$BOARDS"
for t in Epic Story; do
  run_meta 80 --type "$t"
  assert "issue-meta: $t set when the repo has it" "grep -q 'issues/80 -f type=$t' <<<\"\$CALLS\" && ! grep -q 'using' <<<\"\$OUT\""
done
run_meta 81 --type Feature
assert "issue-meta: Feature is an alias of Epic" 'grep -q "issues/81 -f type=Epic" <<<"$CALLS" && ! grep -q "using" <<<"$OUT"'
write_meta "$TYPES" "$PRIO" "$BOARDS"
run_meta 82 --type Epic
assert "issue-meta: Epic falls back to Feature with one message" 'grep -q "issues/82 -f type=Feature" <<<"$CALLS" && [ "$(grep -c "no Epic type in this repo, using Feature" <<<"$OUT")" -eq 1 ]'
run_meta 83 --type Story
assert "issue-meta: Story falls back to Task with one message" 'grep -q "issues/83 -f type=Task" <<<"$CALLS" && [ "$(grep -c "no Story type in this repo, using Task" <<<"$OUT")" -eq 1 ]'
write_meta "$TYPES" "$PRIO" "$BOARDS"
sed -i.bak 's#"repository":{#&"owner":{"__typename":"User"},#' "$TMP_IM/meta.json"
run_meta 85 --type Story
assert "issue-meta: user-owned repo sets no type and says why once" '[ "$RC" -eq 0 ] && ! grep -q "type=" <<<"$CALLS" && [ "$(grep -c "acme/demo is user-owned, issue types do not apply; type not set" <<<"$OUT")" -eq 1 ] && ! grep -q "using" <<<"$OUT"'
write_meta '{"id":"IT_b","name":"Bug"}' "$PRIO" "$BOARDS"
run_meta 84 --type Story
assert "issue-meta: no Story and no Task type skips the type" '[ "$RC" -eq 0 ] && ! grep -q "type=" <<<"$CALLS" && [ "$(grep -c "type skipped" <<<"$OUT")" -eq 1 ] && ! grep -q "using" <<<"$OUT"'

echo ""
echo "=== ai-kit-issue-meta: no types, no board ==="
write_meta "" "$PRIO" '{"projectsV2":{"nodes":[]}}'
run_meta 48 --type Feature
assert "issue-meta: no types or board exits 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: no types skips type call" '! echo "$CALLS" | grep -q "type=Feature"'
assert "issue-meta: no types says so" 'echo "$OUT" | grep -q "no issue types"'
assert "issue-meta: no board skips add" '! echo "$CALLS" | grep -q addProjectV2ItemById'
assert "issue-meta: no board says so" 'echo "$OUT" | grep -q "no board"'
assert "issue-meta: Priority still set without types or board" 'echo "$CALLS" | grep -q setIssueFieldValue'

echo ""
echo "=== ai-kit-issue-meta: --status moves the card and drops clashing labels ==="
STATUS_FIELD='{"id":"F_st","options":[{"id":"S_bl","name":"Backlog"},{"id":"S_next","name":"Next"},{"id":"S_doing","name":"Doing"},{"id":"S_blocked","name":"Blocked"},{"id":"S_done","name":"Done"}]}'
ITEMS='{"id":"PVTI_other","project":{"id":"PVT_a","field":'"$STATUS_FIELD"'}},{"id":"PVTI_on","project":{"id":"PVT_b","field":'"$STATUS_FIELD"'}}'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-triage"},{"name":"area-x"}' false "$ITEMS"
run_meta 61 --status Next
assert "issue-meta: --status exits 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: --status sets the option on the derived board's item" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "projectId=PVT_b" | grep "itemId=PVTI_on" | grep "fieldId=F_st" | grep -q "optionId=S_next"'
assert "issue-meta: move to Next drops needs-triage in one replace" 'echo "$CALLS" | grep "api -X PUT repos/{owner}/{repo}/issues/61/labels" | grep "labels\[\]=area-x" | grep -vq "needs-triage" && [ "$(echo "$CALLS" | grep -c "/labels")" -eq 1 ]'
assert "issue-meta: --status alone sets no type, Priority or board" '! echo "$CALLS" | grep -q "type=\|setIssueFieldValue\|addProjectV2ItemById"'
assert "issue-meta: --status summary" 'echo "$OUT" | grep -q "#61 set Status Next, removed needs-triage$"'

write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-info"}' false "$ITEMS"
run_meta 62 --status Blocked
assert "issue-meta: move to Blocked sets Blocked" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "optionId=S_blocked"'
assert "issue-meta: move to Blocked keeps needs-info" '! echo "$CALLS" | grep -q "/labels"'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-info"}' false "$ITEMS"
run_meta 62 --status Doing
assert "issue-meta: leaving Blocked drops needs-info, the last label, in one delete" 'echo "$CALLS" | grep -q "api -X DELETE repos/{owner}/{repo}/issues/62/labels$" && [ "$(echo "$CALLS" | grep -c "/labels")" -eq 1 ]'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"area-x"}' false "$ITEMS"
run_meta 69 --status Doing
assert "issue-meta: --status Doing alone exits 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: --status Doing alone writes only Status" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "optionId=S_doing" && ! echo "$CALLS" | grep -q "api -X PATCH\|setIssueFieldValue\|addProjectV2ItemById\|/labels" && [ "$(echo "$CALLS" | wc -l)" -eq 3 ]'
assert "issue-meta: --status Doing looks up the parent once" '[ "$(echo "$CALLS" | grep -c "parent{number")" -eq 1 ]'

parent_status() {
  echo '{"data":{"repository":{"issue":{"parent":{"number":40,"projectItems":{"nodes":[{"id":"PVTI_par","fieldValueByName":{"name":"'"$1"'"},"project":{"id":"PVT_b","field":'"$STATUS_FIELD"'}}]}}}}}}' > "$TMP_IM/parent-status.json"
}
parent_status Backlog
run_meta 69 --status Doing
assert "issue-meta: Doing moves a parent in Backlog to Doing" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "itemId=PVTI_par" | grep -q "optionId=S_doing" && echo "$OUT" | grep -q "#69 set Status Doing, parent #40 Doing$"'
parent_status Blocked
run_meta 69 --status Doing
assert "issue-meta: Doing leaves a parent in Blocked alone" '! echo "$CALLS" | grep -q "itemId=PVTI_par" && echo "$OUT" | grep -q "#69 set Status Doing$"'
parent_status Backlog
run_meta 69 --status Next
assert "issue-meta: Next does not look up the parent" '! echo "$CALLS" | grep -q "parent{number"'
RC=0
OUT="$(cd "$TMP_IM" && STUB_FAIL_PARENT=1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 69 --status Doing 2>&1)" || RC=$?
assert "issue-meta: parent lookup failure warns and keeps the Status" '[ "$RC" -eq 0 ] && echo "$OUT" | grep -q "parent lookup failed, parent left alone: HTTP 502" && echo "$OUT" | grep -q "#69 set Status Doing$"'
rm -f "$TMP_IM/parent-status.json"
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"ready-for-human"},{"name":"status:in-progress"}' false "$ITEMS"
run_meta 70 --status Backlog
assert "issue-meta: move to Backlog keeps ready-for-human, drops status:in-progress" 'echo "$CALLS" | grep "api -X PUT repos/{owner}/{repo}/issues/70/labels" | grep "labels\[\]=ready-for-human" | grep -vq "status:in-progress"'

write_meta "$TYPES" "$PRIO" "$BOARDS"
echo '{"data":{"addProjectV2ItemById":{"item":{"id":"PVTI_new","project":{"id":"PVT_b","field":'"$STATUS_FIELD"'}}}}}' > "$TMP_IM/add.json"
run_meta 63 --status Doing
assert "issue-meta: card not on the board yet is added first" 'echo "$CALLS" | grep "addProjectV2ItemById" | grep -q "projectId=PVT_b"'
assert "issue-meta: added card gets its Status" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "itemId=PVTI_new" | grep -q "optionId=S_doing"'

# GitHub hides a card on a board of another owner (org board, user repo) from issue.projectItems; projectsV2 lists the board.
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "" '{"id":"PVT_org"}'
echo '{"data":{"addProjectV2ItemById":{"item":{"id":"PVTI_org","project":{"id":"PVT_org","field":'"$STATUS_FIELD"'}}}}}' > "$TMP_IM/add.json"
run_meta 71 --status Done
assert "issue-meta: issue on another owner's board uses that board" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "projectId=PVT_org" | grep "itemId=PVTI_org" | grep -q "optionId=S_done" && ! echo "$OUT" | grep -q "no board"'
assert "issue-meta: issue already on a board is not reported as added" 'echo "$OUT" | grep -q "#71 set Status Done$"'
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[{"id":"PVT_org"}]}}'
run_meta 72 --status Backlog
assert "issue-meta: issue on no board is added to the derived org board" 'echo "$CALLS" | grep "addProjectV2ItemById" | grep -q "projectId=PVT_org" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "projectId=PVT_org"'
assert "issue-meta: added issue reports board" 'echo "$OUT" | grep -q "#72 set board, Status Backlog$"'
# A board linked to the repo with no open issue on it yet is still found.
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[]}}' "" false "" "" '{"id":"PVT_linked"}'
echo '{"data":{"addProjectV2ItemById":{"item":{"id":"PVTI_linked","project":{"id":"PVT_linked","field":'"$STATUS_FIELD"'}}}}}' > "$TMP_IM/add.json"
run_meta 76 --status Doing
assert "issue-meta: empty board linked to the repo is found and the issue added" 'echo "$CALLS" | grep "addProjectV2ItemById" | grep -q "projectId=PVT_linked" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "itemId=PVTI_linked" | grep -q "optionId=S_doing" && echo "$OUT" | grep -q "#76 set board, Status Doing$"'
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[]}}' "" false "" "" '{"id":"PVT_l1"},{"id":"PVT_l2"}'
run_meta 77 --status Doing
assert "issue-meta: two linked boards and no issue on either is no board" '[ "$RC" -eq 1 ] && ! echo "$CALLS" | grep -q addProjectV2ItemById && echo "$OUT" | grep -q "no board"'
run_meta 77 --type Task
assert "issue-meta: no board without --status says so and exits 0" '[ "$RC" -eq 0 ] && echo "$OUT" | grep -q "no board found on the open issues, board skipped"'
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "" '{"id":"PVT_org"}'
RC=0
OUT="$(cd "$TMP_IM" && STUB_FAIL_ADD=1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 73 --status Done 2>&1)" || RC=$?
assert "issue-meta: hidden card lookup failure says reading, not adding" '[ "$RC" -eq 1 ] && echo "$OUT" | grep -q "reading the board card failed, Status skipped: HTTP 403" && ! echo "$OUT" | grep -q "adding to board"'
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$ITEMS" '{"id":"PVT_b"}'
run_meta 74 --status Next
assert "issue-meta: same-owner card is used without an add call" '! echo "$CALLS" | grep -q addProjectV2ItemById && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "itemId=PVTI_on"'
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[null,{"id":"PVT_b"}]}},{"projectsV2":null}' "" false "" 'null'
run_meta 75 --status Next
assert "issue-meta: null board nodes are skipped" 'echo "$CALLS" | grep "addProjectV2ItemById" | grep -q "projectId=PVT_b" && ! echo "$OUT" | grep -q "could not parse"'

write_meta "$TYPES" "" "$BOARDS" '{"name":"needs-triage"},{"name":"area-x"}' false "$ITEMS"
run_meta 64 --type Task --priority Low --status Next
assert "issue-meta: P label and clash removal share one label write" 'echo "$CALLS" | grep "api -X PUT repos/{owner}/{repo}/issues/64/labels" | grep "labels\[\]=area-x" | grep "labels\[\]=P3-low" | grep -vq "needs-triage" && [ "$(echo "$CALLS" | grep -c "issues/64/labels")" -eq 1 ]'
assert "issue-meta: card already on board is not re-added" '! echo "$CALLS" | grep -q addProjectV2ItemById'
rm -f "$TMP_IM/add.json"

MULTI_FIELD='{"id":"F_st","options":[{"id":"S_nd","name":"Not Done"},{"id":"S_ip","name":"In Progress"},{"id":"S_done","name":"Done"}]}'
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false '{"id":"PVTI_on","project":{"id":"PVT_b","field":'"$MULTI_FIELD"'}}'
run_meta 67 --status Done
assert "issue-meta: Status Done matches only Done, not Not Done" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "optionId=S_done -f query" && [ "$(echo "$CALLS" | grep -c updateProjectV2ItemFieldValue)" -eq 1 ]'
VERY='{"id":"F_prio","name":"Priority","options":[{"id":"O_vh","name":"Very High"},{"id":"O_h","name":"High"}]}'
write_meta "$TYPES" "$VERY" "$BOARDS"
run_meta 68 --type Task --priority High
assert "issue-meta: Priority High matches only High, not Very High" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_h -f query"'
HIGH_FIRST='{"id":"F_prio","name":"Priority","options":[{"id":"O_h","name":"High"},{"id":"O_vh","name":"Very High"}]}'
write_meta "$TYPES" "$HIGH_FIRST" "$BOARDS"
run_meta 68 --type Task --priority High
assert "issue-meta: Priority High listed before Very High still picks High" 'echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_h -f query"'

write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[]}}' '{"name":"needs-triage"}'
run_meta 65 --status Next
assert "issue-meta: --status without board exits 1" '[ "$RC" -eq 1 ]'
assert "issue-meta: --status without board skips status and labels" '! echo "$CALLS" | grep -q "updateProjectV2ItemFieldValue\|/labels" && echo "$OUT" | grep -q "no board.*Status skipped"'

write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-triage"}' false "$ITEMS"
RC_ST=0
OUT_ST="$(cd "$TMP_IM" && STUB_FAIL_STATUS=1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 66 --status Next 2>&1)" || RC_ST=$?
assert "issue-meta: Status write failure exits 0" '[ "$RC_ST" -eq 0 ]'
assert "issue-meta: Status failure carries gh's first stderr line" 'echo "$OUT_ST" | grep -q "setting Status Next failed: HTTP 403: Resource not accessible$"'
assert "issue-meta: Status failure leaves labels alone" '! echo "$OUT_ST" | grep -q "removed"'

echo ""
echo "=== ai-kit-issue-meta: a board with only Todo, In Progress and Done ==="
TODO_FIELD='{"id":"F_td","options":[{"id":"T_todo","name":"Todo"},{"id":"T_ip","name":"In Progress"},{"id":"T_done","name":"Done"}]}'
TODO_ITEMS='{"id":"PVTI_td","project":{"id":"PVT_b","title":"Plain","field":'"$TODO_FIELD"'}}'
todo_parent() {
  # todo_parent <column> [<Status field>]: the parent's card on PVT_b
  echo '{"data":{"repository":{"issue":{"parent":{"number":40,"projectItems":{"nodes":[{"id":"PVTI_par","fieldValueByName":{"name":"'"$1"'"},"project":{"id":"PVT_b","field":'"${2:-$TODO_FIELD}"'}}]}}}}}}' > "$TMP_IM/parent-status.json"
}
moved() { grep -q "itemId=$1 .*optionId=$2 .*updateProjectV2ItemFieldValue" <<<"$CALLS"; }
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-info"},{"name":"area-x"}' false "$TODO_ITEMS"
todo_parent Todo
run_meta 110 --status Doing
assert "issue-meta: Doing moves the card to In Progress and says so in one line brief-gate reads" 'moved PVTI_td T_ip && [ "$OUT" = "issue-meta: #110 set Status Doing (In Progress on this board), parent #40 Doing, removed needs-info" ]'
assert "issue-meta: Doing moves a parent in Todo along to In Progress" 'moved PVTI_par T_ip'
run_meta 111 --status "In Progress"
assert "issue-meta: an option name with a space works like Doing" 'moved PVTI_td T_ip && moved PVTI_par T_ip && [ "$OUT" = "issue-meta: #111 set Status In Progress, parent #40 Doing, removed needs-info" ]'
todo_parent "In Progress"
run_meta 112 --status Doing
assert "issue-meta: a parent already in In Progress is left alone" '! grep -q "itemId=PVTI_par" <<<"$CALLS"'
rm -f "$TMP_IM/parent-status.json"
run_meta 113 --status Next
assert "issue-meta: Next moves the card to Todo" 'moved PVTI_td T_todo'
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[{"id":"PVT_b"}]}}' "" false "$TODO_ITEMS"
run_meta 114 --status Blocked
assert "issue-meta: Blocked has no stand-in and keeps the message" '! grep -q updateProjectV2ItemFieldValue <<<"$CALLS" && grep -q "board Plain has no Status option Blocked, Status skipped" <<<"$OUT"'
write_meta "$TYPES" "$PRIO" "$BOARDS"
echo '{"data":{"addProjectV2ItemById":{"item":{"id":"PVTI_td","project":{"id":"PVT_b","title":"Plain","field":'"$TODO_FIELD"'}}}}}' > "$TMP_IM/add.json"
run_meta 115 --only-unset --status Backlog --type Bug
assert "issue-meta: a new issue lands in Todo" 'moved PVTI_td T_todo && ! grep -q "no Status option" <<<"$OUT"'
rm -f "$TMP_IM/add.json"
BOTH_FIELD='{"id":"F_st","options":[{"id":"T_todo","name":"Todo"},{"id":"S_bl","name":"Backlog"},{"id":"T_ip","name":"In Progress"},{"id":"S_doing","name":"Doing"}]}'
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false '{"id":"PVTI_on","project":{"id":"PVT_b","field":'"$BOTH_FIELD"'}}'
todo_parent Todo "$BOTH_FIELD"
run_meta 116 --status Doing
assert "issue-meta: the kit's own column wins where the board has both, and a parent in its Todo stays" 'moved PVTI_on S_doing && ! grep -q "itemId=PVTI_par" <<<"$CALLS" && grep -q "#116 set Status Doing$" <<<"$OUT"'
rm -f "$TMP_IM/parent-status.json"
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$TODO_ITEMS,"'{"id":"PVTI_kit","project":{"id":"PVT_a","field":'"$STATUS_FIELD"'}}' '{"id":"PVT_b"},{"id":"PVT_a"}'
run_meta 117 --status Doing
assert "issue-meta: of two boards the one with the kit's column still gets the card" 'moved PVTI_kit S_doing && ! moved PVTI_td T_ip'
run_meta 118 --status Dong
assert "issue-meta: a single word that is no column name stays a bad argument" '[ "$RC" -eq 2 ] && [ -z "$CALLS" ]'
assert "issue-meta: the refusal names what --status accepts" 'grep -q "must be Backlog, Next, Doing, Blocked, Done, Todo or a column name with a space in it" <<<"$OUT"'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-info"},{"name":"needs-triage"}' false "$TODO_ITEMS"
run_meta 119 --status Todo
assert "issue-meta: Todo cleans labels like Backlog, so needs-triage stays" '[ "$OUT" = "issue-meta: #119 set Status Todo, removed needs-info" ]'

echo ""
echo "=== ai-kit-issue-meta: the stand-in columns come from board.py ==="
META_BIN="$TMP_IM/renamed"
mkdir -p "$META_BIN/lib"
cp "$AIKIT/bin/ai-kit-issue-meta.sh" "$META_BIN/"
sed '/^STAND_IN = /{s/"Todo"/"To Sort"/g;s/"In Progress"/"Under Way"/;}' "$AIKIT/bin/lib/board.py" > "$META_BIN/lib/board.py"
NEW_FIELD='{"id":"F_td","options":[{"id":"N_sort","name":"To Sort"},{"id":"N_way","name":"Under Way"},{"id":"N_done","name":"Done"}]}'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-info"},{"name":"needs-triage"}' false '{"id":"PVTI_td","project":{"id":"PVT_b","field":'"$NEW_FIELD"'}}'
todo_parent "To Sort" "$NEW_FIELD"
run_meta 120 --status Doing
assert "issue-meta: another stand-in name moves the card and its parent" 'moved PVTI_td N_way && moved PVTI_par N_way'
run_meta 121 --status "Under Way"
assert "issue-meta: the stand-in name itself works like Doing" 'moved PVTI_par N_way && [ "$OUT" = "issue-meta: #121 set Status Under Way, parent #40 Doing, removed needs-info, needs-triage" ]'
run_meta 122 --status "To Sort"
assert "issue-meta: the stand-in of Backlog and Next cleans labels like Backlog" '[ "$OUT" = "issue-meta: #122 set Status To Sort, removed needs-info" ]'
META_BIN="" && rm -f "$TMP_IM/parent-status.json"

echo ""
echo "=== ai-kit-issue-meta: a child left behind by gh does not hold the output pipe ==="
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$ITEMS"
RC=0 T0=$SECONDS
OUT="$(cd "$TMP_IM" && STUB_ORPHAN=8 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 79 --status Next 2>&1 | cat)"
assert "issue-meta: returns before gh's leftover child exits" '[ $((SECONDS - T0)) -le 4 ] && echo "$OUT" | grep -q "#79 set Status Next"'

echo ""
echo "=== ai-kit-issue-meta: a hanging gh call is cut off ==="
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$ITEMS"
RC=0 T0=$SECONDS
OUT="$(cd "$TMP_IM" && AI_KIT_GH_TIMEOUT=1 STUB_SLEEP=30 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 78 --status Next 2>&1)" || RC=$?
assert "issue-meta: hanging gh call returns within the timeout plus a margin" '[ $((SECONDS - T0)) -le 5 ]'
assert "issue-meta: hanging gh call is reported as that step failing" '[ "$RC" -eq 0 ] && echo "$OUT" | grep -q "setting Status Next failed: gh timed out after 1s$"'

sed -i.bak 's/"issue":{"id":"I_new",/&"state":"CLOSED",/' "$TMP_IM/meta.json"
run_meta 80 --status Doing
assert "issue-meta: a closed issue is not moved to Doing and nothing else changes" '[ "$RC" -eq 0 ] && [ "$OUT" = "issue-meta: #80 is closed, not moved to Doing" ] && ! echo "$CALLS" | grep -q mutation'

echo ""
echo "=== ai-kit-issue-meta: --only-unset keeps what is set ==="
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"needs-info"}' false "$ITEMS"
run_meta 90 --only-unset --status Backlog --type Bug
assert "issue-meta: --only-unset fills an empty type, Priority and Status" 'echo "$CALLS" | grep -q "issues/90 -f type=Bug" && echo "$CALLS" | grep setIssueFieldValue | grep -q "optionId=O_m" && echo "$CALLS" | grep updateProjectV2ItemFieldValue | grep -q "optionId=S_bl"'
assert "issue-meta: --only-unset drops no label" '! echo "$CALLS" | grep -q "/labels"'
run_meta 91 --only-unset --status Backlog
assert "issue-meta: --only-unset without --type still sets Priority and Status" 'echo "$CALLS" | grep -q setIssueFieldValue && echo "$CALLS" | grep -q updateProjectV2ItemFieldValue && ! echo "$CALLS" | grep -q "type="'
SET_ITEMS='{"id":"PVTI_on","fieldValueByName":{"name":"Next"},"project":{"id":"PVT_b","field":'"$STATUS_FIELD"'}}'
write_meta "$TYPES" "$PRIO" "$BOARDS" '{"name":"High","field":{"name":"Priority"}}' false "$SET_ITEMS"
sed -i.bak 's/"issue":{"id":"I_new",/&"issueType":{"name":"Task"},/' "$TMP_IM/meta.json"
run_meta 92 --only-unset --status Backlog --type Bug
assert "issue-meta: --only-unset keeps a set type, Priority and Status" '! echo "$CALLS" | grep -qE "type=|setIssueFieldValue|updateProjectV2ItemFieldValue|/labels"'
assert "issue-meta: --only-unset says what it kept" 'echo "$OUT" | grep -q "kept type Task, kept Priority High, kept Status Next"'
run_meta 93 --status Backlog --type Bug
assert "issue-meta: without --only-unset type and Status are overwritten" 'echo "$CALLS" | grep -q "type=Bug" && echo "$CALLS" | grep -q updateProjectV2ItemFieldValue'

ONLY_VERY='{"id":"F_prio","name":"Priority","options":[{"id":"O_vh","name":"Very High"}]}'
write_meta "$TYPES" "$ONLY_VERY" "$BOARDS" '{"name":"P1"},{"name":"area-x"}'
run_meta 94 --only-unset --type Bug
assert "issue-meta: --only-unset keeps a P label when the field lacks its option" '! echo "$CALLS" | grep -q "/labels" && echo "$OUT" | grep -q "kept Priority High"'

echo ""
echo "=== ai-kit-issue-meta: a pinned board wins ==="
STATUS_FIELD_PIN='{"id":"F_pin","options":[{"id":"P_bl","name":"Backlog"},{"id":"P_doing","name":"Doing"}]}'
OLD_FIELD='{"id":"F_old","options":[{"id":"T_todo","name":"Todo"},{"id":"T_done","name":"Done"}]}'
OLD_ITEMS='{"id":"PVTI_old","project":{"id":"PVT_old","title":"Old board","url":"https://github.com/acme/demo/projects/2","field":'"$OLD_FIELD"'}}'
echo '{"data":{"repositoryOwner":{"projectV2":{"id":"PVT_pin","title":"Acme","url":"https://github.com/orgs/acme/projects/1"}}}}' > "$TMP_IM/pin.json"
echo '{"data":{"addProjectV2ItemById":{"item":{"id":"PVTI_pin","project":{"id":"PVT_pin","field":'"$STATUS_FIELD_PIN"'}}}}}' > "$TMP_IM/add.json"
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$OLD_ITEMS" '{"id":"PVT_old"}'
RC=0
OUT="$(cd "$TMP_IM" && AI_KIT_BOARD_URL=https://github.com/orgs/acme/projects/1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 100 --status Doing 2>&1)" || RC=$?
CALLS="$(cat "$TMP_IM/calls.log")"
assert "issue-meta: pin from AI_KIT_BOARD_URL is looked up by owner and number" 'echo "$CALLS" | grep "projectV2(number" | grep -q "login=acme -F number=1"'
assert "issue-meta: pinned board gets the card and its Status" 'echo "$CALLS" | grep "addProjectV2ItemById" | grep -q "projectId=PVT_pin" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "projectId=PVT_pin" | grep -q "optionId=P_doing"'
assert "issue-meta: pinned board leaves the issue's own board alone" '! echo "$CALLS" | grep -q "projectId=PVT_old" && echo "$OUT" | grep -q "#100 set board, Status Doing$"'
rm -f "$TMP_IM/calls.log"
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[]}}'
printf '{"branches":{"board_url":"https://github.com/users/acme/projects/3"}}\n' > "$TMP_IM/.ai-kit-setup"
run_meta 101 --status Doing
assert "issue-meta: pin from .ai-kit-setup works on a repo with no board items" 'echo "$CALLS" | grep "projectV2(number" | grep -q "login=acme -F number=3" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "projectId=PVT_pin" && ! echo "$OUT" | grep -q "no board"'
run_meta 105 --status Blocked
assert "issue-meta: pinned board without the column says to add it or change the pin" 'echo "$OUT" | grep -q "pinned board https://github.com/users/acme/projects/3 has no Status option Blocked; add the column or change the pin" && ! echo "$CALLS" | grep -q updateProjectV2ItemFieldValue'
run_meta https://github.com/other/repo/issues/5 --status Doing
assert "issue-meta: .ai-kit-setup pin is skipped for an issue of another repo" '! echo "$CALLS" | grep -q "projectV2(number" && ! echo "$CALLS" | grep -q "projectId=PVT_pin"'
assert "issue-meta: the other repo's marker is read over REST" 'echo "$CALLS" | grep -q "^api repos/other/repo/contents/.ai-kit-setup -H Accept: application/vnd.github.raw$"'
printf '{"branches":{"board_url":"https://github.com/orgs/other/projects/9"}}\n' > "$TMP_IM/remote-setup.json"
run_meta https://github.com/other/repo/issues/5 --status Doing
assert "issue-meta: an issue of another repo uses that repo's committed pin" 'echo "$CALLS" | grep "projectV2(number" | grep -q "login=other -F number=9" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "projectId=PVT_pin"'
rm -f "$TMP_IM/remote-setup.json"
run_meta 106 --status Doing
assert "issue-meta: an issue of the cwd repo makes no REST marker call" '! echo "$CALLS" | grep -q "contents/.ai-kit-setup"'
run_meta https://github.com/Acme/demo/issues/5 --status Doing
assert "issue-meta: .ai-kit-setup pin applies to an issue URL of the cwd repo" 'echo "$CALLS" | grep "projectV2(number" | grep -q "login=acme -F number=3"'
rm -f "$TMP_IM/calls.log"; touch "$TMP_IM/calls.log"
OUT="$(cd "$TMP_IM" && AI_KIT_BOARD_URL=https://github.com/orgs/acme/projects/1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" https://github.com/other/repo/issues/5 --status Doing 2>&1)" || true
CALLS="$(cat "$TMP_IM/calls.log")"
assert "issue-meta: AI_KIT_BOARD_URL pin still applies to another repo" 'echo "$CALLS" | grep "projectV2(number" | grep -q "login=acme -F number=1"'
rm -f "$TMP_IM/pin.json"
run_meta 102 --status Doing
assert "issue-meta: a pinned board that cannot be read is named and skipped" '[ "$RC" -eq 1 ] && echo "$OUT" | grep -q "pinned board https://github.com/users/acme/projects/3 not found, board and Status skipped: HTTP 404" && ! echo "$CALLS" | grep -q "addProjectV2ItemById\|updateProjectV2ItemFieldValue"'
rm -f "$TMP_IM/.ai-kit-setup" "$TMP_IM/add.json"

echo ""
echo "=== ai-kit-issue-meta: without a pin, the board with the asked column wins ==="
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$OLD_ITEMS" '{"id":"PVT_old"}'
echo '{"data":{"addProjectV2ItemById":{"item":{"id":"PVTI_b","project":{"id":"PVT_b","field":'"$STATUS_FIELD"'}}}}}' > "$TMP_IM/add.json"
run_meta 103 --status Doing
assert "issue-meta: own board without Doing loses to a board that may have it" 'echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep "projectId=PVT_b" | grep -q "optionId=S_doing" && ! echo "$OUT" | grep -q "Status skipped"'
write_meta "$TYPES" "$PRIO" '{"projectsV2":{"nodes":[]}}' "" false "$OLD_ITEMS" '{"id":"PVT_old"}'
run_meta 104 --status Doing
assert "issue-meta: skipped Status names the board and how to pin it" 'echo "$OUT" | grep -q "board Old board has no Status option Doing, Status skipped; pin the board with .branches.board_url in .ai-kit-setup or AI_KIT_BOARD_URL"'
rm -f "$TMP_IM/add.json"

echo ""
echo "=== ai-kit-issue-meta: --parent links the sub-issue ==="
write_meta "$TYPES" "$PRIO" "$BOARDS"
echo '{"data":{"repository":{"issue":{"labels":{"nodes":[]},"issueFieldValues":{"nodes":[]}}}}}' > "$TMP_IM/parent.json"
run_meta 105 --type Task --parent 40 --priority Low
assert "issue-meta: --parent links by the child's numeric id" '[ "$RC" -eq 0 ] && echo "$CALLS" | grep -q "api -X POST repos/{owner}/{repo}/issues/40/sub_issues -F sub_issue_id=9001$" && echo "$OUT" | grep -q "parent #40"'
run_meta https://github.com/acme/demo/issues/106 --type Task --parent https://github.com/acme/other/issues/7
assert "issue-meta: --parent URL links under that repo" 'echo "$CALLS" | grep -q "api -X POST repos/acme/other/issues/7/sub_issues -F sub_issue_id=9001$"'
run_meta acme/demo#109 --type Task --parent acme/other#7
assert "issue-meta: owner/repo#N works for the issue and --parent" '[ "$RC" -eq 0 ] && echo "$CALLS" | grep -q "api -X PATCH repos/acme/demo/issues/109 -f type=Task" && echo "$CALLS" | grep -q "api -X POST repos/acme/other/issues/7/sub_issues -F sub_issue_id=9001$" && echo "$CALLS" | grep "issueFieldValues" | grep -q "owner=acme -F name=other -F number=7"'
sed -i.bak 's#"issue":{"id":"I_new",#&"parent":{"url":"https://github.com/acme/demo/issues/40"},#' "$TMP_IM/meta.json"
run_meta 107 --type Task --parent 40
assert "issue-meta: already linked to that parent makes no link call" '[ "$RC" -eq 0 ] && ! echo "$CALLS" | grep -q sub_issues'
write_meta "$TYPES" "$PRIO" "$BOARDS"
RC=0
OUT="$(cd "$TMP_IM" && STUB_FAIL_LINK=1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 108 --type Task --parent 40 2>&1)" || RC=$?
assert "issue-meta: a failed link exits non-zero and says so" '[ "$RC" -eq 1 ] && echo "$OUT" | grep -q "linking #108 under #40 failed: HTTP 422: Validation Failed"'

echo ""
echo "=== ai-kit-issue-meta: --priority and --parent without --type ==="
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$ITEMS"
run_meta 120 --status Backlog --priority Low
assert "issue-meta: --priority without --type sets Priority and Status" '[ "$RC" -eq 0 ] && echo "$CALLS" | grep "setIssueFieldValue" | grep -q "optionId=O_l" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "optionId=S_bl" && ! echo "$CALLS" | grep -q "type=" && echo "$OUT" | grep -q "#120 set Priority Low, Status Backlog$"'
write_meta "$TYPES" "" "$BOARDS" "" false "$ITEMS"
run_meta 121 --status Backlog --priority Low
assert "issue-meta: no Priority field and no --type adds the P label" '[ "$RC" -eq 0 ] && echo "$CALLS" | grep -q "api -X POST repos/{owner}/{repo}/issues/121/labels -f labels\[\]=P3-low$" && echo "$OUT" | grep -q "no Priority field or no Low option" && echo "$CALLS" | grep "updateProjectV2ItemFieldValue" | grep -q "optionId=S_bl"'
write_meta "$TYPES" "$PRIO" "$BOARDS" "" false "$ITEMS"
run_meta 122 --status Next --parent 40
assert "issue-meta: --parent without --type links and sets no Priority" '[ "$RC" -eq 0 ] && echo "$CALLS" | grep -q "issues/40/sub_issues -F sub_issue_id=9001$" && ! echo "$CALLS" | grep -q "setIssueFieldValue\|type=" && echo "$OUT" | grep -q "parent #40"'

echo ""
echo "=== ai-kit-issue-meta: argument guards ==="
RC=0
OUT="$(cd "$TMP_IM" && STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 42 --type Feature --parent 40 2>&1)" || RC=$?
assert "issue-meta: --type Feature with --parent is refused" '[ "$RC" -eq 2 ] && echo "$OUT" | grep -q "a sub-issue is a Story, Task or Bug"'
RC=0
OUT="$(cd "$TMP_IM" && STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 42 --type Epic --parent 40 2>&1)" || RC=$?
assert "issue-meta: --type Epic with --parent is refused" '[ "$RC" -eq 2 ] && echo "$OUT" | grep -q "a sub-issue is a Story, Task or Bug"'
NOGIT=$(mktemp -d)
RC=0
OUT="$(cd "$NOGIT" && STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 42 --status Next 2>&1)" || RC=$?
assert "issue-meta: bare number outside a repo says how to fix it" '[ "$RC" -eq 2 ] && echo "$OUT" | grep -q "run inside the repo or pass the issue URL"'
rm -rf "$NOGIT"

echo ""
echo "=== ai-kit-issue-meta: API failure and bad args ==="
write_meta "$TYPES" "$PRIO" "$BOARDS"
RC_FAIL=0
OUT_FAIL="$(cd "$TMP_IM" && STUB_FAIL=1 STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" 49 --type Task 2>&1)" || RC_FAIL=$?
assert "issue-meta: API failure exits 0" '[ "$RC_FAIL" -eq 0 ]'
assert "issue-meta: API failure says so" 'echo "$OUT_FAIL" | grep -q "failed"'
assert "issue-meta: failure note carries gh's first stderr line" 'echo "$OUT_FAIL" | grep -q "failed.*: HTTP 403: Resource not accessible$"'

echo "not json" > "$TMP_IM/meta.json"
run_meta 50 --type Task
assert "issue-meta: unparsable reply exits 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: unparsable reply is not called not found" 'echo "$OUT" | grep -q "could not parse" && ! echo "$OUT" | grep -q "not found"'
write_meta "$TYPES" "$PRIO" "$BOARDS"

mv "$TMP_IM/stubs/gh" "$TMP_IM/gh.ok"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "$STUB_DATA/calls.log"\ncase "$*" in *issueTypes*) cat "$STUB_DATA/meta.json" ;; *) exit 1 ;; esac\n' > "$TMP_IM/stubs/gh"
chmod +x "$TMP_IM/stubs/gh"
run_meta 51 --type Feature --priority High
assert "issue-meta: write failures exit 0" '[ "$RC" -eq 0 ]'
assert "issue-meta: each failed write is reported" '[ "$(echo "$OUT" | grep -c "failed")" -eq 3 ]'
mv "$TMP_IM/gh.ok" "$TMP_IM/stubs/gh"

rm -f "$TMP_IM/calls.log"
for bad in "" "--type Task" "42" "42 --type Slice" "42 --type Task --priority P1" "42 --type Task --bogus" \
  "https://github.com/ac\$me/demo/issues/1 --type Task" "https://github.com/acme/demo/issues/45abc --type Task" \
  "42 --status Doing2" "42 --priority High" "42 --only-unset --type Task --priority High"; do
  RC_BAD=0
  # shellcheck disable=SC2086
  (cd "$TMP_IM" && STUB_DATA="$TMP_IM" PATH="$TMP_IM/stubs:$PATH" "$AIKIT/bin/ai-kit-issue-meta.sh" $bad >/dev/null 2>&1) || RC_BAD=$?
  assert "issue-meta: bad args '$bad' exit 2" '[ "$RC_BAD" -eq 2 ]'
done
assert "issue-meta: bad args make no gh call" '[ ! -s "$TMP_IM/calls.log" ]'

rm -rf "$TMP_IM"
print_summary_and_exit
