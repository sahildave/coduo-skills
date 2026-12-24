---
name: coduo-land-pr
description: |
  Land a pull request and leave nothing behind: merge it when told to, or when the
  repo has standing permission, and CI is green, close every issue it shipped
  with a pointer to the merge, remove its worktree, delete its branch locally and on the remote, and put the checkout
  back on a fresh base. Runs /code-review first when the PR has no review at
  its head commit. Use for "merged", "merge it and clean up", "close the
  issues and clean up", "land #156", when a coduo-afk run's PR is merged, and
  for a sweep of stale branches, worktrees and orphaned build output ("clean up
  branches", "what needs a PR", "clean up the targets").
disable-model-invocation: false
---

# Coduo land PR

**This PR only.** Other agents and AFK runs share this machine and often this
clone. Touch this PR's branch, this PR's worktree, the issues this PR shipped,
and the step branches folded into it (a branch whose tip is one of this PR's
commits, Step 4; one with a worktree only after the user confirms). Anything
else you notice goes in the report, not in a delete.

Several PRs in one request ("merge all 3"): run the steps once per PR, in
order, and write one report.

## Step 1 — Identify

```bash
gh pr view <n> --json number,url,state,baseRefName,headRefName,mergeCommit,mergeStateStatus,closingIssuesReferences
```

With no number, take the PR for the current branch (`gh pr view`), or the one
the conversation was just about.

## Step 1b — Review, if nobody has

Skip when the PR is already `MERGED`. If the user said "merge",
do item 1 of the merge checks (Step 2) first, so one review and one run cover
the final head.

Read the head SHA
(`gh pr view <n> --json headRefOid`) and look for this skill's marker in the
PR comments:

```bash
gh pr view <n> --json comments -q '.comments[].body' | grep -o 'coduo-land-pr:reviewed [0-9a-f]*'
```

- A marker naming the current head SHA: reviewed, go to Step 1c.
- No marker, or a marker naming an older SHA (commits landed after the
  review — the newest commit is the least reviewed): start a fresh sub-agent
  that runs `/code-review` against the PR's base branch, with the PR number,
  head SHA and linked issues in its brief. `code-review` is vendored and
  posts nothing; this skill posts its report as a PR comment ending in
  `<!-- coduo-land-pr:reviewed <head-sha> -->`.
- Where the repo has `docs/feature-map.md`, the brief also asks for the
  journey IDs the diff changes, or "none, because …". A changed behaviour with
  no row, or a row whose proof runs only on a stand-in (fixtures, fakes, test
  ads, a local stub) and names nothing that checks the real thing, is a
  blocker.
- The review names a blocker (a Spec miss or a Standards violation it marks
  must-fix): stop before Step 2, list the blockers, and wait. Nits go in the
  comment and do not stop the merge. One review per head SHA: after a fix
  pass, review only the new commits, and merge on that — do not loop.

Then check the evidence. `gh pr-artifact list <n> --commit all --json name,commitOid`
shows each artifact's commit (`evidence`, or one `evidence <task>` per task of an
AFK epic). For one on an older commit, read
the diff from that commit to the head: if it changes what the evidence shows,
capture and publish again; if not, `gh pr-artifact edit <n> "<name>" --commit <head-sha>`.
A diff that changes a screen and has no evidence artifact gets one line in the
report; it does not stop the merge.

**Done when** the head SHA carries a marker and no blocker is open.

## Step 1c — Bug review, for a risky PR

Risky means billing or entitlements, auth, a data migration, a repair chain (a
fix to a recent fix), or an AFK epic. Skip this step for any other PR, and for
one already `MERGED`. The Step 1b marker does not cover it: an AFK closeout posts
that one too.

Look for a `coduo-land-pr:bug-review <sha>` marker in the PR comments. One bug
review per PR: a marker at any SHA counts, because Step 1b reviews the commits
after it. Stop if a blocker in its comment is still unfixed, else go to Step 2.

With no marker, run Claude Code's built-in review in the background (about 3
minutes). Call it `/review`: a local `code-review` skill hides the built-in one's
usual name. It reads files from the checkout, so give it a throwaway worktree.

```bash
git fetch origin <base> pull/<n>/head &&
git worktree add --detach ~/code/worktrees/<repo>/session/review-<n> <head-sha> &&
cd ~/code/worktrees/<repo>/session/review-<n> &&
base=$(git merge-base origin/<base> <head-sha>) &&
nice -n 19 claude -p "/review high $base...<head-sha>" \
  --model opus --permission-mode auto \
  --disallowedTools Edit Write "Bash(gh:*)" "Bash(git push:*)" "Bash(git commit:*)" \
    "Bash(git checkout:*)" "Bash(git switch:*)" "Bash(git reset:*)" "Bash(git stash:*)" \
  --append-system-prompt "Read-only review on a shared machine. Read code and git only: no builds, tests or simulators." \
  < /dev/null > <absolute path to a scratch file>
```

Remove that worktree afterwards. The findings are unverified: check each one
against the code and drop the false ones. A confirmed bug that a normal user
would hit is a blocker. Post the confirmed findings, blockers first, as a PR comment ending in
`<!-- coduo-land-pr:bug-review <head-sha> -->`, then stop if there is a blocker.
If the output holds no findings list (an empty `[]` is a clean pass), the review
did not run: post no marker, stop, and tell the user why.

**Done when** the PR is not risky or already merged, or it carries a bug-review
marker and no blocker is open.

## Step 2 — Merge, when told or with standing permission

- **Standing permission.** The owner has already said yes when both of these are
  on the repo's default branch: `land.ownerApproval: delegated` in
  `.afk-setup/config.yaml`, and a "Landing" line in `AGENTS.md` saying finished
  work merges without asking. One without the other means ask. It covers a
  finished, non-epic PR for work the user asked for, into the default branch of
  that repo only. Do not ask "should I merge": treat the PR as if the user had
  said "merge", here and in Steps 1b and 1c.
  Stop and ask when a review blocker is open, a check is red or still missing
  after its `run`, the user said to hold or wants to look first, or the PR
  changes production data, prices or billing, a path under `oneWayDoors` in the
  config, or this permission itself (the `land` key or the "Landing" line).
- Already `MERGED`: skip to Step 3.
- The user said "merge" in this request, or standing permission covers the PR:
  `gh pr checks <n>` must be all green, apart from a check you start yourself below
  (run `gh pr checks <n> --watch` in the background if they are still going).
  Then do the merge checks in the next bullet. With standing permission, merge with
  `afk land <n>` from a checkout of the default branch. Otherwise merge with the
  method the repo uses (`gh pr list --state merged -L 5`
  shows it; `gh repo view --json squashMergeAllowed,mergeCommitAllowed` shows
  what is allowed). Leave out `--delete-branch`: it switches branches in
  whichever checkout you run it from, and Step 4 does the teardown in the right
  order.
- **Merge checks.** A repo may list the commit statuses a merge into its default
  branch needs, under `mergeChecks` in `.afk-setup/config.yaml` on that branch:
  `gh api repos/{owner}/{repo}/contents/.afk-setup/config.yaml -H 'Accept: application/vnd.github.raw+json'`
  (a 404, or no `mergeChecks` key, means none). A check applies when the PR touches one of its `paths`, or
  always when it has none. A check with a `run` command costs real time and
  money, so the order is: update the branch, review, run, merge.
  1. If the base gained commits on the check's `paths`, merge the base into the
     branch, push, and review the new commits (Step 1b). Other changes on the
     base need no update and no new run.
  2. Once Steps 1b and 1c are done, look at
     `gh pr checks <n>` for a run already going. If there is none, wait for
     the other listed statuses to be green, then start `run` once, with
     `<branch>` set to the PR's head branch.
  3. Wait in the background. Merge when every listed status is green on the head
     SHA and its description contains the check's `describes` text.

  Any later commit needs its review and then another run. The coduo-gate hook,
  `afk land` and `afk merge` refuse a merge that misses a step and name the next one.
- A red check or a conflict: stop and name the failing check or the conflicted
  files. Resolve conflicts with `/resolving-merge-conflicts`, and only when the
  user asked for the merge.
- Not merged, no standing permission, and the user only said "clean up": stop.
  Say that the PR is open and that you'll land it once they say merge. "Clean up"
  is not permission to merge.

An AFK epic's PR is merged by a human (the runner never lands its own work),
so "merge it" from the user is the authorization, and it covers this PR only.

## Step 3 — Close what shipped

Collect the issues this PR shipped:
- `closingIssuesReferences`
- for an AFK epic PR, the epic and its sub-issues
  (`gh api repos/{owner}/{repo}/issues/<epic>/sub_issues --jq '.[].number'`)
- anything the user named

GitHub closes the referenced issues automatically only when the PR merges into
the default branch, so check each one's state after the merge. Close the ones
still open:

```bash
gh issue close <i> --comment "Shipped in #<pr> (<short sha>)."
```

Close an issue only if the PR actually delivers it. A child whose lane failed
or stayed gated, or a criterion the closeout marked unmet, stays open with a
one-line comment saying what is left. GitHub closes every issue in
`closingIssuesReferences` at merge even when the PR body says it ships only
part. Do not reopen such an issue yourself and do not leave it closed in
silence: list each one in the report with what the PR did not deliver, and ask
the owner whether to reopen it. In an unattended run, put the list in the run's
report as an owner decision.

This step files nothing new: follow-ups (stubs, product work too big for the
PR) were ticketed at closeout. List them in the report.

## Step 4 — Tear down

Do it in this order: worktree, then prune, then branch. `git branch -d` fails,
silently if stderr is hidden, while any worktree still has the branch checked
out.

```bash
git fetch --prune origin
git worktree list --porcelain          # find the worktree whose branch is <head>
git -C <worktree> status --porcelain   # anything here → stop and show it
# run the "Keys and env files" check below; any file name or error → stop
git worktree remove <worktree> && git worktree prune
git branch -d <head>
git push origin --delete <head>        # skip if the remote branch is already gone
```

- **Dirty worktree:** stop and show the changes. Never `--force` over them.
  They may belong to a live agent.
- **Keys and env files:** `git worktree remove` deletes ignored files without a
  word, and `status --porcelain` does not list them. Before removing, list the
  ones missing from the main checkout or different there:

  ```bash
  wt="<worktree>"; main=$(dirname "$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir)")
  git -C "$wt" ls-files -oi --exclude-standard |
    grep -vE '(^|/)(node_modules|\.venv|venv)/' |
    grep -E '(^|/)(\.env[^/]*|\.dev\.vars[^/]*|key\.properties|[^/]+\.(jks|keystore|p8|p12|pem|mobileprovision))$' |
    while IFS= read -r f; do cmp -s "$wt/$f" "$main/$f" || echo "$f"; done
  ```

  Any file name: stop and show it, never the contents. A git error is not a pass. The owner
  says whether to copy them to the main checkout or let them go.
- **Squash merge:** `-d` refuses because the branch's commits are not ancestors
  of the base. The PR's `MERGED` state is the proof; use `-D`.
- **Step branches go too.** Stacked branches folded into this PR before its
  squash never get a PR of their own, so nothing else removes them. List every
  local branch whose tip is one of this PR's own commits. Match on membership,
  not ancestry: a fresh worktree on an old base commit is an ancestor of every
  later PR head. If `gh` printed no commits, stop.

  ```bash
  awk 'NR==FNR{s[$1];next} $1 in s{print $2}' \
    <(gh pr view <n> --json commits -q '.commits[].oid') \
    <(git for-each-ref --format='%(objectname) %(refname:short)' refs/heads) |
    grep -vx '<head>'
  ```

  A listed branch with no worktree: `git branch -D` it and delete it on the
  remote. One with a worktree may be a live next step cut from a PR commit:
  name it in the report and run the full teardown only after the user confirms.
- **The parent folder goes with the worktree.** A worktree usually sits one
  level down, `<parent>/<repo>`, and a project that builds just outside its
  checkout (`target-dir = "../.atlas-target"`) fills `<parent>` with 3–20 GB of
  build output that `git worktree remove` never touches. Once the worktree is
  gone, `ls -A <parent>`. Every remaining entry a build cache (a directory
  holding `CACHEDIR.TAG`, which cargo writes into every target dir) →
  `du -sh` it, `rm -rf <parent>`, and put the size in the report. Any other
  entry → leave `<parent>` and name what is in it.
- **Xcode DerivedData goes with the worktree.** Xcode builds into
  `~/Library/Developer/Xcode/DerivedData/<App>-<hash>`, one folder per checkout
  path (2–5 GB each), and nothing else ever deletes it. Each folder's
  `info.plist` names the checkout in `WorkspacePath`. Once the worktree is gone,
  list the folders that point into it, then delete each one with its own
  `rm -rf <full literal path>` and put the size in the report. The loop only
  lists: the stray-cleanup hook refuses any rm in DerivedData that uses a
  variable or a glob, because an empty `<worktree>` once matched every folder.

  ```bash
  wt="<worktree>"; [ -n "$wt" ] || exit 1
  for d in ~/Library/Developer/Xcode/DerivedData/*/; do
    wp=$(/usr/libexec/PlistBuddy -c 'Print :WorkspacePath' "$d/info.plist" 2>/dev/null) || continue
    case "$wp" in "$wt"/*) du -sh "$d" ;; esac
  done
  ```
- **AFK epic runs** keep their worktree at `~/code/worktrees/<clone>/epic/<id>/<clone>`
  (`~/.afk-claude/epics/<slug>-<id>/<repo>` for a run started before afk #228), so
  `epic/<id>` is that parent. Check whether `afk finish` already removed
  it; when it is still there, remove the worktree and the parent here.
- **A symlinked `node_modules`** can make `git worktree remove` complain even
  though the tree is clean. Look at `status --porcelain` rather than the
  complaint.
- **The main checkout:** if it has the merged branch checked out, or is on the
  base branch and clean, run `git switch <base> && git pull --ff-only`. If it
  is on some other branch or has changes, it is someone's live work. Leave it
  and say so.

**Done when** neither `git worktree list` nor `git branch -a` shows `<head>` or
any step branch whose tip is one of the PR's commits,
its parent folder is gone or named in the report with its contents,
and the main checkout is on `<base>` at `origin/<base>`, or you left it alone
and gave the reason.

## Step 5 — Report

Four lines per PR:
- **Review:** link to the review comment, or "already reviewed at <sha>",
  plus the bug review's link, "not risky" or "already merged".
- **Merged:** PR link, merge method, short SHA (or "already merged").
- **Issues:** closed, as links; still open, each with its reason; follow-ups
  already filed.
- **Removed:** worktree path, local branch, remote branch, step branches
  (and any with a worktree, awaiting confirmation), plus anything you
  left alone and why.

## Sweep: stale branches and worktrees

When the user asks for a cleanup and names no PR ("clean up branches", "what
needs a PR", "delete stale branches"), the audit is what you deliver. Deleting
comes second, after they approve it.

```bash
git fetch --all --prune
git branch -vv
git branch -r
gh pr list --state all --limit 30
git worktree list
```

Put each branch into one class and show the evidence:
- **Merged-dead:** `git merge-base --is-ancestor <branch> origin/<base>`
  succeeds, or its tip is one of a merged PR's commits
  (`gh pr view <n> --json commits` for the recent merged PRs). A diff against
  the base never comes out empty after a squash, so don't use one.
- **Ahead, needs a PR:** has commits ahead of the base and no open PR. Propose
  the PR.
- **Live:** an open PR, a worktree with changes, a branch an AFK run or another
  agent is using, or one the user named as WIP. Leave these alone and carry the
  reason into the summary.

Then find **orphaned build output**: a build cache whose worktree is gone,
left by runs that predate the parent-folder rule in Step 4.

```bash
find ~/.afk-claude/epics "$(dirname "$(git rev-parse --show-toplevel)")" \
  -maxdepth 5 -name CACHEDIR.TAG 2>/dev/null | while read -r tag; do
  cache=$(dirname "$tag"); parent=$(dirname "$cache")
  git -C "$parent" rev-parse --is-inside-work-tree >/dev/null 2>&1 && continue
  find "$parent" -mindepth 2 -maxdepth 2 -name .git | grep -q . && continue
  du -sh "$parent"
done
```

A hit is **live** when its parent sits inside a checkout (a repo's own
`target/`, `.pytest_cache`) or holds one beside it (the main checkout's
`../.atlas-target`). The loop skips both and prints each **orphan**'s parent
with its size; show them as their own table after the branches.

DerivedData folders whose checkout no longer exists are orphans too:

```bash
for d in ~/Library/Developer/Xcode/DerivedData/*/; do
  wp=$(/usr/libexec/PlistBuddy -c 'Print :WorkspacePath' "$d/info.plist" 2>/dev/null) || continue
  [ -e "$wp" ] || du -sh "$d"
done
```

Show the tables and wait. Once approved, run Step 4 for each merged-dead branch,
and `rm -rf` each orphan's parent folder and each orphaned DerivedData folder
(one `rm -rf` naming each folder by its full literal path and nothing else in the command; the stray-cleanup hook refuses variables and globs there).
Then check that the branches still standing are exactly the keep list and that
`git log --oneline origin/<base> -5` still shows the merges. Report what was
deleted, what was kept and why, and which PRs you propose.
