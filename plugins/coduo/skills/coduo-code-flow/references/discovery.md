# Discovery: where the model comes from

Read in this order; each pass feeds the next.

## 1. The repo's own architecture docs

`docs/CODE-MAP.md`, `docs/architecture.md`, `docs/developer/*`, `AGENTS.md`,
`CLAUDE.md`, `README.md`. Adopt their names for node labels.

If a `graphify-out/` directory exists, `graphify explain "<concept>"` answers
"where is X defined, who calls it" in one call.

## 2. Entry points and boundaries

Find where control enters or leaves the process:

- entry files (`src/main.*`, `src/entry-*.*`, `app/layout.*`, `index.*`)
- route tables, router config, page directories
- HTTP and RPC clients, generated API operations
- persistence: caches, stores, databases, local files, keychains
- external services: third-party APIs, auth, payment, telemetry
- build and CI: the scripts a maintainer runs before merging

Every boundary is at least one node and every crossing at least one edge.
Internal helper modules matter least.

## 3. Flows

Both categories are required.

- **User flows** start with a human action (dialogs, forms, drag handlers, row
  actions, command palettes). One per journey a user would name ("create an
  issue"), not one per function.
- **System flows** run without a human: startup, hydration, auth exchange,
  background sync, cache restore, CI gates.

Chase each from trigger to durable effect: what the user does, the components in
order, what changes on success, and what happens on failure (the half most maps
omit).

## 4. QA

Find each flow's existing tests and the repo's runner command (`package.json`
scripts, `Makefile`, CI workflow); `command` must paste and run. Manual checks
cover what tests cannot see, especially optimistic state and failure recovery,
each as an action and its expected result.

## 5. Constraints and known issues

`architecturalConstraints`: invariants a reviewer would reject a PR for
breaking, taken from docs and lint or boundary config, not inference.
`knownIssues`: documented structural defects (import cycles, layering
violations, dead adapters), each citing its source doc.
