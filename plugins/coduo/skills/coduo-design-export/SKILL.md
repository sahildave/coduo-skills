---
name: coduo-design-export
description: |
  Export a Paper canvas's artboards into the repo as the binding spec (HTML,
  raw JSX, 2× PNG baselines, INDEX.md) and mirror them to Claude Design, with
  the fewest Paper MCP calls. Use for "export the boards", "sync the designs out
  of Paper", "get the screens into docs/design", a `board-sync`
  task, or a Paper weekly-limit error at a design gate. Not for canvas editing or board-to-SwiftUI.
disable-model-invocation: false
---

The Paper MCP has a weekly limit that, once hit, refuses every call touching a
file's content (`export`, `get_jsx`, `get_screenshot`, `list_files`). Spend it
once per artboard and never on what a script can do. After this, no lane needs
the canvas again.

Scripts are in `scripts/` beside this file; call them by absolute path.

## 1. Preflight: one unmetered call

`get_basic_info` with an explicit `fileId` (from
`app.paper.design/file/<fileId>/<page>`) gives the artboard list: ids, names,
sizes, positions. If it answers but `export` or `get_jsx` return `Weekly MCP
limit reached`, the limit is per file: ask the user to duplicate the canvas into
a new Paper file and use that id, before proposing a wait or an upgrade.

Settle the census before spending anything:

- **Boards** are screen-sized artboards (e.g. 393×852); odd sizes are
  components or scratch. Artboards the task or GOAL puts out of scope stay out
  even at the right size; say so in INDEX.md.
- **Same-named artboards are states until proven duplicates** (two
  `HOME_SEARCHING` boards were free-tier and subscribed). Export both, look,
  then decide.
- **Slugs come from downstream:** match what consumers glob for (a task's
  `checks:` such as `futari-*-perms-partial.png`, `pairs.d/<name>.tsv`, gallery
  IDs). A differing Paper name goes in the INDEX row, not the filename.

Write `manifest.tsv`, one line per board in flow order:
`<paper-name>\t<slug>\t<gallery-id|none>\t<note>`.

## 2. PNGs: one call

`export` takes every node at once: `{ "<id>": [{format: "png", scale: "2x"}],
... }`. Files land in `~/Downloads/<ArtboardName>@2x.png`; same-named artboards
overwrite each other, so export those in separate calls and move each out
between. Move everything into a scratch `png/` named by Paper artboard name
(`HOME_SEARCHING.png`, `HOME_SEARCHING_SUBSCRIBED.png`).

## 3. JSX: one call per artboard, nothing re-typed

`get_jsx` with `format: "inline-styles"`, one call per board (on the page root
it returns an empty string). Results of 50–90 KB are saved to a file by the
harness; lift the markup with

    python3 scripts/extract_jsx.py <tool-result.txt> jsx/<PAPER_NAME>.jsx

and never re-emit it. A result small enough to arrive inline must be written
with the Write tool; for an SVG glyph another board already carries, write
`@@GLYPH_NAME@@` and use `scripts/splice_glyphs.py harvest <earlier.jsx>
"<aria-label>" <GLYPH_NAME>` then `splice <new.jsx>` instead of retyping a 6 KB
`d=`.

Raster illustrations are public `url(https://app.paper.design/file-assets/…)`.
`scripts/fetch_assets.sh jsx/ <boards-dir>` vendors them into
`<boards-dir>/assets/` and prints the prefix for step 4.

## 4. Convert, place, check

    python3 scripts/place_boards.py manifest.tsv \
      --jsx jsx --png png --boards docs/design/<system>/boards \
      --baselines docs/design/baselines --prefix <product> \
      --assets-url-prefix <prefix from fetch_assets> \
      --fonts <app Resources dir> --family DMMono="DM Mono"

`--fonts` copies the product's bundled TTFs (under the app's `Resources/`) into
`boards/fonts/` so the HTML renders the real faces; `--width`/`--height`
default to 393×852. It numbers boards `<prefix>-NN-<slug>`, converts JSX to
standalone HTML (`scripts/jsx2html.py`), copies raw JSX to `boards/jsx/` and
PNGs to `baselines/`, writes `INDEX.md`, and checks that HTML and PNG stems
match, every PNG is 2× the artboard, and `scripts/design/blank-check.py` passes
if the repo has one. Exit 0 or it names the file.

Then look: `scripts/render_check.sh <board.html> out.png` renders one board
headless at 2×; Read it beside Paper's PNG, for the densest board and one with a
raster asset.

`INDEX.md` is a skeleton. Add export provenance (file name, id, date, method),
the step 1 rulings (what was left out and where its PNGs are), and that exact
values come from the HTML/JSX while the PNG is the vision judge's picture.

## 5. Commit and close the gate

Commit boards, baselines, INDEX and the task-file change together on the branch
the run uses as `--base`. If the export was a human gate (`gate: before` in a
task file), delete that line and move the task to `tasks-done/` with `status:
ready-for-agent` (the loader refuses any other status there); `afk wave
validate tasks/` should report it `[done]`.

Update the run's GOAL / spec: where the three forms live, what each is for, and
that Paper is out of bounds for a lane. Leave the Paper URL for humans.

## 6. Claude Design, from disk

    python3 scripts/gallery_page.py <boards-dir> /tmp/cd-stage \
      --title "<Product> — App Screens" --blurb "<provenance line>"

stages `boards/` plus one gallery page of iframes. Push with `DesignSync`:
`list_projects` → the product's project → `finalize_plan` with `localDir:
/tmp/cd-stage`, writes `["<title>.html", "boards/*.html", "boards/assets/*",
"boards/fonts/*.ttf", "boards/jsx/*.jsx"]`, `deletes: []` → `write_files` with
`localPath` per file, so contents go from disk and never through the model.
`mcp__claude_design__write_files` only takes inline data; don't use it here.

Record the canvas URL beside the repo path in `INDEX.md`. On a rename, re-stage
and re-push with the old path in `deletes`.

## Budget for a 15-board page

1 `get_basic_info` + 2 `export` (one batched, one for the same-name spare) + 15
`get_jsx` = 18 metered calls, zero repeats.
