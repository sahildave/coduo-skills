---
name: coduo-code-flow
description: |
  Build the interactive flow map for a repository: an architecture JSON model
  (nodes, edges, user and system flows, manual and automated QA) rendered into
  a standalone HTML explorer under `docs/architecture/`. Use when asked for
  "a flow map" of a repository's architecture, an architecture explorer, a QA
  dashboard of user journeys, or new flows after a feature lands. Planning or
  decision maps: coduo-flow.
disable-model-invocation: false
---

# Coduo code flow map

```
docs/architecture/<name>.json     the model      <- you write this
docs/architecture/<name>.html     the explorer   <- render.py generates it
```

The JSON is the single source of truth; `scripts/render.py` injects it into
`assets/flow-map-template.html`, so an edit in the HTML is lost at the next
render. Every flow carries QA: the map is a manual-test dashboard, not only a
diagram.

## Phase 1: Mine the repo

Every node label, path and flow step names something in the repo. Read
[`references/discovery.md`](references/discovery.md) for where to look and in
what order. Record what you read in `generatedFrom`.

Done when you can name every entry point, every boundary the data crosses and
every user journey the product ships, each with the file paths that implement
it. A node with no path or external system is invented.

## Phase 2: Write the model

Write `docs/architecture/<repo>-flow-map.json` against
[`references/schema.md`](references/schema.md);
[`examples/notes-app-flow-map.json`](examples/notes-app-flow-map.json) is a
small complete model.

- Edges are the graph; a flow's `steps` are a path through it and its `edgeIds`
  list existing edges. A missing edge goes into `edges`, never invented inside
  the flow.
- Every user flow gets manual QA with an `expected` result; automated checks
  carry a runnable command from the repo's own scripts.
- Positions are hand-placed (no auto-layout): left to right, layers in rows,
  `layout.lanes` labelling the bands.

Done when every shipped flow appears once with trigger, success outcome,
failure behaviour, source paths and QA.

## Phase 3: Validate, render, look

Run from this skill's directory:

```bash
python3 scripts/validate.py docs/architecture/<name>.json
python3 scripts/render.py docs/architecture/<name>.json
```

`validate.py` errors on dangling ids, duplicates and missing positions; it warns
on overlapping cards, orphan nodes and edges, and flows whose `edgeIds` don't
cover their `steps`. Clear errors and fix real warnings (only you can decide
where an overlapping card goes).

Open the HTML and select each flow: its nodes and edges light up. Crossed or
overlapping edges mean a node needs moving.

## Phase 4: Land both files

Commit the JSON and HTML together; an HTML that lags its JSON misleads the one
reader who cannot tell.

## Updating an existing map

Extend the JSON. Keep node, edge, flow and check ids stable: the dashboard keys
stored QA ticks on flow and check ids, so a rename silently discards a human's
ticks. Validate, render, commit both.
