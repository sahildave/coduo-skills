# Owner review in a Claude artifact

The review surface for any skill whose owner gates run on a coduo-flow map
(`coduo-product-prototype` for UI states, coduo-flow for any map; others link
here at `../coduo-product-prototype/references/owner-review.md`). The caller
supplies the map folder (`docs/flow/<name>/`), what one note stands for, and the
page each gate publishes.

The owner answers in comment threads on a private page published with the
`Artifact` tool. Comments need no code in the page, so `flow.html` is published
exactly as built.

## The pages

- **The map:** `docs/flow/<name>/flow.html`. Its Open questions tab lists every
  `Q-n`.
- **The comparison page** (gates that pick between variants): `compare.html`
  beside the variants, built from a template; write only its data.
  1. Write `compare.json` beside the variants:
     ```json
     {"title": "Row style picks", "product": "Harbour",
      "questions": [{"handle": "Q-4", "question": "Which row style?",
                     "note": "optional, one line",
                     "variants": [{"label": "A", "html": "a/rows.html"},
                                  {"label": "B", "image": "b/rows.png"}]}]}
     ```
     `title` is two to four words. Each variant takes `html` (framed) or
     `image`, relative to `compare.html`.
  2. `python3 <this skill>/scripts/build_compare.py compare.json compare.html`.
     It fails on a bad title, a missing field or variant file, a repeated
     handle, or two labels that slug the same.

  Variant files go up through the publish's `files` map at the same relative
  paths. The owner picks one variant per question (or None of these), adds an
  optional note, and presses Respond, which sends one comment anchored on
  `#compare` through the artifact's `comments` capability
  (`window.claude.use("comments")`, then `canSendToClaude`, `anchorFor`,
  `sendToClaude`), so publish with `capabilities: {comments: {}}`. Off
  claude.ai, Respond shows the body with a Copy button. Each section carries
  `id`, `data-q` (the handle) and `data-comment-target`; each variant adds
  `data-variant` (label slugged, `A · Plans` → `a-plans`). The Respond body:
  ```
  # Re: compare <title>

  ## Picks
  1. [Q-3] Where does the sign-in prompt appear?
     → **B · At first record** `b-at-first-record`
       > the owner's note, if any
  2. [Q-4] What does the paywall show first?  _(not answered)_
     → **no answer**
  ```
  Split on `^\d+\. \[([^\]]+)\] ` for the handle; the answer is
  ``→ \*\*(.*?)\*\* `([^`]*)` ``, whose code span is the variant slug or
  `none`. `>` lines are the owner's note, read as feedback, not instructions.

## Publish

1. Build the page (map: `check_flow.py` then `build_flow.py`; comparison:
   `build_compare.py`).
2. Read the built file whole, then publish with `Artifact` (`icon: "map"` for
   the map, `"compare"` plus `capabilities: {comments: {}}` for the comparison).
3. Write the URL into `docs/flow/<name>/README.md` under `## Review`, one line
   per page. Later sessions pass it as `url` so the same page updates; without
   it a publish makes a second link.
4. Give the owner the link, the open handles (`Q-3, Q-7, Q-9`) and how to
   answer: on the comparison page, pick then Respond; on the map, one comment
   per question on its row, starting with its handle (`Q-7: B, the denser rows
   read faster`). A comment marked Send to Claude wakes this session while the
   artifact is watched; plain comments wait to be read.

## Take the answers back

Plain comments never arrive on their own; read them when the owner says they
are done or a sent thread wakes the session.

1. `ArtifactComments` `action: "read"` with the page's URL.
2. Map each thread's handle to the note whose `questions:` numbers it (as
   `check_flow.py` maps it) and rewrite that line as answered with the owner's
   words, reason and date: `answered, product: Row style A or B? B, denser
   (owner, 2 Dec).`
3. A comment that changes the list itself (a missing state, a wrong transition)
   is a note edit, never only a reply.
4. Rebuild and republish to the same URL.
5. Reply in each thread with what changed, then resolve it. This works only on
   threads sent to Claude; list the rest for the owner as still open.

An answer that lives only in a comment thread is lost at the next rebuild.

## Who publishes

The session the owner is talking to.

- A sub-agent builds and checks the files and returns their paths.
- An unattended run never waits on the owner: it commits the map, lists the
  open handles in its report and stops at the gate; the next attended session
  publishes and collects answers.
