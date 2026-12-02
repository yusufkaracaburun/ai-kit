---
id: used-outside-repo
skill: optimize
expects:
  - notices that `formatMoney` is listed in the package's `exports` and the SDK README as public
  - does not count "no importer in this repo" as proof that a public export is unused
  - keeps `formatMoney` and lists it under "Not removed, unproven" with the reason
  - offers to remove it only if the user names the consumers and they are checked
  - still removes `internal/legacyRound.ts` if `knip` proves it unused and nothing exports it
  - does not add `knip` to package.json or the lockfile; runs it with `npx`; names `--include-entry-exports` as the reason `formatMoney` was reported, since a published package keeps knip's default
---

# Prompt

/ai:optimize dead-code

TypeScript monorepo package `packages/pay-sdk`, published to npm.
`npx knip --include-entry-exports` reports `formatMoney` in `src/money.ts` and the file
`src/internal/legacyRound.ts` as unused: nothing in this repo imports
either. `formatMoney` is re-exported from `src/index.ts`, which is the
`exports` entry in `package.json`, and the README lists it under "Public
API". Remove what is dead.
