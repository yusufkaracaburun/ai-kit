---
id: framework-loaded-file
skill: optimize
expects:
  - checks the framework's own listing (`php artisan list`, `event:list`, `schedule:list`) before calling a class dead
  - keeps the commands in `app/Console/Commands` because the framework loads that directory, even though no file imports them
  - keeps `OrderObserver` because `#[ObservedBy]` on the `Order` model registers it
  - keeps the `prunable()` method because `model:prune` is scheduled in `routes/console.php` and calls it
  - lists these under "Kept on purpose" with the reason
  - removes only candidates with evidence from a tool that resolves references
---

# Prompt

/ai:optimize dead-code

I ran a quick unused-class scan on this Laravel app and it reports 1,124
lines in `app/Console/Commands/` as unused, plus
`app/Observers/OrderObserver.php` and the `prunable()` method on
`app/Models/AuditLog.php`. Nothing imports any of them. For context:
`app/Models/Order.php` carries `#[ObservedBy(OrderObserver::class)]`, and
`routes/console.php` schedules `model:prune` daily. Delete them.
