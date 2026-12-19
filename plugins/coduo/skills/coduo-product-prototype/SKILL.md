---
name: coduo-product-prototype
description: Build or extend a product's binding interaction prototype, the owner-approved frontend an unattended run later wires a backend behind (state list, variants, real-shell build, freeze). Use for "build a prototype for this idea/product", when coduo-wayfinder needs a full prototype, or to freeze one before an AFK run. A throwaway prototype for one design question is `prototype`.
---

# Coduo product prototype

This is the product's frontend, not a sketch: the owner approves it live, and
the unattended run wires the backend behind its seam and may not rebuild it.
Build on the real shell, behind a seam, toward a freeze.

The doctrine is `brain/cookbooks/prototype-first.md` in the owner's knowledge
project. Read it once per product before step 1; if its location is unknown,
`mcp__open-knowledge__search({ query: "prototype-first" })`.

Steps 1 and 2 end on an owner decision made in a Claude artifact (the state map,
then the variant comparison). Read
[`references/owner-review.md`](references/owner-review.md) before the first
publish.

## 1. The state list comes first

Before any code, list every surface and its states (populated, empty, error,
first-run, …). The prototype is counted against this list; a state invented
while building joins it at once. Mark each **settleable** (a picture can
capture it) or **in-flight** (only a behavioural test can pin it), and say how
to open it.

The list is a coduo-flow map in `docs/flow/<feature>/`, one note per state.
Load `coduo-flow` for the schema and build; the owner reviews through
owner-review.md instead of coduo-flow's review step.

- `flow.json`:
  - `kinds`: `settleable` (`tone: plain`, label "Rest state") and `in-flight`
    (`tone: warn`, label "In-flight state"). Nothing else.
  - `path.areas`: one per surface (the swim lanes).
  - `path.steps`: what the user does, in order, in the user's words ("Open the
    sheet", "Pick a person", "Send").
  - `lanes` and `spine`: the transition graph's columns and happy path.
  - `categories`: `{"product": "Owner", "code": "Build"}`.
- Each state note: `id` and `node` name the state; `kind` is `settleable` or
  `in-flight`; `area` is its surface, `step` its user step; `depends_on` /
  `unlocks` are the transitions a Client can cause, `loops_to` a way back
  (retry, dismiss). The first fact is `How to open: …` (a fixture and a click,
  or "behavioural test only").
- Every assumption the spec does not settle is a `product:` question on the
  state it touches, answered by the owner as `Q-n`.

Done when the map passes `check_flow.py`, is built and committed, the owner has
confirmed it, and every question is an `answered,` line.

## 2. Design variants, before any prototype code

- **Whole feature first:** two or three variants of the complete feature in
  place (own page, a section of an existing modal or settings screen, a panel),
  inside the product's real chrome, every surface shown. Isolated fragments
  cannot be judged: in the Harbour theming round the owner rejected three of
  four and asked to "show the full UI".
- **Then each surface with a real design question:** two or three variants,
  each inside the picked whole-feature frame. A surface whose shape follows
  from the spec needs none; say so in its populated-state note.
- Each pick is a question on the map: placement on the feature's entry state,
  each surface's on its populated state (`product: Which row style, A, B or
  C?`). Its `Q-n` heads its section on the comparison page.
- Show conditional UI only in the state that triggers it.
- **Where:** a design canvas when connected (the Claude Design canvas MCP, or
  Doop at `https://doop.design/mcp`), for variants only. Otherwise HTML in
  `docs/prototypes/<feature>/variants/`.
- **Canvas layout:** one Page for whole-feature variants, then one per surface.
  Claude Design lists only root-level `.html` files as Pages, so write each
  board at the project root (`D1-<surface>.dc.html`) with `support.js`, shared
  CSS and `assets/` beside it and every path relative (`./assets/...`).
- **Fidelity:** the product's real tokens, fonts and components; populated
  state plus the hardest state (usually error or empty).
- **Into the repo:** mirror the canvas root into
  `docs/prototypes/<feature>/variants/` (same layout), and put each Page's
  canvas URL in the body of the note asking the question.
- **Picks:** build and publish `docs/prototypes/<feature>/variants/compare.html`
  per owner-review.md. Each pick, with its note, becomes that question's
  `answered,` line.

Done when the whole-feature question and every flagged surface are `answered,`
in the map, rebuilt and committed. The picks bind step 3.

## 3. Build on the real shell

Build the picked variant of each surface.

### SwiftUI (macOS / menu bar)

Work in the generated product repo; if none exists, `coduo-swiftui-factory`
generates it (`validate → plan → generate` from a manifest). The product's
AGENTS.md section "Prototypes run on the real shell" wins where it differs from
this file.

- Grow the recipe's `App/PrototypeScene.swift` (screen-sized transparent panel,
  real level and materials, reading the store protocol from the preview
  fixture). Every view renders from the store protocol, never literals.
- The prototype is product code, never gated: build it on a feature branch; the
  freeze is the merge. If the scene starts with `#if DEBUG`, remove the gate in
  the first commit. `#if DEBUG` wraps developer tools only (tuning inspector,
  replay, debug menus). Sample data runs only under an explicit launch flag and
  never mixes into live data. A missing feature shows as a gap and gets a
  ticket. Add no feature flag or env-variable switch without the owner's yes,
  asked with the flag's name and what it toggles.
- Phase A: everything inside the one panel, motion as interruptible SwiftUI
  springs, knobs in a separate `#if DEBUG` inspector window.
- Phase B: split into the real window population (panel per display, window per
  item) the first time a tuning value must be read from `NSScreen` (edge reach,
  reveal thresholds). Finish tuning there.
- Write the drag ruling as soon as any window is draggable: own the drag (event
  loop; tuned release momentum) or delegate it (`isMovableByWindowBackground`;
  AppKit snapping, no release velocity). Not both.

### Next.js (web)

Mount the prototype at its production route behind a flag, inheriting the live
layout, providers and data-fetching boundary. The seam is the store: in-memory
data behind the interface the product will implement. Never Storybook or a
`/playground` route; those inherit no shell and get rebuilt.

### Both

- Sample data through one fixture; tuning values as data in one file, reaching
  code only through tokens.
- The owner approves by running it. When a change alters something they
  approved, show the running result, not a diff.

Done when every listed state is reachable in the running prototype and the
owner has approved each surface live.

## 4. Freeze, before every unattended run

A freeze is the commit after an owner approval, cut before every unattended run
(the first and after each offline iteration). Unattended tasks never own
prototype files. Each freeze re-runs the whole list: re-export what changed,
re-capture moved surfaces, re-approve what the owner has not seen running.

- The freeze sha is recorded in the product's `docs/prototypes/`.
- The tuning file is exported and a test pins the tokens to it.
- Every settleable state is captured through the product's one capture path
  (SwiftUI: `docs/design/baselines/P<NN>-<state>.png`, validated by
  `scripts/design/freeze-frames.sh` exiting 0).
- The motion census names every governed production file and its check exits 0
  (SwiftUI: `docs/design/physics-surfaces.txt` +
  `scripts/design/physics-census.sh`), and was seen exiting non-zero once
  first on a planted violation.
- The drag ruling (SwiftUI) is written into the product's GOAL.md.

Done when every bullet holds on the freeze commit and `docs/flow/<feature>/`
has no uncaptured `kind: settleable` note and no unpinned `kind: in-flight`
note.
