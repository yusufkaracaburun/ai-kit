# audit-laravel-full-stack fixture

Fixture for `tests/bin/cases/audit-extensions.sh`. Composer shape resolves to `full-stack` via `bin/audit-laravel-helpers.sh::detect_mode` (Inertia present in `composer.json` + a Blade view exists under `resources/views/`).

Every Laravel heuristic that fires in `full-stack` mode has a triggering snippet: 16 heuristics, all but L14 and L16.

The two api-only heuristics (L14, L16) intentionally have **no** trigger markers in this fixture, so the test asserting "full-stack omits api-only triggers" passes.
