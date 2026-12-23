---
name: flutter-conventions
description: Flutter/Dart idioms — widget rebuilds, state-management discipline, dispose hygiene, async BuildContext safety
applies_to:
  frameworks: ["flutter"]
  languages: []
  architectures: ["frontend"]
universal: false
default_mode: always-on
paths: ["lib/**", "test/**", "pubspec.yaml"]
weight: medium
repo_age_min_years: 0
---

# Flutter conventions

Flutter rewards working *with* the widget tree's rebuild model. Code that
fights it becomes janky the moment a screen grows past a demo.

## State management — match, don't prescribe

This repo already has a state-management choice (Provider, Riverpod, BLoC,
`get_it`, or none) — check `pubspec.yaml`'s `dependencies:` before writing a
single stateful widget. Never introduce a second stack for one feature; it
means every future file has to guess which pattern it's in. If the repo has
no codegen (`build_runner`, `freezed`), don't add one for a single feature
either — that's a project-wide decision, not a per-PR one.

## Widget-level checks

- **`const` constructors** wherever the widget's inputs are compile-time
  constant. Skipping `const` on a static widget is a needless rebuild.
- **`build()` only renders state.** No requests or side effects in it: it can
  run on any frame.
- **`ListView.builder`/`GridView.builder`**, not an unbounded `Column` of
  children, for any list whose length depends on data. Unbounded children in
  a scroll view is the "RenderFlex overflowed" / "unbounded height" class of
  bug, not a corner case.
- **Keys** (`ValueKey`/`ObjectKey`) on list items that can reorder, insert, or
  delete — without one, Flutter reconciles by position and animates/rebuilds
  the wrong element.

## Dispose discipline

Every `AnimationController`, `TextEditingController`, `FocusNode`, and
`StreamSubscription` created in `initState()` (or a controller's own `init`)
must be released in `dispose()`. Not releasing one is a leak that surfaces as
"used after dispose" or a growing memory footprint under widget churn, not
immediately.

## Async + `BuildContext`

After an `await`, check before you use a `BuildContext` or call `setState`:
`mounted` inside a `State` (its `context` getter throws once unmounted),
`context.mounted` for a context you received as a parameter. Or capture what
you need before the gap.

## `setState` scope

`setState` rebuilds the whole subtree of its widget, however small the
closure. Move changing state into the smallest widget that needs it.

## Stack-specific don'ts

- Don't rebuild the whole screen from a single top-level `StatefulWidget`
  when a `Consumer`/`Selector`/BLoC listener scoped to the changing subtree
  is available in the repo's existing stack.
- Don't hardcode platform-specific spacing/sizing; use the repo's existing
  responsive helper (e.g. `flutter_screenutil`) if one is already a
  dependency, rather than a second sizing convention.

## See also

- [`testing-pyramid.mini.md`](./testing-pyramid.mini.md) — widget vs.
  integration test balance applies here same as any UI layer.
- Flutter docs: https://docs.flutter.dev
- Dart docs: https://dart.dev/guides
