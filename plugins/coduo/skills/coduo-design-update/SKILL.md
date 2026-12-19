---
name: coduo-design-update
description: Treat a UI branch's design as final and bring everything else into line with it — tests, screenshot and accessibility baselines, the design-system docs and the product docs. Asks before any removal that breaks a business rule or an ADR.
---

# Coduo design update

The design on this branch is final: its JSX, Tailwind classes, copy and layout
are the spec. Tests follow the design, never the reverse; an agent "fixing" red
tests by editing the design back is the failure this skill exists to stop.

The one reason to stop: a design removes something a business rule or ADR
requires (a consent step, a price shown before payment, a mandated link).

## Step 1: Read the design diff

```bash
git fetch origin
git log --oneline origin/<base>..HEAD
git diff origin/<base>...HEAD --stat
```

`<base>` is the merge target, usually `main`. List per screen or component the
elements added, changed (copy, order, role, route, styling) and removed, each
with its file. Read the JSX, not just the stat: a renamed button or removed
heading is what breaks a locator.

## Step 2: Check every removal against the rules

For each removed element or behaviour, search the business rules and ADRs
(location from `AGENTS.md`, `CONTEXT.md` or `docs/README.md`; harbour:
`docs/product/business-rules.md` and `docs/adr/`) by purpose, not only name: a
removed "You'll be charged $X" line matches a rule about showing the price.

- A rule or ADR requires it: ask the user, quoting the rule with file and line,
  the removed element with its file, and what happens without it. Leave that
  removal alone until they answer; carry on with the rest.
- Nothing requires it: the removal stands; note it for Step 4.

## Step 3: Bring the tests into line

Run the gate as `AGENTS.md` or `.afk-setup/config.yaml` defines it. Reset local
database or stack state first (harbour: `pnpm run test:db` before `pnpm run
test:e2e`).

Run the e2e suite once with `pnpm run test:e2e --update-snapshots=changed`; a
design touching shared components moves baselines on screens no filter would
name. Then sort what changed:

- **Describes the old design** (re-recorded aria snapshot or screenshot, a
  locator for a renamed element, a changed string): update it. Open each
  re-recorded PNG beside the old one (`git show HEAD:<path>`) and revert any
  difference that is not this branch's design.
- **Asserts behaviour the design did not change** (broken link, crash, lost
  handler, form that no longer submits): leave the JSX alone and report the
  break with its failing test and element. It stays red until the user decides.

Confirm with `pnpm run test:e2e --last-failed` only, not a second full run, plus
unit tests and typecheck as the gate defines them.

Record baselines on the platform they come from. Harbour's PNGs are macOS
renders; a Linux run re-records every screenshot and breaks them for everyone.

Done when the `--last-failed` rerun and the rest of the gate pass, or every
remaining failure is a reported behaviour break.

## Step 4: Bring the docs into line

- **Design system**: tokens, components and screen references (harbour:
  `docs/design/`, including `INDEX.md` and the screen folders).
- **Accessibility**: `.aria.yml` baselines moved in Step 3; also update written
  accessibility notes for renamed, restructured or removed elements.
- **Product docs**: for each removal cleared in Step 2, the glossary
  (`CONTEXT.md`), product docs and help or content pages.

Done when a search for each removed or renamed element's name finds no doc
describing the old design.

## Step 5: Commit and report

Commit on the design branch, separate from the design's own commits:

```
test: follow the final design of <branch>
docs: follow the final design of <branch>
```

Push only when the gate is green and the user asked. Report:

- tests changed, and why each was stale
- every baseline re-recorded, with one line on what changed
- docs updated
- each removal put to the user, with its rule
- each behaviour break left red, with its test
- before/after screenshots of every route whose rendering changed, on the PR as
  the side-by-side table in `coduo-implement`'s `references/evidence.md` (blob
  `?raw=true` URLs). Evidence only; it blocks nothing.
