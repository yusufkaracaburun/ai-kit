---
name: tailwind
description: Tailwind CSS conventions — utility-first, design tokens via the theme, no arbitrary values without reason
applies_to:
  frameworks: ["tailwindcss", "tailwind"]
  languages: []
  architectures: ["frontend"]
universal: false
default_mode: always-on
paths: ["tailwind.config.*", "**/*.css", "**/*.tsx", "**/*.jsx", "**/*.vue", "**/*.astro", "**/*.svelte", "**/*.blade.php"]
weight: medium
repo_age_min_years: 0
---

# Tailwind CSS conventions

Tailwind is a design-system primitive, not a CSS scratchpad. The discipline:
the theme is the source of truth, utilities are how you compose it,
custom CSS is the escape hatch you barely touch.

## Tokens in the theme, not literals

- Colors, spacing, fonts, breakpoints, radii — defined in CSS with
  `@theme`. Never `text-[#1a73e8]` or `p-[17px]` in markup.
- v4 does not detect `tailwind.config.*`, so tokens added there do nothing
  unless the CSS loads the file with `@config`. Only a v3 project defines
  tokens in it. On v4 leave `tailwind.config` in `components.json` blank.
- Arbitrary values (`w-[123px]`) signal a missing token. Add the token to
  the theme; don't bake one-offs into JSX.
- Tokens reference brand semantics (`bg-primary`, `text-muted-foreground`),
  not raw scale positions (`bg-blue-500`) — unless the brand really is
  "Tailwind blue 500".
- Dark mode: set CSS variables on `:root` and override them under `.dark` (or
  `prefers-color-scheme`), and map them once with `@theme inline`. Never nest
  `@theme` in a selector. Use the semantic name instead of a `dark:` variant
  on every utility.

## Component patterns

- Repeated utility strings ⇒ extract a component, not an
  `@apply`-rule. `@apply` belongs in the legacy escape hatch, not the
  default authoring style.
- Variant logic lives in `class-variance-authority` (`cva`), `tv()`
  (tailwind-variants), or a `clsx`/`twMerge` helper — never long
  string-concatenation in JSX.
- shadcn/ui components are the baseline for primitive UI. Customise via
  the theme, and add a reused variant to the primitive's `cva`; do not
  restyle it at each callsite.
- Don't ship arbitrary `style={{}}` overrides next to Tailwind classes. Pick
  one system per component.

## Conditional classes

- Use `cn()` (a `clsx` + `tailwind-merge` helper) to dedupe conflicts
  (`cn('p-4', condition && 'p-2')` → `p-2` wins).
- Boolean toggles, not ternary strings:

  ```tsx
  cn(
    'rounded-md text-sm',
    intent === 'danger' && 'bg-destructive text-destructive-foreground',
    disabled && 'opacity-50 pointer-events-none',
  )
  ```

## Responsive + state

- Mobile-first. `text-sm md:text-base lg:text-lg` — never the inverse.
- `focus-visible:` (keyboard focus), not `focus:` (mouse focus too) for
  visible-on-tab outlines.

## See also

- [`a11y.mini.md`](./a11y.mini.md) — `focus-visible` + contrast tokens.
- shadcn/ui: https://ui.shadcn.com — primitive components built this way.
- Tailwind theme docs: https://tailwindcss.com/docs/theme
