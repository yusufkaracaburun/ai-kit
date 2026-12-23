---
name: react-rsc
description: React Server Components conventions — server-by-default, "use client" boundaries minimal, no client/server confusion
applies_to:
  frameworks: ["nextjs"]
  languages: []
  architectures: ["frontend"]
universal: false
default_mode: always-on
paths: ["app/**", "src/app/**"]
weight: medium
repo_age_min_years: 0
---

# React Server Components (RSC)

In the App Router era, **server is the default and the client is the
exception**. Most bugs come from accidentally turning a server tree into
a client tree, or vice versa.

## The mental model

- A component is a **Server Component** by default. It runs on the server,
  ships no JS to the client, and can be `async` / fetch data directly.
- A module marked `"use client"`, and every module it imports, is client
  code. Server elements passed to it as props or `children` stay server.
- **Push `"use client"` as far down the tree as possible.** A `"use client"`
  on a page bundles the whole page; on a `<LikeButton />`, it bundles only
  the button.

## Data fetching

- Fetch in Server Components with native `async`/`await`. No `useEffect`
  loading patterns for initial data.
- **Co-locate fetching with the component that uses it.** Prop-drilling
  data from a parent is a code smell unless multiple children share it.
- `fetch` is not cached by default (Next.js 15+). Cache explicitly:
  `use cache` with Cache Components, else `cache: 'force-cache'` or
  `next: { revalidate }`. Wrap an ORM read that repeats within one render in
  React `cache()`. Don't reach for `react-query` on the server.
- **`react-query` / `swr` is for client-side mutations + interactive
  refetch flows**, not initial render. RSC handles initial render better.

## Mutations

- Use **Server Actions** for form submissions and state mutations from
  client components. Tag with `"use server"`.
- A Server Action is a public endpoint. Inside every action, authenticate
  the caller, authorize access to that record, and validate the arguments
  (`zod`, etc.) before touching the DB.
- Don't put Server Actions in the same file as a `"use client"` directive —
  Server Actions inside a client component file must be in a *separate*
  `"use server"` file.

## Boundaries that bite

- **Cannot import Server Components from Client Components directly.**
  Compose them: pass Server children into a Client wrapper via `children`
  prop.
- **Hooks (`useState`, `useEffect`, `useContext`) are client-only.** Using
  one accidentally turns a Server Component into an error.
- **No `window` / `document` access in Server Components.** Guard
  effects-style code behind `"use client"` or `useEffect`.
- **Props from server to client must be serializable.** Dates, Maps, Sets
  and Server Functions cross; class instances and other functions do not.
- **Never import a server-only module (DB client, secrets) into client
  code**: it can leak secrets into the bundle.
- `getServerSideProps` and `getStaticProps` do not exist in the App Router.

## Streaming + Suspense

- Wrap async Server Components in `<Suspense fallback={...}>` to stream
  HTML as data resolves. The fallback is what the user sees while the
  slow query runs.
- One `<Suspense>` per *independent* slow region — don't wrap everything
  in one Suspense, or one slow query blocks everything else.

## See also

- [`a11y.mini.md`](./a11y.mini.md) — RSC's HTML output must still be
  accessible.
- React docs on Server Components: https://react.dev/reference/rsc/server-components
- Next.js App Router: https://nextjs.org/docs/app
