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
printf '.env\n' > "$main/.gitignore"
git -C "$main" add .gitignore
git -C "$main" commit -qm start
echo KEY=main > "$main/.env"

for name in clean dirty detached other-key same-key recent hidden-untracked; do
  git -C "$main" worktree add -q -b "$name" "$wts/$name"
done
echo change > "$wts/dirty/new.txt"
git -C "$wts/detached" checkout -q --detach
git -C "$wts/detached" commit -q --allow-empty -m unique
git -C "$main" config status.showUntrackedFiles no
echo new > "$wts/hidden-untracked/new.txt"
echo KEY=other > "$wts/other-key/.env"
cp "$main/.env" "$wts/same-key/.env"
for name in clean dirty detached other-key same-key hidden-untracked; do
  touch -t 202001010000 "$main/.git/worktrees/$name/index" "$main/.git/worktrees/$name/logs/HEAD"
done

out=$(HOME="$sandbox" "$SCRIPT" --dry-run --no-claude 2>&1)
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
expect 'Worktrees: demo, 2 idle'
exit $failed
