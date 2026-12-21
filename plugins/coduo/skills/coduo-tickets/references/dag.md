# The epic's dependency diagram

Draw from the `tasks:` block, not from native issue dependencies or prose. Every task appears
once, every `depends_on` edge appears once, and no edge is invented for layout.

- `flowchart TD` with a quoted `title:`. Node ids `T<issue>` for tasks, `G1`… for gates outside
  the epic. Labels are `#<n> <short title>`.
- One subgraph per phase: a task sits in the earliest phase after all its dependencies.
  Independent tasks share a phase labelled `— parallel`. Work outside the epic (another epic's
  merge, a human provisioning step) goes in an `External · … gates` subgraph. A `gate: before`
  task is a real task in its phase, not an external gate.
- One class per node, from this palette, meaning kept stable across epics:

  ```
  classDef foundation fill:#111827,color:#f9fafb,stroke:#000000
  classDef core fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
  classDef expansion fill:#ffedd5,stroke:#ea580c,color:#7c2d12
  classDef gate fill:#dcfce7,stroke:#16a34a,color:#14532d
  classDef external fill:#f3e8ff,stroke:#9333ea,color:#581c87
  ```

- Highlight only the critical path or a cross-epic or human gate edge with
  `linkStyle <i> stroke:#dc2626,stroke-width:2px`. Indices count from zero in declaration
  order, and `A --> B & C` declares two edges.
- Before publishing, check there are no cycles, phase order respects dependencies, every node
  has a class and `linkStyle` indices are exact.
- Replace only the diagram block in the epic body; keep the prose, links and the `afk:` fence,
  then read the published block back.
  When the graph changes, edit `tasks:` and re-render, never the picture alone.
