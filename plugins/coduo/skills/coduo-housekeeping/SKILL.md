---
name: coduo-housekeeping
description: |
  Make a tracker tell the truth: close shipped-but-open tickets against code
  evidence, file untracked work, prioritise and route the rest to an agent or a
  human. Use for "clean up the issues", "triage the backlog", "what's next for
  this repo", "why is the backlog so big", before a release or an agent
  run. Runs before `coduo-epic`. One merged PR's issues and branches: `coduo-land-pr`.
disable-model-invocation: false
---

# Coduo housekeeping

Code on the integration branch is the only current record. Status tables,
manifests, run reports and prior audits all drift, usually toward claiming
done.

Six phases plus a binding step, in order; each feeds the next. Every phase
that changes the tracker stops for the human's approval. Present findings
grouped with their evidence, then act on what they approve.

## Phase 0 — Bind

This skill has no tracker, vocabulary or commands of its own. Bind five things
from the project and use them in every later phase:

- **Tracker.** The project's adapter doc (the issue-tracker file in the repo's
  agent docs) names it and its commands. With none, infer it (a hosted-git CLI,
  a tracker CLI or MCP server, ticket files in the tree) and confirm with the
  human before writing.
- **Vocabulary.** The label and state strings in use: the triage vocabulary doc
  if one exists, else the live label list. A gap between the two is a Phase 6
  finding, not something to fix now.
- **Release grouping.** Milestone, cycle, fix version, project, or none. With
  none, Phase 4 assigns priority only.
- **Integration branch.** Where shipped code merges. Often not the default
  branch: check where recent merge commits land.
- **Gates.** The project's own verification commands, from package scripts, a
  task runner, CI config or the agent-runner config. Never assume a command name.

State the five in one short block. **Done when** all five are named and any you
inferred have been confirmed by the human.

## Evidence rules (every phase)

- **Verify against the integration branch.** A `passed` status, progress table,
  manifest entry, run report or prior audit is a lead to check. It is as often
  stale in the "more got done since" direction as the reverse.
- **Read the acceptance criteria.** A file existing proves code was written, not
  that the ticket is done. Criteria that demand live sandbox proof, a published
  dashboard, legal sign-off or a manual pass keep the ticket open however
  complete the code looks. A ticket that cites a design board closes only on a
  screenshot of the built screen beside that board, because a grep proves a
  token is referenced, not seen.
- **Match ticket ids exactly.** A substring search for `#295` hits #2951 and
  passing mentions. Search for the implementing file, function, migration or
  test name, and read the merge commit.
- **Title-only tickets** are often the reporter dogfooding the product. Ask who
  filed them and why before proposing any for closing.
- **Every close carries its evidence** in the closing comment: a `file:line`, a
  commit id, or the criterion now met.

## Phase 1 — Survey

Count open tickets, split by release grouping, by priority, and by whether they
carry any classification. List release groupings with open and closed counts.
Report in a few lines, leading with how many tickets have no release grouping
and how many have nothing on them.

## Phase 2 — Reconcile

Close every open ticket that is already resolved.

Work in **waves**: a cluster filed together (one epic's children, one audit's
findings, one rollout's fix list). Clusters ship together, so one stale ticket
means checking its siblings. Expect a second wave once the loudest is cleared.

Put each candidate in one category:

- **Shipped**: on the integration branch, acceptance criteria met.
- **Superseded**: the intent changed (what it asked to remove now holds a
  shipped feature; the decision went the other way).
- **Decided and recorded**: a decision ticket whose decision is written down
  somewhere durable. Cite where.
- **Cannot reproduce**: name the failed attempts, especially any committed as
  passing tests, and mark it so a recurrence reopens it instead of filing a
  duplicate.
- **Not planned**: test tickets, placeholders, duplicates.

Present candidates grouped by category, one-line reason each, every ticket a
link with its full URL. Also list the tickets you checked and left open, with
why.

On approval, write the closes as one script (reviewable, re-runnable, one shared
comment per category). Check first whether the tracker errors on closing an
already-closed ticket.

**Done when** every open ticket is closed with evidence or explicitly kept with
a reason.

## Phase 3 — Surface

File the work that exists but has no ticket. Look in handoff and audit docs
(a doc opening with START HERE is the strongest signal), `TODO`/`FIXME`
comments, commits describing a known-broken thing, and tests committed as
recorded negative results.

Hunt **stubs** on purpose: code that claims behaviour it lacks (a function that
only logs, a handler that returns early, a dialog with nothing behind it, a
`return null` under a ticket reference). Other tickets assume they work.

What earns a ticket: every stub, and real product work (user-facing behaviour,
a real bug, a launch blocker). Group small findings in one area into one
ticket. Hardening, refactors and nice-to-haves are not filed; list them in the
report as dropped, one line each, so the user can overrule.

Put the evidence already gathered, including ruled-out hypotheses, in the
ticket body. Link the source doc and the new ticket both ways.

**Done when** every stub and real product gap has a ticket its source doc
points at, and everything else is on the dropped list.

## Phase 4 — Triage

Give release grouping and priority to everything lacking one. Propose the whole
set as one table first: ticket, current state, proposed grouping, proposed
priority, short why.

Anchor priority to the release gate on the project's scale, and name the gate
when you present the table. For a launch gate: top blocks the release, middle is
correctness that can follow, low is polish.

Propose **close: over-engineering** in the same table for open hardening,
refactors, enhancements with no user-facing effect, and rare edge cases a normal
user won't hit. Before launch only launch blockers and real bugs count.

Where the body does not support a call, propose the project's triage-needed
state rather than a guessed priority.

## Phase 5 — Route

Split what remains by its inputs, not its difficulty:

- **Agent-ready**: fully specified, every input in the repo.
- **Human-gated**: needs something outside the repo (console or DNS access,
  live third-party sandbox credentials, a published dashboard, legal sign-off,
  a physical device, an unmade decision).
- **Needs triage**: the body cannot carry either call yet.

Remove any mark that now contradicts. A stale agent-ready mark on gated work is
the costly one: an unattended run burns a lane on it. When you flip a call a
human made, name the tickets to them.

**Done when** every open ticket carries exactly one routing state.

### The routed board

Four tables, in this order, every ticket a link with its full URL:

1. **Agent-ready**: ticket, priority, task. Sorted by priority, then number. With
   release groupings, the next release's rows go in the table and later-release
   rows on one line beneath it.
2. **Human-gated**: ticket, priority, task, **what blocks it**. A row whose
   blocker you cannot name is unexamined, not gated.
3. **Needs triage**: ticket, task, **the one question that unblocks it**,
   answerable in a sentence.
4. **Reporter-owned**: the title-only tickets, as a plain list under a one-line
   note saying whose they are.

Every open ticket appears in exactly one table. State the total and confirm it
equals the Phase 1 open count.

## Phase 6 — Harden

- **Vocabulary**: every state the project's docs describe exists in the tracker.
  Create the missing ones.
- **Contradictions**: no ticket carries two marks that cannot both be true.
- **Stale guides**: fix or delete any doc that steered you wrong this pass.

## Repo drift

Run when the human asks to clean up docs, or when Phase 6 finds docs that lie.
Look for directories a migration half-removed, docs with no inbound references,
several handoff or audit docs on one event (the newest supersedes the rest),
numbered series (ADRs, migrations) with one number used twice, and links to
moved or deleted files. Branches, worktrees and build output are
`coduo-land-pr`'s sweep, not this one.

- **Cruft may be load-bearing.** Before deleting a directory, check what reads
  it (a runner, hook, script, an ignore-file comment explaining why it is
  tracked). If you remove it, carry that warning forward.
- **Fix references in the same pass.** Sweep every doc for links the deletion
  broke; expect older breaks too.

Finish on the Phase 0 gates.

## Report

Lead with the open count before and after. Then the findings that change what
the human does next: the top-priority ticket that turned out unreproducible, the
one you nearly closed and did not, the mark that would have burned a lane. Then
the routed board.

Under the board, name the first move: the smallest set of agent-ready tickets
that could run together, and any file overlap between them that needs a
dependency edge or a shared lane. That is the handover to `coduo-epic`.

State what you could not verify.
