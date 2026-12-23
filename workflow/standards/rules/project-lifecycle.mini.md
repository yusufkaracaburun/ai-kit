---
name: project-lifecycle
description: Calibrate agent caution to project lifecycle phase (development vs production)
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Project lifecycle

Read the project's lifecycle phase before work that touches schema, public APIs, destructive operations or backwards-compatibility:

```bash
jq -r '.branches.lifecycle // "production"' .ai-kit-setup
```

Missing key → treat as `production`. Flip the phase with `/ai:phase <development|production>` or by re-running `/ai:setup`.

| Axis | `production` (default) | `development` |
| ---- | ---------------------- | ------------- |
| Schema migrations | Additive only: one new migration file per change. Never edit a landed migration. | Edit landed migration files directly. Expect `migrate:fresh` / DB resets. |
| Backwards-compat | Keep the old form, deprecated, for separately deployed clients; change in-repo callers now. | Break callsites in the same PR. No shims, no deprecation cycle. |
| Defensive code | Guard external boundaries (HTTP, user input, third-party SDKs). Handle plausible prod-only failure modes. Boundaries already in use: see error-handling. | Trust internal code + framework guarantees. No guards for impossible cases. |
| Destructive ops | Confirm + warn before drop table, reset DB, force-push, mass delete. | Reset local dev data freely. Git: per git-hygiene. |
| Feature flags | Only when the task or rollout asks. | Inline new path. No flag gymnastics. |

Flip to `production` once there are real users or data you cannot reset; back to `development` only for a major rewrite where a reset is acceptable.
