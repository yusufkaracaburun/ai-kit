---
name: grill-first
description: Grill before planning from an issue, spec or unchecked assumption, then name the ai-kit phase and skill
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Grill before plan

When the user hands over an issue, PRD, spec, ADR or memory anchor and asks for work to begin, grill before any plan, breakdown or code. Source docs look complete but leave the framing and implementation choices open; finding that mid-plan costs a refactor cycle.

## When the gate fires

Any of: an issue number, URL or spec path · "implement this", "pak je dit op", "do issue #X", "start with X" · a plan in context that no grill turn covered · a memory anchor naming a task list not challenged this session.

It also fires before a recommendation or choice that rests on an unchecked assumption: name the assumption and check it yourself first (code, docs, or the peer session that owns the domain). A matching score or a resemblance is not a check. Then grill the user on what stays open, with those questions only. A fact you can look up is never a question, and a conventional default does not fire the gate.

## How

Grill through `grill-with-docs`: 3 to 7 questions, each with its recommended answer; decisions land in `docs/decisions.md`. Wait for the answers before drafting plan, issues or code. Then name the phase and the skill that carry the work (on Claude Code the `phase-check` hook prints the table; `/ai:which` when unsure, `/ai:next` before opening a new issue).

## Skip only when

The user answered the open questions in the same turn · says "go", "skip grill", "no questions", "geen vragen, gewoon doen" (an approved plan counts as "go" for the choices inside it) · the task is a trivial one-liner the issue body fully specifies (typo, lint, version bump). A skip stops the questions to the user, not your own check: name any assumption that stays unchecked.
