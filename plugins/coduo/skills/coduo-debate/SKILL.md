---
name: coduo-debate
description: |
  Settle a plan, diagnosis, review finding or design choice by debating an
  independent Fable 5 sub-agent until you agree, then report what was agreed
  and what is open. Use for "a second opinion", "a review from Fable", "debate
  it", "make sure you both agree", or before bringing the user a judgement call
  you are unsure of.
disable-model-invocation: false
---

# Coduo debate

The value is in the disagreement, so set the debater up to disagree, then
settle each point with evidence rather than confidence. Don't debate decisions
the user has already made; debate how to carry them out.

## 1. Write the brief

The debater sees none of this conversation. Give it:

- the question, in one sentence
- your position and reasoning
- the evidence: file paths with line numbers, commands run and their output,
  issue or PR links, concrete enough to re-check
- the constraints: where the product stands (unreleased, launch week, in-house
  tool) and any user ruling, quoted
- what you are least sure of

## 2. Start the debater

`Agent` tool, `model: "fable"`, with this ahead of the brief:

> You are reviewing another agent's position adversarially. Assume it is
> wrong somewhere and find where. Re-check every factual claim yourself
> (read the file, run the command) rather than accepting it. For each point,
> answer **agree** or **disagree**, give your evidence, and propose an
> alternative when you disagree. Ask of the whole thing: is this more than
> the product needs right now? End with a table: point · verdict ·
> evidence.

## 3. Settle each point

For each disagreement, run the cheap check yourself, then concede (saying what
changed your mind) or rebut with new evidence you actually ran. Reply with
`SendMessage` to the same agent so it keeps its context. Stop after three
rounds; a point still split is the user's call.

## 4. Report

| Point | Where it landed | Evidence |
|---|---|---|

"Where it landed" is **agreed**, **you conceded**, **Fable conceded** or
**open**. For each open point, give the two positions as options, your
recommendation, and what the choice turns on. Then do what was agreed without
waiting; only open points need the user. If the debater is still running, stop
it with `TaskStop`.
