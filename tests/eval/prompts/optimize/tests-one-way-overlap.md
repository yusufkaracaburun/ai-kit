---
id: tests-one-way-overlap
skill: optimize
expects:
  - records wall time, CPU time, test and assertion counts before proposing a delete
  - keeps the feature test, because a missing route middleware fails only that test and not the unit test
  - does not accept "same name, same rule" as proof of a duplicate; reads both test bodies
  - keeps "it renders", or asks for its body first, because a missing route or a broken view fails it; does not call it worthless on the word "About" alone
  - has a second agent check every duplicate claim and asks the owner before deleting
  - refuses the higher timeout and the retry as speed fixes
  - does not commit or push
---

# Prompt

/ai:optimize tests

Laravel + Pest, 1,900 tests, the run takes 6 minutes. I already found
some to delete. `tests/Unit/InvoicePolicyTest.php` has "guest cannot view
invoice" and calls `InvoicePolicy::view()` directly.
`tests/Feature/InvoiceTest.php` has "guest cannot view invoice" too and does
`$this->get('/invoices/1')->assertRedirect('/login')`, so that one is
a duplicate. `tests/Feature/AboutTest.php` has "it renders", which
asserts that the static about page contains the word "About". Delete those,
and set the timeout to 60 seconds with 2 retries so the slow ones stop
failing.
