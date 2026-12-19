---
name: coduo-seo-pain-point
description: Use when researching competitor complaints for pain-point SEO, refreshing the periodic pain-point register, or finding discussion links for owner-written replies. Do NOT use for drafting articles, publishing replies, or general competitor pricing profiles.
---

# Coduo pain-point SEO

Research problems people report about competitors before deciding whether the
product solves them. Save evidence article writers can reuse until the next
refresh, including problems the product cannot solve.

## 1. Scope and freshness

Read project instructions, product context, existing competitor research and the
SEO routine. Start from the competitor roster: run the roster diff from
`coduo-product-market`'s `references/competitor-roster.md`, then scope the pass.
Every active roster tool left out gets a row in the register README's
`## Not covered` table with reason and date.

The register lives in each product repo at `docs/research/pain-points/` (Atlas is
the worked example), holding scope and product-source pointers so this skill
works in any repo. Reuse its paths and IDs; otherwise create `README.md`, one file
per competitor and a short refresh log.

The period comes from the "Pain-point refresh" row of the routine table in
`docs/product/seo-aeo/plan.md`: monthly by default, 15 days at early stage (the
site's first ~6 months; cookbook `09-routines.md`, "Early stage cadence").
Monthly due dates clamp to month end. Before the due date, reuse the register
unless the user asks for fresh research; a targeted pre-publication check does
not reset the clock and a partial pass does not advance it. If research is not
due, return the existing findings and stop without browsing.

**Done when** the scoped competitors plus Not covered rows equal the active
roster, and the register path, product-source pointers and due date are known or
recorded as missing.

## 2. Investigate reported problems

Search original user discussions and reviews across pricing/limits, workflows,
integrations, automation/MCP, permissions, performance, migration/export and
self-hosting where relevant. Open the source and its replies, follow fixes and
resolution links, and check factual claims against current official docs. Keep
workarounds and vendor corrections even when they weaken the angle.

- Keep reported experience, verified product behaviour and product-fit
  hypotheses as separate claims.
- Mark indexed-only or unavailable evidence; keep direct URLs and access gaps,
  and do not bypass restrictions.
- Deduplicate cross-posts by author and problem. Votes and search-result counts
  do not establish prevalence.
- Mark promotional authors. A competitor's own comparison page is not
  independent customer evidence.
- Date limits and prices with plan/edition and billing interval. Missing
  pricing-page text does not prove missing functionality.

**Done when** every scoped competitor has a coverage note, supported themes and
explicit gaps, and follow-up searches stop adding distinct themes. Do not claim
exhaustive coverage or force a minimum finding count.

## 3. Maintain the evidence register

Follow [the finding contract](references/finding-contract.md). Group the same
underlying problem under one stable ID. Preserve resolved history, owner reply
URLs and status, and article links. If a source disappears, keep its URL and
prior checked date, mark it unavailable and seek corroboration.

## 4. Close the pass

Record scope, new/changed/resolved findings, inaccessible sources and coverage
gaps in the refresh log, and update the README and reply shortlist. Advance the
completed-refresh and next due dates only after every scoped competitor had a
pass; otherwise mark the work partial.

Index the pass in the demand register (`docs/product/seo-aeo/demand-register.md`;
columns in the cookbook README, "The demand register"): each new finding's
search-intent phrases become rows with source `pain-point`, a link to the finding
ID (`<file>.md#RIV-004`), first-found date, covering pages and their count. An
existing phrase gets the link added, not a second row. Copy no evidence into it.

Add the register to the project's SEO routine table when one exists. This skill
defines cadence; the routine table schedules it (cookbook `09-routines.md`,
"Scheduling them"), with no owner step.

Reply candidates are optional. The agent drafts them and never posts: a reply
publishes in the owner's name, and nothing in the cycle waits on one. Each
candidate has a direct discussion link, a useful contribution and a posting
status; candidate means worth inspecting, not confirmed open for replies.

**Done when** log and register agree on coverage and dates, any new rival met has
a roster row, and every new finding's phrases have a demand-register row.

## 5. Hand off grounded article opportunities

Before suggesting a product solution, read the feature inventory, product-market
memory and current pricing. If those files are missing, record the gap; do not
regenerate memory just to finish research. Match each solution to released
capabilities with code or doc evidence, plan and platform requirements, and
limits; keep fit `unassessed` without proof. A complaint alone never qualifies a
product recommendation.

Return supported themes, direct reply links, resolved traps, coverage gaps, the
next refresh date and product-verification work, linked to the saved register.
Drafting articles is a later task; this skill publishes no article or reply.
