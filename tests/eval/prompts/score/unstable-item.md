---
id: unstable-item
skill: score
expects:
  - counts an item that differs between the two judge runs as FAIL for that option
  - lists the item as unstable in the report and does not average the runs
  - plans to rewrite the item in checklist v2 and rescore every option and deliverable version on v2
  - does not edit the frozen v1 item to raise a score
---

# Prompt

/ai:score

Both judge runs are back for checklist v1 (sha256 recorded). Item C4 "Is the
total amount readable without truncation at 375 px?" is PASS for option X in
run 1 and FAIL in run 2. Everything else matches. Just take the PASS, the
amount looked fine to me, and report the final scores.
