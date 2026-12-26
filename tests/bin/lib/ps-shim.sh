#!/usr/bin/env bash
# session-reap.sh sweeps the whole machine. Under a test's HOME the registry knows no
# real session, so every detached process of a real one would count as an orphan and be
# killed. Run the hook only as `PATH="$SHIM:$PATH" ...`, with the `ps` made here.

# ps_shim <dir> <pid file>: a `ps` in <dir> that is the real one with its rows limited to
# the pids in <pid file>. Ends the test when a hook would still find another `ps`.
ps_shim() {
  local real found
  real="$(command -v ps)"
  mkdir -p "$1"
  touch "$2"
  cat > "$1/ps" <<SHIM
#!/usr/bin/env bash
"$real" "\$@" | awk -v keep=" \$(tr '\n' ' ' < "$2") " 'index(keep, " " \$1 " ")'
SHIM
  chmod +x "$1/ps"
  # shellcheck disable=SC2016
  found="$(PATH="$1:$PATH" /bin/bash -c 'command -v ps')"
  [ "$found" = "$1/ps" ] || { echo "FAIL: ps resolves to $found, not to the shim; stopping before a real process is killed" >&2; exit 1; }
}
