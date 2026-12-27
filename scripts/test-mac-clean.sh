#!/bin/bash
set -euo pipefail
SCRIPT=${1:-"$(cd "$(dirname "$0")/.." && pwd)/plugins/coduo/skills/coduo-mac-clean/scripts/mac-clean"}
sandbox=$(mktemp -d)
shared_tmp=$(mktemp -d /private/tmp/mac-clean-test.XXXXXX)
trap 'kill ${emulator:-} ${server:-} 2>/dev/null; rm -rf "$sandbox" "$shared_tmp"' EXIT
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

main="$sandbox/code/projects/demo"
wts="$sandbox/code/worktrees/demo/session"
mkdir -p "$main" "$wts"
git -C "$main" init -q -b main
printf '.env\nvendor/\nnode_modules/\n' > "$main/.gitignore"
git -C "$main" add .gitignore
git -C "$main" commit -qm start
echo KEY=main > "$main/.env"

for name in clean dirty detached other-key same-key recent hidden-untracked nested-repo nested-worktree unreadable build-repo; do
  git -C "$main" worktree add -q -b "$name" "$wts/$name"
done
echo change > "$wts/dirty/new.txt"
git -C "$wts/detached" checkout -q --detach
git -C "$wts/detached" commit -q --allow-empty -m unique
git -C "$main" config status.showUntrackedFiles no
echo new > "$wts/hidden-untracked/new.txt"
echo KEY=other > "$wts/other-key/.env"
cp "$main/.env" "$wts/same-key/.env"
git init -q "$wts/nested-repo/vendor/deep/inner"
echo unsaved > "$wts/nested-repo/vendor/deep/inner/new.txt"
git init -q "$sandbox/other"
git -C "$sandbox/other" commit -q --allow-empty -m start
git -C "$sandbox/other" worktree add -q -b inner "$wts/nested-worktree/vendor/inner"
mkdir -p "$wts/unreadable/vendor/closed"
chmod 000 "$wts/unreadable/vendor/closed"
git init -q "$wts/build-repo/node_modules/inner"
for name in clean dirty detached other-key same-key hidden-untracked nested-repo nested-worktree unreadable build-repo; do
  touch -t 202001010000 "$main/.git/worktrees/$name/index" "$main/.git/worktrees/$name/logs/HEAD"
done

fill() { mkdir -p "$1"; dd if=/dev/zero of="$1/blob" bs=1m count=60 2>/dev/null; }
age() { find "$@" -exec touch -h -t 202001010000 {} +; }
printf 'DerivedData/\n' >> "$main/.git/info/exclude"
fill "$main/apps/one/DerivedData"
fill "$sandbox/Library/Developer/Xcode/iOS DeviceSupport/phone"
fill "$sandbox/.gradle/caches/modules"
fill "$sandbox/.npm/_npx/tool"
fill "$sandbox/.cache/coduo-off-desktop/idle/tree"
fill "$sandbox/.cache/coduo-off-desktop/busy/tree"
fill "$sandbox/.android/avd/phone.avd"
fill "$sandbox/.android/avd/running.avd"
touch "$sandbox/.android/avd/phone.avd/multiinstance.lock"
(exec -a "emulator -avd running" sleep 600) &
emulator=$!
fill "$sandbox/tmp/Trace.ktrace"
fill "$shared_tmp/old/node_modules"
fill "$shared_tmp/new/node_modules"
fill "$shared_tmp/old/src"
git init -q "$shared_tmp/repo"
fill "$shared_tmp/repo/Pods"
git -C "$shared_tmp/repo" add Pods
fill "$shared_tmp/served/node_modules"
age "$main/apps" "$sandbox/.gradle" "$sandbox/.cache" "$sandbox/tmp/Trace.ktrace" "$shared_tmp/old" "$shared_tmp/repo/Pods" "$shared_tmp/served"
(cd "$shared_tmp/served" && exec sleep 600) &
server=$!
touch "$sandbox/.cache/coduo-off-desktop/busy/started"

out=$(HOME="$sandbox" TMPDIR="$sandbox/tmp" "$SCRIPT" --dry-run --no-claude 2>&1)
chmod 755 "$wts/unreadable/vendor/closed"
printf '%s\n\n' "$out"

failed=0
expect() {
  if grep -qE -- "$1" <<< "$out"; then echo "ok    $1"; else echo "FAIL  $1"; failed=1; fi
}
refuse() {
  if grep -qE -- "$1" <<< "$out"; then echo "FAIL  offered: $1"; failed=1; else echo "ok    not offered: $1"; fi
}
expect 'session/clean  .*idle'
expect 'session/same-key  .*idle'
expect 'session/dirty: uncommitted changes'
expect 'session/hidden-untracked: uncommitted changes'
expect 'session/detached: 1 commit\(s\) on no branch'
expect 'session/other-key: \.env differs from the main clone'
expect 'session/recent: used in the last 24 hours'
expect 'session/nested-repo: another git repo is inside it: vendor/deep/inner$'
expect 'session/nested-worktree: another git repo is inside it: vendor/inner$'
expect 'session/unreadable: cannot search it for nested git repos'
expect 'session/build-repo  .*idle'
expect '\[ \] .*Worktrees: demo, 3 idle'
expect 'Build output: .*/code/projects/demo$'
expect '\[x\] .*iOS DeviceSupport'
expect 'Gradle caches'
expect 'npx packages'
expect '0\.1 GB  Mac app test copies, 1 idle'
expect '\[ \] .*Android emulator: phone '
expect '\[ \] .*Instruments recordings'
expect "$shared_tmp/old/node_modules"
refuse 'Android emulator: running'
refuse "$shared_tmp/new"
refuse "$shared_tmp/old/src"
refuse "$shared_tmp/repo/Pods"
refuse "$shared_tmp/served"
exit $failed
