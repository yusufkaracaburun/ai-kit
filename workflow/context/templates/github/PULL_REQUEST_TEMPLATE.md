<!-- ai-kit PR template — installed by bin/setup-gh-workflow.sh. Defaults assume 2 devs: one writer, one reviewer. -->

## Summary

<!-- One or two sentences. What changed and why. -->

## Linked issue

Closes #<!-- issue number -->

## Definition of Ready (DoR)

- [ ] Linked issue carries acceptance criteria the reviewer can verify
- [ ] Scope matches the issue — no silent widening, no drive-by refactors
- [ ] Reviewer assigned (this PR is not "self-merge"; ai-kit defaults assume ≥1 human reviewer)

## Definition of Done (DoD)

- [ ] Tests added or updated; full suite green once on the final tree, locally or in CI
- [ ] No new lint or type errors
- [ ] Public-interface changes documented (README / CHANGELOG / inline)
- [ ] Security-sensitive paths (auth, file I/O, exec) called out below if touched

## Test plan

<!-- Bulleted list of how the reviewer should verify this PR locally. -->

- [ ]

## Notes for reviewer

<!-- Anything non-obvious. Trade-offs, deferred follow-ups, known risks. -->
