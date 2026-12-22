# Run an epic in the cloud, finish it on the Mac

The runner's `docs/cloud.md` is the reference for the environment, the launch
command and a reclaimed machine. Read it before you launch.

**The cloud session runs every `afk` command of a cloud run**: launch, release,
rerun, accept, `fate`, `close`. Where `SKILL.md` gives one with `--worktree`, send
the cloud session the same command with `--runtime=direct` instead. Run on the
Mac, it is refused, and the refusal suggests `--take-over`, which moves the whole
run here. Use that only for a native ticket.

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
`start_session` with `target: "cloud"`, or claude.ai/code). Its brief: read the
runner's `docs/cloud.md`, launch the epic as that page says with the exact
`--instructions` string from Phase 1, if any, and read it back from state. When only
the Mac check is left, close out with Phase 5 steps 1 to 7 of `coduo-afk`, and report
the PR, each ticket's state and each finding's fate. Tell it that GitHub answers only
`gh api` REST calls there, so `gh pr` and `gh issue` commands in the skills need their
REST form, and that it names any step it could not do; you do that one from the Mac.

Follow the run from the PR's commits and comments. `afk ps` and `afk status` on
the Mac cannot see it, so arm no check-in.

## 3. Finish on the Mac

Start when only the Mac tickets are left.

1. **If there is a native ticket**, stop the cloud run. From the main checkout run
   `afk epic <n> --base=<base> --worktree --take-over --task=<native id>`, then
   relaunch without `--take-over` and `--task` when it passes. The run, its
   closeout and its acceptance now belong to the Mac, as in `SKILL.md`.
2. **Walk the Mac check** on the epic branch, as `mac-check.md` says. Record every
   step with its screenshot or output in one comment on the ticket. Commit fixes on
   the epic branch and push them once, at the end.
3. **Check each `## Owner only` entry** for its five parts and send back any that
   lacks one. Give the user what is left as one numbered list, for one sitting.
4. **Accept on the user's word.** If you pushed fixes, the run pulls them and
   reruns without `--accept` first, so the review reads the new head; then
   `--accept=<id>`. If the cloud session is gone, start another with `--take-over`.
5. **"Merge it"** means `/coduo-land-pr` for a run that stayed in the cloud,
   because `afk merge` needs the run's `.afk/` folder.
6. Shut down every simulator, VM and helper login the walk opened.
