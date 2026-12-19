---
name: coduo-product-market
description: |
  Own a product repo's product memory and its formats: `product-market.md`
  (PM-NNN signals), `business-rules.md` (BR-NNN), `features.md` (tiered
  inventory) and the competitor roster. Use to capture a USP, promise,
  objection, audience or pricing wedge, and for "what are our USPs", "which
  features go on the landing page", "is the website claiming things the app
  doesn't do".
---

# Coduo product market

This skill owns these formats; other skills that read or write them take the
format from here and point back.

| File | Holds | Written by | Format |
|---|---|---|---|
| `docs/product/product-market.md` | PM-NNN signals | capture mode | [memory-format.md](references/memory-format.md) |
| `docs/product/business-rules.md` | BR-NNN rules | capture mode | [memory-format.md](references/memory-format.md) |
| `docs/product/features.md` | tiered feature inventory with evidence | audit mode only, regenerated wholesale | below |
| `docs/research/competitors/README.md` | competitor roster, and the `## Not covered` ledger rule | any competitor step | [competitor-roster.md](references/competitor-roster.md) |

A statement worth keeping is **capture**; "what do we lead with", "list our
features", "check the site against the app" is **audit**. Read every product
name, platform and competitor from the repo, never from this skill.

## Capture mode

A **product signal** is a statement whose loss could change positioning, landing
copy, product boundaries, trust, audience or pricing. A **business rule** is a
constraint on product or business behaviour.

1. Read [references/memory-format.md](references/memory-format.md) before the
   first write of a session.
2. Search the file for the same meaning. Reuse its ID and update Status, wording
   and Evidence when it exists; otherwise take the next ID.
3. Show the entry in the reply, one line, and write the same ID, text and status
   to the file:

   ```markdown
   > 💎 PM-007 · Differentiator · hypothesis: <statement>
   > 📐 BR-004 · Data custody · proposed: <rule>
   ```

If `product-market.md` is in another layout (the `product-marketing` skill's
sections, a `# Product Marketing Context` heading), convert it first: every
filled field becomes one PM entry, Status `observation`, Source
`converted from <old layout>, <date>`, Kind from its old section:

| Old section | Kind |
|---|---|
| Product Overview | Product promise |
| Differentiation | Differentiator |
| Competitive Landscape | Substitute for a rival; Differentiator for a gap the product fills |
| Objections | Objection |
| Any other | the nearest Kind in memory-format.md's list (prefer one the file already uses), else `Note` |

## Audit mode

Writes `docs/product/features.md`, regenerated wholesale (never hand-merged with
the previous copy). If the caller names another output path, write there and
leave the repo untouched. Read
[references/audit-method.md](references/audit-method.md) (scope, evidence, claims,
rating, tiering, the check) and memory-format.md before step 1.

1. **Orient.** Record product name, `git rev-parse --short HEAD` and today's date.
   Read `product-market.md` (Product promise, Differentiator, Advantage,
   Substitute) and `business-rules.md`. Where missing, fall back to: the PRD
   (`git ls-files | grep -i prd`), `docs/product/**/discussion.md`, `docs/gtm/`,
   `docs/research/competitors/`, `docs/adr/`. Read pricing decisions too
   (`docs/product/pricing/`, any `*pricing*` doc). Note each source's status
   (`decided`, `supported`, `proposed`…); step 6 needs it.
2. **Baseline alternative and named competitors**, per the method file. Each
   named rival is a `Named: yes` roster row. **Done when** one sentence names the
   baseline with a source or "inferred from <evidence>", and the competitors line
   lists each rival with its source, or `none named`.
3. **Inventory features from code**: only what an end user reaches in the
   shipped build (route, screen, command, MCP tool, CLI, billing gate), grouped
   by job. **Done when** every such surface is a row or grouped under one, and
   every excluded area is named in the scope note.
4. **Inventory claims** from the public website, pricing and policy copy, user
   docs, and proposal docs (marked `(proposal)`). **Done when** every claim is
   matched to a feature or listed under one of the two claim sections.
5. **Rate** each benefit Strong / Medium / Weak and answer the baseline test;
   Weak goes to `## Dropped (weak benefit)`.
6. **Tier**: Must-have 1-3, Good-to-have up to 5 more, Extra the rest, by the
   method file's tests. An owner headline promise that tests as parity goes in
   `## Positioning flags`.
7. **Write** `features.md` in the format below, then run the method file's check.
   **Done when** the check prints only `check finished`, there are at most three
   Must-have and five Good-to-have rows, and every Must-have's "Beats the
   baseline because" names something the baseline lacks.

Name every Positioning flag and claim finding in the hand-off reply: they are
findings for the owner, not features.

### `features.md` format

`coduo-landing-copy` and `coduo-pricing` parse this file. Keep the header lines,
column order and tier words exactly.

```markdown
# Features — <product>
Generated <YYYY-MM-DD> from <git short sha>. Baseline alternative: <what the buyer does today by default>.
Named competitors: <rival (source)>, <rival (source)>… or none named.

| Feature | Tier | Evidence | Benefit | Beats the baseline because | Landing use |
|---|---|---|---|---|---|
| <name> | Must-have | `src/x.ts:42` `fnName()` | <outcome for the buyer> | <what the baseline lacks; PM-NNN if one backs it> | Hero |

## Must-have

**<Feature>.** One short paragraph: the job, the mechanism, the proof.

## Good-to-have

**<Feature>.** …

## Extras

**<Feature>.** …

## Positioning flags

- <promise, quoted> — <source and status>. Tests as <parity / what it beats>; <which row carries it>.

## Claimed but not found in code

- "<claim, quoted>" — `<page or doc path>`. <what was searched, and what exists instead>

## Claims the code contradicts

- "<claim, quoted>" — `<page or doc path>`. <what the code does instead, with evidence>

## Dropped (weak benefit)

- <feature> — `<evidence>`. <one-line reason>

## Scope notes

Excluded: <each dev, internal, test or unreachable area, with its path>.

## Sources

- <each product doc, research file and website page read, with its status>
- Not present: <missing memory files, as plain text>
```

- Rows in tier order, Must-have first. Tier is exactly `Must-have`,
  `Good-to-have` or `Extra`. A cell never contains `|`, escaped or not.
- "Beats the baseline because" is `parity` only when the baseline has the
  feature; otherwise it states the reason, in every tier.
- Landing use is one of `Hero`, `Features section`, `Pricing page`, `FAQ`,
  `Optional`, `Docs only`, `Omit`. An Extra defaults to `Optional` (`Docs only`
  and `Omit` also fit) and gets `Hero` or `Features section` only on the user's
  request.
- A feature behind an allowlist or flag is an `Extra` with `(gated)` in Benefit.
- Every section is present; an empty one says `None.`
