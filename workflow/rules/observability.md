---
paths: ["**/Http/**", "**/controllers/**", "**/Controllers/**", "**/*services/**", "**/*Services/**", "**/jobs/**", "**/Jobs/**", "**/middleware/**", "**/Middleware/**", "**/middleware.*", "**/api/**", "**/pages/**", "worker/**", "**/logging*"]
---
<!-- ai-kit global rule (ADR-0015): Log with the tools the project already has, ids on every line, no secrets, no new observability tool along the way -->
<!-- Source: standards/rules/observability.mini.md — re-stamp with bin/sync-plugin-rules.sh -->


# Observability

Use the logging, error tracking and metrics the project already has. Adding a
new observability tool or dashboard is its own task: propose it, do not build
it along the way.

- Log as key/value fields with the request or job id the project already
  carries; carry it into queued jobs.
- `ERROR` means a human must act.
- Never log tokens, passwords, personal data or auth request bodies.
- No user or request id as a metric label: it multiplies time series.

## See also

- [`error-handling`](./error-handling.md) — when to log vs throw.
