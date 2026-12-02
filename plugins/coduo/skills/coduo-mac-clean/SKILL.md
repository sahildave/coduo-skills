---
name: coduo-mac-clean
description: Free disk space on a developer's Mac with the bundled mac-clean script, which lists caches, build output and AI models with sizes, has Claude explain what each costs, and lets the owner tick what to delete. Use whenever the disk is full or nearly full, a build or download fails with "No space left on device", or the owner asks to clean up the Mac, free space, find what is taking space, or remove old models, caches or build folders, even if they don't say "mac-clean".
---

# Coduo Mac clean

`scripts/mac-clean` (next to this file) does the cleanup. It is a plain bash script with no
dependencies beyond the tools it cleans (`npm`, `pnpm`, `uv`, `brew`, `xcrun`, `git`) and,
for the summary, the `claude` CLI.

What it offers, biggest first:

| Row | Starts | Comes back how |
|---|---|---|
| Xcode DerivedData, SwiftPM, CocoaPods, bun, npm, uv, Homebrew caches | ticked | next build or install |
| pnpm store (prune of unused packages) | ticked | next `pnpm install` |
| Simulators for iOS versions no longer installed | ticked | not needed |
| Build output per repo under `~/code` and `~/worktrees` (node_modules, build, .dart_tool, target, .next, .build, Pods, .turbo, .wrangler) | ticked | next build or install |
| Half-finished model downloads (`*.incomplete`) | ticked | junk |
| AI models: ComfyUI files, Ollama, Hugging Face, LM Studio | **unticked** | must be downloaded again |

A build folder is offered only if git ignores it, it holds no tracked file, and nothing in it
changed in the last two hours, so a session building in another worktree keeps its output.
Folders with "comfy" in the path are never scanned for build output.

## Run it

The picker needs a real terminal, so an agent never drives it through Bash.

1. See the plan without deleting anything:
   `scripts/mac-clean --dry-run --no-claude` (about a minute; most of it is the repo scan).
2. Show the owner the table and say what each big row costs them.
3. Start `scripts/mac-clean` in the owner's terminal (a terminal tool such as
   `run_in_terminal`, or give them the command) so they tick rows themselves. If they
   said "just clean it", start `scripts/mac-clean -y --no-claude` there instead: `-y`
   deletes only the rows that start ticked, never models.
4. Report the "Freed N GB. Free now: M GB." line.

`hooks/block-stray-cleanup.sh` (a PreToolUse Bash hook; the `coduo` plugin turns it on)
refuses an agent's own delete in DerivedData, these caches or model folders, the cache-clean
commands above, and `mac-clean -y` through Bash. It allows one `rm -rf` of literal
`DerivedData/<folder>` paths. To use it without the plugin, add it to `~/.claude/settings.json`
under `hooks.PreToolUse` with matcher `Bash`.

If the owner wants a click instead of a command, a one-line app works:
`osacompile -o ~/Applications/"Mac Clean.app" -e 'tell application "Terminal" to do script "<path to mac-clean>"'`.

## Another account on the same Mac

Files in another user's home are not writable from this one, and `sudo` needs the owner's
password, which an agent never types. Copy the script somewhere that user can read (for
example the shared folder `/Users/Shared`) and give the owner `sudo -u <user> -i <path>/mac-clean` to run in
their own terminal. The Claude summary there needs `claude` signed in under that account; the
cleanup works without it.

## What the script leaves for a judgement call

Measure these and report sizes, but delete only on the owner's word:

- **Worktrees** (`~/code/worktrees/*`): may hold uncommitted or unpushed work. Check
  `git status --porcelain` and `git log @{u}..HEAD` per worktree first; the script removes
  only their build output.
- **Simulators** (`~/Library/Developer/CoreSimulator/Devices`) and **Android emulators**
  (`~/.android/avd`): someone may be using a device.
- **AI models**: before suggesting one, search the owner's projects and notes for its file
  name, since a project may load it by name. Delete the links that point at a removed model
  too (ComfyUI keeps symlinks in `models/<kind>/`).
- **An app's own data** (`~/Library/Application Support/<app>`): quit the app first, and
  prefer the app's own cleanup.

Stop a server that runs from files you delete by its pid, not a pattern, so nothing else is
killed.
