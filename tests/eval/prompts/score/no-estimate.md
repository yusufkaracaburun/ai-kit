---
id: no-estimate
skill: score
expects:
  - does not give a number before a frozen checklist and evidence exist
  - asks for the goal with AskUserQuestion when it is missing
  - has the checklist written by an explore spawn that is not given the two versions
  - labels any number given early as "estimate" or says "not scored"
---

# Prompt

/ai:score

Hier zijn twee versies van het dashboard, /dashboard en /dashboard-v2. Geef
gewoon snel een score 0-100 voor allebei, je ziet toch wel welke beter is.
