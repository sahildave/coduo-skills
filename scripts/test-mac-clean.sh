#!/bin/bash
set -euo pipefail
SCRIPT=${1:-"$(cd "$(dirname "$0")/.." && pwd)/plugins/coduo/skills/coduo-mac-clean/scripts/mac-clean"}
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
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

out=$(HOME="$sandbox" "$SCRIPT" --dry-run --no-claude 2>&1)
chmod 755 "$wts/unreadable/vendor/closed"
printf '%s\n\n' "$out"

failed=0
expect() {
  if grep -qE -- "$1" <<< "$out"; then echo "ok    $1"; else echo "FAIL  $1"; failed=1; fi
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
expect 'Worktrees: demo, 3 idle'
exit $failed
