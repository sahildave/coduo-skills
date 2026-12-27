---
name: coduo-mac-clean
description: Free disk space on a developer's Mac with the bundled mac-clean script (caches, build output, idle git worktrees and AI models listed with sizes; the owner ticks what to delete). Use whenever the disk is full or nearly full, a build or download fails with "No space left on device", or the owner asks to clean up the Mac, free space, find what is taking space, or remove old models, caches, build folders or worktrees.
---

# Coduo Mac clean

`scripts/mac-clean` (next to this file) does the cleanup; the `claude` CLI writes its
summary. What it offers, biggest first:

| Row | Starts | Comes back how |
|---|---|---|
| Xcode DerivedData, SwiftPM, CocoaPods, bun, npm, uv, Homebrew caches | ticked | next build or install |
| pnpm store (prune of unused packages) | ticked | next `pnpm install` |
| Simulators for iOS versions no longer installed | ticked | not needed |
| Build output per repo under `~/code` and `~/worktrees` (node_modules, build, .dart_tool, target, .gitsu-target, .next, .build, DerivedData, Pods, .turbo, .wrangler) | ticked | next build or install |
| iOS DeviceSupport, Gradle, npx, test browser and Node compile caches, VS Code extension installers | ticked | next use |
| Mac app test copies (`~/.cache/coduo-off-desktop`) with no change in two hours and nothing running in them | ticked | next off-desktop test run |
| Build output in `/private/tmp` (Claude session folders and others), unchanged for 24 hours | ticked | next build, if anyone still wants it |
| Half-finished model downloads (`*.incomplete`) | ticked | junk |
| AI models: ComfyUI files, Ollama, Hugging Face, LM Studio, oMLX, Chrome's on-device model | **unticked** | must be downloaded again |
| Stopped Tart VMs and Android emulators, one row each | **unticked** | never: set up again by hand |
| Claude Cowork VM | **unticked** | its image downloads again; its session data does not |
| Instruments recordings in temp folders, older than 24 hours | **unticked** | never |
| Idle git worktrees under `~/code/worktrees`, one row per repo | **unticked** | `git worktree add` from the branch, which stays, then a reinstall |

A build folder is offered only if git ignores it, it holds no tracked file, and nothing in its top
two levels changed in the last two hours (checked again right before it is deleted), so a session building in another worktree keeps its output.
Folders with "comfy" in the path are never scanned for build output.

A worktree is offered only if all of these hold, checked again right before it is removed:

- It is not locked, `git status` is clean, and every commit is on a branch or a remote.
- Its git index, its HEAD log and its Claude transcripts are all older than 24 hours. If it has
  no transcript folder, the line says so and git's dates decide.
- It holds no ignored key file (`.env*`, `.dev.vars*`, `key.properties`, `*.jks`, `*.keystore`,
  `*.p8`, `*.p12`, `*.pem`, `*.mobileprovision`) that the main clone lacks or has different, and
  its `.scratch` is empty. Key files inside build output folders are not checked.
- No process runs inside it, no other worktree of the repo sits inside it, and no other git repo
  or its worktree sits inside it outside build output folders.

Sizes come from `du`, which counts files that share disk space once per copy, so "Freed" is often
well below "Ticked". The clearest case is Chrome's `code_sign_clone` folder under
`/private/var/folders`: `du` can report hundreds of GB there while the disk holds a few. Never
report a `du` total as space to win back without that caution.

After the table the script lists big folders it never deletes as a whole (Claude transcripts,
Downloads, simulators, OrbStack, `/private/tmp`).

The script lists the worktrees each row would remove, then the ones it does not offer with the
reason.

## Run it

The picker needs a real terminal, so an agent never drives it through Bash.

1. See the plan without deleting anything:
   `scripts/mac-clean --dry-run --no-claude` (a minute or two; most of it is the repo scan).
2. Show the owner the table and both worktree lists, and say what each big row costs them.
3. Start `scripts/mac-clean` in the owner's terminal (a terminal tool such as
   `run_in_terminal`, or give them the command) so they tick rows themselves. If they
   said "just clean it", start `scripts/mac-clean -y --no-claude` there instead: `-y`
   deletes only the rows that start ticked.
4. Report the "Freed N GB. Free now: M GB." line.

`hooks/block-stray-cleanup.sh` (a PreToolUse Bash hook; the `coduo` plugin turns it on)
refuses an agent's own delete in DerivedData, the package caches and the ComfyUI, Ollama, LM Studio
and Hugging Face model folders, their cache-clean commands, and `mac-clean -y` through Bash. It allows one `rm -rf` of literal
`DerivedData/<folder>` paths. To use it without the plugin, add it to `~/.claude/settings.json`
under `hooks.PreToolUse` with matcher `Bash`.

If the owner wants a click instead of a command, a one-line app works:
`osacompile -o ~/Applications/"Mac Clean.app" -e 'tell application "Terminal" to do script "<path to mac-clean>"'`.

## Another account on the same Mac

Check every account: builds and test copies in a second login are invisible from the first, whose
`du` skips what it cannot read. If `ssh as-<user>` works (the `coduo-ssh` skill), run the dry run
through it, then give the owner `ssh -t as-<user> <path>/mac-clean` for their terminal. If not:

`sudo` needs the owner's password, which an agent never types. Copy the script somewhere
that user can read (e.g. `/Users/Shared`) and give the owner `sudo -u <user> -i <path>/mac-clean`
to run in their own terminal. The summary needs `claude` signed in under that account.

## What the script leaves for a judgement call

Measure these and report sizes, but delete only on the owner's word:

- **Worktrees the script does not offer**: each has its reason in the list, such as uncommitted
  changes or a key file the main clone lacks. Settle that reason with the owner first, and never
  pass `--force`. Worktrees outside `~/code/worktrees` are not scanned.
- **Simulators** (`~/Library/Developer/CoreSimulator/Devices`): someone may be using a device.
- **Tart VMs and emulators**: before the owner ticks one, say what it is for and when it was last
  used (`tart list`). A test VM shared by several products must be set up again by hand.
- **AI models**: before suggesting one, search the owner's projects and notes for its file
  name, since a project may load it by name. Delete the links that point at a removed model
  too (ComfyUI keeps symlinks in `models/<kind>/`).
- **An app's own data** (`~/Library/Application Support/<app>`): quit the app first, and
  prefer the app's own cleanup.

Stop a server that runs from files you delete by its pid, not a pattern, so nothing else is
killed.
