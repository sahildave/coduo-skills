---
name: coduo-seo-ai-answers
description: Use when running the periodic AI-answer check for a product — asking AI assistants the category's buyer questions, recording how often the product is named, what they cite and what they get wrong, and capturing the searches they run (query fan-out) into a fan-out register. Do NOT use for writing pages (coduo-seo-writer) or competitor complaint research (coduo-seo-pain-point).
---

# AI answers and query fan-out

Measure what AI assistants say about a product's category and record the
searches they run to answer. The product repo supplies the plan, pages and
output folder. Method and evidence, in the owner's knowledge project:
`brain/research/ai-citation-playbook-humans-pay.md` ("Part 2: measure first")
and `brain/cookbooks/web/seo-aeo/14-ai-answers-and-fan-out.md`.

**Query fan-out**: the sub-queries an assistant rewrites a prompt into before it
searches. Pages that answer them are the pages it reads and cites.

Cadence comes from the "Buyer-question check" row of the routine table in
`docs/product/seo-aeo/plan.md`: monthly by default, every 15 days at early stage
(the site's first ~6 months; cookbook `09-routines.md`, "Early stage cadence").
The output is `docs/product/seo-aeo/ai-answers/<period>.md`, `<YYYY-MM>` monthly
or `<YYYY-MM-DD>` at early stage. If the latest non-partial file is less than one
period old, return it and stop.

## 1. Build the prompt set

Read the SEO plan (`docs/product/seo-aeo/plan.md`, or the product's file under
the knowledge base's `cookbooks/web/seo-aeo/projects/`), `docs/product/features.md`
and `docs/product/product-market.md`. Reuse the last run's set unchanged so runs
compare, or a saved `docs/product/seo-aeo/ai-answers/prompts-<date>.tsv`.

On the first run, or when the set must change, you choose it; nobody approves
it. Write 30–50 prompts about buying decisions in the **category**, never the
brand. Each gets a `type` (category, comparison, alternative, use-case, pricing,
problem) and a `topic`. Templates: "best X for Y", "X alternative",
"how do I <task>", "<competitor> vs", "<competitor> free plan limit". Seed from
the demand register's phrases where one exists, and fill `<competitor>` from the
active rows of the competitor roster (`coduo-product-market`,
`references/competitor-roster.md`). Cut: drop any prompt naming the product; of
two with the same intent keep the one whose phrase shows in Google autocomplete
(curl recipe in `coduo-seo-writer` step 1); keep at least three per applicable
template. Later runs retire a prompt only when its premise is gone (competitor
closed or renamed, task gone) and add one only for a new competitor (add it to
the roster too) or a demand-register row with two or more dated sources.

**Done when** the set is at the top of this run's file with IDs (`P01`…), no
prompt names the product, and a "Prompt candidates" appendix lists every
candidate as kept or dropped with the reason.

## 2. Run the prompts in the web UIs

Load the `ego-browser` skill and drive the EgoLite browser on the owner's Mac
yourself; the owner does not run or watch. Use each assistant's normal web UI:
ChatGPT, Claude, Gemini, Google AI Mode; Perplexity and Copilot while their free
limits allow. No APIs: API answers differ from what a buyer sees. A fresh chat
per run; signed out or a clean profile where allowed, and record which.

Run core prompts twice per assistant and the rest once (the top of a brand list
is stable, the tail is noise), spaced out. On a rate limit, CAPTCHA or sign-in
wall, stop that assistant, record where, and go on with the others. Never solve
a CAPTCHA or sign in, and never wait for the owner to.

Per run, store `body` and `sources` separately, plus `retrieved_urls` for
ChatGPT. **Mentioned** is a case-insensitive match of the product name on `body`
only (on the whole page, source chips count as mentions); **cited** is the
product's domain in `sources`; **recommended** is judged by hand, only on runs
that mention it. Per prompt per assistant record:

- Mentioned, recommended, cited: three verdicts, each N/runs.
- Cited URLs with counts, the product's own marked; for ChatGPT also retrieved
  URLs it read and did not cite.
- Wrong claims about the product or category, quoted, with their run.
- Competitors named, with counts.

**Collector**: one resumable script, not ad-hoc calls.

- 3 prompts per `ego-browser nodejs` call, looped; longer calls get killed (exit 144).
- Resume by `prompt_id#run`, skipping stored rows.
- Stub text ("reached the request limit", "daily limit", "free search limit") is
  `blocked`, never an answer.
- Clear the editor (select all, Backspace) and confirm it is empty before typing.
- One driver per run space; stop the old agent before a replacement takes it over.
- ChatGPT: read the answer and sources from the DOM; SSE capture is optional.

**Done when** every prompt has a row per assistant, or a recorded reason it has
none.

## 3. Capture the fan-out

Record ChatGPT's search queries per run, verbatim. Gemini and AI Mode hide
theirs and Claude's echo the prompt, so skip them. Where an assistant hides its
searches, fall back to Google's People-also-ask and autocomplete for the
prompt's core phrase (the `coduo-seo-writer` step 1 recipe), marked
`fallback: PAA` or `fallback: autocomplete`; never present one as an assistant's
search.

## 3b. Analyse the gaps

1. **Topic gap table**: per topic, competitor appearances minus ours.
2. **Sources**, every run. From runs a competitor won, drop competitors' own
   product pages (home, pricing, features, docs), then open the top ~12 of the
   rest by number of distinct prompts citing them. Per source record owner, page
   type, competitors named, the claim, whether we are listed, and a `group`:
   - `CLAIM`: a directory, marketplace or listing we can submit to or edit.
   - `EARN`: a listicle, review or community thread we must be featured in.
   - `skip: <reason>`: nothing to act on (a competitor-owned roundup, a repo,
     docs, a video).

   OWN is the page map (item 3) and CORRECT is the wrong-claims list (older
   source maps call it CONTEST). The parasite routine (`coduo-seo-routines`,
   `parasite.md`) picks its listings and pitches from this table.
3. **Page map**: each prompt to the existing page that should win; propose a new
   page only where none exists.
4. **Technical layer**: check the host's bot and firewall settings (on Vercel,
   `security.managedRules` and custom rules). Test with 1 request per bot UA,
   3 s apart. A spoofed UA does not prove real-bot access: confirm with a real
   fetch (ask ChatGPT or Claude to open a URL) and the firewall log.

**Done when** each topic has a gap number, each opened source a `group`, and
each prompt a page path or `none`.

## 4. Write the fan-out register

Merge identical phrases. For each, grep the site's content folder for its nouns
and read the hits; a page that only mentions the topic does not answer it.

Write `docs/product/seo-aeo/ai-answers/<period>.md`:

1. Header: date run, assistants, runs per prompt (core vs rest), signed-in state, coverage gaps.
2. Prompt set (step 1).
3. Results table: `prompt | type | topic | assistant | mentioned | recommended | cited | cited URLs | competitors | wrong claims`.
   Then the topic gap table, the source table and the page map (step 3b).
4. Fan-out register: `phrase | source (ChatGPT or fallback) | prompts | our page or "gap"`.
5. Change since the last run: mentioned, recommended and cited counts up or down, new gaps, closed gaps.

**Done when** every phrase has a page path or `gap`, and every wrong claim names
the page or listing it most likely came from, or "unknown".

## 5. Hand off

- **Every phrase** into the demand register
  (`docs/product/seo-aeo/demand-register.md`; columns in the cookbook README,
  "The demand register"): a new row with source `fan-out`, a link to this file's
  register row, first-found date, covering pages and their count; an existing
  phrase gets the link added and `times covered` rechecked. Fill any due +4/+8
  week `AI named` impact cells from this run.
- **Gaps** into the pain-point register (`coduo-seo-pain-point`,
  `docs/research/pain-points/`) as demand rows: phrase, prompts, date.
- **Phrases** feed `coduo-seo-writer` briefs: headings and FAQ take their wording
  from the fan-out register.
- **Wrong claims** each get a fix: the misleading page, or a ticket.
- **CLAIM and EARN rows** we are not listed in stay only in the source table.
- Append a one-line summary (date, verdict totals, gap count, file path) to the
  plan doc's routine table.

This skill writes files; it publishes nothing and sends no messages. Commit the
run's files from a worktree (never the user's main checkout) onto a branch and
open a PR: a routine's output is a PR (cookbook `09-routines.md`, "Scheduling
them").
