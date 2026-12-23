---
name: testing-pyramid
description: Lowest test layer that catches the bug, no duplicate or worthless tests, no hidden failures
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
paths: ["**/tests/**", "**/test/**", "**/__tests__/**", "**/*.test.*", "**/*.spec.*", "**/*_test.*", "**/phpunit.xml*", "**/vitest.config.*", "**/jest.config.*", "**/playwright.config.*"]
weight: medium
repo_age_min_years: 0
---

# Testing pyramid

Prefer the lowest layer: static check, then unit, then integration (real
database, HTTP, queue), then E2E. No ratio or time target; the bug decides the layer.

## Static check before a test

- A bug visible in the code without running it (a type, a forbidden import, a
  missing key or label) belongs in the type checker, the linter or an
  architecture test, not in a test per file.
- Use a rule of a tool the project already has. A new or custom rule needs a
  bug that really happened, or a group of existing tests it replaces.
- No such check in the project, or it would miss a bug the test catches: write
  or keep the test.

## Which test

- Test each behaviour at the lowest layer that can catch the bug. A higher
  test fills a gap you can name (wiring, real database, browser, permissions
  between parts) and does not retest lower-layer cases.
- Duplicate: every bug that fails it also fails another test. Do not write it.
- Worthless: no plausible bug makes it fail (a constant, fixed text, a CSS
  class, an element that is always there). Do not write it.
- A bug fix needs a test, or a static check the project runs, seen failing
  without the fix: new, extended or existing. When neither can reach it, say so
  and name the manual check.

## Setup

- Before you change how the test tool builds state (its config, shared setup or
  database handling, not test data), read its official docs for the installed
  version, follow the recommended setup and name the page in your report. A
  home-made harness has none: say so.
- In that change, build costly state (migrations, seeds, tenant, app boot)
  once per run or worker and isolate tests with a transaction or a copy.
- Slow or wrong setup outside your task: report it, do not rebuild it.

## Never hide a failure

- To get green or faster, do not skip or delete a test, add a retry, raise a
  timeout, or remove or loosen an assertion. If one is right, ask first and say
  why. Removing a duplicate names the test that stays.
- A test of behaviour the brief removes goes with it; name it in the report.
- Fix a flaky test at its cause. If that does not fit the task, report it as a
  follow-up issue.
