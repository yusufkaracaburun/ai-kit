#!/usr/bin/env bash
# Install ai-kit's GitHub workflow hygiene into a target project:
#
#   1. Copy ISSUE_TEMPLATE/ (epic, story, task, bug, spike, idea .md + config.yml) into
#      TARGET/.github/ISSUE_TEMPLATE/ — Dutch by default, English via --lang en.
#   2. Copy workflows (dor-dod-enforcement.yml + auto-promote-ready.yml) into
#      TARGET/.github/workflows/. Both verbatim from the portal app — battle-tested
#      DoR/DoD enforcement + auto-promote Backlog to Next on project boards.
#      Plus gitleaks.yml — the secrets gate ai-kit-secrets-gate.sh checks for.
#      A Laravel repo also gets quality-gate.yml (Pest arch + Larastan) with one
#      baseline per tool; branch protection then requires the quality-gate check.
#   3. Bulk-create labels (P0-P3 priorities, epic/* placeholders, area/*
#      categories, status:in-progress, triage roles) via `gh label create`
#      — idempotent. Repos with a board skip P0-P3 and status:in-progress.
#   4. Detect existing GitHub Project for the repo owner (user or org); if found,
#      resolve PROJECT_NUMBER / STATUS_FIELD_ID / the Next option ID via
#      `gh api graphql`, substitute the AI_KIT_* placeholders in
#      auto-promote-ready.yml and config.yml, and pin the board URL in
#      .ai-kit-setup (.branches.board_url) when that key is unset. If no board,
#      print the manual setup steps; config.yml then gets no board link.
#   5. Scaffold .github/PULL_REQUEST_TEMPLATE.md from the canonical template
#      (only when missing at all three GitHub-honored paths).
#   6. Apply branch protection on the default branch via `gh api PUT`;
#      on 403, print the manual checklist (drift = warn, never break).
#
# Idempotent: existing files are NEVER overwritten (`--force` opt-in available).
# Silent skip when target has no `gh remote` matching github.com.
#
# Usage:
#   setup-gh-workflow.sh /path/to/project              # Dutch, detect-only
#   setup-gh-workflow.sh /path/to/project --lang en    # English templates
#   setup-gh-workflow.sh /path/to/project --force      # overwrite existing files
#   setup-gh-workflow.sh /path/to/project --dry-run    # print actions, change nothing
#   setup-gh-workflow.sh /path/to/project --no-labels  # skip label creation
#   setup-gh-workflow.sh /path/to/project --no-project # skip project board detection
#   setup-gh-workflow.sh /path/to/project --quiet      # only errors

set -euo pipefail

SCRIPT_BIN="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib/ai-kit-root.sh
source "$SCRIPT_BIN/lib/ai-kit-root.sh"
AIKIT="$(resolve_ai_kit_root "$SCRIPT_BIN")"

LANG_VARIANT="nl"
FORCE=false
DRY_RUN=false
SKIP_LABELS=false
SKIP_PROJECT=false
SKIP_PROTECTION=false
SKIP_PR_TEMPLATE=false
QUIET=false
TARGET=""

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      sed -n '1,30p' "$0"
      exit 0
      ;;
    --lang=*)       LANG_VARIANT="${1#*=}"; shift ;;
    --lang)         LANG_VARIANT="$2"; shift 2 ;;
    --force)        FORCE=true; shift ;;
    --dry-run)      DRY_RUN=true; shift ;;
    --no-labels)    SKIP_LABELS=true; shift ;;
    --no-project)   SKIP_PROJECT=true; shift ;;
    --no-protection) SKIP_PROTECTION=true; shift ;;
    --no-pr-template) SKIP_PR_TEMPLATE=true; shift ;;
    --quiet)        QUIET=true; shift ;;
    -*)             echo "Unknown flag: $1" >&2; exit 2 ;;
    *)
      if [ -n "$TARGET" ]; then echo "Unexpected arg: $1" >&2; exit 2; fi
      TARGET="$1"; shift
      ;;
  esac
done

if [ -z "$TARGET" ]; then
  echo "Usage: $0 /path/to/project [--lang en] [--force] [--dry-run] [--no-labels] [--no-project] [--no-protection] [--no-pr-template] [--quiet]" >&2
  exit 1
fi
TARGET="$(cd "$TARGET" && pwd)"

case "$LANG_VARIANT" in
  nl|en) ;;
  *) echo "Invalid --lang: $LANG_VARIANT (expected nl|en)" >&2; exit 2 ;;
esac

log() { [ "$QUIET" = true ] || echo "$*"; }
run() {
  if [ "$DRY_RUN" = true ]; then
    log "  [dry-run] $*"
  else
    "$@"
  fi
}

# ----------------------------------------------------------------------------
# 1. Detect GitHub remote — silent skip if not GitHub-hosted.
# ----------------------------------------------------------------------------
detect_gh_remote() {
  local target="$1"
  if [ ! -d "$target/.git" ] && ! git -C "$target" rev-parse --git-dir >/dev/null 2>&1; then
    return 1
  fi
  local remote_url
  remote_url="$(git -C "$target" remote get-url origin 2>/dev/null || true)"
  [ -z "$remote_url" ] && return 1
  case "$remote_url" in
    *github.com*) echo "$remote_url"; return 0 ;;
    *) return 1 ;;
  esac
}

GH_REMOTE_URL="$(detect_gh_remote "$TARGET" || true)"
if [ -z "$GH_REMOTE_URL" ]; then
  log "setup-gh-workflow: no GitHub remote detected at $TARGET — skipping."
  exit 0
fi

# Parse owner/repo from the remote URL — supports SSH + HTTPS forms.
OWNER_REPO="$(printf '%s' "$GH_REMOTE_URL" | sed -E 's#.*github\.com[:/]([^/]+/[^/]+)(\.git)?$#\1#' | sed 's/\.git$//')"
OWNER="${OWNER_REPO%/*}"
REPO="${OWNER_REPO#*/}"
log "setup-gh-workflow: target=$TARGET remote=$OWNER/$REPO lang=$LANG_VARIANT"

# ----------------------------------------------------------------------------
# 2. Copy ISSUE_TEMPLATE/ — Dutch by default, English via --lang en.
# ----------------------------------------------------------------------------
TEMPLATE_DIR="$AIKIT/context/templates/github"
[ -d "$TEMPLATE_DIR" ] || { echo "Templates missing: $TEMPLATE_DIR" >&2; exit 1; }

mkdir -p "$TARGET/.github/ISSUE_TEMPLATE" "$TARGET/.github/workflows" "$TARGET/.github/scripts"

copy_template() {
  local src="$1" dst="$2"
  if [ -f "$dst" ] && [ "$FORCE" = false ]; then
    log "  skip (exists): ${dst#"$TARGET"/}"
    return 0
  fi
  if [ "$DRY_RUN" = true ]; then
    log "  [dry-run] copy ${src#"$AIKIT"/} → ${dst#"$TARGET"/}"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  command cp -f "$src" "$dst"
  log "  wrote ${dst#"$TARGET"/}"
}

TEMPLATE_SUFFIX=""
[ "$LANG_VARIANT" = nl ] || TEMPLATE_SUFFIX=".$LANG_VARIANT"
if [ -f "$TARGET/.github/ISSUE_TEMPLATE/feature.md" ]; then
  log "  feature.md found: story.md replaces it, rename or remove feature.md yourself"
fi
for type in epic story task bug spike idea; do
  copy_template "$TEMPLATE_DIR/ISSUE_TEMPLATE/$type$TEMPLATE_SUFFIX.md" "$TARGET/.github/ISSUE_TEMPLATE/$type.md"
done

# config.yml carries placeholder AI_KIT_PROJECT_BOARD_URL until step 5 fills it or drops the board link.
copy_template "$TEMPLATE_DIR/ISSUE_TEMPLATE/config.yml" "$TARGET/.github/ISSUE_TEMPLATE/config.yml"

# ----------------------------------------------------------------------------
# 3. Copy workflows. dor-dod-enforcement.yml is verbatim; auto-promote-ready.yml
#    needs placeholder substitution after project-board detection.
# ----------------------------------------------------------------------------
copy_template "$TEMPLATE_DIR/workflows/dor-dod-enforcement.yml" "$TARGET/.github/workflows/dor-dod-enforcement.yml"
copy_template "$TEMPLATE_DIR/scripts/epic-open-sub-issues.sh"  "$TARGET/.github/scripts/epic-open-sub-issues.sh"
copy_template "$TEMPLATE_DIR/workflows/auto-promote-ready.yml"  "$TARGET/.github/workflows/auto-promote-ready.yml"
# gitleaks.yml blocks secrets being *added* (range-scoped, not full history).
# ai-kit-secrets-gate.sh warns when it is absent; before this copy nothing
# produced the file the gate asks for.
copy_template "$TEMPLATE_DIR/workflows/gitleaks.yml"            "$TARGET/.github/workflows/gitleaks.yml"

# ----------------------------------------------------------------------------
# 3b. Per-stack quality gate: detect the stack, place its quality-gate.yml and
#     one baseline per tool, and name the job branch protection must require.
# ----------------------------------------------------------------------------
REQUIRED_CHECKS=()

detect_stack() {
  local composer="$TARGET/composer.json"
  if [ -f "$composer" ] && python3 -c 'import json, sys; sys.exit(0 if "laravel/framework" in (json.load(open(sys.argv[1])).get("require") or {}) else 1)' "$composer" 2>/dev/null; then
    echo laravel
  fi
}

# Baselines and the arch test hold the repo's own choices: never overwritten, --force included.
place_user_owned() {
  if [ -f "$2" ]; then
    log "  keep (user-owned): ${2#"$TARGET"/}"
    return 0
  fi
  copy_template "$1" "$2"
}

install_laravel_gate() {
  local src="$TEMPLATE_DIR/stacks/laravel"
  copy_template "$src/quality-gate.yml" "$TARGET/.github/workflows/quality-gate.yml"
  copy_template "$src/arch-baseline-check.sh" "$TARGET/.github/scripts/arch-baseline-check.sh"
  place_user_owned "$src/PresetsTest.php" "$TARGET/tests/Arch/PresetsTest.php"
  place_user_owned "$src/pest-arch-baseline.txt" "$TARGET/.github/quality-gate/pest-arch-baseline.txt"
  place_user_owned "$src/phpstan-baseline.neon" "$TARGET/phpstan-baseline.neon"
  if [ -f "$TARGET/phpstan.neon" ] || [ -f "$TARGET/phpstan.neon.dist" ]; then
    grep -qs phpstan-baseline.neon "$TARGET/phpstan.neon" "$TARGET/phpstan.neon.dist" ||
      log "  add phpstan-baseline.neon to the includes of your phpstan config"
  else
    copy_template "$src/phpstan.neon" "$TARGET/phpstan.neon"
  fi
  local pkg
  for pkg in larastan/larastan pestphp/pest; do
    python3 -c 'import json, sys; sys.exit(0 if sys.argv[2] in (json.load(open(sys.argv[1])).get("require-dev") or {}) else 1)' "$TARGET/composer.json" "$pkg" 2>/dev/null ||
      log "  warn: composer.json require-dev lacks $pkg; the gate needs it: composer require --dev $pkg"
  done
  log "  fill the baselines once: see the header of .github/workflows/quality-gate.yml"
  REQUIRED_CHECKS+=(quality-gate)
}

case "$(detect_stack)" in
  laravel) install_laravel_gate ;;
esac

# ----------------------------------------------------------------------------
# 4. Bulk-create labels via `gh label create`.
#    Idempotent: --force updates color/description on existing labels.
#    A repo whose open issues sit on a Projects v2 board gets no P0-P3 or
#    status:in-progress: the Priority field and the Doing column replace them.
# ----------------------------------------------------------------------------
# shortcut: looks at the 50 newest open issues like ai-kit-issue-meta.sh; page if repos outgrow that.
repo_has_board() {
  local json
  # shellcheck disable=SC2016
  json="$(gh api graphql -F owner="$OWNER" -F name="$REPO" -f query='query($owner:String!,$name:String!){repository(owner:$owner,name:$name){issues(states:OPEN,first:50,orderBy:{field:CREATED_AT,direction:DESC}){nodes{projectItems(first:10){nodes{project{id}}}projectsV2(first:10){nodes{id}}}}}}' 2>/dev/null)" || return 1
  BOARD_JSON="$json" python3 -c '
import json, os, sys
repo = (json.loads(os.environ["BOARD_JSON"]).get("data") or {}).get("repository") or {}
nodes = (repo.get("issues") or {}).get("nodes") or []
items = [i for n in nodes for i in (n.get("projectItems") or {}).get("nodes") or [] if i.get("project")]
linked = [p for n in nodes for p in (n.get("projectsV2") or {}).get("nodes") or [] if p.get("id")]
sys.exit(0 if items or linked else 1)
' 2>/dev/null
}
if [ "$SKIP_LABELS" = false ]; then
  if ! command -v gh >/dev/null 2>&1; then
    log "gh CLI not found — skipping label creation. Install: https://cli.github.com/"
  elif ! gh auth status --hostname github.com >/dev/null 2>&1; then
    log "gh not authenticated — skipping label creation. Run: gh auth login"
  else
    log "creating/updating labels via gh label create --force"
    LABELS_JSON="$TEMPLATE_DIR/labels.json"
    BOARD_LABELS=keep
    if repo_has_board; then
      BOARD_LABELS=skip
      log "  board found on open issues: skipping P0-P3 and status:in-progress (Priority field and Doing column are the source)"
    fi
    while IFS=$'\t' read -r name color description; do
      [ -z "$name" ] && continue
      run gh label create "$name" \
        --color "$color" \
        --description "$description" \
        --repo "$OWNER/$REPO" \
        --force >/dev/null 2>&1 || log "  warn: label create failed for '$name'"
      log "  label: $name"
    done < <(python3 -c "
import json, re, sys
for l in json.load(open('$LABELS_JSON')):
    if '$BOARD_LABELS' == 'skip' and (re.match(r'P[0-3]-', l['name']) or l['name'] == 'status:in-progress'):
        continue
    print(l['name'] + '\t' + l['color'] + '\t' + l['description'])
")
  fi
fi

# ----------------------------------------------------------------------------
# 5. Detect existing project board, resolve IDs, substitute placeholders.
# ----------------------------------------------------------------------------
# Writes the board URL to .ai-kit-setup .branches.board_url when the marker exists and the key is unset.
pin_board_url() {
  local marker="$TARGET/.ai-kit-setup" tmp
  [ -n "$1" ] && [ -f "$marker" ] || return 0
  if ! command -v jq >/dev/null 2>&1; then
    log "  jq not found: set .branches.board_url to $1 in .ai-kit-setup yourself"
    return 0
  fi
  [ -z "$(jq -r '.branches.board_url // empty' "$marker")" ] || return 0
  tmp="$(mktemp)"
  if jq --arg url "$1" '.branches.board_url = $url' "$marker" >"$tmp" && [ -s "$tmp" ]; then
    cat "$tmp" >"$marker"
    command rm -f "$tmp"
    log "  pinned board_url in .ai-kit-setup"
  else
    command rm -f "$tmp"
    log "  warn: could not pin board_url in .ai-kit-setup"
  fi
}

if [ "$SKIP_PROJECT" = false ]; then
  if ! command -v gh >/dev/null 2>&1 || ! gh auth status --hostname github.com >/dev/null 2>&1; then
    log "gh CLI unavailable or unauthenticated — skipping project-board detection."
    log "  Manual steps after authenticating:"
    log "    gh project create --owner $OWNER --title \"$REPO\""
    log "    Then re-run: $0 $TARGET --lang $LANG_VARIANT"
  else
    log "detecting GitHub Project for owner=$OWNER"
    # List user projects; pick first matching the repo name, else the most recent.
    GH_ERR="$(mktemp)"
    PROJECT_NUMBER=""
    GH_FAILED=""
    if PROJECT_JSON="$(gh project list --owner "$OWNER" --format json 2>"$GH_ERR")"; then
      PROJECT_NUMBER="$(PROJECT_JSON="$PROJECT_JSON" python3 -c "
import json, os, sys, re
try:
    data = json.loads(os.environ['PROJECT_JSON'])
except Exception:
    sys.exit(0)
projects = data.get('projects', [])
# Prefer a project whose title contains the repo name; else most recent
match = next((p for p in projects if '$REPO'.lower() in (p.get('title') or '').lower()), None)
if not match and projects:
    match = projects[0]
if match:
    print(match.get('number', ''))
" 2>/dev/null || true)"
    else
      GH_FAILED="$(head -1 "$GH_ERR" | grep . || echo "no error output")"
    fi
    command rm -f "$GH_ERR"

    if [ -n "$GH_FAILED" ]; then
      log "  gh project list failed: $GH_FAILED"
      log "  Fix gh, then re-run: $0 $TARGET --lang $LANG_VARIANT"
    elif [ -z "$PROJECT_NUMBER" ]; then
      log "  no existing project board found for $OWNER"
      log "  Create one with:"
      log "    gh project create --owner $OWNER --title \"$REPO board\""
      log "  Add a Status field with options Backlog / Next / Doing / Blocked / Done."
      log "  Then re-run: $0 $TARGET --lang $LANG_VARIANT"
      log "  Also add a repo secret PROJECT_TOKEN (PAT with 'project' + 'repo' scope)."
    else
      log "  found project #$PROJECT_NUMBER for owner $OWNER"
      # Fetch the board URL, Status field + Backlog + Next option IDs.
      GH_ERR="$(mktemp)"
      FIELDS_JSON="$(gh api graphql -f query='
        query($owner: String!, $number: Int!) {
          repositoryOwner(login: $owner) {
            ... on ProjectV2Owner {
              projectV2(number: $number) {
                id
                url
                field(name: "Status") {
                  ... on ProjectV2SingleSelectField {
                    id
                    options { id name }
                  }
                }
              }
            }
          }
        }
      ' -F owner="$OWNER" -F number="$PROJECT_NUMBER" 2>"$GH_ERR")" || GH_FAILED="$(head -1 "$GH_ERR" | grep . || echo "no error output")"
      command rm -f "$GH_ERR"
      RESOLVED="$(FIELDS_JSON="$FIELDS_JSON" python3 -c "
import json, os, sys
try:
    d = json.loads(os.environ['FIELDS_JSON'])
except Exception:
    sys.exit(0)
pv = ((d.get('data') or {}).get('repositoryOwner') or {}).get('projectV2') or {}
field = pv.get('field') or {}
if not field.get('id'):
    sys.exit(0)
nxt     = next((o for o in field.get('options', []) if o['name'].lower() == 'next'),    None)
backlog = next((o for o in field.get('options', []) if o['name'].lower() == 'backlog'), None)
if not (nxt and backlog):
    sys.exit(0)
print(f\"{field['id']}|{nxt['id']}|{backlog['id']}|{pv.get('url') or ''}\")
" 2>/dev/null || true)"

      if [ -n "$RESOLVED" ]; then
        IFS='|' read -r STATUS_FIELD_ID NEXT_OPTION_ID BACKLOG_OPTION_ID PROJECT_URL <<<"$RESOLVED"
        WORKFLOW="$TARGET/.github/workflows/auto-promote-ready.yml"
        CONFIG_YML="$TARGET/.github/ISSUE_TEMPLATE/config.yml"
        if [ "$DRY_RUN" = true ]; then
          log "  [dry-run] would substitute PROJECT_NUMBER=$PROJECT_NUMBER OWNER=$OWNER STATUS_FIELD_ID=$STATUS_FIELD_ID NEXT=$NEXT_OPTION_ID BACKLOG=$BACKLOG_OPTION_ID URL=$PROJECT_URL"
        else
          # macOS-portable sed via python (avoids -i differences).
          python3 - "$WORKFLOW" <<PYEOF
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('AI_KIT_PROJECT_NUMBER',  '$PROJECT_NUMBER')
s = s.replace('AI_KIT_PROJECT_OWNER',   '$OWNER')
s = s.replace('AI_KIT_STATUS_FIELD_ID', '$STATUS_FIELD_ID')
s = s.replace('AI_KIT_NEXT_OPTION_ID',  '$NEXT_OPTION_ID')
open(p, 'w').write(s)
PYEOF
          if [ -n "$PROJECT_URL" ]; then
            python3 - "$CONFIG_YML" <<PYEOF
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('AI_KIT_PROJECT_BOARD_URL', '$PROJECT_URL')
open(p, 'w').write(s)
PYEOF
          fi
          log "  substituted project IDs into auto-promote-ready.yml + config.yml"
          pin_board_url "$PROJECT_URL"
        fi
        log "  PROJECT_TOKEN secret required — add via:"
        log "    gh secret set PROJECT_TOKEN --repo $OWNER/$REPO"
        log "    (use a PAT with 'project' + 'repo' scope — GITHUB_TOKEN cannot touch Projects v2)"
      elif [ -n "$GH_FAILED" ]; then
        log "  gh api graphql failed: $GH_FAILED"
      else
        log "  could not resolve Status field on project #$PROJECT_NUMBER. Verify the board has a Status field with Backlog/Next/Doing/Blocked/Done options."
      fi
    fi
  fi
fi

# No board URL resolved: drop the board link rather than ship the placeholder.
CONFIG_YML="$TARGET/.github/ISSUE_TEMPLATE/config.yml"
if [ "$DRY_RUN" = false ] && [ -f "$CONFIG_YML" ] && grep -q AI_KIT_PROJECT_BOARD_URL "$CONFIG_YML"; then
  python3 - "$CONFIG_YML" <<'PYEOF'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = re.sub(r'  - name: [^\n]*\n    url: AI_KIT_PROJECT_BOARD_URL\n(    [^\n]*\n)*', '', s)
s = re.sub(r'^contact_links:\n(?!  )', '', s, flags=re.M)
open(p, 'w').write(s)
PYEOF
  log "  no board URL: dropped the board link from config.yml"
  log "  a board added later needs --force to restore the link"
fi

# ----------------------------------------------------------------------------
# 4. Scaffold PR template — ai-kit issue #66 (parent #52).
#    Idempotent: skip if any of the three GitHub-honored paths already populated.
# ----------------------------------------------------------------------------
scaffold_pr_template() {
  local target="$1"
  local src="$AIKIT/context/templates/github/PULL_REQUEST_TEMPLATE.md"
  local candidates=(
    "$target/.github/PULL_REQUEST_TEMPLATE.md"
    "$target/.github/pull_request_template.md"
    "$target/docs/pull_request_template.md"
  )
  for p in "${candidates[@]}"; do
    if [ -f "$p" ]; then
      log "PR template: already present at ${p#$target/} — skip"
      return 0
    fi
  done
  [ -f "$src" ] || { log "PR template: source missing ($src) — skip"; return 0; }
  if [ "$DRY_RUN" = true ]; then
    log "  [dry-run] would scaffold PR template at .github/PULL_REQUEST_TEMPLATE.md"
    return 0
  fi
  mkdir -p "$target/.github"
  command cp "$src" "$target/.github/PULL_REQUEST_TEMPLATE.md"
  log "PR template: scaffolded at .github/PULL_REQUEST_TEMPLATE.md"
}

# ----------------------------------------------------------------------------
# 5. Apply branch protection — hybrid: gh api PUT, 403 → checklist fallback.
#    ai-kit issue #66. Drift = warn, never break (exit 0 even on 403).
# ----------------------------------------------------------------------------
apply_branch_protection() {
  local owner="$1" repo="$2"
  local default_branch
  default_branch="$(gh api "repos/$owner/$repo" --jq .default_branch 2>/dev/null || echo "master")"
  local checks=null payload
  if [ "${#REQUIRED_CHECKS[@]}" -gt 0 ]; then
    checks="{\"strict\":false,\"contexts\":[$(printf '"%s",' "${REQUIRED_CHECKS[@]}" | sed 's/,$//')]}"
  fi
  payload=$(cat <<JSON
{"required_status_checks":$checks,"enforce_admins":false,"required_pull_request_reviews":{"required_approving_review_count":1,"dismiss_stale_reviews":false,"require_code_owner_reviews":false},"restrictions":null,"allow_force_pushes":false,"allow_deletions":false}
JSON
)
  local fallback_cmd="gh api -X PUT repos/$owner/$repo/branches/$default_branch/protection --input - <<EOF
$payload
EOF"
  if [ "$DRY_RUN" = true ]; then
    log "  [dry-run] branch-protection payload for $owner/$repo branch $default_branch:"
    log "    $payload"
    log "  [dry-run] fallback command if PUT returns 403:"
    log "    $fallback_cmd"
    return 0
  fi
  if printf '%s' "$payload" | gh api -X PUT "repos/$owner/$repo/branches/$default_branch/protection" --input - >/dev/null 2>&1; then
    log "branch-protection: applied on $owner/$repo branch $default_branch (≥1 approving review)"
    return 0
  fi
  # PUT failed (most commonly 403 = insufficient scope / not repo admin).
  # Drift = warn, never break — print the exact fallback command.
  log "branch-protection: PUT failed (403 likely — admin scope required)."
  log "  Fallback: an admin can run the following from this repo:"
  log ""
  log "    $fallback_cmd"
  log ""
  log "  The defaults assume 2 devs: one writer, one reviewer."
  return 0
}

if [ "$SKIP_PR_TEMPLATE" = false ]; then
  scaffold_pr_template "$TARGET"
fi

if [ "$SKIP_PROTECTION" = false ]; then
  apply_branch_protection "$OWNER" "$REPO"
fi

log "setup-gh-workflow: done."
