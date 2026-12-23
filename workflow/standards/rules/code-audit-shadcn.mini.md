---
name: code-audit-shadcn
description: shadcn/ui-specific audit heuristics — 5 checks within the canonical audit dimensions (cn() merge discipline, cva variants, ref access before React 19, import-path drift, components.json drift). Loaded when `components.json` declares the shadcn schema.
applies_to:
  frameworks: ["shadcn"]
  languages: ["typescript", "javascript"]
  architectures: []
universal: false
default_mode: on-demand
weight: medium
repo_age_min_years: 0
---

# OBEY shadcn/ui audit heuristics

## When to use

Loaded by `/ai:audit-architecture` when `components.json` at the project root declares `"$schema": "https://ui.shadcn.com/schema.json"`. Layers on top of [`code-audit.mini.md`](code-audit.mini.md). Co-loads with [`code-audit-react.mini.md`](code-audit-react.mini.md). **Never introduces a new dimension.**

Out of scope: pre-merge diff review (`/ai:review`), runtime / performance profiling, accessibility (Radix primitives ship accessibility — out of audit scope), security, React-shaped smells (owned by [`code-audit-react.mini.md`](code-audit-react.mini.md)), TypeScript-language smells (owned by [`code-audit-typescript.mini.md`](code-audit-typescript.mini.md)).

## Strictness

Default — per-finding severity, no floor. Surfaced in the report header: `**Extensions loaded:** audit-architecture-shadcn`.

## Ownership boundary

This rule fires only on **shadcn/ui-shaped** smells (`cn()`, `cva()`, primitive refs, aliases). Each finding row appears exactly once across `[shadcn]`, `[react]`, `[nextjs]`, and `[typescript]` prefixes.

## The 5 heuristics

### Dimension 1 · Design patterns

**S1 — Class concatenation without `cn()` (🟠)**
A `className={…}` value built via template literal (`` `p-4 ${cond ? 'bg-blue-500' : ''}` ``) or `+` concatenation. Without `cn()` (or equivalent `clsx` + `tailwind-merge`), conflicting Tailwind utilities (`p-2` vs `p-4`, `bg-blue-500` vs `bg-red-500`) both stay in the string, and the order in the generated CSS decides which wins, not the order in the string. Evidence: grep `className={\`` and `className={[\`'].+[\`'] *\+`. Skip when the dynamic part is a single literal (no merge needed). Fix: wrap with `cn(...)` from the project's util module.

### Dimension 5 · Naming + comment-drift

**S6 — `components.json` config drift (🔴)**
`components.json` declares an alias (`aliases.ui`, `aliases.components`, `aliases.utils`) that points at a path which does not exist on disk, OR is not resolvable via `tsconfig.json` `paths`. `shadcn` CLI invocations will write files to a phantom location; subsequent imports will fail at build time or — worse — silently resolve to a different file with the same name. Evidence: parse `components.json` → resolve each alias against `tsconfig.json` + on-disk. Fix: edit the alias in `components.json` or `paths` in `tsconfig.json`.

### Dimension 6 · Coupling / cohesion

**S2 — Inline variant instead of `cva()` extension (🟡)**
A consumer of a shadcn primitive (e.g. `<Button>`) extends its visual style via conditional className strings (`className={cn(isDanger && 'bg-red-500 text-white')}`) instead of adding the variant to the primitive's `cva()` config. Variant explosion across consumers — same visual concept declared N times. Evidence: grep `<<Primitive>.*className={cn\(` with conditional Tailwind class injections; check the primitive's `cva` config for the matching enum case. Heuristic — surface for reviewer confirm. Fix: add the variant to the primitive's `cva(...)` and use the typed `variant=` prop.

### Dimension 7 · Layering / dependency direction

**S4 — Deep relative import instead of declared alias (🟡)**
A consumer imports `components/ui/<X>` via `../../../components/ui/button` rather than the `aliases.ui` value from `components.json` (typically `@/components/ui/button`). Aliases exist precisely so refactors don't break callers; bypassing them re-introduces the coupling shadcn aliases are designed to remove. Evidence: grep imports targeting `components/ui/` and confirm path matches the alias prefix. Fix: use the alias.

### Dimension 9 · Type safety / contract clarity

**S3 — Primitive without `forwardRef` on React 18 or lower (🟠)**
Check the `react` version first. On 18 or lower, a file in `components/ui/` that wraps a DOM element or Radix primitive without `React.forwardRef` drops the caller's `ref`. On React 19 this never fires: `ref` is a normal prop, and shadcn removed `forwardRef` from its components. Do not add it back.

## Anti-patterns

- Re-flagging god-component / props-bloat / RSC boundary — owned by `[react]`.
- Promoting `S2` to 🔴 without inspecting the variant config — it's a 🟡 by default; shadcn permits inline overrides for one-off cases.
- Flagging `<Button asChild>` patterns (Radix Slot composition) — that IS the canonical pattern.
- Treating `style: "default"` vs `"new-york"` as a finding — stylistic, not architectural.
