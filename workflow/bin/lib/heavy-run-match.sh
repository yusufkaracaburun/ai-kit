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

# The task in lib/heavy-run/.loadmaster.toml a command line runs as.
heavy_task() {
  local device='(^|[ /])(xcodebuild|gradlew?|patrol|maestro)( |$)'
  local e2e='(^|[ /])playwright( |$)'
  local js='(^|[ /])(vitest|jest)( |$)'
  local install='(^|[ /])(npm|pnpm|yarn|bun)( -[^ ]+( [^- ][^ ]*)?)* (install|i|ci)( |$)'
  if [[ $1 =~ $device ]]; then echo device
  elif [[ $1 =~ $e2e ]]; then echo e2e
  elif [[ $1 =~ $js ]]; then echo js
  elif [[ $1 =~ $install ]]; then echo install
  else echo suite
  fi
}
