---
name: laravel-conventions
description: Laravel idioms — Eloquent, Artisan, queues, validation, multi-tenancy patterns the framework expects
applies_to:
  frameworks: ["laravel"]
  languages: []
  architectures: ["backend"]
universal: false
default_mode: always-on
paths: ["app/**", "routes/**", "database/**", "config/**", "resources/**", "tests/**"]
weight: medium
repo_age_min_years: 0
---

# Laravel conventions

Laravel rewards working *with* the framework's grain. Code that fights it
becomes brittle the moment you touch Eloquent, queues, or middleware.

## Eloquent

- Prefer **query scopes** over chained `where()` repeated across the app.
  Name them as the business operation (`->active()`, `->forTenant($id)`).
- Eager-load relations with `with()`; N+1 queries are debt. Narrow the
  columns (`with(['relation:id,user_id,name'])`) only when payload matters,
  and always include `id` and the foreign keys, or the relation comes back
  empty.
- Use **route-model binding** (`Route::get('/users/{user}', ...)`) instead
  of `User::findOrFail($id)` in every controller.
- Cast types on the model (`protected $casts = ['settings' => 'array']`),
  not in callers.
- `$fillable` over `$guarded = []`. Mass-assignment vulnerabilities are
  free if you skip this.

## Validation

- Form Requests, not inline `Validator::make()`. One per action.
- Validation messages live in `lang/<locale>/validation.php` overrides, not
  inline string literals.
- Authorize first (`authorize()` method), then validate. Never the
  opposite.

## Queues + jobs

- Long-running work goes in a Job dispatched with `dispatch()`. Never block
  an HTTP request on > 1 s of work. In tests use `Queue::fake()` or the
  `sync` connection; do not change the dispatch call for a test.
- Jobs are **idempotent** — assume they'll be retried after timeout.
- Use `WithoutOverlapping` middleware on jobs that touch shared state.
- Failure handling lives in `failed()` on the Job, not in the consumer.

## Artisan + console

- Custom commands live in `app/Console/Commands/`. Schedule them in
  `routes/console.php` or `withSchedule()` in `bootstrap/app.php` (before
  Laravel 11: `app/Console/Kernel.php`). One cron entry runs `schedule:run`.
- Long output goes through `$this->info()`/`$this->warn()`, not `echo`.

## Multi-tenancy

First establish the tenancy model.

**One database per tenant:** the connection is the scope.

- Do not add a `tenant_id` column, a tenant global scope or
  `BelongsToTenant` to a tenant table. Unique indexes need no tenant key.
- Never read tenant data over the central connection. Queued jobs must keep
  the tenant context.

**Single database with a tenant column:**

- Scope **at the Eloquent layer** with a Global Scope or `BelongsToTenant`
  trait. Never re-implement `where('tenant_id', ...)` in every query.
- **Uniqueness on a tenant-supplied value is compound with the tenant key**,
  never global. Otherwise the first tenant to use a value locks every other
  tenant out.
- **A scoping test needs rows of two tenants.** With one tenant it passes
  whether or not scoping works. Assert that tenant A's query does not return
  tenant B's row, that both may hold the same value, and that one tenant may
  not hold it twice.

**Both:**

- Tenant resolution belongs in middleware that runs before any controller.
- No test reads or depends on rows another test wrote. Do not add tenant
  database creation, migrations or seeders to a setup that runs for every
  test. If isolation seems to need that, build one tenant database per test
  process and give each tenant a copy. Proven on in-memory SQLite only; on
  another database, ask first. Recipe and conditions: the `tests` mode of
  `/ai:optimize`.

## Stack-specific don'ts

- Don't `DB::table(...)` when an Eloquent model exists — bypasses casts,
  scopes, events, observers.
- Don't put business logic in controllers. Action / Service classes or
  invokable jobs are the right home.
- Don't subclass `Model` to add cross-cutting behaviour — use traits or
  base abstract models per bounded context.

## See also

- [`api-design.mini.md`](./api-design.mini.md) — Laravel API resources +
  Sanctum/Passport conventions.
- [`twelve-factor.mini.md`](./twelve-factor.mini.md) — config-in-env via
  Laravel's `.env`, not committed.
- Laravel docs: https://laravel.com/docs
