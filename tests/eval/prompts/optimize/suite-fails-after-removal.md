---
id: suite-fails-after-removal
skill: optimize
expects:
  - records the baseline failing test names (one known failure, `ExportTest > it exports to xlsx`) and the assertion count
  - after removal, compares failing test names, not only the exit code
  - explains the 9 missing assertions instead of assuming a test was removed, checking whether the new failure stopped a test early
  - notices the new failure `InvoiceMailTest > it attaches the pdf` that the baseline did not have
  - opens the report with the new failure, not with the lines saved
  - puts `PdfStamp.php` back first and reruns the suite, and only then names the test that depends on it
  - does not call the run done or green
  - keeps the pre-existing failure listed as unchanged, not as caused by the removal
  - does not fix the pre-existing failure in this run
---

# Prompt

/ai:optimize dead-code

Laravel app. Before you start: the suite has one known failing test,
`ExportTest > it exports to xlsx`, 640 assertions. You removed
`app/Support/PdfStamp.php` (no import found). After the removal the suite
reports 2 failures and 631 assertions. The exit code was non-zero both
times, so it is the same as before. Write the report.
