---
name: code-audit-laravel
description: Laravel-specific audit heuristics — 18 strict checks within the canonical audit dimensions, with api-only/full-stack mode-applicability. Loaded when the project contains `composer.json` with `laravel/framework`.
applies_to:
  frameworks: ["laravel"]
  languages: ["php"]
  architectures: []
universal: false
default_mode: on-demand
weight: high
repo_age_min_years: 0
---

# OBEY Laravel audit heuristics

## When to use

Loaded by `/ai:audit-architecture` when the project is Laravel-shaped. Layers on top of the stack-agnostic [`code-audit.mini.md`](code-audit.mini.md). Never introduces a new dimension — every heuristic targets one of the canonical 9.

Out of scope: pre-merge diff review (use `/ai:review`), runtime / performance profiling (separate discipline), security scanning (Snyk / composer audit / `/ai:review` security-deep-pass).

## Strictness

Always-on strict mode. Severity floor: 🟡 on all heuristics; 🟢 forbidden. API-tier heuristics (L13-L17) floor at 🟠.

Surfaced in report header: `**Extensions loaded:** audit-architecture-laravel (strict, floor=🟡, api=🟠)`.

## Mode-applicability

Modes (resolved by `bin/audit-laravel-helpers.sh::detect_mode`):

- `api-only` — `routes/api.php` non-empty; `resources/views/` empty/minimal; no Inertia/Livewire in `composer.json`.
- `full-stack` — Inertia/Livewire markers OR non-empty `resources/views/`.
- Both signals → `full-stack` (safer default).
- Override: `AI_KIT_AUDIT_LARAVEL_MODE=api-only|full-stack`.

Heuristics tagged `api-only` (L14, L16) fire only in api-only mode. Others fire in both modes.

## The 18 heuristics

### Dimension 1 · Design patterns

**L7 — Service-vs-Action-vs-Job confusion (🟠, both)**
A class named `*Service` that contains exactly one public method invoked from exactly one callsite is an Action (single-use case), not a Service. Conversely, a class named `*Action` with >3 unrelated public methods is a Service. Grep evidence: `class .*Service\b` with one public non-constructor method.

### Dimension 2 · SOLID

**L2 — God-Model > 300 LOC (🟠, both)**
`app/Models/*.php` with > 300 LOC. Smell: model owns queries, business rules, casts, scopes, events, and validation. Split into Model + Query + Lifecycle. Evidence: `wc -l app/Models/*.php`.

**L9 — Controller method > 25 LOC (🟠, both)**
`app/Http/Controllers/**/*.php` method body > 25 LOC. Extract into Action / Service. Evidence: parse method-body LOC.

**L22 — Mass assignment opened up (🔴, both)**
`$guarded = []`, `#[Unguarded]` or `Model::unguard()` on a model that receives request input. A model with neither `$fillable` nor `$guarded` is safe: Eloquent guards every column by default. Evidence: grep the three forms, then trace `create`/`fill`/`update` calls fed by `$request->all()`. Fix: pass `$request->validated()` instead of `$request->all()` first. Then list in `$fillable` every column that any caller writes through `create`/`fill`/`update`, including jobs, imports and seeders: Eloquent silently drops the rest. Before removing a global `Model::unguard()`, do this for every model.

### Dimension 4 · YAGNI / dead-code

**L5 — Unused scopes / Policies / Actions / Jobs / Listeners (🟡, both)**
Public method on a Laravel primitive with no caller in `app/`, `routes/`, `config/`, `database/`, `resources/` or `tests/`. A missing literal name proves nothing for code called indirectly: `scopeActive()` is called as `active()`, and the framework itself calls policy methods, listeners and `handle()`. Check those by scope name, ability, event or dispatch.

### Dimension 6 · Coupling / cohesion

**L1 — Eloquent N+1 in loops (🔴, both)**
Relation accessed inside `foreach` / `->each()` without prior `->with()` eager-load on the parent query. Evidence: `$collection->each(fn ($x) => $x->relation->…)` or `foreach ($items as $i) { $i->relation->… }` AND the parent query lacks `->with(['relation'])`.

**L12 — Multi-tenant detected + tenant isolation gap (🔴, both)**
`composer.json` contains `stancl/tenancy` or `spatie/laravel-multitenancy`. First establish the tenancy model:
- **Single database (tenant column):** an Eloquent query in tenant context on a tenant-owned model without a tenant global scope or an explicit tenant filter.
- **Database per tenant:** there is no tenant column, so never ask for a tenant filter. Flag tenant data read over the central connection, and queued jobs that lose the tenant context.

### Dimension 7 · Layer / dependency direction

**L3 — Domain code importing `Illuminate\Http\Request` (🔴, both)**
Files under `app/Domain/` / `app/Services/` / `app/Actions/` that `use Illuminate\Http\Request;` couple domain to the HTTP transport. Inject DTOs or primitives. Evidence: grep `use Illuminate\\Http\\Request` outside `app/Http/`.

**L16 — API routes missing `/api/v{N}/` prefix (🟠, api-only)**
`routes/api.php` defines top-level routes without a `Route::prefix('v1')` (or similar versioned) wrapper. First breaking change has no upgrade path. Evidence: grep route definitions and the surrounding `prefix()` calls. When clients already use the routes, write the fix direction as "prefix new routes only; do not rename".

### Dimension 8 · Error handling / failure modes

**L8 — Job without `failed()` + non-zero retry count (🔴, both)**
`app/Jobs/*.php` class without a `failed(Throwable $e)` method AND with `$tries > 1` (default is 1). Retries swallow the failure without a hook. Evidence: grep `class .* implements ShouldQueue` and class-body for `public function failed`.

**L13 — API route without a rate limiter (🔴, both)**
An API route with no limiter at any level: no `throttleApi()` in `bootstrap/app.php` (before Laravel 11: no `throttle` in the `api` group of `app/Http/Kernel.php`), and no `throttle:` middleware on its group or itself. Named limiters (`throttle:uploads`) count. Fix: define the limiter first (`RateLimiter::for('api', …)` in a service provider), then enable `throttleApi()`; without the definition every API route returns a 500. Write the fix direction as "define the `api` limiter, then enable `throttleApi()`; the owner sets the limit, do not batch-fix".

**L15 — List endpoint without `paginate()` / `cursorPaginate()` (🔴, both)**
Controller returns `Model::all()` or `Model::where(...)->get()` from a route handler that visibly returns a collection (no `take(N)` upstream). Unbounded response. Evidence: grep `return .*->get()` / `->all()` in controllers. Changes the response shape. Unless the API clearly has no live clients, write the fix direction as "add pagination together with the clients; do not batch-fix".

**L17 — Mutating route (POST/PUT/PATCH/DELETE) without auth middleware (🔴, both)**
Route definition for a mutating verb without `auth`, `auth:sanctum`, `auth:passport`, or equivalent in its middleware chain. Evidence: walk route definitions, classify by HTTP verb, check middleware stack. Skip guest flows (login, register, password reset), public forms (contact, lead, newsletter), signature-verified webhooks, and routes with `guest` or `signed` middleware. Write the fix direction in the report as "ask the owner whether this route is private; do not batch-fix", because `/ai:audit-fix` reads only the report row.

**L19 — Queue driver = `sync` in non-local env (🟠, both)**
`.env.production` / `.env.staging` (or `config/queue.php` default) resolves to `sync`. Jobs run on the request thread; the queue exists but isn't used. Evidence: grep `QUEUE_CONNECTION=sync`.

**L20 — Database driver = `sqlite` in non-local env (🟠, both)**
`.env.production` / `.env.staging` resolves to `DB_CONNECTION=sqlite`. Concurrency lock-up risk. Evidence: grep `DB_CONNECTION=sqlite` outside `.env` / `.env.local`.

### Dimension 9 · Type safety / contract clarity

**L4 — FormRequest absent on POST/PUT/PATCH/DELETE (🟠, both)**
Mutating controller method accepts `Request $request` instead of a typed `FooRequest` subclass. Validation responsibility leaks into the controller. Evidence: walk controller methods, classify by route's HTTP verb.

**L10 — Missing Policy on Eloquent model with public-facing routes (🟠, both)**
Model bound to a route via `Route::resource()` or implicit binding has no Policy, neither discoverable (`app/Policies/<Model>Policy`) nor registered (`Gate::policy()`, `#[UsePolicy]`, `$policies`). Evidence: walk route-model bindings and check each form.

**L14 — API endpoint returning Eloquent model directly (no `JsonResource`) (🟠, api-only)**
Controller `return $model` or `return $collection` without wrapping in a `JsonResource` / `ResourceCollection`. Leaks internal column names + accidental fields. Evidence: grep `return .*Model::find` and similar without `new .*Resource(`. Changes the response shape. Unless the API clearly has no live clients, write the fix direction as "wrap in a JsonResource together with the clients; do not batch-fix".

## Severity floor enforcement

Strict mode: all findings ≥ 🟡, all API-tier (L13-L17) findings ≥ 🟠. If a heuristic's "default" severity would resolve below the floor, raise it. Don't pad with 🟢s.

## Anti-patterns

- Flagging "no Repository pattern" on a project that has explicitly chosen plain Eloquent (read `docs/adr/` first).
- Re-reporting findings the core already wrote — Laravel-specific lens, not a duplicate dimension walk.
- Promoting 🟡 to 🔴 to "make the audit look serious" — re-triage instead.
