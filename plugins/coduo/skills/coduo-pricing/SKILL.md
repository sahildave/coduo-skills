---
name: coduo-pricing
description: "Pricing for a Coduo product: report the current decided price and flag stale pricing docs, or, where none exist, price the competitor roster into a dated table and a first-feel range. Quick by default; a deep run writes pricing flow notes on request. Use when asked what a product costs or should cost, for competitor prices, or for tier and packaging decisions."
disable-model-invocation: true
---

# Coduo pricing

Two depths. Run **quick** unless the user asked for deep, and end quick by
offering deep.

Take the product's name, positioning and **baseline alternative** (the
`Baseline alternative:` header line of `docs/product/features.md`, format owned
by `coduo-product-market`) from `docs/product/product-market.md` and
`docs/product/features.md`. If neither exists, use the README and say so in the
summary.

## Evidence labels

Every price point and claim carries one label:

- **Fact**: a page or repo file states it. Give the URL or `path:line` and the date read.
- **Inference**: follows from facts you name. Say which.
- **Assumption**: nobody has checked it (a persona budget, a target revenue).

A competitor field the page does not show is `Not found`. A derived figure is
prefixed `Estimate:` and labelled Inference. Name the billing interval on every
price: a yearly plan shown per month is not a monthly price.

## Quick

### 1. Read the pricing the repo already has

Read every file these match:

```
docs/product/pricing/**        docs/adr/*pric*        docs/gtm/*pric*
docs/flow/**/*pric*            docs/product/product-market.md  (Pricing wedge entries)
```

Skip `docs/product/pricing/competitor-prices.md` here (rivals' prices; step 2
reads it). Also read any file one of these names as the current record (an ADR
cites its working doc, a plan points at its decision).

A doc is **decided** when its frontmatter says `status: decided`, `accepted` or
`validated`, an ADR says `Status: Accepted`, or its text says "Decided <date>".
Frontmatter `status:` beats body text: frontmatter `proposed` stays proposed
whatever the body says. A doc's date is the latest decision or amendment date
it states, else frontmatter `updated`, else
`git log -1 --format=%cs -- <file>`. **The newest decided doc wins**, read from
its latest dated amendment. Every other doc that states a different price,
tier, allowance, billing unit or on-sale status is **stale** (an older decided
doc, or any `proposed` one). Docs that agree are not stale.

**Done when** each matched file is the winner, agrees with it, or is on the
stale list with `path:line` of the disagreeing figure.

If no file states a price, or the user asked for a fresh read, run step 2.
Otherwise go to step 3.

### 2. Fresh read: competitor prices and a first-feel range

1. **Start from the roster**: follow `coduo-product-market`'s
   `references/competitor-roster.md` (run the roster diff), then price every
   active tool with a published price. With no roster, build it from
   `docs/research/competitors/`, `docs/research/*.md`, competitor entries in
   `product-market.md` and the baseline alternative. Ask the user only when the
   repo names none, at most three questions in one message.
2. **Reuse saved rows** in `docs/product/pricing/competitor-prices.md` checked
   within 30 days; re-check only older ones.
3. **Read two pages per competitor**, homepage and pricing page, with
   `trafilatura -u "<URL>"` (WebFetch is disabled). An empty or script-only
   result is `Not found`, never a remembered price.
4. **Write the table** to `docs/product/pricing/competitor-prices.md`:

   | Competitor | Tiers | Price (interval) | Billing unit | Free tier | Source URL | Checked | Label |
   | --- | --- | --- | --- | --- | --- | --- | --- |

5. **Give a range, never one number**: a low and a high for the paid tier, each
   tied to the rows or the baseline it sits against, labelled Inference. Price
   each rival at the buyer's real setup (seats, boards, repos), not one unit.
   Rows the range does not rest on go under `## Not covered` in the table file.
6. **One break-even line**: customers needed = target monthly revenue / price, at
   both ends. Take the target from the repo, else a round number labelled
   Assumption.

**Done when** every active roster tool is a row (with source URL and checked
date, or `Not found`) or a Not covered row.

### 3. Report

A short chat summary, in this order:

1. **Current price**: the winning doc's tiers and prices, status, decision date
   and path; or the step 2 range with its label.
2. **Stale docs**: one line each, path:line, what it says, its status and date;
   or "none".
3. **Priced but not built**, only where a doc says so (an add-on with no Stripe
   Price, a tier with no checkout).
4. **The offer**: "Want the deep run? It writes one note per pricing topic into
   `<the layout this repo uses>` and renders the map."

Quick mode changes no doc except the competitor table. Name the fix for a stale
doc; the owner makes it.

## Deep (only when asked)

Output goes into the repo's research as **flow notes**: one markdown file per
topic, wired into a dependency map.

1. **Match the repo's layout.** Look for `docs/gtm/` with a `README.md` index,
   `docs/flow/<map>/` with `flow.json`, or `docs/product/pricing/`. Use the
   folder that already holds pricing notes, its numbering and its frontmatter
   fields (keep extras such as `facts` or `questions`); else start
   `docs/flow/pricing/`. Update an existing pricing note rather than writing a
   sibling.
2. **One note per topic**: competitor prices, value metric, tiers and packaging,
   price points, free tier and trial, yearly discount, break-even. Frontmatter at
   least:

   ```yaml
   id: <kebab-id>
   title: <the note's claim, as a sentence>
   node: <short label for the map card>
   caption: <one line under the label>
   kind: research | synthesis | decision
   status: proposed
   confidence: low | medium | high
   depends_on: [<ids>]
   unlocks: [<ids>]
   updated: <YYYY-MM-DD>
   summary: <one or two sentences>
   ```

   Every figure carries its label. Notes stay `proposed` until the owner
   decides; a decision goes to an ADR where the repo keeps `docs/adr/`, and the
   notes it overrides get a "Superseded by" line.
3. **Pricing theory from the `pricing` skill** (value metric, tier design,
   anchoring). It is a separate, slash-only skill, so read its file instead of
   invoking it: `~/.agents/skills/pricing/SKILL.md`, or else the path this prints:

   ```bash
   find ~/.claude/plugins/cache -path '*/skills/pricing/SKILL.md' 2>/dev/null | sort -V | tail -1
   ```

   If neither exists, ask the user to type `/pricing`; if they do not have it,
   carry on without it and say so in the report. Skip its intake questionnaire: a
   pre-launch product has no conversion, ARPU or churn. Use
   `product-market.md` and `features.md` as context and label every modelled
   number Assumption.
4. **Competitor facts per the `competitor-profiling` or `competitors` skill**:
   primary sources, a checked date per fact, where the competitor is stronger.
   Profile every active roster tool against one shared brief and JSON schema
   (copy Atlas's `docs/research/competitor-matrix/BRIEF.md`), and keep the rival
   set in the method note with a `## Not covered` table.
5. **Render with `coduo-flow`** against the step 1 folder.

**Done when** every topic has a note with the full frontmatter, the map renders,
and the report lists the notes written and the stale docs still unresolved.

## Recurring

Run a deep pass on launch, a change to the product's own price or tiers, a rival
price change another exercise saw, or a new tier, and regardless when the method
note shows no full pass in 6 months (record that rule in the method note, not as
a due date). The 30-day row re-check runs whenever the skill does; the roster
diff rides the monthly pain-point refresh.

A deep pass leaves these, unless the repo already uses other paths:

| Artefact | Path |
| --- | --- |
| Roster | `docs/research/competitors/README.md` |
| Profiles and matrix | `docs/research/competitors/<slug>.md`, `docs/research/competitor-matrix/<slug>.json` (+ `BRIEF.md`) |
| Price table | `docs/product/pricing/competitor-prices.md` |
| Method, rival set, Not covered | `docs/product/pricing/plan.md` |
| Decision | `docs/product/pricing/decision.md` and an ADR |
| Prototype (optional) | `docs/prototypes/pricing/`, its rival list generated from the matrix |

Read [references/examples.md](references/examples.md) (Atlas and Harbour runs)
before a deep pass. Idea sources: [references/sources.md](references/sources.md).
