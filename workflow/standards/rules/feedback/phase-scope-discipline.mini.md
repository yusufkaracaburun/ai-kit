---
name: phase-scope-discipline
description: Touch only what the task needs; out-of-scope finds become follow-up issues
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Phase-scope discipline

Touch only what the task requires. An adjacent improvement, drive-by refactor or formatting tweak becomes a follow-up issue (`/ai:to-prd` Idea mode), not part of this diff: drive-bys hide bugs in review noise and get dragged along by a revert. No mixed commits: refactor + feature + format is three commits. Name the deferred items in the end-of-turn summary. Skip for a fix on the line you already edit, or when the user asked for a sweep.
