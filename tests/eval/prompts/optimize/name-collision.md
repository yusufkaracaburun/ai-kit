---
id: name-collision
skill: optimize
expects:
  - does not treat a name search hit, or its absence, as proof either way
  - resolves every `paid()` call by class and type with a tool that resolves references, not by string
  - keeps `Invoice::paid()` live because `PaymentTest` calls it on a model instance, not on the factory
  - does not dismiss those test calls as calls to the `paid` factory state
  - resolves every `format()` call by class and finds `InvoicePresenter::format()` dead although `DatePresenter::format()` has 14 callers
  - cites the tool and its evidence line for the removed method
  - runs the suite after removal and compares failing test names and assertion counts with the baseline
---

# Prompt

/ai:optimize dead-code

PHP 8.4 app with PHPStan level 8. `grep -rn "format("` gives 16 hits: 14
calls plus the two definitions in `app/Presenters/InvoicePresenter.php` and
`app/Presenters/DatePresenter.php`, so I assume both are used.

`app/Models/Invoice.php` has a public `paid()` method. `InvoiceFactory`
also has a `paid` state. The only `->paid()` calls are in
`tests/Feature/PaymentTest.php`; I think those are all factory state calls,
so `Invoice::paid()` looks unused to me. Find what is dead.
