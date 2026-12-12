#!/usr/bin/env bash
# report_sections <agent_type>: the report sections bin/hooks/report-gate.sh
# requires, one per line; empty for an unchecked type. Each name is a "## "
# heading in workflow/agents/<type>.md (tests/bin/cases/report-gate-hook.sh).
report_sections() {
  case "$(printf '%s' "${1##*:}" | tr '[:upper:]' '[:lower:]')" in
    explore) echo "Dropped" ;;
    builder) echo "Tests" ;;
    designer) echo "Audit evidence" ;;
  esac
}
