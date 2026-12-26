#!/usr/bin/env bash
# Claude Code PreToolUse hook: a lead session coordinates, it never makes work.
# A lead (claim role=lead, bin/ai-kit-claim.sh) still did design edits, browser
# runs and store writes inline with the prose rule loaded, so this is a gate:
# work tool calls from the lead's main thread (no agent_id) are denied, naming
# the subagent to hand them to. Memo, temp-dir and Claude Code settings-file
# (.claude/settings.json, .claude/settings.local.json) writes pass, and so do
# coordination and ship actions (ADR-0017, 2026-11-25 and 2026-12-12): CONTEXT.md,
# docs/decisions.md, docs/roadmap.md, docs/adr/*.md and a CHANGELOG.md in HEAD of
# the session's repo, .agents/research/<topic>/*.md there, a second account's memo dir
# linked into ~/.claude/projects, Chrome screenshots, and the Bash forms that lib/lead-allow.pl
# proves and takes out before the patterns run. A Bash form it cannot read falls
# back to the patterns. Without perl nothing is taken out.
# Coordination forms it proves: open -a <browser> <http(s) or .html>, gh issue reopen, a gh api
# sub-issue add, env -u before gh, php artisan route:list|migrate:status|about, wrangler d1
# execute with one SELECT, any sed -i or perl -pi script on one memo file, and $VAR set in
# the same call to a memo or temp path.
# Project checks it proves: one test file in the repo (vitest run, jest, pest, phpunit,
# php artisan test, flutter test --no-pub, dart test), eslint without --fix, tsc
# --noEmit, prettier --check, pint --test, phpstan analyse, dart/flutter analyze, a
# bare lint or typecheck script, gh release create, git tag [-a -m], release-it;
# these tools, e2e runs, builds and installs stay work behind a wrapper (nice, env,
# time, timeout, sudo, caffeinate, command, exec, eval, xargs, a shell), in a pipe
# or here-string into a shell, in the body of a command substitution, a shell -c
# body or eval. A subagent may not change the session's claim.
# Known limits. The guard knows work by name; a tool it does not name passes:
# - builds, installs and runners: `go build`, `pip install`, `pod install`, `docker compose up`;
# - write tools: `rsync`, `dd`, `truncate`, `patch`, `tar -x`, `unzip`, `install`, `ditto`, `find -delete`;
# - interpreter code: heredoc code, a script file, a pipe into `psql`, and -c/-e code whose write call
#   is not on the name list (`perl -e 'open F, ">x"'`);
# - gh writes off the list (`gh secret set`, `gh label create`, `gh run rerun`), `gh api` -f/-F/--input/--raw-field without -X;
# - writes outside the repo: `psql -c`, `git config`, `defaults write`, `crontab`, `osascript`;
# - a script written to a temp dir and run from there;
# - a command in `{ ...; }` or a function body, an if/then or do body, after `!`, or a quoted "git";
# - zsh-only syntax, as the guard reads bash: `repeat 1 ...`, `foreach i (1) ...; end`, `*(e:'...':)`, `>f case`;
# - a -c shell or option the -c check cannot see: `bash -c -- '...'`, `bash --rcfile x -c`, `"/bin/bash" -c`, `\bash -c`;
# - in a subagent, a claim write spelled around the check: a variable, a line continuation, `se""t`,
#   a quoted -c or eval body, the claim file itself;
# - a vitest or jest file argument, read as a filter that can match more files;
# - a package script (`pnpm lint`), whatever the project put in it;
# - npx fetching a missing runner, dart test fetching packages;
# - npx or wrangler with a read word last (`npx wrangler deploy list`);
# - deploys not known by name (`vercel --prod`, `ssh host ./deploy.sh`, `kubectl apply`);
# - an escaped or globbed script name, a for loop over tests/bin/cases;
# - a push to a remote or branch that deploys on push, any script named release.sh;
# - git mv, git rm, git checkout <rev> -- <path>, git pull, git worktree add, git plumbing;
# - writes through MCP tools other than Paper and Claude-in-Chrome (another browser MCP, a board card).
# Override: `ai-kit-claim.sh set role=build`.
# Always exits 0. Fails open (silent) without jq or python3, and for a lead without lib/hook-common.sh, on purpose.
# Wired for the plugin in workflow/hooks/hooks.json.

set -uo pipefail

payload="$(cat 2>/dev/null || true)"
[ -z "$payload" ] && exit 0

read_field() {
  if command -v jq >/dev/null 2>&1; then
    jq -r "$1 // empty" <<<"$payload" 2>/dev/null
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import sys, json
try:
    d = json.loads(sys.stdin.read())
except Exception:
    sys.exit(0)
keys = sys.argv[1].lstrip(".").split(".")
cur = d
for k in keys:
    if not isinstance(cur, dict):
        sys.exit(0)
    cur = cur.get(k)
    if cur is None:
        sys.exit(0)
print(cur if isinstance(cur, str) else "")' "$1" <<<"$payload" 2>/dev/null
  fi
}

deny() {
  if command -v jq >/dev/null 2>&1; then
    jq -n --arg r "$1" \
      '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  else
    local esc="${1//\\/\\\\}"
    esc="${esc//\"/\\\"}"
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$esc"
  fi
  exit 0
}

# Package runners pass only when the last non-flag word is a read verb
# (`npx wrangler d1 list`) and no script runner is named; a help/version flag
# passes only as the sole argument. HTTP clients pass unless they send a body
# or method; httpie body items (`a=1`, `n:=1`, `f@x`) imply POST.
# a command in front of a command, with its flags and their values
F='[^[:space:];&|]' S='[[:space:]]+'
V="[^-[:space:];&|]${F}*" O="--([A-Za-z-]+(=${F}*)?)?"
SHELL_W="(ba|z|da|k)?sh(${S}([-+]o${S}[A-Za-z]+|[-+][A-Za-z]+|--[A-Za-z-]+))*"
WRAPPER="nice(${S}(-n[[:space:]]*-?[0-9]+|-[0-9]+|--adjustment(=|${S})-?[0-9]+|--))*"
WRAPPER+="|env(${S}(-[uCP]${S}${V}|--(unset|chdir)${S}${V}|-[A-Za-z]${F}*|${O}|''|\"\"|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*))*"
WRAPPER+="|time(${S}(-[of]${S}${V}|-[A-Za-z]${F}*|${O}))*|nohup|g?timeout(${S}(-[ks]${S}${V}|--(kill-after|signal)${S}${V}|-[A-Za-z]${F}*|${O}))*${S}[0-9.]+[smhd]?"
WRAPPER+="|sudo(${S}(-[ugCDhpUTrt]${S}${V}|-[A-Za-z]${F}*|${O}))*|caffeinate(${S}(-[tw]${S}${V}|-[A-Za-z]${F}*|--))*|command(${S}-p)?|exec(${S}(-a${S}${V}|-[cl]+))*|eval"
WRAPPER+="|xargs(${S}(-[IndPLEsJRSa]${S}${V}|-[A-Za-z0-9]${F}*|${O}))*"
# bash regex needs seconds on a long call with this alternation, so wrappers_out drops it in perl
WRAPPER_WORD='(^|[^A-Za-z0-9_.-])(nice|(ba|z|da|k)?sh|env|time|nohup|g?timeout|sudo|caffeinate|command|exec|eval|xargs)([^A-Za-z0-9_.-]|$)'

segment_is_work() {
  local seg args i w url pm
  local lead='^[[:space:]$(`]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:]]*/)?'
  local read_verbs=' whoami list ls status info view show get describe audit outdated search why help doctor explain '
  local runners=' run run-script exec x dlx create '
  local http_write='[[:space:]](-X[[:space:]]*|--request[[:space:]=]+)(POST|PUT|PATCH|DELETE)|[[:space:]]-[A-Za-z]*[dFT]([[:space:]]|$)|[[:space:]]-d[^[:space:]]|--data|--form|--json|--upload-file|--post-|[[:space:]](POST|PUT|PATCH|DELETE)([[:space:]]|$)'
  local httpie_item='^[A-Za-z0-9_.-]+(=[^=]|=$|:=|@)'
  local wrapped="^[[:space:]\$(\`]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*(${SHELL_W}|${WRAPPER})[[:space:]]+(.*)$"
  while IFS= read -r seg; do
    seg="${seg%%[)\`]*}"
    [[ $seg =~ $WRAPPER_WORD ]] && while [[ $seg =~ $wrapped ]]; do seg="${BASH_REMATCH[${#BASH_REMATCH[@]} - 1]}"; done
    if [[ $seg =~ ${lead}(npx|bunx|npm|pnpm|yarn|bun|wrangler)([[:space:]]+(.*))?$ ]]; then
      pm="${BASH_REMATCH[3]}"
      read -r -a args <<<"${BASH_REMATCH[5]}"
      [[ $pm == npx && ${#args[@]} -gt 0 && ${args[0]} != -* ]] && args=("${args[@]:1}")
      [[ ${#args[@]} -eq 1 && " --help --version -h -v " == *" ${args[0]} "* ]] && continue
      w=""
      if [[ $pm == npx || $pm == bunx || $pm == wrangler ]]; then
        for ((i = ${#args[@]} - 1; i >= 0; i--)); do
          [[ $runners == *" ${args[i]} "* ]] && return 0
          [[ -z $w && ${args[i]} != -* ]] && w="${args[i]}"
        done
      else
        # a package manager's verb is its first word after the flags and their values
        for ((i = 0; i < ${#args[@]}; i++)); do
          case ${args[i]} in
            --filter|-F|-C|--dir|--prefix|-w|--workspace|--cwd) i=$((i + 1)) ;;
            -*) ;;
            workspace) [[ $pm == yarn ]] && i=$((i + 1)) || { w=workspace; break; } ;;
            *) w="${args[i]}"; break ;;
          esac
        done
        [[ $runners == *" $w "* ]] && return 0
      fi
      [[ $w == audit && ( " ${args[*]} " == *" --fix "* || " ${args[*]} " == *" fix "* ) ]] && return 0
      [[ $read_verbs == *" $w "* ]] || return 0
    elif [[ $seg =~ ${lead}(curl|wget|https?|httpie)([[:space:]]|$) ]]; then
      [[ $seg =~ $http_write ]] && return 0
      [[ $seg =~ ${lead}(https?|httpie)[[:space:]]+([^[:space:]].*) ]] || continue
      read -r -a args <<<"${BASH_REMATCH[4]}"
      url=""
      for w in "${args[@]}"; do
        if [[ -n $url ]]; then
          [[ $w =~ $httpie_item ]] && return 0
        elif [[ $w != -* && $w =~ [^A-Z] ]]; then
          url="$w"
        fi
      done
    fi
  done < <(tr ';&|' '\n\n\n' <<<"$1" | grep -E 'npx|npm|yarn|bun|wrangler|curl|wget|http')
  return 1
}

# 0 with the word's text in $text when it is one plain or quoted word that hides
# nothing: no quotes or backslash inside a name, no $'..', no lone variable, and
# no substitution in double quotes, whose output would run as code
word_text() {
  local w="$1" single="^'[^']*'$" double='^"[^"]*"$' plain='^[A-Za-z0-9_./:=+,@%-]+$'
  local var='^[$]([{]?[A-Za-z_][A-Za-z0-9_]*[}]?|[0-9@*#])$' glued="[A-Za-z0-9_]('[^']*'|\"[^\"]*\")|('[^']*'|\"[^\"]*\")[A-Za-z0-9_]"
  if [[ $w =~ $plain ]]; then text="$w"; return 0; fi
  [[ $w =~ $single || $w =~ $double ]] || return 1
  text="${w:1:${#w}-2}"
  [[ $w == \"* && ( $text == *'$('* || $text == *'`'* ) ]] && return 1
  ! [[ $text == *\\* || $text == *\$\'* || $text == *\$\"* || $text =~ $var || $text =~ $glued ]]
}

# 0 when a shell -c body or the words after eval are work or cannot be read;
# past 8 bodies the call counts as work, as each one costs a full judge
inner_is_work() {
  local rest="$1" words body text n=0
  local word="('[^']*'|\"[^\"]*\"|[^[:space:];&|'\"])+"
  local shell_c="(^|[;&|(\`[:space:]])([^[:space:];&|]*/)?${SHELL_W}[[:space:]]+-[A-Za-z]*c[A-Za-z]*[[:space:]]+(${word})"
  local evals="(^|[;&|(\`[:space:]])eval(([[:space:]]+${word})+)" next="^[[:space:]]+(${word})"
  while [[ $rest =~ $shell_c ]]; do
    words="${BASH_REMATCH[${#BASH_REMATCH[@]} - 2]}" rest="${rest#*"${BASH_REMATCH[0]}"}"
    [ $((n += 1)) -le 8 ] && word_text "$words" || return 0
    judge_all "$text" && return 0
  done
  rest="$1"
  while [[ $rest =~ $evals ]]; do
    words="${BASH_REMATCH[2]}" rest="${rest#*"${BASH_REMATCH[0]}"}" body=""
    [ $((n += 1)) -le 8 ] || return 0
    while [[ $words =~ $next ]]; do
      words="${words:${#BASH_REMATCH[0]}}"
      word_text "${BASH_REMATCH[1]}" || return 0
      body+=" $text"
    done
    judge_all "$body" && return 0
  done
  return 1
}

# the command heads without the wrappers in front of them, a shell excepted
wrappers_out() {
  perl -0777 -pe 'BEGIN { $w = shift } s/(^|[;&|(`\n])([ \t]*)(?:(?:[A-Za-z_]\w*=\S*[ \t]+)*(?:[^\s;&|]*\/)?(?:$w)[ \t]+)+/$1$2/g' "$WRAPPER"
}

# 0 when the call runs the claim script with a verb that writes, at a command head,
# behind wrappers or in a substitution. Quoted text with a space in it is an
# argument (`rg "ai-kit-claim.sh set"`), not a command.
claim_change() {
  [[ $1 == *ai-kit-claim* ]] || return 1
  local out
  claim_at_head "$1" && return 0
  [[ $1 == *'$('* || $1 == *'`'* ]] || return 1
  out="$(perl "$HOOK_DIR/../lib/lead-allow.pl" --bodies <<<"$1" 2>/dev/null)" || return 0
  while [ -n "$out" ]; do
    claim_at_head "${out%%$'\x1e'*}" && return 0
    out="${out#*$'\x1e'}"
  done
  return 1
}

claim_at_head() {
  local c nl=$'\n'
  local re="(^|[;&|(\`${nl}]|(if|then|else|elif|while|until|do|!|\{)[[:space:]])[[:space:]]*(([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|([^[:space:];&|]*/)?${SHELL_W})[[:space:]]+)*"
  re+="[\"']?[^[:space:];&|\"']*ai-kit-claim\.sh[\"']?([[:space:]]+(--session([[:space:]]+|=)[^[:space:];&|]+|--|-[A-Za-z-]+))*[[:space:]]+[\"']?(set|link|unlink|release)[\"']?([[:space:];&|)]|$)"
  c="$(perl -0777 -pe 's/("[^"]*"|\x27[^\x27]*\x27)/$1 =~ m{\s} ? q{""} : $1/ge' <<<"$1" 2>/dev/null | wrappers_out)"
  [[ $c =~ $re ]]
}

git_options_out() {
  sed -E 's/(^|[;&|(`[:space:]/])git([[:space:]]+(-[Cc][[:space:]]+[^[:space:];&|]+|--no-pager|-[pP]))+/\1git/g'
}

is_work_command() {
  # $1: the call, or the two texts of lead-allow.pl split by \x1f
  local cmd="${1%%$'\x1f'*}" re=""
  shopt -u nocasematch
  # A tool counts only at the head of a pipeline segment, after env assignments,
  # wrappers and a path prefix, so `grep pest` or `cat Pest.php` stay reads.
  local whole="$cmd"
  local pre="[[:space:]]*(([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|([^[:space:];&|]*/)?${SHELL_W})[[:space:]]+)*([^[:space:];&|]*/)?"
  local head="(^|[;&|(\`])${pre}"
  local end='($|[[:space:];&|)`])'
  re+="|git (commit|push|merge|rebase|cherry-pick|reset|restore|clean|add)|git checkout (\.|--)"
  re+="|git stash([[:space:]]+(push|pop|drop|apply|clear|save|branch|store|create))?[[:space:]]*($|[;&|)])"
  re+="|git branch ([^;&|]*[[:space:]])?(-[a-z]*d[a-z]*|--(delete|force))|git worktree remove|git (switch|revert|am)"
  re+="|git tag[[:space:]]+(-[adfsmu]|--(annotate|delete|force|sign|message|file)|[^-[:space:];&|])[^[:space:];&|]*"
  re+="|rm|sed -i|tee|mv|cp|chmod|touch|mkdir|ln"
  re+="|jest|vitest|playwright|pytest|python3? -m pytest|cargo (build|test|run|publish|install)|go test"
  re+="|pest|paratest|phpunit|php artisan|composer (install|update|require)|make"
  re+="|flutter (test|build|run|pub)|dart|patrol|maestro|xcodebuild|xcrun simctl boot|gradlew?|eas"
  re+="|gh (pr|issue|release|repo) (create|edit|merge|close|delete)|gh pr (comment|review)|gh issue (comment|reopen|transfer|lock|unlock)"
  re+="|gh api ([^;&|]*[[:space:]])?(-X|--method)[^[:space:];&|]*|gh workflow run|open -a|kill|pkill|killall"
  re="${head}(${re#|})${end}"
  # the full suite, the heavy-run queue and deploys; a quoted script path is judged on the raw text
  local exe="$head"
  local script="(run-all\.sh|ai-kit-heavy-run\.sh|[^[:space:];&|/\"']*deploy[^[:space:];&|/\"']*)"
  local heavy="${exe}${script}${end}" heavy_quoted="${exe}[\"']([^\"']*/)?${script}[\"']${end}"
  local deploy="${exe}(dep|kamal|fly|flyctl|envoy|firebase|netlify|vercel|serverless|sls|cap)[[:space:]]([^;&|]*[[:space:]])?deploy${end}"
  # test runners, linters, e2e, builds and installs behind the same wrappers;
  # the one-file, lint and release forms lead-allow.pl proved are gone by now
  local pm='((npx|bunx|pnpm|yarn|bun|npm)([[:space:]]+(exec|x|dlx|-[^[:space:];&|]+))*[[:space:]]+([^[:space:];&|]*/)?)?'
  local tool="${pm}(playwright|patrol|maestro|vitest|jest|pest|paratest|phpunit|eslint|prettier|pint|tsc|phpstan|release-it|dart|php[[:space:]]+artisan|(vite|next|astro|nuxt|ng|tsup|webpack)[[:space:]]+build|turbo[[:space:]]+(run[[:space:]]+)?build|nx[[:space:]]+(run|run-many|affected|build|test)|flutter[[:space:]]+(test|build|run|pub|analyze))@E@"
  tool+="|(npm|pnpm|yarn|bun)([[:space:]]+(run|run-script|-[^[:space:];&|]+))*[[:space:]]+(build|install|i|ci|add|test|update|upgrade|up|remove|rm|uninstall)@E@|composer[[:space:]]+(install|update|require|up|upgrade|u|remove)@E@"
  local checks="${exe}(${tool//@E@/$end})"
  # a shell -c body counts as work when a runner, build or install word appears anywhere in it
  local names='npx|bunx|npm|pnpm|yarn|bun|vitest|jest|playwright|patrol|maestro|pest|paratest|phpunit|eslint|prettier|pint|tsc|phpstan|release-it|artisan|flutter|dart|composer|vite|next|astro|nuxt|turbo|nx|gradlew?|xcodebuild|run-all\.sh|ai-kit-heavy-run\.sh'
  local shell_body="${exe}[\"']([^\"']*[^A-Za-z0-9_.\"'-])?($names)([^A-Za-z0-9_.-]|\$)"
  # a shell fed by a pipe or a here-string runs its input
  local pipe_sh="(^|[^|])\\|${pre}(ba|z|da|k)?sh${end}" here_sh="${head}(ba|z|da|k)?sh([[:space:]][^;&|]*)?<<<"

  # App Store Connect and Google Play CLIs: reads pass, everything else writes
  local asc="${head}(asc|gplay) " asc_read="${head}(asc|gplay) .* (get|list|read)"
  local apply="${head}git apply" apply_read="${head}git apply[^;&|]*--(check|stat|numstat|summary)"
  # redirect to a file; /dev/null and fd merges are stripped first. Proven
  # memo and temp targets are already gone; a call lead-allow.pl could not read
  # keeps the plain-text strip, unless a `..` could leave those dirs.
  local redirect='(>>|[[:space:]]>)' stripped
  stripped="$(sed -E 's#[0-9&]*>>? */dev/null##g; s#[0-9]*>&[0-9]##g' <<<"$cmd")"
  if [[ $1 != *$'\x1f'* && $cmd != *..* ]]; then
    [ -n "${TMPDIR:-}" ] && stripped="${stripped//"$TMPDIR"//tmp/}"
    stripped="${stripped//"$HOME"/\$HOME}"
    stripped="$(sed -E 's#\$\{?TMPDIR\}?#/tmp/#g; s#>>? *(/private)?/tmp/[^[:space:]]*##g; s#>>? *"?(\$\{?HOME\}?|~)/\.claude/[^[:space:]]*##g; s#>>? *"?([^[:space:]"]*/)?\.(agents/memory|planning)/[^[:space:]]*##g' <<<"$stripped")"
  fi

  # quoted text is an argument, not a command: `grep -E 'pest|gradle'`
  local unquoted
  unquoted="$(sed -E "s/'[^']*'/''/g; s/\"[^\"]*\"/\"\"/g" <<<"$cmd" | git_options_out)"
  # line starts count as command heads only through this second text
  if [[ $1 == *$'\x1f'* ]]; then
    unquoted+=$'\n;'"$(git_options_out <<<"${1#*$'\x1f'}")"
  else
    unquoted="$(tr '\n' ';' <<<"$unquoted")"
  fi
  if [[ $1 =~ $WRAPPER_WORD ]]; then
    cmd="$(wrappers_out <<<"$cmd")"
    unquoted="$(wrappers_out <<<"$unquoted")"
  fi

  segment_is_work "$unquoted" && return 0
  # in-place perl edits; case-sensitive so `perl -Ilib` stays a read
  [[ $unquoted =~ ${head}perl[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-[0-9lnpasw]*i ]] && return 0
  # forced branch moves; case-sensitive so `git branch -m` stays as it was
  [[ $unquoted =~ ${head}git\ branch\ ([^\;\&\|]*[[:space:]])?-[A-Za-z]*[MCf] ]] && return 0
  # inline interpreter code passes unless its script names a write, delete or process call
  local inline="(python[0-9.]*|node|perl)[[:space:]]+([^;&|'\"]*[[:space:]])?(-[A-Za-z]*[ce]|--eval)[[:space:]]*('[^']*'|\"[^\"]*\")"
  local write_call="write|append|unlink|remove|rmtree|rmdir|rename|os\.replace|(^|[^A-Za-z_])rm(Sync)?\(|mkdir|makedirs|touch|truncate|chmod|symlink|copy|move|system\(|subprocess|popen|exec(Sync|File|FileSync|v|ve|vp|l|lp)?\(|spawn|child_process|open\([^)]*,[[:space:]]*['\"][wax+]"
  [[ $unquoted =~ ${head}(python[0-9.]*|node|perl)[[:space:]] ]] && [[ $cmd =~ $inline ]] &&
    [[ ${BASH_REMATCH[4]} =~ $write_call ]] && return 0
  shopt -s nocasematch
  [[ $unquoted =~ $re || $unquoted =~ $heavy || $cmd =~ $heavy_quoted || $unquoted =~ $deploy ]] && return 0
  [[ $unquoted =~ $checks || $cmd =~ $shell_body || $unquoted =~ $pipe_sh || $unquoted =~ $here_sh ]] && return 0
  inner_is_work "$whole" && return 0
  [[ $cmd =~ $asc ]] && ! [[ $cmd =~ $asc_read ]] && return 0
  [[ $unquoted =~ $apply ]] && ! [[ $unquoted =~ $apply_read ]] && return 0
  [[ $stripped =~ $redirect ]] && return 0
  return 1
}

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"

# A subagent runs under its parent's session id, whatever the parent's role.
if [ -n "$(read_field '.agent_id')" ]; then
  [ "$(read_field '.tool_name')" = Bash ] && claim_change "$(read_field '.tool_input.command')" &&
    deny "lead-guard: a subagent must not change the session's claim. It runs under the parent session's id, so ai-kit-claim.sh set, link, unlink and release would rewrite the parent's claim. Report the change to the session that spawned you; show and lead pass."
  exit 0
fi

session="$(read_field '.session_id')"
[ -z "$session" ] && exit 0
# shellcheck source=../lib/hook-common.sh
. "$HOOK_DIR/../lib/hook-common.sh" 2>/dev/null || exit 0
[ "$(claim_role "$session")" = lead ] || exit 0

tool="$(read_field '.tool_name')"
cwd="$(read_field '.cwd')"
[ -z "$cwd" ] && cwd="$PWD"

# The call without what a lead may do (lib/lead-allow.pl). Fails when it cannot
# tell, and on control characters, which the mask uses itself.
without_allowed() {
  # shellcheck source=../lib/shell-mask.sh
  . "$HOOK_DIR/../lib/shell-mask.sh" 2>/dev/null || return 1
  [ "$(LC_ALL=C tr -d '\001-\010\013-\037' <<<"$1")" = "$1" ] || return 1
  mask_shell <<<"$1" | perl "$HOOK_DIR/../lib/lead-allow.pl" "$cwd" 2>/dev/null
}

# 0 when the call is work, after what lead-allow.pl proved is taken out
judge() {
  local left
  left="$(without_allowed "$1")" || left="${1//$'\x1f'/}"
  # bash needs seconds past this size, and a hook that times out allows
  [ "${#left}" -gt 65536 ] || is_work_command "$left"
}

# judge, and the body of each command substitution in the call
judge_all() {
  judge "$1" && return 0
  [[ $1 == *'$('* || $1 == *'`'* || $1 == *[\<\>]'('* ]] && substitution_is_work "$1"
}

# 0 when the body of a command substitution is work or cannot be read; the
# quoted ones are blanked before the patterns run
substitution_is_work() {
  local out body
  out="$(perl "$HOOK_DIR/../lib/lead-allow.pl" --bodies <<<"$1" 2>/dev/null)" || { why=unreadable; return 0; }
  while [ -n "$out" ]; do
    body="${out%%$'\x1e'*}" out="${out#*$'\x1e'}"
    judge "$body" && { why="$body"; return 0; }
  done
  return 1
}

# CONTEXT.md, docs/decisions.md, docs/roadmap.md or docs/adr/*.md at the root of
# the session's repo or of a worktree of it, or a CHANGELOG.md in HEAD at any depth there.
is_coordination_doc() {
  local top common nested=""
  [[ $1 == *..* ]] && return 1
  case "$1" in
    /*/.agents/research/*/*.md)
      top="${1%/.agents/research/*}"
      [[ ${1#"$top"/.agents/research/*/} != */* && ! -L $top/.agents && ! -L $top/.agents/research ]] || return 1 ;;
    /*/CONTEXT.md) top="${1%/CONTEXT.md}" ;;
    /*/docs/decisions.md|/*/docs/roadmap.md) top="${1%/docs/*}" ;;
    /*/docs/adr/*.md)
      top="${1%/docs/adr/*}"
      [[ ${1#"$top"/docs/adr/} != */* && ! -L $top/docs ]] || return 1 ;;
    /*/CHANGELOG.md) top="${1%/CHANGELOG.md}" nested=1 ;;
    *) return 1 ;;
  esac
  [ ! -L "$1" ] && [ ! -L "${1%/*}" ] || return 1
  if [ -n "$nested" ]; then
    # in HEAD, not only staged: `git mv` would otherwise make a rule file writable
    [ -n "$(git -C "$top" ls-tree --name-only HEAD -- CHANGELOG.md 2>/dev/null)" ] || return 1
  else
    [ -z "$(git -C "$top" rev-parse --show-prefix 2>/dev/null)" ] || return 1
  fi
  common="$(cd "$top" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null || echo /dev/null)" 2>/dev/null && pwd -P)" || return 1
  [ "$common" = "$(cd "$cwd" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null || echo /dev/null)" 2>/dev/null && pwd -P)" ]
}

# A second account's memo file, when its dir resolves into ~/.claude/projects.
linked_memo() {
  local dir="${1%/*}" projects
  [[ $1 == "$HOME"/.claude-hazarfan/projects/*/memory/?* && $1 != *..* && ! -L $1 ]] || return 1
  projects="$(cd "$HOME/.claude/projects" 2>/dev/null && pwd -P)" && [ -n "$projects" ] || return 1
  while [ ! -d "$dir" ]; do dir="${dir%/*}"; done
  [[ "$(cd "$dir" && pwd -P)/" == "$projects"/* ]]
}

case "$tool" in
  Edit|Write|MultiEdit|NotebookEdit)
    path="$(read_field '.tool_input.file_path')"
    [ -z "$path" ] && path="$(read_field '.tool_input.notebook_path')"
    case "$path" in
      */.agents/memory/*|*/.planning/*|"$HOME"/.claude/*|/tmp/*|/private/tmp/*|"${TMPDIR:-/tmp/}"*) exit 0 ;;
      # a settings change the user asked for (/update-config) is not execution work
      .claude/settings.json|.claude/settings.local.json|*/.claude/settings.json|*/.claude/settings.local.json) exit 0 ;;
    esac
    if [[ $path == */_temp/* ]]; then
      top="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)"
      [ -n "$top" ] && [[ $path == "$top"/_temp/* ]] && [ ! -L "$top/_temp" ] && exit 0
    fi
    [ "$tool" != NotebookEdit ] && is_coordination_doc "$path" && exit 0
    linked_memo "$path" && exit 0
    # the lead sets heavy-run weights and capacity there
    [ "$tool" != NotebookEdit ] && [ "$path" = "$HOME/.config/loadmaster/config.toml" ] && [ ! -L "$path" ] &&
      [ "$(cd "${path%/*}" 2>/dev/null && pwd -P)" = "$(cd "$HOME" && pwd -P)/.config/loadmaster" ] && exit 0
    ;;
  Bash)
    cmd="$(read_field '.tool_input.command')" why=""
    judge_all "$cmd" || exit 0
    ;;
  mcp__claude-in-chrome__computer)
    case "$(read_field '.tool_input.action')" in screenshot|zoom) exit 0 ;; esac
    ;;
  mcp__paper__create_file|mcp__paper__rename_resource|mcp__paper__create_page|mcp__paper__update_pages|\
  mcp__paper__arrange_pages|mcp__paper__set_comment_thread_status|mcp__paper__write_html|\
  mcp__paper__create_artboard|mcp__paper__delete_nodes|mcp__paper__set_text_content|mcp__paper__rename_nodes|\
  mcp__paper__update_styles|mcp__paper__duplicate_nodes|mcp__paper__move_nodes|mcp__paper__create_tokens|\
  mcp__paper__set_tokens) ;;
  mcp__claude-in-chrome__form_input|mcp__claude-in-chrome__navigate|\
  mcp__claude-in-chrome__javascript_tool|mcp__claude-in-chrome__shortcuts_execute|\
  mcp__claude-in-chrome__file_upload|mcp__claude-in-chrome__upload_image|\
  mcp__claude-in-chrome__tabs_create_mcp|mcp__claude-in-chrome__tabs_close_mcp|\
  mcp__claude-in-chrome__resize_window|mcp__claude-in-chrome__browser_batch) ;;
  *) exit 0 ;;
esac

# 0 when the segment passes once its shell variables hold a literal path. $vars:
# the VAR=path lines before it; an unknown one becomes a temp path.
# shortcut: a variable test file (`vitest run "$f"`) is not seen; try a file of the project if leads ask.
variable_is_cause() {
  local literal
  literal="$(perl -e 'my ($seg, $vars) = @ARGV;
    my %v = $vars =~ /^(\w+)=["\x27]?([^"\x27\n]*)/mg;
    $seg =~ s#\$(?!\{?(?:HOME|TMPDIR)\b)(?:\{(\w+)[^}]*\}|(\w+))#$v{$1 // $2} // "/tmp/ai-kit-literal"#ge;
    print $seg' "$1" "$vars" 2>/dev/null)"
  [ -n "$literal" ] && [ "$literal" != "$1" ] || return 1
  judge "$literal" || return 0
  # git add takes only files that exist
  [[ $1 =~ (^|[[:space:]/])git[[:space:]].*add[[:space:]] ]] || return 1
  literal="$(perl -e 'my ($seg, $dir, $file) = @ARGV;
    $seg =~ s{(\s-C\s+)\S*\$\S*}{$1$dir};
    $seg =~ s{\S*\$\S*}{$file}g;
    print $seg' "$1" "$cwd" "$HOOK_DIR/lead-guard.sh" 2>/dev/null)"
  [ -n "$literal" ] && ! judge "$literal"
}

# rejected <kind> <text>: the opening of the message, the rejected part and what to do about it
rejected() {
  local text="${2//[[:cntrl:]\`]/ }"
  local kill_re='^([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*([^[:space:]]*/)?(kill|pkill|killall)([[:space:]]|$)'
  if [[ $2 =~ $kill_re ]]; then
    way="Stopping your own background task? Use TaskStop with its task id. Else hand it to a subagent."
  elif [ "${#2}" -le 2000 ] && variable_is_cause "$2"; then
    way="The guard cannot read a shell variable here: use a literal path."
  fi
  [ "${#text}" -gt 80 ] && text="${text:0:77}..."
  what="Rejected $1: \`$text\` is work."
}

what="$tool is work." vars=""
way="Hand it to a subagent: ai:builder for code, ai:designer for Paper designs and UI, general-purpose for CLI, browser and store consoles."
# bash 3.2 splits a long command in seconds, and a hook that times out allows
if [ "${why:-}" = unreadable ]; then
  what="A command substitution in the call could not be read (unclosed, a case, or more than 8), so the call counts as work."
elif [ -n "${why:-}" ]; then
  rejected "command substitution" "$why"
elif [ "$tool" = Bash ] && [ "${#cmd}" -le 2000 ]; then
  segs="${cmd//&&/$'\n'}"; segs="${segs//||/$'\n'}"; segs="${segs//[;|]/$'\n'}"
  # ~37 ms a segment, and a hook that times out allows: look at the first 30 only
  n=0
  while IFS= read -r seg && [ $((n += 1)) -le 30 ]; do
    seg="${seg#"${seg%%[![:space:]]*}"}"; seg="${seg%"${seg##*[![:space:]]}"}"
    [ -n "$seg" ] || continue
    if [[ $seg =~ ^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*$ ]]; then vars+="$seg"$'\n'; fi
    judge "$vars$seg" || continue
    rejected segment "$seg"
    break
  done <<<"$segs"
fi

msg="lead-guard: $what $way This session is lead (claim role=lead) and never makes work. It keeps: reads, status commands, MCP reads, screenshots, peer messages, claims, memos; edits to .claude/settings*.json, CONTEXT.md, docs/decisions.md, docs/roadmap.md, docs/adr/*.md, .agents/research/<topic>/*.md and a tracked CHANGELOG.md; git add of literal files, git commit of the staged tree (no -a, --amend or paths), git push without force or delete, git worktree remove and git branch -d without force, git tag; gh issue create/edit/comment/close/reopen (also behind env -u), gh api sub-issue adds, ai-kit-issue-meta.sh, gh pr create, gh pr merge (no --delete-branch or --admin), gh release create, release-it, the release script; open -a <browser> <url or .html>, php artisan route:list/migrate:status/about, wrangler d1 execute with one SELECT; one test case file (bash tests/bin/cases/<name>.sh) or one test file (vitest run, jest, pest, phpunit, php artisan test, flutter test --no-pub, dart test); shellcheck, eslint without --fix, tsc --noEmit, prettier --check, pint --test, phpstan analyse, dart or flutter analyze, a lint or typecheck script. Work: code, tests, rules, skills, the full suite, end-to-end runs, builds, installs, heavy runs, deploys; browser actions and package runners count as work."
[ "$tool" = Bash ] && msg+=" Bash writes to memo and temp dirs (.agents/memory, .planning, ~/.claude, ~/.claude-hazarfan/projects/*/memory, /tmp, <repo>/_temp): redirect, mkdir, touch, sed -i, cp, rm with literal paths (\$HOME, \$TMPDIR and ~ resolve, a VAR=path set earlier in the call too except in cp and rm; recursive rm in temp dirs only; any sed -i or perl -pi script on one memo file), or the Write tool. Issue text: --body-file. Every segment must pass."
msg+=" Not the lead for this repo? \`ai-kit-claim.sh set role=build\`."

deny "$msg"
