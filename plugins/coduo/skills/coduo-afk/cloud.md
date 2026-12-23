# Run an epic in the cloud, finish it on the Mac

The runner's `docs/cloud.md` is the reference for the environment, the launch
command and a reclaimed machine. Read it before you launch.

**The cloud session runs every `afk` command of a cloud run**: launch, release,
rerun, accept, `fate`, `close`. Where `SKILL.md` gives one with `--worktree`, send
the cloud session the same arguments with `--runtime=direct` instead, started the way
`docs/cloud.md` says and never with `nohup`. None of them runs on the Mac: with the
branch checked out here, one could start a second run. The one exception is
`--take-over` for a native ticket, which moves the whole run to the Mac.

## 1. Before launch

Phases 0 to 2 run on the Mac, without `afk preflight`, which probes this machine.
Also confirm:

- Every ungated ticket builds and passes on Linux, and so do the config's checks
  (`coduo-tickets`' `references/mac-check.md`). If one does not, stop and report it.
- `.afk-setup/config.yaml` on the base has `pr: each`, or a reclaimed machine
  loses finished tickets.
- Each `gate: before` other than the native ticket has the user's answer. The run
  parks there until the cloud session releases it with `--task=<id>`.

## 2. Launch

Start one cloud session on this repo and its base branch (the desktop app's
`start_session` with `target: "cloud"`, or claude.ai/code; when the owner is away,
section 2a). Its brief: read the
runner's `docs/cloud.md`, launch the epic as that page says with the exact
`--instructions` string from Phase 1, if any, and read it back from state. Add:

- When only the Mac check is left, close out with Phase 5 steps 1 to 7 of `coduo-afk`.
  The epic is not closed yet and `afk close --redo` refuses that, so step 6 is a rerun
  of `afk epic` without `--accept`.
- If the run stops at the native ticket, report and stop. The Mac closes out.
- GitHub answers only `gh api` REST calls there, so `gh pr` and `gh issue` commands in
  the skills need their REST form. Name any step you could not do; it is done from the
  Mac.
- Report the PR, each ticket's state and each finding's fate.

Follow the run from the PR's commits and comments. `afk ps` and `afk status` on
the Mac cannot see it, so arm no check-in. Once a ticket's commit is on the epic branch,
the Mac may prepare the setup and walk the Mac check lines that need only landed work, as
`mac-check.md` says. Push nothing while the cloud session runs: record what passed, and
any fault, on the Mac check ticket. The rest of the Mac part starts when the cloud
session has reported.

## 2a. Launch while the owner is away

The desktop app refuses `start_session` on a turn the owner did not start. A cloud
scheduled task has no such limit: create one per epic while the owner is present, then
fire it from any later turn. Three epics started this way on 22 and 23
December 2026. Load the tool with `ToolSearch` `select:RemoteTrigger`.

**While the owner is present**

1. Set the cloud environment up as the runner's `docs/cloud.md` says. For its
   `environment_id`, `list` the scheduled tasks and copy the id from one that ran on it.
2. Ask for approval by name: "Create cloud scheduled tasks for epics #A and #B in
   <owner/repo>, which I fire when each can run?" Without it, auto mode refuses `create`.
   After a refusal, ask; do not try another route.
3. `create` one task per epic:

   ```json
   {
     "name": "<repo> AFK epic <n> (fired by hand)",
     "enabled": true,
     "run_once_at": "<a date weeks away, UTC>",
     "job_config": {"ccr": {
       "environment_id": "env_…",
       "session_context": {
         "model": "claude-opus-5-6",
         "sources": [{"git_repository": {"url": "https://github.com/<owner>/<repo>"}}],
         "allowed_tools": ["Bash", "Read", "Write", "Edit", "Glob", "Grep", "Skill", "Task", "Monitor"]
       },
       "events": [{"data": {
         "uuid": "<new uuid>", "session_id": "", "type": "user", "parent_tool_use_id": null,
         "message": {"role": "user", "content": "<the brief>"}
       }}]
     }}
   }
   ```

   The far date only satisfies the API. Every connector of the account is attached to the
   task. If the run needs none, `update` it with `{"clear_mcp_connections": true}`, as the
   create response says (not tried yet).
4. Keep each `trig_…` id in the authorizations file or the handoff.

**The brief** stands alone, because the run sees nothing else. Besides the points in
section 2, it holds: what must already be on the base, checked first, or report and stop;
the setup and the plugins to install at user scope; the exact launch command; which tickets
belong to the Mac; and that it never accepts a gate, merges, deploys or edits a ticket to get
past a refusal.

**When the epic can run**

1. Reread the brief against the base. If something merged since, `update` it: send the whole
   `job_config`, since the prompt sits inside it.
2. `run` with the `trigger_id`. The answer holds the run's `session_id` (`cse_…`).
3. Read the first minutes with `get_run_log`. A brief or a ticket that preflight or the plan
   review refuses stops the run there.
4. When the epic has merged, `update` with `{"enabled": false}`, or the far date fires it again.

To start at a set time with this Mac off, put the real time in `run_once_at` and do not call
`run`. This is the API's documented use; no epic has been started that way yet.

**What still needs the owner.** `RemoteTrigger` cannot send a message to a run. One that asks a
question waits until the owner answers it at claude.ai/code, as one did over a refused plan.
So settle every question before he leaves, with `afk validate <n> --unattended` and the plan
review.

## 3. Finish on the Mac

1. **If there is a native ticket**, stop the cloud run. From the main checkout run
   `afk epic <n> --base=<base> --worktree --take-over --task=<native id>
   --instructions="<string>"`, since a take-over loses the instructions. When it
   passes, relaunch without `--take-over` and `--task`. The run, its closeout, its
   acceptance and its merge now belong to the Mac, as in `SKILL.md`.
2. **Walk the Mac check** on the epic branch, as `mac-check.md` says. A line that passed
   early is walked again only if later commits can affect it. Record every
   step with its screenshot or output, and every owner-only proof, in one comment on
   the ticket. Commit fixes on the epic branch and push them once, at the end.
3. **Check each owner-only proof** for its five parts and send back any that lacks
   one. Give the user what is left as one numbered list, for one sitting.
4. **Accept on the user's word.** If anything was committed since the last review,
   the cloud session first runs `git pull --ff-only origin <branch>` and reruns
   without `--accept`, so the review reads the new head. Then `--accept=<id>`. If
   that session is gone, start another with `--take-over` and the instructions.
5. **"Merge it"**, for a run that stayed in the cloud: `gh pr ready <pr>`, because the
   runner opens a draft, then `/coduo-land-pr`. `afk merge` needs the run's `.afk/`
   folder.
6. Shut down every simulator, VM and helper login the walk opened.
