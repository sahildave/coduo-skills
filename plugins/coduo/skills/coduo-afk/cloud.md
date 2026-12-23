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
the Mac cannot see it, so arm no check-in once a builder has started. Once a ticket's commit is on the epic branch,
the Mac may prepare the setup and walk the Mac check lines that need only landed work, as
`mac-check.md` says. Push nothing while the cloud session runs: record what passed, and
any fault, on the Mac check ticket. The rest of the Mac part starts when the cloud
session has reported.

## 2a. Launch while the owner is away

The desktop app refuses `start_session` on a turn the owner did not start. A cloud
scheduled task has no such limit: create one per epic while the owner is present, then
fire it from any later turn of a session on your machine. Four epics were built this way
on 22 and 23 December 2026. Load the tool with `ToolSearch` `select:RemoteTrigger`.

**While the owner is present**

1. Set the cloud environment up as the runner's `docs/cloud.md` says. For its
   `environment_id`, `list` the scheduled tasks and copy the id from one that ran on it. If
   none has, the `schedule` skill lists the environments with their ids. Install every
   command the baseline calls that the image lacks: `rsync` was missing, and one test failed
   on it.
2. Pass the plan review: `afk validate <n> --unattended --plan-review`, with every finding
   settled. The cloud run does its own review at launch and stops if it refuses. It refused
   three of the four epics at first.
3. Ask for approval by name: "Create cloud scheduled tasks for epics #A and #B in
   <owner/repo>, which I fire when each can run, and may I read those runs' logs?" Without
   it, auto mode refuses `create` and can refuse `get_run_log`. After a refusal, ask; do not
   try another route.
4. `create` one task per epic:

   ```json
   {
     "name": "<repo> AFK epic <n> (fired by hand)",
     "enabled": false,
     "run_once_at": "<a date weeks away, UTC>",
     "job_config": {"ccr": {
       "environment_id": "env_…",
       "session_context": {
         "model": "claude-opus-5-6",
         "sources": [{"git_repository": {"url": "https://github.com/<owner>/<repo>"}}],
         "allowed_tools": ["Bash", "Read", "Write", "Edit", "Glob", "Grep", "Skill", "Task", "Monitor"]
       },
       "events": [{"data": {
         "uuid": "<new lowercase uuid>", "session_id": "", "type": "user", "parent_tool_use_id": null,
         "message": {"role": "user", "content": "<the brief>"}
       }}]
     }}
   }
   ```

   The far date only satisfies the API, and `"enabled": false` keeps it from firing the task.
   Without `mcp_connections`, the run gets every connector of the account. To give it only
   some, list them beside `name`:
   `"mcp_connections": [{"connector_uuid": "…", "name": "…", "url": "…"}]`. `get` on a task
   made without the key shows these values for every connector.
5. Write each `trig_…` id where a later session will find it, such as the handoff.

**The brief** stands alone, because the run sees nothing else. Besides the points in
section 2, it holds: what must already be on the base, checked first, or report and stop;
the setup and the plugins to install at user scope; the exact launch command; which tickets
belong to the Mac; and that it never merges, deploys, edits a ticket to get past a refusal,
or releases or accepts a gate without the owner's word.

**When the epic can run**

1. Reread the brief against the base. If something merged since, `update` it: send the whole
   `job_config`, since the prompt sits inside it.
2. `run` with the `trigger_id`; it works on a disabled task. The answer holds the run's
   `session_id` (`cse_…`).
3. Read `get_run_log` until it shows the plan review passed and a builder started, or the
   run's last message, because a refused run makes no PR. Read it again when an expected
   commit does not land. `list_runs` shows `active` and `idle` for a refused run and a
   healthy one alike: one refused epic was reported as building for almost six hours.
4. After a refusal, get the ticket fixed under the owner's rules for ticket edits, then
   `run` the same task again.

**One epic after another.** A cloud run cannot start a task made with `RemoteTrigger`:
`fire_trigger` answers "Agents can only fire routines they created". Fire the second epic
from your machine, or brief the first run to do both, the second in a separate clone (no
run has finished two epics that way yet).

To start at a set time with this Mac off, set `"enabled": true`, put the real time in
`run_once_at` and do not call `run`. This is the API's documented use; no epic has been
started that way yet.

**Talking to the run.** `SendMessage` to `session_…`, the run's id with `cse_` replaced,
reaches it: use it for a status question or an instruction such as pushing a side branch. It
cannot message back, so read the answer in `get_run_log`. A run may refuse to take a relayed
message as the owner's approval, so a gate, or a question only the owner can settle, needs
the owner to type in the run at claude.ai/code.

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
