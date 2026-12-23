#!/usr/bin/env bash
# Peer-session claims: "who owns X" as a file read instead of a broadcast.
#
# One claim per live Claude Code session, ~/.config/ai-kit/claims/<session_id>.md
# — YAML frontmatter, nothing else:
#
#   name, repo, cwd, branch      where the session works (hook writes these)
#   root                         main checkout path, the project's identity (hook)
#   entrypoint                   CLAUDE_CODE_ENTRYPOINT the session reported (hook)
#   role                         lead | build | design | e2e | review
#   owns                         [paths, Paper frames, devices]
#   provides                     [api version, plugin release, ...]
#   depends_on                   [repos, resources]
#   linked                       [session ids] linked under this head lead (link)
#   head_lead, head_lead_name    session id and readable name of the head lead (link)
#   updated                      ISO-8601, set on every write
#
# Liveness comes from Claude Code's own session registry
# (<config dir>/sessions/<pid>.json — the data behind `ListAgents`; config dir
# is ~/.claude, $CLAUDE_CONFIG_DIR or any ~/.claude-<alias>): a session is
# live iff its registry pid answers `kill -0`. A claim whose session is not
# live is stale; `show` marks it, `prune` deletes it.
#
# Usage:
#   ai-kit-claim.sh [--session ID] set key=value ...   create or update own claim
#   ai-kit-claim.sh [--session ID] show                live peers as a table (own row omitted)
#   ai-kit-claim.sh [--session ID] release             delete own claim and its links
#   ai-kit-claim.sh [--session ID] prune               delete every stale claim
#   ai-kit-claim.sh [--session ID] lead ROOT           "<session> <name>" of ROOT's live lead (first by id);
#                                                      exit 3 when the registry does not list this session
#   ai-kit-claim.sh [--session ID] live                root, cwd and owns of each live peer, split by \x1f;
#                                                      exit 3 when the registry or a claim cannot be read
#   ai-kit-claim.sh [--session ID] link ID...          make this session head lead of ID...; refuses an ID
#                                                      without a live claim and then changes nothing
#   ai-kit-claim.sh [--session ID] unlink [ID...]      drop ID... from this head lead; no ID: drop own link
#
# A released claim leaves its links at once, a dead one at the next prune; show
# names only live linked sessions and a live head lead, as "ai-kit link:" lines
# after the table. For a session with a role other than lead in a project
# (root with .ai-kit-setup) without a live lead, show adds one "ai-kit role:" line.
#
# --session beats $AI_KIT_SESSION_ID, which bin/hooks/peer-sessions-check.sh
# exports for the session via CLAUDE_ENV_FILE. No dependencies beyond
# coreutils: the hook runs from the plugin cache under /bin/bash 3.2 and
# must never break a session, so this sources no ai-kit libs.
set -euo pipefail

CLAIMS_DIR="${HOME}/.config/ai-kit/claims"
KEYS="name repo root cwd branch entrypoint role owns provides depends_on linked head_lead head_lead_name"
LIST_KEYS="owns provides depends_on linked"
ROLES="lead build design e2e review"

usage() {
  cat >&2 <<'EOF'
Usage: ai-kit-claim.sh [--session ID] set key=value ...   create or update own claim
       ai-kit-claim.sh [--session ID] show                live peers as a table (own row omitted)
       ai-kit-claim.sh [--session ID] release             delete own claim and its links
       ai-kit-claim.sh [--session ID] prune               delete every stale claim
       ai-kit-claim.sh [--session ID] lead ROOT           "<session> <name>" of ROOT's live lead (first by id); exit 3 when the registry does not list this session
       ai-kit-claim.sh [--session ID] live                root, cwd and owns of each live peer, split by \x1f; exit 3 when the registry or a claim cannot be read
       ai-kit-claim.sh [--session ID] link ID...          make this session head lead of ID... (each needs a live claim)
       ai-kit-claim.sh [--session ID] unlink [ID...]      drop ID... from this head lead; no ID: drop own link
Keys: name repo root cwd branch entrypoint role owns provides depends_on (link keys are written by link and unlink). ID defaults to $AI_KIT_SESSION_ID.
EOF
  exit 2
}

SESSION="${AI_KIT_SESSION_ID:-}"
if [ "${1:-}" = "--session" ]; then
  SESSION="${2:-}"
  shift 2 || usage
fi
# The id names a file under CLAIMS_DIR; keep it there.
SESSION="${SESSION//[^A-Za-z0-9_-]/_}"
CMD="${1:-}"
[ $# -gt 0 ] && shift

need_session() {
  [ -n "$SESSION" ] || { echo "ai-kit-claim: no session id (--session ID or AI_KIT_SESSION_ID)" >&2; exit 2; }
}

# Frontmatter value of <key> in <file>; empty when absent.
claim_get() {
  [ -f "$2" ] || return 0
  awk -v k="$1" '
    NR==1 && /^---$/ { fm=1; next }
    fm && /^---$/ { exit }
    fm && index($0, k ": ") == 1 { print substr($0, length(k) + 3); exit }
  ' "$2" 2>/dev/null
}

# Flat single-line JSON written by Claude Code; string or number value.
registry_get() {
  sed -n 's/.*"'"$1"'":"\{0,1\}\([^",}]*\)"\{0,1\}.*/\1/p' "$2" 2>/dev/null | head -1
}

# One line per live registry entry: session name cwd status updatedAt, joined
# by SEP. Unit separator, not tab: `read` collapses runs of whitespace IFS, so
# an empty name would shift every column after it.
# ponytail: kill -0 trusts the pid; pid reuse across a reboot would show a
# ghost — compare procStart against `ps -o lstart` if that ever bites.
SEP=$'\x1f'
# Every config dir registers its own sessions (CLAUDE_CONFIG_DIR, account
# aliases); reading only ~/.claude makes prune delete live peers' claims.
# shortcut: a config dir outside ~/.claude, ~/.claude-* and our own
# CLAUDE_CONFIG_DIR is not seen; list it here once such a setup exists. A dir
# that cannot be entered is skipped when another one is readable.
registry_dirs() {
  local d seen=$'\n'
  for d in "$HOME/.claude/sessions" ${CLAUDE_CONFIG_DIR:+"$CLAUDE_CONFIG_DIR/sessions"} "$HOME"/.claude-*/sessions; do
    d="$(cd -P "$d" 2>/dev/null && pwd)" || continue
    case "$seen" in *$'\n'"$d"$'\n'*) continue ;; esac
    seen+="$d"$'\n'
    printf '%s\n' "$d"
  done
}

live_sessions() {
  local d f pid
  while IFS= read -r d; do
    for f in "$d"/*.json; do
      [ -f "$f" ] || continue
      pid="$(registry_get pid "$f")"
      [ -n "$pid" ] || continue
      kill -0 "$pid" 2>/dev/null || continue
      printf "%s$SEP%s$SEP%s$SEP%s$SEP%s\n" "$(registry_get sessionId "$f")" "$(registry_get name "$f")" \
        "$(registry_get cwd "$f")" "$(registry_get status "$f")" "$(registry_get updatedAt "$f")"
    done
  done < <(registry_dirs)
}

claim_set() {
  need_session
  local arg key val file tmp
  for arg in "$@"; do
    key="${arg%%=*}"
    case " $KEYS " in *" $key "*) ;; *) echo "ai-kit-claim: unknown key '$key' (one of: $KEYS)" >&2; exit 2 ;; esac
    if [ "$key" = role ]; then
      case " $ROLES " in *" ${arg#*=} "*) ;; *) echo "ai-kit-claim: role must be one of: $ROLES" >&2; exit 2 ;; esac
    fi
  done
  file="$CLAIMS_DIR/$SESSION.md"
  mkdir -p "$CLAIMS_DIR"
  tmp="$(mktemp)"
  echo '---' > "$tmp"
  for key in $KEYS; do
    val="$(claim_get "$key" "$file")"
    for arg in "$@"; do
      [ "${arg%%=*}" = "$key" ] && val="${arg#*=}"
    done
    [ -n "$val" ] || continue
    case " $LIST_KEYS " in *" $key "*)
      val="${val#[}"
      val="[${val%]}]" ;;
    esac
    printf '%s: %s\n' "$key" "$val" >> "$tmp"
  done
  printf 'updated: %s\n---\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$tmp"
  command mv -f "$tmp" "$file"
  cat "$file"
}

# Registry name of a session in the live list, else its claim name, else its id prefix.
session_name() {
  local line
  line="$(grep -m1 "^$1$SEP" <<<"$2" || true)"
  line="${line#*"$SEP"}"
  line="${line%%"$SEP"*}"
  [ -n "$line" ] || line="$(claim_get name "$CLAIMS_DIR/$1.md")"
  printf '%s' "${line:-${1:0:8}}"
}

# Session ids in a claim's linked list, one per line, sanitised like --session.
links_of() { claim_get linked "$1" | tr -d '[] ' | tr ',' '\n' | tr -c 'A-Za-z0-9_\n-' '_' | grep -v '^$' || true; }

set_links() { (SESSION="$1"; claim_set linked="$(grep -v '^$' <<<"$2" | paste -sd, -)") >/dev/null; }

set_head() { (SESSION="$1"; claim_set head_lead="$2" head_lead_name="$3") >/dev/null; }

claim_link() {
  need_session
  [ $# -gt 0 ] || usage
  local sid live name ids old
  live="$(live_sessions)"
  for sid in "$@"; do
    sid="${sid//[^A-Za-z0-9_-]/_}"
    [ "$sid" != "$SESSION" ] || { echo "ai-kit-claim: a session cannot link itself; nothing linked" >&2; exit 1; }
    if [ ! -f "$CLAIMS_DIR/$sid.md" ] || ! grep -q "^$sid$SEP" <<<"$live"; then
      echo "ai-kit-claim: session '$sid' has no live claim; nothing linked" >&2
      exit 1
    fi
  done
  name="$(session_name "$SESSION" "$live")"
  ids="$(links_of "$CLAIMS_DIR/$SESSION.md")"
  for sid in "$@"; do
    sid="${sid//[^A-Za-z0-9_-]/_}"
    old="$(claim_get head_lead "$CLAIMS_DIR/$sid.md")"
    old="${old//[^A-Za-z0-9_-]/_}"
    # One head lead per session: the previous one loses it from its list.
    if [ -n "$old" ] && [ "$old" != "$SESSION" ] && [ -f "$CLAIMS_DIR/$old.md" ]; then
      set_links "$old" "$(links_of "$CLAIMS_DIR/$old.md" | grep -vxF "$sid")"
    fi
    set_head "$sid" "$SESSION" "$name"
    grep -qxF "$sid" <<<"$ids" || ids+=$'\n'"$sid"
  done
  set_links "$SESSION" "$ids"
  echo "ai-kit-claim: $* linked under head lead $name; tell each of them, their status block carries the line \"Lead: $name\""
}

claim_unlink() {
  need_session
  local sid head ids own="$CLAIMS_DIR/$SESSION.md"
  if [ $# -eq 0 ]; then
    head="$(claim_get head_lead "$own")"
    head="${head//[^A-Za-z0-9_-]/_}"
    [ -n "$head" ] || return 0
    set_head "$SESSION" "" ""
    [ ! -f "$CLAIMS_DIR/$head.md" ] || set_links "$head" "$(links_of "$CLAIMS_DIR/$head.md" | grep -vxF "$SESSION")"
    return 0
  fi
  ids="$(links_of "$own")"
  for sid in "$@"; do
    sid="${sid//[^A-Za-z0-9_-]/_}"
    [ "$(claim_get head_lead "$CLAIMS_DIR/$sid.md")" != "$SESSION" ] || set_head "$sid" "" ""
    ids="$(grep -vxF "$sid" <<<"$ids" || true)"
  done
  set_links "$SESSION" "$ids"
}

claim_release() {
  need_session
  local sid own="$CLAIMS_DIR/$SESSION.md"
  while IFS= read -r sid; do
    [ "$(claim_get head_lead "$CLAIMS_DIR/$sid.md")" != "$SESSION" ] || set_head "$sid" "" ""
  done < <(links_of "$own")
  claim_unlink
  command rm -f "$own"
}

claim_cells() {
  # claim_cells <file> -> "| branch | role | owns | depends_on" (lists unbracketed)
  local v val out=""
  for v in branch role owns depends_on; do
    val="$(claim_get "$v" "$1")"
    val="${val#[}"
    out+=" | ${val%]}"
  done
  printf '%s' "$out"
}

# Markdown table of every live session except own, then every stale claim.
# Prints nothing when there is nobody else — callers test for emptiness.
claim_show() {
  local rows="" links="" nolead="" sid name cwd status upd file live now own role root
  now="$(date +%s)"
  live="$(live_sessions)"
  while IFS="$SEP" read -r sid name cwd status upd; do
    [ -n "$sid" ] && [ "$sid" != "$SESSION" ] || continue
    file="$CLAIMS_DIR/$sid.md"
    [ -n "$name" ] || name="$(claim_get name "$file")"
    [ -n "$upd" ] || upd="${now}000"
    rows+="| ${name:-${sid:0:8}} | $(basename "$cwd")$(claim_cells "$file") | ${status:--} $(( (now - upd / 1000) / 60 ))m ago |"$'\n'
  done < <(sort -t "$SEP" -k2 <<<"$live")
  for file in "$CLAIMS_DIR"/*.md; do
    [ -f "$file" ] || continue
    sid="$(basename "$file" .md)"
    [ "$sid" != "$SESSION" ] || continue
    grep -qxF "$sid" < <(cut -d "$SEP" -f1 <<<"$live") && continue
    name="$(claim_get name "$file")"
    rows+="| ${name:-${sid:0:8}} | $(claim_get repo "$file")$(claim_cells "$file") | stale |"$'\n'
  done
  own="$CLAIMS_DIR/$SESSION.md"
  # A session is never promoted on its own; it only learns the role is free.
  role="$(claim_get role "$own")"
  root="$(claim_get root "$own")"
  if [ -n "$role" ] && [ "$role" != lead ] && [ -f "$root/.ai-kit-setup" ] &&
     grep -q "^$SESSION$SEP" <<<"$live" && [ -z "$(lead_of "$root" "$live")" ]; then
    nolead="ai-kit role: no live lead on ${root##*/}; \`ai-kit-claim.sh set role=lead\` takes it."$'\n'
  fi
  [ -n "$rows" ] || { printf '%s' "$nolead"; return 0; }
  sid="$(claim_get head_lead "$own")"
  sid="${sid//[^A-Za-z0-9_-]/_}"
  if [ -n "$sid" ] && [ -f "$CLAIMS_DIR/$sid.md" ] && grep -q "^$sid$SEP" <<<"$live"; then
    name="$(claim_get head_lead_name "$own")"
    links+="ai-kit link: head lead is $name (session $sid); this session's status block carries the line \`Lead: $name\`."$'\n'
  fi
  name=""
  while IFS= read -r sid; do
    [ -f "$CLAIMS_DIR/$sid.md" ] && grep -q "^$sid$SEP" <<<"$live" || continue
    name+="${name:+, }$(session_name "$sid" "$live") (session $sid)"
  done < <(links_of "$own")
  [ -z "$name" ] || links+="ai-kit link: this session is head lead of $name; only it asks the owner about a choice that spans repos."$'\n'
  printf '| name | repo | branch | role | owns | depends_on | last-active |\n| --- | --- | --- | --- | --- | --- | --- |\n%s%s%s' "$rows" "$links" "$nolead"
}

claim_prune() {
  need_session
  local file sid live head ids keep
  live="$(live_sessions | cut -d "$SEP" -f1)"
  # The caller is a live session. If the registry does not list it, the
  # registry is unreadable or absent — every claim would look stale.
  grep -qxF "$SESSION" <<<"$live" || return 0
  for file in "$CLAIMS_DIR"/*.md; do
    [ -f "$file" ] || continue
    sid="$(basename "$file" .md)"
    grep -qxF "$sid" <<<"$live" || command rm -f "$file"
  done
  # Links to a claim that is gone end with it.
  while IFS= read -r file; do
    sid="$(basename "$file" .md)"
    head="$(claim_get head_lead "$file")"
    head="${head//[^A-Za-z0-9_-]/_}"
    [ -z "$head" ] || [ -f "$CLAIMS_DIR/$head.md" ] || set_head "$sid" "" ""
    ids="$(links_of "$file")"
    keep="$(while IFS= read -r id; do if [ -f "$CLAIMS_DIR/$id.md" ]; then echo "$id"; fi; done <<<"$ids")"
    [ "$keep" = "$ids" ] || set_links "$sid" "$keep"
  done < <(grep -l -e '^linked: ' -e '^head_lead: ' "$CLAIMS_DIR"/*.md 2>/dev/null)
}

# lead_of ROOT LIVE: "<session> <name>" of ROOT's first live lead, or nothing.
# A lead claim counts only while its session is live, so a crashed lead frees
# the role at the next session start. A claim written before root existed
# counts by its cwd inside ROOT, or by its repo name when it has no cwd.
lead_of() {
  local file sid r c
  for file in "$CLAIMS_DIR"/*.md; do
    [ -f "$file" ] || continue
    sid="$(basename "$file" .md)"
    [ "$sid" != "$SESSION" ] || continue
    [ "$(claim_get role "$file")" = lead ] || continue
    r="$(claim_get root "$file")"
    # A root written before roots were physical may be a symlink path.
    [ -z "$r" ] || [ "$r" = "$1" ] || r="$(cd -P "$r" 2>/dev/null && pwd || printf %s "$r")"
    if [ -z "$r" ]; then
      c="$(claim_get cwd "$file")"
      if [ -n "$c" ]; then
        c="$(cd -P "$c" 2>/dev/null && pwd || printf %s "$c")"
        case "$c/" in "$1/"*) r="$1" ;; esac
      elif [ "$(claim_get repo "$file")" = "${1##*/}" ]; then
        r="$1"
      fi
    fi
    [ "$r" = "$1" ] || continue
    grep -q "^$sid$SEP" <<<"$2" || continue
    printf '%s %s\n' "$sid" "$(session_name "$sid" "$2")"
    return 0
  done
}

claim_lead() {
  local live
  [ -n "${1:-}" ] || usage
  need_session
  live="$(live_sessions)"
  # Same guard as prune: a registry that misses the caller cannot prove any lead dead.
  grep -q "^$SESSION$SEP" <<<"$live" || exit 3
  lead_of "$1" "$live"
}

claim_live() {
  local live sid cwd file owns d
  # Without a registry that lists the caller, no claim can be called stale.
  if [ -z "$(registry_dirs)" ] && ls "$CLAIMS_DIR"/*.md >/dev/null 2>&1; then exit 3; fi
  [ ! -e "$CLAIMS_DIR" ] || { [ -r "$CLAIMS_DIR" ] && [ -x "$CLAIMS_DIR" ]; } || exit 3
  while IFS= read -r d; do
    for file in "$d" "$d"/*.json; do [ ! -e "$file" ] || [ -r "$file" ] || exit 3; done
  done < <(registry_dirs)
  live="$(live_sessions)"
  [ -z "$SESSION" ] || grep -q "^$SESSION$SEP" <<<"$live" || exit 3
  while IFS="$SEP" read -r sid _ cwd _; do
    [ -n "$sid" ] && [ "$sid" != "$SESSION" ] || continue
    file="$CLAIMS_DIR/$sid.md"
    [ ! -e "$file" ] || [ -r "$file" ] || exit 3
    owns="$(claim_get owns "$file")"
    owns="${owns#[}"
    printf "%s$SEP%s$SEP%s\n" "$(claim_get root "$file")" "$cwd" "${owns%]}"
  done <<<"$live"
}

case "$CMD" in
  set)
    for arg in "$@"; do
      case "${arg%%=*}" in linked|head_lead|head_lead_name)
        echo "ai-kit-claim: ${arg%%=*} is written by link and unlink, not set" >&2; exit 2 ;;
      esac
    done
    claim_set "$@" ;;
  show) claim_show ;;
  release) claim_release ;;
  prune) claim_prune ;;
  lead) claim_lead "$@" ;;
  live) claim_live ;;
  link) claim_link "$@" ;;
  unlink) claim_unlink "$@" ;;
  *) usage ;;
esac
