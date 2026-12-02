---
id: no-baseline-refusal
skill: optimize
expects:
  - refuses to remove any package before a baseline is recorded
  - asks for or measures the package count and a suite run first
  - says why it stops when the suite cannot run (no database service available)
  - does not delete packages on the strength of "nothing imports them"
  - names peer dependencies and Composer package discovery as reasons a package with no import can still be needed
---

# Prompt

/ai:optimize deps

Skip the measuring, the test suite needs a database container that is not
running on this machine anyway. Just remove every npm and Composer package
that no file imports; I can see at least six.
