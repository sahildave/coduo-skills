# The note and the flow config

Two files define everything the build reads. Nothing about the graph is written
twice: `check_flow.py` fails on any drift.

## A note

One markdown file. Frontmatter carries the graph; the body carries the thinking
and needs at least one `# ` heading (the checker warns otherwise).

```yaml
---
id: kebab-case-id        # required. Letters, digits, - and _ only. Referenced by depends_on/unlocks; don't rename casually.
title: The full title    # required. Panel header and search results.
node: Short label        # required. <= 24 chars, the card's label. Longer is an error (path notes are exempt).
caption: shorter still   # optional, the card's second line. Aim for <= 32 chars.
kind: finding            # required. From flow.json `kinds`; drives the card colour.
status: proposed         # required. open | proposed | validated | decided
confidence: high         # optional. high | medium | low
executor: unattended     # optional. unattended | human | mixed; colours the Gantt bar.
epics: [68, 91]          # optional: the tracker epics that have landed on this card
milestone: 0.4.0         # optional: one id from flow.json `milestones`
summary: One sentence.   # required. The standfirst, see below.
facts:                   # optional chips, "Label: value"
  - "Free: 1 project, unlimited issues"
depends_on: [other-id]   # inbound edges
unlocks: [another-id]    # outbound edges, the exact inverse of depends_on
loops_to: [earlier-id]   # optional return path: drawn dashed, never layered, no inverse
risks:                   # optional, one line each
  - "high, code: The billing owner's February leave lands mid-split."
questions:               # optional, one line each
  - "code, product: Can the S3 move run during the Postgres upgrade?"
start: 3                 # optional: first unit on the timeline
length: 4                # optional: units it runs; defaults to 1
updated: 2026-08-22      # required
---
```

Path and swimlane fields (`step`, `area`, `phase`, `domains`, `column`) are
below.

### `summary` is the standfirst

The panel opens with the title, then the standfirst as the largest body text.
For most readers it is the only prose they read. Write the answer, not the
topic: "Linear's free plan hard-stops issue creation at 251, and the four exit
paths that follow" beats "an analysis of Linear's free tier". Aim under ~200
characters (the checker warns past 300) and end with a full stop (it warns
otherwise).

### `facts` are shut by default

They sit behind an "At a glance" disclosure with a count. Write facts a human
would say out loud (a threshold, a count, a decision); route, symbol and file
names belong in the body. Labels are read cold, so `How it decides:` beats
`Guard:`.

### `depends_on` and `unlocks` are exact inverses

If A lists B in `depends_on`, B lists A in `unlocks`; `check_flow.py` enforces
it. An edge means this note could not have been written without that one, not
"related to". `loops_to` is a return path: dashed, excluded from layering, so it
neither creates a false cycle nor needs an inverse.

A markdown `[label](#other-id)` whose target names a note opens that note in the
panel.

### `risks` and `questions`

Both are lists of one line, split on the first colon like `facts`: prefix, then
the sentence. They collect into their own tabs, each row linking back to its
note.

`risks`: the prefix is severity (`high` | `medium` | `low`), optionally
`mitigated`, and any number of categories, in any order.

```yaml
risks:
  - "high, devops: The February leave lands mid-split; the quarter ends week 13, not 8."
  - "medium, mitigated, code: Contends with the upgrade for DBA time — sequenced first."
```

No severity reads as medium and the checker warns. Anything without `mitigated`
counts as unheld, and that count is what the quick view shows. The risks tab has
an All / High / Medium / Low filter that ANDs with the category chips.

`questions`: the prefix is a comma-separated list of categories, optionally
including `answered`.

```yaml
questions:
  - "code, devops: Can the S3 move run during the Postgres upgrade?"
  - "answered, product: Does the auditor accept quarterly sampling? Yes, in July."
```

Answered questions are kept; they move to a settled group. The checker warns on
an open question not phrased as a question and on two notes asking near-identical
questions. The old timing prefix (`week 1:`) still parses and renders as a plain
chip; prefer categories.

Categories name who answers, not what the work touches (a subject "code"
category matched 46% of one real register). Default vocabulary is `code` and
`product`; `flow.json` `categories` replaces it wholesale. Tag both when both
must agree; the chip filter ORs. Risks share the vocabulary.

The prefix is only read as a prefix when it is all known tokens (risk) or short
and question-mark-free (question), so a sentence that happens to contain a colon
survives.

Every question and risk gets a handle, `Q-7` / `R-12`, numbered in note order,
rendered before the line, usable as an anchor (`#q-11`) and indexed by search.
Renumbering notes shifts handles.

### `epics`: the join to the tracker

`epics: [68, 91]` is canonical. `epic: 68` (scalar) still parses as a
one-element list; both keys at once fails the build. Several notes may name the
same epic.

`sync_epics.py` fetches each epic and its sub-issues once and writes
`epics.json` (with its generation datetime and `repo`); `build_flow.py` reads
that file and never touches the network.

| The card's epics | The Gantt bar | The card |
|---|---|---|
| none, and on the timeline | hatched, in its executor's hue | dashed red outline over its kind's fill |
| some, none shipped yet | the ordinary executor fill | unchanged (work in progress) |
| at least one shipped | solid green | green tick, counts as built |

- A shipped epic outranks the note's `status` and never un-builds; a newer open
  epic on a built card shows in the panel and leaves the bar green.
- Closed as `not_planned` (`stateReason`) is not shipped; the panel says "closed,
  not planned".
- The dashed red outline needs all three: on the timeline (`start`), empty
  `epics`, not done. It only switches on when at least one card in the flow
  carries an epic.
- Because red is spent on this, a flow that uses `epics:` has no `danger`-toned
  kind.
- The eyebrow renders the `epics.json` datetime (`Last updated: 3 days ago •
  11:23 AM 21 Aug`), the relative half computed in the browser at read time.

`check_flow.py` fails a non-number entry and a note with both `epic:` and
`epics:`; warns on an epic missing from `epics.json` (run the sync), once on
every timeline note with no epic, and on an epic in `epics.json` no note claims.

### `executor`: who has to be present

`unattended` (an agent can run it end to end), `human` (credentials, hardware,
an account, a decision), `mixed` (it splits). It colours the Gantt bar only:
`unattended` warm, `human` cold, `mixed` half of each. When any note carries one,
the bar legend switches to the executor key. Before marking a note `human`, look
for an unattended half (a seam, a mock, a stubbed backend) that could be built
first.

### `milestone`

One id from `flow.json` `milestones`, an ordered `{id: label}` object.
Milestones are cumulative: choosing one shows it and every earlier one. One
Milestone filter under the tab bar is shared by every tab: map tabs dim cards
outside the range, questions and risks tabs hide rows (they inherit their
note's milestone) and recount. The same row holds an open-tickets pill (distinct
`data-open` ids in what the current tab shows under every filter); without
`milestones` the pill sits alone, and only if some note has epics.
`check_flow.py` errors on a milestone outside the vocabulary and warns on a note
with none.

### `kind` and `status` are different axes

`kind` is what a note is, a noun it keeps for its whole life (`screen`,
`decision`). `status` is how settled the thinking is. Lifecycle words (`gap`,
`todo`, `done`, `shipped`) are not kinds; lifecycle is shown by `status`,
`epics`, the tick and the dim switch. `check_flow.py` warns on a kind built from
a lifecycle word, on two used kinds sharing a tone, and on a `danger`-toned kind
whose note is done (status in `doneStatuses` or a closed epic), since it is then
drawn red and dimmed as built at once. See the top of [`presets.md`](presets.md).

Card dots are derived: red for an unheld risk, amber for an unanswered question,
green when the status is settled. No dot for "not settled"; the kind colour says
that.

### The note panel

Three tabs, Details / Open questions / Risks, styled like the page's own tab
bar. Details opens with the collapsed facts row, then a table of contents from
the note's `## ` headings, then the prose. The tab bar appears only when the
note has questions or risks.

## `flow.json`

Sits beside the notes. Every field is optional.

```json
{
  "title": "Where Atlas sits between GitHub Issues and Linear",
  "kicker": "Atlas · go-to-market · August 2026",
  "lede": "One paragraph orienting someone who has never seen this before.",
  "out": "flow.html",
  "nodeWord": "topics",
  "roadmapTab": "Roadmap",
  "lanes": ["EVIDENCE", "SEGMENT & MOAT", "IMPLICATIONS", "EXECUTE"],
  "spine": ["linear-free-tier-wall", "paywall-blocker", "pricing", "execution"],
  "spineLabel": "Critical path",
  "kinds": { "finding": { "tone": "plain", "label": "Finding" } },
  "tally": [{ "value": "2", "label": "open blockers" }],
  "index": "README.md",
  "webfonts": false,
  "doneStatuses": ["validated"],
  "issueUrl": "https://github.com/you/repo/issues/",
  "categories": { "code": "Code", "product": "Design & product" },
  "milestones": { "0.3.0": "0.3.0 release candidate", "later": "Later" },
  "questions": { "tab": "Open questions", "title": "Open questions",
                 "lede": "Answer these in week 1." },
  "risks": { "tab": "Risks", "title": "Risk",
             "lede": "Where the plan actually breaks." },
  "timeline": {
    "tab": "Schedule",
    "units": 13,
    "unitLabel": "week",
    "rowLabel": "Workstream",
    "title": "When each piece runs",
    "lede": "One line orienting the chart.",
    "bands": [{ "from": 5, "to": 9, "label": "February - owner away" }]
  },
  "footer": "One line on provenance."
}
```

- `lanes` label the columns left to right. Layout is by dependency depth: lane 1
  is every note with no `depends_on`, lane 2 depends only on lane 1, and so on.
  Too few lanes for the graph's depth is a warning.
- `spine`: ids read as a path; consecutive pairs must be real edges (a typo is
  an error).
- `kinds` maps a kind to a `tone` and `label`. Tones are closed: `plain` (blue),
  `warn` (amber, diamond), `danger` (red), `ok` (green), `muted` (grey), `sheet`
  (grey fill), `none` (embedded and searchable, never drawn: sources, glossary).
  Any other tone fails the check.
- `doneStatuses` (default `["validated"]`) drives the Dim what is built switch.
- `issueUrl` links every bare `#123` in facts, questions and risks. Unset, they
  stay plain. Note bodies use ordinary markdown links; non-http(s)/mailto links
  render as plain text.
- `categories` replaces the question and risk category vocabulary.
- `index` names a file to skip as a note (default `README.md`).
- `webfonts` loads Archivo, Source Serif 4 and IBM Plex Mono from Google Fonts.
  Off by default so the page works offline; on for something you publish.
- `timeline` turns on the Gantt. Only notes with `start` appear. `bands` shade a
  stretch (holiday, freeze, absence), each with its own fill. Rows and bars open
  their notes. A bar past the end of the timeline is an error. A done note with
  no `start` draws as a green bar in a collapsed "Shipped" group in a leading
  "Done" column. With `milestones`, other rows group per milestone, each showing
  its `area` (or roadmap lane) as a small label.
- `questions` and `risks` rename their tab, heading and lede; each tab appears
  only when a note carries that field.

## Tabs and output

Tab order: User path, Swimlanes, Roadmap, Schedule, Open questions, Risks. A
tab exists only when it has content; one panel shows no tab bar. Search sits
above the tabs and reaches every note, question and risk. `#<note-id>` deep-links
a note; `#tab-risks` a panel. The quick view, top right, shows open questions
and unheld risks when there are any.

`flow.html` is self-contained: no server, no network, every note embedded as
pre-rendered HTML. Regenerate rather than edit.

## User path fields

With a `path` block in `flow.json` (`steps` and `areas`, each a list of
`{id, name}`), a note with `step` and `area` is a topic card on the first tab.
`phase: decide` puts it on the line and `phase: later` parks it (default
`now`). A step may set `loops_to: [step-id]`, and `path.tab` renames the tab.
Path notes skip the 24-character `node` limit. Path cards carry
`data-note="<id>"` rather than `node-<id>`. Its `epics` supply the ticket
counts. `domains: [code]` tags a topic for the category filter when it has no
question or risk to carry it.

## Swimlanes fields

```json
"swimlanes": {
  "tab": "Swimlanes",
  "columns": [{"id": "built", "name": "Built"}, {"id": "must", "name": "Must land"},
              {"id": "secondary", "name": "Out of the bar"}, {"id": "after", "name": "After"}],
  "line": "secondary",
  "rows": [{"id": "app", "name": "App", "note": "One line on where the row stands."}]
}
```

- `columns` (required) in order. `line` (optional) is the column whose left
  edge carries the dashed line; columns before it count as inside the line in
  the built / left / later tally.
- `rows` default to `path.areas` when a `path` block exists. `note` is the grey
  line under the row name.
- A note sits in the row named by its `area` and the column named by `column`.
  No `column`, not on this tab; the tab appears only when a note carries one.
- Card state as on the User path tab: `phase: later` is later, `phase: decide`
  undecided, a done status or closed epic built, else left. A left card with no
  `epics` reads "no ticket".
- Filters: Status, Domain (when notes carry `domains`), Dim what is built. They
  dim rather than hide. With a `path` block the steps run along the top with
  left and open counts; clicking one dims cards in other steps.
- `check_flow.py` fails a `column` or `area` not declared in the block, a
  `column` with no `area`, a `column` with no `swimlanes` block, duplicate or
  unnamed ids, and a `line` that is not a column.
