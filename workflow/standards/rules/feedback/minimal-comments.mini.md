---
name: minimal-comments
description: Default to no comments; only add one when the WHY is non-obvious and would surprise a future reader
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: medium
repo_age_min_years: 0
---
# Minimal comments

A comment earns its line only for what the code cannot say: a hidden constraint, a non-obvious invariant, a workaround for a named upstream bug, behaviour that would surprise a careful reader. Nothing checks comments, so they rot, and LLMs over-comment by default.

- WHY, not WHAT. `// loop over users` is noise; `// HMRC throttles bursts; sleep keeps us under 5 RPS` earns its line.
- No task provenance ("fixes user bug", "added for issue #42"); that belongs in the PR.
- One short line; a paragraph only for a constraint that stops a foreseeable refactor from silently breaking something.
- Public library or SDK surface: a one-line docstring per symbol is normal.
