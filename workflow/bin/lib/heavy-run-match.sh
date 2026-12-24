# shellcheck shell=bash
# What counts as a heavy run. heavy-run-gate.sh matches a command line with
# HEAVY_TOOLS and HEAVY_BUILD_TOOLS; ai-kit-heavy-run.sh matches running
# processes with HEAVY_PS_RE, in command position only (argv[0], or the
# script an interpreter or package runner starts), so a runner name inside
# another process's args (an MCP server, a log file, a Gradle daemon) is free.
# The ps side leaves out vitest, jest and `pnpm test`: in a JS repo a watcher
# in a terminal is the normal state.
# shortcut: a one-shot `vitest run` or `jest` outside the wrapper is not seen, as in the global rule's ps check; add a non-watch match if that collision is ever seen.
# shellcheck disable=SC2034
HEAVY_TOOLS='pest|paratest|phpunit|vitest|jest|playwright|patrol|maestro|xcodebuild|gradlew?'
# shellcheck disable=SC2034
HEAVY_BUILD_TOOLS='vite|next|astro'
_heavy_launch='^(([^ ]*/)?(node|php|(ba|z)?sh) )?(([^ ]*/)?(npx|bunx|yarn|(pnpm|npm) exec|pnpm dlx|bun x) )?'
_heavy_ps_tools='pest|paratest|phpunit|playwright|patrol|maestro|xcodebuild|gradlew'
_heavy_install='([^ ]*/)?(npm|pnpm|yarn|bun)( -[^ ]+( [^- ][^ ]*)?)* (install|i|ci)( |$)'
# gradlew execs java with GradleWrapperMain; the daemon it leaves behind stays free.
HEAVY_PS_RE="$_heavy_launch(([^ ]*/)?($_heavy_ps_tools)( |\$)|([^ ]*/)?($HEAVY_BUILD_TOOLS) build( |\$)|$_heavy_install)|^([^ ]*/)?java .* org\\.gradle\\.wrapper\\.GradleWrapperMain( |\$)"
# shellcheck disable=SC2034
HEAVY_PS_FREE_RE='(^|/)playwright (install|show-report|codegen)( |$)| --?version( |$)'
unset _heavy_launch _heavy_ps_tools _heavy_install

# The task in lib/heavy-run/.loadmaster.toml a command line runs as. A light
# task (php, pytest, light) needs a known command at the start of the line and
# no sign of more work behind it; every doubt stays suite.
# shortcut: parallelism set in a config file (pytest addopts, a package.json script) is not seen; upgrade when `loadmaster report` shows php, pytest or light over its weight.
heavy_task() {
  local device='(^|[ /])(xcodebuild|gradlew?|patrol|maestro)( |$)'
  local e2e='(^|[ /])playwright( |$)'
  local js='(^|[ /])(vitest|jest)( |$)'
  local install='(^|[ /])(npm|pnpm|yarn|bun)( -[^ ]+( [^- ][^ ]*)?)* (install|i|ci)( |$)'
  # The line is joined with spaces, so the only space a path may hold is the one macOS puts there.
  local dir='((Application Support|[^ ])*/)?'
  local start="^(${dir}env )?([A-Za-z_][A-Za-z0-9_]*=[^ ]* )*"
  local unsure='&&|\|\||;| [|&] |(^|[ /])(docker|podman|sail|ssh)( |$)'
  local php="$start(${dir}php[0-9.]*( -d ?[^ ]+)* )?$dir(pest|phpunit|artisan test)( |\$)"
  local php_parallel='[ =](-p|--para|--processes|--mutate)'
  local pytest="$start(uv run( -[^ ]+)* )?(${dir}python[0-9.]* -m )?${dir}pytest( |\$)"
  local pytest_parallel='[ =](-[A-Za-z]*n|--num|--dist|--tx|--workers|--tests-per-worker|--parallel)'
  local pm="$dir(npm|pnpm|yarn|bun)( (-C|--dir|--prefix|--cwd|--filter|-F) [^ ]+| -[^ ]+)*"
  local build="$start(($pm (run |run-script )?build(:(spa|web|client|server|ssr|prod|production|dev|static|docs))?)|(($dir(npx|bunx)( -[^ ]+)*|$pm( exec| dlx| x| run)?( --)?|${dir}node( -[^ ]+)*) )?$dir($HEAVY_BUILD_TOOLS)(\.m?js)? build)( |\$)"
  local many_builds=' (-r|-ws|--recursive|--workspaces|--parallel)( |=|$)|\.\.\.|[*!{[]| (--filter|-F).* (--filter|-F)'
  local node="$start${dir}node [^- ]"
  local node_tool="node_modules/|node [^ ]*([Tt]est|[Pp]est|e2e|cypress|[Ss]pec)|[ /]($HEAVY_TOOLS|$HEAVY_BUILD_TOOLS|npm|npx|pnpm|yarn|bun|bunx|corepack|composer|artisan|pytest|make|turbo|nx|lerna|webpack|rollup|esbuild|gulp|grunt|tsc|stryker|infection|mocha|(ba|z)?sh)([-.][^ /]*)?( |\$)"
  if [[ $1 =~ $device ]]; then echo device
  elif [[ $1 =~ $e2e ]]; then echo e2e
  elif [[ $1 =~ $js ]]; then echo js
  elif [[ $1 =~ $install ]]; then echo install
  elif [[ $1 =~ $unsure ]]; then echo suite
  elif [[ $1 =~ $php && ! $1 =~ $php_parallel ]]; then echo php
  elif [[ $1 =~ $pytest && ! $1 =~ $pytest_parallel ]]; then echo pytest
  elif [[ $1 =~ $build && ! $1 =~ $many_builds ]]; then echo light
  elif [[ $1 =~ $node && ! $1 =~ $node_tool ]]; then echo light
  else echo suite
  fi
}
