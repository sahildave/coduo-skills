---
name: coduo-tasks
description: |
  Author the `tasks/` directory the AFK wave runner executes unattended
  overnight: no tracker, no pull requests. Wraps `/to-tickets` for a small
  executor. Use for a one-shot overnight build, a project that runs from
  `tasks/` instead of issues, or when `coduo-wayfinder` picks the one-shot
  branch. GitHub-issue runs use `coduo-epic` and `coduo-tickets`.
disable-model-invocation: true
---

# Coduo tasks

The one-shot path: this publishes nothing. `afk wave run` works the directory
overnight and merges each wave onto the base itself.

```
tasks/GOAL.md         the intent every wave is reviewed against
tasks/tasks-todo/     one file per task
tasks/tasks-done/     the runner moves files here; you never write here
```

The loader accepts or refuses the whole directory. Authoring ends when
`afk wave validate tasks/` exits 0.

## Phase 0 — Refuse early

Stop and say which is missing; each one otherwise fails at 3am with an error
that names none of them.

- The **scaffold is committed and green** on the base branch. A lane cannot
  create the project or add a dependency: the runner reverts manifest edits.
- The **check commands pass now**. Run them; a red baseline makes every lane
  failure unattributable.
- **`afk wave validate` exists.**
- **`tasks/tasks-todo/` is empty**, or half a previous night joins this graph.
- **`.afk/` is in the base branch's `.gitignore`.** The runner refuses to start
  without it, and waves replay from their recorded base sha, so a fix committed
  after launch means wiping the untouched wave state and relaunching.

**Done when** all five hold and you have the check output.

## Phase 1 — GOAL.md

Product intent, settled architecture decisions, standing prohibitions: the
shape of the whole, which the plan reviewer checks each wave against. Its first
`# ` heading is the wave title (the loader refuses a GOAL.md without one).
Write constraints as facts ("routing lives in X", "the manifest is generated"),
not advice; a small model reads them as ground truth.

**Done when** someone who saw no other file could tell whether a given task
belongs to this project.

## Phase 2 — Slice

Run `/to-tickets` for slicing, the expand–contract sequence and the approval
loop, with five changes for a small unattended executor:

1. **Smaller.** One vertical slice with room left in a fresh context. More than
   one screen is two tasks.
2. **Name every file.** `Sources/Data/RepoStore.swift` with three named methods,
   not "add the repository layer", or a small model invents an architecture.
3. **Ordered steps.**
4. **Criteria are commands.** Each exits 0, or is a test that fails on HEAD
   before the change and passes after. One condition per criterion. An exported
   symbol needs a non-test caller. The shared rules for lane-checkable criteria,
   screens and controls (assert a presence, a check that cannot fail, snapshot
   pictures, board inventories and written claims, control state changes) are in
   [`../coduo-tickets/references/criteria.md`](../coduo-tickets/references/criteria.md),
   sections "Yours to check" and "Screens and controls"; apply them here. Wave
   mode adds:
   - **Screen tests**: the product `AGENTS.md` section "Screen criteria are
     pictures" has the snapshot commands (`swift-snapshot-testing`, installed
     on base by `setup-coduo-toolchain`). An element inventory run as a
     `checks:` line or by a sub-agent runs on Opus (`setup-coduo-toolchain` has
     the measurement).
   - **Pair every board before the first screen task.** Write the whole
     `pairs.d/` manifest first, default each pair to full-frame, and schedule no
     screen task whose board has no pair. A `--list` with no `pending` line is
     not a coverage check: an unpaired board never appears there.
   - **Gate design from the first screen task**, with a falsifiable claim about
     the control that task builds, not from a late audit task.
   - **Gate on what the task can fix.** Scope the sweep to a pair the task
     owns (`vision-pass-all.sh <PairName>`). A `checks:` line that can fail on
     a file outside the task's `owns:` fails every retry and strands the wave's
     fast-forward. A report-only task gated on the findings it reports is the
     same trap. Repo-wide instruments run outside the task graph until the
     runner reads a `closeoutChecks` key (afk-claude#101).
   - **Screen content comes from the fixture** the product `AGENTS.md` names.
     Open the board and the fixture first: board content the fixture lacks is a
     fixture step, ahead of the screen step or in a task the screen task is
     `blocked_by`. `Read first` names the fixture, and one criterion is
     `grep -n <Fixture> <the preview's file>` printing the line. A preview built
     from a literal, a live store or a clock gets rewritten. No fixture named:
     one task adds it and every screen task is `blocked_by` it.
   - **Lock the recording environment** (appearance, locale, timezone, clock,
     display scale) in its own task, and make every screen task `blocked_by`
     it, or a task records the bug as its baseline.
5. **The graph is the concurrency control.** Two tasks touching one file get an
   edge.

**Done when** the user approves the breakdown and you have read the widest
dependency level; past about eight unblocked tasks, look at the graph's shape
again.

## Phase 3 — Owns

Every task lists the exact files it may create or edit: real paths or
directory prefixes. No globs (`*`, `?`, `[`), no absolute paths, nothing that
normalises to the repo root; the loader refuses each. It also refuses two tasks
sharing a path with no dependency path between them (directory-prefix aware).

Shared files (app entry point, asset catalog, DI container, route table) are
the hard part. In order of preference: **generate the file**, or **give one
task sole ownership** and hang registrations off it as dependencies.

A root composition file (app root view, `AppDelegate`, composition root) is a
standing collision: every wiring task wants a line in it. Pick the sole-owner
or generated shape before wave one. A task authored mid-run that touches one
carries `blocked_by` on every prior owner of its files, done or not; a missing
edge makes the task drop out of the cut with no error. The graph is frozen at
launch, so relaunch the wave to pick up a task added mid-run.

The fixture is the same kind of collision: one task extends it and the screen
tasks hang off that task.

**Done when** every `owns` path exists or is created by its task.

## Phase 4 — Write the files

`tasks/tasks-todo/task-NN-<slug>.md`, numbered in dependency order. The
frontmatter keys are a closed set; an unknown key refuses the directory.

```
id           task-NN-<slug>, equal to the filename stem
blocked_by   [] or ids of tasks in tasks-todo/ or tasks-done/
owns         list of exact paths or directory prefixes, non-empty
status       ready-for-agent (the only value)
checks       optional list of shell commands; absent means `defaultChecks`
             from .afk-setup/config.yaml, and with neither the task is
             refused. Name an expensive gate (simulator, browser suite) only
             on tasks that need it.
gate         optional; before | after
```

`gate: before` is the run's one legitimate human pause: a task resting on a
default only the user can ratify (pricing, trial policy, their decide-list) or
on a capability no lane holds (secrets, hardware). Write the defaults into the
body so release is a one-word ratify. `gate: after` lets the task run and
holds only the close. Release by dropping the gate line (or
`afk run --task=`) and re-running.

There is no `model` or `effort` key; the runner config picks the executor per
role.

The body is `/to-tickets`'s issue template with Blocked by and Status moved to
frontmatter. The loader requires the `# ` title heading and the
`## Acceptance criteria` section.

```markdown
# task-NN: <title>

## What to build
<the end-to-end behaviour this makes work, from the user's side>

## Read first
- `AGENTS.md`, `CONTEXT.md` — glossary terms exactly
- `tasks/GOAL.md`
- <the one reference this task copies rather than reinvents>
- <the platform cookbook, when one exists; a cookbook not named here is not read>

## Steps
1. <imperative, naming a file from `owns`>
2. Run the acceptance commands.

## Acceptance criteria
- [ ] `<command>` exits 0. Paste the output.
- [ ] `<test>` fails on HEAD before, passes after. Show both runs.

## Out of scope
- Paths outside `owns`.
- <the neighbouring thing a small model would wrongly pull in>
- Unfinishable scope: write a new `task-NN-<slug>.md` for the remainder first.
```

Keep authoring rules out of task files (they live here), and lifecycle too: the
runner moves the file when the work integrates, never the task itself.

**Done when** every approved slice has a file and nothing else is in
`tasks-todo/`.

## Phase 5 — Validate

```bash
afk wave validate tasks/
```

Fix what it names and run it again until it exits 0. Read the level widths it
prints: a level of thirty is a night of contention.

## Phase 6 — Hand back

Commit `GOAL.md` and `tasks-todo/` together.

Gated tasks come first, before any count: name each `gate: before` task and
grill its defaults now, one question per default, while the user is at the
keyboard. Drop the gate line as each default is ratified and re-validate. A
gate survives only when nothing the user could answer tonight releases it
(unminted secrets, absent hardware); then the report names what the morning
needs.

Runtime is config, not a flag: `afk wave run` takes no `--runtime`. Each wave is
an `afk auto` run resolving `agent.runtime` from `.afk-setup/config.yaml`
(default: direct, headless lanes). For Herdr panes, commit
`agent: { runtime: herdr }` to the base branch before launch; wave worktrees are
cut from base, so a later config never reaches them. The dashboard runs either
way; name its port from the launch output (`AUTO: dashboard started at ...`).

Report the task count, the level widths, the checks the run will gate on, and
the launch command. Offer `/coduo-flow` for a large graph (a hundred tasks is
past that line).
