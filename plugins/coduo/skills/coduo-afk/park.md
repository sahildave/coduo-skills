# Park and resume

The Runner already makes a restart safe: it rolls back an interrupted integration, re-queues
verified branches and saves unverified changes under `.afk/recovery/`. A stop loses only the
context, so the resume note is what parking produces.

Park only the runs this session owns: an Orchestrator parks its one epic, a chief of staff the
epics it launched or adopted. List any other live run in the report and leave it alone. The
request to park is the authorization; do not ask again.

## Park

1. **Inventory.** For each epic, find its checkout (`grep -o 'epic worktree at [^ ]*' <launch
   log> | tail -1`, or `ls -d ~/code/worktrees/*/epic/*/*`) and run `afk status` there. List
   what is running:

   ```bash
   ps -axo pid,command | grep -E 'afk\.mjs epic|scripts/epic\.mjs|^ *[0-9]+ agent-' | grep -v grep
   herdr agent list                                              # herdr Orchestrators, orch-<n>
   ```

   `scripts/epic.mjs` is the Runner; the `agent-` processes are its lanes, merger, verifier,
   fixer and reviewers. Add your own handles: the check-in, any `Monitor`, background shells
   and sub-agents. Note each run's lifecycle, lanes in flight, gates, PR and the Runner's argv,
   which the note needs after the kill.

2. **Pick each run's landing point.** An integration, the closeout review or its fix pass in
   flight: wait for it, because a restart pays for it again. Anything else: stop now; a
   building lane is recoverable from its branch and recovery patch. Your own unfinished edit:
   commit it as `wip: …` and push; on a closed epic or an open `gate: after`, the note's
   **Then** starts with a fresh review (`afk close --redo <n>`, or a relaunch without
   `--accept`).

3. **Stop it, and prove it.** Kill by pid, never by pattern. SIGTERM on the
   `scripts/epic.mjs` pid lets the Runner restore an interrupted integration and stop its
   lanes and dashboard; `kill -9` skips that. A lane's shells, MCP servers and headless Chrome
   can outlive it, so find them by cwd:

   ```bash
   kill <scripts/epic.mjs pid>
   lsof -a -d cwd | grep -E '/worktrees/<clone>/(epic|lane)/<n>(/|$)'   # skip your own session and any Orchestrator's
   kill <each pid listed>
   ```

   An Orchestrator never stops itself. A chief of staff stops each Orchestrator after its note
   is posted (`node ~/code/projects/coduo-afk/scripts/orchestrator-herdr.mjs stop orch-<n>`,
   then `herdr agent list`), and for the whole night runs `afk cos stop` and checks it says
   `refused 0` and `still alive 0`. Run `ps` and `lsof` again: a `kill -0` "dead" from a
   sandboxed shell is not proof, so if `lsof` still shows it, use an unsandboxed `kill -9`.
   Stop your own timers and monitors, then check each stop took.

4. **Pin a resume note** as a comment on the epic's PR, or the epic issue when there is no PR.
   Not in the PR body: `afk` re-renders it.

   ```markdown
   ## Parked <YYYY-MM-DD HH:MM local> (<reason: quota / end of day>)

   **State:** <lifecycle> · passed <n> · in flight when parked <ids> · gated <ids>
   **Stopped at:** <the step, e.g. "Phase 5 step 5, fix pass not started">
   **Owed by the human:** <gates with the filled-in command, rulings, merges> or "nothing"
   **Main checkout:** <path>
   **Resume:** `afk epic <n>` plus the flags from the Runner's argv (they carry `--runtime`) · or `none: waiting on --accept=<id>` · or `none: closed, continue Phase 5 step <k>`
   **Then:** <the next one or two actions>
   ```

   Read it back with `gh pr view <pr> --json comments --jq '.comments[-1].url'`, or
   `gh issue view <n> --json comments --jq '.comments[-1].url'` when it went on the issue.

5. **Report** one line per run with its note's URL, then everything owed by the human as one
   list, and what to paste when the quota is back: `/coduo-afk resume`. Under a chief of staff,
   also run `afk cos ask --from=orch-<n> --id=parked-<n>-<HHMM> --title="Parked #<n> until <reset time>"`.

## Resume

1. **Find the notes:** the latest "Parked" comment on each open epic PR
   (`gh pr list --search "Parked in:comments" --state open`), on the epic issue, or the message
   the user pasted. With no note, read that epic's `.afk/state.json` and `afk status`.
2. **Check what changed:** `git fetch`, compare each epic branch with its remote, read
   `afk status`. The user may have accepted a gate or merged something.
3. **Relaunch only runs with work left to build**, through Phase 3 of SKILL.md, one epic at a
   time so their baselines do not compete, with the note's **Resume** line. Arm the check-in,
   then do the note's **Then**. A note that says `none` goes straight to the step it names.
