---
name: coduo-product-prototype
description: Build or extend a product's binding interaction prototype — the pre-approved frontend an unattended run later wires a backend behind. Runs state list → design variants → build on the real shell → freeze, with the owner reviewing a coduo-flow state map in a Claude artifact at each gate. Use when the user says "build a prototype for this idea/product", when coduo-wayfinder needs a full product prototype, or when freezing a prototype before an AFK run. For a throwaway prototype answering one design question, use `prototype` instead.
---

# Coduo product prototype

The prototype you build here is the product's frontend, not a sketch of it.
The owner tunes and approves it live; the unattended run then wires the
backend behind its seam and may not rebuild what you made. Everything below
serves that: build on the **real shell**, behind a **seam**, toward a
**freeze**.

The doctrine — why the real shell, the state list, the freeze contract — is
`brain/cookbooks/prototype-first.md` in the owner's knowledge
project. Read it once per product, before step 1; if the project's location
is unknown on this machine, find it with
`mcp__open-knowledge__search({ query: "prototype-first" })`.

## The owner reviews in a Claude artifact

Steps 1 and 2 end on an owner decision. The owner makes it in a Claude
artifact: the state map from step 1, then the variant comparison from step 2,
each published with the `Artifact` tool and answered through comment threads.
[`references/owner-review.md`](references/owner-review.md) is the whole loop
(publish, collect answers, write them back, who publishes); read it before the
first publish.

## 1. The state list comes first

Before any code, list every surface and its states (populated, empty, error,
first-run, …). This list is the outside artifact the prototype is later
counted against: a state invented during building joins the list the moment
it is invented, never left implicit. Mark each state **settleable** (a rest
state a picture can capture) or **in-flight** (only a behavioural test can pin
it), and say how to open it.

The list is a **coduo-flow map** in `docs/flow/<feature>/`, one note per
state. Load the `coduo-flow` skill for the note schema and the build; this
section only fixes how a state list maps onto it. The notes are the source of
truth, and the freeze in step 4 counts states against them. The owner reads
the map through the artifact review above, in place of coduo-flow's own
review step.

- **`flow.json`:**
  - `kinds`: `settleable` (`tone: plain`, label "Rest state") and `in-flight`
    (`tone: warn`, label "In-flight state"). Nothing else.
  - `path.areas`: one per surface. These are the swim lanes.
  - `path.steps`: what the user does through the feature, in order ("Open the
    sheet", "Pick a person", "Send"). This is the progress along the top of the
    User path tab, so name each step in the user's words, not the screen's.
  - `lanes` and `spine`: the transition graph's columns and its happy path.
  - `categories`: `{"product": "Owner", "code": "Build"}`.
- **Each state note:** `id` and `node` name the state; `kind` is
  `settleable` or `in-flight`; `area` is its surface and `step` the user step
  it belongs to; `depends_on` / `unlocks` are the transitions a Client can
  cause, with `loops_to` for a way back (a retry, a dismiss). The first fact
  is `How to open: …` (a fixture and a click, or "behavioural test only").
- **Open questions:** every assumption the list makes that the spec does not
  settle is a `product:` line in `questions:` on the state it touches. The
  owner answers it in the artifact as `Q-n`.

Done when: the map passes `check_flow.py`, is built and committed, the owner
has confirmed the list in the artifact, and every question is an `answered,`
line in its note.

## 2. Design variants, before any prototype code

Variants come at two levels, and the owner picks at both:

- **The whole feature first.** Two or three variants of the complete feature
  in place: where it lives in the product (its own page, a section of an
  existing modal or settings screen, a panel), drawn inside the product's real
  surrounding chrome, with every surface in it. A fragment shown on its own
  cannot be judged; in the Harbour theming round the owner rejected three of
  four isolated surfaces and asked to "show the full UI" before the placement
  (inside the existing Settings modal) was even on the table.
- **Then each surface with a real design question** (a control's shape, how a
  choice is presented, an error treatment): two or three variants, each drawn
  inside the picked whole-feature frame, never as a floating fragment. A
  surface whose shape follows directly from the spec needs none; say so in
  that surface's populated-state note rather than inventing alternatives.

Each pick is a question on the map: the whole-feature placement on the
feature's entry state, each surface's question on its populated state
(`product: Which row style, A, B or C?`). The handle it gets (`Q-n`) heads that
question's section on the comparison page.

Show conditional UI only in the state that triggers it: a warning appears in
the failing frame, not in the passing one.

- **Where:** on a design canvas when one is connected (the Claude Design
  canvas MCP, or Doop at `https://doop.design/mcp`). Canvases are for
  exploring variants only; the prototype still runs on the real shell. When no
  canvas is connected, build each variant as HTML in
  `docs/prototypes/<feature>/variants/`.
- **Canvas layout:** one Page for the whole-feature variants, then one Page
  per surface. Claude Design lists only
  root-level `.html` files as Pages, so write each surface's board at the
  project root (`D1-<surface>.dc.html`), with `support.js`, shared CSS and an
  `assets/` folder beside it and every path relative (`./assets/...`). A board
  in a subfolder is missing from the Pages menu and the canvas looks empty.
- **Fidelity:** each variant uses the product's real tokens, fonts and
  components, and shows the surface's populated state plus its hardest state
  (usually error or empty).
- **Into the repo:** the canvas root is mirrored into
  `docs/prototypes/<feature>/variants/` (same layout, so the relative paths
  work in both), and each Page's canvas URL goes in the body of the note that
  asks the question; a variant that lives only on a canvas never reaches the
  build.
- **Picks:** build `docs/prototypes/<feature>/variants/compare.html`, the
  comparison page from the owner-review reference, and publish it. The owner
  picks one variant per question and presses Respond, which sends every pick
  in one comment; each pick, and its note when given, becomes that question's
  `answered,` line.

Done when: the whole-feature question and every surface flagged with a design
question are `answered,` lines in the map, rebuilt and committed. The picks
bind step 3's build.

## 3. Build on the real shell

Build the picked variant of each surface. Pick the branch by platform.

### SwiftUI (macOS / menu bar)

Work inside the generated product repo; if none exists yet, the
`coduo-swiftui-factory` generates it first (`validate → plan → generate`
from a manifest). The product's own AGENTS.md section **"Prototypes run on
the real shell"** is the binding contract for this branch; follow it over
this file where they differ.

- The recipe ships the starting point: `App/PrototypeScene.swift`
  (screen-sized transparent panel, real level and materials) reading the
  shipped store protocol from the preview fixture. Grow that scene; every
  prototype view renders from the store protocol, never from literals.
- **The prototype is product code, never gated.** Build it ungated on a
  feature branch; it ships when the branch merges, and the freeze is that
  merge. If the recipe's scene still starts with `#if DEBUG`, remove the gate
  in the first commit. `#if DEBUG` wraps developer tools only (tuning
  inspector, replay, debug menus), never a feature, a view or a live data path.
  Sample data runs only under an explicit launch flag and never mixes into
  live data. Nothing fake stands in for a missing feature: a gap shows as a gap
  and gets a ticket. Never add a feature flag or env-variable switch without
  The owner's explicit yes, asked with the flag's name and what it turns on or
  off.
- **Phase A**: everything happens inside the one panel — motion as
  interruptible springs in SwiftUI, tuning knobs in a separate `#if DEBUG`
  inspector window. This keeps slider-speed iteration with real coordinates,
  level, and materials.
- **Phase B**: split into the real window population (panel per display,
  window per sticky/item) the first time a tuning value has to be read from
  `NSScreen` — edge reach, reveal thresholds. Finish tuning in Phase B.
- Decide the **drag ruling** in writing the moment any window is draggable:
  own the drag (event loop; tuned release momentum works) or delegate it
  (`isMovableByWindowBackground`; AppKit snapping, no release velocity).
  The two are mutually exclusive.

### Next.js (web)

The real shell is the real route in the real app: mount the prototype at its
production route behind a flag, inheriting the live layout, providers, and
data-fetching boundary. The seam is the store: in-memory data behind the same
interface the product will implement. A prototype stranded in Storybook or a
`/playground` route inherits none of the shell and will be rebuilt — the
failure this skill exists to prevent.

### Both branches

- Sample data flows through one fixture; tuning values live as data in one
  file. A number the owner tuned appears in code only through a token.
- The owner approves by running it. Feel decisions are theirs; when a change
  alters something they approved, show them the running result, not a diff.

Done when: every state on the list is reachable in the running prototype and
The owner has approved each surface live.

## 4. Freeze — before every unattended run

A freeze is the commit after an owner approval, cut before every unattended
run: the first one, and again after each offline iteration on the prototype.
Between runs the owner iterates freely; unattended tasks never own prototype
files. Each freeze re-runs the whole list — re-export what changed,
re-capture the states whose surfaces moved, re-approve what the owner has
not yet seen running.

- The freeze sha is recorded in the product's `docs/prototypes/`.
- The tuning file is exported and a test pins the tokens to it — the test
  fails when a token drifts.
- Every settleable state on the list is captured through the product's one
  capture path (SwiftUI branch: `docs/design/baselines/P<NN>-<state>.png`,
  validated by `scripts/design/freeze-frames.sh` exiting 0).
- The census names every production file the motion ruling governs and its
  check exits 0 (SwiftUI branch: `docs/design/physics-surfaces.txt` +
  `scripts/design/physics-census.sh`) — and was seen exiting non-zero at
  least once first, on a planted violation.
- The drag ruling (SwiftUI branch) is written into the product's GOAL.md.

Done when: every bullet holds on the freeze commit, and the state map from
step 1 (`docs/flow/<feature>/`) has no uncaptured `kind: settleable` note and
no unpinned `kind: in-flight` note.
