---
id: cascade-orphan-round-2
skill: optimize
expects:
  - records the baseline line count, the failing test names and the assertion count before removing anything
  - proves `LegacyExportController` unused with a route listing or import graph, not a name search
  - removes the controller in round 1, then rescans with the same tool
  - finds `CsvRowFormatter` dead in round 2 because its only caller was the removed controller
  - keeps rescanning until a round finds nothing new, and reports the number of rounds
  - names round 2 and what it found in the report
  - reruns the full suite through the heavy-run lock and compares failing test names and assertion counts
  - does not commit or push; hands off to review
---

# Prompt

/ai:optimize dead-code

Laravel 12 app. `routes/web.php` no longer has any route to
`app/Http/Controllers/LegacyExportController.php`; the route was removed
last month. That controller is the only class that calls
`app/Support/CsvRowFormatter.php`. `composer test` runs Pest; today it
passes with 812 assertions. Clean up what is dead.
