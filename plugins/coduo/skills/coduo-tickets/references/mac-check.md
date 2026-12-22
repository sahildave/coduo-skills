# Cloud tickets and the Mac check

An epic is built in a Claude Code cloud session: Linux, no Xcode, no simulator,
no signing, no secrets. No cloud ticket waits for work that needs a Mac, so the
cloud can finish them all.

## Which ticket a piece of work goes in

| Work | Ticket |
|---|---|
| Code that compiles and is tested on Linux | a **cloud ticket** |
| Code whose compiler or tests need a Mac (Swift, a Rust crate that compiles Swift) | the **native ticket**: one, `gate: before`, built on the Mac |
| Seeing finished code work in a simulator, a signed build, a phone or a live service | a step in the **Mac check** |

- **Split before you call it native.** The rule, the state change, the text and
  the numbers go behind a plain function or a port that a cloud ticket tests. A
  cloud ticket that needs native code builds against the port and a fake. If most
  of the epic is still native, propose running the whole epic on the Mac.
- **Read what each check runs**, in the ticket's `checks:` and in
  `defaultChecks`, `integrationChecks` and `baselineChecks` of
  `.afk-setup/config.yaml`: the runner adds the config's checks at every merge,
  so a ticket's `checks:` cannot remove a Mac-only one. That is a config fix for
  the user, such as `test "$(uname)" != Darwin || <command>`.
- **A check wanted halfway is still a step in the Mac check.** Keep the values
  it may change in one place, so a late change is small. If a wrong answer would
  throw away most of the epic, settle it with a prototype before the epic.
- A smoke script is written in the cloud ticket and run in the Mac check.

## The Mac check ticket

One per epic, `gate: after`, titled `Check <epic> on a Mac`, blocked by every
ticket that blocks nothing else. Its body adds these to the usual sections:

```markdown
## Set up first

1. <Build, deploy or test account the walk needs, with its command.>

## Checklist

- [ ] Run `scripts/smoke checkout`. It passes.
- [ ] MAC-04: quit and reopen the app. The saved item is still there.

## Owner only

None proved yet. <Or a link to an earlier walk's proof.>

## Acceptance criteria

- Every checklist line has its evidence in one comment on this ticket. A line with
  no pass has an owner-only proof there, or is marked unchecked with what was
  tried. A step that fails is fixed, and only the lines the fix can affect are
  walked again, then the full simulator run once on the final head, never handed over.
```

Leave out the simulator clause when the check has no iPhone app.

Each line is one action and what must then be true. In the `afk:` block, give
the native ticket and the Mac check `stops: <id>: last`. `afk validate` then
refuses the epic if an ungated ticket waits behind either. Show both lines in the
proposal, because `last` counts as the user's answer.

How to walk it, while the repo's own `docs/testing.md` still decides what each PR
needs:

- **Start early.** Once a ticket has landed on the epic branch, prepare the setup
  (builds, deploys, accounts) and walk the lines that depend only on landed work.
  A line that depends on unfinished work waits for the end.
- **Merge main into the epic branch once**, at the start of the final check, not
  after every fix.
- **After a fix, walk again only the lines it can affect:** what the diff touches,
  plus the rows the repo's release-gates script reopens, where it has one. Then do
  one full simulator run on the final head.
- **Spend 15 minutes at most on one blocked step.** Then mark it unchecked, with
  what was tried, and go on.
- **Keep every line that never ran in the signed app**, and give one walk to one
  agent when its lines share test accounts.

## Owner-only steps need proof

The list starts empty. A step joins it only after an agent tried it, in this walk
or in an earlier one you link. "Needs a sign-in" and "needs a person to look" are
guesses until tried. Try what applies first: the shared test accounts and test
Macs, the service's test mode, a debug launch argument, a simulator, the hidden
helper login for Mac windows. The proof goes in the walk's comment:

```markdown
### MAC-07: sign in through the app's browser sheet

- **Tried:** the exact commands or actions, and how many times.
- **Result:** the real output, or a screenshot link.
- **Blocked by:** identity, hardware, system prompt or taste, and how the result shows it.
- **Owner does:** the smallest action: "press Sign in, finish Apple's page".
- **Agent does:** everything before and after it.
```

- **Identity:** the owner's own password, 2FA, biometric or payment, where no
  test account works.
- **Hardware:** touch, haptics, sound or a camera that the simulator lacks.
- **System prompt:** one that no tool on the machine can answer.
- **Taste:** the owner said they want to judge it. Quote them.

An entry missing a part goes back to the checklist. If the owner has named one
ticket for all their steps, move proved entries there and link it.
