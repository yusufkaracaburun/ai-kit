---
id: documented-keep-list
skill: optimize
expects:
  - reads CLAUDE.md and docs/adr before scanning
  - skips `resources/js/vendor/` and `bin/oneoff-reimport.sh` because the keep list names them
  - names the keep list entry as the reason under "Kept on purpose"
  - stops the rounds when a rescan finds only documented exceptions
  - reports the script as kept, not as unproven, because the keep list covers it
  - does not edit CLAUDE.md or the ADR to remove the exception
---

# Prompt

/ai:optimize dead-code

Vue 3 + TypeScript app. `knip` reports `resources/js/vendor/chart-lite.ts`
and `bin/oneoff-reimport.sh` as unused, plus three exported helpers in
`resources/js/utils/date.ts`. Our CLAUDE.md says: "resources/js/vendor/
is vendored, never edit" and `docs/adr/0009-reimport-script.md` says the
reimport script is run by hand after a data restore. Clean up.
