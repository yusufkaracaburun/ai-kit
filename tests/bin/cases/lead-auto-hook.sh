#!/usr/bin/env bash
set -euo pipefail
AIKIT="$(cd "$(dirname "$0")/../../.." && pwd)"
# shellcheck source=../lib/harness.sh
source "$AIKIT/tests/bin/lib/harness.sh"

HOOK="$AIKIT/bin/hooks/peer-sessions-check.sh"
CLAIM="$AIKIT/bin/ai-kit-claim.sh"

# Throwaway HOME: fake session registry and claims dir, no real peers leak in.
TMP_H=$(mktemp -d)
export HOME="$TMP_H"
unset CLAUDE_CONFIG_DIR AI_KIT_SESSION_ID CLAUDE_ENV_FILE
export CLAUDE_CODE_ENTRYPOINT=cli
REG="$TMP_H/.claude/sessions"
CLAIMS="$TMP_H/.config/ai-kit/claims"
mkdir -p "$REG"

REPO_A="$TMP_H/demo-app"
REPO_B="$TMP_H/demo-api"
REPO_C="$TMP_H/demo-plain"
REPO_D="$TMP_H/demo-race"
for r in "$REPO_A" "$REPO_B" "$REPO_C" "$REPO_D"; do mkdir -p "$r"; git -C "$r" init -q -b main; done
# Only projects set up with the kit get an automatic lead; the marker is untracked, as in real setups.
for r in "$REPO_A" "$REPO_B" "$REPO_D"; do echo '{}' > "$r/.ai-kit-setup"; done
git -C "$REPO_A" commit -q --allow-empty -m init

PIDS=()
registry() {
  # registry <session_id> <name> <cwd> [extra json]: a live session backed by its own sleeper
  sleep 300 &
  PIDS+=("$!")
  printf '{"pid":%s,"sessionId":"%s","cwd":"%s","name":"%s"%s,"status":"idle","updatedAt":%s000}\n' \
    "$!" "$1" "$3" "$2" "${4:-}" "$(date +%s)" > "$REG/$!.json"
}
cleanup() { kill "${PIDS[@]}" 2>/dev/null || true; wait 2>/dev/null; rm -rf "$TMP_H"; }
trap cleanup EXIT

start() {
  # start <session_id> <cwd> [source] [extra json] -> additionalContext
  bash "$HOOK" <<<'{"session_id":"'"$1"'","cwd":"'"$2"'","hook_event_name":"SessionStart","source":"'"${3:-startup}"'"'"${4:-}"'}' |
    python3 -c 'import json,sys
raw = sys.stdin.read().strip()
if raw:
    print(json.loads(raw)["hookSpecificOutput"]["additionalContext"])' 2>/dev/null || true
}
role_of() { sed -n 's/^role: //p' "$CLAIMS/$1.md" 2>/dev/null | head -1; }
root_of() { dirname "$(git -C "$1" rev-parse --path-format=absolute --git-common-dir)"; }
lock_of() { echo "$CLAIMS/.lead-$(printf %s "$(root_of "$1")" | cksum | cut -d" " -f1).lock"; }
marked() { mkdir -p "$TMP_H/$1"; git -C "$TMP_H/$1" init -q -b main; echo '{}' > "$TMP_H/$1/.ai-kit-setup"; echo "$TMP_H/$1"; }
LEAD_TAIL=' As lead it delegates code, tests and design to subagents and the lead guard denies them on this thread; to do the work yourself, run `ai-kit-claim.sh set role=build`.'

echo "=== lead-auto: first session on a repo is lead, second is not ==="
# section: lead-auto-first
registry s1 first-app "$REPO_A"
OUT1=$(start s1 "$REPO_A")
registry s2 second-app "$REPO_A"
OUT2=$(start s2 "$REPO_A")
assert "first session holds role=lead" '[ "$(role_of s1)" = lead ]'
assert "second session holds no lead role" '[ "$(role_of s2)" != lead ]'
assert "first context opens with the lead role line" '[ "$(head -1 <<<"$OUT1")" = "ai-kit role: this session is lead of demo-app.$LEAD_TAIL" ]'
assert "claim records the main checkout root" 'grep -qx "root: $(root_of "$REPO_A")" "$CLAIMS/s1.md"'
assert "claim records the entrypoint" 'grep -qx "entrypoint: cli" "$CLAIMS/s1.md"'
assert "second context names the lead" 'head -1 <<<"$OUT2" | grep -qF "ai-kit role: first-app (session s1) is lead of demo-app; this session is not lead."'

echo "=== lead-auto: each repo has its own lead ==="
# section: lead-auto-repo
registry s3 api-app "$REPO_B"
OUT3=$(start s3 "$REPO_B")
assert "session in a second repo becomes its lead" '[ "$(role_of s3)" = lead ]'
assert "its context says lead of the second repo" 'head -1 <<<"$OUT3" | grep -qF "is lead of demo-api."'
for d in "$TMP_H/x/proj" "$TMP_H/y/proj"; do mkdir -p "$d"; git -C "$d" init -q -b main; echo '{}' > "$d/.ai-kit-setup"; done
registry p1 proj-x "$TMP_H/x/proj"
start p1 "$TMP_H/x/proj" >/dev/null
registry p2 proj-y "$TMP_H/y/proj"
OUTP2=$(start p2 "$TMP_H/y/proj")
assert "two projects with the same folder name each get their own lead" '[ "$(role_of p1)" = lead ] && [ "$(role_of p2)" = lead ] && head -1 <<<"$OUTP2" | grep -qF "this session is lead of proj."'
mkdir -p "$REPO_A/src"
registry s4 sub-app "$REPO_A/src"
start s4 "$REPO_A/src" >/dev/null
assert "session in a subdirectory joins the repo, not a new lead" '[ "$(role_of s4)" != lead ] && grep -qx "repo: demo-app" "$CLAIMS/s4.md"'
git -C "$REPO_A" worktree add -q "$TMP_H/wt-feature" -b feat/x
registry s10 wt-app "$TMP_H/wt-feature"
OUT10=$(start s10 "$TMP_H/wt-feature")
assert "session in a linked worktree joins the marked repo's lead" '[ "$(role_of s10)" != lead ] && head -1 <<<"$OUT10" | grep -qF "first-app (session s1) is lead of demo-app"'

echo "=== lead-auto: a symlinked folder is the same project ==="
# section: lead-auto-symlink
NG="$TMP_H/plain-marked"
mkdir -p "$NG"
echo '{}' > "$NG/.ai-kit-setup"
ln -s "$NG" "$TMP_H/link-marked"
registry n1 plain-real "$NG"
start n1 "$NG" >/dev/null
registry n2 plain-link "$TMP_H/link-marked"
start n2 "$TMP_H/link-marked" >/dev/null
assert "non-git folder reached through a symlink gets the first session's lead" '[ "$(role_of n1)" = lead ] && [ "$(role_of n2)" != lead ]'
assert "both claims record the physical root" '[ "$(sed -n "s/^root: //p" "$CLAIMS/n2.md")" = "$(cd -P "$NG" && pwd)" ] && [ "$(sed -n "s/^root: //p" "$CLAIMS/n1.md")" = "$(cd -P "$NG" && pwd)" ]'
ln -s "$REPO_A" "$TMP_H/link-app"
registry n3 app-link "$TMP_H/link-app"
start n3 "$TMP_H/link-app" >/dev/null
assert "git repo reached through a symlink joins its lead" '[ "$(role_of n3)" != lead ] && grep -qx "root: $(cd -P "$REPO_A" && pwd)" "$CLAIMS/n3.md"'
SR="$TMP_H/sym-real"
mkdir -p "$SR"
echo '{}' > "$SR/.ai-kit-setup"
ln -s "$SR" "$TMP_H/sym-link"
# A lead that started before the update stored the symlink path as its root.
printf -- '---\nrepo: sym-link\nroot: %s\ncwd: %s\nrole: lead\n---\n' "$TMP_H/sym-link" "$TMP_H/sym-link" > "$CLAIMS/n4.md"
registry n4 sym-old-lead "$TMP_H/sym-link"
registry n5 sym-via-link "$TMP_H/sym-link"
start n5 "$TMP_H/sym-link" >/dev/null
registry n6 sym-via-real "$SR"
start n6 "$SR" >/dev/null
assert "lead with a stored symlink root stays the only lead" '[ "$(role_of n5)" != lead ] && [ "$(role_of n6)" != lead ]'

echo "=== lead-auto: a lead claim written before root existed ==="
# section: lead-auto-oldclaim
O1=$(marked old-a)
mkdir -p "$O1/src"
printf -- '---\nrepo: src\ncwd: %s\nrole: lead\n---\n' "$O1/src" > "$CLAIMS/o1.md"
registry o1 old-lead-a "$O1/src"
registry o2 new-a "$O1"
OUTO2=$(start o2 "$O1")
assert "old lead claim whose cwd lies inside the root is the project's lead" '[ "$(role_of o2)" != lead ] && head -1 <<<"$OUTO2" | grep -qF "old-lead-a (session o1) is lead of old-a"'
O3=$(marked old-b)
printf -- '---\nrepo: old-b\nrole: lead\n---\n' > "$CLAIMS/o3.md"
registry o3 old-lead-b "$O3"
registry o4 new-b "$O3"
start o4 "$O3" >/dev/null
assert "old lead claim without cwd counts by its repo name" '[ "$(role_of o4)" != lead ]'
O5=$(marked old-c)
mkdir -p "$TMP_H/elsewhere/old-c"
printf -- '---\nrepo: old-c\ncwd: %s\nrole: lead\n---\n' "$TMP_H/elsewhere/old-c" > "$CLAIMS/o5.md"
registry o5 old-lead-c "$TMP_H/elsewhere/old-c"
registry o6 new-c "$O5"
start o6 "$O5" >/dev/null
assert "old lead claim: cwd outside the root wins over a matching repo name" '[ "$(role_of o6)" = lead ]'

echo "=== lead-auto: no setup marker, no automatic lead ==="
# section: lead-auto-unmarked
registry s11 plain-app "$REPO_C"
OUT11=$(start s11 "$REPO_C")
assert "first session in an unmarked repo gets no role" '[ -z "$(role_of s11)" ]'
assert "its context does not say it is lead" '! grep -q "is lead of\|this session is lead" <<<"$OUT11"'
assert "its context keeps the pointer to setting the role by hand" 'grep -q "set role=lead" <<<"$OUT11"'

echo "=== lead-auto: resume keeps the role ==="
# section: lead-auto-resume
OUT1R=$(start s1 "$REPO_A" resume)
OUT2R=$(start s2 "$REPO_A" compact)
assert "resumed lead keeps role=lead" '[ "$(role_of s1)" = lead ] && head -1 <<<"$OUT1R" | grep -qF "this session is lead"'
assert "resumed non-lead stays non-lead" '[ "$(role_of s2)" != lead ] && head -1 <<<"$OUT2R" | grep -qF "first-app (session s1) is lead"'
RB=$(marked role-body)
registry b1 role-body "$RB"
printf -- '---\nrole: build\n---\nrole: lead\n' > "$CLAIMS/b1.md"
OUTB=$(start b1 "$RB" resume)
assert "a role: line outside the frontmatter is not the role" 'head -1 <<<"$OUTB" | grep -qF "this session is not lead (role=build)"'
assert "one lead claim on the repo after resumes" '[ "$(grep -lx "role: lead" "$CLAIMS"/*.md | xargs grep -lx "repo: demo-app" | wc -l | tr -d " ")" -eq 1 ]'

echo "=== lead-auto: sessions that never become lead ==="
# section: lead-auto-skip
registry s5 api-sub "$REPO_B"
"$CLAIM" --session s3 release
start s5 "$REPO_B" startup ',"agent_id":"a1","agent_type":"builder"' >/dev/null
assert "payload with agent_id takes no lead role" '[ "$(role_of s5)" != lead ]'
OUTA=$(start s1 "$REPO_A/src" startup ',"agent_id":"a2","agent_type":"builder"')
assert "subagent payload with the lead's session id gets no role line" '! grep -q "lead" <<<"$OUTA"'
assert "subagent payload leaves the parent's claim alone" '[ "$(role_of s1)" = lead ] && grep -qx "cwd: $REPO_A" "$CLAIMS/s1.md"'
registry s6 api-print "$REPO_B"
CLAUDE_CODE_ENTRYPOINT=sdk-cli start s6 "$REPO_B" >/dev/null
assert "headless run (entrypoint sdk-cli) takes no lead role" '[ "$(role_of s6)" != lead ] && grep -qx "entrypoint: sdk-cli" "$CLAIMS/s6.md"'
registry s12 api-unset "$REPO_B"
env -u CLAUDE_CODE_ENTRYPOINT bash -c "$(declare -f start); HOOK='$HOOK' start s12 '$REPO_B'" >/dev/null
assert "unset entrypoint takes no lead role" '[ -z "$(role_of s12)" ]'
registry s13 api-ide "$REPO_B"
CLAUDE_CODE_ENTRYPOINT=claude-vscode start s13 "$REPO_B" >/dev/null
assert "other entrypoint takes no lead role" '[ -z "$(role_of s13)" ]'

echo "=== lead-auto: the registry kind must agree with the entrypoint ==="
# section: lead-auto-kind
K1=$(marked kind-1)
registry k1 kind-cli "$K1" ',"kind":"interactive","entrypoint":"cli"'
start k1 "$K1" >/dev/null
assert "kind interactive + entrypoint cli -> lead" '[ "$(role_of k1)" = lead ]'
K2=$(marked kind-2)
registry k2 kind-bg "$K2" ',"kind":"background","entrypoint":"cli"'
start k2 "$K2" >/dev/null
assert "registry kind other than interactive -> no lead, even with entrypoint cli" '[ -z "$(role_of k2)" ]'
K3=$(marked kind-3)
registry k3 kind-print "$K3" ',"kind":"interactive"'
CLAUDE_CODE_ENTRYPOINT=sdk-cli start k3 "$K3" >/dev/null
assert "kind interactive but environment says sdk-cli -> no lead" '[ -z "$(role_of k3)" ]'
K4=$(marked kind-4)
registry k4 kind-regent "$K4" ',"kind":"interactive","entrypoint":"sdk-cli"'
start k4 "$K4" >/dev/null
assert "kind interactive but registry entrypoint sdk-cli -> no lead" '[ -z "$(role_of k4)" ]'
K5=$(marked kind-5)
registry k5 kind-noenv "$K5" ',"kind":"interactive","entrypoint":"cli"'
env -u CLAUDE_CODE_ENTRYPOINT bash -c "$(declare -f start); HOOK='$HOOK' start k5 '$K5'" >/dev/null
assert "kind interactive and no entrypoint in the environment -> lead" '[ "$(role_of k5)" = lead ]'
# A stale registry file of an earlier process with the same session id; 0.json sorts first.
K6=$(marked kind-6)
registry k6 kind-stale-bg "$K6" ',"kind":"interactive","entrypoint":"cli"'
printf '{"pid":99999999,"sessionId":"k6","cwd":"%s","kind":"background","entrypoint":"cli"}\n' "$K6" > "$REG/0.json"
start k6 "$K6" >/dev/null
assert "stale registry entry with another kind is ignored (live says interactive)" '[ "$(role_of k6)" = lead ]'
K7=$(marked kind-7)
registry k7 kind-stale-int "$K7" ',"kind":"background","entrypoint":"cli"'
printf '{"pid":99999999,"sessionId":"k7","cwd":"%s","kind":"interactive","entrypoint":"cli"}\n' "$K7" > "$REG/0.json"
start k7 "$K7" >/dev/null
assert "stale interactive entry does not make a background session lead" '[ -z "$(role_of k7)" ]'
command rm -f "$REG/0.json"

echo "=== lead-auto: a freed role goes to the next session ==="
# section: lead-auto-free
registry s7 api-next "$REPO_B"
start s7 "$REPO_B" >/dev/null
assert "released lead claim -> next session becomes lead" '[ "$(role_of s7)" = lead ]'
"$CLAIM" --session s1 set role=build >/dev/null
assert "set role=build keeps working for the old lead" '[ "$(role_of s1)" = build ]'
registry s8 next-app "$REPO_A"
start s8 "$REPO_A" >/dev/null
assert "lead who switched to build frees the role" '[ "$(role_of s8)" = lead ]'
kill "${PIDS[0]}" 2>/dev/null; wait "${PIDS[0]}" 2>/dev/null || true
"$CLAIM" --session s8 set role=review >/dev/null
"$CLAIM" --session s1 set role=lead >/dev/null
registry s9 after-crash "$REPO_A"
start s9 "$REPO_A" >/dev/null
assert "lead claim of a dead session does not block the role" '[ "$(role_of s9)" = lead ]'

echo "=== lead-auto: a running session is told when the lead left ==="
# section: lead-auto-leadless
NL=$(marked nolead)
TAKE='`ai-kit-claim.sh set role=lead` takes it'
registry m1 nolead-lead "$NL"
start m1 "$NL" >/dev/null
registry m2 nolead-build "$NL"
start m2 "$NL" >/dev/null
"$CLAIM" --session m2 set role=build >/dev/null
assert "show names no missing lead while the lead is live" '! "$CLAIM" --session m2 show | grep -qF "no live lead"'
"$CLAIM" --session m1 release
SHOWM=$("$CLAIM" --session m2 show)
assert "show of a non-lead says the project has no lead and how to take it" '[ "$(grep -cF "ai-kit role: no live lead on nolead; $TAKE." <<<"$SHOWM")" -eq 1 ]'
OUTM=$(start m2 "$NL" resume)
assert "context of a non-lead says how to take the free role, once" 'head -1 <<<"$OUTM" | grep -qF "no live lead on nolead" && [ "$(grep -cF "$TAKE" <<<"$OUTM")" -eq 1 ]'
assert "the non-lead keeps its role" '[ "$(role_of m2)" = build ]'

echo "=== lead-auto: one lead when sessions start together ==="
# section: lead-auto-lock
registry r1 race-1 "$REPO_D"
registry r2 race-2 "$REPO_D"
sleep 300 &
PIDS+=("$!")
ln -s "$!" "$(lock_of "$REPO_D")"
OUTL=$(start r1 "$REPO_D")
assert "a lock held by a live process keeps the role untaken" '[ -z "$(role_of r1)" ]'
assert "busy lock -> role line says how to take the role" 'head -1 <<<"$OUTL" | grep -qF "(lead lock busy; \`ai-kit-claim.sh set role=lead\` to take it)"'
kill "$!" 2>/dev/null; wait "$!" 2>/dev/null || true
start r1 "$REPO_D" >/dev/null
assert "a lock left by a dead process is taken over" '[ "$(role_of r1)" = lead ] && [ ! -e "$(lock_of "$REPO_D")" ]'
"$CLAIM" --session r1 release
start r1 "$REPO_D" >/dev/null &
J1=$!
start r2 "$REPO_D" >/dev/null &
wait "$J1" "$!"
assert "two sessions started together -> exactly one lead" '[ "$(grep -lx "role: lead" "$CLAIMS/r1.md" "$CLAIMS/r2.md" 2>/dev/null | wc -l | tr -d " ")" -eq 1 ]'

echo "=== lead-auto: no readable registry, no automatic lead ==="
# section: lead-auto-noregistry
"$CLAIM" --session r1 release
"$CLAIM" --session r2 release
mv "$REG" "$TMP_H/reg-away"
start r1 "$REPO_D" >/dev/null
start r2 "$REPO_D" >/dev/null
assert "without a registry neither session takes the role" '[ -z "$(role_of r1)" ] && [ -z "$(role_of r2)" ]'
mv "$TMP_H/reg-away" "$REG"

print_summary_and_exit
