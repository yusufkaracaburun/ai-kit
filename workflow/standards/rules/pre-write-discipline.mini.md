---
name: pre-write-discipline
description: Four gates before the first edit — assumptions, minimum diff, surgical scope, verifiable goal
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Pre-write discipline

Four gates before the first `Edit` / `Write` of any change ≥ 10 LOC or any new file. Agents produce more than asked (a flag "for flexibility", a drive-by cleanup); the sum is a diff the user did not ask for.

1. **State assumptions.** Write down what you assume. More than one reading → surface both, never pick silently. Genuinely unclear → ask; a question costs one turn, a wrong build costs the session.
2. **Minimum diff.** The smallest change that solves the problem as asked. Cut every flag, abstraction, helper and branch not requested; an interface with one implementation names its second caller or goes.
3. **Surgical scope.** Every changed line traces to the request. No drive-by formatting, no refactoring code you merely read.
4. **Verifiable goal.** Success is something you can check (a test passes, a command exits 0, a file contains a string); loop until verified, and never report done without that check.

Before the first edit of a non-trivial change, write one line naming which gates it passes; a gate you cannot justify means fix the design first. The diff grows past what was asked → stop and cut back. Trivial task (typo, one-liner, mechanical rename) → skip the ceremony.

Adapted from [andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills).
