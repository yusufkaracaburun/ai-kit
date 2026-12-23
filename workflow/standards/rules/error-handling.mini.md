---
name: error-handling
description: Fail fast at new boundaries, tighten live ones with care, trust internal code, never swallow errors
applies_to:
  frameworks: []
  languages: []
  architectures: []
universal: true
default_mode: always-on
weight: high
repo_age_min_years: 0
---
# Error handling

## Where to validate

- **At new system boundaries** (HTTP handlers, queue consumers, CLI args, file parsers): validate aggressively and reject early with a clear message.
- **On a boundary already in use** (endpoint, queue consumer, webhook, CLI, file parser; even one with no validation today), a new or tighter check changes what clients may send. Add one only for a named, proven problem (report, log, incident) or to block a security risk you can name (authorization, injection, path traversal, another user's data); being an HTTP endpoint is not a reason. First look at what clients really send (logs, client code). If real requests would fail the check, log them (no secrets or personal data) and reject only once clients are fixed. Close a proven security hole at once.
- **Inside internal code:** trust the types and the contract. No defensive null checks everywhere.

## Throw, return, never

Throw for broken invariants and programmer errors; return a result or error type for expected failures (timeout, invalid input, not found). Never swallow an error (`catch {}` without re-throw, log or decision), catch the broadest exception without logging plus re-throwing or recording the failed item, drop the original cause, or crash a batch worker on one bad message. At the boundary errors keep one shape (RFC 9457 or the project's envelope), validation errors map field → message, and a 5xx is a bug.
