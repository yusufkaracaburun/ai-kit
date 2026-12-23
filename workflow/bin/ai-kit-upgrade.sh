#!/usr/bin/env bash
# Refresh a project's .ai-kit-setup marker to the current ai-kit VERSION,
# preserving every existing branch choice. Use after upgrading ai-kit.
set -euo pipefail

SCRIPT_BIN="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib/ai-kit-root.sh
source "$SCRIPT_BIN/lib/ai-kit-root.sh"
# shellcheck source=lib/link-primitives.sh
source "$SCRIPT_BIN/lib/link-primitives.sh"
# shellcheck source=lib/setup-marker.sh
source "$SCRIPT_BIN/lib/setup-marker.sh"
# shellcheck source=lib/settings-hooks.sh
source "$SCRIPT_BIN/lib/settings-hooks.sh"
# shellcheck source=lib/emitters/generic.sh
source "$SCRIPT_BIN/lib/emitters/generic.sh"
AIKIT="$(resolve_ai_kit_root "$SCRIPT_BIN")"
VERSION="$(resolve_ai_kit_version "$AIKIT")"
PRIMITIVES="$(resolve_primitives_root "$AIKIT")"
case "$AIKIT" in
  */plugins/cache/*)
    PRIMITIVES="$(resolve_primitives_root "${HOME}/.config/ai-kit/plugin-current")"
    ;;
esac

usage() {
  echo "Usage: $0 /path/to/project [--skip-skill-merge=true|false]"
  echo ""
  echo "Re-stamps .ai-kit-setup with the current ai-kit VERSION."
  echo "All existing branch choices are preserved verbatim."
  echo "Fails if no marker exists — run /ai:setup first."
  echo ""
  echo "--skip-skill-merge=true persists an opt-out (for projects where the"
  echo "ai-kit plugin already serves skills at user scope, and the project's"
  echo "own skills dirs should hold only hand-added custom skills) so future"
  echo "upgrades stop re-adding ai-kit's own skills there. Sticky once set;"
  echo "pass =false to undo. Not retroactive: an upgrade run before this flag"
  echo "was set still merged ai-kit's skills in that once — remove them by"
  echo "hand (or re-run merge_skills manually) if you don't want them there."
  exit 1
}

if [ $# -lt 1 ] || [ $# -gt 2 ]; then usage; fi
case "$1" in -h|--help) usage ;; esac

TARGET="$(cd "$1" && pwd)"
MARKER="$TARGET/.ai-kit-setup"
SKIP_SKILL_MERGE_ARG=""
if [ $# -eq 2 ]; then
  case "$2" in
    --skip-skill-merge=*) SKIP_SKILL_MERGE_ARG="${2#*=}" ;;
    *) usage ;;
  esac
fi

if [ ! -f "$MARKER" ]; then
  echo "No .ai-kit-setup at $TARGET" >&2
  echo "Run $AIKIT/bin/bootstrap-project.sh + /ai:setup first." >&2
  exit 2
fi

# A peer session restarted after /plugin update can stamp a newer version
# than this one runs; writing now would downgrade the project.
OLD_VERSION="$(marker_get "$MARKER" ai_kit_version unknown)"
SEMVER='^[0-9]+\.[0-9]+\.[0-9]+$'
if [[ $OLD_VERSION =~ $SEMVER && $VERSION =~ $SEMVER && $OLD_VERSION != "$VERSION" ]] &&
   [ "$(printf '%s\n' "$OLD_VERSION" "$VERSION" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" = "$OLD_VERSION" ]; then
  echo "marker is newer than the running kit ($OLD_VERSION > $VERSION); run /reload-plugins after claude plugin update ai@yusufkaracaburun (a full restart only when a release adds a hook event)" >&2
  exit 1
fi

if [ -n "$SKIP_SKILL_MERGE_ARG" ]; then
  "$SCRIPT_BIN/write-setup-marker.sh" "$TARGET" "--skip-skill-merge=$SKIP_SKILL_MERGE_ARG"
fi
SKIP_SKILL_MERGE="$(marker_get "$MARKER" branches.skip_skill_merge false)"

COMPLETED_AT="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
CHANGELOG="$AIKIT/CHANGELOG.md"

if [ "$OLD_VERSION" = "$VERSION" ]; then
  echo "already on $VERSION, marker left as is"
else
python3 - "$MARKER" "$VERSION" "$COMPLETED_AT" "$CHANGELOG" <<'PY'
import json, re, sys
from pathlib import Path

path, version, completed, changelog_path = sys.argv[1:5]

with open(path) as f:
    data = json.load(f)

old_version = data.get("ai_kit_version", "unknown")
data["ai_kit_version"] = version
data["completed_at"] = completed

with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")

print(f"Upgraded marker {old_version} -> {version}")

if old_version == version or old_version == "unknown":
    sys.exit(0)

p = Path(changelog_path)
if not p.is_file():
    sys.exit(0)

# CHANGELOG is reverse-chronological: slice from the heading matching
# `version` down to (but not including) the heading matching `old_version`.
text = p.read_text()
heading_re = re.compile(r"^## ([0-9]+\.[0-9]+\.[0-9]+)(?:\s|$)", re.MULTILINE)
matches = list(heading_re.finditer(text))
if not matches:
    sys.exit(0)

start = None
end = len(text)
for m in matches:
    ver = m.group(1)
    if start is None and ver == version:
        start = m.start()
    elif start is not None and ver == old_version:
        end = m.start()
        break
if start is None:
    sys.exit(0)

snippet = text[start:end].rstrip()
if not snippet:
    sys.exit(0)

# A marker several releases behind prints the whole backlog into the session
# for what is usually a one-field bump. Cap the slice and point at the file.
lines = snippet.splitlines()
if len(lines) > 80:
    snippet = "\n".join(lines[:80]) + f"\n\n... {len(lines) - 80} more lines in {p.name}"

print()
print(f"Changes since v{old_version}:")
print("-" * 60)
print(snippet)
PY
fi

# Repair project skill/agent/command links against the new version. A
# project bootstrapped before the plugin-current indirection (#114 slice A)
# has links pinned straight into the OLD version's cache path — the marker
# now says $VERSION while the links still say $old_version, so the marker
# lies about install state until the old cache dir is GC'd and everything
# bricks. Only repairs a link kind the project actually has; --no-skills /
# --no-agents / --no-commands projects are left exactly as they are, and so
# is a dir holding only the project's own entries — the plugin serves ai-kit's
# there, and merging would shadow every /ai:* skill (#116).
has_aikit_links() {
  [ -n "$(find "$1" -maxdepth 1 -type l \( -lname '*ai-kit*' -o -lname '*plugins/cache/*' \))" ]
}

repair_links() {
  local dest_parent="$1" label="$2" kind="$3"
  local dir="$dest_parent/$kind"
  # -e follows a symlink and fails on a dead target — exactly the case being
  # repaired (a legacy link-all symlink into a GC'd version) — so a bare -e
  # guard would skip repairing it. -L catches the link regardless.
  [ -e "$dir" ] || [ -L "$dir" ] || return 0
  case "$kind" in
    skills)
      if [ -L "$dir" ]; then
        link_skills_all "$dest_parent" "$label" "$PRIMITIVES"
      elif [ "$SKIP_SKILL_MERGE" = true ]; then
        echo "Skipping ai-kit skill merge into $label (skip_skill_merge=true)"
      elif ! has_aikit_links "$dir"; then
        echo "No ai-kit skill links in $label — nothing to repair (plugin serves them)"
      else
        merge_skills "$dest_parent" "$label" "$PRIMITIVES"
      fi
      ;;
    agents)
      if has_aikit_links "$dir"; then
        merge_agents "$dest_parent" "$label" "$PRIMITIVES"
      else
        echo "No ai-kit agent links in $label — nothing to repair (plugin serves them)"
      fi
      ;;
    commands)
      if has_aikit_links "$dir"; then
        merge_commands "$dest_parent" "$label" "$PRIMITIVES"
      else
        echo "No ai-kit command links in $label — nothing to repair (plugin serves them)"
      fi
      ;;
  esac
}

# Once ~/.agents/skills serves ai-kit, the project's own ai-kit links there are
# duplicates. Only symlinks into ai-kit go; real dirs and foreign links stay.
prune_cursor_project_skills() {
  local dir="$TARGET/.cursor/skills" link global
  if [ -L "$dir" ]; then
    aikit_skill_link "$dir" && command rm -f "$dir" && echo "Removed .cursor/skills link (served by ~/.agents/skills)"
    return 0
  fi
  [ -d "$dir" ] || return 0
  for link in "$dir"/*; do
    global="${HOME}/.agents/skills/$(basename "$link")"
    aikit_skill_link "$link" && [ -e "$global" ] && aikit_skill_link "$global" && command rm -f "$link"
  done
  rmdir "$dir" 2>/dev/null && echo "Removed empty .cursor/skills (served by ~/.agents/skills)"
  return 0
}

echo ""
echo "Repairing project links against v${VERSION}…"
repair_links "$TARGET/.claude" ".claude/skills" skills
repair_links "$TARGET/.agents" ".agents/skills" skills
if cursor_global_holds_skills; then
  prune_cursor_project_skills
else
  repair_links "$TARGET/.cursor" ".cursor/skills" skills
fi
repair_links "$TARGET/.claude" ".claude/agents" agents
repair_links "$TARGET/.claude" ".claude/commands" commands
repair_links "$TARGET/.cursor" ".cursor/commands" commands

# The header must name this file: a renamed copy is the project's own rule.
is_generated_rule() {
  local src
  src="$(head -10 "$1" | sed -n 's|^<!-- Generated by ai-kit\( @ [^ ]*\)\{0,1\} from standards/rules/\([^ ]*\)\.mini\.md.*|\2|p')"
  [ -n "$src" ] && case "$1" in */"${src##*/}".md|*/"${src##*/}".mdc) ;; *) false ;; esac
}

# Any subdirectory counts: a rule that only moved is not a removed rule.
rule_source_exists() {
  local base f
  base="$(basename "$1")"
  for f in "$AIKIT/standards/rules/$base".{mini,nano}.md "$AIKIT/standards/rules"/*/"$base".{mini,nano}.md; do
    [ -f "$f" ] && return 0
  done
  return 1
}

# The names emit-rules.sh --rules accepts.
rule_resolves() {
  local f
  for f in "$AIKIT/standards/rules/$1".{mini,nano}.md "$AIKIT/standards/rules/feedback/$1".{mini,nano}.md; do
    [ -f "$f" ] && return 0
  done
  return 1
}

# --no-filters: a clean filter can make an edited file hash like the commit.
in_git_head() {
  local dir base committed
  dir="$(dirname "$1")" base="$(basename "$1")"
  committed="$(git -C "$dir" rev-parse -q --verify "HEAD:./$base" 2>/dev/null)" || return 1
  [ "$committed" = "$(git -C "$dir" hash-object --no-filters -- "$base")" ]
}

RULE_BACKUPS="${HOME}/.claude/.backups/$(date -u +%Y%m%dT%H%M%SZ)/$(basename "$TARGET")"
gone_rules=""

# Delete the generated copy of a rule the kit removed or moved. A pathless
# leftover would load every session forever.
remove_gone_rule() {
  local rel="${1#"$TARGET/"}" name="$2" reason="source no longer in standards/rules" backup
  rule_source_exists "$name" && reason="this path is not one the kit writes; add the rule again with /ai:recommend-rules"
  case "$(cd "$(dirname "$1")" && pwd -P)/" in
    "$(cd "$TARGET" && pwd -P)"/*) ;;
    *) echo "kept: $rel, a link puts it outside the project; $reason"; return 0 ;;
  esac
  if ! in_git_head "$1"; then
    backup="$RULE_BACKUPS/$rel"
    if [ ! -e "$backup" ] && mkdir -p "$(dirname "$backup")" && command cp "$1" "$backup"; then
      echo "backup: $backup"
    else
      echo "kept: $rel, the backup to $backup failed; $reason"
      return 0
    fi
  fi
  command rm -f "$1"
  gone_rules="${gone_rules}${name}"$'\n'
  echo "removed: $rel — generated by ai-kit, $reason"
}

kit_rules=1
compgen -G "$AIKIT/standards/rules/*.mini.md" >/dev/null ||
  { kit_rules=""; echo "warn: no rules in $AIKIT/standards/rules (broken install?), rule copies left alone"; }

# Re-emit the Claude Code rules the project already carries, so an emitter
# change (paths: frontmatter, #182) reaches the emitted copies — only files
# generated by ai-kit whose source still exists; hand-written files in
# .claude/rules/ are left alone. Names follow emit-rules.sh: bare for
# standards/rules/ and feedback/, `external/<slug>` for the external subdir.
if [ -n "$kit_rules" ] && [ -d "$TARGET/.claude/rules" ]; then
  reemit="" kept="" served=""
  global_rules_served && served=1
  while IFS= read -r f; do
    is_generated_rule "$f" || continue
    name="${f#"$TARGET/.claude/rules/"}"; name="${name%.md}"
    rule_resolves "$name" || { remove_gone_rule "$f" "$name"; continue; }
    # The global link loads this rule already. A copy goes only when it equals
    # what a release emitted, ignoring just the frontmatter and the emitter's
    # header lines; any other copy may hold hand edits, so it is neither deleted
    # nor re-emitted over.
    if [ -n "$served" ] && [ -f "${HOME}/.claude/rules/ai-kit/${name}.md" ]; then
      if grep -qxF -- "$name $(python3 "$SCRIPT_BIN/lib/rule-checksums.py" hash "$f")" "$AIKIT/standards/rule-checksums.txt" 2>/dev/null; then
        command rm -f "$f"
        echo "removed: .claude/rules/${name}.md — a released version, ~/.claude/rules/ai-kit serves it"
      else
        kept="${kept}  .claude/rules/${name}.md"$'\n'
      fi
      continue
    fi
    reemit="${reemit:+$reemit,}$name"
  done < <(find "$TARGET/.claude/rules" -name '*.md' ! -path $'*\n*' -type f | sort)
  if [ -n "$kept" ]; then
    echo ""
    echo "Kept universal rule copies that match no released version (edited by hand?). ~/.claude/rules/ai-kit loads these rules too; merge your edits elsewhere and delete the copy:"
    printf '%s' "$kept"
  fi
  if [ -n "$reemit" ]; then
    echo ""
    echo "Re-emitting $(printf '%s\n' "$reemit" | tr ',' '\n' | wc -l | tr -d ' ') Claude Code rule(s) against v${VERSION}…"
    "$AIKIT/bin/emit-rules.sh" "$TARGET" --rules "$reemit" --agents claude-code >/dev/null || echo "warn: emit-rules.sh failed (non-fatal)"
  fi
fi

if [ -n "$kit_rules" ] && [ -d "$TARGET/.cursor/rules" ]; then
  while IFS= read -r f; do
    is_generated_rule "$f" || continue
    name="${f#"$TARGET/.cursor/rules/"}"; name="${name%.mdc}"
    rule_source_exists "$name" || remove_gone_rule "$f" "$name"
  done < <(find "$TARGET/.cursor/rules" -name '*.mdc' ! -path $'*\n*' -type f | sort)
fi

# A row whose copy went in an earlier upgrade is known only from the checksum
# list. A row that neither names may be the project's own, so it stays.
if [ -n "$kit_rules" ] && [ -f "$TARGET/docs/agents/active-rules.md" ]; then
  stale=" "
  while IFS= read -r name; do
    case "$name" in ''|*' '*) continue ;; esac
    [ -e "$TARGET/.claude/rules/$name.md" ] || [ -e "$TARGET/.cursor/rules/$name.mdc" ] ||
      rule_source_exists "$name" || stale="${stale}${name} "
  done < <({ printf '%s' "$gone_rules"; cut -d' ' -f1 "$AIKIT/standards/rule-checksums.txt" 2>/dev/null; } | sort -u)
  remove_generic_rows "$TARGET" "$stale" || echo "warn: could not clean docs/agents/active-rules.md (non-fatal)"
fi

# These hooks ship in the plugin's hooks.json now (#205); a copy left in the
# project would fire next to the plugin's and never receive fixes.
# Unwire before removing: settings.json must never point at a missing script.
for script in "${PLUGIN_HOOK_SCRIPTS[@]}"; do
  unwire_hook "$TARGET/.claude/settings.json" "$script" || { echo "warn: could not unwire $script, copy kept (non-fatal)"; continue; }
  if [ -f "$TARGET/.claude/hooks/$script" ]; then
    command rm -f "$TARGET/.claude/hooks/$script"
    echo "removed: .claude/hooks/$script, the plugin serves this hook now"
  fi
done

echo ""
echo "Run: $AIKIT/bin/verify-setup.sh $TARGET --strict"
