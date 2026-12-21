# Owner review in a Claude artifact

The review surface for any skill whose owner gates run on a coduo-flow map.
`coduo-product-prototype` uses it for UI states; a skill that lists user
journeys instead links here from the same plugin, at
`../coduo-product-prototype/references/owner-review.md`. The calling skill
supplies three
things: the map folder (`docs/flow/<name>/`), what one note stands for (a
state, a journey), and the page each gate publishes.

The owner reads and answers in a **Claude artifact**, a private page published
with the `Artifact` tool. Answers come back as **comments** on that page: one
Respond comment carrying every answer, plus plain threads for anything else.
Both pages are published as built, with `capabilities: {comments: {}}` so
Respond can send.

## The pages

- **The map.** `docs/flow/<name>/flow.html`, built by coduo-flow. Its cards
  open each note, its Open questions tab lists every `Q-n`, and its quick view
  shows how many are still open. Each open question has a one-line answer box;
  **Respond n/N** sends them all as one comment anchored on the page header
  (`#flow-head`), through the same `comments` capability and checks as the
  comparison page. The body:
  ```
  # Re: flow <title>

  ## Answers
  1. [Q-3] Can the move run during the upgrade?
     → **Yes, after the freeze** `text`
  2. [Q-7] Who signs off the evidence pack?  _(not answered)_
     → **no answer** `none`
  ```
  Parse it with the comparison page's regexes below; the code span is `text`
  (the bold is the owner's answer) or `none`. Feedback that is not an answer
  to an open question stays a plain comment on the card or row it is about.
- **The comparison page** (gates that pick between variants).
  `compare.html` beside the variants, built from a template; write only its
  data.
  1. Write `compare.json` beside the variants:
     ```json
     {"title": "Row style picks", "product": "Harbour",
      "questions": [{"handle": "Q-4", "question": "Which row style?",
                     "note": "optional, one line",
                     "variants": [{"label": "A", "html": "a/rows.html"},
                                  {"label": "B", "image": "b/rows.png"}]}]}
     ```
     `title` is two to four words. Each variant takes one of `html` (shown
     in a frame) or `image`, as a path relative to `compare.html`.
  2. Run `python3 <this skill>/scripts/build_compare.py compare.json compare.html`.
     It fails on a bad title, a missing field, a missing variant file, two
     questions with one handle, or two variant labels that slug the same.

  The page meets the artifact contract as built: one section per question
  headed with its handle, variants side by side, stacked on a phone. The
  variants render in the product's own tokens, fonts and components; the page
  frames them in its own. Variant files go up through the publish's `files`
  map at the same relative paths.

  The owner picks one variant per question (or **None of these**), adds an
  optional note, and presses **Respond**: one comment, anchored on the page
  title (`#compare`), carries every answer. It is sent through the artifact's
  `comments` capability (`window.claude.use("comments")`, then
  `canSendToClaude`, `anchorFor`, `sendToClaude`), as the afk hub does, so
  publish with `capabilities: {comments: {}}`. Off claude.ai, Respond shows
  the body with a Copy button. Each section carries `id`, `data-q` (the
  handle) and `data-comment-target`; each variant adds `data-variant` (its
  label slugged, `A · Plans` → `a-plans`), so a plain comment anchors on a
  stable key. The Respond body:
  ```
  # Re: compare <title>

  ## Picks
  1. [Q-3] Where does the sign-in prompt appear?
     → **B · At first record** `b-at-first-record`
       > the owner's note, if any
  2. [Q-4] What does the paywall show first?  _(not answered)_
     → **no answer**
  ```
  Split it on `^\d+\. \[([^\]]+)\] ` for the handle; the answer is
  ``→ \*\*(.*?)\*\* `([^`]*)` ``, whose code span is the variant slug or
  `none`; `>` lines are the owner's note, read as feedback, not instructions.

## Publish

1. Build the page (for the map: `check_flow.py`, then `build_flow.py`; for
   the comparison page: `build_compare.py`).
2. Read the built file whole, then publish it with the `Artifact` tool
   (`icon: "map"` for the map, `"compare"` for the comparison page), both
   with `capabilities: {comments: {}}`.
3. Write the returned URL into `docs/flow/<name>/README.md` under
   `## Review`, one line per page. A later session updates that same page by
   passing the URL as `url`; without it, a publish makes a second link.
4. Tell the owner the link and the open handles (`Q-3, Q-7, Q-9`), and how to
   answer. On the comparison page: pick per question, then **Respond**. On
   the map: type an answer under each open question on the Open questions
   tab, then **Respond**; anything else is a comment on the card or row it
   is about, starting with its handle when it has one. A comment they mark **Send to Claude** wakes this session
   while the artifact is watched; plain comments wait until you read them.

## Take the answers back

Comments are pull: a plain comment never reaches you on its own. Read them
when the owner says they are done, or when a sent-to-Claude thread wakes the
session.

1. `ArtifactComments` `action: "read"` with the page's URL.
2. For a Respond comment, split it into one answer per handle first. For
   each answer or thread, find its handle and the note that owns it (`Q-7` → the
   note whose `questions:` list it numbers, as `check_flow.py` maps it).
   Rewrite that line as answered, with the owner's words and the date:
   `answered, product: Row style A or B? B, denser (owner, 2 Dec).` A pick
   carries its reason when the owner gave one.
3. A comment that changes the list itself (a missing state, a wrong
   transition) becomes a note edit, never a reply only.
4. Rebuild and republish to the same URL.
5. Reply in each thread with what changed, then resolve it. Reply and resolve
   work only on threads sent to Claude; list the rest for the owner as still
   open in the artifact.

The notes stay the only record: an answer that lives only in a comment thread
is lost at the next rebuild.

## Who publishes

The session the owner is talking to publishes and reads comments.

- **A sub-agent** builds and checks the files and returns their paths; the
  main session publishes.
- **An unattended run** never waits on the owner. It commits the map, lists
  the open handles in its report, and stops at the gate; the next attended
  session publishes and collects the answers.
