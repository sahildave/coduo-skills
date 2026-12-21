---
name: coduo-flow
description: |
  Capture a working session as one markdown note per topic, wire the notes into
  a dependency graph, and build a self-contained HTML flow map whose cards open
  each note. Use when work spans several linked topics: idea validation,
  strategy or GTM, user flows, multi-epic or roadmap planning, wayfinding, or a
  hand-off, or when asked for "a flow map", "a roadmap" or "a decision map".
  Start as the discussion starts. One idea is one file: use coduo-discuss.
  Mapping an existing repo's code: coduo-code-flow.
disable-model-invocation: false
---

# Coduo flow

```
<dir>/flow.json      the config       <- you write this once
<dir>/NN-topic.md    the notes        <- you write these as you talk
<dir>/epics.json     the tracker      <- sync_epics.py generates it (optional)
<dir>/flow.html      the map          <- build_flow.py generates it
<dir>/READINESS.md   what can start   <- readiness.py generates it (optional)
```

The notes are the single source of truth. `flow.html` holds no data of its own,
so an edit there disappears at the next build. Frontmatter carries the graph
(`kind` is the card colour, `depends_on` the edges, `status` and open items the
dots); the body carries the thinking. Field rules:
[`references/note-schema.md`](references/note-schema.md).

## Open a finished map for review only

When the notes exist and the ask is only "let someone read and comment", skip
the build: publish the existing `flow.html` and run the comment loop as in
steps 4 and 5 of Phase 4. Rebuild only if feedback changes a note.

## Where the files go

```
docs/flow/
├── README.md                  index: what maps exist here, and what is NOT a map
├── <name>/                    one map
│   ├── flow.json
│   ├── README.md              what this map is; skipped by the build
│   ├── COMPANION.md           optional prose beside the notes — list it in `index`
│   ├── NN-topic.md            the notes
│   └── flow.html              generated
└── <other-companion>.md       anything derived FROM a map, not part of one
```

- Name the folder for the question it answers (`product-map`, `pricing`,
  `q3-plan`), never with a `-flow` suffix.
- `docs/flow/README.md` lists what is deliberately not a flow map (progress
  tables, acceptance checklists, design folders owned by other tools), so they
  are not folded in later.
- Anything derived from a map lives in the folder and is named in `index`, or
  sits beside the folder. It is never the only home for a conclusion.

Optional tabs, schema in note-schema.md:

- A `path` block adds a first tab, **User path**: user steps as a flowchart,
  areas as swimlanes, each topic a card with its open tickets. Start here on a
  new product.
- A `swimlanes` block adds **Swimlanes**: topics by `area` row and `column`, for
  scope against a bar (built, must land, on the line, out, after).
- One folder can carry both: give topics a `kind` with tone `none` plus `step`,
  `area`, `column`; give launch cards `depends_on`, `start`, `length`.

Otherwise the page is Roadmap, Schedule, Open questions, Risks, each present
only when filled, with open questions and unheld risks counted top right.

## Phase 1: Fix the vocabulary before you write

If prior thinking lives in a claude.ai artifact, Figma file or Paper canvas, ask
for it as an image or paste before writing a note; none can be fetched, and
maps built without them miss whole columns of work.

Pick the kind vocabulary from [`references/presets.md`](references/presets.md)
(idea validation, user flow, multi-epic planning, wayfinding, or your own) and
write `flow.json` with `title`, `kicker`, `lede`, `kinds`, `lanes`, plus:

- `categories`: who answers questions and holds risks, e.g.
  `{"code": "Code", "product": "Design & product"}`. Departments, not subjects.
- `issueUrl`, so a bare `#123` links to the tracker.
- `doneStatuses`, for the dim-what-is-built switch.
- `index`, for any companion prose that is not a note.

Choosing kinds per note produces twenty vocabularies. Leave `spine` empty until
Phase 3.

## Phase 2: Capture as each topic closes

Write the note when the topic closes, not at the end of the session; memory
keeps conclusions and loses the reasoning, numbers and discarded options.

- One topic, one file, `NN-topic-slug.md`. The number is the reading order and
  the panel's prev/next order. A note wanting two standfirsts is two notes.
- Lead with the standfirst (`summary`): the answer, not the subject. A reader of
  standfirsts alone should get every conclusion.
- Body order: the claim; the evidence (the number, the file, the source); what
  follows; what to go deeper on. Use `facts` for two or three numbers a human
  would say out loud, and `## ` headings generously (they become the panel's
  navigation).
- Every question and risk gets categories for who answers it (default `code`,
  `product`; both when both must agree). Handles `Q-n` / `R-n` are assigned
  automatically.
- Catch "this only works if legal signs off" as a `questions:` or `risks:` line
  on the note you are writing.
- Before giving a risk a severity, read the failure path (the guard, the catch,
  the fallback, the copy the user sees). "Calls that route" is not "breaks when
  the route is down"; severity from the first is usually a grade too high.
  Write the consequence ("the quarter ends week 13, not 8"), not the hazard.
  Marking one `mitigated` is a claim you must be able to defend.
- Keep answered questions, marked `answered`, so they are not re-asked.

When the map is read off an artefact (a codebase, a product) rather than a
conversation, also open: the dependency manifest (installed-and-unused, and
conspicuously absent), platform config (permissions with no code behind them),
build and release config, the issue tracker, and the project's own status doc.
Reading only `src/` misses roughly a third of the remaining work.

Done when every settled topic has a note, everything unsettled is a question or
risk on the nearest note, and nothing lives only in the transcript. The topics
settled early are the ones that get skipped.

## Phase 3: Wire the graph

- An edge means this note could not have been written without that one. Not
  "related to", and not a preference ("ops would rather X first" goes in the
  body).
- A genuine return path (upgrade from free tier, retry) is `loops_to: [id]`.
- Set `depends_on`, then mirror every edge into the other note's `unlocks`; the
  checker keeps them in step.
- Scheduled work (a plan, a quarter, epics): give notes `start` and `length` and
  `flow.json` a `timeline` block. Shade absences with `bands`.
- Tracker-run work: list the epics that landed on each note, `epics: [68, 91]`
  (the issues `coduo-epic` wrote), and run `sync_epics.py`, the only step that
  touches the network. Unfiled scheduled work then draws hatched on the Gantt
  and dashed red on the map; a closed epic draws green with a tick. These are
  derived; never add a `gap`, `todo` or `shipped` kind for them.
- Unattended-agent work: set `executor` (`unattended` | `human` | `mixed`) and
  ask of each human-gated note whether it has an unattended half (a seam, a
  mock, a stubbed backend) that could be built first.
- Then set `spine`: the critical path, happy path, or load-bearing chain.

Done when every edge is a dependency you could defend and the spine reads as a
sentence when its labels are said in order.

## Phase 4: Check, build, review

Scripts are stdlib-only Python 3.9+, take the flow directory, and live in this
skill, so resolve `<skill-dir>` to this skill's absolute path; never hardcode
one machine's copy into a repo.

```bash
python3 <skill-dir>/scripts/sync_epics.py docs/flow/<name> \
  && python3 <skill-dir>/scripts/check_flow.py docs/flow/<name> \
  && python3 <skill-dir>/scripts/build_flow.py docs/flow/<name>
```

Drop the first line when no note carries `epics:`. When editing the skill it is
`~/.agents/skills/coduo-flow`. Installed as a plugin, the cache keeps old
versions, so take the highest:

```bash
SKILL_DIR=$(ls -d ~/.claude/plugins/cache/*/coduo/*/skills/coduo-flow \
  | awk -F/ '{print $(NF-2), $0}' | sort -V | tail -1 | cut -d' ' -f2-)
```

Write the resolved command into the map's README.

1. **Check.** `check_flow.py` errors on dangling ids, one-way edges, cycles,
   kinds outside the vocabulary, labels too long for a card, and `risks:` or
   `questions:` written as a scalar. It warns on islands, long standfirsts, too
   few lanes, a risk with no severity, an open question not phrased as one, and
   near-duplicate questions across notes. Clear errors; fix real warnings (an
   island is usually a true finding never connected to why it mattered).
2. **Build.** `build_flow.py` writes `flow.html`.
3. **Companion views.** A readiness report or decision log beside the notes is a
   view: regenerate it, never edit it, stamp the date, address everything by
   handle (`Q-7`, `R-12`), and move any conclusion in it onto its note as an
   `answered` line. For the common case use
   `python3 <skill-dir>/scripts/readiness.py <flow-dir> > <flow-dir>/READINESS.md`
   and add it to `index`.
4. **Review with a human** in a Claude artifact. Human-present only: an AFK
   lane, hook or sub-agent commits the map and lists the open `Q-n` handles in
   its report, and the next attended session publishes. The owner types answers
   on the Open questions tab and presses **Respond**, which sends them all as one
   comment on the page header; anything else is a comment on its card or row. The
   publish and answer loop, with the Respond body format and how to parse it, is
   `coduo-product-prototype`'s
   [`references/owner-review.md`](../coduo-product-prototype/references/owner-review.md)
   (map page: `icon: "map"`, `capabilities: {comments: {}}`, URL kept
   under `## Review` in `docs/flow/<name>/README.md` and passed as `url` on every republish).
5. **Map comments back to notes.** An anchor `node-<id>`, `note-<id>`,
   `open-<id>` (or `data-note="<id>"` on path cards) gives the frontmatter `id`,
   not the filename; `check_flow.py` builds this id→file map. A `Q-7` / `R-12`
   handle (anchor `q-7` or comment text) maps to the note whose list owns it. A
   Respond comment (anchor `flow-head`, body starting `# Re: flow`) carries many
   handles: turn every `text` answer into an `answered` line; a `none` stays open.
   Apply each to the note, rebuild, republish to the same URL, reply and
   resolve. A comment about the map itself (missing note, wrong edge) is a note
   edit. A rendering fault (a chip white on white, a clipped label) is fixed in
   the shell template or the generator, never in `flow.html`.
6. **No browser?** Verify structurally (every note id in the HTML, lane headers,
   card labels, tab bar and panel ids, one note's body text) and say plainly
   that you have not looked at it. Structural checks miss style bugs, which
   look like design decisions and survive many passes.

Done when the map opens, every card leads somewhere worth reading, someone not
in the session could act on it, and every review comment is applied to the
notes, rebuilt and republished.

## Adding to an existing flow

Read `flow.json` and skim the standfirsts first; a note in a fresh vocabulary is
worse than none. Then Phases 2 to 4, mirroring new edges.

New work is not always a new note. Test: could it stand as its own standfirst?

- Extends an existing card (a field on a screen, a state on a flow, a bug fix):
  append the epic to that card's `epics`, even if it shipped, and mark any
  question it resolves `answered`.
- A new feature, screen or system: a new note with its own `start`, `length`,
  `executor` and `epics`.
