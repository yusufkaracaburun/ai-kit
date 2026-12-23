---
name: secrets-hygiene
description: Never commit, log, or hard-code secrets; keep them out of URLs and argv; rotate first on a leak
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Secrets hygiene

Keys, passwords, signing secrets and tokens never go into the repo (not in `.env.production`, fixtures, test snapshots or a comment), into logs (redact at the logger layer) or into URLs (proxy and CDN logs keep them; use headers). Commit `.env.example` with placeholders only. A secret that may have leaked is rotated first and the old one revoked; rewriting git history alone is not enough.

## E2E and test runners

- Test credentials come from an env file outside the repo or the gitignored `.env`, never from a tracked file.
- Pass secrets to the test tool through process env (Maestro: `MAESTRO_*`), never via `-e KEY=value` or argv: argv lands in `ps`, shell history and the runner's logs.
- Label input steps so logs show the label, not the value; before keeping or sharing logs, search them with the value on stdin: `printf %s "${SECRET:?}" | grep -rlF -f - <logdir>`.
