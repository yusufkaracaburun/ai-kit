#!/usr/bin/env bash
# ai-kit-issue-meta.sh: give one issue its type, Priority, board spot and board Status.
#
# Type: set when the repo offers issue types, else skipped; a user-owned repo gets none.
#   A repo without the Epic type gets Feature, one without Story gets Task. --type Feature is an alias of Epic.
# Priority: --priority, else (only with --type or --only-unset) the Priority the issue
#   already has is kept, else the --parent issue's Priority, else Medium. Set as
#   the Priority issue field; repos without that field get the P label instead.
# Board: the pinned board (AI_KIT_BOARD_URL, else .branches.board_url in the cwd repo's
#   .ai-kit-setup, or the committed one of the issue's own repo), else the project the issue is on, else the one most open issues of
#   the repo are on, else the only project linked to the repo; with --status, a board
#   known to lack that column is passed over. None found, skipped.
# Status: --status sets the card's Status column on that board, then removes labels
#   that clash with the column. Without --type only the card moves, plus an explicit
#   --priority and the --parent link. Doing also moves
#   the parent issue's card to Doing when it sits in Backlog or Next. A closed issue is
#   not moved to Doing. On a board without the kit's own column, Todo stands in for
#   Backlog and Next, and In Progress for Doing. Those two names and any other
#   option name with a space are accepted as they are.
# --only-unset: keeps the type and Status the issue already has, drops no label, and
#   gives an issue without a Priority one, with or without --type.
#
# --parent: links the issue as a sub-issue of that parent unless it already is.
#
# API failures print one line on stderr and exit 0, except a failed --parent link, or
#   --status with no board to put the card on: exit 1.
# Exits 2 on bad arguments.
#
# Usage (an issue is a number, a URL or owner/repo#N):
#   ai-kit-issue-meta.sh <issue-number|issue-url> --type Epic|Story|Task|Bug
#                        [--priority Urgent|High|Medium|Low] [--parent <issue>]
#                        [--status Backlog|Next|Doing|Blocked|Done] [--only-unset]
#   ai-kit-issue-meta.sh <issue-number|issue-url> --status Backlog|Next|Doing|Blocked|Done
#                        [--priority Urgent|High|Medium|Low] [--parent <issue>]
#
set -uo pipefail

usage() {
  cat <<USAGE
Usage: $0 <issue-number|issue-url> --type Epic|Story|Task|Bug [--priority Urgent|High|Medium|Low] [--parent <issue>] [--status <column>] [--only-unset]
       $0 <issue-number|issue-url> --status Backlog|Next|Doing|Blocked|Done [--priority <p>] [--parent <issue>]

  --type      Epic (epic, PRD; alias Feature), Story (deliverable piece), Task (subtask, chore, spike, idea), Bug (fault)
  --priority  explicit Priority; default with --type or --only-unset: keep the issue's own, else the parent's, else Medium
  --parent    PRD or epic issue: links the issue under it; with --type or --only-unset an issue without a Priority inherits the parent's
  --status    board column to move the card to; drops labels that clash with it. Without that column on the
              board, Todo stands in for Backlog and Next, In Progress for Doing. Quote a name with a space
  --only-unset  overwrite nothing: fill an empty type, Priority and Status
USAGE
}

bad() { echo "issue-meta: $1" >&2; usage >&2; exit 2; }
note() { echo "issue-meta: $1" >&2; }
ERR_FILE=$(mktemp)
trap 'command rm -f "$ERR_FILE"' EXIT
# Notes a failure with the first line of the last gh call's stderr.
fail() {
  local err
  err=$(head -n 1 "$ERR_FILE")
  note "$1${err:+: $err}"
}
# Every gh call runs in its own process group, killed as a whole after AI_KIT_GH_TIMEOUT seconds.
# The group is also killed once gh exits: a leftover child would hold the caller's output pipe open.
# perl, not timeout(1): macOS ships no coreutils.
gh() {
  # shellcheck disable=SC2016
  perl -e 'my $t = shift; my $p = fork // exit 1; if (!$p) { setpgrp(0, 0); exec @ARGV; exit 127 }
    $SIG{ALRM} = sub { kill "TERM", -$p; print STDERR "gh timed out after ${t}s\n"; exit 124 };
    alarm $t; waitpid $p, 0; my $rc = $? & 127 ? 128 + ($? & 127) : $? >> 8; kill "TERM", -$p; exit $rc' "${AI_KIT_GH_TIMEOUT:-30}" gh "$@"
}

# Sets REF_OWNER, REF_NAME, REF_NUM from a URL or owner/repo#N; a bare number uses gh's {owner}/{repo} of the cwd repo.
parse_ref() {
  local url_re='^https://github\.com/([A-Za-z0-9._-]+)/([A-Za-z0-9._-]+)/issues/([0-9]+)([/?#].*)?$'
  if [[ "$1" =~ $url_re ]]; then
    REF_OWNER="${BASH_REMATCH[1]}"; REF_NAME="${BASH_REMATCH[2]}"; REF_NUM="${BASH_REMATCH[3]}"
  elif [[ "$1" =~ ^([A-Za-z0-9._-]+)/([A-Za-z0-9._-]+)#([0-9]+)$ ]]; then
    REF_OWNER="${BASH_REMATCH[1]}"; REF_NAME="${BASH_REMATCH[2]}"; REF_NUM="${BASH_REMATCH[3]}"
  elif [[ "$1" =~ ^#?([0-9]+)$ ]]; then
    REF_OWNER='{owner}'; REF_NAME='{repo}'; REF_NUM="${BASH_REMATCH[1]}"
  else
    return 1
  fi
}

ISSUE="" TYPE="" PRIORITY="" PARENT="" STATUS="" ONLY_UNSET=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --type) TYPE="${2:-}"; shift 2 || shift ;;
    --priority) PRIORITY="${2:-}"; shift 2 || shift ;;
    --parent) PARENT="${2:-}"; shift 2 || shift ;;
    --status) STATUS="${2:-}"; shift 2 || shift ;;
    --only-unset) ONLY_UNSET=1; shift ;;
    -*) bad "unknown flag: $1" ;;
    *) [ -z "$ISSUE" ] || bad "one issue at a time"; ISSUE="$1"; shift ;;
  esac
done

[ -n "$ISSUE" ] || bad "missing issue"
[ -n "$TYPE$STATUS" ] || bad "need --type, --status or both"
[ "$TYPE" != Feature ] || TYPE=Epic
[ "$TYPE" != Epic ] || [ -z "$PARENT" ] || bad "an Epic (or Feature) has no parent; a sub-issue is a Story, Task or Bug"
case "$TYPE" in ""|Epic|Story|Task|Bug) ;; *) bad "--type must be Epic, Story, Task or Bug" ;; esac
case "$PRIORITY" in ""|Urgent|High|Medium|Low) ;; *) bad "--priority must be Urgent, High, Medium or Low" ;; esac
case "$STATUS" in
  ""|Backlog|Next|Doing|Blocked|Done|Todo) ;;
  -*) bad "--status needs a column name" ;;
  *" "*) ;;
  *) bad "--status must be Backlog, Next, Doing, Blocked, Done, Todo or a column name with a space in it" ;;
esac
[ -z "$ONLY_UNSET" ] || [ -z "$PRIORITY" ] || bad "--priority overwrites, drop --only-unset"
parse_ref "$ISSUE" || bad "not an issue number, owner/repo#N or URL: $ISSUE"
OWNER="$REF_OWNER" NAME="$REF_NAME" NUM="$REF_NUM"
[ "$OWNER" != '{owner}' ] || git rev-parse --git-dir >/dev/null 2>&1 || bad "$ISSUE is a bare number outside a git repo: run inside the repo or pass the issue URL"
if [ -n "$PARENT" ]; then
  parse_ref "$PARENT" || bad "not an issue number, owner/repo#N or URL: $PARENT"
  [ "$REF_OWNER" != '{owner}' ] || { REF_OWNER="$OWNER"; REF_NAME="$NAME"; }
fi

# Bare forms first: the label writer takes the last match, so new labels stay suffixed.
P_LABELS="P0=Urgent P1=High P2=Medium P3=Low P0-critical=Urgent P1-high=High P2-medium=Medium P3-low=Low"

# Prints the id paired with exactly name $1 in list $2: pairs split by \x1e, name and id by \x1f.
option_id() {
  local pair pairs
  IFS=$'\x1e' read -ra pairs <<<"$2"
  for pair in ${pairs[@]+"${pairs[@]}"}; do
    [ "${pair%%$'\x1f'*}" = "$1" ] && { echo "${pair#*$'\x1f'}"; return; }
  done
}

# Prints "itemId|statusFieldId|current Status|options|board title" (options in option_id format) for the issue's card on $PROJECT_ID, read from
# the META reply's issue.projectItems or an addProjectV2ItemById reply in $1.
status_item() {
  ITEM_JSON="$1" PROJECT_ID="$PROJECT_ID" python3 -c '
import json, os
data = json.loads(os.environ["ITEM_JSON"]).get("data") or {}
issue = (data.get("repository") or {}).get("issue") or {}
items = ((issue.get("projectItems") or {}).get("nodes") or []) + [(data.get("addProjectV2ItemById") or {}).get("item")]
for item in items:
    project = (item or {}).get("project") or {}
    if project.get("id") == os.environ["PROJECT_ID"]:
        field = project.get("field") or {}
        print("|".join([item.get("id", ""), field.get("id", ""), (item.get("fieldValueByName") or {}).get("name") or "", "\x1e".join(o["name"] + "\x1f" + o["id"] for o in field.get("options") or []), project.get("title") or ""]))
        break
' 2>/dev/null
}

# Prints "<Priority> field|label" for data.repository.issue in $1: the field value, else the P label.
priority_of() {
  ISSUE_JSON="$1" P_LABELS="$P_LABELS" python3 -c '
import json, os
issue = ((json.loads(os.environ["ISSUE_JSON"]).get("data") or {}).get("repository") or {}).get("issue") or {}
for v in (issue.get("issueFieldValues") or {}).get("nodes") or []:
    if (v.get("field") or {}).get("name") == "Priority":
        print(v.get("name"), "field"); raise SystemExit
labels = dict(p.split("=") for p in os.environ["P_LABELS"].split())
for l in (issue.get("labels") or {}).get("nodes") or []:
    if l.get("name") in labels:
        print(labels[l["name"]], "label"); raise SystemExit
' 2>/dev/null
}

ISSUE_PRIORITY_FIELDS='labels(first:100){nodes{name} pageInfo{hasNextPage}} issueFieldValues(first:10){nodes{... on IssueFieldSingleSelectValue{name field{... on IssueFieldSingleSelect{name}}}}}'
ITEM_FIELDS='id fieldValueByName(name:"Status"){... on ProjectV2ItemFieldSingleSelectValue{name}} project{id title field(name:"Status"){... on ProjectV2SingleSelectField{id options{id name}}}}'
BOARD_FIELDS='id field(name:"Status"){... on ProjectV2SingleSelectField{options{name}}}'
# shellcheck disable=SC2016
META_QUERY='query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){owner{__typename} issueTypes(first:20){nodes{id name}} issueFields(first:20){nodes{... on IssueFieldSingleSelect{id name options{id name}}}} issues(states:OPEN,first:50,orderBy:{field:CREATED_AT,direction:DESC}){nodes{projectsV2(first:10){nodes{id}}}} projectsV2(first:2){nodes{'"$BOARD_FIELDS"'}} issue(number:$number){id databaseId url state parent{url} issueType{name} '"$ISSUE_PRIORITY_FIELDS"' projectItems(first:10){nodes{'"$ITEM_FIELDS"'}} projectsV2(first:10){nodes{'"$BOARD_FIELDS"'}}}}}'
if ! command -v python3 >/dev/null 2>&1; then
  note "python3 not found, nothing set"
  exit 0
fi
# True when the issue belongs to the cwd repo (origin remote), whose .ai-kit-setup pin applies.
in_cwd_repo() {
  [ "$OWNER" = '{owner}' ] && return
  local origin
  origin=$(git remote get-url origin 2>/dev/null | sed -E 's#\.git$##; s#/$##' | tr '[:upper:]' '[:lower:]')
  case "$origin" in
    *github.com[:/]"$(printf %s "$OWNER/$NAME" | tr '[:upper:]' '[:lower:]')") return 0 ;;
    *) return 1 ;;
  esac
}
PIN_URL="${AI_KIT_BOARD_URL:-}" PIN_ID=""
READ_PIN='import json, sys; print((json.load(sys.stdin).get("branches") or {}).get("board_url") or "")'
if [ -n "$PIN_URL" ]; then
  :
elif in_cwd_repo; then
  TOP=$(git rev-parse --show-toplevel 2>/dev/null) && [ -f "$TOP/.ai-kit-setup" ] &&
    PIN_URL=$(python3 -c "$READ_PIN" <"$TOP/.ai-kit-setup" 2>/dev/null)
else
  # The issue's own repo commits its .ai-kit-setup; a repo without one has no pin.
  PIN_URL=$(gh api "repos/$OWNER/$NAME/contents/.ai-kit-setup" -H "Accept: application/vnd.github.raw" 2>/dev/null | python3 -c "$READ_PIN" 2>/dev/null)
fi
if [ -z "$PIN_URL" ]; then
  :
elif [[ ! "$PIN_URL" =~ ^https://github\.com/(orgs|users)/([A-Za-z0-9._-]+)/projects/([0-9]+)/?$ ]]; then
  note "board pin $PIN_URL is not a project URL, pin ignored"
  PIN_URL=""
else
  # shellcheck disable=SC2016
  PIN_QUERY='query($login:String!,$number:Int!){repositoryOwner(login:$login){... on ProjectV2Owner{projectV2(number:$number){id}}}}'
  PIN_JSON=$(gh api graphql -F login="${BASH_REMATCH[2]}" -F number="${BASH_REMATCH[3]}" -f query="$PIN_QUERY" 2>"$ERR_FILE") &&
    PIN_ID=$(PIN_JSON="$PIN_JSON" python3 -c 'import json, os; print((((json.loads(os.environ["PIN_JSON"]).get("data") or {}).get("repositoryOwner") or {}).get("projectV2") or {}).get("id") or "")' 2>/dev/null)
  PIN_ERR=$(head -n 1 "$ERR_FILE")
fi
if ! META_JSON=$(gh api graphql -F owner="$OWNER" -F name="$NAME" -F number="$NUM" -f query="$META_QUERY" 2>"$ERR_FILE"); then
  fail "reading #$NUM failed, nothing set"
  exit 0
fi
# projectItems hides cards on a board of another owner (org board, user repo); projectsV2 lists every board.
# shortcut: board = most common project over the 50 newest open issues; page if repos outgrow that.
if ! PARSED=$(META_JSON="$META_JSON" TYPE="$TYPE" STATUS="$STATUS" PIN_ID="$PIN_ID" LIB="$(dirname "$0")/lib" python3 -B -c '
import json, os, sys
sys.path.insert(0, os.environ["LIB"])
from board import STAND_IN, choose_board, kit_name
repo = (json.loads(os.environ["META_JSON"]).get("data") or {}).get("repository") or {}
nodes = lambda o, k: ((o or {}).get(k) or {}).get("nodes") or []
wanted = os.environ["TYPE"]
names = [t.get("name") for t in nodes(repo, "issueTypes")]
repo_type = next((t for t in (wanted, {"Epic": "Feature", "Story": "Task"}.get(wanted)) if t in names), "") if wanted else ""
field = next((f for f in nodes(repo, "issueFields") if f.get("name") == "Priority"), {})
options = "\x1e".join(o["name"] + "\x1f" + o["id"] for o in field.get("options") or [])
own = [p["id"] for p in nodes(repo.get("issue"), "projectsV2") if p]
board = os.environ["PIN_ID"] or choose_board(repo, repo.get("issue"), os.environ["STATUS"])
issue = repo.get("issue") or {}
print("|".join([issue.get("id", ""), repo_type, field.get("id", ""), options, board, "1" if board in own else "", (issue.get("issueType") or {}).get("name") or "", str(issue.get("databaseId") or ""), issue.get("url") or "", (issue.get("parent") or {}).get("url") or "", (repo.get("owner") or {}).get("__typename") or "", issue.get("state") or "", STAND_IN.get(os.environ["STATUS"], ""), kit_name(os.environ["STATUS"]), STAND_IN["Backlog"], STAND_IN["Doing"]]))
' 2>/dev/null); then
  note "could not parse gh's reply for #$NUM, nothing set"
  exit 0
fi
IFS='|' read -r ISSUE_ID REPO_TYPE FIELD_ID OPTIONS PROJECT_ID ON_BOARD OWN_TYPE ISSUE_DB_ID ISSUE_URL OWN_PARENT OWNER_KIND ISSUE_STATE STAND_IN KIT_STATUS BACKLOG_STAND_IN DOING_STAND_IN <<<"$PARSED"
if [ -z "${ISSUE_ID:-}" ]; then
  note "#$NUM not found, nothing set"
  exit 0
fi
if [ "$KIT_STATUS" = Doing ] && [ "$ISSUE_STATE" = CLOSED ]; then
  note "#$NUM is closed, not moved to $STATUS"
  [ -n "$TYPE$PRIORITY$PARENT" ] || exit 0
  STATUS=""
fi

DONE=() ADD_LABEL="" CLASH=""
if [ -z "$TYPE" ]; then
  :
elif [ -n "$ONLY_UNSET" ] && [ -n "$OWN_TYPE" ]; then
  DONE+=("kept type $OWN_TYPE")
elif [ "$OWNER_KIND" = User ]; then
  REPO_PATH="${ISSUE_URL#https://github.com/}"
  note "${REPO_PATH%/issues/*} is user-owned, issue types do not apply; type not set"
elif [ -n "$REPO_TYPE" ]; then
  [ "$REPO_TYPE" = "$TYPE" ] || note "no $TYPE type in this repo, using $REPO_TYPE"
  TYPE="$REPO_TYPE"
  if gh api -X PATCH "repos/$OWNER/$NAME/issues/$NUM" -f type="$TYPE" >/dev/null 2>"$ERR_FILE"; then
    DONE+=("type $TYPE")
  else
    fail "setting type $TYPE failed"
  fi
else
  note "no issue types in this repo, type skipped"
fi

KEEP_PRIORITY=""
if [ -n "$TYPE$ONLY_UNSET" ] && [ -z "$PRIORITY" ]; then
  read -r OWN_PRIORITY OWN_SOURCE <<<"$(priority_of "$META_JSON")"
  if [ "${OWN_SOURCE:-}" = field ] || [ -z "$FIELD_ID" ]; then
    KEEP_PRIORITY="${OWN_PRIORITY:-}"
  else
    PRIORITY="${OWN_PRIORITY:-}"
  fi
  if [ -z "$KEEP_PRIORITY$PRIORITY" ] && [ -n "$PARENT" ]; then
    # shellcheck disable=SC2016
    PARENT_QUERY='query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){issue(number:$number){'"$ISSUE_PRIORITY_FIELDS"'}}}'
    if PARENT_JSON=$(gh api graphql -F owner="$REF_OWNER" -F name="$REF_NAME" -F number="$REF_NUM" -f query="$PARENT_QUERY" 2>"$ERR_FILE"); then
      PRIORITY=$(priority_of "$PARENT_JSON")
      PRIORITY="${PRIORITY%% *}"
    else
      fail "parent $PARENT lookup failed, Priority defaults to Medium"
    fi
  fi
  PRIORITY="${PRIORITY:-Medium}"
fi

OPTION_ID=$(option_id "$PRIORITY" "$OPTIONS")
[ -z "$ONLY_UNSET" ] || [ -n "$OPTION_ID" ] || KEEP_PRIORITY="${OWN_PRIORITY:-}"
if [ -z "$TYPE$ONLY_UNSET$PRIORITY" ]; then
  :
elif [ -n "$KEEP_PRIORITY" ]; then
  DONE+=("kept Priority $KEEP_PRIORITY")
elif [ -n "$FIELD_ID" ] && [ -n "$OPTION_ID" ]; then
  # shellcheck disable=SC2016
  SET_QUERY='mutation($issueId:ID!,$fieldId:ID!,$optionId:ID!){setIssueFieldValue(input:{issueId:$issueId,issueFields:[{fieldId:$fieldId,singleSelectOptionId:$optionId}]}){clientMutationId}}'
  if gh api graphql -f issueId="$ISSUE_ID" -f fieldId="$FIELD_ID" -f optionId="$OPTION_ID" -f query="$SET_QUERY" >/dev/null 2>"$ERR_FILE"; then
    DONE+=("Priority $PRIORITY")
  else
    fail "setting Priority $PRIORITY failed"
  fi
else
  ADD_LABEL=P3-low
  for pair in $P_LABELS; do
    [ "${pair#*=}" = "$PRIORITY" ] && ADD_LABEL="${pair%%=*}"
  done
  note "no Priority field or no $PRIORITY option, adding label $ADD_LABEL instead"
fi

LINK_FAILED=""
if [ -n "$PARENT" ]; then
  if [ "$REF_OWNER" = '{owner}' ]; then
    WANT_PARENT="${ISSUE_URL%/*}/$REF_NUM"
  else
    WANT_PARENT="https://github.com/$REF_OWNER/$REF_NAME/issues/$REF_NUM"
  fi
  if [ "$(printf %s "$OWN_PARENT" | tr '[:upper:]' '[:lower:]')" = "$(printf %s "$WANT_PARENT" | tr '[:upper:]' '[:lower:]')" ]; then
    :
  elif gh api -X POST "repos/$REF_OWNER/$REF_NAME/issues/$REF_NUM/sub_issues" -F sub_issue_id="$ISSUE_DB_ID" >/dev/null 2>"$ERR_FILE"; then
    DONE+=("parent #$REF_NUM")
  else
    fail "linking #$NUM under #$REF_NUM failed"
    LINK_FAILED=1
  fi
fi

# shellcheck disable=SC2016
PARENT_STATUS_QUERY='query($owner:String!,$name:String!,$number:Int!){repository(owner:$owner,name:$name){issue(number:$number){parent{number projectItems(first:10){nodes{'"$ITEM_FIELDS"'}}}}}}'
# Moves the parent's card on $PROJECT_ID to Doing when it sits in Backlog or Next, or in the column that stands in for Backlog.
# shortcut: a parent card hidden from projectItems (board of another owner) is left alone; add it via addProjectV2ItemById if that bites.
parent_to_doing() {
  local json parent num item field status options option
  if ! json=$(gh api graphql -F owner="$OWNER" -F name="$NAME" -F number="$NUM" -f query="$PARENT_STATUS_QUERY" 2>"$ERR_FILE"); then
    fail "parent lookup failed, parent left alone"
    return
  fi
  parent=$(PARENT_JSON="$json" python3 -c '
import json, os
issue = ((json.loads(os.environ["PARENT_JSON"]).get("data") or {}).get("repository") or {}).get("issue") or {}
parent = issue.get("parent")
if parent:
    print(parent.get("number"), json.dumps({"data": {"repository": {"issue": parent}}}))
' 2>/dev/null) || { note "could not parse the parent lookup, parent left alone"; return; }
  [ -n "$parent" ] || return
  num="${parent%% *}"
  IFS='|' read -r item field status options <<<"$(status_item "${parent#* }")"
  case "${status:-}" in
    Backlog|Next) ;;
    "$BACKLOG_STAND_IN") [ -z "$(option_id Backlog "$options")" ] || return ;;
    *) return ;;
  esac
  option=$(option_id Doing "$options")
  [ -n "$option" ] || option=$(option_id "$DOING_STAND_IN" "$options")
  [ -n "$option" ] || return
  if gh api graphql -f projectId="$PROJECT_ID" -f itemId="$item" -f fieldId="$field" -f optionId="$option" -f query="$STATUS_QUERY" >/dev/null 2>"$ERR_FILE"; then
    DONE+=("parent #$num Doing")
  else
    fail "moving parent #$num to Doing failed"
  fi
}

NO_BOARD=""
if [ -n "$PIN_URL" ] && [ -z "$PIN_ID" ]; then
  note "pinned board $PIN_URL not found, board${STATUS:+ and Status} skipped${PIN_ERR:+: $PIN_ERR}"
  NO_BOARD=1
elif [ -n "$PROJECT_ID" ]; then
  IFS='|' read -r ITEM_ID STATUS_FIELD_ID OWN_STATUS STATUS_OPTIONS BOARD_TITLE <<<"$(status_item "$META_JSON")"
  if [ -z "${ITEM_ID:-}" ]; then
    # Already on the board but hidden from projectItems: the add returns the existing card.
    # shellcheck disable=SC2016
    ADD_QUERY='mutation($projectId:ID!,$contentId:ID!){addProjectV2ItemById(input:{projectId:$projectId,contentId:$contentId}){item{'"$ITEM_FIELDS"'}}}'
    if ADD_JSON=$(gh api graphql -f projectId="$PROJECT_ID" -f contentId="$ISSUE_ID" -f query="$ADD_QUERY" 2>"$ERR_FILE"); then
      [ -n "$ON_BOARD" ] || DONE+=("board")
      IFS='|' read -r ITEM_ID STATUS_FIELD_ID OWN_STATUS STATUS_OPTIONS BOARD_TITLE <<<"$(status_item "$ADD_JSON")"
    else
      ADD_STEP="adding to board"
      [ -z "$ON_BOARD" ] || ADD_STEP="reading the board card"
      fail "$ADD_STEP failed${STATUS:+, Status skipped}"
      NO_BOARD=1
    fi
  fi
  [ -z "$ONLY_UNSET" ] || [ -z "${OWN_STATUS:-}" ] || { DONE+=("kept Status $OWN_STATUS"); STATUS=""; }
  STATUS_OPTION=$(option_id "$STATUS" "${STATUS_OPTIONS:-}")
  if [ -n "$STATUS_OPTION" ] || [ -z "$STAND_IN" ]; then
    STAND_IN=""
  else
    STATUS_OPTION=$(option_id "$STAND_IN" "${STATUS_OPTIONS:-}")
  fi
  if [ -z "$STATUS" ] || [ -z "${ITEM_ID:-}" ]; then
    :
  elif [ -n "$PIN_ID" ] && { [ -z "${STATUS_FIELD_ID:-}" ] || [ -z "$STATUS_OPTION" ]; }; then
    note "pinned board $PIN_URL has no Status option $STATUS; add the column or change the pin"
  elif [ -z "${STATUS_FIELD_ID:-}" ] || [ -z "$STATUS_OPTION" ]; then
    note "board ${BOARD_TITLE:-$PROJECT_ID} has no Status option $STATUS, Status skipped; pin the board with .branches.board_url in .ai-kit-setup or AI_KIT_BOARD_URL"
  else
    # shellcheck disable=SC2016
    STATUS_QUERY='mutation($projectId:ID!,$itemId:ID!,$fieldId:ID!,$optionId:String!){updateProjectV2ItemFieldValue(input:{projectId:$projectId,itemId:$itemId,fieldId:$fieldId,value:{singleSelectOptionId:$optionId}}){clientMutationId}}'
    if gh api graphql -f projectId="$PROJECT_ID" -f itemId="$ITEM_ID" -f fieldId="$STATUS_FIELD_ID" -f optionId="$STATUS_OPTION" -f query="$STATUS_QUERY" >/dev/null 2>"$ERR_FILE"; then
      DONE+=("Status $STATUS${STAND_IN:+ ($STAND_IN on this board)}")
      [ "$KIT_STATUS" != Doing ] || parent_to_doing
      # Column is where the work is, label who picks it up; these labels contradict the column.
      [ -n "$ONLY_UNSET" ] || case "$KIT_STATUS" in
        Backlog) CLASH="needs-info status:in-progress" ;;
        Next|Done) CLASH="needs-triage needs-info status:in-progress" ;;
        Doing) CLASH="needs-triage needs-info" ;;
        Blocked) CLASH="status:in-progress" ;;
      esac
    else
      fail "setting Status $STATUS failed"
    fi
  fi
else
  note "no board found on the open issues, board${STATUS:+ and Status} skipped"
  NO_BOARD=1
fi

if [ -n "$ADD_LABEL$CLASH" ]; then
  DROP=" $CLASH "
  if [ -n "$ADD_LABEL" ]; then
    for pair in $P_LABELS; do DROP="$DROP${pair%%=*} "; done
  fi
  # shortcut: a label added between this read and the write is dropped; a narrow window, use per-label DELETE if it bites.
  REMOVED=() LABEL_ARGS=()
  # Exits 1 unless the full label list was read; a PUT on a partial list would drop labels.
  if OWN_LABELS=$(META_JSON="$META_JSON" python3 -c '
import json, os
labels = ((((json.loads(os.environ["META_JSON"]).get("data") or {}).get("repository") or {}).get("issue") or {}).get("labels") or {})
if (labels.get("pageInfo") or {}).get("hasNextPage") is not False:
    raise SystemExit(1)
for l in labels.get("nodes") or []:
    print(l.get("name"))
' 2>/dev/null); then
    while IFS= read -r l; do
      [ -n "$l" ] && [ "$l" != "$ADD_LABEL" ] || continue
      case "$DROP" in
        *" $l "*) REMOVED+=("$l") ;;
        *) LABEL_ARGS+=(-f "labels[]=$l") ;;
      esac
    done <<<"$OWN_LABELS"
  else
    LEFT="${ADD_LABEL:+any old P label}"
    [ -z "$CLASH" ] || LEFT="${LEFT:+$LEFT and }labels clashing with $STATUS"
    note "could not read all labels, $LEFT left"
  fi
  METHOD=""
  if [ ${#REMOVED[@]} -gt 0 ]; then
    METHOD=PUT
    [ -z "$ADD_LABEL" ] || LABEL_ARGS+=(-f "labels[]=$ADD_LABEL")
    # PUT needs a non-empty list; DELETE clears them all in one write.
    [ ${#LABEL_ARGS[@]} -gt 0 ] || METHOD=DELETE
  elif [ -n "$ADD_LABEL" ]; then
    METHOD=POST LABEL_ARGS=(-f "labels[]=$ADD_LABEL")
  fi
  # The issues API creates a missing label with a default grey; an existing label keeps its own.
  if [ -n "$ADD_LABEL" ] && SPEC=$(python3 -c '
import json, sys
spec = {l["name"]: l for l in json.load(open(sys.argv[1]))}[sys.argv[2]]
print(spec["color"]); print(spec["description"])' "$(dirname "$0")/../context/templates/github/labels.json" "$ADD_LABEL" 2>/dev/null); then
    gh api -X POST "repos/$OWNER/$NAME/labels" -f name="$ADD_LABEL" -f color="${SPEC%%$'\n'*}" \
      -f description="${SPEC#*$'\n'}" >/dev/null 2>&1
  fi
  if [ -z "$METHOD" ]; then
    :
  elif gh api -X "$METHOD" "repos/$OWNER/$NAME/issues/$NUM/labels" ${LABEL_ARGS[@]+"${LABEL_ARGS[@]}"} >/dev/null 2>"$ERR_FILE"; then
    [ -z "$ADD_LABEL" ] || DONE+=("label $ADD_LABEL")
    if [ ${#REMOVED[@]} -gt 0 ]; then
      REMOVED_LIST=$(printf ', %s' "${REMOVED[@]}")
      DONE+=("removed ${REMOVED_LIST#, }")
    fi
  else
    fail "writing labels failed"
  fi
fi

if [ ${#DONE[@]} -gt 0 ]; then
  SUMMARY=$(printf ', %s' "${DONE[@]}")
  echo "issue-meta: #$NUM set ${SUMMARY#, }"
fi
[ -z "$LINK_FAILED" ] || exit 1
[ -z "$STATUS" ] || [ -z "$NO_BOARD" ] || exit 1
exit 0
