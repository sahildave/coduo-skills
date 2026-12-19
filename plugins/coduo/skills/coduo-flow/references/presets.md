# Scenario presets

What changes per scenario is the kind vocabulary, what an edge means, and what
the spine traces. Pick by the question being asked, not the artefact wanted
(two people can both want "a roadmap" and need different maps). Copy the closest
block into `flow.json` and adjust.

## A kind is a noun, never a lifecycle state

| Field | Answers | Example values |
|---|---|---|
| `kind` | What is this note about? A noun. | screen, decision, epic, concept |
| `status` | How settled is the thinking? | open, proposed, validated, decided |
| `epics` | Which tracker epics have landed on this card? | `[68, 91]`, the map reads their state |
| `executor` | Who has to be present? | unattended, human, mixed |

The test: can the same note keep this value for its whole life? A Settings
screen is a `screen` before, during and after it ships. "Not built" and
"Shipped" are the same note at two moments, so they are lifecycle and belong on
the other axes, which the card already renders (tick, dim, hatched bar). A `gap`
card whose epic closed is drawn red and dimmed as built at once; `check_flow.py`
warns, and the fix is to move lifecycle out of the kind, not to add a "Shipped"
kind beside it. On a map about what is not built yet, get the red from the data:
an empty `epics` list is what hatches the bar and outlines the card.

## Lanes are depth slots

Cards are laid out by dependency depth, so a lane name must describe what being
that far down the chain means; you cannot place a card in a lane by choice.
Count layers before naming: evidence → implication → constraint → open question
→ decision → action is six, and four names leave two lanes blank (the checker
warns). When name and depth disagree, rename the lane or add the intermediate
note.

## Soft constraints are not edges

"Ops would prefer S3 before the billing split" is a preference. Drawn as an
edge it looks date-moving and costs parallelism that was never blocked. Put it
in the body, or in `facts` if it should be visible.

## Idea validation / strategy

Edge: this conclusion rests on that evidence. Spine: the argument's critical
path.

```json
"kinds": {
  "finding":   {"tone": "plain",  "label": "Finding"},
  "decision":  {"tone": "warn",   "label": "Decision"},
  "blocker":   {"tone": "danger", "label": "Blocked"},
  "action":    {"tone": "ok",     "label": "Action"},
  "reference": {"tone": "none",   "label": "Reference"}
},
"lanes": ["EVIDENCE", "WHAT IT MEANS", "CONSTRAINTS",
          "OPEN QUESTIONS", "DECISIONS", "EXECUTE"]
```

Keep `finding` and `decision` apart, so a reader can tell evidence from
judgement.

## User-flow mapping

Edge: this screen leads to that one. Spine: the happy path. Lane names double as
journey stages only when the graph really is that linear.

```json
"kinds": {
  "screen":   {"tone": "plain",  "label": "Screen"},
  "sheet":    {"tone": "sheet",  "label": "Sheet"},
  "state":    {"tone": "muted",  "label": "State"},
  "decision": {"tone": "warn",   "label": "Decision"},
  "recovery": {"tone": "danger", "label": "Recovery"},
  "terminal": {"tone": "ok",     "label": "Terminal"}
},
"lanes": ["ONBOARDING", "THE APP", "THE TASK", "THE RESULT"],
"spineLabel": "Happy path"
```

Every `decision` node needs its branches drawn. Use `loops_to: [id]` for return
paths (upgrade from a free tier, retry after failure). A `recovery` with no way
out stays a childless leaf, which is how the map shows a dead end.

## Multi-epic planning

Edge: that has to land before this can start. Spine: the critical path, the one
that tells you which slip moves the date. Name lanes for when work can start.

```json
"kinds": {
  "epic":      {"tone": "plain",  "label": "Epic"},
  "milestone": {"tone": "warn",   "label": "Milestone"},
  "risk":      {"tone": "danger", "label": "Risk"},
  "gate":      {"tone": "ok",     "label": "Gate"},
  "reference": {"tone": "none",   "label": "Reference"}
},
"nodeWord": "epics",
"categories": {"code": "Code", "product": "Design & product"},
"doneStatuses": ["validated"],
"issueUrl": "https://github.com/you/repo/issues/",
"lanes": ["START NOW", "AFTER THE FOUNDATIONS", "MID-QUARTER",
          "LATE", "CLOSE"],
"spineLabel": "Critical path"
```

No "Shipped" kind: shipping is `status: validated` plus a closed epic in
`epics`. Use `facts` for size, target, ticket count, and `executor` for who can
do it. For a solo developer running agents, executor is the better sort key:
dependency says what is possible, executor says what can start tonight.

Add a `timeline` and give each epic `start` and `length`:

```json
"timeline": {
  "units": 13, "unitLabel": "week", "rowLabel": "Workstream",
  "title": "When each piece runs",
  "bands": [{"from": 5, "to": 9, "label": "February - billing owner away"}]
}
```

Shade the stretch where people are away; plans usually break on a calendar
collision, not an estimate.

## Wayfinder / orientation

Edge: understand that before this makes sense, so the graph is a reading order.
Spine: the shortest honest path from nothing to productive.

```json
"kinds": {
  "concept":  {"tone": "plain",  "label": "Concept"},
  "gotcha":   {"tone": "danger", "label": "Gotcha"},
  "decision": {"tone": "warn",   "label": "Decision of record"},
  "howto":    {"tone": "ok",     "label": "How to"},
  "glossary": {"tone": "none",   "label": "Glossary"}
},
"lanes": ["START HERE", "THE MODEL", "THE MOVING PARTS", "DOING THE WORK"],
"spineLabel": "Read this first"
```

A `gotcha` earns a card when it cost someone real time.

## Rolling your own

- Four to six kinds. Apply the noun test to each: `todo`, `gap`, `missing`,
  `done`, `shipped`, `wip` are statuses.
- No two kinds share a `tone`; the legend is a colour key.
- Reserve `danger` for what a reader must see from across the room, and leave it
  out entirely when notes carry `epics:` (the map spends red on derived
  no-epic state). On such a map, move the user-flow preset's `recovery` to
  `sheet` or `state`.
