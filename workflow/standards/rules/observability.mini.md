---
name: observability
description: Log with the tools the project already has, ids on every line, no secrets, no new observability tool along the way
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
paths: ["**/Http/**", "**/controllers/**", "**/Controllers/**", "**/*services/**", "**/*Services/**", "**/jobs/**", "**/Jobs/**", "**/middleware/**", "**/Middleware/**", "**/middleware.*", "**/api/**", "**/pages/**", "worker/**", "**/logging*"]
weight: medium
repo_age_min_years: 0
---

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

- [`error-handling.mini.md`](./error-handling.mini.md) — when to log vs throw.
