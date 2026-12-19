# Flow map JSON schema

`repository`, `description`, `nodes`, `edges` and `flows` are required.

```json
{
  "schemaVersion": "1.0.0",
  "repository": "Atlas",
  "description": "One line under the title, and the diagram's fallback subtitle.",
  "generatedFrom": ["docs/CODE-MAP.md", "src/", "api/"],
  "architecturalConstraints": ["Invariants a reviewer would reject a PR for breaking."],
  "knownIssues": [
    { "kind": "import-cycle", "path": ["a.ts", "b.ts", "a.ts"], "source": "docs/CODE-MAP.md" }
  ],
  "dashboardCapabilities": { "flowDiscovery": ["Search by flow label, operation, or source path"] },
  "layout": { "width": 1480, "height": 980, "lanes": [{ "y": 26, "label": "Entries and presentation" }] },
  "nodes": [],
  "edges": [],
  "flows": []
}
```

## nodes

```json
{
  "id": "web-entry",
  "label": "Web entry",
  "layer": "runtime",
  "kind": "entry-point",
  "paths": ["src/entry-web.tsx", "src/WebApp.tsx"],
  "technology": ["React 19", "Vite"],
  "description": "Mounts the browser-only tree and stays free of native imports.",
  "responsibilities": ["Mount web providers", "Preserve the browser bundle boundary"],
  "position": { "x": 260, "y": 120 }
}
```

`id`, `label`, `layer`, `description` and `position` are required by validate.

- `id`: stable kebab-case; renaming discards stored QA ticks for flows that name
  it.
- `label`: two or three words; the 184x58 card clips longer text.
- `layer`: the row band and colour (assigned per layer in first-appearance
  order). Default set: `external`, `runtime`, `presentation`, `feature`,
  `application`, `state`, `domain`, `data`, `integration`, `platform`,
  `server`, `storage`, `native`, `tooling`.
- `kind`: role within the layer (`actor`, `entry-point`, `shell`, `routing`,
  `feature-group`, `user-flow-controller`, `service`, `adapter`, `client`,
  `cache`, `store`, `port`, `external-service`, `toolchain`). Not rendered.
- `paths`: repo-relative files, shown in the tooltip and searched. External
  systems have none; give them `technology`.

## edges

```json
{
  "id": "e24",
  "source": "graphql-operations",
  "target": "github-api",
  "relation": "requests",
  "description": "Typed operations issue the network call.",
  "protocol": "HTTPS GraphQL"
}
```

- `id`: short and sequential (`e01`, `e02`).
- `relation` (required): lowercase verb phrase read as `source <relation>
  target`; the arrow's tooltip.
- `protocol`: the mechanism ("Tauri IPC", "TanStack Query", "HTTPS REST").
- One edge per distinct relationship; flows sharing a connection share its id.

## flows

`id`, `category`, `label`, `summary` and `steps` (at least two) are required;
each optional field renders its own block.

```json
{
  "id": "create-issue",
  "category": "user",
  "label": "Create an issue",
  "summary": "Create the issue, add it to the project, and apply project fields without blocking the composer.",
  "trigger": "Submit ComposeDialog from the board, sidebar, or command palette.",
  "steps": ["user", "compose-issue", "optimistic-cache", "mutation-service", "github-api"],
  "edgeIds": ["e59", "e60", "e61", "e62", "e24"],
  "operations": ["create-issue", "add-item-to-project", "set-field-value per selected field"],
  "successOutcome": "The composer clears, a pending card appears, and its temp id swaps to the real one.",
  "failureBehavior": "The pending card is removed and stage-aware Retry resumes without a duplicate issue.",
  "sourcePaths": ["src/features/compose/ComposeDialog.tsx"],
  "qa": {
    "manual": [
      {
        "id": "pending-card",
        "label": "Submit a valid issue with the network throttled.",
        "expected": "The composer clears immediately and a pending card shows the composed title."
      }
    ],
    "automated": [
      {
        "label": "Composer and staged-create tests",
        "command": "npm run test:run -- src/features/compose/ComposeDialog.test.tsx",
        "paths": ["src/features/compose/ComposeDialog.test.tsx"]
      }
    ]
  }
}
```

- `category`: `user` or `system`, the dashboard's two filter tabs (`user` is
  the default view).
- `steps`: node ids in narrative order from the actor or trigger; the highlight
  set and the QA panel's "Path" list.
- `edgeIds`: edges the flow traverses, highlighted with a filled arrowhead.
  Cover every step; validate warns otherwise.
- `qa.manual[].id`: stable kebab-case, unique in the flow; keys the checkbox in
  browser storage. `expected` is required.
- `qa.automated[].command` is required.

## Canvas

`layout.width` x `layout.height` (default 1480x980) is the SVG viewBox. Cards
are 184x58; `position` is the top-left corner.

- Left to right: actors and entry points left, external services right.
- Nodes sharing a `layer` share a y band. Columns at x = 40, 260, 480, 700, 920,
  1040, 1260 and rows 80px apart leave room for arrows.
- Keep 8px clearance; validate warns on closer cards and on cards outside the
  canvas.
- `layout.lanes` draw a labelled rule at each `y`, one per band. Optional.

## What the renderer ignores

`schemaVersion`, `kind`, `responsibilities`, `edges[].description`,
`edges[].protocol`, `flows[].trigger`, `generatedFrom`,
`architecturalConstraints`, `knownIssues` and `dashboardCapabilities` never
reach the page. They are provenance for the next maintainer: keep them true or
drop them.
