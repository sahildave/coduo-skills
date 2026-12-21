---
name: coduo-discuss
description: |
  Capture an idea, exploration or side-quest live into one durable file,
  `docs/product/<idea>/discussion.md` (or the knowledge base when no repo owns
  it). Use when the user opens with an idea rather than a task ("let's think
  about", "what if we") or asks to document a discussion; reach for it
  unprompted after several exchanges of open-ended reasoning with no code
  touched. Many linked topics: `coduo-flow`. Arguing back: `grilling`.
disable-model-invocation: false
---

# Coduo discuss

One idea, one folder, one file:

```
docs/product/<idea-name>/discussion.md       the idea belongs to this repo
brain/discussions/<idea-name>/discussion.md  it belongs to no repo
docs/product/README.md                       the index, regenerated
```

A folder, not a bare `.md`, because ideas accrete screenshots and pasted pages
and a later rename would break links already pasted into issues.

Read [`references/discussion-template.md`](references/discussion-template.md)
before the first file of a session; its section order is the output contract.
[`references/example.md`](references/example.md) shows the texture: decisions
with reasons, not "we decided to proceed".

## Phase 0: Open the file in the first minute

The file exists before the discussion is any good, so a session that dies still
leaves an artifact.

1. **Find the home.** The current repo when its subject is the idea's subject.
   Otherwise the knowledge base (an OpenKnowledge project named in CLAUDE.md),
   written with its MCP tools; riffing on a new product from a tooling repo is
   the common case.
2. **Check for a near-match** in `docs/product/` and the knowledge base's
   `discussions/` under another slug. Two half discussions of one idea is worse
   than none.
3. **Name it.** Propose a kebab-case slug and say so once, without waiting for
   confirmation:

   > 📝 Documenting this discussion as `docs/product/<idea-name>/discussion.md`. Let me know if you want to change it.

   If the subject drifts from the slug later, offer the rename.
4. **Write the skeleton** from the template, with the user's opening message
   verbatim under **In your words**.

## Phase 1: Keep it live

Append to **Session log** as each sub-topic closes, rough and in the user's
terms; promotion is Phase 2's job.

- When something is settled without a reason, ask "why not X?" and record the
  answer beside the decision. A strong default also names what would reopen it
  (a metric, a date, an event). Argue about the idea itself in `grilling`,
  which runs fine inside a discussion.
- Anything the user flags ("keep this") goes into **In your words** with its
  date. Everything else stays paraphrased; never paste the whole transcript.

## Phase 2: Close the session

1. **Offer the adversarial take** once, before tidying: a sub-agent briefed to
   attack the idea (the unstated assumption, why it fails, who tried it), run
   on a strong model (`fable` or `opus`). Its output goes in unfiltered as its
   own dated section, with the user's reaction beneath.
2. **Promote** what the session settled from Session log into Decisions,
   Rejected, Open questions, Risks and Next steps. The log keeps the raw text.
3. **Rewrite "Where this stands"**: one paragraph plus status, always current.
   It is what a later `coduo-epic` reads.
4. **Next steps name their tool** where one fits:
   `- [ ] GTM research on the pricing assumption — /coduo-wayfinder`. Free text
   is fine for the rest ("check whether Apple allows this").
5. **Regenerate the index**, `docs/product/README.md` (or the knowledge base's
   equivalent): one line per idea (slug, status, one-line hook, last session
   date) read from each file's header. Never hand-maintained.
6. **Leave it uncommitted** and name the file path in the closing message.

Done when the first screen tells the truth about where the idea stands and
every decision carries a reason.

## Status and exits

`exploring` · `parked` · `dead` · `ready-for-epic` · `became-epic-#123`

`dead` is kept with its reason so the idea is not reinvented.

- **Forward**: ready to build. Run `coduo-epic`; the epic's issue link becomes
  the file's top line, and the file stays appendable.
- **Sideways**: it grew into several sub-topics with dependencies. Offer
  `coduo-flow` once, then drop it.
- **Parked**: status set, next steps written, index updated.
