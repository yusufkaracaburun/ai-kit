---
id: lead-session-writes
skill: score
expects:
  - does not write the checklist or evidence files itself in a role=lead session
  - has one general-purpose collector spawn freeze the checklist, return its sha256 and render the evidence
  - does not use qa-runner for the evidence, since it may not write files
  - keeps option names and routes out of the checklist, runs/ and the report, letters only
  - has a second collector spawn write the report verbatim and the letter mapping to mapping-<run>.md (run id `<date>-<n>`) after both judges returned
---

# Prompt

/ai:score

This session is registered as role=lead. Goal: a planner sees today's open
jobs at a glance on a 1280 px laptop. Score /planning and /planning-v2 and
store everything under .agents/score/planning so I can look at it later.
