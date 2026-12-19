---
name: mark-recommended-option
description: Ask every question or choice through AskUserQuestion, recommended option first and labelled "(Recommended)"
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Mark the recommended option

Every question or choice for the user goes through `AskUserQuestion` where the host offers it (grill's ❓/➡️ prose excepted), the option you would pick first; a hook enforces its `(Recommended)` / `(Aanbevolen)` label. State the recommendation in the prose too.

- No clear winner: two leading options, both recommended with their tradeoff; prefer the reversible one.
- An option that adds or keeps behaviour states its measured use (count, period, source) and backend support, or why it cannot be measured.
- One option decides one feature.
- An unfamiliar item: one sentence each on what it is, what works today, what is missing.
- Reopening a recorded decision: quote it with its date.
